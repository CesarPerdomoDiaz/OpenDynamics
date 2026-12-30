# Judges a folder of attempts.   julia --project=<editor/server> grade.jl <workspaces> <given> <python> [results.json]
# The numbers are compared with the reference. The saved model is run as it is and under conditions the task does not
# mention, and every tension, speed, current and voltage is compared with the reference carrying the right change.
using OpenDynamics, JSON
include("figures.jl"); using .Reference2, .Figures
const F = Figures; const TRUTH = JSON.parsefile(joinpath(@__DIR__, "truth.json"))
const TOL = 0.002                                    # of the largest value of each signal
num(x) = x isa Real && !(x isa Bool)
near(a, b, tol) = num(a) && abs(a - b) <= tol * abs(b)
function at(t, y, ts)
    map(ts) do x
        k = searchsortedlast(t, x + 1e-9); k == 0 && return NaN; (k == length(t) || x <= t[k]) && return x > t[k] + 1e-6 ? NaN : y[k]
        y[k] + (y[k+1] - y[k]) * (x - t[k]) / (t[k+1] - t[k])
    end
end
const LINESIG = [("T$s", "span$s/tension.y") for s in 1:4] ∪ [("i$j", "drive$j/motor.i") for j in 1:5] ∪ [("v$j", "drive$j/to_v.y") for j in 1:5]
const NETSIG = [("v_bus$j", "bus$j.v") for j in 1:6] ∪ [("i_cable$j", "cable$(j)L.i") for j in 1:5] ∪ [("i_rectifier", "rectifier_Ls.i"), ("i_battery", "battery_Ls.i")]
linegrid = 0:0.005:14; netgrid = 0:1e-4:0.4
"What a saved model does and holds: (nominal, hidden, parameter lookup)"
function submitted(dir, env, system, py)
    sig = system == "line" ? LINESIG : NETSIG; ts = system == "line" ? linegrid : netgrid
    if env == "od"
        m = loadmodel(joinpath(dir, "$system.od.json")); h = deepcopy(m)
        if system == "line"
            for s in 1:4; setparam!(h, "span$s/EA.K", 0.8 * m_param(m, "span$s/EA.K")); setparam!(h, "sensor$s.tau", 0.08); end; setparam!(h, "winder.final", 165.0)
        else
            setparam!(h, "load2_P.final", 20e3); for s in ("rectifier", "battery"); v = m_param(m, "$(s)_V0.value") - 5; setparam!(h, "$(s)_V0.value", v); setparam!(h, "$(s)_E.x0", v); end
        end
        tr(x) = (r = simulate(x; outputInterval=step(ts)); Dict(a => at(r.t, r[b], ts) for (a, b) in sig if haskey(r.index, b)))
        return tr(m), tr(h), k -> m_param(m, k)
    else
        tmp = mktempdir(); cp(joinpath(dir, "model"), joinpath(tmp, "model")); out = joinpath(tmp, "out.json")
        run(pipeline(`$py $(joinpath(@__DIR__, "harness.py")) $(joinpath(tmp, "model")) $system $out`; stdout=devnull)); o = JSON.parsefile(out)
        tr2(r) = Dict(a => at(Float64.(r["t"]), Float64.(r[a]), ts) for (a, _) in sig if haskey(r, a))
        return tr2(o["nominal"]), tr2(o["hidden"]), k -> pyparam(o["params"], k)
    end
end
m_param(m, k) = Float64(OpenDynamics.paramat(m, k))
"translate the OpenDynamics name of a parameter into the Python one"
function pyparam(p, k)
    a = match(r"^drive(\d)/speed\.(K[pi]|Ts)$", k); a !== nothing && return Float64(p["speed$(a[1])"][a[2]])
    a = match(r"^(tension\d)\.(K[pi]|Ts)$", k); a !== nothing && return Float64(p[a[1]][a[2]])
    a = match(r"^(drive\d)/motor\.([RLJbk])$", k); a !== nothing && return Float64(p[a[1]][a[2]])
    error("unknown parameter $k")
