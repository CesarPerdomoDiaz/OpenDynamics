"""
Power stations and grids: machines for grid studies, exciters, governors, long lines, plant control.

All quantities are in per unit on the rating of the machine, times are in seconds.
"""
module Grids

include("../names.jl")
using LinearAlgebra: ColumnNorm, Symmetric, cholesky, diagm, eigen, eigmin, issuccess, lu,
                     qr
using ..Assemblies: Assembly, add!, ammeter!, impedance!, node!, voltmeter!
include("pieces.jl")
include("elements.jl")
include("exciters.jl")
include("static.jl")
include("alternators.jl")
include("rectifiers.jl")
include("stabilisers.jl")
include("governors.jl")
include("machines.jl")
include("saturable.jl")
include("several.jl")
include("elimination.jl")
include("network.jl")
include("loadflow.jl")
include("modes.jl")
include("waves.jl")
include("wires.jl")
include("lines.jl")
include("flowsource.jl")
include("simple.jl")

publish!(LeadLag, Washout, LimitedIntegrator, ValueGate, ExciterSaturation, DCExciter,
    DCExciterPID, ACExciter, ACExciterPID, ACExciterFieldCurrent, ACExciterSelfFed,
    ACExciterControlled, ACExciterTerminalFed, ACExciterPowerStage, ACExciterPaths, StaticExciter,
    SourceControlledExciter, StaticExciterPaths, StaticExciterFeedforward,
    StaticExciterFieldCurrent, StaticExciterCompound, StaticExciterFieldVoltage,
    StaticExciterReference, StaticExciterDifferential, StaticExciterStages,
    SpeedStabiliser, DualStabiliser, SteamGovernor,
    SteamTurbineGovernor, HydroGovernor, LoadController, ClassicalMachine, TransientMachine,
    RoundRotorMachine, SalientPoleMachine, SaturableMachine,
    RoundRotorMachines, GridMachineMeter, GridNetwork,
    TravellingWaveLine, OverheadLine, LoadFlowSource, DroopGenerator, MechanicalPower,
    FieldWindingScale)

end
