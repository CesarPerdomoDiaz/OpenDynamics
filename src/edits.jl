# Changing a model through typed edits, comparing two models, and combining changes made at the same time.
# People, scripts and agents all change models this way, so every change can be shown, checked and undone.

"Every edit, its fields and what it does. The table also writes the reference and the tool schema."
const EDITS = [
    (; op = "add_block",
        needs = ["id", "type"],
        optional = ["name", "params", "at"],
        doc = "Add a block. `id` is permanent and is used in wires and signal names (letters, digits, _ and -; `sub/gain` adds inside the subsystem `sub`). `at` is [x, y]; leave it out to have the block placed."),
    (; op = "remove_block", needs = ["id"], optional = String[],
        doc = "Remove a block and its wires."),
    (; op = "set",
        needs = ["param", "value"],
        optional = String[],
        doc = "Set a parameter, written `block.parameter`. A number is in the unit the block declares; {\"value\": 20, \"unit\": \"ms\"} converts. null restores the default."),
    (; op = "connect",
        needs = ["from", "to"],
        optional = ["replace"],
        doc = "Connect the output `block.port` to the input `block.port`, or two power or electrical terminals. An input takes one wire; `replace`: true replaces the wire that is there."),
    (; op = "disconnect",
        needs = String[],
        optional = ["from", "to"],
        doc = "Remove every wire that matches `from`, `to` or both, each written `block.port`."),
    (; op = "rename", needs = ["id", "name"], optional = String[],
        doc = "Change the name shown on the diagram. The id stays."),
    (; op = "move", needs = ["id", "at"], optional = String[],
        doc = "Move a block on the diagram to [x, y]."),
    (; op = "settings",
        needs = ["set"],
        optional = String[],
        doc = "Change run settings: tStart, tStop, solver, reltol, abstol, dt, dtmax, outputInterval, seed, mode, dispatchInterval."),
    (; op = "describe", needs = String[], optional = ["name", "description"],
        doc = "Change the model's name or description."),
    (; op = "checks",
        needs = ["set"],
        optional = String[],
        doc = "Replace the experiment stored in the model (its checks and scenarios). null removes it. Reviewers are always shown this change."),
    (; op = "arrange", needs = String[], optional = String[],
        doc = "Lay out the whole diagram automatically.")]
const EDITOF = Dict(q.op => q for q in EDITS)
const SETTINGS = ["tStart", "tStop", "solver", "reltol", "abstol", "dt", "dtmax",
    "outputInterval", "seed", "mode", "dispatchInterval", "limits", "maxEvents"]

"Ports of a block as it is now: name, kind, direction (:in or :out), and whether an input may stay open."
function portsat(m::Model, path::AbstractString)
    b = blockat(m, path)
    dd = blockdef(b.type)
    dd === nothing && return nothing
    if dd.role === :subsystem
        g = something(b.graph, Graph())
        f(type, dir) = [(; name = k, label = string(get(v.params, "label", v.name)),
                            kind = Symbol(get(v.params, "kind", "signal")),
                            dir, optional = true, probe = false)
                        for (k, v) in g.blocks if v.type == type]
        return sort!([f("core.inport", :in); f("core.outport", :out)]; by = q -> q.name)
    end
    ins, outs = dd.ports(resolveparams(dd, b, String(path), m.basedir, Diagnostic[]))
    return [[(; name = String(q.name), q.label, q.kind, dir = :in, q.optional, q.probe)
             for q in ins if !q.hidden];
            [(; name = String(q.name), q.label, q.kind,
                 dir = :out, optional = true, q.probe) for q in outs if !q.hidden]]
end

