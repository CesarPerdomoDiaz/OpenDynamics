# Electronics. Amplifiers and logic are compared with circuits that are solved by hand.
using ElectricalBlocks, LinearAlgebra, Test
import ElectricalBlocks: inports, outports, feedthrough, sample_time, initial_discrete,
                         outputs!, update!, settings, about
using ElectricalBlocks: SignalBlock, Port, Setting, About, Refusal

include("../record.jl")
include("../host.jl")
include("../converters/byhand.jl")

include("test_amplifiers.jl")
include("test_logic.jl")
include("test_timers.jl")
include("test_devices.jl")
include("test_ports.jl")
