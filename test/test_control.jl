# Control Systems reference cases C01–C07 and P01, against analytical results.
using OpenDynamics, Test, LinearAlgebra
using .RefModels
const OD = OpenDynamics

@testset "C01 first loop" begin
    r = simulate(RefModels.first_loop())
    @test r.status === :success
    @test length(r.t) == 501
    record("C01", "max |error| over 0–5 s",
        maximum(abs.(r["plant.y"] .- 2 .* (1 .- exp.(-3 .* r.t)) ./ 3)), 1e-6)
    record(
        "C01", "|y(1) − 0.6334752877547574|", abs(r["plant.y"][101] -
                                                  0.6334752877547574), 1e-6)
    rk = simulate(RefModels.first_loop(); solver = "rk4", dt = 0.01)
    record("C01", "fixed-step RK4, max |error|",
        maximum(abs.(rk["plant.y"] .- 2 .* (1 .- exp.(-3 .* rk.t)) ./ 3)), 1e-6)
    # observed order of the fixed-step method
    e(h) = (
        q = simulate(RefModels.first_loop(); solver = "rk4", dt = h, outputInterval = 0.1);
        maximum(abs.(q["plant.y"] .- 2 .* (1 .- exp.(-3 .* q.t)) ./ 3)))
    record("C01", "|RK4 convergence order − 4|", abs(log2(e(0.1) / e(0.05)) - 4), 0.35)
end

@testset "C02 retuning" begin
    m = RefModels.first_loop()
    a = simulate(m)
    setparam!(m, "gain.K", 4)
    b = simulate(m)
    @test b.meta["structuralCacheHit"]
    m.layout["scope"] = Dict{String, Any}("x" => 900, "y" => 300)
    c = simulate(m)
    @test c.meta["structuralCacheHit"]
    @test c.data == b.data
    record("C02", "|final value − 0.8|", abs(b["plant.y"][end] - 0.8), 1e-6)
    record("C02", "second run starts at |y|", abs(b["plant.y"][1]), 0.0)
    l = linearize(m, "ref.y", "plant.y")
    record("C02", "|pole + 5|", abs(eigvals(l.A)[1] + 5), 1e-6)
end

@testset "C03 sampled integrator" begin
    r = simulate(RefModels.sampled_integrator())
    k = findall(q -> abs(q * 10 - round(q * 10)) < 1e-12, r.t)
    ts, us = samples(r, "hold.y")
    @test ts == collect(0:10) ./ 10
    record("C03", "|x(1) − 0.6513215599|", abs(r["int.y"][end] - 0.6513215599), 1e-8)
    record("C03", "max |u[k] − 0.9^k|", maximum(abs.(us .- 0.9 .^ (0:10))), 1e-8)
    record("C03", "tick count − 11", abs(length(ts) - 11), 0)
end

@testset "C04 coincident clocks" begin
    run(; kw...) = simulate(RefModels.two_clocks(; kw...))
    r = run()
    tf, yf = samples(r, "fast.y")
    tl, yl = samples(r, "slow.y")
    @test (length(tf), length(tl)) == (51, 21)
    @test length(intersect(tf, tl)) == 11
    source(q) = q >= 0.1 ? 1.0 : 0.0
    @test yf == [0.0; source.(tf[1:(end - 1)])]
    @test yl == [0.0; source.(tl[1:(end - 1)])]
    # reversing the order of IDs changes nothing
    q = run(fast = "zz", slow = "aa", src = "mm")
    @test samples(q, "zz.y") == (tf, yf) && samples(q, "aa.y") == (tl, yl)
    record("C04", "ticks of 20 ms clock − 51", abs(length(tf) - 51), 0)
    record("C04", "ticks of 50 ms clock − 21", abs(length(tl) - 21), 0)
    record("C04", "shared instants − 11", abs(length(intersect(tf, tl)) - 11), 0)
end

@testset "C05 motor" begin
    r = simulate(RefModels.motor_open())
    record(
        "C05", "relative error of ω(20 s) against 40 rad/s", abs(r["motor.w"][end] / 40 -
                                                                 1), 1e-5)
    record("C05", "relative error of i(20 s) against 4 A", abs(r["motor.i"][end] / 4 - 1), 1e-5)
    A = [-2/0.1 -0.1/0.1; 0.1/0.01 -0.01/0.01]
    B = [12 / 0.1, 0.0]
    exact(t) = A \ ((exp(A * t) - I) * B)
    err = maximum(1:length(r.t)) do k
        maximum(abs.([r["motor.i"][k], r["motor.w"][k]] .- exact(r.t[k])))
    end
    record("C05", "max transient error against exp(At)", err, 1e-5)
    record("C05", "energy ledger residual", r.ledger["relativeResidual"], 1e-6)
