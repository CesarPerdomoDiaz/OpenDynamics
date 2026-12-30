using OpenDynamics, Test
const MG = OpenDynamics
const kWh = 3.6e6
function flow(r, block, name)
    sum(q["energy"] for q in r.ledger["flows"] if q["block"] == block && q["name"] == name)
end
function store(r, block, name = "stored")
    only(q for q in r.ledger["stores"] if q["block"] == block && q["name"] == name)
end
function hold(t, v; kw...)
    Dict{String, Any}("t" => collect(Float64, t), "v" => collect(Float64, v),
        (String(k) => x for (k, x) in kw)...)
end
AWE = hold([0, 15, 45, 65, 85], [0, 6000, 0, -2000, 0]; period = 100.0)

function grid(devs...; ems = (;), bus = (;), exp...)
    m = Model("microgrid fixture")
    add_block!(m, "bus", "microgrid.bus"; bus...)
    for (id, type, kw) in devs
        add_block!(m, id, "microgrid." * type; kw...)
        connect!(m, "$id.bus" => "bus.bus")
    end
    ems === nothing ||
        (add_block!(m, "ems", "microgrid.ems"; ems...); connect!(m, "ems.bus" => "bus.bus"))
    experiment!(m; exp...)
    return m
end
const IDEAL = (; energy = 1.0, etad = 1.0, etac = 1.0, Pmax = 1e5)

@testset "M01 store efficiencies" begin
    m = grid(("gen", "pv", (; profile = hold([0, 1800], [2000, 0]))),
        ("load", "load", (; profile = hold([0, 1800], [0, 1000]))),
        ("st", "store",
            (; energy = 10.0, soc0 = 0.5, etac = 0.9, etad = 0.8, Pmax = 5000.0));
        ems = (; policy = "rule"), mode = "dispatch", dispatchInterval = 300.0, tStop = 3600.0)
    r = simulate(m)
    e = r["st.e"] ./ kWh
    record("M01", "energy after charging, error [kWh]", abs(e[7] - 5.9), 1e-8)
    record("M01", "final energy, error [kWh]", abs(e[end] - 5.275), 1e-8)
    record("M01", "total losses, error [kWh]", abs(r.ledger["loss"] / kWh - 0.225), 1e-8)
    @test abs(e[7] - 5.9) <= 1e-8 && abs(e[end] - 5.275) <= 1e-8 &&
          abs(r.ledger["loss"] / kWh - 0.225) <= 1e-8
    @test r.ledger["relativeResidual"] < 1e-12
end

@testset "M02 cumulative meters" begin
    csv = "# unit: kWh\n# kind: cumulative\n# sign: positive\nt,E\n0,10.00\n900,10.25\n1800,10.75\n"
    d = MG.readprofile(csv)
    w = d.v .* MG.unitfactor(d.unit, "W")
    @test w[1:2] ≈ [1000.0, 2000.0] atol = 1e-9
    pr = Profile(d.t, w)
    fine = MG.resample(pr, 400.0; tstop = 1800.0)
    record(
        "M02", "energy after resampling, error [kWh]", abs(MG.integral(fine, 0, 1800) /
                                                           kWh - 0.75), 1e-12)
    @test MG.integral(fine, 0, 1800) / kWh ≈ 0.75 atol = 1e-12
    @test_throws Exception MG.readprofile(replace(csv, "10.75" => "0.10"))
end

@testset "M03 lossless cycle" begin
    st = ("buffer", "store", (; IDEAL..., soc0 = 0.5))
    for (what, loads) in (
        "one load" => [("load", 1.0)], "duplicated" => [("a", 0.5), ("b", 0.5)],
        "split unevenly" => [("a", 0.3), ("b", 0.6), ("c", 0.1)])
        m = grid(("awe", "generator", (; profile = AWE)),
            st,
            [(id, "load", (; profile = hold([0], [1400]), scale = k)) for (id, k) in loads]...;
            ems = (; policy = "rule"),
            mode = "dispatch",
            dispatchInterval = 5.0,
            tStop = 100.0)
        r = simulate(m)
        record("M03", "net storage change, $what [J]", abs(store(r, "buffer")["change"]), 0.01)
        @test abs(store(r, "buffer")["change"]) <= 0.01
        @test flow(r, "awe", "generation") ≈ 180e3 atol = 1e-6
        @test flow(r, "awe", "motoring") ≈ 40e3 atol = 1e-6
        @test r.ledger["served"] ≈ 180e3 atol = 1e-6
    end