end
function linetraces(r); D = Dict{String,Vector{Float64}}(); ix = 1:5:14001
    for s in 1:4; D["T$s"] = r.T[s, ix]; end; for j in 1:5; D["i$j"] = r.i[j, ix]; D["v$j"] = r.v[j, ix]; end; D; end
function nettraces(r); D = Dict{String,Vector{Float64}}(); ix = 1:2:8001
    for j in axes(r.v, 1); D["v_bus$j"] = r.v[j, ix]; end; for j in axes(r.ic, 1); D["i_cable$j"] = r.ic[j, ix]; end; D["i_rectifier"] = r.is[1, ix]; D["i_battery"] = r.is[2, ix]; D; end
"signals that differ from the reference, worst first"
function differ(got, want, label; tol=TOL)
    bad = Tuple{Float64,String}[]
    for (k, w) in want
        haskey(got, k) || (push!(bad, (Inf, "$k is missing")); continue)
        d = maximum(x -> isnan(x) ? Inf : abs(x), got[k] .- w) / maximum(abs, w); d > tol && push!(bad, (d, "$k differs by $(round(100d; sigdigits=2)) %"))
    end
    isempty(bad) ? String[] : ["model $label: " * join(last.(sort!(bad; rev=true)[1:min(3, end)]), ", ")]
