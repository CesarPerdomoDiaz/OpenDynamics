# The scales against which zero is judged.
#
# A value is never exactly zero, so it has to be compared with something: the largest voltage or
# current of the run so far. One circuit can hold a line with 10 kV and a sensor with 1 mA, so
# every piece has scales of its own. A piece is what still hangs together when the reference and
# all parts with two sides, such as ideal transformers, are taken away.

"One side of a part: its number, and whether it is the second side."
const Side = Tuple{Int, Bool}

struct Piece
    slot::Int                    # place of its largest voltage in the memory, current after it; 0: none is kept
    conductance::Float64         # the largest of any resistor: turns voltages into currents
    forward::Float64             # the largest forward voltage
    capacitors::Vector{Int}      # among the states
    coils::Vector{Int}
    voltages::Vector{Int}        # inputs of its sources
    currents::Vector{Int}
    valves::Vector{Int}          # among the valves
    sides::Vector{Side}
    links::Vector{Tuple{Side, Int}}      # sides of parts whose other side is in the piece named second
end

"The nodes of a side."
nodes(p::Part, second) = second ? (p.c, p.d) : (p.a, p.b)

"""
The pieces of a circuit, and the piece of each valve and of each state. `offset` numbers of the
memory come before the scales. Only pieces in which something is judged keep any.
"""
function pieces(parts, n, stores, valves, offset)
    sides = Side[(k, s) for (k, p) in enumerate(parts)
                 for s in (false, true)
                 if !s || twosided(p)]
    ends = [nodes(parts[k], s) for (k, s) in sides]
    # reading a voltage joins nothing
    joins((k, s), (a, b)) = a > 0 && b > 0 && !(s && parts[k].kind in (:VV, :VI))
    group = groups(n, [e for (side, e) in zip(sides, ends) if joins(side, e)])
    # a side with both ends at the reference is a piece of its own
    label = [max(a, b) > 0 ? group[max(a, b) + 1] : -i for (i, (a, b)) in enumerate(ends)]
    labels = unique(label)
    of = Dict(side => findfirst(==(q), labels) for (side, q) in zip(sides, label))
    slot = offset + 1
    list = map(eachindex(labels)) do i
        own = [side for side in sides if of[side] == i]
        first_ = [k for (k, s) in own if !s]
        function among(all, kinds)
            [j
             for (j, k) in enumerate(all)
             if parts[k].kind in kinds && of[(k, false)] == i]
        end
        c, l, v = among(stores, (:C,)), among(stores, (:L,)), among(valves, (:S, :D, :H))
        kept = isempty(c) && isempty(l) && isempty(v) ? 0 : slot
        kept > 0 && (slot += 2)
        return Piece(kept,
            maximum((1 / parts[k].val for k in first_ if parts[k].kind === :R); init = 0.0),
            maximum((parts[k].vf for k in first_); init = 0.0), c, l,
            unique(Int[parts[k].k for k in first_ if parts[k].kind === :V]),
            unique(Int[parts[k].k for k in first_ if parts[k].kind === :I]), v, own,
            [((k, s), of[(k, !s)])
             for (k, s) in own
             if twosided(parts[k]) && of[(k, !s)] != i])
    end
    return list, Int[of[(k, false)] for k in valves], Int[of[(k, false)] for k in stores]
end

"Voltage and current of the second side, from those of the first."
function across(p::Part, v, i)
    g = p.val
    p.kind === :T && return v / g, -g * i
    p.kind === :G && return -g * i, v / g
    p.kind === :VV && return v / g, zero(i)
    p.kind === :VI && return i / g, zero(i)
    p.kind === :IV && return zero(v), v / g
    return zero(v), i / g
end
