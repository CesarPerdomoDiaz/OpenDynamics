# Which outputs depend at once on which inputs. A simulator orders its blocks by that.

# Forward voltages are left out, because they add only constants.
"The same circuit with values that have no pattern, so that no number is zero by coincidence."
function generic(c::Network)
    value(k) = 1 + mod(k * (sqrt(5) - 1) / 2, 1)
    # Ratios count as they are, because meters rest on them. A gain that is very large or small
    # counts as an ordinary one, or its effect would be taken for zero. Gyrators keep their
    # ratios to each other.
    sizes = [log(abs(p.val)) for p in c.parts if p.kind === :G]
    turns = exp(sum(sizes; init = 0.0) / max(1, length(sizes)))       # their geometric mean
    function plain(k, p)
        (p.kind === :T || isvalve(p) && p.val == 0) && return p.val
        p.kind === :G && return p.val / turns
        controlled(p) && 1e-3 < abs(p.val) < 1e3 && return p.val
        return controlled(p) ? copysign(value(k), p.val) : value(k)
    end
    parts = [Part(p.name, p.kind, p.a, p.b, plain(k, p), 0.0, p.k, p.c, p.d, p.x0)
             for (k, p) in enumerate(c.parts)]
    at = Dict(p.name => k for (k, p) in enumerate(c.parts))
    coupled = map(c.coupled) do ((one, two), M)
        i, j = at[one], at[two]
        (one, two) => M * sqrt(value(i) * value(j) / (c.parts[i].val * c.parts[j].val))
    end
    return unchecked(parts; coupled, steady = findall(c.steady))
end

"""
    immediate(circuit; rows, effort = 1e10)

A table of true and false: does the voltage (row 2k−1) or current (row 2k) of part k depend at
once on input j, in any position of the valves? It is read from the structure of the circuit and
holds for any values of its parts. Everything else reaches an output only through a state or an
event; gates always do. With `rows`, only these are asked for, and the others stay false.

No entry is missing, and none is needless, except in large circuits with gyrators or controlled
sources, where more may count as true. The positions are not all looked at, because there can
be too many: valves are decided one after the other, those first that matter most, and what
cannot depend whatever the rest does is left out. `effort` limits the work, counted roughly in
additions and multiplications; the default ends after some seconds however large the circuit is.
Entries that are still in doubt then count as true.
"""
function immediate(c::Network; rows = 1:(2length(c.parts)), effort = 1e10)
    isempty(c.laws) || return throughlaws(c, rows, effort)
    g = generic(c)
    found = falses(2length(c.parts), c.inputs)
    (isempty(rows) || c.inputs == 0) && return found
    # Valves in parallel, such as a switch and its diode, count as one if all or none of them
    # are ideal.
    ends = [(minmax(p.a, p.b), p.val == 0) for p in c.parts[c.valves]]
    places = unique(ends)
    of = Int[findfirst(==(q), places) for q in ends]
    n = length(places)
    any(p -> p.kind === :G || controlled(p), c.parts) &&
        return onebyone(c, g, of, n, rows, effort)
    search = Search(g, of, Dict{Any, Any}(), 0.0, effort)
    # what cannot depend in any position
    doubt = falses(size(found))
    for i in unique(rows), j in 1:(c.inputs)

        answer = possible(search, zeros(Int8, n), i, j)
        doubt[i, j] = answer !== false
    end
    # Most of what is true shows up in a few positions.
    function look!(closed)
        any(doubt) && search.work < effort / 3 || return
        q = possibly(g, Bool[closed[k] for k in of])
        q === nothing && return
        search.work += cost(q)
        isempty(q.conflict) && isempty(q.moving) || return
        for I in findall(doubt)
            abs(q.D[I]) > STRUCTURE && (found[I] = true; doubt[I] = false)
        end
    end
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
    for I in findall(doubt)
        found[I] = depends!(search, zeros(Int8, n), I[1], I[2])
    end
    return found
end

# A law passes on what a resistor would, and its answer depends on its signals. So it counts as a
# resistor with a source of current beside it, for any change of the signals. A source that is a
# function counts as a source of its own, which depends on whatever the quantities depend on that it
# reads.
function throughlaws(c, rows, effort)
    before = c.inputs
    parts = map(enumerate(c.parts)) do (k, p)
        haslaw(p) || return p
        input = before + findfirst(==(k), c.laws)
        p.kind === :FV && return source(p.name, p.a, p.b; input)
        p.kind === :FI && return currentsource(p.name, p.a, p.b; input)
        return resistor(p.name, p.a, p.b, p.val)
    end
    for (j, k) in enumerate(c.laws)
        p = c.parts[k]
        p.kind === :N &&
            push!(parts, currentsource(p.name * " answer", p.a, p.b; input = before + j))
    end
    g = unchecked(parts; c.coupled, steady = findall(c.steady))
    row((k, quantity)) = 2k - (quantity === :v)
    read = [row(q) for k in c.laws for q in c.parts[k].law.reads]
    table = immediate(g; rows = unique([rows; read]), effort)
    for (j, k) in enumerate(c.laws)
        c.parts[k].kind === :N && 2k in rows && (table[2k, before + j] = true)
    end
    # what the answer of each law depends on, until nothing is added any more
    needs = falses(length(c.laws), before)
    for (j, k) in enumerate(c.laws)
        needs[j, c.parts[k].law.signals] .= true
    end
    full(i) = table[i, 1:before] .|
              [any(table[i, before + j] && needs[j, n] for j in axes(needs, 1))
               for n in 1:before]
    for _ in c.laws, (j, k) in enumerate(c.laws), q in c.parts[k].law.reads
        needs[j, :] .|= full(row(q))
    end
    found = falses(2length(c.parts), before)
    for i in rows
        found[i, :] = full(i)
    end
    return found
