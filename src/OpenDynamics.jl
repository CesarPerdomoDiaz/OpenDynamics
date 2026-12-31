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

export loadflow, Model, Block, BlockDef, Diagnostic, ModelError, Profile, RunResult
export add_block!, connect!, setparam!, removeblock!, experiment!, loadmodel, savemodel,
       simulate, compile, check, samples, register_block!, param, port
export linearize, lqr, observergain
export applyedits, comparemodels, outline, arrange!
export verify, strength, explaincheck, sweep, findlimits, tune, fitdata, loadexperiment,
       parseexperiment

include("diagnostics.jl")
include("units.jl")
include("model.jl")
include("profiles.jl")
include("interface.jl")
include("flatten.jl")
include("physical.jl")
include("library.jl")
include("drawn.jl")
include("grids.jl")
include("compile.jl")
include("simulate.jl")
include("optional.jl")
include("linear.jl")
include("export.jl")
include("circuittext.jl")
include("verify.jl")
include("stability.jl")
include("robust.jl")
include("fit.jl")
include("edits.jl")
include("layout.jl")
include("plugins.jl")
include("bundle.jl")
include("blocks/control.jl")
include("blocks/logic.jl")
include("blocks/microgrid.jl")
include("blocks/generators.jl")
include("policy.jl")
include("dispatch.jl")
include("blocks/shaft.jl")
include("blocks/threephase.jl")
include("blocks/machines.jl")
include("blocks/drives.jl")
include("blocks/vehicle.jl")
include("blocks/grids.jl")
include("worker.jl")
include("service.jl")
include("guide.jl")
include("mcp.jl")
include("cli.jl")
include("precompile.jl")

function __init__()
    noop = (a...) -> nothing
    EMPTY_PROGRAM[] = wrap(Dict{Symbol, Any}(k => noop for k in PARTS), time_ns())
end

end