"""
    applyedits(model, edits) -> Model

Apply a list of edits to a copy of the model, all or none. An edit that cannot be carried out raises an error that
says which one, why, and what was probably meant. Parameters that depend on each other, such as two limits, are
judged together after the last edit. `strict=false` accepts values that [`check`](@ref) will complain about, which
reproduces a model that is unfinished.
"""
function applyedits(m::Model, edits; place = true, strict = true)
    edits isa AbstractVector || fail("bad-edit", "Edits must be a list.")
    out = Model(m.id, m.name, m.description, deepcopy(m.graph), deepcopy(m.layout),
        deepcopy(m.experiment), copy(m.extra), m.basedir)
    for (i, raw) in enumerate(edits)
        e = asdict(raw)
        op = string(get(e, "op", ""))
        stop(msg; hint = "", block = "") = fail("bad-edit", "Edit $i ($op): $msg"; hint, block)
        haskey(EDITOF, op) || stop("unknown edit \"$op\".";
            hint = (s = didyoumean(op, keys(EDITOF));
                isempty(s) ? "Edits: $(join((q.op for q in EDITS), ", "))." : s))
        spec = EDITOF[op]
        for k in spec.needs
            haskey(e, k) || stop("\"$k\" is missing."; hint = spec.doc)
        end
        for k in keys(e)
            k == "op" || k in spec.needs || k in spec.optional ||
                stop("unknown field \"$k\"."; hint = didyoumean(
                    k, [spec.needs;
                        spec.optional]))
        end
        try
            edit!(out, op, e, stop, strict)
        catch err
            err isa ArgumentError && stop(err.msg)
            rethrow()
        end
    end
    if strict
        for (i, raw) in enumerate(edits)
            e = asdict(raw)
            path = e["op"] == "add_block" ? string(e["id"]) :
                   e["op"] == "set" ? splitport(string(e["param"]))[1] : continue
            b = try
                blockat(out, path)
            catch
                continue
            end
            dd, ds = blockdef(b.type), Diagnostic[]
            dd === nothing && continue
            resolveparams(dd, b, path, out.basedir, ds)
            k = findfirst(q -> q.severity === :error, ds)
            k === nothing ||
                fail("bad-edit", "Edit $i ($(e["op"])): $(ds[k].message)"; block = path)
        end
    end
    place && placemissing!(out)
    return out
end

function needblock(m, path, stop)
    b = try
        blockat(m, path)
    catch
        nothing
    end
    b === nothing &&
        stop("there is no block \"$path\"."; hint = didyoumean(path, allpaths(m)))
    return b
end
function allpaths(m)
    sort!(String[joinpathid(p, k) for (p, g) in levels(m) for k in keys(g.blocks)])
end

