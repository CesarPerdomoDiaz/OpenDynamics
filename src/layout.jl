# Automatic layout. Agents and scripts build models without looking at them; people then have to read them.

# Outlines as the editor draws them (editor/src/route.ts).
function blocksize(m::Model, path, b::Block)
    dd = blockdef(b.type)
    l = asdict(get(m.layout, path, nothing))
    dd === nothing && return 80, 60
    ps = try
        portsat(m, path)
    catch
        nothing
    end
    ps === nothing && return 80, 60
    # a measured value is drawn if it is ticked or has a wire
    within, id = parentpath(path), leaf(path)
    wired = Set(e[2] for w in values(graphat(m, within).wires)
    for e in (w.from, w.to) if e[1] == id)
    ps = [q for q in ps if !q.probe || q.name in get(l, "shown", []) || q.name in wired]
    ni, no = count(q -> q.dir === :in, ps), count(q -> q.dir === :out, ps)
    tall(h) = max(h, 20 * (max(ni, no) + 1))
    dd.role === :bus && return Int(round(get(l, "w", 360))), 20
    dd.role in (:device, :ems) && return 160,
    max(80, 20 * (max(count(q -> q.dir === :in && q.kind === :signal, ps), no) + 2))
    s = dd.shape
    if s in ("physical", "terminal")
        n(dir, signal) = count(q -> q.dir === dir && (q.kind === :signal) == signal, ps)
        hang = s == "terminal"
        top, bottom = !hang && n(:in, false) > 0, !hang && n(:out, false) > 0
        return max(hang ? 80 : 100, 20 * ((top ? n(:in, true) : 0) + 1),
            20 * ((bottom ? n(:out, true) : 0) + 1)),
        max(hang ? 60 : 80,
            20 * (max(top ? n(:in, false) : n(:in, true), bottom ? n(:out, false) :
                                                     n(:out, true)) + 1))
    end
    return s == "ground" ? (40, 30) :
           s == "element" ? (80, 40) :
           s == "sum" && ni <= 3 ? (40, 40) :
           s == "bar" ? (10, tall(60)) :
           s in ("gain", "scope", "terminator") ? (60, tall(60)) :
           s == "port" ? (70, 40) :
           s == "subsystem" ? (140, tall(80)) :
           s == "note" ? (Int(round(get(l, "w", 220))), 60) :
           (rectwidth(ps, ni, no), tall(60))
end
"Wider than usual only if names that are cut would look the same, as `lettersOf` in route.ts decides."
function rectwidth(ps, ni, no)
    both, names(dir) = ni > 1 && no > 1, [q.label for q in ps if q.dir === dir]
    ni > 1 || no > 1 || return 80
    usual, sides = both ? 9 : 14, [names(dir) for (dir, n) in ((:in, ni), (:out, no)) if n > 1]
    alike(list) = !allunique(first(q, usual - 1) for q in list if length(q) > usual)
    n = any(alike, sides) ? min(22, maximum(length, Iterators.flatten(sides))) : usual
    return both ? 160 + 10ceil(Int, 1.1 * (n - 9)) : 130 + 10ceil(Int, 0.55 * (n - 14))
end

"Lay out every level of the diagram from scratch."
function arrange!(m::Model)
    foreach(((prefix, g),) -> arrangelevel!(m, prefix, g), levels(m))
    return m
end

