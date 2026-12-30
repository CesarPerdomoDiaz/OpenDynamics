"""
Electrical blocks as plain functions, for any simulator that is written in Julia.

- [`Circuits`](@ref): circuits with ideal switches, diodes and thyristors.
- `blocks()` lists the blocks, library by library. `T(name = value, ...)` makes one, and
  [`check`](@ref) tests it.
- The functions a simulator calls, such as `ElectricalBlocks.derivatives!`, are in
  `interface.jl`. They are not exported, because a simulator may have functions of the same name.
"""
module ElectricalBlocks

include("circuits/Circuits.jl")
using .Circuits
import .Circuits: derivatives!
for name in names(Circuits)
    @eval export $name
end

include("interface.jl")
include("settings.jl")
include("conventions.jl")
include("check.jl")
export blocks, check

include("signals/Signals.jl")
include("machines/Machines.jl")
include("grids/Grids.jl")
include("converters/Converters.jl")
include("threephase/ThreePhase.jl")
include("heat/Heat.jl")
include("electronics/Electronics.jl")
for T in CATALOGUE
    @eval using .$(library(T)): $(nameof(T))
    @eval export $(nameof(T))
end

end