function edit!(m::Model, op, e, stop, strict)
    if op == "add_block"
        id, type = string(e["id"]), string(e["type"])
        dd = blockdef(type)
        dd === nothing &&
            stop("there is no block type \"$type\"."; hint = likelyblocks(type))
        haskey(e, "at") && !(e["at"] isa AbstractVector && length(e["at"]) == 2) &&
            stop("\"at\" must be [x, y].")
        prms = asdict(get(e, "params", nothing))
        b = add_block!(m, id, type;
            name = haskey(e, "name") ? string(e["name"]) : freshname(m, id, dd.title),
            at = get(e, "at", nothing))
        for (k, v) in prms
            setchecked!(m, b, dd, id, k, v, stop, strict)
        end
    elseif op == "remove_block"
        needblock(m, string(e["id"]), stop)
        removeblock!(m, string(e["id"]))
    elseif op == "set"
        path, name = splitport(string(e["param"]))
        b = needblock(m, path, stop)
        dd = blockdef(b.type)
        dd === nothing &&
            stop("block type $(b.type) is not installed, so its parameters cannot be checked.")
        setchecked!(m, b, dd, path, name, e["value"], stop, strict)
    elseif op == "connect"
        a, z = splitport(string(e["from"])), splitport(string(e["to"]))
        ends = map((a, z)) do (path, name)
            needblock(m, path, stop)
            ps = portsat(m, path)
            ps === nothing && return (; name, label = name, kind = :signal, dir = :any)
            k = findfirst(q -> q.name == name, ps)
            k === nothing &&
                stop("$path has no port \"$name\"."; block = path, hint = porthint(name, ps))
            ps[k]
        end
        p, q = ends
        joinable(p.kind, q.kind) ||
            stop(
                "$(e["from"]) is $(article(kindname(p.kind))) and $(e["to"]) $(article(kindname(q.kind))).";
                hint = kindhint(p.kind, q.kind))
        if p.kind === :signal
            p.dir === :in && q.dir === :out &&
                stop("the direction is reversed: $(e["to"]) is the output.";
                    hint = "Use from: \"$(e["to"])\", to: \"$(e["from"])\".")
            p.dir === :in && stop("$(e["from"]) is an input; a wire starts at an output.")
            q.dir === :out && stop("$(e["to"]) is an output; a wire ends at an input.")
            prefix, tid = nestedid("", z[1])
            g = graphat(m, prefix)
            old = [w for w in values(g.wires) if w.to == (tid, z[2])]
            if !isempty(old)
                old[1].from == (nestedid("", a[1])[2], a[2]) && return
                get(e, "replace", false) == true || stop(
                    "$(e["to"]) is already driven by $(joinpathid(prefix, old[1].from[1])).$(old[1].from[2]).";
                    hint = "Set \"replace\": true, or add a Sum block to combine two signals.")
                foreach(w -> delete!(g.wires, w.id), old)
            end
        end
        connect!(m, string(e["from"]) => string(e["to"]))
    elseif op == "disconnect"
        haskey(e, "from") || haskey(e, "to") || stop("name \"from\", \"to\" or both.")
        n = 0
        for (prefix, g) in levels(m)
            for w in collect(values(g.wires))
                f(side, r) = !haskey(e, side) ||
                             string(joinpathid(prefix, r[1]), ".", r[2]) == e[side]
                f("from", w.from) && f("to", w.to) && (delete!(g.wires, w.id); n += 1)
            end
        end
        n > 0 || stop("no wire matches.")
    elseif op == "rename"
        needblock(m, string(e["id"]), stop).name = string(e["name"])
    elseif op == "move"
        needblock(m, string(e["id"]), stop)
        e["at"] isa AbstractVector && length(e["at"]) == 2 || stop("\"at\" must be [x, y].")
        m.layout[string(e["id"])] = merge(asdict(get(m.layout, string(e["id"]), nothing)),
            Dict{String, Any}("x" => e["at"][1], "y" => e["at"][2]))
    elseif op == "settings"
        for (k, v) in asdict(e["set"])
            k in SETTINGS || stop("there is no run setting \"$k\".";
                hint = (s = didyoumean(k, SETTINGS);
                    isempty(s) ? "Settings: $(join(SETTINGS, ", "))." : s))
            v === nothing ? delete!(m.experiment, k) : (m.experiment[k] = v)
        end
        merge!(m.experiment, merge(default_experiment(), m.experiment))
        try
            runoptions(m.experiment)
        catch err
            err isa ModelError ?
            stop(err.diagnostics[1].message; hint = err.diagnostics[1].hint) : rethrow()
        end
    elseif op == "describe"
        haskey(e, "name") && (m.name = string(e["name"]))
        haskey(e, "description") && (m.description = string(e["description"]))
    elseif op == "checks"
        e["set"] === nothing ? delete!(m.extra, "checks") :
        (parseexperiment(e["set"]); m.extra["checks"] = e["set"])
    elseif op == "arrange"
        arrange!(m)
    end
    return nothing
end

function porthint(name, ps)
    words = lowercase(name)
    i = findfirst(
        q -> occursin(words, lowercase(q.label)) ||
             (length(q.label) > 2 && occursin(lowercase(q.label), words)),
        ps)
    say(q) = q.label == q.name || isempty(q.label) ? q.name : "$(q.name) ($(q.label))"
    s = i === nothing ? didyoumean(name, [q.name for q in ps]) :
        "Did you mean $(ps[i].name)?"
    return (isempty(s) ? "" : s * " ") *
           "Inputs: $(join((say(q) for q in ps if q.dir === :in), ", ")). Outputs: $(join((say(q) for q in ps if q.dir === :out), ", "))."
