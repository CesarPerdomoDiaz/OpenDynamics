"""
Three-phase networks and converters with a conductor for each phase.
"""
module ThreePhase

include("../names.jl")
using ..Assemblies
include("common.jl")
include("sources.jl")
include("loads.jl")
include("variable.jl")
include("lines.jl")
include("transformers.jl")
include("switches.jl")
include("bridges.jl")
include("modules.jl")
include("averages.jl")

publish!(ThreePhaseVoltageSource, ThreePhaseCurrentSource, ThreePhaseMeter, ThreePhaseRLC,
    ThreePhaseLoad, ThreePhaseRatedLoad, HarmonicFilter, ThreePhaseImpedance, ThreePhaseLine,
    ThreePhaseTransformer, EarthingTransformer, ThreePhaseSwitch, ThreePhaseBreaker,
    ThreePhaseFault, ThreePhaseBridge, ThreeLevelBridge, ViennaRectifier, DiodeRectifier,
    ThyristorBridge, ModularArm, ModularLeg, ModularConverter,
    AverageRectifier,
    ThreeWindingTransformer, PhaseShiftingTransformer, CoupledWindings, MulticonductorLine,
    ThreePhaseVariableLoad)

end