end

@testset "C06 anti-windup" begin
    r = simulate(RefModels.saturating_pi())
    _, uo = samples(r, "pi.u")
    _, I = samples(r, "pi.I")
    @test uo[1:10] == ones(10)
    @test all(==(0), uo[11:end])
    @test all(==(0), I)
    record("C06", "max |u − expected|", maximum(abs.(uo .- [ones(10); zeros(11)])), 0)
    record("C06", "max |integral|", maximum(abs.(I)), 0)
end

@testset "C07 linear analysis" begin
    m = Model("G")
    add_block!(m, "u", "control.constant"; value = 0)
    add_block!(m, "g", "control.transfer_function"; num = [1], den = [1, 1])
    add_block!(m, "s", "control.scope")
    connect!(m, "u.y" => "g.u")
    connect!(m, "g.y" => "s.u1")
    l = linearize(m, "u.y", "g.y")
    G = (l.C * ((1im * I - l.A) \ l.B) + l.D)[1]
    record("C07", "||G(j1)| − 1/√2|", abs(abs(G) - 1 / sqrt(2)), 1e-8)
    record("C07", "|∠G(j1) + 45°|", abs(rad2deg(angle(G)) + 45), 1e-6)
    r = lqr([0.0 1; 0 0], [0.0; 1;;], Matrix(1.0I, 2, 2), fill(1.0, 1, 1))
    record("C07", "max |K − [1, √3]|", maximum(abs.(r.K .- [1 sqrt(3)])), 1e-10)
    record("C07", "Riccati residual", r.residual, 1e-10)
    err = try
        lqr([1.0 0; 0 -1], [0.0; 1;;], Matrix(1.0I, 2, 2), fill(1.0, 1, 1))
        nothing
    catch e
        e
    end
    @test err isa ModelError && err.diagnostics[1].code == "lqr-uncontrollable"
end

@testset "P01 RC circuit" begin
    r = simulate(RefModels.rc_circuit())
    record("P01", "|v_C(1 s) − 0.6321205588|", abs(r["c.v"][end] - 0.6321205588), 1e-6)
    record(
        "P01", "max node current imbalance (A)", maximum(abs.(r["r.i"] .- r["c.i"] .-
                                                              r["vm.i"])), 1e-12)
    record(
        "P01", "max source–loop current imbalance (A)", maximum(abs.(r["src.i"] .+
                                                                     r["r.i"])), 1e-12)
    m = RefModels.rc_circuit()
    removeblock!(m, "gnd")
    connect!(m, "src.n" => "c.n")
    connect!(m, "vm.n" => "c.n")
    @test any(d -> d.code == "no-reference", check(m))
    m = RefModels.rc_circuit()
    setparam!(m, "r.R", 2000)
    simulate(RefModels.rc_circuit())
    @test simulate(m).meta["structuralCacheHit"]
end

@testset "equivalent mass-spring-damper realisations" begin
    # m=1, c=0.4, k=4: transfer function, state space, and two integrators
    m = Model("msd")
    add_block!(m, "f", "control.step")
    add_block!(m, "tf", "control.transfer_function"; num = [1], den = [1, 0.4, 4])
    add_block!(m, "ss", "control.state_space"; A = [0 1; -4 -0.4],
        B = [0; 1;;], C = [1 0], D = [0;;])
    add_block!(m, "acc", "control.sum"; signs = "+--")
    add_block!(m, "v", "control.integrator")
    add_block!(m, "p", "control.integrator")
    add_block!(m, "kc", "control.gain"; K = 0.4)
    add_block!(m, "kk", "control.gain"; K = 4)
    add_block!(m, "s", "control.scope"; n = 3)
    RefModels.wire!(m, "f.y" => "tf.u", "f.y" => "ss.u", "f.y" => "acc.u1",
        "acc.y" => "v.u", "v.y" => "p.u", "v.y" => "kc.u", "p.y" => "kk.u",
        "kc.y" => "acc.u2", "kk.y" => "acc.u3", "tf.y" => "s.u1", "ss.y" => "s.u2", "p.y" => "s.u3")
    r = simulate(m; tStop = 10)
    wn, z = 2.0, 0.1
    wd = wn * sqrt(1 - z^2)
    exact = @. (1 - exp(-z * wn * r.t) * (cos(wd * r.t) + z * wn / wd * sin(wd * r.t))) / 4
    for sg in ("tf.y", "ss.y", "p.y")
        @test maximum(abs.(r[sg] .- exact)) < 1e-6
    end
