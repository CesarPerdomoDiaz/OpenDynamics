# Verdicts against known mathematics: every expected number below is derived by hand, not by the simulator.
using OpenDynamics, LinearAlgebra
const OD = OpenDynamics
only1(r) = only(r["checks"])
function one(m, c; kw...)
    only1(verify(m, Dict{String, Any}("checks" => [c], (String(k) => v
    for (k, v) in kw)...)))
end

"wn = 1, damping z: y'' + 2 z y' + y = u, unit step."
function second(z; T = 30)
    m = Model("second")
    add_block!(m, "u", "control.step")
    add_block!(m, "sys", "control.transfer_function"; num = [1.0], den = [1.0, 2z, 1.0])
    connect!(m, "u.y" => "sys.u")
    experiment!(m; tStop = T, outputInterval = T / 4)       # so coarse that the plot shows nothing
    return m
end

@testset "V01 values between plot samples" begin
    z = 0.3
    m = second(z)
    wd = sqrt(1 - z^2)
    c = one(m, Dict("kind" => "overshoot", "signal" => "sys.y", "target" => 1, "limit" =>
        40))
    record(
        "V01", "overshoot against exp(−πζ/√(1−ζ²)) [%]", abs(c["measured"] -
                                                             100exp(-pi * z / wd)), 1e-3)
    record("V01", "time of the peak against π/ω_d [s]", abs(c["at"] - pi / wd), 2e-2)
    m1 = RefModels.first_loop()
    experiment!(m1; outputInterval = 5)
    c = one(m1, Dict("kind" => "rise", "signal" => "plant.y", "target" => 2 / 3, "limit" =>
        1))
    record("V01", "rise time against ln(9)/3 [s]", abs(c["measured"] - log(9) / 3), 1e-4)
    c = one(m1,
        Dict("kind" => "settling", "signal" => "plant.y",
            "target" => 2 / 3, "tolerance" => 2 / 150, "limit" => 2))
    record("V01", "settling time against ln(50)/3 [s]", abs(c["measured"] - log(50) / 3), 1e-4)
    s = Model("sine")
    add_block!(s, "a", "control.sine"; amplitude = 3, frequency = 2pi, bias = 1)
    add_block!(s, "g", "control.gain")
    connect!(s, "a.y" => "g.u")
    experiment!(s; tStop = 4, outputInterval = 1)
    v(k; kw...) = one(s,
        Dict{String, Any}("kind" => k, "signal" => "g.y", (String(a) => b
        for (a, b) in kw)...))["measured"]
    record("V01", "peak of 1 + 3 sin(2πt)", abs(v("maximum"; limit = 5) - 4), 2e-3)
    record("V01", "its RMS value against √5.5", abs(v("rms"; limit = 5) - sqrt(5.5)), 1e-3)
    record("V01", "its integral over 4 s", abs(v("integral"; limit = 5) - 4), 1e-3)
    record("V01",
        "a formula: |y − 1|",
        abs(one(s, Dict("kind" => "maximum", "signal" => "abs(g.y - 1)", "limit" => 4))["measured"] -
            3),
        2e-3)
end

@testset "V02 the stated uncertainty covers the true error" begin
    # The demand is placed at the exact value, a little inside and a little outside.
    exact(z) = 100exp(-pi * z / sqrt(1 - z^2))
    covered = 0
    n = 0
    for z in 0.1:0.05:0.8
        c = one(second(z), Dict("kind" => "overshoot", "signal" => "sys.y", "target" => 1, "limit" =>
            100))
        n += 1
        covered += abs(c["measured"] - exact(z)) <= c["uncertainty"]
    end
    println("      true error inside the stated uncertainty in $covered of $n cases")
    record("V02", "cases where the uncertainty was too small", n - covered, 0)
    m = second(0.3)
    st(l) = one(m, Dict("kind" => "overshoot", "signal" => "sys.y", "target" => 1, "limit" =>
        l))["status"]
    @test st(exact(0.3) * 1.01) == "passed" && st(exact(0.3)) == "inconclusive" &&
          st(exact(0.3) * 0.99) == "failed"
    # a limiter sitting on its limit meets that limit
    k = Model("limiter")
    add_block!(k, "u", "control.constant"; value = 5)
    add_block!(k, "s", "control.saturation"; lower = -1.7, upper = 1.7)
    connect!(k, "u.y" => "s.u")
    @test one(k, Dict("kind" => "maximum", "signal" => "s.y", "limit" => 1.7))["status"] ==
          "passed"
