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
include("control.jl")
include("references.jl")
include("drives.jl")
include("switching.jl")

publish!(Shaft, InductionMachine, PermanentMagnetMachine, SynchronousReluctanceMachine,
    HybridExcitationMachine, BrushlessMachine, MachineMeasurement, SlipMeasurement,
    CurrentController, VoltageLimiter, CurrentReference, SpeedController, SynchronousControl,
    TorqueEstimator, RotorFluxObserver, InductionControl, ScalarControl, SixStepCommutation,
    HysteresisControl)

end
