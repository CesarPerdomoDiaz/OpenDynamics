# A whole circuit as one signal block.
#
# Its continuous states are those of the network, then the memory of the network and whose turn it
# is among its two conditions, which change only at events, then those of the behaviours of its
# blocks. Its discrete states are the time of
# the start and those of the behaviours. How behaviours work is in behaviours.jl.

"""
    CircuitBlock(circuit; outputs, largest_step)

A circuit as one block with inputs and outputs, for simulators without physical wires. The inputs
are the values of its sources and its gates, called `supply_voltage` and `valve_gate`, in the order
in which the blocks were placed. The outputs are the measured values that are asked for, such as
`("load.voltage", "coil.current")`; they are called `load_voltage` and `coil_current`. Without a
list, all there are.

`largest_step` limits the steps of the solver, in seconds. A simulator looks at the diodes at the
end of each step only. A diode that conducts for a shorter time in between is missed, as near the
top of a sine. A sixtieth of a period is mostly enough, a thousandth finds nearly everything.

Choose only the outputs that are needed. They decide which inputs act at once, and a needless one
can make a simulator see an algebraic loop that is not there, unless it reads [`dependence`](@ref).
"""
struct CircuitBlock{U <: Tuple} <: SignalBlock
    circuit::String                  # as text, so that nothing can change it
    outputs::Vector{String}
    largest_step::Float64
    network::Network
    inputs::Vector{Port}
    measured::Vector{Port}
    rows::Vector{Vector{Int}}        # rows of each output among voltages and currents; below zero: number among the outputs of the behaviours
    sources::Vector{Tuple{Int, Int}}      # input of each source and place in its array
    gates::Vector{Tuple{Int, Int}}
    depends::Matrix{Bool}            # does the output (row) depend on the input (column) at once?
    direct::Vector{Bool}             # does any output?
    readable::Vector{Tuple{Int, Int}}     # like `sources`, with 0 where outputs must not read
    units::U                         # the behaviours, in the order of calculation
    pool::Pool
end
function CircuitBlock(c::Circuit; outputs = measures(c), largest_step = Inf)
    outputs isa AbstractString && (outputs = [outputs])
    outputs = collect(outputs)
    list = settings(CircuitBlock)
    for (s, v) in zip(list[2:3], (outputs, largest_step))
        accepts(s, v) || fault("\"$(s.name)\" is $v, but it has to be $(limits(s)).")
    end
    return assemble(c, String[q for q in outputs], Float64(largest_step))
end
function make(::Type{CircuitBlock}, text, outputs, step)
    return assemble(readcircuit(text), outputs, step)
end

function assemble(c, outputs, step)
    allunique(outputs) || fault("An output is named twice.")
    net, sources, gates, before = network(c)
    known = Dict{String, Tuple}()
    for (name, b, (k, _, n)) in zip(c.names, c.blocks, before)
        for (m, (which, quantity, help...)) in measures(b)
            size_ = which isa Integer ? () : size(which)
            _, unit, what = QUANTITIES[quantity]
            text = isempty(help) ? "$what of $name, from the first node to the second" :
                   "$name: $(help[1])"
            known["$name.$m"] = (
                vec(collect(rowof.(k .+ which, quantity))), size_, unit, text)
        end
        w = behaviour(b)
        for p in (w === nothing ? Port[] : outports(w))
            known["$name.$(p.name)"] = (-(n .+ (1:prod(p.size))), p.size, p.unit,
                "$name: $(p.help)")
            n += prod(p.size)
        end
    end
    for q in outputs
        haskey(known, q) || fault("The circuit has no output \"$q\".",
            "It has " * join(measures(c), ", ") * ".")
    end
    rows = Vector{Int}[known[q][1] for q in outputs]
    measured = map(outputs) do q
        _, size_, unit, help = known[q]
        Port(replace(q, '.' => '_'); size = size_, unit, help)
    end
    inputs = inports(c)
    for ports in (inputs, measured)
        names = [p.name for p in ports]
        allunique(names) || fault(
            "Two inputs or outputs would both be called " *
            names[findfirst(q -> count(==(q), names) > 1, names)] * ".",
            "Rename a block.")
    end
    units, depends, readable = ordered(c, net, sources, before, rows, length(inputs))
    b = CircuitBlock(
        circuittext(c), outputs, step, net, inputs, measured, rows, sources,
        gates, depends, vec(any(depends; dims = 1)), readable, units, Pool())
    # Used once here, so that it is compiled before the functions that call it. Otherwise Julia 1.10
    # lets the first of them call it by a slower way, which copies the whole block each time.
    isempty(units) || giveback!(b, kept(b))
    return b
end
function Base.show(io::IO, b::CircuitBlock)
    print(io, "CircuitBlock(", length(b.network.parts), " parts, ", length(b.inputs),
        " inputs, ", length(b.outputs), " outputs)")
end