end

@testset "V03 nothing passes without evidence" begin
    m = RefModels.first_loop()
    ok = Dict("kind" => "maximum", "signal" => "plant.y", "limit" => 100)
    @test one(m, ok)["status"] == "passed"
    @test one(m, merge(ok, Dict("signal" => "plant.z")))["status"] == "invalid"
    @test one(m, merge(ok, Dict("to" => 50)))["status"] == "invalid"                                   # window beyond the run
    @test one(m, merge(ok, Dict("unit" => "V")); scenarios = [Dict("set" =>
        Dict("ref.unit" => "V"))])["status"] == "passed"   # gain and plant carry no unit
    @test verify(m, Dict("checks" => []))["status"] == "invalid"
    @test verify(m, Dict("checks" => [ok], "scenarios" =>
        [Dict("set" => Dict("plant.tau" => -1))]))["status"] == "invalid"
    u = RefModels.first_loop()
    setparam!(u, "err.signs", "++")
    experiment!(u; tStop = 2000)            # y grows without bound
    r = verify(u, Dict("checks" =>
        [Dict("kind" => "minimum", "signal" => "plant.y", "limit" => -1)]))
    @test r["status"] == "failed" && occursin("did not finish", r["checks"][1]["message"])
    b = Model("bus")
    add_block!(b, "bus", "microgrid.bus")
    add_block!(b, "load", "microgrid.load")
    connect!(b, "load.bus" => "bus.bus")
    r = verify(b, Dict("checks" =>
        [Dict("kind" => "maximum", "signal" => "bus.v", "limit" => 1000)]))   # trips, so the limit was never tested over the run
    @test r["status"] == "failed" && occursin("undervoltage", r["checks"][1]["message"])
    for (bad, word) in (
        (Dict("kind" => "maximum", "signal" => "plant.y", "limitt" => 1), "limitt"),
        (Dict("kind" => "maximun", "signal" => "plant.y", "limit" => 1), "maximum"),
        (Dict("kind" => "final", "signal" => "plant.y", "target" => 1), "tolerance"))
        e = try
            verify(m, Dict("checks" => [bad]))
            nothing
        catch err
            err
        end
        @test e isa ModelError && occursin(word, sprint(showerror, e))
    end
end