"Give a place to blocks that have none. When no block of a level has one, the whole level is laid out."
function placemissing!(m::Model)
    for (prefix, g) in levels(m)
        without = [id
                   for id in sort!(collect(keys(g.blocks)))
                   if !haskey(m.layout, joinpathid(prefix, id))]
        isempty(without) && continue
        length(without) == length(g.blocks) && (arrangelevel!(m, prefix, g); continue)
        size_ = Dict(id => blocksize(m, joinpathid(prefix, id), b) for (id, b) in g.blocks)
        at(id) = (l = m.layout[joinpathid(prefix, id)];
            (Float64(get(l, "x", 0)), Float64(get(l, "y", 0))))
        while !isempty(without)
            placed(id) = !(id in without)
            # start with a block that touches one already placed
            k = something(
                findfirst(
                    id -> any(
                        w -> (w.from[1] == id && placed(w.to[1])) ||
                             (w.to[1] == id && placed(w.from[1])),
                        values(g.wires)),
                    without),
                1)
            id = without[k]
            w, h = size_[id]
            before = [q.from[1]
                      for q in values(g.wires) if q.to[1] == id && placed(q.from[1])]
            after = [q.to[1] for q in values(g.wires) if q.from[1] == id && placed(q.to[1])]
            others = [q for q in keys(g.blocks) if placed(q)]
            role(q) = (dd = blockdef(g.blocks[q].type); dd === nothing ? :block : dd.role)
            if !isempty(before) && role(before[1]) !== :bus
                a = argmax(q -> at(q)[1] + size_[q][1], before)
                x, y = at(a)[1] + size_[a][1] + 70, at(a)[2] + size_[a][2] / 2 - h / 2
            elseif !isempty(after) && role(after[1]) !== :bus
                a = argmin(q -> at(q)[1], after)
                x, y = at(a)[1] - w - 70, at(a)[2] + size_[a][2] / 2 - h / 2
            elseif !isempty([before; after])                  # a device on a bus
                a = first([before; after])
                x, y = at(a)[1], at(a)[2] + 100
            else
                x, y = minimum(at(q)[1] for q in others),
                maximum(at(q)[2] + size_[q][2] for q in others) + 60
            end
            onbus = !isempty([before; after]) && all(q -> role(q) === :bus, [before; after])
            clear(x, y) = all(
                q -> (p = at(q);
                    x + w + 20 <= p[1] || p[1] + size_[q][1] + 20 <= x ||
                        y + h + 35 <= p[2] || p[2] + size_[q][2] + 35 <= y),
                others)
            n = 0
            while !clear(x, y) && n < 500
                onbus ? (x += 20) : (y += 20)
                n += 1
            end
            m.layout[joinpathid(prefix, id)] = Dict{String, Any}(
                "x" => 10round(Int, x / 10), "y" => 10round(Int, y / 10))
            deleteat!(without, k)
        end
    end
    return m
end

# Signals run left to right in layers. Wires that close a loop are left out while the layers are formed.
function arrangelevel!(m::Model, prefix, g::Graph)
    isempty(g.blocks) && return
    ids = sort!(collect(keys(g.blocks)))
    defs = Dict(id => blockdef(g.blocks[id].type) for id in ids)
    role(id) = defs[id] === nothing ? :block : defs[id].role
    put(id, x, y; kw...) = (m.layout[joinpathid(prefix, id)] = merge(
        Dict{String, Any}(k => v
        for (k, v) in asdict(get(m.layout, joinpathid(prefix, id), nothing))
        if k in ("shown", "flip", "w")),
        Dict{String, Any}("x" => 10round(Int, x / 10), "y" => 10round(Int, y / 10)),
        Dict{String, Any}(String(k) => v for (k, v) in kw)))
    buses = [id for id in ids if role(id) === :bus]
    top = 0.0
    done = Set{String}()
    right = 0.0
    for bus in buses
        # what hangs on the bar: devices, and subsystems joined to it by a power wire
        devs = [id
                for id in ids
                if !(id in done) && role(id) !== :bus &&
                       any(
                           w -> (w.from == (bus, "bus") && w.to[1] == id) ||
                                (w.to == (bus, "bus") && w.from[1] == id),
                           values(g.wires))]
        order = Dict(:generator => 1, :grid => 2, :load => 3, :storage => 4, :drive => 5)
        sort!(devs;
            by = id -> (
                role(id) === :ems ? 9 :
                defs[id] === nothing ? 6 :
                get(order, get(defs[id].traits, :kind, :other), 6),
                id))
        x = 0.0
        for id in devs
            put(id, x, top + 100)
            push!(done, id)
            x += blocksize(m, joinpathid(prefix, id), g.blocks[id])[1] + 50
        end
        w = max(360, 20ceil(Int, (x - 50) / 20))
        put(bus, 0, top; w)
        push!(done, bus)
        right = max(right, w)
        top += 100 +
               maximum(
                   (blocksize(m, joinpathid(prefix, id), g.blocks[id])[2]
                   for id in devs); init = 0) + 100
    end
    rest = [id for id in ids if !(id in done) && role(id) !== :note]
    if isempty(buses)
        top = layered!(m, prefix, g, rest, defs, 0.0, 0.0, put)
    else
        # what feeds a device goes below the bus, what reads from it goes to the right
        feeds = Set{String}()
        while true
            more = [w.from[1]
                    for w in values(g.wires)
                    if w.from[1] in rest && !(w.from[1] in feeds) &&
                           (w.to[1] in feeds || w.to[1] in done)]
            isempty(more) && break
            union!(feeds, more)
        end
        layered!(m, prefix, g, [id for id in rest if !(id in feeds)],
            defs, right + 120.0, 0.0, put)
        top = layered!(
            m, prefix, g, [id for id in rest if id in feeds], defs, 0.0, top, put)
    end
    for id in ids
        role(id) === :note && (put(id, 0, top); top += 80)
    end