const EXAMPLE = """
circuit 1
supply = CurrentSource
load = Resistor
join supply.n load.p
ground supply.p load.n
"""
function about(::Type{<:CircuitBlock})
    About("Circuit", "Circuits",
        "A circuit with ideal switches, diodes and thyristors as one block.",
        "Kirchhoff's laws, with one set of equations for each position of the valves", "circuit")
end
function settings(::Type{<:CircuitBlock})
    return [
        Setting("circuit", :text, EXAMPLE; help = "The blocks and their joints, as text"),
        Setting("outputs", :names, ["load.voltage"]; help = "The voltages and currents that are needed"),
        Setting("largest_step", :number, Inf; unit = "s", largest = Inf, POSITIVE...,
            help = "Longest step of the solver. A diode that conducts for a shorter time " *
                   "within one step is missed. A sixtieth of a period is mostly enough, a " *
                   "thousandth finds nearly everything")]
end

inports(b::CircuitBlock) = b.inputs
outports(b::CircuitBlock) = b.measured
feedthrough(b::CircuitBlock) = b.direct
dependence(b::CircuitBlock) = b.depends
function largest_step(b::CircuitBlock)
    return minimum(w -> largest_step(w.block), b.units; init = b.largest_step)
end
function initial_continuous(b::CircuitBlock)
    return reduce(vcat, (initial_continuous(w.block) for w in b.units);
        init = [Circuits.initialstates(b.network); Circuits.initialmemory(b.network); 0.0])
end
function initial_discrete(b::CircuitBlock)
    return reduce(vcat, (initial_discrete(w.block) for w in b.units); init = [0.0])
end
function start!(x, z, b::CircuitBlock, u, t)
    z[1] = t
    for w in b.units
        start!(view(x, w.x), view(z, w.z), w.block, Unread(w.name), t)
    end
    return nothing
end

"Some of the inputs as one vector of numbers. One with the number 0 is not read and is zero."
struct Picked{T, U} <: AbstractVector{T}
    u::U
    ports::Vector{Tuple{Int, Int}}
end
function Picked(u, ports)
    T = isempty(u) ? Float64 : eltype(eltype(u))
    return Picked{isconcretetype(T) ? T : Float64, typeof(u)}(u, ports)
end
Base.size(p::Picked) = size(p.ports)
Base.@propagate_inbounds function Base.getindex(p::Picked{T}, i::Int) where {T}
    k, e = p.ports[i]
    return k == 0 ? zero(T) : convert(T, p.u[k][e])::T
end

function divided(b::CircuitBlock, x)
    n = Circuits.nstates(b.network)
    return view(x, 1:n), view(x, (n + 1):(n + Circuits.nmemory(b.network)))
end
"The place of the state that says which of the two conditions has its turn."
turnplace(b) = Circuits.nstates(b.network) + Circuits.nmemory(b.network) + 1
const Plain = CircuitBlock{Tuple{}}       # without any behaviour, the functions are simple
"Is there more to calculate than sums, because parts have laws of their own?"
lawful(b) = !isempty(b.network.laws)

function outputs!(y, b::Plain, x, z, u, t)
    lawful(b) && return outputs_of!(y, b, x, z, u, t)
    states, memory = divided(b, x)
    q, v = Circuits.position(b.network, memory), Picked(u, b.readable)
    for (i, rows) in enumerate(b.rows), (e, row) in enumerate(rows)

        y[i][e] = Circuits.rowtimes(q.C, q.D, row, states, v)
    end
    return nothing
end
outputs!(y, b::CircuitBlock, x, z, u, t) = outputs_of!(y, b, x, z, u, t)
function outputs_of!(y, b, x, z, u, t)
    states, memory = divided(b, x)
    s, q = borrow(b, x, u), Circuits.position(b.network, memory)
    sense!(s, b, q, x, z, u, t, false)
    for (i, rows) in enumerate(b.rows), (e, row) in enumerate(rows)

        y[i][e] = row < 0 ? s.outs[-row] :
                  Circuits.rowtimes(q.C, q.D, row, states, s.sources)
    end
    return giveback!(b, s)
end

function derivatives!(dx, b::CircuitBlock, x, z, u, t)
    states, memory = divided(b, x)
    for i in (length(states) + 1):turnplace(b)
        dx[i] = 0
    end
    if b isa Plain && !lawful(b)
        Circuits.derivatives!(dx, b.network, states, memory, Picked(u, b.sources))
        return nothing
    end
    s, q = borrow(b, x, u), Circuits.position(b.network, memory)
    sense!(s, b, q, x, z, u, t, true)
    Circuits.derivatives!(dx, b.network, states, q, s.sources)
    each_rates!(dx, b.units, s, x, z, t)
    return giveback!(b, s)
end

# Two conditions say that the valves have to find a new position. They take turns: after each event
# that was due, the other one speaks. A simulator calls only for a condition that has changed since
# it last looked, and at one instant several blocks can have an event. If this circuit is due once
# more by then, the simulator sees that the other condition holds, and calls again.
#
# Nothing is due before the start is over. A simulator takes what holds at the start as handled,
# and a gate may be on by then. After these two come the conditions of the behaviours.
condition_count(b::CircuitBlock) = 2 + sum(w -> length(w.on), b.units; init = 0)
function announce!(on, b, x, due)
    first_ = iseven(tally(x[turnplace(b)]))
    on[1], on[2] = due && first_, due && !first_
    return nothing