@testset "V04 stability of continuous and sampled loops" begin
    worst = 0.0
    for K in (0.5, 5.0, 20.0, 25.0), T in (0.1,)

        m = Model("zoh")
        add_block!(m, "r", "control.step")
        add_block!(m, "e", "control.sum")
        add_block!(m, "h", "control.zoh"; Ts = T)
        add_block!(m, "k", "control.gain"; K)
        add_block!(m, "p", "control.first_order")
        foreach(w -> connect!(m, w),
            ("r.y" => "e.u1", "p.y" => "e.u2",
                "e.y" => "h.u", "h.y" => "k.u", "k.y" => "p.u"))
        experiment!(m; tStop = 1)
        c = one(m, Dict("kind" => "stable"))
        ρ = abs(exp(-T) - K * (1 - exp(-T)))
        worst = max(worst, abs(-c["margin"] + 1 - ρ))
        @test (c["status"] == "passed") == (ρ < 1)
    end
    record("V04", "sampled loop: multiplier against e^−T − K(1 − e^−T)", worst, 1e-5)
    # sampled PI and a DC motor: the exact one-period map from a matrix exponential
    Kp, Ki, T = 0.3, 0.8, 0.02
    R, L, J, b, k = 2.0, 0.1, 0.01, 0.01, 0.1
    m = Model("pi")
    add_block!(m, "r", "control.step"; final = 5)
    add_block!(m, "pi", "control.discrete_pid"; Kp, Ki, Ts = T)
    add_block!(m, "motor", "control.dc_motor")
    foreach(w -> connect!(m, w), (
        "r.y" => "pi.r", "motor.w" => "pi.y", "pi.u" => "motor.v"))
    experiment!(m; tStop = 2)
    F = exp([-R/L -k/L 1/L; k/J -b/J 0; 0 0 0] * T)
    A, B = F[1:2, 1:2], F[1:2, 3]
    C = [0.0 1.0]                                    # u = −Kp·w + I, I⁺ = I − Ki·T·w
    M = [A-B*Kp*C B; -Ki*T*C 1.0]
    c = one(m, Dict("kind" => "stable"))
    record("V04", "sampled PI and motor: multiplier against the exact map",
        abs(-c["margin"] + 1 - maximum(abs, eigvals(M))), 1e-5)
    # L = K / (s (s + 1) (0.2 s + 1)): gain margin (1 + 1/0.2)/K
    K = 2.0
    m = Model("third")
    add_block!(m, "r", "control.step")
    add_block!(m, "e", "control.sum")
    add_block!(m, "g", "control.gain"; K)
    add_block!(m, "i", "control.integrator")
    add_block!(m, "p", "control.transfer_function"; num = [1.0], den = [0.2, 1.2, 1.0])
    foreach(w -> connect!(m, w),
        ("r.y" => "e.u1", "p.y" => "e.u2", "e.y" => "g.u", "g.y" => "i.u", "i.y" => "p.u"))
    gm = one(m, Dict("kind" => "gain_margin", "signal" => "g.y", "limit" => 6))["measured"]
    record("V04", "gain margin against 20 log(6/K) [dB]", abs(gm - 20log10(6 / K)), 1e-6)
    G(w) = K / (im * w * (im * w + 1) * (0.2im * w + 1))
    (a, c1) = (0.1, 10.0)
    for _ in 1:200
        w = (a + c1) / 2
        abs(G(w)) > 1 ? (a = w) : (c1 = w)
    end
    pm = 180 + rad2deg(angle(G(a)))
    for at in ("g.y", "i.y", "e.y")              # the margin belongs to the loop, not to the place where it is opened
        record("V04",
            "phase margin seen from $at [°]",
            abs(one(m, Dict("kind" => "phase_margin", "signal" => at, "limit" => 5))["measured"] -
                pm),
            1e-4)
    end
    setparam!(m, "g.K", 6.5)
    @test one(m, Dict("kind" => "phase_margin", "signal" => "g.y", "limit" => 5))["status"] ==
          "failed" && one(m, Dict("kind" => "stable"))["status"] == "failed"
end

