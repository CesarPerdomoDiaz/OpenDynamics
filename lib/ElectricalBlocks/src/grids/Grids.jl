"""
Power stations and grids: machines for grid studies, exciters, governors, long lines, plant control.

All quantities are in per unit on the rating of the machine, times are in seconds.
"""
module Grids

include("../names.jl")
using LinearAlgebra: ColumnNorm, diagm, issuccess, lu, qr
include("pieces.jl")
include("elements.jl")
include("exciters.jl")
include("static.jl")
include("alternators.jl")
include("rectifiers.jl")
include("stabilisers.jl")
include("governors.jl")
include("machines.jl")
include("network.jl")
include("loadflow.jl")

publish!(LeadLag, Washout, LimitedIntegrator, ValueGate, ExciterSaturation, DCExciter,
    DCExciterPID, ACExciter, ACExciterPID, ACExciterFieldCurrent, ACExciterSelfFed,
    ACExciterControlled, ACExciterTerminalFed, ACExciterPowerStage, ACExciterPaths, StaticExciter,
    SourceControlledExciter, StaticExciterPaths, StaticExciterFeedforward,
    StaticExciterFieldCurrent, StaticExciterCompound, StaticExciterFieldVoltage,
    StaticExciterReference, StaticExciterDifferential, StaticExciterStages,
    SpeedStabiliser, DualStabiliser, SteamGovernor,
    SteamTurbineGovernor, HydroGovernor, LoadController, ClassicalMachine, TransientMachine,
    RoundRotorMachine, SalientPoleMachine, GridMachineMeter, GridNetwork)

end
