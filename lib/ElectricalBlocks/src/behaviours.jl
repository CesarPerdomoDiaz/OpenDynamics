# Blocks with terminals whose parts are driven by a signal block of their own, and how a circuit
# carries it along: which values it reads, what it drives, and in which order all are calculated.

"The behaviour of one block in a circuit."
struct Unit{W <: SignalBlock}
    name::String
    block::W
    x::UnitRange{Int}                # its states among those of the circuit
    z::UnitRange{Int}
    on::UnitRange{Int}               # its conditions
    reads::Vector{Tuple{Int, Int}}   # for each element of its inputs: input of the circuit and place, or 0 and a row of the network
    early::Vector{Bool}              # is the element needed for the outputs?
    ins::Vector{UnitRange{Int}}      # places of its inputs and outputs in `Work`
    outs::Vector{UnitRange{Int}}
    wanted::Bool                     # do the outputs of the circuit depend on it at once?
end

# ---------------------------------------------------------------- what a behaviour gets to see

"A part of a list of numbers, as one port."
struct Slot{T} <: AbstractVector{T}
    data::Vector{T}
    before::Int
    n::Int
end
Base.size(p::Slot) = (p.n,)
Base.IndexStyle(::Type{<:Slot}) = IndexLinear()
Base.@propagate_inbounds Base.getindex(p::Slot, i::Int) = p.data[p.before + i]
Base.@propagate_inbounds Base.getindex(p::Slot) = p.data[p.before + 1]
Base.@propagate_inbounds Base.setindex!(p::Slot, v, i::Int) = (p.data[p.before + i] = v)
Base.@propagate_inbounds Base.setindex!(p::Slot, v) = (p.data[p.before + 1] = v)
"All ports of one behaviour, used like the tuple of arrays that a simulator hands over."
struct Slots{T} <: AbstractVector{Slot{T}}
    data::Vector{T}
    ranges::Vector{UnitRange{Int}}
end
Base.size(p::Slots) = size(p.ranges)
Base.@propagate_inbounds function Base.getindex(p::Slots, i::Int)
    r = p.ranges[i]
    return Slot(p.data, first(r) - 1, length(r))
end
"Stands for the inputs in `start!`, where nothing is known yet."
struct Unread
    name::String
end
function Base.getindex(q::Unread, _...)
    error("the behaviour of $(q.name) reads an input in `start!`, where the circuit has not begun")
end

"The numbers of one evaluation: sources and gates of the network, inputs and outputs of all behaviours."
mutable struct Work{T}         # mutable, because Julia then stores it without a copy
    const sources::Vector{T}
    const gates::Vector{T}
    const ins::Vector{T}
    const outs::Vector{T}
    const desk::Circuits.Desk{T}     # for the laws of parts; their answers stand behind the sources
end
# One `Work` is kept for the next evaluation, so that none is allocated between events. If several
# threads use a block at the same time, each finds the place empty or takes what is there.
mutable struct Pool
    @atomic plain::Union{Nothing, Work{Float64}}
end
Pool() = Pool(nothing)
@inline function borrow(b, x, u)
    T = isempty(u) ? Float64 : eltype(eltype(u))
    S = promote_type(eltype(x), isconcretetype(T) ? T : Float64)
    return S === Float64 ? kept(b) : Work{S}(b)
end
@noinline function kept(b)
    s = @atomicswap b.pool.plain = nothing
    return s === nothing ? Work{Float64}(b) : s
end
giveback!(b, s::Work{Float64}) = (@atomic b.pool.plain = s; nothing)
giveback!(_, ::Work) = nothing
function Work{T}(b) where {T}
    return Work{T}(
        zeros(T, length(b.sources) + length(b.network.laws)), zeros(T, length(b.gates)),
        zeros(T, sum(w -> length(w.reads), b.units; init = 0)),
        zeros(T, sum(w -> sum(length, w.outs; init = 0), b.units; init = 0)),
        Circuits.Desk{T}(b.network))
end

# ---------------------------------------------------------------- one evaluation

# Calculate the sources and, if `full`, the gates and all inputs of the behaviours. Otherwise
# only what the outputs of the circuit depend on at once, and nothing else is read.
function sense!(s::Work, b, q, x, z, u, t, full)
    fill!(s.outs, 0)
    pick!(s.sources, full ? b.sources : b.readable, u)
    states = view(x, 1:Circuits.nstates(b.network))
    each_output!(s, b.units, b, q, states, x, z, u, t, full)
    Circuits.answers!(s.sources, b.network, q.joint, states, s.desk)
    full || return nothing
    pick!(s.gates, b.gates, u)
    relay!(s.gates, b.gates, s.outs)
    each_load!(s, b.units, b, q, states, u)
    return nothing
