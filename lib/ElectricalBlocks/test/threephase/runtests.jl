# Three-phase networks. Every block is compared with phasors and symmetrical components that are
# worked out here in complex numbers, or with a matrix exponential.
using ElectricalBlocks, LinearAlgebra, Test
using ElectricalBlocks: Refusal, inports, outports, parts, terminals

include("../record.jl")
include("../host.jl")
include("byhand.jl")

include("test_loads.jl")
include("test_lines.jl")
include("test_transformers.jl")
include("test_switches.jl")
include("test_together.jl")
include("test_settings.jl")