@testset "V05 scenarios, protection and changed demands" begin
    m = RefModels.first_loop()
    e = Dict{String, Any}(
        "checks" => [Dict("id" => "end", "kind" => "final", "signal" => "plant.y",
            "target" => 2 / 3, "tolerance" => 0.05)],
        "vary" => Dict("plant.K" => Dict("relative" => 0.5)),
        "samples" => 20)
    r = verify(m, e; detail = true)
    # y = 2k/(1 + 2k): leaves the band first at the lower corner, k = 0.5
    @test r["status"] == "failed" && r["counterexample"]["set"]["plant.K"] == 0.5 &&
          r["scenarios"] == 23
    record("V05", "value at the counterexample against (1 − e^−10)/2",
        abs(r["checks"][1]["measured"] - (1 - exp(-10)) / 2), 1e-8)
    @test r == merge(verify(m, e; detail = true), Dict("seconds" => r["seconds"]))                          # the same seed gives the same runs
    p = Dict{String, Any}(
        "checks" => e["checks"], "protected" => OD.protectdigests(m, ["plant", "ref"]),
        "tunable" => Dict("gain.K" => [1, 10]))
    @test verify(m, p)["status"] == "passed"
    a = deepcopy(m)
    setparam!(a, "plant.tau", (1000, "ms"))
    @test verify(a, p)["status"] == "passed"     # the same value in another unit
    a = deepcopy(m)
    setparam!(a, "plant.tau", 0.5)
    @test verify(a, p)["problems"][1]["code"] == "protected-changed"
    a = deepcopy(m)
    setparam!(a, "gain.K", 50)
    @test verify(a, p)["problems"][1]["code"] == "out-of-range"
    a = deepcopy(m)
    removeblock!(a, "plant")
    @test verify(a, p)["status"] == "invalid"
    a = deepcopy(m)
    a.layout["plant"] = Dict{String, Any}("x" => 0, "y" => 0)
    a.graph.blocks["plant"].name = "Tank"
    @test verify(a, p)["status"] == "passed" && isempty(OD.stale(r, a, e))
    setparam!(a, "gain.K", 3)
    @test OD.stale(r, a, e) == ["the model has changed since"]
    q = deepcopy(e)
    q["checks"][1]["tolerance"] = 0.2
    @test OD.compareexperiments(e, q)[1]["change"] == "loosened" &&
          OD.compareexperiments(q, e)[1]["change"] == "tightened"
    q = deepcopy(e)
    empty!(q["checks"])
    @test OD.compareexperiments(e, q)[1]["change"] == "removed"
end

@testset "V06 would the checks notice a mistake?" begin
    m = RefModels.first_loop()
    weak = Dict("checks" =>
        [Dict("id" => "low", "kind" => "maximum", "signal" => "plant.y", "limit" => 0.9)])
    good = Dict("checks" => [
        Dict("id" => "end", "kind" => "final", "signal" => "plant.y",
            "target" => 2 / 3, "tolerance" => 0.01),
        Dict("id" => "fast", "kind" => "settling", "signal" => "plant.y",
            "target" => 2 / 3, "tolerance" => 0.02, "limit" => 1.3)])
    a, b = strength(m, weak), strength(m, good)
    println("      weak checks: ", a["message"], "\n      better checks: ", b["message"])
    @test b["score"] == 1.0 && a["score"] < 0.8 && !isempty(a["missed"])
    @test strength(m, Dict("checks" =>
        [Dict("kind" => "maximum", "signal" => "plant.y", "limit" => 0.1)]))["status"] ==
          "invalid"
    x = explaincheck(m,
        Dict("checks" => [Dict("id" => "end", "kind" => "minimum",
            "signal" => "plant.y", "limit" => 0.7, "from" => 4)]),
        "end")
    k = only(q for q in x["influences"] if q["parameter"] == "gain.K")
    @test k["helps"] == "increase"
    record(
        "V06", "sensitivity of y(4) to K against 0.05·K/(1+K)²", abs(k["change"] -
                                                                     0.1 / 9), 2e-4)
end

