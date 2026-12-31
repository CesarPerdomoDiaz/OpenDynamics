# Exciters, stabilisers and governors, and the pieces they are made of.
using ElectricalBlocks, LinearAlgebra, Test
using ElectricalBlocks: Grids, Port, Setting, About
import ElectricalBlocks: inports, outports, feedthrough, settings, about, outputs!,
                         condition_count, initial_continuous, derivatives!, balance

include("../record.jl")
include("../host.jl")
include("exact.jl")

include("test_linear.jl")
include("test_limits.jl")
include("test_curves.jl")
include("test_editions.jl")
include("test_open_exciters.jl")
include("test_together.jl")

include("systems.jl")
include("test_loadflow.jl")
include("test_network.jl")
include("test_faults.jl")
include("test_machines.jl")
include("test_saturable.jl")
include("test_lines.jl")
include("test_modes.jl")
