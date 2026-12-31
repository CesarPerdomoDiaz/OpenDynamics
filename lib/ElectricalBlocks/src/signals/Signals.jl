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
include("waves.jl")
include("sourcewaves.jl")
include("logic.jl")
include("filters.jl")
include("controllers.jl")
include("convertercontrol.jl")
include("gridmeasurements.jl")
include("solarcontrol.jl")
include("renewables.jl")

publish!(PulseWidthModulator, BridgeModulator, ModuleModulator, ModulationWave,
    ThyristorPulses, ClarkeTransform, ParkTransform, AxesRotation, SymmetricalComponents,
    MultiphaseTransform, MovingAverage, RmsMeasurement, HarmonicMeasurement,
    DistortionMeasurement, PowerMeasurement, InstantaneousPower, SequenceMeasurement,
    PhaseLockedLoop, ThreePhaseSine, ProgrammedThreePhase, StairGenerator, SourceWave,
    WaveVoltageSource, WaveCurrentSource, SampleAndHold,
    SetResetFlipFlop, ShiftRegister, Counter, ChangeDetector, Monostable, OnOffDelay,
    VariableLowPass, SampledLowPass, VariableSecondOrderFilter, WrappedIntegrator,
    SampledWrappedIntegrator, RSTController, SmithPredictor, AdaptiveController,
    SlidingModeController, DCConverterController, ThyristorVoltageController,
    CycloconverterController, RectifierController, PhasorMeasurement, ImpedanceScan,
    SolarPlantController, WindTurbine, PitchController, PowerTracker, IslandingDetection,
    GridFormingController)

end