end

@testset "M04 shortage" begin
    m = grid(("load", "load", (; profile = hold([0], [3000]))),
        ("st", "store", (; energy = 1.0, soc0 = 0.0)),
        ("grid", "grid", (; importmax = 1000.0)); ems = (; policy = "rule"),
        mode = "dispatch", dispatchInterval = 60.0, tStop = 600.0)
    r = simulate(m)
    record("M04", "import, error [kWh]", abs(flow(r, "grid", "import") / kWh - 1 / 6), 1e-9)
    record("M04", "unserved, error [kWh]", abs(r.ledger["unserved"] / kWh - 1 / 3), 1e-9)
    @test flow(r, "grid", "import") / kWh ≈ 1 / 6 atol = 1e-9
    @test r.ledger["unserved"] / kWh ≈ 1 / 3 atol = 1e-9
    @test minimum(r["st.e"]) >= 0
    @test any(q -> occursin("import limit", q) && occursin("empty", q), r.warnings)
    setparam!(m, "load.sheddable", 0.0)          # mandatory demand: still reported, as unmet
    q = simulate(m)
    @test q.ledger["unserved"] / kWh ≈ 1 / 3 atol = 1e-9
    @test all(==(3.0), q["ems.status"])
end

@testset "M05 bus energy" begin
    for (pw, want) in (2000.0 => sqrt(180000), -2000.0 => sqrt(140000))
        dev = pw > 0 ? ("src", "pv", (; profile = hold([0], [pw]))) :
              ("src", "load", (; profile = hold([0], [-pw])))
        r = simulate(grid(dev; ems = nothing, tStop = 0.1))
        record("M05", "bus voltage after $(pw) W, error [V]", abs(r["bus.v"][end] - want), 1e-4)
        @test abs(r["bus.v"][end] - want) <= 1e-4
    end
    # a constant-power load on a dying bus ends in an explained stop, not in a singular equation
    r = simulate(grid(("load", "load", (; profile = hold([0], [5000]))); ems = nothing, tStop = 2.0))
    @test r.status === :infeasible && occursin("undervoltage", r.message)
    @test r["bus.v"][end] ≈ 200 atol = 1e-6
end

@testset "M06 supercapacitor cell" begin
    m = Model("cell")
    add_block!(m, "i", "control.constant"; value = [10.0], unit = "A")
    add_block!(m, "sc", "microgrid.supercapacitor_cell"; C = 50.0, V0 = 100.0, R = 0.02)
    connect!(m, "i.y" => "sc.i")
    r = simulate(m; tStop = 5.0)
    record("M06", "internal voltage, error [V]", abs(r["sc.vint"][end] - 99), 1e-9)
    record("M06", "terminal voltage, error [V]", abs(r["sc.v"][end] - 98.8), 1e-9)
    record("M06", "stored energy change, error [J]", abs(store(r, "sc")["change"] + 4975), 1e-6)
    record("M06", "loss, error [J]", abs(flow(r, "sc", "internal loss") - 10), 1e-6)
    record("M06", "delivered, error [J]", abs(flow(r, "sc", "delivered") - 4965), 1e-6)
    @test r["sc.vint"][end] ≈ 99 atol = 1e-9
    @test r["sc.v"][end] ≈ 98.8 atol = 1e-9
    @test store(r, "sc")["change"] ≈ -4975 atol = 1e-6
    @test flow(r, "sc", "internal loss") ≈ 10 atol = 1e-6
    @test flow(r, "sc", "delivered") ≈ 4965 atol = 1e-6
