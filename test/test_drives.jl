# Machines, three-phase networks, shafts, drives and vehicles against solutions obtained another way.
using OpenDynamics, Test, LinearAlgebra
const DR = OpenDynamics
join!(m, ps...) = foreach(p -> connect!(m, p), ps)
rel(a, b) = abs(a - b) / max(abs(b), 1e-12)
const VPK = 400 * sqrt(2 / 3)
const W50 = 100pi
finish(r) = (r.status === :success || error(r.message); r)
codes(m) = [d.code for d in check(m) if d.severity === :error]
const HEAVY = 1e7        # an inertia that keeps the speed where it starts

"Steady state of an induction machine from its equivalent circuit: torque, complex power."
function circuitpoint(
        w; Rs = 0.8, Rr = 0.6, Ll = 4e-3, Lm = 0.12, pp = 2, V = VPK, vr = 0.0)
    s = 1 - pp * w / W50
    # stator loop and rotor loop with the rotor equation divided by the slip
    M = [Rs+im*W50*(Ll+Lm) im*W50*Lm; im*W50*Lm Rr/s+im*W50*(Ll+Lm)]
    i = M \ [V, vr / s]
    return 1.5pp * Lm * imag(i[1] * conj(i[2])), 1.5 * V * conj(i[1]), i
end

@testset "D01 induction machine, equivalent circuit" begin
    worst = 0.0
    for w in (0.0, 120.0, 150.0, 165.0)
        m = Model("slip")
        add_block!(m, "g", "ac.grid")
        add_block!(m, "m", "machine.induction"; J = HEAVY, w0 = w)
        join!(m, "g.ac" => "m.ac")
        experiment!(m; tStop = 0.02, outputInterval = 1e-3)
        r = finish(simulate(m))
        T, S, i = circuitpoint(w)
        worst = max(worst, rel(r["m.torque"][end], T), rel(r["m.p"][end], real(S)),
            rel(r["m.q"][end], imag(S)), rel(r["m.i"][end], abs(i[1]) / sqrt(2)))
    end
    record("D01", "torque, power and current at four speeds, rel. error", worst, 1e-6)
end

