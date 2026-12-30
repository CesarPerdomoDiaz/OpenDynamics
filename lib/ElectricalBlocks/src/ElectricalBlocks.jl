"""
Electrical blocks as plain functions, for any block-diagram simulator that is written in Julia.

A circuit is put together by names and becomes one signal block with inputs and outputs:

    c = Circuit()
    add!(c, "supply", VoltageSource())
    add!(c, "valve", IdealSwitch())
    add!(c, "load", Resistor(4.0))
    join!(c, "supply.p", "valve.a")
    join!(c, "valve.b", "load.p")
    ground!(c, "supply.n", "load.n")
    b = CircuitBlock(c; outputs = ["load.voltage"])

The functions a simulator calls, such as `ElectricalBlocks.derivatives!`, are listed in
`interface.jl`. They are not exported, because a simulator may have functions of the same name.
What happens inside a circuit is in the module [`Circuits`](@ref).
"""
module ElectricalBlocks

include("circuits/Circuits.jl")
using .Circuits: Circuits, Network, Part, Refusal

export Circuit, add!, join!, ground!, CircuitBlock, savecircuit, loadcircuit, Refusal
export Resistor, Capacitor, Inductor, CoupledInductors, IdealTransformer, VoltageSource,
       CurrentSource, IdealSwitch, IdealDiode, IdealThyristor,
       OpenEnd

include("interface.jl")
include("settings.jl")
include("parts.jl")
include("circuit.jl")
include("circuitfile.jl")
include("circuitblock.jl")

end
