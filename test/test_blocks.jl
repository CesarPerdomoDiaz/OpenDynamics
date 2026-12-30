# The blocks added after the first release, against exact solutions, invariants and published data.
using OpenDynamics, LinearAlgebra
const OD = OpenDynamics
"A block fed by a source: src → b, run for T."
function fed(
        type; src = ("control.sine", (;)), T = 10.0, dt = T / 1000, input = "u", prm...)
    m = Model("t")
    add_block!(m, "src", src[1]; src[2]...)
    add_block!(m, "b", type; prm...)
    connect!(m, "src.y" => "b.$input")
    experiment!(m; tStop = T, outputInterval = dt, reltol = 1e-9, abstol = 1e-11)
    return m
end
at(r, sig, t) = OD.sampleat(r.t, r[sig], t)

@testset "B01 switching and logic" begin
    m = Model("s")
    add_block!(m, "a", "control.sine")
    add_block!(m, "c", "control.sine"; phase = pi / 2)
    add_block!(m, "gt", "control.compare"; threshold = 0.5)
    add_block!(m, "lt", "control.compare"; op = "<")
    add_block!(m, "and", "control.logic"; op = "and")
    add_block!(m, "not", "control.logic"; op = "not")
    add_block!(m, "sw", "control.switch")
    add_block!(m, "I", "control.integrator")
    add_block!(m, "mm", "control.minmax"; op = "max")
    add_block!(m, "J", "control.integrator")
    for w in ("a.y" => "gt.a", "a.y" => "lt.a", "c.y" => "lt.b",
        "gt.y" => "and.u1", "lt.y" => "and.u2", "and.y" => "not.u1",
        "gt.y" => "sw.c", "a.y" => "sw.a", "c.y" => "sw.b", "sw.y" => "I.u",
        "a.y" => "mm.u1", "c.y" => "mm.u2", "mm.y" => "J.u")
        connect!(m, w)
    end
    experiment!(m; tStop = 2pi, outputInterval = 0.01, reltol = 1e-10, abstol = 1e-12)
    r = simulate(m)
    # sin where sin ≥ 1/2, i.e. from π/6 to 5π/6: √3. cos elsewhere: 0, since sin(π/6) = sin(5π/6).
    record("B01", "switch: integral over a period against √3", abs(r["I.y"][end] - sqrt(3)), 1e-8)
    record(
        "B01", "maximum of sin and cos: integral against 2√2", abs(r["J.y"][end] -
                                                                   2sqrt(2)), 1e-8)
    ts = [e.t for e in r.events if e.block == "sw"]
    record("B01", "switching instants against π/6 and 5π/6 [s]",
        maximum(abs, ts[1:2] .- [pi / 6, 5pi / 6]), 1e-9)
    @test all((r["and.y"] .== 1) .== ((r["gt.y"] .== 1) .& (r["lt.y"] .== 1))) &&
          all(r["not.y"] .== 1 .- r["and.y"])
end

