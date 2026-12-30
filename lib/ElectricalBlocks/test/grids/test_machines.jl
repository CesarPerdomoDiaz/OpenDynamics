# Machines for grid studies, each on a stiff grid behind a reactance.

const BEHIND = 0.35                              # reactance between the terminals and the stiff bus
"One machine on a stiff bus with the voltage 1. `events` change the network, `inputs` the machine."
function alone(m, stop; field = t -> 0.0, power = t -> 0.0, stops = [], events...)
    p = Grids.operating_point(m)
    net = GridNetwork(; lines = [1.0 2 0 BEHIND 0 1 0], stiff = [2.0 1 0],
        machines = [1.0 1 Grids.impedance(m)[1] Grids.impedance(m)[2] Grids.impedance(m)[3]
                    ], events...)
    return simulate(["m" => m, "n" => net, "meter" => GridMachineMeter()],
        ["m.rotor" => "n.machine_1", "n.stator_1" => "m.stator",
            "m.rotor" => "meter.rotor",
            "n.stator_1" => "meter.stator"], stop; stops, reltol = 1e-11, abstol = 1e-13,
        inputs = ["m.field_voltage" => t -> p.start_field_voltage + field(t),
            "m.mechanical" => t -> p.start_power + power(t)])
end
"Terminal values at which the stiff bus has the voltage 1 at the angle zero."
function leaning(p, v)
    δ = asin(p * BEHIND / v)
    return (; start_voltage = v, start_angle = rad2deg(δ), start_active_power = p,
        start_reactive_power = (v^2 - v * cos(δ)) / BEHIND)
end
const UNSATURATED = (; factor_10 = 0.0, factor_12 = 0.0)

"""
The rotor as windings that are coupled through the air gap, each with a leakage and a resistance.
`axis` gives the magnetising reactance and, for each winding, both. The stator has no transients
of its own. States: angle, speed, and the flux linkages of all windings.
"""
struct Windings
    l::Float64
    d::Tuple{Float64, Vector{Float64}, Vector{Float64}}
    q::Tuple{Float64, Vector{Float64}, Vector{Float64}}
end
"One or two windings from the reactances (synchronous, transient, subtransient) and their times."
function wound(l, xs, times)
    gap = xs[1] - l
    leak, resistance, before = Float64[], Float64[], gap
    for (x, time) in zip(xs[2:end], times)
        # each new winding in parallel to all before it brings the reactance down to the next one
        push!(leak, 1 / (1 / (x - l) - 1 / before))
        push!(resistance, (leak[end] + before) / time)
        before = x - l
    end
    return gap, leak, resistance
end
function currents((gap, leak, _), flux, i)
    # flux[k] = gap (sum of the rotor currents - i) + leak[k] current[k]
    n = length(flux)
    rotor = (gap * ones(n, n) + diagm(leak)) \ (flux .+ gap * i)
    return rotor, gap * (sum(rotor) - i)
end
function wound_rates(w::Windings, m, x, field, power; fault = false)
    n = length(w.d[2])
    fd, fq = x[3:(2 + n)], x[(3 + n):end]
    # the flux of the stator is linear in the currents, so two tries give the line through them
    try_(i, axis, f) = currents(axis, f, i)[2] - w.l * i
    d0, q0 = try_(0.0, w.d, fd), try_(0.0, w.q, fq)
    ld, lq = d0 - try_(1.0, w.d, fd), q0 - try_(1.0, w.q, fq)
    e, reactance = fault ? (0.0, 0.1) : (1.0, BEHIND)
    ed, eq = e * sin(x[1]), e * cos(x[1])
    # -(q0 - lq iq) - r id = ed - X iq  and  (d0 - ld id) - r iq = eq + X id
    id, iq = [-m.stator_resistance lq+reactance; ld+reactance m.stator_resistance] \
             [ed + q0, d0 - eq]
    rd, rq = currents(w.d, fd, id)[1], currents(w.q, fq, iq)[1]
    drive = [field / w.d[1]; zeros(n - 1)]
    torque = (d0 - ld * id) * iq - (q0 - lq * iq) * id
    return [2pi * m.frequency * x[2];
            (power / (1 + x[2]) - torque - m.damping * x[2]) / 2m.inertia;
            w.d[3] .* (drive - rd); -w.q[3] .* rq], w.d[1] * rd[1], torque