@testset "V07 tuning finds a known optimum" begin
    # Shortest 2 % settling of a second-order system: the overshoot just touches 2 %, ζ = |ln 0.02|/√(π² + ln² 0.02).
    ζ = -log(0.02) / sqrt(pi^2 + log(0.02)^2)
    m = Model("damping")
    add_block!(m, "u", "control.step")
    add_block!(m, "e", "control.sum"; signs = "+--")
    add_block!(m, "v", "control.integrator")
    add_block!(m, "x", "control.integrator")
    add_block!(m, "d", "control.gain"; K = 0.4)
    foreach(w -> connect!(m, w),
        ("u.y" => "e.u1", "x.y" => "e.u2", "d.y" => "e.u3",
            "e.y" => "v.u", "v.y" => "x.u", "v.y" => "d.u"))
    experiment!(m; tStop = 25)
    e = Dict(
        "checks" => [Dict("id" => "settle", "kind" => "settling", "signal" => "x.y",
            "target" => 1, "tolerance" => 0.02, "limit" => 20)],
        "tunable" => Dict("d.K" => [0.2, 4.0]),
        "objective" => Dict("minimize" => "settle"))
    t = tune(m, e; evaluations = 240, seed = 3)
    println("      damping ", round(t["set"]["d.K"] / 2; digits = 4), " (exact ",
        round(ζ; digits = 4), "), settling ", round(t["valueAfter"]; digits = 3),
        " s from ", round(t["valueBefore"]; digits = 2), " s")
    record(
        "V07", "tuned damping ratio against the exact optimum", abs(t["set"]["d.K"] / 2 -
                                                                    ζ), 5e-3)
    @test OD.paramat(m, "d.K") == 0.4 && t["status"] == "passed"
end

@testset "V08 every kind of check can pass and can fail" begin
    # The first loop: y = 2(1 − e^−3t)/3, u falls from 2 to 2/3. For each kind a demand that is met and at least one that is broken.
    m = RefModels.first_loop()
    hot = RefModels.first_loop()
    setparam!(hot, "err.signs", "++")
    experiment!(hot; tStop = 3)     # y' = y + 2, grows
    y(k; kw...) = Dict{String, Any}("kind" => k, "signal" => "plant.y", (String(a) => b
    for (a, b) in kw)...)
    motor = loadmodel(joinpath(
        @__DIR__, "..", "examples", "control", "motor-speed.od.json"))
    relay = Model("relay")
    add_block!(relay, "s", "control.sine"; frequency = 2pi)
    add_block!(relay, "r", "control.relay"; on = 0.5, off = -0.5)
    connect!(relay, "s.y" => "r.u")
    experiment!(relay; tStop = 3)
    cases = [(m, y("maximum"; limit = 0.7), y("maximum"; limit = 0.6)),
        (m, y("minimum"; limit = -0.1), y("minimum"; limit = 0.1)),
        (m, y("magnitude"; limit = 0.7), y("magnitude"; limit = 0.6)),
        (m, y("between"; lower = -0.1, upper = 0.7),
            y("between"; lower = 0.1, upper = 0.7)),
        (m, y("variation"; limit = 0.1, from = 1), y("variation"; limit = 0.01, from = 1)), (
            m, y("reach"; limit = 0.6), y("reach"; limit = 0.7)),
        (m, y("final"; target = 0.67, tolerance = 0.01),
            y("final"; target = 0.7, tolerance = 0.01)),
        (m, y("settling"; target = 0.667, tolerance = 0.02, limit = 1.5),
            y("settling"; target = 0.667, tolerance = 0.02, limit = 0.5)),
        (m, y("settling"; target = 0.667, tolerance = 0.02, limit = 1.5),
            y("settling"; target = 0.9, tolerance = 0.02, limit = 100)),                     # never gets there
        (m, y("overshoot"; target = 0.6, limit = 12),
            y("overshoot"; target = 0.6, limit = 10)), (
            m, y("rise"; target = 0.667, limit = 1),
            y("rise"; target = 0.667, limit = 0.5)),
        (m, y("rise"; target = 0.667, limit = 1), y("rise"; target = 1, limit = 100)),
        (m, y("rms"; limit = 0.7), y("rms"; limit = 0.5)), (
            m, y("mean"; lower = 0.6, upper = 0.7), y("mean"; upper = 0.6)),
        (m, y("integral"; lower = 3, upper = 3.2), y("integral"; lower = 3.2)),
        (m, y("reference"; data = Dict("t" => [0, 5], "v" => [0, 0.667]), limit = 0.01),
            y("reference"; data = Dict("t" => [0, 5], "v" => [0, 1]), limit = 0.01)),
        (m, Dict("kind" => "phase_margin", "signal" => "gain.y", "limit" => 100),
            Dict("kind" => "phase_margin", "signal" => "gain.y", "limit" => 130)),
        (motor,
            Dict("kind" => "energy", "quantity" => "loss", "limit" => 1500, "unit" => "J"),
            Dict("kind" => "energy", "quantity" => "loss", "limit" => 1, "unit" => "J")), (
            motor, Dict("kind" => "energy_balance"),
            Dict("kind" => "energy_balance", "limit" => 1e-30)),
        (relay, Dict("kind" => "events", "limit" => 6, "match" => "switch"),
            Dict("kind" => "events", "limit" => 5, "match" => "switch"))]
    for (model, good, bad) in cases
        a, b = one(model, good), one(model, bad)
        (a["status"] == "passed" && b["status"] == "failed") ||
            println("      ", good["kind"], ": ", a["status"], " ",
                a["message"], " | ", b["status"], " ", b["message"])
        @test a["status"] == "passed" && b["status"] == "failed"
    end
    @test one(m, Dict("kind" => "stable"))["status"] == "passed" &&
          one(hot, Dict("kind" => "stable"))["status"] == "failed"
    @test one(hot, y("settling"; target = 0.667, tolerance = 0.02, limit = 100))["status"] ==
          "failed" &&
          one(m, Dict("kind" => "gain_margin", "signal" => "gain.y", "limit" => 6))["status"] ==
          "passed"
    @test Set(string(c[2]["kind"]) for c in cases) ∪ Set(["stable", "gain_margin"]) ==
          Set(string(k.kind) for k in OD.CHECKKINDS)      # none forgotten; V04 breaks a gain margin
    # an inverted controller is the plainest mistake of all
    e = Dict("checks" =>
        [Dict("kind" => "settling", "signal" => "motor.w", "target" => 60,
            "tolerance" => 1.2, "from" => 0.5, "to" => 5.9, "limit" => 3)])
    inv = deepcopy(motor)
    for k in ("Kp", "Ki")
        inv.graph.blocks["pi"].params[k] *= -1
    end
    @test verify(motor, e)["status"] == "passed" && verify(inv, e)["status"] == "failed" &&
          strength(motor, e)["score"] > 0.4