end
function pick!(values, places, u)
    for (i, (p, e)) in enumerate(places)
        values[i] = p > 0 ? u[p][e] : 0
    end
end
function relay!(values, places, outs)
    for (i, (p, e)) in enumerate(places)
        p < 0 && (values[i] = outs[e])
    end
end
function load!(s, w, b, q, states, u, early, full)
    k = isempty(w.ins) ? 0 : first(w.ins[1]) - 1
    for (i, (p, e)) in enumerate(w.reads)
        w.early[i] == early || continue
        s.ins[k + i] = p == 0 ? Circuits.rowtimes(q.C, q.D, e, states, s.sources) :
                       full || b.direct[p] ? u[p][e] : zero(eltype(s.ins))
    end
end

# The behaviours are of different types, so each function takes the first and calls itself with
# the rest. That way the compiler knows every type.
each_output!(s, ::Tuple{}, b, q, states, x, z, u, t, full) = nothing
function each_output!(s, units::Tuple, b, q, states, x, z, u, t, full)
    w = units[1]
    if full || w.wanted
        # What a behaviour reads at once may come through a law. It does not depend on any source
        # that is still missing, although the answers of other laws do.
        any(w.early) && Circuits.answers!(s.sources, b.network, q.joint, states, s.desk)
        load!(s, w, b, q, states, u, true, full)
        outputs!(Slots(s.outs, w.outs), w.block, view(x, w.x), view(z, w.z),
            Slots(s.ins, w.ins), t)
        relay!(s.sources, full ? b.sources : b.readable, s.outs)
    end
    return each_output!(s, Base.tail(units), b, q, states, x, z, u, t, full)
end
each_load!(s, ::Tuple{}, b, q, states, u) = nothing
function each_load!(s, units::Tuple, b, q, states, u)
    load!(s, units[1], b, q, states, u, false, true)
    return each_load!(s, Base.tail(units), b, q, states, u)
end
each_rates!(dx, ::Tuple{}, s, x, z, t) = nothing
function each_rates!(dx, units::Tuple, s, x, z, t)
    w = units[1]
    derivatives!(view(dx, w.x), w.block, view(x, w.x), view(z, w.z), Slots(s.ins, w.ins), t)
    return each_rates!(dx, Base.tail(units), s, x, z, t)
end
each_conditions!(on, ::Tuple{}, s, x, z, t) = nothing
function each_conditions!(on, units::Tuple, s, x, z, t)
    w = units[1]
    conditions!(view(on, w.on), w.block, view(x, w.x), view(z, w.z), Slots(s.ins, w.ins), t)
    return each_conditions!(on, Base.tail(units), s, x, z, t)
end
each_event!(x, ::Tuple{}, s, k, on, z, t) = nothing
function each_event!(x, units::Tuple, s, k, on, z, t)
    w = units[1]
    first(k) in w.on && event!(view(x, w.x), w.block, first(k) - first(w.on) + 1, on,
        view(z, w.z), Slots(s.ins, w.ins), t)
    return each_event!(x, Base.tail(units), s, k, on, z, t)
end
each_edge(::Tuple{}, s, x, z, t) = Inf
function each_edge(units::Tuple, s, x, z, t)
    w = units[1]
    return min(
        next_edge(w.block, view(x, w.x), view(z, w.z), Slots(s.ins, w.ins), t),
        each_edge(Base.tail(units), s, x, z, t))
end
each_balance(e, ::Tuple{}, s, x, z, t) = e
function each_balance(e, units::Tuple, s, x, z, t)
    w = units[1]
    d = balance(w.block, view(x, w.x), view(z, w.z), Slots(s.ins, w.ins), t)
    d === nothing || (e = (; supplied = e.supplied + d.supplied, lost = e.lost + d.lost,
        stored = e.stored + d.stored))
    return each_balance(e, Base.tail(units), s, x, z, t)
end

# ---------------------------------------------------------------- the order of calculation