end

@testset "machines against coupled windings" begin
    place = leaning(0.8, 1.03)
    common = (;
        place..., UNSATURATED..., stator_resistance = 0.01, damping = 0.5, inertia = 3.0)
    round_ = RoundRotorMachine(; common...)
    poles = SalientPoleMachine(; common..., q_subtransient_reactance = 0.27)
    slow = (; place..., stator_resistance = 0.01, damping = 0.5, inertia = 3.0)
    two, one = TransientMachine(; slow...), TransientMachine(; slow..., windings = "field")
    pairs_ = [
        ("round rotor",
            round_,
            Windings(0.2, wound(0.2, [1.8, 0.3, 0.25], [8.0, 0.03]),
                wound(0.2, [1.7, 0.5, 0.25], [0.8, 0.05]))),
        ("salient poles",
            poles,
            Windings(0.12, wound(0.12, [1.1, 0.3, 0.2], [6.0, 0.04]),
                wound(0.12, [0.7, 0.27], [0.06]))),
        # the leakage plays no part without a subtransient winding
        ("two windings", two,
            Windings(0.1, wound(0.1, [1.6, 0.3], [6.0]), wound(0.1, [1.5, 0.5], [0.8]))),
        ("field alone", one,
            Windings(0.1, wound(0.1, [1.6, 0.3], [6.0]), wound(0.1, [1.5], [])))]
    for (name, m, w) in pairs_
        p = Grids.operating_point(m)
        # at rest no damper carries a current, and the field makes up for the stator
        v = m.start_voltage * cis(deg2rad(m.start_angle))
        i = conj(complex(m.start_active_power, m.start_reactive_power) / v)
        id, iq = Grids.rotoraxes(reim(i)..., m.start[1])
        gapflux = p.start_field_voltage - w.d[1] * id
        fd = fill(gapflux, length(w.d[2]))
        fd[1] += w.d[2][1] * p.start_field_voltage / w.d[1]
        x = [m.start[1]; 0.0; fd; fill(-w.q[1] * iq, length(w.q[2]))]
        record("GR33", "$name: at rest, both descriptions",
            maximum(abs, wound_rates(w, m, x, p.start_field_voltage, p.start_power)[1]), 1e-12)
        # more field voltage from the start, more power from 0.3 s, a short circuit from 0.6 to 0.7 s
        f(x, t; fault = false) = wound_rates(w, m, x, p.start_field_voltage + 0.5,
            p.start_power + (t < 0.3 ? 0.0 : 0.1); fault)
        for (from, to, n, power, fault) in ((0.0, 0.3, 900, 0.0, false), (
            0.3, 0.6, 900, 0.1, false),
            (0.6, 0.7, 300, 0.1, true), (0.7, 1.5, 2400, 0.1, false))
            x = march(
                (x, t) -> wound_rates(w, m, x, p.start_field_voltage + 0.5,
                    p.start_power + power; fault)[1],
                x,
                to,
                n;
                from)
        end
        # the short circuit lies behind 0.1 of the 0.35 between machine and grid
        r = alone(
            m, 1.5; field = t -> 0.5, power = t -> t < 0.3 ? 0.0 : 0.1, stops = [0.3],
            line_faults = [1 0.1/BEHIND 0.6 0.7 0 0])
        _, field, _ = wound_rates(w, m, x, p.start_field_voltage + 0.5, p.start_power + 0.1)
        record("GR33", "$name: angle, speed and field current after a short circuit",
            maximum(abs,
                [last(r, "m.rotor")[3] - x[1], last(r, "m.speed") - x[2],
                    last(r, "meter.field_current") - field]), 1e-8)
    end
