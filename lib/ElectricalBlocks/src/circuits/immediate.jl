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
    immediate(circuit; most = 12)

A table of true and false: does the voltage (row 2k−1) or current (row 2k) of part k depend at
once on input j, in any position of the valves? It is read from the structure of the circuit and
holds for any values of its parts. Everything else reaches an output only through a state or an
event; gates always do.

Valves in parallel, such as a switch and its diode, count as one if all or none of them are
ideal. With up to `most` of these
every position is looked at, so no entry is missing and none is needless. With more, a circuit
is examined whose valves all have a resistance. Then no entry is missing, but some may be
needless.
"""
function immediate(c::Network; most = 12)
    g = generic(c)
    ends = [(minmax(p.a, p.b), p.val == 0) for p in c.parts[c.valves]]
    places = unique(ends)
    length(places) > most && return possible(g)
    of = [findfirst(==(q), places) for q in ends]
    found = falses(2length(c.parts), c.inputs)
    for n in 0:(2 ^ length(places) - 1)
        q = Position(g, Bool[isodd(n >> (j - 1)) for j in of])
        isempty(q.conflict) && isempty(q.moving) || continue
        for j in 1:(c.inputs), i in axes(found, 1)

            found[i, j] |= abs(q.D[i, j]) > STRUCTURE
        end
    end
    return found
end

# All valves have a resistance. A coil divides voltages like one if it can end up without a path,
# and a capacitor divides currents if it can end up in a loop without resistance.
function possible(c::Network)
    ps, nn = c.parts, c.nodes
    paths = groups(nn, [(p.a, p.b) for p in ps if p.kind in (:R, :C, :V)])
    stuck(p) = paths[p.a + 1] != paths[p.b + 1]
    function looped(k)
        ends = Tuple{Int, Int}[]
        for (i, p) in enumerate(ps)
            i != k && (fixesvoltage(p, p.val == 0)) && push!(ends, (p.a, p.b))
            p.kind === :T && push!(ends, (p.c, p.d))
        end
        of = groups(nn, ends)
        return of[ps[k].a + 1] == of[ps[k].b + 1]
    end
    value(k) = 1 + mod(k * sqrt(2), 1)
    fixed = [k for (k, p) in enumerate(ps) if p.kind in (:C, :V, :T)]
    row = Dict(k => nn + j for (j, k) in enumerate(fixed))
    n = nn + length(fixed)
    M, R = zeros(n, n), zeros(n, c.inputs)
    for (k, p) in enumerate(ps)
        if p.kind === :R || isvalve(p) || p.kind === :L && stuck(p)
            conductor!(M, p, p, value(k))
        elseif haskey(row, k)
            i = row[k]
            pair!(M, p.a, i, 1.0)
            pair!(M, p.b, i, -1.0)
            p.kind === :T && (pair!(M, p.c, i, -p.val); pair!(M, p.d, i, p.val))
            p.kind === :V && (R[i, p.k] = 1.0)
            looped(k) && (M[i, i] -= value(k))
        elseif p.kind === :I
            add!(R, p.a, p.k, -1.0)
            add!(R, p.b, p.k, 1.0)
        end
    end
    found = trues(2length(ps), c.inputs)
    F = lu(M; check = false)
    y = issuccess(F) ? F \ R : fill(Inf, n, c.inputs)
    for (k, p) in enumerate(ps), j in 1:(c.inputs)

        v = maximum(abs, drop(p, n) * y[:, j:j]) > STRUCTURE
        found[2k - 1, j] = p.kind === :C ? false : p.kind === :V ? p.k == j : v
        found[2k, j] = p.kind === :L ? false :
                       p.kind === :I ? p.k == j :
                       haskey(row, k) ? abs(y[row[k], j]) > STRUCTURE : v
    end
    return found
end