end

"Place blocks in columns from (x0, y0) on and return the y below them."
function layered!(m, prefix, g, rest, defs, x0, y0, put)
    isempty(rest) && return y0
    size_ = Dict(id => blocksize(m, joinpathid(prefix, id), g.blocks[id]) for id in rest)
    inside = Set(rest)
    succ = Dict(id => String[] for id in rest)
    for w in sort!(collect(values(g.wires)); by = w -> (w.from, w.to))
        w.from[1] in inside && w.to[1] in inside && w.from[1] != w.to[1] &&
            !(w.to[1] in succ[w.from[1]]) && push!(succ[w.from[1]], w.to[1])
    end
    pred0 = Dict(id => String[] for id in rest)
    foreach(a -> foreach(b -> push!(pred0[b], a), succ[a]), rest)
    # A measurement or a subtracted signal inside a loop is its feedback path, so the loop is opened there.
    num = Dict(id => i for (i, id) in enumerate(rest))
    loopof = Dict(rest[k] => i
    for (i, c) in enumerate(cycles([[num[b] for b in succ[a]] for a in rest])) for k in c)
    back = Set{Tuple{String, String}}()
    for w in values(g.wires)
        a, b = w.from[1], w.to[1]
        haskey(loopof, a) && get(loopof, b, 0) == loopof[a] || continue
        d = defs[b]
        d === nothing && continue
        i = d.type == "control.sum" ? tryparse(Int, w.to[2][2:end]) : nothing
        signs = string(get(g.blocks[b].params, "signs", "+-"))
        (d.category == "Controllers" && w.to[2] == "y") ||
        (i !== nothing && i <= length(signs) && signs[i] == '-') ? push!(back, (a, b)) :
        nothing
    end
    # depth first from the sources; an edge back to an open node closes a loop
    state, forward = Dict(id => 0 for id in rest), Dict(id => String[] for id in rest)
    visit(a) = (
        state[a] = 1; for b in succ[a]
            (state[b] == 1 || (a, b) in back) && continue
            push!(forward[a], b)
            state[b] == 0 && visit(b)
        end; state[a] = 2)
    source(id) = isempty(pred0[id])
    for id in sort(rest;
        by = id -> (!source(id), defs[id] !== nothing && defs[id].category != "Sources",
            -length(succ[id]), id))
        state[id] == 0 && visit(id)
    end
    pred = Dict(id => String[] for id in rest)
    foreach(a -> foreach(b -> push!(pred[b], a), forward[a]), rest)
    layer = Dict(id => 0 for id in rest)
    for _ in rest, a in rest, b in forward[a]
        layer[b] = max(layer[b], layer[a] + 1)
    end
    # a source sits next to what it feeds rather than in the first column
    for id in rest
        isempty(pred[id]) && !isempty(forward[id]) &&
            (layer[id] = max(0, minimum(layer[b] for b in forward[id]) - 1))
    end
    n = isempty(rest) ? 0 : maximum(values(layer))
    cols = [sort!([id for id in rest if layer[id] == k];
                by = id -> (isempty(forward[id]) ? 1 : 0, -length(succ[id]), id))
            for k in 0:n]
    rank = Dict(id => Float64(i) for c in cols for (i, id) in enumerate(c))
    center(v, id) = isempty(v) ? rank[id] : sum(rank[q] for q in v) / length(v)
    for sweep_ in 1:12, c in (isodd(sweep_) ? cols : reverse(cols))

        sort!(c; by = id -> center(isodd(sweep_) ? pred[id] : forward[id], id), alg = MergeSort)
        foreach(((i, id),) -> rank[id] = i, enumerate(c))
    end
    # rows: each block lines up with what feeds it, as far as its neighbours leave room
    mid = Dict{String, Float64}()
    x = 0.0
    for (k, c) in enumerate(cols)
        isempty(c) && continue
        want = [(ps = [mid[q] for q in pred[id] if haskey(mid, q)];
                    isempty(ps) ? NaN : sum(ps) / length(ps)) for id in c]
        last_ = -Inf
        for (i, id) in enumerate(c)
            h = size_[id][2]
            y = isnan(want[i]) ? (isinf(last_) ? 0.0 : last_ + h / 2) : want[i]
            y = max(y, last_ + h / 2)
            mid[id] = y
            last_ = y + h / 2 + 50
        end
        w = maximum(size_[id][1] for id in c)
        crossing_ = count(q -> any(b -> layer[b] >= k, forward[q]), Iterators.flatten(cols[1:k]))
        for id in c
            m.layout[joinpathid(prefix, id)] = Dict{String, Any}(
                "x" => x + (w - size_[id][1]) / 2, "y" => mid[id])
        end
        x += w + 60 + 10min(crossing_, 5)
    end
    # sources pulled right may still have to line up with what they feed
    for id in rest
        isempty(pred[id]) && length(forward[id]) == 1 || continue
        b = forward[id][1]
        y = mid[b]
        free = all(
            q -> q == id || abs(mid[q] - y) >= (size_[q][2] + size_[id][2]) / 2 + 40,
            cols[layer[id] + 1])
        free && (mid[id] = y)
    end
    low = minimum(mid[id] - size_[id][2] / 2 for id in rest)
    for id in rest
        put(id, x0 + m.layout[joinpathid(prefix, id)]["x"], y0 + mid[id] -
                                                            size_[id][2] / 2 - low)
    end
    return y0 + maximum(mid[id] + size_[id][2] / 2 for id in rest) - low + 80
end

"Faults a reader would notice: blocks on top of each other, and blocks without a place."
function layoutfaults(m::Model)
    out = String[]
    for (prefix, g) in levels(m)
        box = Dict{String, NTuple{4, Float64}}()
        for (id, b) in g.blocks
            l = get(m.layout, joinpathid(prefix, id), nothing)
            l isa AbstractDict ||
                (push!(out, "$(joinpathid(prefix, id)) has no place"); continue)
            w, h = blocksize(m, joinpathid(prefix, id), b)
            box[id] = (get(l, "x", 0), get(l, "y", 0), w, h)
        end
        ids = sort!(collect(keys(box)))
        for i in eachindex(ids), j in (i + 1):length(ids)

            a, b = box[ids[i]], box[ids[j]]
            a[1] < b[1] + b[3] && b[1] < a[1] + a[3] && a[2] < b[2] + b[4] &&
                b[2] < a[2] + a[4] &&
                push!(out, "$(joinpathid(prefix, ids[i])) and $(ids[j]) overlap")
        end
    end
    return out
end
