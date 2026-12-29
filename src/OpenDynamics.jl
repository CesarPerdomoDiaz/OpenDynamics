"""
OpenDynamics: block-diagram modelling and simulation.

    using OpenDynamics
    m = loadmodel("examples/first_loop.od.json")
    r = simulate(m)
    r["plant.y"]
"""
module OpenDynamics

using Base64, Dates, LinearAlgebra, Random, SHA, Sockets
using FunctionWrappers: FunctionWrapper
using JSON
import SciMLBase
using SciMLBase: ODEFunction, ODEProblem, init, step!, add_tstop!
using OrdinaryDiffEqTsit5: OrdinaryDiffEqTsit5, Tsit5
using OrdinaryDiffEqLowOrderRK: RK4, Euler
using DiffEqBase: DEVerbosity
import SciMLLogging
using PrecompileTools: @setup_workload, @compile_workload

export Model, Block, BlockDef, Diagnostic, ModelError, Profile, RunResult
export add_block!, connect!, setparam!, removeblock!, experiment!, loadmodel, savemodel, simulate, compile, check, samples, register_block!, param, port
export linearize, lqr, observergain
export applyedits, comparemodels, outline, arrange!
export verify, strength, explaincheck, sweep, findlimits, tune, fitdata, loadexperiment, parseexperiment

include("diagnostics.jl")
include("units.jl")
include("model.jl")
include("profiles.jl")
include("blocks.jl")
include("flatten.jl")
include("physical.jl")
include("compile.jl")
include("simulate.jl")
include("optional.jl")
include("linear.jl")
include("export.jl")
include("verify.jl")
include("stability.jl")
include("robust.jl")
include("fit.jl")
include("edits.jl")
include("layout.jl")
include("plugins.jl")
include("bundle.jl")
include("../toolboxes/Control/control.jl")
include("../toolboxes/Control/more.jl")
include("../toolboxes/Microgrids/devices.jl")
include("../toolboxes/Microgrids/sources.jl")
include("../toolboxes/Microgrids/policy.jl")
include("../toolboxes/Microgrids/dispatch.jl")
include("../toolboxes/Drives/shaft.jl")
include("../toolboxes/Drives/threephase.jl")
include("../toolboxes/Drives/machines.jl")
include("../toolboxes/Drives/drives.jl")
include("../toolboxes/Drives/vehicle.jl")
include("worker.jl")
include("service.jl")
include("guide.jl")
include("mcp.jl")
include("cli.jl")
include("precompile.jl")

function __init__()
    noop = (a...) -> nothing
    EMPTY_PROGRAM[] = Program(VecFun(noop), VecFun(noop), VecFun(noop), VecFun(noop), VecFun(noop), ActFun(noop), 0.0)
end

end