@testset "B02 tables, steps and rates" begin
    r = simulate(fed("control.lookup"; src = ("control.clock", (;)),
        T = 3.0, x = [0.5, 1.0, 2.0], y = [1.0, 3.0, 2.0]))
    f(t) = t <= 0.5 ? 1.0 : t <= 1 ? 1 + 4(t - 0.5) : t <= 2 ? 3 - (t - 1) : 2.0
    record("B02", "table, held beyond its ends", maximum(abs, r["b.y"] .- f.(r.t)), 1e-12)
    r = simulate(fed("control.lookup"; src = ("control.clock", (;)), T = 3.0,
        x = [0.5, 1.0, 2.0], y = [1.0, 3.0, 2.0], outside = "extend"))
    record("B02", "table, extended", max(abs(r["b.y"][1] + 1), abs(r["b.y"][end] - 1)), 1e-12)
    m = Model("t2")
    add_block!(m, "a", "control.sine"; amplitude = 1.9, bias = 2)
    add_block!(m, "c", "control.clock")
    add_block!(m, "b", "control.lookup2"; x = [0.0, 1.0, 4.0],
        y = [0.0, 2.0, 5.0], z = [0 0 0; 0 2 5; 0 8 20])
    connect!(m, "a.y" => "b.u")
    connect!(m, "c.y" => "b.v")
    experiment!(m; tStop = 5)
    r = simulate(m)
    record(
        "B02", "2-D table of u·v reproduces u·v", maximum(abs, r["b.y"] .-
                                                               r["a.y"] .* r["c.y"]), 1e-12)
    r = simulate(fed("control.quantizer"; T = 2pi, dt = 0.01, q = 0.25))
    @test maximum(abs, r["b.y"] .- r["src.y"]) <= 0.125 + 1e-9 &&
          count(e -> e.block == "b", r.events) == 16           # levels ±0.125 … ±0.875, each passed twice
    r = simulate(fed(
        "control.rate_limiter"; src = ("control.step", (; time = 1.0, final = 3.0)),
        T = 5.0, up = 2.0, Tf = 1e-3))
    record("B02", "rate limiter during a 1.5 s rise",
        maximum(abs(at(r, "b.y", t) - 2(t - 1)) for t in 1.01:0.01:2.4), 1e-6)
    r = simulate(fed("control.discrete_rate_limiter";
        src = ("control.step", (; time = 0.05, final = 1.0)),
        T = 1.0, up = 3.0, down = 1.0, Ts = 0.1))
    t, v = samples(r, "b.y")
    record(
        "B02", "discrete rate limiter, 0.3 per sample", maximum(abs, v .-
                                                                     min.(1.0, 0.3 .*
                                                                               (0:10))), 1e-12)
end

@testset "B03 delays" begin
    w, Td = 20.0, 0.1
    r = simulate(fed(
        "control.delay"; src = ("control.sine", (; frequency = w)), T = 6.0, Td, n = 6))
    k = findall(>(4), r.t)
    record("B03", "Padé delay of a sine, two radians",
        maximum(abs, r["b.y"][k] .- sin.(w .* (r.t[k] .- Td))), 1e-5)
    # an integrator with gain K behind a delay becomes unstable at K = π/(2 Td)
    function verdict_(K)
        m = Model("d")
        add_block!(m, "r", "control.step")
        add_block!(m, "e", "control.sum")
        add_block!(m, "k", "control.gain"; K)
        add_block!(m, "d", "control.delay"; Td, n = 6)
        add_block!(m, "i", "control.integrator")
        foreach(q -> connect!(m, q),
            ("r.y" => "e.u1", "i.y" => "e.u2",
                "e.y" => "k.u", "k.y" => "d.u", "d.y" => "i.u"))
        experiment!(m; tStop = 1)
        return only(verify(m, Dict("checks" =>
            [Dict("kind" => "stable", "at" => "initial")]))["checks"])["margin"]
    end
    lo, hi = 10.0, 20.0
    for _ in 1:40
        c = (lo + hi) / 2
        verdict_(c) > 0 ? (lo = c) : (hi = c)
    end
    record(
        "B03", "critical gain of a delayed loop against π/(2Td)", abs(lo - pi / 2Td) /
                                                                  (pi / 2Td), 1e-6)
    r = simulate(fed("control.discrete_delay"; src = ("control.ramp", (;)),
        T = 2.0, n = 5, Ts = 0.1, x0 = -1.0))
    t, v = samples(r, "b.y")
    record("B03", "discrete delay of five samples",
        maximum(abs, v .- [i < 5 ? -1.0 : 0.1(i - 5) for i in 0:20]), 1e-12)
    r = simulate(fed("control.derivative"; src = ("control.sine", (; frequency = 3.0)), T = 5.0, Tf = 0.02))
    k = findall(>(1), r.t)
    G = 3im / (1 + 0.06im)
    record("B03", "filtered derivative against its frequency response",
        maximum(abs, r["b.y"][k] .- abs(G) .* sin.(3 .* r.t[k] .+ angle(G))), 1e-7)
