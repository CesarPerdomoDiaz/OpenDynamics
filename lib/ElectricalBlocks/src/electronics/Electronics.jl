"""
Electronics: transistors, amplifiers, logic and the usual parts of circuit simulators.
"""
module Electronics

include("../names.jl")
using ..Assemblies
using ..Converters: Enclosed, settings_inside
include("amplifiers.jl")
include("logic.jl")
include("timers.jl")
include("multiplier.jl")
include("optics.jl")
include("devices.jl")

# What is inside has the settings that are its fields, and the texts of the block around it.
for (outer, inner) in (
    (LogicGate, GateLogic), (LogicMemory, MemoryLogic), (Comparator, Decision),
    (ThresholdTimer, TimerLogic), (VoltageControlledOscillator, PhaseWave),
    (AnalogMultiplier, VoltageProduct), (LightEmittingDiode, DiodeLight),
    (Photodiode, LightCurrent), (GateThyristor, GateLatch))
    @eval settings(::Type{$inner}) = settings_inside($outer, $inner)
    @eval about(::Type{$inner}) = about($outer)
end

publish!(
    OperationalAmplifier, TransconductanceAmplifier, PushPullOutput, AnalogMultiplier,
    Comparator, LogicGate, LogicMemory, ThresholdTimer, VoltageControlledOscillator,
    Crystal, TemperatureResistor, LightEmittingDiode, Photodiode, Optocoupler,
    GateThyristor)

end
