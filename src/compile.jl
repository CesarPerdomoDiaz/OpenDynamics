# Turn a flat model into numerical functions. The generated source text is the cache key: anything
# that leaves the text unchanged (positions, names, scalar values, table contents) reuses native code.

mutable struct RunData
    p::Vector{Float64}
    z::Vector{Float64}             # held outputs, discrete states, source levels, modes
    due::Vector{Bool}
    idx::Vector{Int}
    tabs::Vector{Vector{Float64}}
    kernels::Vector{Any}
    ubuf::Vector{Vector{Float64}}
    inj::Vector{Float64}
end

const VecFun = FunctionWrapper{
    Nothing, Tuple{Vector{Float64}, Vector{Float64}, RunData, Float64}}
const ActFun = FunctionWrapper{Nothing, Tuple{Int, Vector{Float64}, RunData, Float64}}

struct Program
    rhs::VecFun       # dx
    sig::VecFun       # every signal, then stored energies
    src::VecFun       # source levels at a boundary
    tick::VecFun      # due discrete blocks, committed together
    grd::VecFun       # zero-crossing functions
    act::ActFun       # event actions; 0 initialises modes
    seconds::Float64
end

struct SignalInfo
    name::String
    label::String
    path::String      # block that shows it
    port::String
    unit::String
    clock::Int        # 0 for signals that vary between ticks
    probe::Bool
    discrete::Bool    # produced by a sampled block
end

struct Compiled
    model::Model
    flat::Flat
    insts::Vector{Inst}
    signals::Vector{SignalInfo}
    index::Dict{String, Int}
    prog::Program
    source::Dict{Symbol, Expr}
    p::Vector{Float64}
    x0::Vector{Float64}
    xnom::Vector{Float64}
    xnames::Vector{String}
    z0::Vector{Float64}
    idx::Vector{Int}
    tabs::Vector{Vector{Float64}}
    clocks::Vector{Tuple{Rational{Int64}, Rational{Int64}}}
    guards::Vector{Tuple{String, Guard}}
    meters::Vector{Tuple{String, Meter}}
    stores::Vector{Tuple{String, String}}
    kernels::Vector{Int}
    diags::Vector{Diagnostic}
    key::String
    cachehit::Bool
    timing::Dict{String, Float64}
    digest::Ref{String}            # of the model, filled in when a result first asks for it
end

const PROGRAMS = Dict{String, Program}()
const PROGRAM_ORDER = String[]
const PROGRAM_LOCK = ReentrantLock()
const MAX_PROGRAMS = 64

baremodule Generated
end
const TARGET = Ref{Module}(Generated)       # an extension compiles its warm-up model into a module of its own

