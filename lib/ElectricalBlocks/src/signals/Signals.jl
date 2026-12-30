"""
Signals and control: pulses, transforms, filters, measurements and controllers.
"""
module Signals

include("../names.jl")
include("pulses.jl")
include("bridges.jl")
include("thyristors.jl")
include("transforms.jl")
include("measurements.jl")
include("lockedloops.jl")

publish!(PulseWidthModulator, BridgeModulator, ModuleModulator, ModulationWave,
    ThyristorPulses, ClarkeTransform, ParkTransform, AxesRotation, SymmetricalComponents,
    MultiphaseTransform, MovingAverage, RmsMeasurement, HarmonicMeasurement,
    DistortionMeasurement, PowerMeasurement, InstantaneousPower, SequenceMeasurement,
    PhaseLockedLoop)

end
