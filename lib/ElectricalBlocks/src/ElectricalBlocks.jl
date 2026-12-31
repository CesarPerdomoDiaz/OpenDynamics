"""
Electrical blocks as plain functions, for any simulator that is written in Julia.

- [`Circuit`](@ref) puts resistors, switches and other blocks with terminals together by names,
  and [`CircuitBlock`](@ref) makes one block of it. What happens inside is in the module
  [`Circuits`](@ref).
- `blocks()` lists the blocks, library by library. `T(name = value, ...)` makes one, and
  [`check`](@ref) tests it.
- The functions a simulator calls, such as `ElectricalBlocks.derivatives!`, are in
  `interface.jl`. They are not exported, because a simulator may have functions of the same name.
"""
module ElectricalBlocks

include("circuits/Circuits.jl")
using .Circuits
import .Circuits: derivatives!

include("interface.jl")
include("settings.jl")
include("conventions.jl")
include("sampled.jl")
include("due.jl")
include("curves.jl")
include("check.jl")
export blocks, check, Refusal

include("parts.jl")
include("circuit.jl")
include("circuitfile.jl")
include("behaviours.jl")
include("circuitblock.jl")
export Circuit, place!, join!, ground!, savecircuit, loadcircuit
publish!(Resistor, Capacitor, Inductor, CoupledInductors, IdealTransformer, Gyrator,
    VoltageControlledVoltageSource, VoltageControlledCurrentSource,
    CurrentControlledVoltageSource, CurrentControlledCurrentSource, VoltageSource,
    CurrentSource, IdealSwitch, IdealDiode, IdealThyristor, OpenEnd, CircuitBlock)

include("assembly.jl")
include("nonlinear.jl")
include("signals/Signals.jl")
include("machines/Machines.jl")
include("grids/Grids.jl")
include("converters/Converters.jl")
include("threephase/ThreePhase.jl")
include("heat/Heat.jl")
include("electronics/Electronics.jl")
for T in CATALOGUE
    parentmodule(T) === ElectricalBlocks || @eval using .$(library(T)): $(nameof(T))
    @eval export $(nameof(T))
end

end
