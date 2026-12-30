# Which outputs depend at once on which inputs. A simulator orders its blocks by that.

# Forward voltages are left out, because they add only constants.
"The same circuit with values that have no pattern, so that no number is zero by coincidence."
function generic(c::Network)
    value(k) = 1 + mod(k * (sqrt(5) - 1) / 2, 1)
    parts = [Part(p.name, p.kind, p.a, p.b,
                 p.kind === :T || isvalve(p) && p.val == 0 ? p.val : value(k), 0.0, p.k,
                 p.c, p.d, p.x0) for (k, p) in enumerate(c.parts)]
    at = Dict(p.name => k for (k, p) in enumerate(c.parts))
    coupled = map(c.coupled) do ((one, two), M)
        i, j = at[one], at[two]
        (one, two) => M * sqrt(value(i) * value(j) / (c.parts[i].val * c.parts[j].val))
    end
    return Network(parts; coupled, steady = findall(c.steady))
end

"""
    immediate(circuit; rows, effort = 2000)

A table of true and false: does the voltage (row 2k−1) or current (row 2k) of part k depend at
once on input j, in any position of the valves? It is read from the structure of the circuit and
holds for any values of its parts. Everything else reaches an output only through a state or an
event; gates always do. With `rows`, only these are asked for, and the others stay false.

No entry is missing, and none is needless. The positions are not all looked at, because there can
be too many: valves are decided one after the other, and what cannot depend whatever the rest
does is left out. Should that take more than `effort` calculations, entries still in doubt
count as true.
"""
function immediate(c::Network; rows = 1:(2length(c.parts)), effort = 2000)
    g = generic(c)
    found = falses(2length(c.parts), c.inputs)
    (isempty(rows) || c.inputs == 0) && return found
    asked = falses(size(found))
    asked[collect(rows), :] .= true
    # Valves in parallel, such as a switch and its diode, count as one if all or none of them
    # are ideal.
    ends = [(minmax(p.a, p.b), p.val == 0) for p in c.parts[c.valves]]
    places = unique(ends)
    of = Int[findfirst(==(q), places) for q in ends]
    n = length(places)
    function look!(closed)
        q = Position(g, Bool[closed[k] for k in of])
        isempty(q.conflict) && isempty(q.moving) || return
        for j in 1:(c.inputs), i in axes(found, 1)

            asked[i, j] && (found[i, j] |= abs(q.D[i, j]) > STRUCTURE)
        end
    end
    # Most of what is true shows up in a few positions.
    look!(falses(n))
    for k in 1:n
        look!(1:n .== k)
    end
    seed = UInt64(1)
    function coin()
        seed = seed * 0x5851f42d4c957f2d + 0x14057b7ef767814f      # Knuth's generator
        return isodd(seed >> 40)
    end
    for round in 1:(6n)          # a half, a quarter or an eighth closed: many closed ones are a short circuit
        look!([all(_ -> coin(), 1:mod1(round, 3)) for _ in 1:n])
    end
    # The rest is found or refuted by deciding the valves one after the other.
    search = Search(g, of, Dict{Any, Any}(), 0, effort)
    for j in 1:(c.inputs), i in axes(found, 1)

        asked[i, j] && !found[i, j] || continue
        found[i, j] = depends!(search, zeros(Int8, n), i, j)
    end
    return found
end

mutable struct Search
    const network::Network
    const of::Vector{Int}            # the place of each valve
    const kept::Dict{Any, Any}       # what was calculated for a state of the places
    steps::Int
    const effort::Int
end

# Can row i depend on input j while the places have the `state` 1 (open), 2 (closed) or 0
# (not decided)?
function depends!(s::Search, state, i, j)
    c, k = s.network, cld(i, 2)
    p = c.parts[k]
    # known without any calculation
    isodd(i) && p.kind in (:C, :V) && return p.kind === :V && p.k == j
    iseven(i) && p.kind in (:L, :I) && return p.kind === :I && p.k == j
    v = findfirst(==(k), c.valves)
    own = v === nothing ? 0 : state[s.of[v]]
    iseven(i) && own == 1 && return false
    isodd(i) && own == 2 && p.val == 0 && return false
    s.steps > s.effort && return true                # in doubt
    # Potentials: a coil that can end up without a path passes them on. Currents: it does not,
    # because its own is a state. Where parts without resistance form a loop, they share what
    # flows through it.
    potential = isodd(i) && !(p.kind === :R || own == 2)
    sharing = iseven(i) && (p.kind in (:C, :V, :T) || isvalve(p) && p.val == 0)
    b = get!(s.kept, (copy(state), potential, sharing)) do
        s.steps += 1
        bound(c, state[s.of], potential, sharing)
    end
    b === nothing && return false                    # no such position is ever taken
    w = iseven(i) && haskey(b.row, k) ? [Float64(q == b.row[k]) for q in 1:(b.n)] :
        vec(drop(p, b.n))
    y, back = b.F \ b.R[:, j], b.F' \ w
    all(isfinite, y) && all(isfinite, back) || return anyway!(s, state, i, j, 0)
    abs(dot(w, y)) > STRUCTURE || return false
    # The valve that matters most for this entry is decided next.
    best, place = STRUCTURE, 0
    for (m, q) in enumerate(c.valves)
        state[s.of[m]] == 0 || continue
        d = vec(drop(c.parts[q], b.n))
        weight = abs(dot(d, y) * dot(d, back))
        weight > best && ((best, place) = (weight, s.of[m]))
    end
    return anyway!(s, state, i, j, place)
