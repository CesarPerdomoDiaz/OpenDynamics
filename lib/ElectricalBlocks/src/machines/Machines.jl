"""
Machines and drives: motors, generators, their sensors and their control.
"""
module Machines

include("../names.jl")
include("shaft.jl")
include("windings.jl")
include("synchronous.jl")
include("induction.jl")
include("brushless.jl")
include("measurements.jl")

publish!(Shaft, InductionMachine, PermanentMagnetMachine, SynchronousReluctanceMachine,
    HybridExcitationMachine, BrushlessMachine, MachineMeasurement, SlipMeasurement)

end