"""
The behaviours of a circuit in the order in which their outputs can be calculated, which output of
the circuit depends at once on which of its inputs, and which sources the outputs may read. `rows`
has the rows of each output. One below zero is an output of a behaviour.
"""
function ordered(c, net, sources, before, rows, inputs)
    n0 = Circuits.nstates(net) + Circuits.nmemory(net) + 1      # one says whose turn it is
    found, ins, nx, nz, non = [], 0, n0, 1, 2          # two conditions belong to the valves
    for (name, b, (parts_, ports, outs)) in zip(c.names, c.blocks, before)
        w = behaviour(b)
        w === nothing && continue
        known, given = Dict(measures(b)), [p.name for p in outside(b)]
        reads, early, inranges, outranges = Tuple{Int, Int}[], Bool[], UnitRange{Int}[],
        UnitRange{Int}[]
        for (p, soon) in zip(inports(w), feedthrough(w))
            m = prod(p.size)
            if haskey(known, p.name)
                which, quantity = known[p.name]
                length(which) == m ||
                    fault("The behaviour of $name reads \"$(p.name)\" with " *
                          "$m values, but the block measures $(length(which)).")
                append!(reads,
                    (0, rowof(parts_ + k, quantity)) for k in vec(collect(which)))
            else
                i = ports + findfirst(==(p.name), given)
                append!(reads, (i, e) for e in 1:m)
            end
            append!(early, fill(soon, m))
            push!(inranges, (ins + 1):(ins + m))
            ins += m
        end
        for p in outports(w)
            push!(outranges, (outs + 1):(outs + prod(p.size)))
            outs += prod(p.size)
        end
        kx, kz, k = length(initial_continuous(w)), length(initial_discrete(w)),
        condition_count(w)
        push!(found,
            (; name, block = w, x = (nx + 1):(nx + kx), z = (nz + 1):(nz + kz),
                on = (non + 1):(non + k), reads, early, ins = inranges, outs = outranges))
        nx, nz, non = nx + kx, nz + kz, non + k
    end
    own(w) = [e for r in w.outs for e in r]
    # the sources that each drives, and the rows that it needs before it can say anything
    drives = [[j for (j, (p, e)) in enumerate(sources) if p < 0 && e in own(w)]
              for w in found]
    needs = [Int[e for ((p, e), soon) in zip(w.reads, w.early) if soon && p == 0]
             for w in found]
    asked = unique(filter(>(0), reduce(vcat, [rows; needs]; init = Int[])))
    table = Circuits.immediate(net; rows = asked)
    waits(b, a) = any(table[needs[b], drives[a]])           # b for what a drives
    order, left = Int[], collect(eachindex(found))
    while !isempty(left)
        k = findfirst(b -> !any(a -> waits(b, a), left), left)
        k === nothing &&
            throw(circle(found, left, waits, net, sources, needs, drives, table))
        push!(order, popat!(left, k))
    end
    # What one output depends on at once: sources, then the behaviours that drive them, then what
    # these read, and so on.
    function reach(rows)
        direct = fill(false, inputs)
        wanted = [any(-e in rows for e in own(w)) for w in found]
        queue, seen = filter(>(0), rows), Set{Int}()
        while true
            for k in findall(wanted)
                union!(queue, needs[k])
                for ((p, _), soon) in zip(found[k].reads, found[k].early)
                    soon && p > 0 && (direct[p] = true)
                end
            end
            fresh = [j for j in eachindex(sources) if !(j in seen) && any(table[queue, j])]
            union!(seen, fresh)
            for j in fresh
                p, e = sources[j]
                p > 0 ? (direct[p] = true) :
                (wanted[findfirst(w -> e in own(w), found)] = true)
            end
            isempty(fresh) && return direct, wanted
        end
    end
    each = reach.(rows)
    depends = Bool[direct[i] for (direct, _) in each, i in 1:inputs]
    wanted = [any(q -> q[2][k], each) for k in eachindex(found)]
    readable = [p > 0 ? (any(depends[:, p]) ? (p, e) : (0, 0)) :
                wanted[findfirst(w -> e in own(w), found)] ? (p, e) : (0, 0)
                for (p, e) in sources]
    units = Tuple(Unit(found[k]..., wanted[k]) for k in order)
    return units, depends, readable
end

"Two behaviours, or one with itself, that wait for each other."
function circle(found, left, waits, net, sources, needs, drives, table)
    b = left[1]
    path = [b]
    while true
        a = left[findfirst(q -> waits(b, q), left)]
        a in path && (b = a; break)
        push!(path, a)
        b = a
    end
    a = left[findfirst(q -> waits(b, q), left)]
    row, j = first((r, j) for r in needs[b] for j in drives[a] if table[r, j])
    part(k) = net.parts[k].name
    driven = findfirst(net.parts) do p
        return p.kind in (:V, :I) && p.k == j || p.law !== nothing && j in p.law.signals
    end
    what = isodd(row) ? "voltage" : "current"
    return Refusal(:circle,
        "The behaviour of $(found[b].name) needs the $what of $(part(cld(row, 2))) to calculate its outputs, and that depends at once on $(part(driven)), which $(a == b ? "it" : "the behaviour of $(found[a].name)") sets.",
        "Let the behaviour take that value from a state, or put an inductor or a capacitor between them.",
        [cld(row, 2), driven])
end
