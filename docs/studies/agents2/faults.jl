# The five faults of the audit task in the OpenDynamics model.   julia --project=<editor/server> faults.jl <given/od>
using OpenDynamics
E(; kw...) = Dict{String,Any}(replace(String(k), "op_" => "op") => v for (k, v) in kw)
const FAULTS = [
    "inductance of motor 4 is 0.08 H" => [E(op="set", param="drive4/motor.L", value=0.08)],
    "span 3 receives the tension of span 1" => [E(op="connect", from="span1.T", to="span3.inflow", replace=true)],
    "tension controller 2 reads the unfiltered tension" => [E(op="connect", from="span2.T", to="tension2.y", replace=true)],
    "speed reference 5 lacks trim 3" => [E(op="disconnect", to="ref5.u4"), E(op="disconnect", to="ref5.u5"), E(op="set", param="ref5.signs", value="++++"), E(op="connect", from="hold4.y", to="ref5.u4")],
    "tension controller 4 samples every 10 ms" => [E(op="set", param="tension4.Ts", value=0.01)]]
if abspath(PROGRAM_FILE) == @__FILE__
    m = loadmodel(joinpath(ARGS[1], "line.od.json")); r0 = simulate(m)
    sig = ["span1/tension.y", "span2/tension.y", "span3/tension.y", "span4/tension.y", ("drive$j/motor.i" for j in 1:5)...]
    for (name, ed) in FAULTS
        r = simulate(applyedits(m, ed)); d = [abs(maximum(r[s]) - maximum(r0[s])) / maximum(abs, r0[s]) for s in sig]
        println(rpad(name, 52), r.status, "  largest change of a peak: ", round(100maximum(d); digits=2), " %  peak_T3 ", round(maximum(r["span3/tension.y"]); digits=3), " peak_i2 ", round(maximum(abs, r["drive2/motor.i"]); digits=4), " low_T2 ", round(minimum(r["span2/tension.y"]); digits=3))
    end
    f = applyedits(m, reduce(vcat, last.(FAULTS))); arrange!(f); r = simulate(f); println("all five: ", r.status, "  peak_T3 ", maximum(r["span3/tension.y"]))
    savemodel(joinpath(ARGS[1], "line-faulty.od.json"), f); rm(joinpath(ARGS[1], "line-faulty.od.json.bak"); force=true)
end
