# A whole circuit as one signal block.
#
# Its continuous states are those of the network, then the memory of the network, which changes
# only at events. Its one discrete state is the time of the start.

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
can make a simulator see an algebraic loop that is not there.
"""
struct CircuitBlock <: SignalBlock
    circuit::String                  # as text, so that nothing can change it
    outputs::Vector{String}
    largest_step::Float64
    network::Network
    inputs::Vector{Port}
    measured::Vector{Port}
    rows::Vector{Vector{Int}}        # rows of each output among voltages and currents
    sources::Vector{Tuple{Int, Int}}      # input of each source and place in its array
    gates::Vector{Tuple{Int, Int}}
    direct::Vector{Bool}             # does an output depend on the input at once?
    readable::Vector{Tuple{Int, Int}}     # like `sources`, with 0 where outputs must not read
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
    net, sources, gates = network(c)
    known, k = Dict{String, Tuple}(), 0
    for (name, b) in zip(c.names, c.blocks)
        for (m, (which, quantity, help...)) in measures(b)
            size_ = which isa Integer ? () : size(which)
            row, unit, what = quantity === :v ? (1, "V", "Voltage") : (0, "A", "Current")
            text = isempty(help) ? "$what of $name, from the first node to the second" :
                   "$name: $(help[1])"
            known["$name.$m"] = (vec(collect(2(k .+ which) .- row)), size_, unit, text)
        end
        k += length(parts(b))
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
    inputs, table = inports(c),
    Circuits.immediate(net; rows = reduce(vcat, rows; init = Int[]))
    for ports in (inputs, measured)
        names = [p.name for p in ports]
        allunique(names) || fault(
            "Two inputs or outputs would both be called " *
            names[findfirst(q -> count(==(q), names) > 1, names)] * ".",
            "Rename a block.")
    end
    direct = fill(false, length(inputs))
    for (j, (i, _)) in enumerate(sources)
        direct[i] |= any(table[:, j])
    end
    readable = [direct[i] ? (i, e) : (0, 0) for (i, e) in sources]
    return CircuitBlock(
        circuittext(c), outputs, step, net, inputs, measured, rows, sources,
        gates, direct, readable)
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
function about(::Type{CircuitBlock})
    About("Circuit", "Circuits",
        "A circuit with ideal switches, diodes and thyristors as one block.",
        "Kirchhoff's laws, with one set of equations for each position of the valves", "circuit")
end
function settings(::Type{CircuitBlock})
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
largest_step(b::CircuitBlock) = b.largest_step
function initial_continuous(b::CircuitBlock)
    return [Circuits.initialstates(b.network); Circuits.initialmemory(b.network)]
end
initial_discrete(::CircuitBlock) = [0.0]
start!(x, z, ::CircuitBlock, u, t) = (z[1] = t; nothing)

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
    return view(x, 1:n), view(x, (n + 1):length(x))
end
function outputs!(y, b::CircuitBlock, x, z, u, t)
    states, memory = divided(b, x)
    q, v = Circuits.position(b.network, memory), Picked(u, b.readable)
    for (i, rows) in enumerate(b.rows), (e, row) in enumerate(rows)

        y[i][e] = Circuits.rowtimes(q.C, q.D, row, states, v)
    end
    return nothing
end
function derivatives!(dx, b::CircuitBlock, x, z, u, t)
    states, memory = divided(b, x)
    Circuits.derivatives!(dx, b.network, states, memory, Picked(u, b.sources))
    for i in (length(states) + 1):length(x)
        dx[i] = 0
    end
    return nothing
end

# One condition for each valve: should it conduct? The last one holds from just after the start.
# A simulator takes conditions that hold at the start as handled, and a gate may be on by then.
condition_count(b::CircuitBlock) = Circuits.nvalves(b.network) + 1
function conditions!(on, b::CircuitBlock, x, z, u, t)
    states, memory = divided(b, x)
    Circuits.conducts!(
        on, b.network, states, memory, Picked(u, b.sources), Picked(u, b.gates))
    on[condition_count(b)] = t > z[1]
    return nothing
end
function event!(x, b::CircuitBlock, k, on, z, u, t)
    states, memory = divided(b, x)
    Circuits.commutate!(states, memory, b.network, Picked(u, b.sources), Picked(u, b.gates))
    return nothing
end

"""
The power of the sources, the heat in resistances and forward voltages, and the energy in
capacitors and inductors.
"""
function balance(b::CircuitBlock, x, z, u, t)
    states, memory = divided(b, x)
    net, v = b.network, Picked(u, b.sources)
    q = Circuits.position(net, memory)
    supplied = lost = stored = zero(eltype(x)) + zero(eltype(v))
    for (k, p) in enumerate(net.parts)
        p.kind in (:C, :L, :T) && continue
        volts, amps = Circuits.branch(net, k, states, q, v)
        p.kind in (:V, :I) ? (supplied -= volts * amps) : (lost += volts * amps)
    end
    for j in eachindex(states), i in eachindex(states)

        stored += states[i] * net.E[i, j] * states[j] / 2
    end
    return (; supplied, lost, stored)
end