end
function anyway!(s, state, i, j, place)
    if place == 0                                    # none matters: any position will do
        s.steps += 2
        for rest in (1, 2)
            closed = Bool[(q == 0 ? rest : q) == 2 for q in state]
            q = Position(s.network, closed[s.of])
            isempty(q.conflict) && isempty(q.moving) || continue
            abs(q.D[i, j]) > STRUCTURE && return true
        end
        place = findfirst(==(0), state)
        place === nothing && return false
    end
    for choice in (2, 1)
        next = copy(state)
        next[place] = choice
        depends!(s, next, i, j) && return true
    end
    return false
end

# Nodal analysis with every valve that is not decided as a resistance. Whatever such a valve
# does later, no dependence can appear that is not there already. Nothing is returned if the
# valves that are closed join the ends of a voltage source.
function bound(c::Network, state, potential, sharing)
    ps, nn = c.parts, c.nodes
    of = Dict(k => state[j] for (j, k) in enumerate(c.valves))
    ideal(k) = isvalve(ps[k]) && ps[k].val == 0
    joint(g, p) = g[p.a + 1] == g[p.b + 1]
    unite!(g, a, b) = (
        x = g[a + 1]; y = g[b + 1]; x == y || replace!(g, max(x, y) => min(x, y)))
    # a voltage source whose ends are joined by closed valves and other sources
    shorted = collect(0:nn)
    for (k, p) in enumerate(ps)
        ideal(k) && of[k] == 2 && unite!(shorted, p.a, p.b)
    end
    for p in ps
        p.kind === :V || continue
        joint(shorted, p) && return nothing
        unite!(shorted, p.a, p.b)
    end
    # parts that fix a voltage, without those whose ends are fixed by others already
    fixed, wires = findall(p -> p.kind === :V, ps), collect(0:nn)
    foreach(k -> unite!(wires, ps[k].a, ps[k].b), fixed)
    for wanted in (:valve, :C), (k, p) in enumerate(ps)

        (wanted === :C ? p.kind === :C : ideal(k) && of[k] == 2) || continue
        sharing || !joint(wires, p) || continue
        push!(fixed, k)
        unite!(wires, p.a, p.b)
    end
    append!(fixed, findall(p -> p.kind === :T, ps))
    # may the part end up in a loop without resistance?
    function looped(k)
        ends = [(p.a, p.b)
                for (i, p) in enumerate(ps)
                if i != k && (p.kind in (:C, :V, :T) || ideal(i) && of[i] != 1)]
        append!(ends, (p.c, p.d) for p in ps if p.kind === :T)
        return joint(groups(nn, ends), ps[k])
    end
    # what conducts for certain, then with the coils, then with the valves that may close
    sure = collect(0:nn)
    for (k, p) in enumerate(ps)
        (p.kind in (:R, :C, :V) || isvalve(p) && of[k] == 2) && unite!(sure, p.a, p.b)
    end
    held = copy(sure)
    for p in ps
        p.kind === :L && unite!(held, p.a, p.b)
    end
    value(k) = 1 + mod(k * sqrt(2), 1)
    row = Dict(k => nn + j for (j, k) in enumerate(fixed))
    n = nn + length(fixed)
    M, R, loose = zeros(n, n), zeros(n, c.inputs), collect(0:nn)
    for (k, p) in enumerate(ps)
        if haskey(row, k)
            i = row[k]
            pair!(M, p.a, i, 1.0)
            pair!(M, p.b, i, -1.0)
            p.kind === :T && (pair!(M, p.c, i, -p.val); pair!(M, p.d, i, p.val))
            p.kind === :V && (R[i, p.k] = 1.0)
            sharing && p.kind !== :V && p.kind !== :T && looped(k) && (M[i, i] -= value(k))
            unite!(loose, p.a, p.b)
        elseif p.kind === :R || isvalve(p) && of[k] != 1
            conductor!(M, p, p, value(k))
            unite!(loose, p.a, p.b)
        elseif potential &&
               (p.kind === :L && !joint(sure, p) || isvalve(p) && !joint(held, p))
            # A coil without a path, or an open valve, brings a potential to the side that has
            # none of its own. It does not act back on a side that is joined to the reference.
            for (a, b) in ((p.a, p.b), (p.b, p.a))
                sure[a + 1] == 0 && continue
                add!(M, a, a, value(k))
                add!(M, a, b, -value(k))
            end
            unite!(loose, p.a, p.b)
        elseif p.kind === :I
            add!(R, p.a, p.k, -1.0)
            add!(R, p.b, p.k, 1.0)
        end
    end
    # A piece that nothing joins to the reference: the choice of its potential does not matter
    # for currents.
    for q in unique(loose)
        q == 0 || (M[q, q] += value(q))
    end
    F = lu(M; check = false)
    issuccess(F) || (F = lu(M + 1e-7 * Diagonal(value.(1:n)); check = false))
    return (; F, R, row, n)
end