end

@testset "events" begin
    # bouncing ball: resets located exactly; heights follow e^2 per bounce
    m = Model("ball")
    add_block!(m, "g", "control.constant"; value = -9.81)
    add_block!(m, "v", "control.integrator"; x0 = 0, reset = "falling", external = true)
    add_block!(m, "h", "control.integrator"; x0 = 1)
    add_block!(m, "rest", "control.gain"; K = -0.8)
    add_block!(m, "s", "control.scope")
    RefModels.wire!(m, "g.y" => "v.u", "v.y" => "h.u", "h.y" => "v.r",
        "v.y" => "rest.u", "rest.y" => "v.x0", "h.y" => "s.u1")
    r = simulate(m; tStop = 2)
    hits = [e.t for e in r.events if e.block == "v"]
    t1 = sqrt(2 / 9.81)
    @test abs(hits[1] - t1) < 1e-8
    @test abs(hits[2] - (t1 + 2 * 0.8 * t1)) < 1e-8
    @test r.status === :success
    # a relay without hysteresis around an integrator chatters and must say so
    m = Model("chatter")
    add_block!(m, "r", "control.relay"; on = 0, off = 0, yon = -1, yoff = 1)
    add_block!(m, "i", "control.integrator"; x0 = 0.5)
    add_block!(m, "s", "control.scope")
    RefModels.wire!(m, "i.y" => "r.u", "r.y" => "i.u", "r.y" => "s.u1")
    r = simulate(m; tStop = 2)
    @test r.status === :failed && occursin("chattering", r.message)
    setparam!(m, "r.on", 0.1)
    setparam!(m, "r.off", -0.1)
    r = simulate(m; tStop = 2)
    @test r.status === :success && count(e -> e.kind == "mode", r.events) > 5
end

@testset "saturated PID, noise and rates" begin
    m = RefModels.motor_open()
    removeblock!(m, "supply")
    add_block!(m, "ref", "control.step"; final = 30, unit = "rad/s")
    add_block!(m, "load", "control.step"; time = 5, final = 0.1, unit = "N·m")
    add_block!(m, "pi", "control.discrete_pid"; Kp = 0.5, Ki = 1.0,
        Ts = 0.01, lower = 0, upper = 24, unit = "V")
    RefModels.wire!(m, "ref.y" => "pi.r", "motor.w" => "pi.y",
        "pi.u" => "motor.v", "load.y" => "motor.tau")
    r = simulate(m; tStop = 15)
    @test abs(r["motor.w"][end] - 30) < 1e-2
    @test maximum(r["pi.u"]) <= 24
    n = Model("noise")
    add_block!(n, "n", "control.noise"; Ts = 0.01)
    add_block!(n, "s", "control.scope")
    connect!(n, "n.y" => "s.u1")
    @test simulate(n).data == simulate(n).data
    @test simulate(n).data != simulate(n; seed = 2).data
    bad = Model("rates")
    add_block!(bad, "u", "control.step")
    add_block!(bad, "a", "control.unit_delay"; Ts = 0.1)
    add_block!(bad, "b", "control.unit_delay"; Ts = 0.03)
    add_block!(bad, "s", "control.scope")
    RefModels.wire!(bad, "u.y" => "a.u", "a.y" => "b.u", "b.y" => "s.u1")
    @test any(d -> d.code == "rate-mismatch" && d.block == "b", check(bad))
    e = try
        simulate(RefModels.sampled_integrator(); solver = "rk4", dt = 0.03)
        nothing
    catch e
        e
    end
    @test e isa ModelError && e.diagnostics[1].code == "fixed-step" &&
          occursin("0.01 s", e.diagnostics[1].hint)
end

