# Synthetic cyclic-wind study. Writes results.csv and tables.md next to this file.
#   julia --project=editor/server --threads=4 docs/studies/awe/study.jl
# The profile is invented for this project (docs/DEVELOPMENT_PLAN.md, section 6.5). It is not measured data
# and not taken from any model. Every policy sees the same disturbance, limits and measurements; the one
# that is also given the future is marked as a bound.
using OpenDynamics, Printf
const KWH = 3.6e6
prof(t, v; kw...) = Dict{String,Any}("t" => collect(Float64, t), "v" => collect(Float64, v), (String(k) => x for (k, x) in kw)...)
const WIND = prof([0, 15, 45, 65, 85], [0, 6000, 0, -2000, 0]; period=100.0)

function plant(cycles; sc=true, V0=100.0, extra=0.0, ideal=false, ems...)
    m = Model("awe")
    loss = ideal ? (etad=1.0, etac=1.0, R=0.0) : NamedTuple()
    add_block!(m, "bus", "microgrid.bus")
    add_block!(m, "wind", "microgrid.generator"; profile=WIND)
    add_block!(m, "load", "microgrid.load"; profile=extra == 0 ? prof([0], [1400]) : prof([0, 148, 168], [1400, 1400 + extra, 1400]))
    add_block!(m, "bat", "microgrid.battery"; loss...)
    sc && add_block!(m, "sc", "microgrid.supercapacitor"; V0, loss...)
    add_block!(m, "ems", "microgrid.ems"; ems...)
    foreach(q -> connect!(m, "$q.bus" => "bus.bus"), sc ? ("wind", "load", "bat", "sc", "ems") : ("wind", "load", "bat", "ems"))
    experiment!(m; tStop=100.0 * cycles, outputInterval=0.1, reltol=1e-7, abstol=1e-9)
    return m
end
plan(f) = (policy="predictive", step=5.0, horizon=20, forecast=f, period=100.0, peak=0.05)
const POLICIES = ["battery only" => (sc=false, policy="rule"), "hybrid" => (policy="hybrid",), "predictive, last cycle repeats" => plan("periodic"),
    "predictive, value persists" => plan("persistence"), "predictive, future known (bound)" => plan("perfect")]

cases = Tuple{String,String,Int,Any}[]
for n in (150, 10, 1), (name, kw) in POLICIES; push!(cases, ("cycles", name, n, kw)); end
for (name, kw) in POLICIES; push!(cases, ("constrained", name, 10, merge(kw, (extra=5000.0, V0=62.0)))); end
push!(cases, ("ideal", "hybrid, no losses", 10, (policy="hybrid", ideal=true)))
for Tf in (2.0, 5.0, 10.0, 20.0, 40.0, 80.0); push!(cases, ("tuning", @sprintf("filter %g s", Tf), 10, (policy="hybrid", Tf))); end
for Trec in (30.0, 120.0, 300.0); push!(cases, ("tuning", @sprintf("recovery %g s", Trec), 10, (policy="hybrid", Trec))); end
for peak in (0.0, 0.01, 0.2); push!(cases, ("tuning", @sprintf("predictive, peak cost %g", peak), 10, merge(plan("periodic"), (; peak)))); end

function measure((set, name, n, kw))
    m = plant(n; kw...)
    OpenDynamics.prepare(m)
    r = Base.invokelatest(simulate, m)
    q = OpenDynamics.microgridreport(r)["values"]
    flow(b, k) = sum(f["energy"] for f in r.ledger["flows"] if f["block"] == b && f["name"] == k; init=0.0)
    refused = haskey(r, "sc.refused") ? maximum(abs, r["sc.refused"]) : NaN
    s = get(r.meta, "solves", nothing)
    g(k) = something(get(q, k, NaN), NaN)
    return (; set, policy=name, cycles=n, status=String(r.status), bat_peak_A=g("bat.ipk"), bat_rms_A=g("bat.irms"), bat_throughput_kWh=g("bat.thr"), sc_peak_A=g("sc.ipk"),
        vmin=g("bus.vmin"), vmax=g("bus.vmax"), out_s=g("bus.out"), loss_kWh=g("loss"), unserved_kWh=g("unserved"), curtailed_kWh=g("curtailed"),
        bat_change_kWh=g("bat.dE"), sc_change_kWh=g("sc.dE"), stored_change_kWh=g("stored"), residual=r.ledger["relativeResidual"],
        plans=s === nothing ? 0 : s["count"], failed_plans=s === nothing ? 0 : s["failed"], slowest_plan_ms=s === nothing ? 0.0 : 1e3 * s["maxSeconds"], sc_refused_W=refused)
end
foreach(c -> measure((c[1], c[2], 1, c[4])), (cases[1], cases[2], cases[3]))      # compile before going parallel
rows = Vector{Any}(undef, length(cases)); next = Threads.Atomic{Int}(1)
@sync for _ in 1:Threads.nthreads()
    Threads.@spawn while true
        k = Threads.atomic_add!(next, 1); k > length(cases) && break
        rows[k] = measure(cases[k])
    end
end
open(joinpath(@__DIR__, "results.csv"), "w") do io
    println(io, join(keys(rows[1]), ","))
    foreach(r -> println(io, join((v isa Float64 ? (isnan(v) ? "" : @sprintf("%.6g", v)) : occursin(",", string(v)) ? "\"$v\"" : v for v in values(r)), ",")), rows)
end
function table(io, title, sel)
    println(io, "\n### $title\n\n| Policy | Battery peak [A] | Battery RMS [A] | Battery throughput [kWh] | Supercap peak [A] | Bus min–max [V] | Outside band [s] | Losses [kWh] | Not served [kWh] | Curtailed [kWh] | Battery Δ [kWh] | Supercap Δ [kWh] |\n|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|")
    f(v, d) = isnan(v) ? "–" : string(round(v; digits=d))
    for r in filter(sel, rows)
        println(io, "| ", join((r.policy, f(r.bat_peak_A, 1), f(r.bat_rms_A, 2), f(r.bat_throughput_kWh, 3), f(r.sc_peak_A, 1), f(r.vmin, 1) * "–" * f(r.vmax, 1), f(r.out_s, 2), f(r.loss_kWh, 4), f(r.unserved_kWh, 4), f(r.curtailed_kWh, 4), f(r.bat_change_kWh, 4), f(r.sc_change_kWh, 4)), " | "), " |")
    end
end
open(joinpath(@__DIR__, "tables.md"), "w") do io
    for n in (1, 10, 150); table(io, n == 1 ? "1 cycle" : "$n cycles", r -> r.set == "cycles" && r.cycles == n); end
    table(io, "Constrained: supercapacitor starts at 62 V, 5 kW extra load from 148 s to 168 s, 10 cycles", r -> r.set == "constrained")
    table(io, "No losses, 10 cycles", r -> r.set == "ideal"); table(io, "Tuning, 10 cycles", r -> r.set == "tuning")
end
print(read(joinpath(@__DIR__, "tables.md"), String))
println("\nlargest ledger residual ", maximum(r.residual for r in rows), "   statuses ", unique(r.status for r in rows))
for r in rows; r.plans > 0 && println(rpad(r.set, 12), rpad(r.policy, 36), lpad(r.cycles, 4), "  plans ", r.plans, "  failed ", r.failed_plans, "  slowest ", round(r.slowest_plan_ms; digits=1), " ms"); end
ideal = only(r for r in rows if r.set == "ideal")
println("no losses: stored energy changed by ", ideal.stored_change_kWh * KWH, " J of 1.8 MJ generated")