end

function setchecked!(m, b, dd, path, name, v, stop, strict)
    k = findfirst(q -> String(q.name) == name, dd.params)
    k === nothing && stop("$(dd.type) has no parameter \"$name\".";
        block = path,
        hint = (s = didyoumean(name, [q.name for q in dd.params]);
            (isempty(s) ? "" : s * " ") *
            "Parameters: $(join((q.name for q in dd.params), ", "))."))
    v === nothing && (delete!(b.params, name); return)
    val = paramvalue(v)
    strict && try
        convertparam(dd.params[k], val, dd.params[k].unit, m.basedir)
    catch err
        err isa Union{ArgumentError, ModelError} || rethrow()
        stop("$path.$name: $(err isa ArgumentError ? err.msg : err.diagnostics[1].message)"; block = path)
    end
    b.params[name] = val
    return
end
function freshname(m, id, title)
    prefix, _ = nestedid("", id)
    used = try
        Set(b.name for b in values(graphat(m, prefix).blocks))
    catch
        Set{String}()
    end
    title in used || return title
    n = 2
    while "$title $n" in used
        n += 1
    end
    return "$title $n"
end

# ---------------------------------------------------------------- comparing two models

function valuetext(v)
    v === nothing ? "default" :
    v isa AbstractDict && haskey(v, "value") ?
    string(valuetext(v["value"]), " ", get(v, "unit", "")) :
    v isa AbstractDict ? "data" :
    v isa AbstractVector ?
    (length(v) == 1 ? valuetext(v[1]) :
     "[" * join(valuetext.(first(v, 6)), ", ") * (length(v) > 6 ? ", …]" : "]")) :
    v isa AbstractFloat && isinteger(v) && abs(v) < 1e15 ? string(Int(v)) : string(v)
end

"""
    comparemodels(a, b)

What changed from `a` to `b`, as a list of entries with a `kind`, a sentence and the `edits` that repeat it.
Changes that only affect the drawing are marked `cosmetic`.
"""
function comparemodels(a::Model, b::Model)
    out = Dict{String, Any}[]
    comparegraphs!(out, a, b, "", a.graph, b.graph)
    for k in sort!(collect(union(keys(a.experiment), keys(b.experiment))))
        x, y = get(a.experiment, k, nothing), get(b.experiment, k, nothing)
        x == y || change!(out,
            "setting",
            "setting:$k",
            "Run setting $k from $(valuetext(x)) to $(valuetext(y)).",
            Any[Dict{String, Any}("op" => "settings", "set" =>
                Dict{String, Any}(k => y))],
            false,
            "before",
            x,
            "after",
            y)
    end
    ca, cb = get(a.extra, "checks", nothing), get(b.extra, "checks", nothing)
    if ca != cb
        ds = ca === nothing || cb === nothing ?
             [Dict{String, Any}("change" => cb === nothing ? "removed" : "added",
            "message" => cb === nothing ? "All checks were removed." : "Checks were added.")] :
             compareexperiments(ca, cb)
        change!(out, "checks", "checks", join(String[d["message"] for d in ds], " "),
            Any[Dict{String, Any}("op" => "checks", "set" => cb)], false, "changes", ds)
    end
    (a.name, a.description) == (b.name, b.description) || change!(out,
        "described",
        "describe",
        "Changed the model's name or description.",
        Any[Dict{String, Any}("op" => "describe", "name" => b.name, "description" =>
            b.description)],
        true)
    # blocks first, then wires: the order in which the edits can be carried out
    rank = Dict("wire-removed" => 1, "block-removed" => 2,
        "block-added" => 3, "parameter" => 4, "wire-added" => 5)
    return out[sortperm(Int[get(rank, d["kind"], 6) for d in out]; alg = MergeSort)]
