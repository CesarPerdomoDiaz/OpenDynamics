# Views of a model as Julia: a replay script that rebuilds and runs it through the public API, and the
# generated equations with readable names that link back to blocks.

jl(v::AbstractString) = repr(String(v))
jl(v::Bool) = string(v)
jl(v::Nothing) = "nothing"
jl(v::Integer) = string(v)
jl(v::AbstractFloat) = isinteger(v) && abs(v) < 1e15 ? string(Int64(v)) : repr(Float64(v))
jl(v::AbstractVector) = isempty(v) ? "Any[]" : "[" * join(jl.(v), ", ") * "]"
function jl(v::AbstractDict)
    "Dict{String,Any}(" *
    join(
        (jl(String(k)) * " => " * jl(v[k])
        for k in sort!(collect(keys(v)); by = String)), ", ") * ")"
end
jl(v) = jl(string(v))
oneline(s) = replace(String(s), r"[\r\n\u2028\u2029]+" => " ")

"""
    exportjulia(model) -> String

A Julia script that rebuilds the model with the same IDs and run settings, runs it and returns the
result. Edits made in the script do not flow back into the original file.
"""
function exportjulia(m::Model; data = true)
    io = IOBuffer()
    println(io, "# ", oneline(m.name),
        " — exported from OpenDynamics Studio, model digest ", first(mathdigest(m), 16))
    isempty(m.description) || println(io, "# ", oneline(m.description))
    println(io, "# Run with:  julia --project=<OpenDynamics folder> thisfile.jl [traces.csv]")
    println(io, "using OpenDynamics\n")
    println(io, "function build()")
    println(io, "    m = Model(", jl(m.name), "; id=", jl(m.id), ")")
    m.basedir == pwd() ||
        println(io, "    m.basedir = @__DIR__        # data files are read relative to this script")
    function emit(g, within)
        w = isempty(within) ? "" : ", within=" * jl(within)
        for id in sort!(collect(keys(g.blocks)))
            b = g.blocks[id]
            dd = blockdef(b.type)
            prm = join(
                (", $k=" * jl(b.params[k])
                for k in sort!(collect(keys(b.params))) if Base.isidentifier(k)),
                "")
            eq = dd === nothing || dd.role !== :block ? "" :
                 try
                "   # " * join(
                    dd.equations(Inst(id, b.name, dd, resolveparams(
                        dd, b, id, m.basedir, Diagnostic[]))),
                    "; ")
            catch
                ""
            end
            println(io, "    add_block!(m, ", jl(id), ", ", jl(b.type),
                "; name=", jl(b.name), w, prm, ")", oneline(eq))
            b.graph === nothing || emit(b.graph, joinpathid(within, id))
        end
        for id in sort!(collect(keys(g.wires)))
            q = g.wires[id]
            println(io, "    connect!(m, ", jl(join(q.from, ".")),
                " => ", jl(join(q.to, ".")), "; id=", jl(id), w, ")")
        end
    end
    emit(m.graph, "")
    println(io,
        "    experiment!(m; ",
        join(
            ("$k=" * jl(m.experiment[k])
            for k in sort!(collect(keys(m.experiment))) if Base.isidentifier(k)),
            ", "),
        ")")
    println(io, "    return m\nend\n")
    println(io, "model = build()\nresult = simulate(model)\nprintln(result)")
    println(io, "isempty(ARGS) || OpenDynamics.writecsv(ARGS[1], result)")
    return String(take!(io))
end

"Write recorded traces as CSV at full recorded resolution."
function writecsv(path::AbstractString, r::RunResult; signals = nothing)
    open(io -> writecsv(io, r; signals), path, "w")
    return path
end
function writecsv(io::IO, r::RunResult; signals = nothing)
    ks = signals === nothing ? collect(1:nsig(r)) : [signalindex(r, q) for q in signals]
    println(io, "# model: ", oneline(get(r.meta, "modelId", "")), "  digest: ",
        get(r.meta, "modelDigest", ""), "  status: ", r.status)
    field(q) = occursin(',', q) || occursin('"', q) ?
               "\"" * replace(q, "\"" => "\"\"") * "\"" : q
    println(io,
        "time [s],",
        join(
            (field(r.signals[k].name *
                   (isempty(r.signals[k].unit) ? "" : " [" * r.signals[k].unit * "]"))
            for k in ks),
            ","))
    n = nsig(r)
    for j in eachindex(r.t)
        print(io, r.t[j])
        for k in ks
            print(io, ',', r.data[(j - 1) * n + k])
        end
        println(io)
    end
end

# ---------------------------------------------------------------- readable generated code

function ident(s)
    (t = replace(String(s), r"[^A-Za-z0-9_]+" => "_");
        isempty(t) || isdigit(first(t)) ? "_" * t : t)
end

