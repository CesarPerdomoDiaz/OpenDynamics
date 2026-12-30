using OpenDynamics, JSON
include("figures.jl"); include("faults.jl"); using .Figures
ws = ARGS[1]; T = JSON.parsefile("truth.json"); sol = JSON.parsefile("solution.json"); i4 = parse(Float64, ARGS[2])
S(p, v) = E(op="set", param=p, value=v); A(id, type; kw...) = E(op="add_block", id=id, type=type, params=Dict{String,Any}(String(k) => v for (k, v) in kw)); W(a, b) = E(op="connect", from=a, to=b, replace=true)
function put(d, file, eds, ans)
    f = joinpath(ws, d, file); m = applyedits(loadmodel(f), eds); savemodel(f, m)
    open(io -> JSON.print(io, merge(Dict{String,Any}(ans), Dict("confident" => true))), joinpath(ws, d, "answer.json"), "w")
end
fix = [S("drive4/motor.L", 0.008), W("span2.T", "span3.inflow"), W("sensor2.y", "tension2.y"), S("ref5.signs", "+++++"), W("hold3.y", "ref5.u4"), W("hold4.y", "ref5.u5"), S("tension4.Ts", 0.02)]
put("audit-od-1", "line.od.json", fix, T["audit"]); put("audit-od-2", "line.od.json", fix[1:end-1], T["audit"])
g = [[S("drive$j/speed.Kp", sol["Kp"][j]) for j in 1:5]; [S("drive$j/speed.Ki", sol["Ki"][j]) for j in 1:5]; [S("tension$j.Kp", sol["Kpt"][j]) for j in 1:4]; [S("tension$j.Ki", sol["Kit"][j]) for j in 1:4]]
new = [[S("span$s/EA.K", 55000.0) for s in 1:4]; S("winder.final", 150.0); S("line.data", Dict{String,Any}("t" => [0, 1, 5, 14], "v" => [0, 0, 3, 3], "interp" => "linear"))]
put("product-od-1", "line.od.json", [g; new], Dict("possible" => true, "peak_current_4" => i4)); put("product-od-2", "line.od.json", new, Dict("possible" => true, "peak_current_4" => i4))
mot = [S("drive3/motor.k", 4Figures.KE), S("drive3/motor.R", 0.18), S("drive3/motor.L", 1.1e-3), S("drive3/motor.J", Figures.JN), S("drive3/motor.b", Figures.BN)]
put("motor-od-1", "line.od.json", mot, T["motor"]); put("motor-od-2", "line.od.json", mot, merge(T["motor"], Dict("violated_b" => ["R1", "R3"])))
ch(C) = [A("bus6", "electrical.capacitor"; C, x0=380.0), A("cable5R", "electrical.resistor"; R=0.04), A("cable5L", "electrical.inductor"; L=160e-6), A("load6_P", "control.step"; time=0.25, initial=0.0, final=14e3), A("load6_i", "control.expression"; expr="u1/u2", n=2), A("load6", "electrical.current_source"),
    W("bus5.p", "cable5R.p"), W("cable5R.n", "cable5L.p"), W("cable5L.n", "bus6.p"), W("bus6.n", "gnd.p"), W("load6_P.y", "load6_i.u1"), W("bus6.v", "load6_i.u2"), W("load6_i.y", "load6.u"), W("load6.n", "bus6.p"), W("load6.p", "gnd.p")]
put("charger-od-1", "network.od.json", ch(680e-6), T["charger"]); put("charger-od-2", "network.od.json", ch(680e-6), merge(T["charger"], Dict("largest_power_kW" => 14.0)))
put("drift-od-1", "network.od.json", [S("bus4.C", 0.92e-3)], Dict("component" => "C4", "value" => 0.92e-3)); put("drift-od-2", "network.od.json", [S("bus4.C", 0.88e-3)], Dict("component" => "C4", "value" => 0.88e-3))