end

@testset "B04 cart and pole" begin
    p = (M = 1.3, m = 0.4, l = 0.7, g = 9.81)
    r = simulate(fed("control.cart_pole"; src = ("control.constant", (; value = 0.0)),
        input = "F", T = 6.0, theta0 = 0.8, M = p.M, m = p.m, l = p.l))
    x, v, θ, ω = r["b.x"], r["b.v"], r["b.theta"], r["b.w"]
    E = @. 0.5(p.M + p.m) * v^2 + p.m * p.l * v * ω * cos(θ) + 0.5p.m * p.l^2 * ω^2 +
           p.m * p.g * p.l * cos(θ)
    record(
        "B04", "energy without force or friction, relative drift", maximum(abs, E .-
                                                                                E[1]) /
                                                                   abs(E[1]), 1e-7)
    record("B04", "horizontal momentum stays zero [kg·m/s]",
        maximum(abs, @. (p.M + p.m) * v + p.m * p.l * ω * cos(θ)), 1e-7)
    record("B04", "centre of mass stays put [m]",
        maximum(abs, @. (p.M + p.m) * (x - x[1]) + p.m * p.l * (sin(θ) - sin(θ[1]))), 1e-7)
    l = linearize(
        fed("control.cart_pole"; src = ("control.constant", (; value = 0.0)),
            input = "F", theta0 = 0.0, M = p.M, m = p.m, l = p.l),
        "src.y",
        "b.theta")
    record("B04", "unstable pole against √(g(M+m)/(M l))",
        abs(maximum(real, eigvals(l.A)) - sqrt(p.g * (p.M + p.m) / (p.M * p.l))), 1e-6)
    r = simulate(fed(
        "control.cart_pole"; src = ("control.sine", (; amplitude = 5.0, frequency = 3.0)),
        input = "F", T = 6.0, b = 0.6))
    record("B04", "energy balance with force and friction", r.ledger["relativeResidual"], 1e-8)
end

@testset "B05 permanent-magnet machine" begin
    P = (R = 0.5, Ld = 4e-3, Lq = 6e-3, psi = 0.12, pp = 4.0, J = 2e-3, b = 5e-4)
    function machine(vd, vq, tau; T = 2.0, prm...)
        m = Model("pm")
        add_block!(m, "vd", "control.constant"; value = vd)
        add_block!(m, "vq", "control.constant"; value = vq)
        add_block!(m, "tl", "control.constant"; value = tau)
        add_block!(m, "b", "control.pmsm"; prm...)
        foreach(w -> connect!(m, w), (
            "vd.y" => "b.vd", "vq.y" => "b.vq", "tl.y" => "b.tau"))
        experiment!(m; tStop = T, outputInterval = T / 200, reltol = 1e-9, abstol = 1e-11)
        return simulate(m)
    end
    r = machine(1.0, 2.0, 0.0; T = 0.05, J = 1e12)                                  # locked rotor: two independent RL circuits
    record("B05",
        "locked rotor currents against 1 − exp(−Rt/L) [A]",
        max(maximum(abs, r["b.id"] .- 2 .* (1 .- exp.(-P.R / P.Ld .* r.t))),
            maximum(abs, r["b.iq"] .- 4 .* (1 .- exp.(-P.R / P.Lq .* r.t)))),
        1e-7)
    r = machine(-3.0, 30.0, 0.8; T = 4.0)
    id, iq, w = r["b.id"][end], r["b.iq"][end], r["b.w"][end]
    we = P.pp * w
    # the voltage and torque equations, evaluated here with the final values
    res = [-3.0 - P.R * id + we * P.Lq * iq, 30.0 - P.R * iq - we * (P.Ld * id + P.psi),
        1.5P.pp * (P.psi * iq + (P.Ld - P.Lq) * id * iq) - P.b * w - 0.8]
    record("B05", "steady state satisfies voltage and torque equations", maximum(abs, res), 1e-5)
    record("B05", "energy balance from standstill", r.ledger["relativeResidual"], 1e-9)
    g = machine(0.0, 30.0, -1.0; T = 4.0)
    @test sum(q["energy"] for q in g.ledger["flows"] if q["name"] == "electrical input") <
          sum(q["energy"] for q in r.ledger["flows"] if q["name"] == "electrical input")
    @test g["b.p"][end] < 0 && g["b.p"][end] + abs(g["b.w"][end]) > 0                                                             # driven by its shaft it generates, less than it receives