"""
    readablecode(compiled)

The generated right-hand side with names instead of slots. Returns lines tagged with the block that
produced them.
"""
function readablecode(cm::Compiled)
    sname, owner = Dict{Symbol, String}(), Dict{Symbol, String}()
    for (k, q) in enumerate(cm.signals)
        sname[sigsym(k)] = ident(replace(q.name, "/" => "_", "." => "_", "#" => "_"))
        owner[sigsym(k)] = q.path
    end
    xs, zs, ps, own = Dict{Int, String}(), Dict{Int, String}(), Dict{Int, String}(),
    Dict{Int, String}()
    short(b) = ident(replace(b.path, "#" => "_", "/" => "_"))
    for b in cm.insts
        for i in 1:b.nx
            xs[b.xoff + i] = "x_" * short(b) * (b.nx > 1 ? "_$i" : "")
            own[b.xoff + i] = b.def !== DRAWN && startswith(b.path, "circuit#") ?
                              b.prm[:parts][circuitstates(b.prm[:parts])[i]].path : b.path
        end
        for (nm, (o, n)) in b.poff, i in 1:n

            ps[o + i] = short(b) * "_" * String(nm) * (n > 1 ? "_$i" : "")
        end
        for (nm, h) in b.hoff, i in 1:b.outw[nm]

            zs[h + i] = "held_" * short(b) * "_" * String(nm) *
                        (b.outw[nm] > 1 ? "_$i" : "")
        end
        for i in 1:b.nd
            zs[b.doff + i] = "state_" * short(b) * "_$i"
        end
    end
    for b in cm.insts, (o, tag) in ((b.soff, "level_"), (b.moff, "mode_")), i in 1:32
        haskey(zs, o + i) && continue
        o + i <= length(cm.z0) &&
            any(c -> c !== b && ((o < c.soff < o + i) || (o < c.moff < o + i)), cm.insts) &&
            break
        o + i <= length(cm.z0) && (zs[o + i] = tag * short(b) * (i > 1 ? "_$i" : ""))
    end
    nx = length(cm.x0) - length(cm.meters)
    for (j, (pth, mt)) in enumerate(cm.meters)
        xs[nx + j] = "energy_" * ident(pth) * "_" * ident(mt.name)
        own[nx + j] = pth
    end
    function rn(e)
        if e isa Expr
            if e.head === :ref && e.args[1] in (:x, :z, :p) && e.args[2] isa Int
                return Symbol(get(e.args[1] === :x ? xs : e.args[1] === :z ? zs : ps,
                    e.args[2], string(e.args[1], e.args[2])))
            elseif e.head === :ref && e.args[1] === :dx
                return Symbol("d_", get(xs, e.args[2], "x$(e.args[2])"))
            end
            return Expr(e.head, rn.(e.args)...)
        elseif e isa Function
            return Symbol(nameof(e))
        elseif e isa Symbol
            return haskey(sname, e) ? Symbol(sname[e]) : e
        end
        return e
    end
    lines = Dict{String, Any}[]
    for st in cm.source[:rhs].args[2].args[3:(end - 1)]
        tgt = st.head === :(=) ? st.args[1] : nothing
        blk = tgt isa Symbol ? get(owner, tgt, "") :
              tgt isa Expr && tgt.head === :ref ? get(own, tgt.args[2], "") : ""
        push!(lines, Dict("code" => replace(string(rn(st)), r"\s+" => " "), "block" => blk))
    end
    values = [Dict("name" => ps[k], "value" => cm.p[k]) for k in sort!(collect(keys(ps)))]
    return Dict{String, Any}("lines" => lines, "parameters" => values)
end

"Equations, states and parameters of every block, for the inspector."
function explain(m::Model)
    out = Dict{String, Any}()
    function go(g, prefix)
        for (id, b) in g.blocks
            path = joinpathid(prefix, id)
            dd = blockdef(b.type)
            dd === nothing && continue
            prm = resolveparams(dd, b, path, m.basedir, Diagnostic[])
            out[path] = try
                Base.invokelatest(dd.equations, Inst(path, b.name, dd, prm))
            catch
                String[]
            end
            b.graph === nothing || go(b.graph, path)
        end
    end
    go(m.graph, "")
    return out
end

"Terminals of every block given its present parameters, which is what the canvas draws."
function terminals(m::Model)
    out = Dict{String, Any}()
    function go(g, prefix)
        for (id, b) in g.blocks
            path = joinpathid(prefix, id)
            dd = blockdef(b.type)
            if dd === nothing
                used = (side) -> sort!(unique([side === :to ? w.to[2] : w.from[2]
                                               for w in values(g.wires)
                                               if (side === :to ? w.to[1] : w.from[1]) ==
                                                  id]))
                mk(n) = Dict{String, Any}(
                    "name" => n, "label" => n, "kind" => "signal", "unit" => "",
                    "probe" => false, "optional" => true, "width" => 0, "doc" => "")
                out[path] = Dict{String, Any}("inputs" => mk.(used(:to)), "outputs" =>
                    mk.(used(:from)))
                continue
            end
            if dd.role === :subsystem
                inner = b.graph === nothing ? Graph() : b.graph
                yof(q) = (l = get(m.layout, path * "/" * q, nothing);
                    l isa AbstractDict ? Float64(get(l, "y", 0)) : 0.0)
                ends(role) = [begin
                                  ib = inner.blocks[q]
                                  Dict{String, Any}("name" => q,
                                      "label" => string(get(ib.params, "label", ib.name)),
                                      "kind" => string(get(ib.params, "kind", "signal")),
                                      "unit" => "", "probe" => false,
                                      "optional" => true, "width" => 0, "doc" => "")
                              end
                              for q in sort!(
                    [k for (k, v) in inner.blocks if v.type == role];
                    by = q -> (yof(q), q))]
                out[path] = Dict{String, Any}(
                    "inputs" => ends("core.inport"), "outputs" => ends("core.outport"))
                go(inner, path)
            else
                prm = resolveparams(dd, b, path, m.basedir, Diagnostic[])
                out[path] = try
                    portsdict(dd, prm)
                catch
                    portsdict(dd, defaultparams(dd))
                end
            end
        end
    end
    go(m.graph, "")
    return out
end
