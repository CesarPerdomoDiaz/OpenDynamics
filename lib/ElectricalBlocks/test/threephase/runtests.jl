# Three-phase networks. Every block is compared with phasors and symmetrical components that are
# worked out here in complex numbers, with a matrix exponential, or, for a converter, with an exact
# solution of each interval between two switchings.
using ElectricalBlocks, LinearAlgebra, Test
import ElectricalBlocks: inports, outports, feedthrough, sample_time, initial_continuous,
                         initial_discrete, outputs!, derivatives!, update!, settings, about
using ElectricalBlocks: SignalBlock, Port, Setting, About, Refusal

include("../record.jl")
include("../host.jl")
include("byhand.jl")

include("test_loads.jl")
include("test_lines.jl")
include("test_transformers.jl")
include("test_switches.jl")
include("test_variable.jl")
include("test_together.jl")
include("test_bridges.jl")
include("test_windings.jl")
include("test_modules.jl")
include("test_averages.jl")
include("test_settings.jl")