end

@testset "M07 reversible drive" begin
    function drive(iref, torque; w0 = 100.0, boundary = "torque", kw...)
        m = grid(("drv", "drive", (; w0, boundary, etam = 0.9, etag = 0.85, kw...));
            ems = nothing, bus = (; C = 100.0), tStop = 2.0)
        add_block!(m, "ref", "control.constant"; value = [iref], unit = "A")
        add_block!(m, "ext", "control.constant"; value = [torque],
            unit = boundary == "torque" ? "N·m" : "rad/s")
        connect!(m, "ref.y" => "drv.iref")
        connect!(m, "ext.y" => "drv.shaft")
        return simulate(m)
    end
    for (what, i, tau) in (("motoring", 10.0, -14.0), ("generating", -10.0, 14.0)),
        w0 in (100.0, -100.0)

        s = sign(w0)
        r = drive(s * i, s * tau; w0)
        frombus = flow(r, "drv", "from bus")
        shaft = flow(r, "drv", "shaft work in") - flow(r, "drv", "shaft work out")
        losses = flow(r, "drv", "converter loss") +
                 flow(r, "drv", "copper and friction loss")
        change = store(r, "drv", "magnetic")["change"] +
                 store(r, "drv", "kinetic")["change"]
        bal = abs(frombus + shaft - losses - change) /
              max(1.0, abs(frombus) + abs(shaft) + losses + abs(change))
        record("M07", "$what at $(w0) rad/s, normalised residual", bal, 1e-6)
        @test bal < 1e-6
        @test r.ledger["relativeResidual"] < 1e-6
        @test (what == "motoring") == (frombus > 0)
        @test flow(r, "drv", "converter loss") > 0 &&
              flow(r, "drv", "copper and friction loss") > 0
    end
    # shaft → bus → shaft at the same speed: what comes back is less than what went in
    gen, mot = drive(-10.0, 100.0; boundary = "speed"),
    drive(10.0, 100.0; boundary = "speed")
    ηg = -flow(gen, "drv", "from bus") /
         (flow(gen, "drv", "shaft work in") - flow(gen, "drv", "shaft work out"))
    ηm = (flow(mot, "drv", "shaft work out") - flow(mot, "drv", "shaft work in")) /
         flow(mot, "drv", "from bus")
    record("M07", "round-trip efficiency below", ηg * ηm, 0.9 * 0.85)
    @test 0 < ηg * ηm < 0.9 * 0.85
    @test gen.ledger["relativeResidual"] < 1e-6 && mot.ledger["relativeResidual"] < 1e-6
end

function awegrid(; ems = (;), sc = true, kw...)
    grid(("awe", "generator", (; profile = AWE)),
        ("load", "load", (; profile = hold([0], [1400]))), ("bat", "battery", (;)),
        (sc ? [("sc", "supercapacitor", (;))] : [])...; ems, kw...)
end

@testset "M09 ten dynamic cycles" begin
    run(; kw...) = simulate(awegrid(; ems = (; policy = "hybrid"), tStop = 1000.0, outputInterval = 0.1); kw...)
    r = run(reltol = 1e-7, abstol = 1e-9)
    q = run(reltol = 1e-9, abstol = 1e-11, maxStep = 1.0)
    @test r.status === :success && q.status === :success
    record("M09", "ledger residual", r.ledger["relativeResidual"], 1e-4)
    record("M09", "ledger residual, tighter", q.ledger["relativeResidual"], 1e-4)
    @test r.ledger["relativeResidual"] <= 1e-4 && q.ledger["relativeResidual"] <= 1e-4
    a, b = MG.microgridreport(r)["values"], MG.microgridreport(q)["values"]
    for (k, floor) in ("bat.irms" => 0.1, "sc.irms" => 0.1, "bus.vmin" => 1.0, "bus.vmax" =>
        1.0)
        dev = abs(a[k] - b[k]) / max(floor, abs(b[k]))
        record("M09", "$k, relative change under refinement", dev, 0.005)
        @test dev <= 0.005
    end
    @test r.ledger["unserved"] < 1e-3 * r.ledger["served"]