"""
    exacttime(x)

The rational number a user meant by a decimal time such as 0.1. Clock ticks are integer multiples of
these, so ticks never drift and simultaneous ticks are recognised exactly.
"""
function exacttime(x::Real)
    r = round(x * 1e9)
    if abs(r) < 9e17 && Float64(Int64(r) // 1_000_000_000) == x
        return Int64(r) // 1_000_000_000
    end
    return rationalize(Int64, Float64(x))
end

function walk(f, e)
    f(e)
    e isa Expr && foreach(a -> walk(f, a), e.args)
end

function inferunits(flat, insts, diags)
    # Union ports sharing a unit tag and wires; explicit units label the classes.
    parent = Dict{Any, Any}()
    root(a) = (haskey(parent, a) || (parent[a] = a); while parent[a] != a
            a = parent[a]
        end; a)
    lab = Dict{Any, Tuple{String, String, String}}()
    function setunit(node, unit, path, prt)
        r = root(node)
        if haskey(lab, r)
            lab[r][1] == unit || return lab[r]
        else
            lab[r] = (unit, path, prt)
        end
        return nothing
    end
    node(path, q) = startswith(q.unit, "~") ? (path, q.unit) : (path, q.name)
    conflicts = Set{Any}()
    function report(a, b)
        key = (a, b)
        key in conflicts && return
        push!(conflicts, key)
        samedim = dimension(a[1]) == dimension(b[1])
        push!(diags,
            Diagnostic(:error,
                "unit-mismatch",
                "$(flat.names[b[2]]).$(b[3]) uses $(b[1]) but is connected to $(flat.names[a[2]]).$(a[3]) in $(a[1]).";
                block = b[2], port = b[3],
                related = [a[2]],
                hint = samedim ? "Insert a Unit Conversion block from $(a[1]) to $(b[1])." :
                       "$(dimension(a[1])) and $(dimension(b[1])) cannot be combined."))
    end
    for i in insts, q in (i.ins..., i.outs...)

        (q.kind === :signal && !isempty(q.unit) && !startswith(q.unit, "~")) || continue
        setunit((i.path, q.name), normunit(q.unit), i.path, String(q.name))
    end
    portspec(path, name, side) = (i = flat.byid[path]; lst = getfield(i, side);
        k = findfirst(q -> q.name === name, lst); k === nothing ? nothing : lst[k])
    for ((path, name), (sp, sn)) in sort!(collect(flat.driver); by = first)
        startswith(path, "circuit#") && continue
        a, b = portspec(sp, sn, :outs), portspec(path, name, :ins)
        (a === nothing || b === nothing || b.hidden || isempty(a.unit) ||
         isempty(b.unit)) && continue
        ra, rb = root(node(sp, a)), root(node(path, b))
        ra == rb && continue
        if haskey(lab, ra) && haskey(lab, rb) && lab[ra][1] != lab[rb][1]
            report(lab[ra],
                (lab[rb][1], lab[rb][2] == path ? path : lab[rb][2],
                    lab[rb][2] == path ? String(name) : lab[rb][3]))
            continue
        end
        parent[rb] = ra
        haskey(lab, rb) && !haskey(lab, ra) && (lab[ra] = lab[rb])
    end
    return (path, q) -> isempty(q.unit) ? "" :
                        startswith(q.unit, "~") ? get(lab, root(node(path, q)), ("",))[1] :
                        normunit(q.unit)
end

function inferwidths!(insts, flat, diags)
    lookup(ref) = (r = get(flat.alias, ref, ref); i = flat.byid[r[1]]; (i, r[2]))
    srcwidth(ref) = ((i, q) = lookup(ref); get(i.outw, q, 0))
    function sweep(final)
        changed = false
        for b in insts
            for q in b.ins
                q.kind === :signal || continue
                w = q.width
                if haskey(flat.vector, (b.path, q.name))
                    w = length(flat.vector[(b.path, q.name)])
                elseif w == 0
                    w = haskey(flat.driver, (b.path, q.name)) ?
                        srcwidth(flat.driver[(b.path, q.name)]) : 1
                end
                w > 0 && get(b.inw, q.name, 0) != w && (b.inw[q.name] = w; changed = true)
            end
            custom = b.def.widths(b)
            for q in b.outs
                (q.kind === :signal && !haskey(b.outw, q.name)) || continue
                w = q.width
                if w == 0
                    if custom !== nothing && haskey(custom, q.name)
                        w = custom[q.name]
                    else
                        dyn = [get(b.inw, r.name, 0)
                               for r in b.ins if r.width == 0 && r.kind === :signal]
                        w = isempty(dyn) ? 1 :
                            (!final && any(==(0), dyn)) ? 0 : max(1, maximum(dyn))
                    end
                end
                w > 0 && (b.outw[q.name] = w; changed = true)
            end
        end
        return changed
    end
    for _ in 1:(length(insts) + 2)
        sweep(false) || break
    end
    for _ in 1:(length(insts) + 2)
        sweep(true) || break
    end
    for b in insts, q in b.ins

        (q.kind === :signal && haskey(flat.driver, (b.path, q.name))) || continue
        got = srcwidth(flat.driver[(b.path, q.name)])
        want = b.inw[q.name]
        others = [b.inw[r.name] for r in b.ins if r.width == 0 && r.kind === :signal]
        if got != want
            push!(diags,
                Diagnostic(:error,
                    "shape-mismatch",
                    "$(b.name): input \"$(q.label)\" expects $(want == 1 ? "a scalar" : "$want values") but receives $got.";
                    block = b.path,
                    port = String(q.name),
                    hint = "Use Mux, Demux or Selector blocks to change the number of elements."))
        elseif q.width == 0 && got != 1 && any(w -> w != 1 && w != got, others) &&
               b.def.widths(b) === nothing
            push!(diags,
                Diagnostic(:error,
                    "shape-mismatch",
                    "$(b.name) combines inputs of $(join(sort!(unique(others)), " and ")) elements.";
                    block = b.path,
                    port = String(q.name)))
            break
        end
    end
end

"Strongly connected components of the feedthrough graph (iterative Tarjan)."
function cycles(adj::Vector{Vector{Int}})
    n = length(adj)
    index, low, onstack = zeros(Int, n), zeros(Int, n), falses(n)
    stack, out, counter = Int[], Vector{Int}[], 0
    for v0 in 1:n
        index[v0] == 0 || continue
        work = [(v0, 1)]
        while !isempty(work)
            v, k = pop!(work)
            if k == 1
                counter += 1
                index[v] = low[v] = counter
                push!(stack, v)
                onstack[v] = true
            end
            descended = false
            while k <= length(adj[v])
                w = adj[v][k]
                k += 1
                if index[w] == 0
                    push!(work, (v, k), (w, 1))
                    descended = true
                    break
                elseif onstack[w]
                    low[v] = min(low[v], index[w])
                end
            end
            descended && continue
            if low[v] == index[v]
                c = Int[]
                while true
                    w = pop!(stack)
                    onstack[w] = false
                    push!(c, w)
                    w == v && break
                end
                (length(c) > 1 || v in adj[v]) && push!(out, sort!(c))
            end
            isempty(work) || (pr = work[end][1]; low[pr] = min(low[pr], low[v]))
        end
    end
    return out
end

"""
    check(model) -> Vector{Diagnostic}

Every problem that would stop the model from running, without running it.
"""
function check(m::Model)
    try
        return compile(m; native = false).diags
    catch e
        e isa ModelError || rethrow()
        return e.diagnostics
    end
end

"""
    compile(model)

Validate a model and build (or reuse) its numerical program. `inject` adds an external input to the
named signals and `cut` replaces them by it, which is how linearisation opens a loop.
"""
function compile(m::Model; inject::Vector{String} = String[], cut::Bool = false, native::Bool = true)
    tstart = time_ns()
    flat = flatten(m)
    diags, insts = flat.diags, flat.insts
    if any(
        dg -> dg.severity === :error && dg.code in
              ("unknown-block", "dangling-wire", "unknown-port", "no-bus", "two-buses",
            "two-supervisors", "no-reference", "open-pin", "singular-circuit"),
        diags)
        throw(ModelError(diags))
    end
    unitof = inferunits(flat, insts, diags)
    inferwidths!(insts, flat, diags)
    haserrors(diags) && throw(ModelError(diags))
    isempty(insts) &&
        fail("empty", "The diagram is empty."; hint = "Drag a source, a plant and a scope from the palette.")

    # ---- slots
    clocks = Tuple{Rational{Int64}, Rational{Int64}}[]
    signals = SignalInfo[]
    owner = Tuple{Int, Symbol, Int}[]
    nx = nz = np_ = ntab = nidx = 0
    pvec, tabs, idxv = Float64[], Vector{Float64}[], Int[]
    kernels = Int[]
    for (k, b) in enumerate(insts)
        b.idx = k
        for q in b.outs
            q.kind === :signal || continue
            b.sig[q.name] = length(owner)
            for i in 1:b.outw[q.name]
                push!(owner, (k, q.name, i))
            end
        end
        rt = b.def.runtime === nothing ?
             [q.name => (v = b.prm[q.name]; v isa Real ? [Float64(v)] : vec(Float64.(v)))
              for q in b.def.params if q.kind in (:real, :vector, :matrix) && !q.structural] :
             b.def.runtime(b.prm)
        for (name, v) in rt
            b.poff[name] = (length(pvec), length(v))
            append!(pvec, v)
        end
        b.nx, b.xoff = b.def.nx(b), nx
        nx += b.nx
        b.taboff = length(tabs)
        append!(tabs, b.def.tabs(b))
        b.ioff = length(idxv)
        append!(idxv, b.def.idxs(b))
        ck = b.def.clock(b.prm)
        if ck !== nothing
            per, off = exacttime(ck[1]), exacttime(ck[2])
            per > 0 || (
                push!(diags,
                    Diagnostic(:error, "bad-clock",
                        "$(b.name): the sample time must be positive.";
                        block = b.path));
                continue)
            c = findfirst(==((per, off)), clocks)
            c === nothing && (push!(clocks, (per, off)); c = length(clocks))
            b.clock = c
            for q in b.outs
                q.kind === :signal || continue
                b.hoff[q.name] = nz
                nz += b.outw[q.name]
            end
        end
        b.nd, b.doff = b.def.nd(b), nz
        nz += b.nd
    end
    haserrors(diags) && throw(ModelError(diags))
    # source and mode slots are sized from their expressions
    lookup(ref) = (r = get(flat.alias, ref, ref); i = flat.byid[r[1]]; i.sig[r[2]])
    for b in insts, q in b.ins

        q.kind === :signal || continue
        key = (b.path, q.name)
        b.src[q.name] = if haskey(flat.vector, key)
            [startswith(String(r[2]), "cmd#") ?
             (e = flat.byid[r[1]]; e.sig[:cmd] + parse(Int, String(r[2])[5:end])) :
             lookup(r) + 1 for r in flat.vector[key]]
        elseif haskey(flat.driver, key)
            o = lookup(flat.driver[key])
            [o + i for i in 1:b.inw[q.name]]
        else
            zeros(Int, b.inw[q.name])
        end
    end
    srcstm, modestm, z0 = Expr[], Expr[], zeros(nz)
    for b in insts
        b.soff = length(z0)
        ss = b.def.sources(b)
        append!(z0, zeros(length(ss)))
        for (i, e) in enumerate(ss)
            push!(srcstm, :(z[$(b.soff + i)] = $e))
        end
        b.moff = length(z0)
        ms = b.def.modes(b)
        append!(z0, zeros(length(ms)))
        for (i, e) in enumerate(ms)
            push!(modestm, :(z[$(b.moff + i)] = $e))
        end
        for q in b.outs
            haskey(b.hoff, q.name) &&
                (z0[(b.hoff[q.name] + 1):(b.hoff[q.name] + b.outw[q.name])] .= b.def.y0(b))
        end
        b.nd > 0 && (z0[(b.doff + 1):(b.doff + b.nd)] .= b.def.d0(b))
    end

    # ---- expressions
    ns = length(owner)
    sigexpr = Vector{Any}(undef, ns)       # value between boundaries
    tickexpr = Vector{Any}(undef, ns)      # value computed at a tick, nothing for continuous signals
    fill!(tickexpr, nothing)
    kernelof = Dict{Int, Int}()
    for b in insts
        if b.def.kernel !== nothing
            push!(kernels, b.idx)
            b.kernel = length(kernels)
        end
        for q in b.outs
            q.kind === :signal || continue
            n, o = b.outw[q.name], b.sig[q.name]
            if b.def.kernel !== nothing
                for i in 1:n
                    sigexpr[o + i] = :(z[$(b.hoff[q.name] + i)])
                    tickexpr[o + i] = :kernel
                    kernelof[o + i] = b.idx
                end
                continue
            end
            ex = b.def.out(b, q.name)
            length(ex) == n ||
                error("$(b.def.type): port $(q.name) produced $(length(ex)) expressions for width $n")
            for i in 1:n
                if b.clock > 0
                    sigexpr[o + i] = :(z[$(b.hoff[q.name] + i)])
                    tickexpr[o + i] = ex[i]
                else
                    sigexpr[o + i] = ex[i]
                end
            end
        end
    end
    symidx = Dict{Symbol, Int}(sigsym(k) => k for k in 1:ns)
    refs(e) = (
        r = Int[]; walk(a -> a isa Symbol && haskey(symidx, a) && push!(r, symidx[a]), e);
        unique!(r))
    kernelrefs(b) = Int[k for q in b.ins if haskey(b.src, q.name)
                        for k in b.src[q.name] if k > 0]
    adj = [tickexpr[k] === :kernel ? kernelrefs(insts[kernelof[k]]) :
           refs(tickexpr[k] === nothing ? sigexpr[k] : tickexpr[k]) for k in 1:ns]
    injected = Dict{Int, Int}()
    for (j, name) in enumerate(inject)
        k = findfirst(k -> string(insts[owner[k][1]].path, ".", owner[k][2]) == name, 1:ns)
        k === nothing && fail("unknown-signal", "There is no signal \"$name\".")
        sigexpr[k] = cut ? :(R.inj[$j]) : :($(sigexpr[k]) + R.inj[$j])
        cut && (tickexpr[k] = nothing; adj[k] = Int[])
        injected[k] = j
    end

    loops = cycles(adj)
    for c in loops
        order = looporder(c, adj)
        paths = unique([insts[owner[k][1]].path for k in order])
        nm = join([insts[owner[k][1]].name * "." * String(owner[k][2]) for k in order], " → ")
        push!(diags,
            Diagnostic(:error,
                "algebraic-loop",
                "Algebraic loop: $nm → (back to start). Each output depends instantaneously on the next.";
                block = paths[1], port = String(owner[order[1]][2]), related = paths,
                hint = "Break the loop with an Integrator, a plant with dynamics, or a Unit Delay. No delay is inserted for you because it would change the model."))
    end
    haserrors(diags) && throw(ModelError(diags))

    # ---- clocks reaching each signal, and time variation between ticks
    topo = toposort(adj)
    rates = [Set{Int}() for _ in 1:ns]
    cont = falses(ns)
    direct(e) = (v = false;
        walk(
            a -> (a === :t || (a isa Expr && a.head === :ref && a.args[1] === :x) ||
                  (a isa Expr && a.head === :. && a.args[1] === :R &&
                   a.args[2] == QuoteNode(:inj))) && (v = true),
            e);
        v)
    for k in topo
        b = insts[owner[k][1]]
        if tickexpr[k] !== nothing
            push!(rates[k], b.clock)
        else
            r = refs(sigexpr[k])
            foreach(j -> union!(rates[k], rates[j]), r)
            cont[k] = direct(sigexpr[k]) || any(j -> cont[j], r)
        end
    end
    for b in insts
        (b.clock > 0 && !b.def.anyrate) || continue
        for q in b.ins
            haskey(b.src, q.name) || continue
            for k in b.src[q.name]
                (k == 0 || issubset(rates[k], (b.clock,))) && continue
                other = first(setdiff(rates[k], (b.clock,)))
                push!(diags,
                    Diagnostic(:error,
                        "rate-mismatch",
                        "$(b.name) samples every $(showtime(clocks[b.clock])) but input \"$(q.label)\" is updated every $(showtime(clocks[other])).";
                        block = b.path, port = String(q.name),
                        related = [insts[owner[k][1]].path],
                        hint = "Insert a Rate Transition block with the receiving sample time."))
                break
            end
        end
    end
    haserrors(diags) && throw(ModelError(diags))

    function closure(seed)
        need = falses(ns)
        st = copy(seed)
        while !isempty(st)
            k = pop!(st)
            need[k] && continue
            need[k] = true
            append!(st, refs(sigexpr[k]))
        end
        return need
    end
    calc(need) = Expr[:($(sigsym(k)) = $(sigexpr[k])) for k in topo if need[k]]

    # derivatives and energy meters
    dstm, bulk = Expr[], Expr[]
    for b in insts
        b.nx == 0 && continue
        if b.def.derivbulk !== nothing && (bk = b.def.derivbulk(b)) !== nothing
            append!(bulk, bk)
        else
            ds = b.def.deriv(b)
            length(ds) == b.nx ||
                error("$(b.def.type): expected $(b.nx) derivatives, got $(length(ds))")
            append!(dstm, Expr[:(dx[$(b.xoff + i)] = $(ds[i])) for i in 1:b.nx])
        end
    end
    meters = Tuple{String, Meter}[]
    for b in insts, mt in b.def.meters(b)

        push!(meters, (b.path, mt))
        push!(dstm, :(dx[$(nx + length(meters))] = $(mt.expr)))
    end
    nxt = nx + length(meters)
    nxt == 0 && (push!(dstm, :(dx[1] = 0.0)))
    stores = Tuple{String, String}[]
    storeex = Any[]
    for b in insts, (nm, e) in b.def.stores(b)

        push!(stores, (b.path, nm))
        push!(storeex, e)
    end

    # guards that can move between boundaries, plus those with actions
    guards = Tuple{String, Guard}[]
    for b in insts, g in b.def.guards(b)

        moving = direct(g.expr) || any(k -> cont[k], refs(g.expr))
        (moving || !isempty(g.actions) || g.kind === :stop) && push!(guards, (b.path, g))
    end
    sort!(guards; by = g -> g[2].priority, alg = MergeSort)

    fn(args, stms) = Expr(:function, Expr(:tuple, args...),
        Expr(:block, :(p = R.p), :(z = R.z), stms..., :(return nothing)))
    reffed(es) = (r = Int[]; foreach(e -> append!(r, refs(e)), es); unique!(r))
    source = Dict{Symbol, Expr}()
    source[:rhs] = fn((:dx, :x, :R, :t), [calc(closure(reffed([dstm; bulk]))); dstm; bulk])
    source[:sig] = fn((:y, :x, :R, :t),
        [calc(trues(ns)); [:(y[$k] = $(sigsym(k))) for k in 1:ns];
         [:(y[$(ns + k)] = $e) for (k, e) in enumerate(storeex)]])
    source[:src] = fn((:y, :x, :R, :t), srcstm)
    source[:tick] = fn((:y, :x, :R, :t),
        tickstatements(insts, topo, owner, sigexpr, tickexpr, kernelof, refs, kernelrefs))
    gex = [:(y[$k] = $(g[2].expr)) for (k, g) in enumerate(guards)]
    source[:grd] = fn((:y, :x, :R, :t), [calc(closure(reffed(gex))); gex])
    acts = Expr[]
    isempty(modestm) ||
        push!(acts, Expr(:if, :(k == 0), Expr(:block, calc(closure(reffed(modestm)))..., modestm...)))
    for (j, (_, g)) in enumerate(guards)
        isempty(g.actions) && continue
        tmp = [Symbol("a", i) for i in eachindex(g.actions)]
        body = [calc(closure(reffed([a.args[2] for a in g.actions])));
                [:($(tmp[i]) = $(a.args[2])) for (i, a) in enumerate(g.actions)];
                [:($(a.args[1]) = $(tmp[i])) for (i, a) in enumerate(g.actions)]]
        push!(acts, Expr(:if, :(k == $j), Expr(:block, body...)))
    end
    source[:act] = fn((:k, :x, :R, :t), acts)

    key = digest(join([string(source[k]) for k in (:rhs, :sig, :src, :tick, :grd, :act)], "\n"))
    tgen = (time_ns() - tstart) / 1e9
    prog, hit = native ? program(key, source) : (get(PROGRAMS, key, nothing), true)
    prog === nothing && (prog = EMPTY_PROGRAM[])

    # ---- initial state
    x0, xnom, xnames = zeros(max(nxt, 1)), ones(max(nxt, 1)), fill("", max(nxt, 1))
    for b in insts
        b.nx == 0 && continue
        r = (b.xoff + 1):(b.xoff + b.nx)
        x0[r] .= b.def.x0(b)
        xnom[r] .= b.def.xnom(b)
        xnames[r] .= if startswith(b.path, "circuit#")
            [string(q.name, q.def.traits[:element] === :capacitor ? " voltage" :
                            " current")
             for q in b.prm[:parts][circuitstates(b.prm[:parts])]]
        else
            [string(b.name, b.nx == 1 ? "" : " x$i") for i in 1:b.nx]
        end
    end
    for (j, (pth, mt)) in enumerate(meters)
        xnom[nx + j] = 1e3
        xnames[nx + j] = string(pth, " ", mt.name)
    end
    alias = Dict(v => k for (k, v) in flat.alias)
    index = Dict{String, Int}()
    for (k, (bi, q, i)) in enumerate(owner)
        b = insts[bi]
        path, prt = get(alias, (b.path, q), (b.path, q))
        prtspec = b.outs[findfirst(r -> r.name === q, b.outs)]
        suffix = b.outw[q] == 1 ? "" : "[$i]"
        nm = string(path, ".", prt, suffix)
        clk = tickexpr[k] !== nothing ? b.clock :
              (!cont[k] && length(rates[k]) == 1 ? first(rates[k]) : 0)
        unit = haskey(flat.byid, path) && !startswith(b.path, "circuit#") ?
               unitof(path, prtspec) : prtspec.unit
        push!(signals,
            SignalInfo(nm,
                string(get(flat.names, path, b.name), " · ",
                    path == b.path ? prtspec.label : String(prt), suffix),
                path,
                string(prt),
                unit,
                clk,
                prtspec.probe,
                tickexpr[k] !== nothing))
        index[nm] = k
    end
    aliases!(index, flat)
    timing = Dict("assemble" => tgen, "native" => hit ? 0.0 : prog.seconds)
    return Compiled(
        m, flat, insts, signals, index, prog, source, pvec, x0, xnom, xnames, z0, idxv,
        tabs, clocks, guards, meters, stores, kernels, diags, key, hit, timing, Ref(""))
end
"""
Let the output of a subsystem, and its input block seen from inside, name the signal they carry: `span1.T` is the
signal wired to the output T within span1.
"""
function aliases!(index, flat)
    for ((path, prt), (sp, sq)) in flat.ports
        for i in 0:typemax(Int)
            suffix = i == 0 ? "" : "[$i]"
            k = get(index, string(sp, ".", sq, suffix), 0)
            k == 0 && (i == 0 ? continue : break)
            index[string(path, ".", prt, suffix)] = k
            i == 0 && break
        end
    end
    return index
end
"Digest of the compiled model. Computing it takes longer than many a run, so it is kept."
function modeldigest(cm::Compiled)
    isempty(cm.digest[]) ? (cm.digest[] = mathdigest(cm.model)) : cm.digest[]
end

function showtime(c)
    (v = Float64(c[1]);
        v < 1 ? "$(round(1e3v; sigdigits=6)) ms" : "$(round(v; sigdigits=6)) s")
end

# Order loop members along the cycle so that the message reads like a path through the diagram.
function looporder(c, adj)
    inside = Set(c)
    prev = Dict{Int, Int}(c[1] => 0)
    queue = [c[1]]
    while !isempty(queue)
        v = popfirst!(queue)
        for w in adj[v]
            w in inside || continue
            if w == c[1]
                path = [v]
                while prev[path[end]] != 0
                    push!(path, prev[path[end]])
                end
                return path        # adj points at what a signal needs, so this is already signal order
            end
            haskey(prev, w) || (prev[w] = v; push!(queue, w))
        end
    end
    return c
end

function toposort(adj)
    n = length(adj)
    state, out = zeros(Int8, n), Int[]
    for v0 in 1:n
        state[v0] == 0 || continue
        st = [(v0, 1)]
        state[v0] = 1
        while !isempty(st)
            v, k = pop!(st)
            if k <= length(adj[v])
                push!(st, (v, k + 1))
                w = adj[v][k]
                state[w] == 0 && (state[w] = 1; push!(st, (w, 1)))
            else
                push!(out, v)
            end
        end
    end
    return out
end

# One pass over all signals: due blocks refresh their held outputs from the current snapshot, then all
# next states are computed into locals and committed together.
function tickstatements(insts, topo, owner, sigexpr, tickexpr, kernelof, refs, kernelrefs)
    any(b -> b.clock > 0, insts) || return Expr[]
    need = falses(length(topo))
    st = Int[]
    updates = Dict{Int, Vector{Any}}()
    for b in insts
        b.clock > 0 || continue
        if b.nd > 0
            updates[b.idx] = b.def.update(b)
            length(updates[b.idx]) == b.nd ||
                error("$(b.def.type): expected $(b.nd) state updates")
            foreach(e -> append!(st, refs(e)), updates[b.idx])
        end
    end
    for k in topo
        tickexpr[k] !== nothing && push!(st, k)
    end
    while !isempty(st)
        k = pop!(st)
        need[k] && continue
        need[k] = true
        append!(st,
            tickexpr[k] === nothing ? refs(sigexpr[k]) :
            tickexpr[k] === :kernel ? kernelrefs(insts[kernelof[k]]) : refs(tickexpr[k]))
    end
    out, done = Expr[], Set{Int}()
    for k in topo
        need[k] || continue
        v = sigsym(k)
        if tickexpr[k] === nothing
            push!(out, :($v = $(sigexpr[k])))
        elseif tickexpr[k] === :kernel
            b = insts[kernelof[k]]
            if !(b.idx in done)
                push!(done, b.idx)
                els = [q === 0 ? 0.0 : sigsym(q) for r in b.ins if haskey(b.src, r.name)
                       for q in b.src[r.name]]
                fillbuf = [:(ub[$i] = $e) for (i, e) in enumerate(els)]
                h = minimum(values(b.hoff))
                n = sum(values(b.outw))
                push!(out,
                    Expr(:if,
                        :(R.due[$(b.clock)]),
                        Expr(:block, :(ub = R.ubuf[$(b.kernel)]), fillbuf...,
                            :($(kernelcall!)(R.kernels[$(b.kernel)], z, $h, $n, ub, t)))))
            end
            push!(out, :($v = $(sigexpr[k])))
        else
            b = insts[owner[k][1]]
            push!(out, Expr(:if, :(R.due[$(b.clock)]), Expr(:block, :($(sigexpr[k]) = $(tickexpr[k])))))
            push!(out, :($v = $(sigexpr[k])))
        end
    end
    commits = Expr[]
    for b in insts
        haskey(updates, b.idx) || continue
        tmp = [Symbol("n", b.idx, "_", i) for i in 1:b.nd]
        append!(out,
            [:($(tmp[i]) = R.due[$(b.clock)] ? $(e) : $(d(b, i)))
             for (i, e) in enumerate(updates[b.idx])])
        append!(commits, [:($(d(b, i)) = $(tmp[i])) for i in 1:b.nd])
    end
    return [out; commits]
end

"""
    kernelstep!(kernel, y, u, t)

Called once per sample for blocks implemented as a Julia object. Fill `y`; keep state in `kernel`,
which is created afresh for every run.
"""
function kernelstep! end
@noinline function kernelcall!(k, z, off, n, ub, t)
    kernelstep!(k, view(z, (off + 1):(off + n)), ub, t)
    return nothing
end

const EMPTY_PROGRAM = Ref{Program}()      # filled at load; used when only checking a model

function program(key, source)
    lock(PROGRAM_LOCK) do
        haskey(PROGRAMS, key) && return PROGRAMS[key], true
        t0 = time_ns()
        # the element type stays Any: a dictionary typed by the new functions would itself have to be compiled for each model
        f = Dict{Symbol, Any}()
        for (k, e) in source
            f[k] = Core.eval(TARGET[], withinbounds(e))
        end
        pr = Base.invokelatest(wrap, f, t0)
        PROGRAMS[key] = pr
        push!(PROGRAM_ORDER, key)
        length(PROGRAM_ORDER) > MAX_PROGRAMS && delete!(PROGRAMS, popfirst!(PROGRAM_ORDER))
        return pr, false
    end
end
function wrap(f, t0)
    Program(VecFun(f[:rhs]), VecFun(f[:sig]), VecFun(f[:src]), VecFun(f[:tick]),
        VecFun(f[:grd]), ActFun(f[:act]), (time_ns() - t0) / 1e9)
end

# Only Base arithmetic is visible to generated code, and it is resolved here rather than by name so
# that nothing in a document can reach the Julia runtime.
function withinbounds(e)
    isdefined(TARGET[], :+) || Core.eval(TARGET[],
        :(import Base: min, max, abs, +, -, *, /, ^, <, >, <=, >=, ==, !=, !, &, |,
                       getindex, setindex!, ifelse, getproperty))
    body = e.args[2]
    return Expr(:function,
        e.args[1],
        Expr(:block, Expr(:inbounds, true), body.args[1:(end - 1)]...,
            Expr(:inbounds, :pop), body.args[end]))
end