end

@testset "B06 photovoltaic array and generator set" begin
    m = OD.fitmodule(32.9, 8.21, 26.3, 7.61)
    a, b_ = 3.87e-4, -3.74e-3
    v, i, p = OD.maxpower(OD.moduleat(m, 32.9, 1000, 25, a, b_))
    record("B06", "fitted module: power at standard conditions [W]", abs(p - 26.3 * 7.61), 1e-6)
    # Kyocera KC200GT data sheet, 800 W/m² at 47 °C: 142 W, 23.2 V, 6.13 A, 29.9 V. The fit has not seen these values.
    n = OD.moduleat(m, 32.9, 800, 47, a, b_)
    v, i, p = OD.maxpower(n)
    record("B06", "published power at 800 W/m², 47 °C, relative", abs(p / 142 - 1), 0.01)
    record("B06",
        "published voltage and current there, relative",
        max(abs(v / 23.2 - 1), abs(i / 6.13 - 1), abs(n.a * log1p(n.Iph / n.I0) / 29.9 -
                                                      1)),
        0.02)
    @test OD.fitmodule(32.9, 8.21, 32.5, 8.2) === nothing
    # one maximum is the largest power on a fine scan of the curve
    vs = range(0, n.a * log1p(n.Iph / n.I0); length = 200_001)
    record("B06",
        "maximum power against a scan of the curve",
        abs(maximum((q - OD.modulecurrent(n, q) * n.Rs) * OD.modulecurrent(n, q)
        for q in vs) - p),
        1e-6)
    day = Dict("t" => collect(0.0:3600:86400),
        "v" => [max(0.0, 900sin(pi * (h - 6) / 12)) * (6 <= h <= 18) for h in 0:24])
    function island(mode)
        q = Model("island")
        add_block!(q, "bus", "microgrid.bus")
        add_block!(q, "pv", "microgrid.pv_array"; irradiance = day,
            ambient = Dict("t" => [0.0, 43200.0], "v" => [12.0, 22.0]))
        add_block!(q, "load", "microgrid.load"; profile = Dict("t" => [0.0], "v" =>
            [600.0]))
        add_block!(q, "bat", "microgrid.battery"; energy = 8, soc0 = 0.5)
        add_block!(q, "gen", "microgrid.genset")
        add_block!(q, "ems", "microgrid.ems"; policy = "rule")
        foreach(k -> connect!(q, "$k.bus" => "bus.bus"), (
            "pv", "load", "bat", "gen", "ems"))
        experiment!(q; mode, tStop = mode == "dispatch" ? 86400 : 3 * 3600 + 7 * 3600,
            dispatchInterval = 900, outputInterval = 60, reltol = 1e-6, abstol = 1e-8)
        return q
    end
    r = simulate(island("dispatch"))
    @test r.status === :success && r.ledger["unserved"] < 1e-6 &&
          r.ledger["relativeResidual"] < 1e-9
    @test minimum(r["gen.p"]) >= 0 && maximum(r["pv.available"]) > 1300
    bad = Model("bad")
    add_block!(bad, "bus", "microgrid.bus")
    add_block!(bad, "pv", "microgrid.pv_array"; Imp = 8.2, Vmp = 32.5)
    connect!(bad, "pv.bus" => "bus.bus")
    @test any(q -> occursin("data-sheet", q.message), check(bad))
end
