# Do the three versions agree?  julia --project=<editor/server> cross.jl <given> <python>
using OpenDynamics, JSON
include("reference.jl"); using .Reference2
g, py = ARGS; const GAINS = (Kpt=[4e-4, 8e-4, 6e-4, 4e-4], Kit=[8e-4, 1.2e-3, 1.0e-3, 8e-4])
function at(r, name, ts)          # value at each time; at a jump, the value after it
    t, y = r.t, r[name]
    map(ts) do x
        k = searchsortedlast(t, x + 1e-9); (k == length(t) || x <= t[k]) && return y[k]
        y[k] + (y[k+1] - y[k]) * (x - t[k]) / (t[k+1] - t[k])
    end
end
function run(sys, code)
    f = tempname(); cd(joinpath(g, sys)) do; Base.run(`$py -c $("import json\nfrom simulate import *\np = default()\n" * code * "\nr = simulate(p)\njson.dump(r, open(r'$f', 'w'))")`); end
    JSON.parsefile(f)
end
dev(a, b) = maximum(abs, a .- b) / max(maximum(abs, b), 1e-9)
l = line(; GAINS...); p = run("line_py", "pass"); m = loadmodel(joinpath(g, "od", "line.od.json")); r = simulate(m; outputInterval=0.005); ts = 0:0.005:14; ix = 1:5:14001
for j in 1:5
    println("drive $j  python i ", dev(p["i$j"], l.i[j, :]), " v ", dev(p["v$j"], l.v[j, :]), "   opendynamics i ", dev(at(r, "drive$j/motor.i", ts), l.i[j, ix]), " w ", dev(at(r, "drive$j/motor.w", ts), l.w[j, ix]))
end
for s in 1:4; println("span $s   python T ", dev(p["T$s"], l.T[s, :]), "   opendynamics T ", dev(at(r, "span$s/tension.y", ts), l.T[s, ix])); end
n = net(); p = run("net_py", "pass"); m = loadmodel(joinpath(g, "od", "network.od.json")); r = simulate(m; outputInterval=5e-5); ts = 0:5e-5:0.4
for j in 1:5; println("bus $j  python ", dev(p["v_bus$j"], n.v[j, :]), "  opendynamics ", dev(at(r, "bus$j.v", ts), n.v[j, :])); end
for j in 1:4; println("cable $j  python ", dev(p["i_cable$j"], n.ic[j, :]), "  opendynamics ", dev(at(r, "cable$(j)L.i", ts), n.ic[j, :])); end
println("battery python ", dev(p["i_battery"], n.is[2, :]), "  opendynamics ", dev(at(r, "battery_Ls.i", ts), n.is[2, :]), "  pv ", dev(at(r, "pv_P.y", ts), n.pv))
