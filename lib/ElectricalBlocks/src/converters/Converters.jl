"""
Power electronics: valves, converters, breakers, batteries and other sources.
"""
module Converters

include("../names.jl")
using ..Assemblies
include("bridges.jl")
include("dcconverters.jl")
include("switches.jl")
include("lines.jl")
include("transformers.jl")
include("drivers.jl")
include("programmed.jl")
include("enclosed.jl")
include("storage.jl")
include("hydrogen.jl")
include("solar.jl")
include("protection.jl")
include("loads.jl")
include("averaged.jl")
include("rails.jl")
include("controlled.jl")
include("limiter.jl")
include("cable.jl")

# What is inside has the settings that are its fields, and the texts of the block around it.
for (outer, inner) in (
    (Battery, BatteryCharge), (Supercapacitor, BranchVoltages), (FuelCell, FuelReaction),
    (Electrolyser, SplittingReaction), (SolarArray, CellCurrent), (Fuse, FuseHeat),
    (RelaySwitch, RelayContact), (ControlledLoad, LoadCurrent),
    (SupplyRail, RailVoltage), (VoltageControlledSwitch, ThresholdContact),
    (CurrentLimiter, LimitCurrents), (AverageDCConverter, MeanCell), (
    AverageBridge, MeanLegs))
    @eval settings(::Type{$inner}) = settings_inside($outer, $inner)
    @eval about(::Type{$inner}) = about($outer)
end

publish!(
    GatedValve, HalfBridge, FullBridge, AsymmetricBridge, OneQuadrantChopper, DCConverter,
    PositionSwitch, PositionGates, Breaker, Fault, SectionedLine, CoupledLinePair,
    SinglePhaseTransformer, TapChangingTransformer, GateDriver, ProgrammedSignal, Battery,
    TableBattery, Supercapacitor, FuelCell, Electrolyser, SolarArray, Fuse, RelaySwitch,
    ControlledLoad, AverageDCConverter, AverageBridge, PowerSensor, SupplyRail,
    DCBusbar, VoltageControlledSwitch, CurrentControlledSwitch, CurrentLimiter,
    WiredCable)

end
