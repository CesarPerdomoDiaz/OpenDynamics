# M08 and the predictive policy. Needs JuMP and HiGHS: run with --project=editor/server.
using OpenDynamics, Test
const PD = OpenDynamics
function prof(t, v; kw...)
    Dict{String, Any}("t" => collect(Float64, t), "v" => collect(Float64, v),
        (String(k) => x for (k, x) in kw)...)
end

function twoslots(; importmax = 1000.0, sheddable = 0.0, forecast = "perfect", kw...)
    m = Model("two slots")
    add_block!(m, "bus", "microgrid.bus")
    add_block!(m, "load", "microgrid.load"; profile = prof([0, 3600], [0, 1000]), sheddable)
    add_block!(m, "store", "microgrid.store"; energy = 1.0,
        soc0 = 0.0, etad = 1.0, etac = 1.0, Pmax = 1000.0)
    add_block!(m, "grid", "microgrid.grid"; importmax,
        exportmax = 0.0, price = prof([0, 3600], [1, 3]))
    add_block!(m, "ems", "microgrid.ems"; policy = "predictive", step = 3600.0,
        horizon = 2, forecast, terminal = 0.0, cycling = 0.0, kw...)
    foreach(q -> connect!(m, "$q.bus" => "bus.bus"), ("load", "store", "grid", "ems"))
    experiment!(m; mode = "dispatch", dispatchInterval = 3600.0, tStop = 7200.0)
    return m
end

@testset "M08 two-slot optimum" begin
    r = simulate(twoslots())
    record("M08", "imports against [1, 0] kW, largest error [W]",
        maximum(abs, r["grid.p"][1:2] .- [1000, 0]), 1e-3)
    record("M08", "cost against 1, error", abs(r.meta["cost"] - 1), 1e-6)
    record("M08", "final energy [J]", abs(r["store.e"][end]), 1.0)
    @test r["grid.p"][1:2] ≈ [1000, 0] atol = 1e-3
    @test r.meta["cost"] ≈ 1 atol = 1e-6
    @test abs(r["store.e"][end]) < 1.0
    @test r.meta["solves"]["failed"] == 0 && r.meta["solves"]["statuses"] == ["optimal"]
    # without foresight the rule-based policy pays the evening price
    m = twoslots()
    setparam!(m, "ems.policy", "rule")
    @test simulate(m).meta["cost"] ≈ 3 atol = 1e-9
end

@testset "M08 infeasible service" begin
    r = simulate(twoslots(; importmax = 0.0))
    @test r.meta["solves"]["failed"] == 2 && r.meta["solves"]["statuses"] == ["infeasible"]
    @test any(e -> e.kind == "fallback" && occursin("infeasible", e.message), r.events)
    @test r.ledger["unserved"] / 3.6e6 ≈ 1 atol = 1e-9
    @test r["ems.status"][1] == 4.0 && r["ems.status"][2] == 3.0
    @test any(w -> occursin("import limit", w) || occursin("islanded", w), r.warnings)
end

@testset "charging and discharging at once" begin
    # Free energy that must be burned: the relaxation would cycle the store, the exact plan may not.
    pb(; kw...) = PD.PlanProblem(;
        dt = 3600.0, must = [0.0, 0.0], shed = [0.0, 0.0], fixedgen = [200.0, 0.0],
        freegen = [0.0, 0.0], e0 = [3.6e6], cap = [3.6e6], pdis = [1000.0],
        pch = [1000.0], etad = [0.5], etac = [0.5], slow = [true],
        efinal = 0.0, hardfinal = false, finalprice = 0.0, imp = [0.0, 0.0],
        exp = [0.0, 0.0], price = [0.0, 0.0], feedin = [0.0, 0.0],
        cycling = 0.0, peak = 0.0, shedprice = 10.0, timelimit = 5.0, kw...)
    PD.needpackages("optimiser")
    r = Base.invokelatest(PD.solveplan, pb())
    @test !r["ok"] && r["binary"]                       # proven impossible once exclusivity is enforced
    r = Base.invokelatest(PD.solveplan, pb(exp = [1000.0, 1000.0]))
    @test r["ok"] && r["exclusive"]
end

@testset "a late solver falls back" begin
    r = simulate(twoslots(; timelimit = 0.001))
    @test r.status === :success
    @test r.meta["solves"]["failed"] + count(==("optimal"), r.meta["solves"]["statuses"]) >=
          1
    @test r.meta["solves"]["failed"] == 0 || any(e -> e.kind == "fallback", r.events)      # depends on this machine's speed
end

@testset "predictive supervision in the dynamic model" begin
    m = Model("awe")
    add_block!(m, "bus", "microgrid.bus")
    add_block!(m, "awe", "microgrid.generator")
    add_block!(m, "load", "microgrid.load"; profile = prof([0], [1400]))
    add_block!(m, "bat", "microgrid.battery")
    add_block!(m, "sc", "microgrid.supercapacitor")
    add_block!(m, "ems", "microgrid.ems"; policy = "predictive",
        step = 5.0, horizon = 20, period = 100.0, peak = 0.05)
    foreach(q -> connect!(m, "$q.bus" => "bus.bus"), ("awe", "load", "bat", "sc", "ems"))
    experiment!(m; tStop = 300.0, reltol = 1e-6, abstol = 1e-8)
    r = simulate(m)
    @test r.status === :success && r.meta["solves"]["failed"] == 0 &&
          r.meta["solves"]["count"] == 61
    @test r.ledger["relativeResidual"] < 1e-5
    again = simulate(m)                                  # no policy state leaks into the next run
    @test again.data == r.data
    @test r.meta["solves"]["forecast"] == "periodic"
end

@testset "no policy uses the future it is not given" begin
    # Two disturbances that agree until 215 s and differ afterwards. A causal policy cannot tell them apart before.
    base = [(100c + a, p) for c in 0:2
            for (a, p) in ((0, 0), (15, 6000), (45, 0), (65, -2000), (85, 0))]
    other = [(t, t >= 215 ? -6000 : p) for (t, p) in base]            # more than the battery can carry alone
    function run(wind, policy, forecast)
        m = Model("causal")
        add_block!(m, "bus", "microgrid.bus")
        add_block!(m, "awe", "microgrid.generator"; profile = prof(first.(wind), last.(wind)))
        add_block!(m, "load", "microgrid.load"; profile = prof([0], [1400]))
        add_block!(m, "bat", "microgrid.battery")
        add_block!(m, "sc", "microgrid.supercapacitor"; V0 = 80.0)
        add_block!(m, "ems", "microgrid.ems"; policy, step = 5.0,
            horizon = 20, forecast, period = 100.0, peak = 0.05)
        foreach(q -> connect!(m, "$q.bus" => "bus.bus"), (
            "awe", "load", "bat", "sc", "ems"))
        r = simulate(m; tStop = 230.0, outputInterval = 1.0, reltol = 1e-7, abstol = 1e-9)
        k = findall(<(214.5), r.t)
        return r.t[k], r["bat.p"][k], r["sc.p"][k]
    end
    for (policy, forecast) in (("rule", "periodic"), ("hybrid", "periodic"),
        ("predictive", "periodic"), ("predictive", "persistence"))
        @test run(base, policy, forecast) == run(other, policy, forecast)          # to the last bit
    end
    a, b = run(base, "predictive", "perfect"), run(other, "predictive", "perfect")
    @test a[1] == b[1] && maximum(abs, a[2] .- b[2]) > 100                         # the bound does look ahead, so the case is sensitive
    println("      known future changes battery power by up to ",
        round(maximum(abs, a[2] .- b[2])), " W before it happens")
end