end

@testset "V09 stability is not judged through an active limit" begin
    for (type, extra) in (("control.pid", (;)), ("control.discrete_pid", (; Ts = 0.05)))
        m = Model("sat")
        add_block!(m, "r", "control.step"; final = 10)
        add_block!(m, "c", type; Kp = 2, Ki = 1, lower = -3, upper = 3, extra...)
        add_block!(m, "p", "control.first_order")
        foreach(w -> connect!(m, w), ("r.y" => "c.r", "p.y" => "c.y", "c.u" => "p.u"))
        experiment!(m; tStop = 5)
        c = one(m, Dict("kind" => "stable"))
        @test c["status"] == "inconclusive" && occursin("limit", c["message"])      # 10 is out of reach with 3
        setparam!(m, "r.final", 1)
        experiment!(m; tStop = 20)
        c = one(m, Dict("kind" => "stable"))
        @test c["status"] == "passed"
        # s² + 3s + 1 = 0: the unused derivative state of the controller is no pole at zero
        type == "control.pid" && record("V09", "PI loop: slowest pole against (−3 + √5)/2",
            abs(-c["margin"] - (-3 + sqrt(5)) / 2), 1e-6)
    end
    m = RefModels.first_loop()
    add_block!(m, "l", "control.saturation"; lower = -0.5, upper = 0.5)
    filter!(q -> q.second.to != ("plant", "u"), m.graph.wires)
    connect!(m, "gain.y" => "l.u")
    connect!(m, "l.y" => "plant.u")
    @test one(m, Dict("kind" => "stable"))["status"] == "inconclusive"
end