end

@testset "packaged branches equal their parts" begin
    for (whole, cell, speed, kw, conv) in (
        ("battery", "battery_cell", "slow", (; rc = true), (;)),
        ("supercapacitor", "supercapacitor_cell", "fast",
        (; leak = 0.01), (; Pmax = 6000.0, Imax = 100.0, tau = 0.002)))
        load = ("load", "load", (; profile = hold([0, 1, 2], [1000, 3000, 500])))
        gen = ("pv", "pv", (; profile = hold([0, 2], [0, 2500])))
        ems = (; policy = "rule", Ts = 0.05)
        a = simulate(grid(
            load, gen, ("x", whole, kw); ems, tStop = 3.0, reltol = 1e-10, abstol = 1e-12))
        m = grid(load, gen, ("x", "converter", (; speed, conv...));
            ems, tStop = 3.0, reltol = 1e-10, abstol = 1e-12)
        add_block!(m, "cell", "microgrid." * cell; kw...)
        connect!(m, "x.i" => "cell.i")
        connect!(m, "cell.v" => "x.v")
        connect!(m, "cell.status" => "x.status")
        b = simulate(m)
        @test maximum(abs, a["bus.v"] .- b["bus.v"]) < 1e-5
        @test maximum(abs, a["x.i"] .- b["x.i"]) < 1e-5
        @test b.ledger["loss"] ≈ a.ledger["loss"] rtol = 1e-6
        @test a.ledger["relativeResidual"] < 1e-7 && b.ledger["relativeResidual"] < 1e-7
    end
end

@testset "branches come and go" begin
    for n in 0:3, k in 0:2

        n + k == 0 && continue
        m = grid(("awe", "generator", (; profile = AWE)),
            ("load", "load", (; profile = hold([0], [1400]))),
            [("b$i", "battery", (;)) for i in 1:n]...,
            [("s$i", "supercapacitor", (;)) for i in 1:k]...;
            ems = (; policy = "hybrid"), tStop = 100.0)
        r = simulate(m; reltol = 1e-6, abstol = 1e-8)
        @test r.status === :success
        @test r.ledger["relativeResidual"] < 1e-5
        n > 1 && @test maximum(abs, r["b1.i"] .- r["b2.i"]) < 1e-3     # equal devices share equally
    end
    m = awegrid(;
        ems = (; policy = "hybrid", assignments = Dict("sc" => "fast", "bat" => "slow")))
    @test isempty(check(m))
    removeblock!(m, "sc")
    d = only(filter(q -> q.severity === :error, check(m)))
    @test d.code == "dangling-assignment" && occursin("sc", d.message) && d.block == "ems"
end

