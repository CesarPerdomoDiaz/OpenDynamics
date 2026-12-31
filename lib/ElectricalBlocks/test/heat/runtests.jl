# Heat and motion. Nearly every block is compared with an exact solution, worked out in the test.
using ElectricalBlocks, LinearAlgebra, Test
using ElectricalBlocks: Refusal, SignalBlock, TerminalBlock, inports, outports,
                        setting_values

include("../record.jl")
include("../host.jl")
include("byhand.jl")

include("test_heat.jl")
include("test_motion.jl")
include("test_friction.jl")
include("test_clutch.jl")
include("test_stop.jl")
include("test_magnetism.jl")
include("test_actuators.jl")
include("test_sensors.jl")
include("test_together.jl")
include("test_settings.jl")