end

@testset "saturation of the machines" begin
    # Without load the field current is the voltage times one plus the factor, by definition.
    worst = 0.0
    for T in (RoundRotorMachine, SalientPoleMachine),
        saturation in ("quadratic", "scaled quadratic", "power"),
        (v, s) in ((1.0, 0.1), (1.2, 0.4))
        m = T(; saturation, start_voltage = v, start_active_power = 0.0, start_reactive_power = 0.0)
        worst = max(worst, abs(Grids.operating_point(m).start_field_voltage - v * (1 + s)))
    end
    record("GR34", "field current without load, for both given fluxes", worst, 1e-14)

    # The equations with saturation once more, in the form of the documentation of GridKit, with
    # its signs for the q axis.
    m = RoundRotorMachine(; leaning(0.8, 1.05)..., saturation = "quadratic", voltage_with_speed = true)
    p = Grids.operating_point(m)
    a = (1.2 * sqrt(0.1 / 0.4) - 1) / (sqrt(0.1 / 0.4) - 1)
    curve(ψ) = 0.4 / (a - 1.2)^2 * max(ψ - a, 0)^2
    function published(x, t)
        δ, ω, eq, ψd, ψq, ed = x
        xl, xdd = 0.2, 0.25
        d2, q2 = 0.3 - xl, 0.5 - xl
        ψqq = -ed * (xdd - xl) / q2 - ψq * (0.5 - xdd) / q2
        ψdd = eq * (xdd - xl) / d2 + ψd * (0.3 - xdd) / d2
        k = curve(hypot(ψdd, ψqq))
        vd, vq = -ψqq * (1 + ω), ψdd * (1 + ω)
        # through both reactances to the stiff bus
        x_ = xdd + BEHIND
        id, iq = (vq - cos(δ)) / x_, (sin(δ) - vd) / x_
        torque = (ψdd - id * xdd) * iq - (ψqq - iq * xdd) * id
        [2pi * 50 * ω, ((p.start_power + 0.1) / (1 + ω) - torque) / 8.0,
            (p.start_field_voltage + 0.5 - eq -
             1.5 * (id + (0.3 - xdd) / d2^2 * (eq - ψd - d2 * id)) - ψdd * k) / 8.0,
            (eq - ψd - d2 * id) / 0.03, (ed - ψq + q2 * iq) / 0.05,
            (-ed + 1.2 * (iq - (0.5 - xdd) / q2^2 * (ed - ψq + q2 * iq)) +
             1.5 / 1.6 * ψqq * k) / 0.8]
    end
    x = m.start[[1, 2, 3, 5, 6, 4]]
    # id and iq have the signs of the block: the stator gives them, and i = (q - j d) exp(j δ)
    x = march(published, x, 1.0, 3000)
    r = alone(m, 1.0; field = t -> 0.5, power = t -> 0.1)
    record("GR34", "round rotor with saturation, after GridKit",
        maximum(abs, [last(r, "m.rotor")[3] - x[1], last(r, "m.speed") - x[2]]), 1e-8)
end