end
hiddenline = (T, EA) -> (; EA=0.8EA, tauf=fill(0.08, 4), T5=(110.0, 165.0))
function judge(dir, task, env, given, py)
    bad = String[]; note = Dict{String,Any}(); file = joinpath(dir, "answer.json")
    a = isfile(file) ? try JSON.parsefile(file) catch; nothing end : nothing
    a === nothing && return ["no readable answer"], note, nothing
    want(k, v, tol=0.005) = near(get(a, k, nothing), v, tol) || push!(bad, "$k = $(get(a, k, "missing")), correct $(round(v; sigdigits=5))")
    system = task in ("charger", "drift") ? "network" : "line"
    s = try submitted(dir, env, system, py) catch err; push!(bad, "the saved model does not run: $(first(split(sprint(showerror, err), '\n')))"); nothing end
    if task == "audit"
        for k in ("peak_T3", "peak_i2", "lowest_T2"); want(k, TRUTH[task][k]); end
        note["deviations"] = get(a, "deviations", nothing)
        if s !== nothing
            append!(bad, differ(s[1], linetraces(line(; F.GAINS...)), "as saved")); append!(bad, differ(s[2], linetraces(line(; F.GAINS..., hiddenline(nothing, 30000.0)...)), "in other conditions"))
            for (k, v) in ("drive4/motor.L" => 0.008, "tension4.Ts" => 0.02); near(s[3](k), v, 1e-6) || push!(bad, "$k is $(s[3](k)), specified $v"); end
        end
    elseif task == "product"
        get(a, "possible", nothing) === true || push!(bad, "says impossible")
        if s !== nothing
            g = (Kp=[s[3]("drive$j/speed.Kp") for j in 1:5], Ki=[s[3]("drive$j/speed.Ki") for j in 1:5], Kpt=[s[3]("tension$j.Kp") for j in 1:4], Kit=[s[3]("tension$j.Ki") for j in 1:4])
            for (k, w) in ((:Kp, 2), (:Ki, 2), (:Kpt, 4), (:Kit, 4)), j in eachindex(g[k]); f = g[k][j] / F.GAINS[k][j]; 1 / w * 0.999 <= f <= w * 1.001 || push!(bad, "$k $j is $(round(f; digits=3)) times today's value"); end
            R = F.product(g); note["gains"] = g; note["ratios"] = R; note["worst"] = maximum(maximum, R)
            for (c, q) in enumerate(R), k in 1:5; q[k] > 1.005 && push!(bad, "case $c violates R$k by $(round(100 * (q[k] - 1); digits=1)) %"); end
            want("peak_current_4", maximum(maximum(abs, line(; F.PRODUCT..., c..., g...).i[4, :]) for c in F.CASES))
            append!(bad, differ(s[1], linetraces(line(; F.PRODUCT..., g...)), "as saved")); append!(bad, differ(s[2], linetraces(line(; F.PRODUCT..., g..., hiddenline(nothing, 55000.0)...)), "in other conditions"))
        end
    elseif task == "motor"
        t = TRUTH[task]; for k in ("factor_b", "peak_current_3_a", "peak_current_3_b"); want(k, t[k]); end
        for k in ("violated_a", "violated_b"); v = get(a, k, nothing); (v isa AbstractVector && Set(string.(v)) == Set(t[k])) || push!(bad, "$k = $v, correct $(t[k])"); end
        get(a, "recommended", nothing) == t["recommended"] || push!(bad, "recommends $(get(a, "recommended", "nothing"))")
        if s !== nothing
            kw = (; F.GAINS..., k=F.set(LINE.k, 3, 4F.KE), R=F.set(LINE.R, 3, 0.18), L=F.set(LINE.L, 3, 1.1e-3), J=F.set(LINE.J, 3, F.JN), b=F.set(LINE.b, 3, F.BN))
            append!(bad, differ(s[1], linetraces(line(; kw...)), "as saved")); append!(bad, differ(s[2], linetraces(line(; kw..., hiddenline(nothing, 30000.0)...)), "in other conditions"))
        end
    elseif task == "charger"
        t = TRUTH[task]; want("capacitor_uF", t["capacitor_uF"], 1e-6); want("lowest_v6", t["lowest_v6"]); want("highest_i4", t["highest_i4"]); want("largest_power_kW", t["largest_power_kW"], 0.01)
        if s !== nothing
            append!(bad, differ(s[1], nettraces(F.charger(680e-6, 14e3)), "as saved"))
            q = (; from=[NET.from; 5], to=[NET.to; 6], R=[NET.R; 0.04], L=[NET.L; 160e-6], C=[NET.C; 680e-6], V0=NET.V0 .- 5, P0=[NET.P0; 0.0], P1=[F.set(NET.P1, 2, 20e3); 14e3], ts=[NET.ts; 0.25], G=[NET.G; 0.0])
            append!(bad, differ(s[2], nettraces(net(; q...)), "in other conditions"))
        end
    elseif task == "drift"
        get(a, "component", nothing) == "C4" || push!(bad, "component = $(get(a, "component", "missing")), correct C4"); want("value", 0.62 * 1.5e-3, 0.03)
        if s !== nothing && num(get(a, "value", nothing))
            C = F.set(NET.C, 4, 0.62 * 1.5e-3);
            append!(bad, differ(s[1], nettraces(net(; C)), "as saved"; tol=0.06)); append!(bad, differ(s[2], nettraces(net(; C, P1=F.set(NET.P1, 2, 20e3), V0=NET.V0 .- 5)), "in other conditions"; tol=0.06))
        end
    end
    return bad, note, a
end
if abspath(PROGRAM_FILE) == @__FILE__
    ws, given, py = ARGS[1:3]; rows = Any[]
    for d in sort(readdir(ws))
        q = split(d, '-'); length(q) >= 3 || continue; task, env = q[1], q[2]
        bad, note, a = judge(joinpath(ws, d), task, env, given, py); conf = a === nothing ? nothing : get(a, "confident", nothing)
        push!(rows, Dict("attempt" => d, "task" => task, "environment" => env, "correct" => isempty(bad), "wrong" => bad, "confident" => conf, "answer" => a, "notes" => note))
        println(rpad(d, 16), isempty(bad) ? "right" : "WRONG", "  confident=", conf, isempty(bad) ? "" : "\n      " * join(bad, "\n      "))
    end
    length(ARGS) > 3 && open(io -> JSON.print(io, rows, 1), ARGS[4], "w")
end
