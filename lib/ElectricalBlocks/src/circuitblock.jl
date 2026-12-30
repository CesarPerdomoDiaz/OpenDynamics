# A whole circuit as one signal block.
#
# Its continuous states are those of the network, then the memory of the network, which changes
# only at events. Its one discrete state is the time of the start.

"""
    CircuitBlock(circuit; outputs, largest_step)

A circuit as one block with inputs and outputs, for simulators without physical wires. The inputs
are the values of its sources and its gates, named like `"supply.voltage"` and `"valve.gate"`, in
the order in which the blocks were added. The outputs are the measured values that are asked for,
such as `("load.voltage", "coil.current")`; without a list, all there are.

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
    rows::Vector{Int}                # row of each output among voltages and currents
    sources::Vector{Int}             # input of each source, and of each gate
    gates::Vector{Int}
    direct::Vector{Bool}             # does an output depend on the input at once?
    readable::Vector{Int}            # like `sources`, with 0 where outputs must not read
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
CircuitBlock(::Checked, text, outputs, step) = assemble(readcircuit(text), outputs, step)

function assemble(c, outputs, step)
    allunique(outputs) || fault("An output is named twice.")
    net, sources, gates = network(c)
    known = Dict{String, Tuple{Int, String, String}}()
    k = 0
    for (name, b) in zip(c.names, c.blocks)
        for (m, (part, quantity)) in measures(b)
            known["$name.$m"] = quantity === :v ? (2(k + part) - 1, "V", "Voltage") :
                                (2(k + part), "A", "Current")
        end
        k += length(parts(b))
    end
    for q in outputs
        haskey(known, q) || fault("The circuit has no output \"$q\".",
            "It has " * join(measures(c), ", ") * ".")
    end
    rows = Int[known[q][1] for q in outputs]
    measured = [Port(q; unit = known[q][2],
                    help = "$(known[q][3]) of $(splitname(q)[1]), from its first terminal to the second")
                for q in outputs]
    inputs, table = inports(c), Circuits.immediate(net)
    direct = fill(false, length(inputs))
    for (j, i) in enumerate(sources)
        direct[i] |= any(table[rows, j])
    end
    readable = [direct[i] ? i : 0 for i in sources]
    return CircuitBlock(
        circuittext(c), outputs, step, net, inputs, measured, rows, sources,
        gates, direct, readable)
end
function Base.show(io::IO, b::CircuitBlock)
    print(io, "CircuitBlock(", length(b.network.parts), " parts, ", length(b.inputs),
        " inputs, ", length(b.outputs), " outputs)")
end

function about(::Type{CircuitBlock})
    About("Circuit", "Circuits",
        "A circuit with ideal switches, diodes and thyristors as one block.",
        "Kirchhoff's laws, with one set of equations for each position of the valves", "circuit")
end
function settings(::Type{CircuitBlock})
    return [
        Setting("circuit", :text, "circuit 1\n"; help = "The parts and their joints, as text"),
        Setting("outputs", :names, String[]; help = "The voltages and currents that are needed"),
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

"Some of the inputs as one vector of numbers. An input with the number 0 is not read and is zero."
struct Picked{T, U} <: AbstractVector{T}
    u::U
    ports::Vector{Int}
end
function Picked(u, ports)
    T = eltype(eltype(u))
    return Picked{isconcretetype(T) ? T : Float64, typeof(u)}(u, ports)
end
Base.size(p::Picked) = size(p.ports)
Base.@propagate_inbounds function Base.getindex(p::Picked{T}, i::Int) where {T}
    k = p.ports[i]
    return k == 0 ? zero(T) : convert(T, p.u[k][])::T
end

function divided(b::CircuitBlock, x)
    n = Circuits.nstates(b.network)
    return view(x, 1:n), view(x, (n + 1):length(x))
end
function outputs!(y, b::CircuitBlock, x, z, u, t)
    states, memory = divided(b, x)
    q, v = Circuits.position(b.network, memory), Picked(u, b.readable)
    for (i, row) in enumerate(b.rows)
        y[i][] = Circuits.rowtimes(q.C, q.D, row, states, v)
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