@testset "one machine on a stiff grid" begin
    # Small swings with the field winding alone. The slopes follow from
    # P = E V sin δ / a - V² (xq - x'd) sin 2δ / 2ab with a = x'd + X and b = xq + X.
    m = TransientMachine(;
        leaning(0.7, 1.0)..., windings = "field", mechanical_input = "torque",
        damping = 1.0)
    a, b, δ, e = 0.3 + BEHIND, 1.5 + BEHIND, m.start[1], m.start[3]
    k1 = e * cos(δ) / a - (1.5 - 0.3) / (a * b) * cos(2δ)
    k2, k3, k4 = sin(δ) / a, a / (1.6 + BEHIND), (1.6 - 0.3) * sin(δ) / a
    A = [0 2pi*50 0; -k1/8 -1.0/8 -k2/8; -k4/6 0 -1/(6k3)]
    small = 1e-5
    r = alone(m, 3.0; power = t -> small)
    exact(t) = (exp([A [0, small / 8, 0]; 0 0 0 0] * t) * [0, 0, 0, 1])[1:2]
    worst = maximum(maximum(abs, [r["m.rotor"][3, k] - δ, r["m.speed"][k]] - exact(r.t[k]))
    for k in 1:10:length(r.t))
    record("GR35", "small swing against the linear model, relative to the swing",
        worst / maximum(abs, r["m.rotor"][3, :] .- δ), 1e-4)

    # The longest short circuit. While it lasts, the machine gives no power and gains speed
    # steadily, so the time follows from the angle at which both areas are equal.
    m = ClassicalMachine(; leaning(0.8, 1.0)..., mechanical_input = "torque", inertia = 4.0)
    reactance = 0.3 + BEHIND
    first_ = asin(0.8 * reactance / m.voltage)
    last_ = acos((pi - 2first_) * sin(first_) - cos(first_))
    longest = sqrt(4 * 4.0 * (last_ - first_) / (2pi * 50 * 0.8))
    holds_(time) = maximum(alone(m, 4.0; bus_faults = [1.0 0 time 0 0])["m.rotor"][3, :]) <
                   pi
    record("GR36", "angle at the start against the formula", abs(m.start[1] - first_), 1e-14)
    record("GR36", "longest fault: wrong judgements 0.01 % below and above it",
        !holds_(longest * 0.9999) + holds_(longest * 1.0001), 0)

    # Two lines in parallel, a short circuit in the middle of one, which then opens. The power
    # follows from the reactance between both voltages in each stage.
    lines = [1.0 2 0 0.5 0 1 0; 1 2 0 0.5 0 1 0]
    before, after = 0.3 + 0.25, 0.3 + 0.5
    # star of 0.3, 0.25 (to the fault) and 0.5 into a triangle
    during = 0.3 + 0.5 + 0.3 * 0.5 / 0.25
    δ0 = asin(0.8 * 0.25)
    m = ClassicalMachine(; start_angle = rad2deg(δ0), start_active_power = 0.8,
        start_reactive_power = (1 - cos(δ0)) / 0.25, mechanical_input = "torque")
    e = m.voltage
    first_, far = asin(0.8before / e), pi - asin(0.8after / e)
    low, high = e / during, e / after
    last_ = acos((0.8 * (far - first_) + high * cos(far) - low * cos(first_)) /
                 (high - low))
    # the time at which the machine gets there, under the power that is left
    fall(x, t) = [2pi * 50 * x[2], (0.8 - low * sin(x[1])) / 8.0]
    t0, t1 = 0.0, 1.0
    for _ in 1:45
        mid = (t0 + t1) / 2
        march(fall, [first_, 0.0], mid, 500)[1] < last_ ? (t0 = mid) : (t1 = mid)
    end
    function keeps(time)
        net = GridNetwork(; lines, stiff = [2.0 1 0], machines = [1.0 1 0 0.3 0.3],
            line_faults = [1 0.5 0 time 0 0], open_lines = [1 time 99])
        r = simulate(["m" => m, "n" => net],
            ["m.rotor" => "n.machine_1", "n.stator_1" => "m.stator"], 4.0;
            inputs = ["m.field_voltage" => t -> 0.0, "m.mechanical" => t -> 0.8])
        return maximum(r["m.rotor"][3, :]) < pi
    end
    record("GR36", "longest fault in a line that then opens: wrong judgements",
        !keeps(t0 * 0.9999) + keeps(t0 * 1.0001), 0)
end