end

# With gyrators and controlled sources a capacitor can be bound in ways that no loop shows, so the
# reasoning below does not hold. Such circuits are looked at in every position. If there are too
# many, an entry counts as true unless it stays zero whatever resistance the valves have, and
# whatever the capacitors and coils do.
function onebyone(c, g, of, n, rows, effort)
    found = falses(2length(c.parts), c.inputs)
    look!(D) = (found .|= abs.(D[:, 1:(c.inputs)]) .> STRUCTURE * max(1, maximum(abs, D)))
    if 2.0^n * 60.0 * (length(c.parts) + length(c.stores))^3 < effort
        for m in 0:(2 ^ n - 1), w in (c, g)       # their own values too, which may be a special case

            q = possibly(w, Bool[isodd(m >> (k - 1)) for k in of])
            q !== nothing && isempty(q.conflict) && isempty(q.moving) && look!(q.D)
        end
    else
        value(k) = 1 + mod(k * sqrt(2), 1)
        for w in (c, g)
            parts = map(enumerate(w.parts)) do (k, p)
                isvalve(p) || p.kind in (:C, :L) ? resistor(p.name, p.a, p.b, value(k)) : p
            end
            q = possibly(unchecked(parts), Bool[])
            q === nothing || !isempty(q.conflict) ? (found .= true) : look!(q.D)
        end
        for (k, p) in enumerate(c.parts)
            p.kind === :C && (found[2k - 1, :] .= false)
            p.kind === :L && (found[2k, :] .= false)
        end
    end
    found[setdiff(axes(found, 1), rows), :] .= false
    return found
end

mutable struct Search
    const network::Network
    const of::Vector{Int}            # the place of each valve
    const kept::Dict{Any, Any}       # what was calculated for a state of the places
    work::Float64
    const effort::Float64
end
"The equations of a position, or nothing if they have no solution."
function possibly(c, closed)
    try
        return Position(c, closed)
    catch e
        return e isa Refusal ? nothing : rethrow()
    end
end
"Roughly the work for the equations of one position."
cost(q::Position) = 60.0 * (size(q.C, 1) / 2 + size(q.A, 1))^3

# Can row i depend on input j while the places have the `state` 1 (open), 2 (closed) or 0
# (not decided)?
function depends!(s::Search, state, i, j)
    answer = possible(s, state, i, j)
    return answer isa Bool ? answer : anyway!(s, state, i, j, answer)
end
# The same from one calculation: `false` or `true` if that is certain, else the number of the
# place that matters most and should be decided next, or 0 if none matters. If the effort is
# spent, the answer is true.
function possible(s::Search, state, i, j)
    c, k = s.network, cld(i, 2)
    p = c.parts[k]
    # known without any calculation
    isodd(i) && p.kind in (:C, :V) && return p.kind === :V && p.k == j
    iseven(i) && p.kind in (:L, :I) && return p.kind === :I && p.k == j
    v = findfirst(==(k), c.valves)
    own = v === nothing ? 0 : state[s.of[v]]
    iseven(i) && own == 1 && return false
    isodd(i) && own == 2 && p.val == 0 && return false
    # Potentials: a coil that can end up without a path passes them on. Currents: it does not,
    # because its own is a state. Where parts without resistance form a loop, they share what
    # flows through it.
    potential = isodd(i) && !(p.kind === :R || own == 2)
    sharing = iseven(i) &&
              (p.kind in (:C, :V, :T) || isvalve(p) && p.val == 0)
    key = (copy(state), potential, sharing)
    s.work > s.effort && !haskey(s.kept, key) && return true
    b = get!(s.kept, key) do
        n = c.nodes + count(p -> p.kind in (:C, :V, :T), c.parts)
        s.work += 2.0n^3 + 100.0n * length(c.parts)
        bound(c, state[s.of], potential, sharing)
    end
    b === nothing && return false                    # no such position is ever taken
    w = iseven(i) && haskey(b.row, k) ? [Float64(q == b.row[k]) for q in 1:(b.n)] :
        vec(drop(p, b.n))
    s.work += 4.0b.n^2 + 10.0b.n * length(c.valves)
    y, back = b.F \ b.R[:, j], b.F' \ w
    all(isfinite, y) && all(isfinite, back) || return 0
    abs(dot(w, y)) > STRUCTURE || return false
    best, place = STRUCTURE, 0
    for (m, q) in enumerate(c.valves)
        state[s.of[m]] == 0 || continue
        d = vec(drop(c.parts[q], b.n))
        weight = abs(dot(d, y) * dot(d, back))
        weight > best && ((best, place) = (weight, s.of[m]))
    end
    return place
end
function anyway!(s, state, i, j, place)
    s.work > s.effort && return true                 # in doubt
    if place == 0                                    # none matters: any position will do
        for rest in (1, 2)
            closed = Bool[(q == 0 ? rest : q) == 2 for q in state]
            q = possibly(s.network, closed[s.of])
            q === nothing && continue
            s.work += cost(q)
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
            wire!(M, p.a, p.b, i)
            p.kind === :T && (wire!(M, p.c, p.d, i, -p.val); unite!(loose, p.c, p.d))
            p.kind === :V && (R[i, p.k] = -1.0)
            sharing && (p.kind === :C || isvalve(p)) && looped(k) && (M[i, i] += value(k))
            unite!(loose, p.a, p.b)
        elseif p.kind === :R || isvalve(p) && of[k] != 1
            conductor!(M, ends(p), ends(p), value(k))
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
