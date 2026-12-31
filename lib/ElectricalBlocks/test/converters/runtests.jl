# Power electronics. Every block is compared with an exact solution written by hand from the
# equations of each interval, or with a formula from a book.
using ElectricalBlocks, LinearAlgebra, Test
import ElectricalBlocks: inports, outports, feedthrough, sample_time, initial_discrete,
                         outputs!, update!, settings, about
using ElectricalBlocks: SignalBlock, Port, Setting, About, Refusal

include("../record.jl")
include("../host.jl")
include("byhand.jl")

include("test_bridges.jl")
include("test_dcconverters.jl")
include("test_switches.jl")
include("test_lines.jl")
include("test_transformers.jl")
include("test_drivers.jl")
include("test_programmed.jl")
include("test_storage.jl")
include("test_hydrogen.jl")
include("test_solar.jl")
include("test_protection.jl")
include("test_loads.jl")
include("test_averaged.jl")
include("test_instants.jl")
include("test_rails.jl")
include("test_controlled.jl")
include("test_settings.jl")