@testset "a study that begins at rest" begin
    # The system with nine buses: load flow, three machines of different kinds with exciters,
    # stabiliser and governors, and loads of all three kinds.
    f = flow_of(NINE)
    ratings = [2.5, 2.0, 1.2]
    machines = [
        SalientPoleMachine(; Grids.terminal(f, 1; rating = 2.5)..., inertia = 9.0,
            q_subtransient_reactance = 0.25),
        RoundRotorMachine(; Grids.terminal(f, 2; rating = 2.0)...),
        TransientMachine(; Grids.terminal(f, 3; rating = 1.2)...)]
    points = Grids.operating_point.(machines)
    net = GridNetwork(f, machines; ratings, constant_current = 0.3, constant_power = 0.2,
        bus_faults = [7 1.0 1.08 0 0], open_lines = [3 1.08 99])
    blocks = Any["n" => net]
    wires = Pair{String, String}[]
    exciters = (Grids.at_rest(StaticExciter, points[1]; upper = 8.0),
        Grids.at_rest(DCExciter, points[2]), Grids.at_rest(SourceControlledExciter, points[3]))
    governors = (Grids.at_rest(HydroGovernor, points[1]),
        Grids.at_rest(SteamTurbineGovernor, points[2]),
        Grids.at_rest(SteamGovernor, points[3]))
    inputs = Any["e$k.reference" => (t -> 0.0) for k in 1:3]
    for k in 1:3
        append!(blocks,
            ["m$k" => machines[k], "x$k" => GridMachineMeter(), "e$k" => exciters[k],
                "g$k" => governors[k]])
        append!(wires,
            ["m$k.rotor" => "n.machine_$k", "n.stator_$k" => "m$k.stator",
                "m$k.rotor" => "x$k.rotor", "n.stator_$k" => "x$k.stator",
                "x$k.terminal_voltage" => "e$k.terminal_voltage", "e$k.field_voltage" => "m$k.field_voltage",
                "m$k.speed" => "g$k.speed",
                (k == 2 ? "g2.first_power" : "g$k.power") => "m$k.mechanical"])
        push!(inputs, "g$k.load_reference" => t -> 0.0)
        any(q -> q.name == "field_current", inports(exciters[k])) &&
            push!(wires, "x$k.field_current" => "e$k.field_current")
        k == 2 || push!(inputs, "e$k.stabiliser" => t -> 0.0)
    end
    push!(blocks, "s" => SpeedStabiliser())
    append!(wires, ["m2.speed" => "s.in", "s.signal" => "e2.stabiliser"])
    r = simulate(blocks, wires, 0.99; inputs, reltol = 1e-10)
    record("GR37", "nine buses: voltages at rest against the load flow",
        maximum(abs, r["n.voltage"] .- abs.(f.voltage)), 1e-8)
    record(
        "GR37", "  speed of the machines", maximum(maximum(abs, r["m$k.speed"])
        for k in 1:3), 1e-9)
    record("GR37", "  power of the machines against the load flow",
        maximum(abs(ratings[k] *
                    complex(last(r, "x$k.active_power"), last(r, "x$k.reactive_power")) -
                    f.generation[k]) for k in 1:3), 1e-8)
    # After a short circuit of 80 ms and the opening of a line all machines stay together, and
    # the voltages come back.
    r = simulate(blocks, wires, 6.0; inputs, reltol = 1e-7, abstol = 1e-9)
    angles = reduce(hcat, [r["m$k.rotor"][3, :] for k in 1:3])
    @test maximum(angles[:, 1] - angles[:, 2]) - minimum(angles[:, 1] - angles[:, 2]) < 3
    @test all(q -> 0.85 < q < 1.15, last(r, "n.voltage")) &&
          minimum(r["n.voltage"][7, :]) == 0
    println("      $(length(r.t)) steps for six seconds of nine buses")

    for (words, make) in ((
        "have to grow", () -> RoundRotorMachine(subtransient_reactance = 0.1)),
        ("a power law needs",
        () -> SalientPoleMachine(saturation = "power", factor_10 = 0.0)),
        ("between the leakage", () -> SalientPoleMachine(q_subtransient_reactance = 0.9)),
        ("above the synchronous one", () -> TransientMachine(d_transient_reactance = 2.0)),
        ("one machine and one rating", () -> GridNetwork(f, machines[1:2])))
        @test_throws words make()
    end
end