@testset "limits hold and refusals are visible" begin
    # a nearly empty store and a load it cannot carry
    r = simulate(
        grid(("load", "load", (; profile = hold([0], [4000]), sheddable = 1.0)),
            ("sc", "supercapacitor", (; V0 = 65.0));
            ems = (; policy = "rule"), tStop = 20.0);
        reltol = 1e-7,
        abstol = 1e-9)
    @test r.status === :success
    @test minimum(r["sc.vint"]) >= 60 - 1e-9
    @test maximum(abs, r["sc.i"]) <= 100 * (1 + 1e-6)
    @test r.ledger["unserved"] > 0 && maximum(r["ems.status"]) == 1.0
    @test r.ledger["relativeResidual"] < 1e-6
    # surplus with a full store is curtailed
    r = simulate(
        grid(("pv", "pv", (; profile = hold([0], [4000]))),
            ("load", "load", (; profile = hold([0], [500]))),
            ("st", "store", (; energy = 0.01, soc0 = 0.9));
            ems = (; policy = "rule"), tStop = 60.0);
        reltol = 1e-7,
        abstol = 1e-9)
    @test r.status === :success && maximum(r["st.soc"]) <= 1 + 1e-9 &&
          r.ledger["curtailed"] > 0 && r.ledger["relativeResidual"] < 1e-6
    # nothing to absorb it and curtailment forbidden: the run ends and says why
    r = simulate(grid(("pv", "pv", (; profile = hold([0], [4000]), curtailable = false)),
        ("load", "load", (; profile = hold([0], [500])));
        ems = (; policy = "rule"), tStop = 60.0))
    @test r.status === :infeasible && occursin("overvoltage", r.message)
    # islanding mid-run
    r = simulate(grid(("load", "load", (; profile = hold([0], [2000]))),
        ("grid", "grid", (; available = hold([0, 5], [1, 0]))), ("bat", "battery", (;));
        ems = (; policy = "rule", assignments = Dict("bat" => "manual")), tStop = 8.0))
    @test r.status in (:success, :infeasible)
    @test all(==(0), r["grid.p"][r.t .> 5])
end

@testset "levels agree where both apply" begin
    st = ("st", "store", (; energy = 1.0, soc0 = 0.5, etad = 0.95, etac = 0.95, Pmax = 1e4))
    mk(; kw...) = grid(("awe", "generator", (; profile = AWE)),
        ("load", "load", (; profile = hold([0], [1400]))),
        st; ems = (; policy = "rule"), kw...)
    a = simulate(mk(mode = "dispatch", dispatchInterval = 5.0, tStop = 200.0))
    b = simulate(mk(tStop = 200.0); reltol = 1e-8, abstol = 1e-9)
    ca, cb = store(a, "st")["change"], store(b, "st")["change"]
    record(
        "levels", "stored-energy change, dispatch against dynamic, relative to throughput",
        abs(ca - cb) / flow(a, "st", "bus throughput"), 1e-3)
    @test abs(ca - cb) / flow(a, "st", "bus throughput") < 1e-3
    @test any(q -> occursin("bus voltage", q), a.meta["discarded"])
    @test_throws ModelError simulate(grid(
        ("drv", "drive", (;)); ems = (;), mode = "dispatch",
        dispatchInterval = 1.0, tStop = 10.0))
end

@testset "state of charge means the same at both levels" begin
    for (type, prm) in (("microgrid.store", (; energy = 2.0, etad = 0.9, etac = 0.9)),
        ("microgrid.battery",
        (; energy = 2.0, ocv = [150.0, 190.0, 200.0, 230.0],
            R = 0.0, etad = 0.9, etac = 0.9)))
        m = Model("soc")
        add_block!(m, "bus", "microgrid.bus")
        add_block!(m, "load", "microgrid.load"; profile = Dict("t" => [0.0, 900.0], "v" =>
            [1500.0, 300.0]))
        add_block!(m, "pv", "microgrid.pv"; profile = Dict("t" => [0.0, 900.0], "v" =>
            [0.0, 1500.0]))
        add_block!(m, "st", type; soc0 = 0.7, socmin = 0.25, socmax = 0.85, prm...)
        add_block!(m, "ems", "microgrid.ems"; policy = "rule")
        foreach(k -> connect!(m, "$k.bus" => "bus.bus"), ("load", "pv", "st", "ems"))
        experiment!(m; tStop = 1800, outputInterval = 60, reltol = 1e-7, abstol = 1e-9)
        a = simulate(m)
        experiment!(m; mode = "dispatch", dispatchInterval = 60)
        b = simulate(m)
        d = maximum(abs(OpenDynamics.sampleat(a.t, a["st.soc"], t) - x)
        for (t, x) in zip(b.t, b["st.soc"]))
        record("levels", "state of charge, $(split(type, '.')[2]), dispatch against dynamic", d, 1e-3)
        @test b["st.soc"][1] ≈ 0.7
    end
end