end
"A label inside a sentence: only its first letter becomes small, so that Kp stays Kp."
plainlabel(s) = isempty(s) ? s : lowercase(first(s)) * s[nextind(s, 1):end]
function change!(out::Vector{Dict{String, Any}}, kind::String, key::String, text::String,
        edits::Vector{Any}, cosmetic::Bool, @nospecialize(more...))
    d = Dict{String, Any}("kind" => kind, "key" => key, "text" => text,
        "edits" => edits, "cosmetic" => cosmetic)
    for i in 1:2:length(more)
        d[more[i]::String] = more[i + 1]
    end
    push!(out, d)
    return nothing
end
function placeof(m::Model, path)
    (l = get(m.layout, path, nothing);
        l isa AbstractDict ? Any[get(l, "x", 0), get(l, "y", 0)] : nothing)
end
function wiretext(prefix, w::Wire)
    string(joinpathid(prefix, w.from[1]), ".", w.from[2],
        " → ", joinpathid(prefix, w.to[1]), ".", w.to[2])
end
function wireedit(op::String, prefix, w::Wire)
    Dict{String, Any}(
        "op" => op, "from" => string(joinpathid(prefix, w.from[1]), ".", w.from[2]),
        "to" => string(joinpathid(prefix, w.to[1]), ".", w.to[2]))
end
"The edits that add a block with everything inside it."
function addingedits(b::Model, prefix::String, id::String, blk::Block)
    path = joinpathid(prefix, id)
    e = Dict{String, Any}("op" => "add_block", "id" => path, "type" => blk.type, "name" =>
        blk.name)
    isempty(blk.params) || (e["params"] = blk.params)
    placeof(b, path) === nothing || (e["at"] = placeof(b, path))
    es = Any[e]
    if blk.graph !== nothing
        for k in sort!(collect(keys(blk.graph.blocks)))
            append!(es, addingedits(b, path, k, blk.graph.blocks[k]))
        end
        for k in sort!(collect(keys(blk.graph.wires)))
            push!(es, wireedit("connect", path, blk.graph.wires[k]))
        end
    end
    return es
end
function comparegraphs!(out, a::Model, b::Model, prefix::String, g::Graph, h::Graph)
    for id in sort!(collect(union(keys(g.blocks), keys(h.blocks))))
        path = joinpathid(prefix, id)
        p, q = get(g.blocks, id, nothing), get(h.blocks, id, nothing)
        if p !== nothing && (q === nothing || p.type != q.type)
            change!(out, "block-removed", "block:$path",
                "Removed $(p.name) ($path, $(p.type)).",
                Any[Dict{String, Any}("op" => "remove_block", "id" => path)],
                false, "block", path)
        end
        if q !== nothing && (p === nothing || p.type != q.type)
            change!(
                out, "block-added", "block:$path", "Added $(q.name) ($path, $(q.type)).",
                addingedits(b, prefix, id, q), false, "block", path)
            continue
        end
        (p === nothing || q === nothing) && continue
        compareparams!(out, a, b, path, p, q)
        p.name == q.name ||
            change!(out, "renamed", "name:$path", "Renamed $(p.name) to $(q.name).",
                Any[Dict{String, Any}("op" => "rename", "id" => path, "name" => q.name)],
                true, "block", path)
        placeof(a, path) == placeof(b, path) || placeof(b, path) === nothing ||
            change!(out,
                "moved",
                "place:$path",
                "Moved $(q.name).",
                Any[Dict{String, Any}("op" => "move", "id" => path, "at" =>
                    placeof(b, path))],
                true,
                "block",
                path)
        p.graph === nothing || q.graph === nothing ||
            comparegraphs!(out, a, b, path, p.graph, q.graph)
    end
    swapped(id) = !haskey(g.blocks, id) || !haskey(h.blocks, id) ||
                  g.blocks[id].type != h.blocks[id].type
    wa, wb = Dict((w.from, w.to) => w for w in values(g.wires)),
    Dict((w.from, w.to) => w for w in values(h.wires))
    for k in sort!(collect(union(keys(wa), keys(wb))))
        w = haskey(wb, k) ? wb[k] : wa[k]
        ends = String[joinpathid(prefix, w.from[1]), joinpathid(prefix, w.to[1])]
        key = "input:$(ends[2]).$(w.to[2])"
        touches = swapped(w.from[1]) || swapped(w.to[1])
        if haskey(wa, k) && !haskey(wb, k)
            # removing a block removes its wires
            touches ||
                change!(out, "wire-removed", key, "Disconnected $(wiretext(prefix, w)).",
                    Any[wireedit("disconnect", prefix, w)], false, "blocks", ends)
        elseif !haskey(wa, k) || touches
            # new, or attached to a block that was replaced by another type under the same id
            change!(out, "wire-added", key, "Connected $(wiretext(prefix, w)).",
                Any[wireedit("connect", prefix, w)], false, "blocks", ends)
        end
    end
    return out