end
function passturn!(x, b)
    x[turnplace(b)] = iseven(tally(x[turnplace(b)])) ? 1 : 0
    return nothing
end
function conditions!(on, b::Plain, x, z, u, t)
    lawful(b) && return conditions_of!(on, b, x, z, u, t)
    states, memory = divided(b, x)
    due = t > z[1] && Circuits.needs(
        b.network, states, memory, Picked(u, b.sources), Picked(u, b.gates))
    return announce!(on, b, x, due)
end
conditions!(on, b::CircuitBlock, x, z, u, t) = conditions_of!(on, b, x, z, u, t)
function conditions_of!(on, b, x, z, u, t)
    states, memory = divided(b, x)
    s, q = borrow(b, x, u), Circuits.position(b.network, memory)
    sense!(s, b, q, x, z, u, t, true)
    due = t > z[1] && Circuits.needs(b.network, states, memory, s.sources, s.gates)
    announce!(on, b, x, due)
    each_conditions!(on, b.units, s, x, z, t)
    return giveback!(b, s)
end

function event!(x, b::Plain, k, on, z, u, t)
    lawful(b) && return event_of!(x, b, k, on, z, u, t)
    states, memory = divided(b, x)
    v, gates = Picked(u, b.sources), Picked(u, b.gates)
    Circuits.needs(b.network, states, memory, v, gates) || return nothing
    Circuits.commutate!(states, memory, b.network, v, gates)
    return passturn!(x, b)
end
# The behaviours change first, one after the other, each with what the one before has left. Then the
# valves find their position. That can change what the behaviours see, so all take turns until
# nothing changes any more. A behaviour is asked for each of its conditions, not only for one that
# has changed, because it could have changed and come back unseen. A call for which nothing is left
# to do changes nothing.
event!(x, b::CircuitBlock, k, on, z, u, t) = event_of!(x, b, k, on, z, u, t)
function event_of!(x, b, k, on, z, u, t)
    states, memory = divided(b, x)
    s, now, before = borrow(b, x, u), fill(false, condition_count(b)), similar(x)
    look!() = sense!(s, b, Circuits.position(b.network, memory), x, z, u, t, true)
    due() = Circuits.needs(b.network, states, memory, s.sources, s.gates)
    look!()
    handled = due()
    for _ in 1:10
        before .= x
        for j in 3:length(now)
            each_conditions!(now, b.units, s, x, z, t)
            each_event!(x, b.units, s, j:j, now[j], z, t)
            look!()
        end
        if due()
            Circuits.commutate!(states, memory, b.network, s.sources, s.gates)
            look!()
        end
        isequal(x, before) || continue
        handled && passturn!(x, b)
        return giveback!(b, s)
    end
    throw(Refusal(:undecided,
        "The valves and what $(join((w.name for w in b.units), ", ")) $(length(b.units) == 1 ? "does" : "do") keep changing each other at t = $t.",
        "Give the behaviour a difference between on and off, or a delay.", Int[]))
end
next_edge(::Plain, x, z, u, t) = Inf
function next_edge(b::CircuitBlock, x, z, u, t)
    s = borrow(b, x, u)
    sense!(s, b, Circuits.position(b.network, divided(b, x)[2]), x, z, u, t, true)
    edge = each_edge(b.units, s, x, z, t)
    giveback!(b, s)
    return edge
end

"""
The power of the sources, the heat in resistances and forward voltages, and the energy in
capacitors and inductors, and the balances of the behaviours. A source that a behaviour drives
gives to the circuit what the behaviour counts as given away, so nothing counts twice.
"""
function balance(b::CircuitBlock, x, z, u, t)
    states, memory = divided(b, x)
    net, q = b.network, Circuits.position(b.network, memory)
    b isa Plain && !lawful(b) && return netbalance(net, q, states, Picked(u, b.sources))
    s = borrow(b, x, u)
    sense!(s, b, q, x, z, u, t, true)
    e = each_balance(netbalance(net, q, states, s.sources), b.units, s, x, z, t)
    giveback!(b, s)
    return e
end
function netbalance(net, q, states, v)
    supplied = lost = stored = zero(eltype(states)) + zero(eltype(v))
    for (k, p) in enumerate(net.parts)
        p.kind in (:C, :L, :T, :G) && continue
        volts, amps = Circuits.branch(net, k, states, q, v)
        p.kind in (:V, :I, :FV, :FI) || Circuits.controlled(p) ?
        (supplied -= volts * amps) :
        (lost += volts * amps)
    end
    for j in eachindex(states), i in eachindex(states)

        stored += states[i] * net.E[i, j] * states[j] / 2
    end
    return (; supplied, lost, stored)
end