@testset "continuous PI sliding along its limit" begin
    # y' = -y + u, u = sat(v) at 1.2, v = 2(1 - y) + I, I' = 6(1 - y) unless frozen.
    # By hand: frozen until y = 0.4, then v slides along the limit until 6(1 - y) = 2(1.2 - y), that is
    # y = 0.9 at t = ln 4, and from there y'' + 3y' + 6y = 6 with y = 0.9, y' = 0.3.
    m = Model("sliding")
    add_block!(m, "ref", "control.constant"; value = 1.0)
    add_block!(m, "pi", "control.pid"; Kp = 2.0, Ki = 6.0, Kd = 0.0,
        lower = -1.2, upper = 1.2, antiwindup = "conditional")
    add_block!(m, "plant", "control.first_order")
    for w in ("ref.y" => "pi.r", "pi.u" => "plant.u", "plant.y" => "pi.y")
        connect!(m, w)
    end
    r = simulate(m; tStop = 6.0, outputInterval = 0.01, reltol = 1e-9, abstol = 1e-11)
    w = sqrt(6 - 1.5^2)
    exact(t) = t <= log(4) ? 1.2 * (1 - exp(-t)) :
               (s = t - log(4);
        1 + exp(-1.5s) * (-0.1 * cos(w * s) + (0.3 - 0.15) / w * sin(w * s)))
    @test r.status === :success
    @test maximum(abs, r["plant.y"] .- exact.(r.t)) <= 2.4e-3      # the band is 0.1 % of 2.4
    @test maximum(r["pi.u"]) <= 1.2
end

@testset "a switch inside the last step does not move the end of the run" begin
    # x' = ±1 between ±0.5: a triangle wave of period 2 s
    tri(t) = (q = mod(t + 0.5, 2.0); q <= 1 ? q - 0.5 : 1.5 - q)
    worst, late = 0.0, 0.0
    for solver in ("tsit5", "rk4", "euler"),
        T in (0.75, 1.0, 2.3, 3.6, 7.2, 20.0, 50.0, 123.4)

        m = Model("relay")
        add_block!(m, "int", "control.integrator"; x0 = 0)
        add_block!(m, "sw", "control.relay"; on = 0.5, off = -0.5, yon = -1, yoff = 1)
        connect!(m, "int.y" => "sw.u")
        connect!(m, "sw.y" => "int.u")
        r = simulate(m; tStop = T, solver, dt = 0.05)
        @test r.status === :success && r.t[end] == T && all(e -> e.t <= T, r.events)
        late = max(late, abs(r.meta["tEnd"] - T))
        worst = max(worst, abs(r.xend[1] - tri(T)))
    end
    record("X06", "end time differs from the stop time by [s]", late, 0)
    record("X06", "final state against the triangle wave", worst, 1e-9)
end

@testset "a signal that comes to rest exactly on a limit" begin
    # Two limiters in series with the same limit, a jump to exactly that limit, and staying there.
    for (first_, last_) in ((-3.0, 5.0), (5.0, -3.0), (0.0, 2.0), (2.0, 0.0))
        m = Model("rest")
        add_block!(m, "u", "control.step"; time = 0.5, initial = first_, final = last_)
        add_block!(m, "a", "control.saturation"; lower = -2, upper = 2)
        add_block!(m, "b", "control.saturation"; lower = -2, upper = 2)
        add_block!(m, "i", "control.integrator")
        foreach(w -> connect!(m, w), ("u.y" => "a.u", "a.y" => "b.u", "b.y" => "i.u"))
        experiment!(m; tStop = 1)
        r = simulate(m)
        @test r.status === :success &&
              abs(r["i.y"][end] - 0.5(clamp(first_, -2, 2) + clamp(last_, -2, 2))) < 1e-9
    end
    # a sampled controller held at its limit in front of a limiter of the same size
    m = Model("pi")
    add_block!(m, "r", "control.step"; time = 0.1, final = 10)
    add_block!(
        m, "c", "control.discrete_pid"; Kp = 5, Ki = 1, Ts = 0.01, lower = -3, upper = 3)
    add_block!(m, "s", "control.saturation"; lower = -3, upper = 3)
    add_block!(m, "p", "control.first_order"; K = 5, tau = 0.5)
    foreach(w -> connect!(m, w), (
        "r.y" => "c.r", "p.y" => "c.y", "c.u" => "s.u", "s.y" => "p.u"))
    experiment!(m; tStop = 2)
    r = simulate(m)
    @test r.status === :success && maximum(r["s.y"]) == 3
end