end
function compareparams!(out, a::Model, b::Model, path::String, p::Block, q::Block)
    dd = blockdef(q.type)
    for k in sort!(collect(union(keys(p.params), keys(q.params))))
        x, y = get(p.params, k, nothing), get(q.params, k, nothing)
        isequal(x, y) && continue
        i = dd === nothing ? nothing : findfirst(s -> String(s.name) == k, dd.params)
        spec = i === nothing ? nothing : dd.params[i]
        unit = spec === nothing || isempty(spec.unit) ? "" : " " * spec.unit
        same = spec !== nothing && try
            canonicalvalue(spec, x, a) == canonicalvalue(spec, y, b)
        catch
            false
        end
        say(v) = v === nothing && spec !== nothing ?
                 valuetext(jsonable(spec.default)) * unit :
                 valuetext(v) * (v isa AbstractDict ? "" : unit)
        change!(out,
            "parameter",
            "param:$path.$k",
            "$(q.name): $(spec === nothing ? k : plainlabel(spec.label)) from $(say(x)) to $(say(y)).",
            Any[Dict{String, Any}("op" => "set", "param" => "$path.$k", "value" => y)],
            same,
            "block",
            path,
            "param",
            k,
            "before",
            x,
            "after",
            y)
    end
end
function canonicalvalue(q, raw, m)
    (v = convertparam(q, raw === nothing ? q.default : raw, q.unit, m.basedir);
        v isa Profile ? v.digest : repr(v))
end
editsof(changes) = Any[e for c in changes for e in c["edits"]]

"""
    rebase(base, current, proposed)

Carry a proposal made on `base` over to `current`, which someone else has changed meanwhile. Changes to different
things are combined. Where both changed the same thing nothing is overwritten: the conflicts are returned.
"""
function rebase(base::Model, current::Model, proposed::Model)
    theirs, mine = comparemodels(base, current), comparemodels(base, proposed)
    conflicts = Dict{String, Any}[]
    clash(a, b, why) = push!(conflicts,
        Dict{String, Any}("mine" => a["text"], "theirs" => b["text"], "message" => why))
    touched(c) = String[get(c, "block", ""); get(c, "blocks", String[])]
    for a in mine, b in theirs

        a["cosmetic"] && b["cosmetic"] && continue
        if a["key"] == b["key"]
            a["edits"] == b["edits"] || clash(a, b, "Both changed the same thing.")
        elseif (a["kind"] == "block-removed" &&
                any(p -> p == a["block"] || startswith(p, a["block"] * "/"), touched(b))) ||
               (b["kind"] == "block-removed" &&
                any(p -> p == b["block"] || startswith(p, b["block"] * "/"), touched(a)))
            clash(a, b, "One removed a block that the other changed or connected.")
        end
    end
    isempty(conflicts) || return nothing, conflicts
    done = Set(b["key"] for b in theirs)
    fresh = [a for a in mine if !(a["key"] in done)]
    try
        return applyedits(current, editsof(fresh); place = false, strict = false), conflicts
    catch err
        err isa ModelError || rethrow()
        push!(conflicts,
            Dict{String, Any}("mine" => "", "theirs" => "", "message" =>
                err.diagnostics[1].message))
        return nothing, conflicts
    end