@testset "D02 induction machine, model in phase quantities" begin
    # Three stator and three rotor windings with inductances that depend on the rotor angle; own Runge-Kutta loop.
    Rs, Rr, Ll, Lm, pp, J, load = 0.8, 0.6, 4e-3, 0.12, 2, 0.05, 20.0
    M0 = 2Lm / 3
    C3(a) = [cos(a) cos(a + 2pi / 3) cos(a - 2pi / 3);
             cos(a - 2pi / 3) cos(a) cos(a + 2pi / 3);
             cos(a + 2pi / 3) cos(a - 2pi / 3) cos(a)]
    self = Ll * I(3) + M0 * [1 -0.5 -0.5; -0.5 1 -0.5; -0.5 -0.5 1]
    function f(x, t)
        flux, speed, a = x[1:6], x[7], pp * x[8]
        L = [self M0*C3(a); M0*C3(a)' self]
        i = L \ flux
        v = [VPK * cos(W50 * t), VPK * cos(W50 * t - 2pi / 3),
            VPK * cos(W50 * t + 2pi / 3), 0, 0, 0]
        dC = (C3(a + 1e-5) - C3(a - 1e-5)) / 2e-5
        tq = pp * M0 * dot(i[1:3], dC * i[4:6])
        return [v - [Rs * i[1:3]; Rr * i[4:6]]; (tq - load * tanh(100speed / 150)) / J;
                speed],
        tq
    end
    x, h, T, w = zeros(8), 2.5e-5, Float64[], Float64[]
    for k in 0:8000
        t = k * h
        k1, Tk = f(x, t)
        k % 40 == 0 && (push!(T, Tk); push!(w, x[7]))
        k2, _ = f(x + h / 2 * k1, t + h / 2)
        k3, _ = f(x + h / 2 * k2, t + h / 2)
        k4, _ = f(x + h * k3, t + h)
        x += h / 6 * (k1 + 2k2 + 2k3 + k4)
    end
    m = Model("start")
    add_block!(m, "g", "ac.grid")
    add_block!(m, "m", "machine.induction"; J, start = "switched on")
    add_block!(m, "l", "shaft.load"; kind = "constant", T = load, wn = 150.0)
    join!(m, "g.ac" => "m.ac", "m.shaft" => "l.shaft")
    experiment!(m; tStop = 0.2, outputInterval = 1e-3, reltol = 1e-9, abstol = 1e-9)
    r = finish(simulate(m))
    at = [findfirst(>=(t - 1e-9), r.t) for t in 0:1e-3:0.2]
    record("D02",
        "start-up torque, largest difference [N·m] of $(round(Int, maximum(abs, T)))",
        maximum(abs.(r["m.torque"][at] .- T)), 0.02)
    record(
        "D02", "start-up speed, largest difference [rad/s]", maximum(abs.(r["m.w"][at] .-
                                                                          w)), 0.002)
    @test w[end] > 140
    record("D02", "energy balance", r.ledger["relativeResidual"], 1e-6)
end

@testset "D03 synchronous machine" begin
    # Load angle: with stator resistance from the voltage equations of the steady state, and without it from the textbook formula
    # P = 1.5·(E·V/X_d·sin δ + V²/2·(1/X_q − 1/X_d)·sin 2δ). Without resistance nothing damps the 50 Hz component left by the start,
    # so that case is averaged over whole periods.
    Xd, Xq = W50 * (1.5e-3 + 0.024), W50 * (1.5e-3 + 0.014)
    power(d) = 1.5 * (VPK^2 / Xd * sin(d) + VPK^2 / 2 * (1 / Xq - 1 / Xd) * sin(2d))
    m = Model("generator")
    add_block!(m, "g", "ac.grid")
    add_block!(m, "m", "machine.synchronous"; J = 0.5)
    add_block!(m, "drive", "shaft.torque")
    add_block!(m, "T", "control.ramp"; slope = 20.0)
    add_block!(m, "top", "control.saturation"; lower = 0.0, upper = 60.0)
    join!(m, "g.ac" => "m.ac", "m.shaft" => "drive.shaft",
        "T.y" => "top.u", "top.y" => "drive.tau")
    experiment!(m; tStop = 15, outputInterval = 0.01)
    r = finish(simulate(m))
    d = r["m.delta"][end]
    v = VPK * cis(pi / 2 - d)
    i = [0.2 -Xq; Xd 0.2] \ [real(v), imag(v) - VPK]
    record("D03", "power at the final load angle, rel. error",
        rel(r["m.p"][end], 1.5 * (real(v) * i[1] + imag(v) * i[2])), 1e-5)
    record("D03", "power against shaft power less copper loss, rel. error",
        rel(-r["m.p"][end], 60 * W50 / 2 - 1.5 * 0.2 * (i[1]^2 + i[2]^2)), 1e-5)
    m0 = deepcopy(m)
    setparam!(m0, "m.Rs", 0.0)
    m0.experiment["outputInterval"] = 0.001
    m0.experiment["tStop"] = 20
    q = finish(simulate(m0))
    last_ = (length(q.t) - 199):length(q.t)          # ten periods
    record("D03", "without resistance: mean power against the formula, rel. error",
        rel(-sum(q["m.p"][last_]) / 200, sum(power, q["m.delta"][last_]) / 200), 1e-4)
    record("D03", "energy balance", r.ledger["relativeResidual"], 1e-6)
    # beyond the steepest load the machine falls out of step
    limit = maximum(power, 0:0.001:pi) / (W50 / 2)
    m2 = deepcopy(m)
    setparam!(m2, "m.Rs", 0.0)
    setparam!(m2, "top.upper", 1.3limit)
    setparam!(m2, "T.slope", 50.0)
    @test finish(simulate(m2))["m.delta"][end] > 2pi
    # at no load and excitation 1 nothing flows
    m3 = Model("idle")
    add_block!(m3, "g", "ac.grid")
    add_block!(m3, "m", "machine.synchronous")
    connect!(m3, "g.ac" => "m.ac")
    experiment!(m3; tStop = 1)
    record("D03", "current at no load and excitation 1 [A]", maximum(finish(simulate(m3))["m.i"]), 1e-6)
end

@testset "D04 permanent-magnet machine, two formulations" begin
    prm = (; Ld = 4e-3, Lq = 6e-3, psi = 0.12, pp = 4.0, J = 2e-3, b = 5e-4)
    m = Model("two")
    add_block!(m, "a", "control.pmsm"; R = 0.5, prm...)
    add_block!(m, "vd", "control.constant"; value = -3.0)
    add_block!(m, "vq", "control.constant"; value = 30.0)
    # the same machine on a grid of 40 V at 50 Hz seen in network coordinates, and in its own by a transformation of the results
    add_block!(m, "bus", "microgrid.bus"; V0 = 400.0)
    add_block!(m, "bat", "ev.battery"; soc0 = 0.9)
    add_block!(m, "inv", "drive.inverter")
    add_block!(m, "m", "machine.pmsm"; Rs = 0.5, prm...)
    add_block!(m, "v", "control.mux")
    add_block!(m, "pp", "control.gain"; K = 4.0)
    join!(m, "vd.y" => "a.vd", "vq.y" => "a.vq", "vd.y" => "v.u1",
        "vq.y" => "v.u2", "v.y" => "inv.v", "m.w" => "pp.u", "pp.y" => "inv.wf",
        "inv.ac" => "m.ac", "inv.bus" => "bus.bus", "bat.bus" => "bus.bus")
    experiment!(m; tStop = 0.3, outputInterval = 1e-3)
    r = finish(simulate(m))
    record("D04", "speed, largest difference [rad/s] of $(round(Int, r["a.w"][end]))",
        maximum(abs.(r["a.w"] .- r["m.w"])), 1e-5)
    record(
        "D04", "current q, largest difference [A]", maximum(abs.(r["a.iq"] .-
                                                                 r["m.iq"])), 1e-5)
    record("D04", "energy balance", r.ledger["relativeResidual"], 1e-6)
    # The rotor angle must not matter when the coordinates turn with the grid: a machine at synchronous speed carries P = 1.5·Re(v·i*)
    g = Model("grid")
    add_block!(g, "g", "ac.grid"; V = 40.0)
    add_block!(
        g, "m", "machine.pmsm"; Rs = 0.5, prm..., J = HEAVY, w0 = W50 / 4, delta0 = -70.0)
    connect!(g, "g.ac" => "m.ac")
    experiment!(g; tStop = 0.3, outputInterval = 1e-3)
    q = finish(simulate(g))
    d = deg2rad(-70.0)
    v = 40 * sqrt(2 / 3) * cis(-d)
    i = [0.5 -W50*6e-3; W50*4e-3 0.5] \ [real(v), imag(v) - W50 * 0.12]
    record("D04", "torque on a grid against the steady state, rel. error",
        rel(q["m.torque"][end], 1.5 * 4 * (0.12 - 2e-3 * i[1]) * i[2]), 1e-5)
end

"A motor on an inverter with its controller, asked for a torque."
function drive(machine, controller, mprm, cprm; T = 100.0, load = NamedTuple(),
        stop = 1.0, bus = (; V0 = 370.0, C = 5e-3), extra...)
    m = Model("drive")
    add_block!(m, "bus", "microgrid.bus"; bus...)
    add_block!(m, "bat", "ev.battery")
    add_block!(m, "inv", "drive.inverter")
    add_block!(m, "m", machine; mprm...)
    add_block!(m, "c", controller; cprm...)
    add_block!(m, "T", "control.step"; time = 0.05, final = T)
    join!(m, "inv.bus" => "bus.bus", "bat.bus" => "bus.bus", "inv.ac" => "m.ac",
        "T.y" => "c.torque", "m.w" => "c.w", "inv.i" => "c.i",
        "bus.v" => "c.vbus", "c.v" => "inv.v", "c.wf" => "inv.wf")
    isempty(load) ||
        (add_block!(m, "l", "shaft.load"; load...); connect!(m, "m.shaft" => "l.shaft"))
    experiment!(m; tStop = stop, outputInterval = 1e-3, extra...)
    return m
end

@testset "D05 torque per ampere and field weakening" begin
    psi, Ld, Lq, pp, Imax = 0.07, 0.25e-3, 0.6e-3, 4.0, 400.0
    top, ids = DR.besttorque(psi, Ld, Lq, pp, Imax)
    torque(d, q) = 1.5pp * (psi + (Ld - Lq) * d) * q
    worst = 0.0
    for (k, T) in enumerate(range(0, top; length = 41))
        k == 1 && continue
        # brute force: the smallest current over a fine grid of id
        best = minimum(hypot(d, T / (1.5pp * (psi + (Ld - Lq) * d)))
        for d in (-Imax):0.05:0.0)
        worst = max(worst, hypot(ids[k], T / (1.5pp * (psi + (Ld - Lq) * ids[k]))) / best -
                           1)
    end
    record("D05", "current above the smallest found by search, rel.", worst, 1e-6)
    record("D05", "largest torque against search, rel. error",
        rel(top, maximum(torque(d, sqrt(Imax^2 - d^2)) for d in (-Imax):0.05:0.0)), 1e-6)
    r = finish(simulate(drive("machine.pmsm", "drive.foc", (; J = HEAVY, w0 = 100.0),
        (;); T = 100.0, stop = 0.2)))
    record("D05", "torque reached at low speed, rel. error", rel(r["m.torque"][end], 100.0), 1e-4)
    # above base speed: less than the limit, and more than without weakening
    for (what, w) in ("weak" => 0.0, "on" => 200.0)
        r = finish(simulate(drive("machine.pmsm", "drive.foc", (; J = HEAVY, w0 = 900.0),
            (; weaken = w); T = 60.0, stop = 1.5)))
        what == "on" ?
        (
            record("D05", "torque at 900 rad/s with field weakening, rel. error",
                rel(r["m.torque"][end], 60.0), 1e-3);
            record("D05", "voltage used of the limit", r["inv.use"][end], 0.96);
            @test r["m.id"][end] < -50) : @test r["m.torque"][end] < 40
        record("D05", "energy balance, $what", r.ledger["relativeResidual"], 1e-5)
    end
end

@testset "D06 network against phasors" begin
    # grid – transformer – node a (capacitor, resistive load) – line – node b (resistive load, inductive load)
    m = Model("net")
    add_block!(m, "g", "ac.grid"; V = 20000.0)
    add_block!(m, "tr", "ac.transformer"; S = 50e3)
    add_block!(m, "c", "ac.capacitor"; Q = 8e3)
    add_block!(m, "r1", "ac.load"; P = 12e3)
    add_block!(m, "ln", "ac.line"; R = 0.2, L = 0.6e-3)
    add_block!(m, "r2", "ac.load"; P = 5e3)
    add_block!(m, "z", "ac.load"; kind = "inductive", P = 8e3, Q = 6e3)
    join!(m, "g.ac" => "tr.a", "tr.b" => "c.ac", "c.ac" => "r1.ac",
        "tr.b" => "ln.a", "ln.b" => "r2.ac", "ln.b" => "z.ac")
    experiment!(m; tStop = 1.5, outputInterval = 0.01, reltol = 1e-9, abstol = 1e-9)
    r = finish(simulate(m))
    Zb = 400^2 / 50e3
    Zt = Zb * (0.01 + im * sqrt(0.04^2 - 0.01^2))
    Y1 = 12e3 / 400^2 + im * 8e3 / 400^2
    Yl = 1 / (0.2 + im * W50 * 0.6e-3)
    Y2 = 5e3 / 400^2 + (8e3 - 6e3im) / 400^2
    v = [1/Zt+Y1+Yl -Yl; -Yl Yl+Y2] \ [VPK / Zt, 0]
    S = 1.5 * VPK * conj((VPK - v[1]) / Zt)
    record("D06", "power from the grid, rel. error",
        max(rel(r["g.p"][end], real(S)), rel(r["g.q"][end], imag(S))), 1e-5)
    record(
        "D06", "line current, rel. error", rel(r["ln.i"][end], abs((v[1] - v[2]) * Yl) /
                                                               sqrt(2)), 1e-5)
    record(
        "D06", "power of the far load, rel. error", rel(r["z.p"][end], 1.5 * abs2(v[2]) *
                                                                       8e3 / 400^2), 1e-5)
    record("D06", "energy balance", r.ledger["relativeResidual"], 1e-6)
    # a converter follows P and Q in both directions
    k = Model("charger")
    add_block!(k, "g", "ac.grid")
    add_block!(k, "k", "ac.converter")
    add_block!(k, "bus", "microgrid.bus"; V0 = 370.0)
    add_block!(k, "bat", "ev.battery")
    add_block!(k, "P", "control.step"; time = 0.5, initial = 10e3, final = -8e3)
    add_block!(k, "Q", "control.constant"; value = -3e3)
    join!(k, "g.ac" => "k.ac", "k.bus" => "bus.bus",
        "bat.bus" => "bus.bus", "P.y" => "k.pref", "Q.y" => "k.qref")
    experiment!(k; tStop = 1, outputInterval = 0.01)
    q = finish(simulate(k))
    a = findfirst(>=(0.49), q.t)
    record("D06", "converter power, both directions, rel. error",
        max(rel(q["k.p"][a], 10e3), rel(q["k.p"][end], -8e3), rel(q["k.q"][end], -3e3)),
        1e-5)
    record("D06", "converter energy balance", q.ledger["relativeResidual"], 1e-6)
end

@testset "D07 shafts" begin
    m = Model("gear")
    add_block!(m, "T", "control.constant"; value = 10.0)
    add_block!(m, "t", "shaft.torque")
    add_block!(m, "j1", "shaft.inertia"; J = 0.2)
    add_block!(m, "g", "shaft.gear"; ratio = 5.0, J = 0.1)
    add_block!(m, "j2", "shaft.inertia"; J = 10.0, w0 = 2.0)
    join!(m, "T.y" => "t.tau", "t.shaft" => "j1.shaft",
        "j1.shaft" => "g.a", "g.b" => "j2.shaft")
    experiment!(m; tStop = 2)
    r = finish(simulate(m))
    record("D07",
        "speed through a gear, rel. error",
        max(rel(r["j2.w"][end], 2 + 2 * 50 / (10 + 25 * 0.3)), rel(r["j1.w"][end], 5 *
                                                                                   r["j2.w"][end])),
        1e-9)
    f = Model("flex")
    add_block!(f, "a", "shaft.inertia"; J = 0.5, w0 = 1.0)
    add_block!(f, "s", "shaft.flexible"; k = 800.0, d = 0.0)
    add_block!(f, "b", "shaft.inertia"; J = 2.0)
    join!(f, "a.shaft" => "s.a", "s.b" => "b.shaft")
    experiment!(f; tStop = 0.5, outputInterval = 1e-3)
    q = finish(simulate(f))
    w = sqrt(800 * (1 / 0.5 + 1 / 2.0))
    record("D07", "torsional vibration against the exact solution [rad/s]",
        maximum(abs.(q["a.w"] .- (0.2 .+ 0.8 .* cos.(w .* q.t)))), 1e-6)
    record("D07", "energy balance", q.ledger["relativeResidual"], 1e-7)
end

@testset "D08 vehicle" begin
    # coasting: m·dv/dt = −(a + b·v²) has v = √(a/b)·tan(φ0 − t·√(a·b)/m)
    m = Model("coast")
    add_block!(m, "car", "ev.vehicle"; v0 = 30.0)
    experiment!(m; tStop = 100, outputInterval = 1.0)
    r = finish(simulate(m))
    a, b, M = 0.010 * 1600 * 9.81, 0.5 * 1.2 * 0.62, 1600 + 4 / 0.32^2
    v = [sqrt(a / b) * tan(atan(30 / sqrt(a / b)) - t * sqrt(a * b) / M) for t in r.t]
    record("D08", "coasting speed, largest error [m/s]", maximum(abs.(r["car.v"] .- v)), 1e-6)
    record("D08", "energy balance", r.ledger["relativeResidual"], 1e-7)
    len(c) = ((t, v) = DR.cyclepoints(c);
        sum(diff(t) .* (v[1:(end - 1)] .+ v[2:end]) ./ 2) / 1000)
    # published lengths: 0.994 km and 6.955 km. The second includes pauses that are left out here.
    record("D08", "urban cycle, error of its length [km]", abs(len("urban") - 0.994), 0.001)
    record(
        "D08", "extra-urban cycle, error of its length [km]", abs(len("extra-urban") -
                                                                  6.955), 0.05)
    @test DR.cyclepoints("combined")[1][end] == 1180
end

function car(; Tregen = 120.0, stop = 195.0, slope = 0.0)
    m = Model("car")
    add_block!(m, "cyc", "ev.cycle")
    add_block!(m, "d", "ev.driver"; Tregen)
    add_block!(m, "bus", "microgrid.bus"; C = 5e-3, V0 = 378.0)
    add_block!(m, "bat", "ev.battery")
    add_block!(m, "em", "drive.motor")
    add_block!(m, "g", "shaft.gear"; b = 0.002)
    add_block!(m, "car", "ev.vehicle")
    add_block!(m, "s", "control.constant"; value = slope)
    join!(m, "cyc.v" => "d.vref", "car.v" => "d.v", "d.torque" => "em.torque",
        "d.brake" => "car.brake", "em.bus" => "bus.bus", "bat.bus" => "bus.bus",
        "em.shaft" => "g.a", "g.b" => "car.shaft", "s.y" => "car.slope")
    experiment!(m; tStop = stop, outputInterval = 0.1, reltol = 1e-6, abstol = 1e-6)
    return m
end
@testset "D09 electric car on the urban cycle" begin
    r, n = finish(simulate(car())), finish(simulate(car(; Tregen = 0.0)))
    record("D09", "speed error [m/s]", maximum(abs.(r["car.v"] .- r["cyc.v"])), 0.5)
    record("D09", "energy balance", max(r.ledger["relativeResidual"], n.ledger["relativeResidual"]), 1e-5)
    @test r["bat.used"][end] < 0.85 * n["bat.used"][end]          # recovery pays
    @test r["car.x"][end] ≈ 994 atol = 5
    up = finish(simulate(car(; slope = 0.05, stop = 60.0)))
    record("D09", "height against slope times distance [m]",
        abs(up["car.height"][end] - 0.05 * up["car.x"][end]), 1e-6)
end

@testset "D10 induction motor under field-oriented control" begin
    r = finish(simulate(drive("machine.induction", "drive.induction_foc",
        (; J = HEAVY, w0 = 100.0, start = "switched on"), (;);
        T = 30.0, stop = 1.5, bus = (; V0 = 375.0, C = 5e-3))))
    record("D10", "torque reached, rel. error", rel(r["m.torque"][end], 30.0), 1e-3)
    record("D10", "energy balance", r.ledger["relativeResidual"], 1e-5)
    w = finish(simulate(drive("machine.induction", "drive.induction_foc",
        (; J = HEAVY, w0 = 300.0, start = "switched on"), (;);
        T = 10.0, stop = 2.5, bus = (; V0 = 375.0, C = 5e-3))))
    record("D10", "torque at twice the base speed, rel. error", rel(w["m.torque"][end], 10.0), 1e-2)
end

@testset "D11 other machines" begin
    # rotor fed with a voltage, against the two-loop circuit
    m = Model("dfig")
    add_block!(m, "g", "ac.grid")
    add_block!(m, "m", "machine.wound_rotor"; J = HEAVY, w0 = 140.0, Rext = 0.4)
    add_block!(m, "v", "control.constant"; value = -12.0)
    join!(m, "g.ac" => "m.ac", "v.y" => "m.vrd")
    experiment!(m; tStop = 1.5, outputInterval = 0.01)
    r = finish(simulate(m))
    T, S, i = circuitpoint(140.0; Rr = 1.0, vr = -12.0)
    record("D11",
        "wound rotor: torque and power, rel. error",
        max(rel(r["m.torque"][end], T), rel(r["m.p"][end], real(S)),
            rel(r["m.pr"][end], 1.5 * -12 * real(i[2]))),
        1e-5)
    record("D11", "energy balance", r.ledger["relativeResidual"], 1e-5)
    x = finish(simulate(drive("machine.reluctance",
        "drive.foc",
        (; J = HEAVY, w0 = 50.0),
        (; Rs = 0.5, Ld = 0.12, Lq = 0.03, psi = 0.0,
            pp = 2.0, Imax = 20.0, bandwidth = 1000.0);
        T = 20.0,
        stop = 3.0)))
    record("D11", "reluctance machine: torque reached, rel. error", rel(x["m.torque"][end], 20.0), 1e-3)
    record("D11", "reluctance machine: d and q currents equal, rel.", rel(x["m.id"][end], x["m.iq"][end]), 0.01)
    for (field, Rf, k) in (("series", 0.3, 0.0), ("shunt", 60.0, 0.0), (
        "magnets", 0.3, 1.0))
        d = Model("dc")
        add_block!(d, "v", "control.constant"; value = 100.0)
        add_block!(d, "m", "machine.dc"; field, Rf, J = HEAVY, w0 = 60.0)
        connect!(d, "v.y" => "m.v")
        experiment!(d; tStop = 3, outputInterval = 0.01)
        q = finish(simulate(d))
        want = field == "series" ? 0.05 * (100 / (0.8 + 0.05 * 60))^2 :
               field == "shunt" ? (e = 0.05 * 100 / 60; e * (100 - e * 60) / 0.5) :
               (100 - 60) / 0.5
        record("D11", "$field DC machine: torque, rel. error", rel(q["m.torque"][end], want), 1e-5)
    end
    # turbine: the published peak of the curve
    c = [DR.heiercp(l, 0.0) for l in 1:0.01:13]
    record(
        "D11", "wind turbine: best efficiency, error against 0.48", abs(maximum(c) -
                                                                        0.48), 0.001)
    record("D11", "wind turbine: tip-speed ratio there, error against 8.1",
        abs(1 + 0.01 * (argmax(c) - 1) - 8.1), 0.05)
end

@testset "D12 drawings that cannot work are explained" begin
    b(m, ps...) = foreach(((id, t, kw),) -> add_block!(m, id, t; kw...), ps)
    m = Model("a")
    b(m, ("m", "machine.induction", (;)))
    @test codes(m) == ["no-source"]
    m = Model("b")
    b(m, ("s", "shaft.sensor", (;)))
    @test codes(m) == ["no-inertia"]
    m = Model("c")
    b(m, ("g", "ac.grid", (;)), ("l", "ac.line", (;)), ("m", "machine.induction", (;)))
    join!(m, "g.ac" => "l.a", "l.b" => "m.ac")
    @test codes(m) == ["floating-node"]
    add_block!(m, "c", "ac.capacitor")
    connect!(m, "c.ac" => "l.b")
    @test isempty(codes(m))
    m = Model("d")
    b(m, ("g", "ac.grid", (;)), ("h", "ac.grid", (;)))
    connect!(m, "g.ac" => "h.ac")
    @test codes(m) == ["two-sources"]
    m = Model("e")
    b(m, ("g", "ac.grid", (;)), ("l", "ac.line", (;)), ("h", "ac.grid", (; f = 60.0)))
    join!(m, "g.ac" => "l.a", "l.b" => "h.ac")
    @test codes(m) == ["two-frequencies"]
    m = Model("f")
    b(m, ("a", "shaft.inertia", (; w0 = 1.0)),
        ("g", "shaft.gear", (; ratio = 2.0)), ("b", "shaft.inertia", (; w0 = 1.0)))
    join!(m, "a.shaft" => "g.a", "g.b" => "b.shaft")
    @test codes(m) == ["speed-conflict"]
    m = Model("h")
    b(m, ("a", "shaft.inertia", (;)), ("g", "shaft.gear", (; ratio = 2.0)),
        ("h", "shaft.gear", (; ratio = 3.0)))
    join!(m, "a.shaft" => "g.a", "a.shaft" => "h.a", "g.b" => "h.b")
    @test codes(m) == ["locked-gears"]
    m = Model("k")
    b(m, ("a", "shaft.inertia", (;)), ("g", "ac.grid", (;)))
    connect!(m, "a.shaft" => "g.ac")
    @test "kind-mismatch" in codes(m)
end

@testset "D13 synchronous machine, model in phase quantities" begin
    # Six windings whose inductances depend on the rotor angle, through a voltage dip; own Runge-Kutta loop.
    Rs, Ll, Md, Mq, Rf, Lf, Rd, Ld, Rq, Lq, pp, J = 0.2,
    1.5e-3, 0.024, 0.014, 0.02, 2.5e-3, 0.25, 1.2e-3, 0.3, 1.5e-3, 2, 1.2
    shift = [0, 2pi / 3, -2pi / 3]
    vf = 1.3 * Rf * VPK / (W50 * Md)
    engine = 50.0
    R = [Rs, Rs, Rs, 1.5Rf, 1.5Rd, 1.5Rq]                      # rotor quantities are referred to the stator, hence 1.5
    function L(a)
        c, s = cos.(a .- shift), sin.(a .- shift)             # q lies a quarter turn ahead of d
        ss = Ll * I(3) + 2 / 3 * (Md * c * c' + Mq * s * s')
        sr = [Md * c Md * c -Mq * s]
        return [ss sr; sr' 1.5 * [Lf+Md Md 0; Md Ld+Md 0; 0 0 Lq+Mq]]
    end
    level(t) = 1.0 <= t < 1.15 ? 0.3 : 1.0
    function f(x, t)
        a = pp * x[8]
        i = L(a) \ x[1:6]
        tq = pp * dot(i, (L(a + 1e-5) - L(a - 1e-5)) / 2e-5 * i) / 2
        v = [level(t) * VPK .* cos.(W50 * t .- shift); 1.5vf; 0; 0]
        return [v - R .* i; (tq + engine) / J; x[7]], tq
    end
    d0 = deg2rad(22.0)
    # the same start as the block: steady state at excitation 1
    Xd, Xq = W50 * (Ll + Md), W50 * (Ll + Mq)
    v = VPK * cis(pi / 2 - d0)
    i = [Rs -Xq; Xd Rs] \ [real(v), imag(v) - VPK]
    a0 = d0 - pi / 2
    ip = [i[1] * cos(a0 - k) - i[2] * sin(a0 - k) for k in shift]
    x = [L(a0) * [ip; VPK / (W50 * Md); 0; 0]; W50 / 2; a0 / pp]
    h, angle_, T = 5e-5, Float64[], Float64[]
    for k in 0:30000
        t = k * h
        k1, tk = f(x, t)
        k % 200 == 0 && (push!(angle_, pp * x[8] - W50 * t + pi / 2); push!(T, tk))
        # stages stay on this side of the jumps of the voltage
        e = 1e-9
        k2, _ = f(x + h / 2 * k1, t + h / 2)
        k3, _ = f(x + h / 2 * k2, t + h / 2)
        k4, _ = f(x + h * k3, t + h - e)
        x += h / 6 * (k1 + 2k2 + 2k3 + k4)
    end
    m = Model("dip")
    add_block!(m, "v", "control.pulse"; amplitude = -0.7,
        period = 100.0, duty = 0.0015, delay = 1.0)
    add_block!(m, "one", "control.constant")
    add_block!(m, "s", "control.sum"; signs = "++")
    add_block!(m, "g", "ac.grid")
    add_block!(m, "m", "machine.synchronous"; J, delta0 = 22.0)
    add_block!(m, "en", "shaft.torque")
    add_block!(m, "T", "control.constant"; value = engine)
    add_block!(m, "e", "control.constant"; value = 1.3)
    join!(m, "v.y" => "s.u1", "one.y" => "s.u2", "s.y" => "g.level", "g.ac" => "m.ac",
        "m.shaft" => "en.shaft", "T.y" => "en.tau", "e.y" => "m.e")
    experiment!(m; tStop = 1.5, outputInterval = 0.01)
    r = finish(simulate(m))
    at = [findlast(<=(t + 1e-9), r.t) for t in 0:0.01:1.5]
    record("D13", "load angle through a voltage dip, largest difference [rad]",
        maximum(abs.(r["m.delta"][at] .- angle_)), 1e-4)
    record("D13",
        "torque through a voltage dip, largest difference [N·m] of $(round(Int, maximum(abs, T)))",
        maximum(abs.(r["m.torque"][at] .- T)),
        0.05)
end

@testset "D14 the other tools accept machines" begin
    dir = joinpath(@__DIR__, "..", "examples")
    # an exported script gives the same result without the editor
    m = loadmodel(joinpath(dir, "machines", "wind-generator.od.json"))
    m.experiment["tStop"] = 1
    r = finish(simulate(m))
    csv = tempname() * ".csv"
    script = DR.exportjulia(m)
    empty!(ARGS)
    push!(ARGS, csv)
    redirect_stdout(devnull) do ;
        include_string(Module(), script, "wind.jl")
    end
    empty!(ARGS)
    lines = filter(!startswith('#'), readlines(csv))
    k = findfirst(startswith("gen.w"), split(replace(lines[1], "\"" => ""), ','))
    record("D14", "exported script, final speed, rel. error",
        rel(parse(Float64, split(lines[end], ',')[k]), r["gen.w"][end]), 1e-10)
    @test !isempty(DR.readablecode(compile(m)))
    # small signals: the swing of a synchronous machine from linear analysis, against a simulated one
    g = Model("swing")
    add_block!(g, "g", "ac.grid")
    add_block!(g, "m", "machine.synchronous"; J = 2.0, delta0 = 11.0)
    add_block!(g, "t", "shaft.torque")
    add_block!(g, "T", "control.constant"; value = 30.0)
    join!(g, "g.ac" => "m.ac", "m.shaft" => "t.shaft", "T.y" => "t.tau")
    experiment!(g; tStop = 10)
    l = linearize(g, "T.y", "m.delta")
    @test all(<(0), real.(eigvals(l.A)))
    # diagrams laid out by the program do not overlap
    for f in ("machines/wind-generator", "machines/speed-control", "vehicle/traction-motor")
        q = arrange!(loadmodel(joinpath(dir, f * ".od.json")))
        box(id) = (
            p = q.layout[id]; (p["x"], p["y"], DR.blocksize(q, id, q.graph.blocks[id])...))
        ids = collect(keys(q.graph.blocks))
        @test !any(((a, b) = (box(ids[i]), box(ids[j]));
                       a[1] < b[1] + b[3] && b[1] < a[1] + a[3] && a[2] < b[2] + b[4] &&
                           b[2] < a[2] + a[4]) for i in eachindex(ids) for j in 1:(i - 1))
    end
end
