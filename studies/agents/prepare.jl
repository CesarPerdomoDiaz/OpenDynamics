using OpenDynamics, JSON
include("reference.jl"); const R = Reference
ws = ARGS[1]
m = loadmodel(ARGS[2] * "/examples/control/motor-speed.od.json"); m.name = "Motor"; m.description = ""; delete!(m.extra, "checks")
ok = simulate(m)
setparam!(m, "load.final", -0.05)
m = applyedits(m, [Dict{String,Any}("op" => "add_block", "id" => "hold", "type" => "control.unit_delay", "name" => "Output register", "params" => Dict("Ts" => 0.01)), Dict{String,Any}("op" => "connect", "from" => "pi.u", "to" => "hold.u"), Dict{String,Any}("op" => "connect", "from" => "hold.y", "to" => "motor.v", "replace" => true)])
savemodel(joinpath(ws, "T2-od", "motor.od.json"), m); rm(joinpath(ws, "T2-od", "motor.od.json.bak"); force=true)
r = simulate(m); println("correct peak ", maximum(ok["motor.i"]), " broken peak ", maximum(r["motor.i"]), " end speeds ", ok["motor.w"][end], " ", r["motor.w"][end])
d = JSON.parsefile(joinpath(@__DIR__, "meters.json")); f = R.motorfigures(); g = NamedTuple
truth = Dict("T1" => R.motorfigures(), "T2" => R.motorfigures(), "T4" => merge((; possible=false), R.storage()), "T5" => R.bus(), "T6" => (; critical_sample_time=R.criticalsample()), "T7" => R.thermostat(), "T8" => R.meters(Float64.(d["load"]), Float64.(d["pv"])))
open(io -> JSON.print(io, truth, 1), joinpath(@__DIR__, "truth.json"), "w"); JSON.print(stdout, truth, 1)