end

# ---------------------------------------------------------------- a compact text of a model

"""
    outline(model; focus="", depth=1)

The model as short text for people and language models: one line per block with the parameters that differ from
their defaults, then the wires. `focus` limits it to one block and its neighbours up to `depth` wires away.
"""
function outline(m::Model; focus::AbstractString = "", depth::Int = 1)
    io = IOBuffer()
    ex = m.experiment
    println(io, "model \"", m.name, "\"  revision ", first(mathdigest(m), 12))
    isempty(m.description) || println(io, "  ", oneline(m.description))
    println(io,
        "run 0 to ",
        valuetext(ex["tStop"]),
        " s, ",
        get(ex, "mode", "dynamic") == "dispatch" ?
        "energy dispatch every $(valuetext(get(ex, "dispatchInterval", 60))) s" :
        "$(ex["solver"]), reltol $(ex["reltol"])")
    prefix = isempty(focus) ? "" : nestedid("", focus)[1]
    show_ = nothing
    if !isempty(focus)
        needblock(m, focus, (msg; hint = "", block = "") -> fail("unknown-block", capital(msg); hint, block))
        g = graphat(m, prefix)
        show_ = Set([nestedid("", focus)[2]])
        for _ in 1:depth
            union!(show_, [w.to[1] for w in values(g.wires) if w.from[1] in show_],
                [w.from[1] for w in values(g.wires) if w.to[1] in show_])
        end
    end
    for (pre, g) in levels(m)
        isempty(focus) || pre == prefix || startswith(pre, focus) || continue
        ids = sort!([k
                     for k in keys(g.blocks)
                     if show_ === nothing || pre != prefix || k in show_])
        isempty(ids) && continue
        println(io, isempty(pre) ? "blocks" : "blocks in $pre")
        w1 = maximum(length(joinpathid(pre, k)) for k in ids)
        for k in ids
            b = g.blocks[k]
            dd = blockdef(b.type)
            ps = join(
                (string(p,
                     "=",
                     valuetext(b.params[p]),
                     (
                         i = dd === nothing ? nothing :
                             findfirst(q -> String(q.name) == p, dd.params);
                         i === nothing || isempty(dd.params[i].unit) ||
                         b.params[p] isa AbstractDict ? "" : " " * dd.params[i].unit))
                for p in sort!(collect(keys(b.params)))),
                "  ")
            println(io, "  ", rpad(joinpathid(pre, k), w1), "  ", rpad(b.type, 24),
                "  ", b.name == k ? "" : "\"$(b.name)\"  ", ps)
        end
        ws = sort!(
            [w
             for w in values(g.wires)
             if show_ === nothing || pre != prefix ||
                    (w.from[1] in show_ && w.to[1] in show_)];
            by = w -> (w.from, w.to))
        isempty(ws) || println(io, isempty(pre) ? "wires" : "wires in $pre")
        foreach(
            w -> println(io, "  ", joinpathid(pre, w.from[1]), ".", w.from[2],
                " -> ", joinpathid(pre, w.to[1]), ".", w.to[2]),
            ws)
    end
    c = get(m.extra, "checks", nothing)
    if c isa AbstractDict && isempty(focus)
        println(io, "checks")
        for q in get(c, "checks", [])
            println(io,
                "  ",
                get(q, "id", "?"),
                ": ",
                get(q, "kind", "?"),
                " ",
                get(q, "signal", get(q, "quantity", "")),
                " ",
                join(
                    ("$k=$(valuetext(q[k]))"
                    for k in ("target", "tolerance", "limit", "lower", "upper", "from", "to", "unit")
                    if haskey(q, k)),
                    " "))
        end
    end
    return String(take!(io))
end
