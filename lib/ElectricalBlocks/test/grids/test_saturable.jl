# Machines whose iron also changes their reactances, many machines in one block, and the simple
# parts of a power station.

const EXAMPLE_IRON = (; saturation = "power", factor_10 = 0.067, factor_12 = 0.30)

@testset "printed example of the field current" begin
    # WECC, Key issues with the Kis term: a machine without active power that takes 0.265 of
    # current in the d axis at the voltage 0.98 needs a field current of 0.806. The note finds for
    # each type the reactance of the d axis with which it says so.
    place = (; start_voltage = 0.98, start_active_power = 0.0,
        start_reactive_power = -0.98 * 0.265)
    d = (;
        d_transient_reactance = 0.395, leakage_reactance = 0.2, EXAMPLE_IRON..., place...)
    worst = 0.0
    for m in (
        SaturableMachine(;
        d..., form = "GENTPJ", current_saturation = 0.085, d_reactance = 0.81,
        d_subtransient_reactance = 0.31),
        SaturableMachine(; d..., form = "GENTPJ", d_reactance = 0.782, d_subtransient_reactance = 0.31),
        SaturableMachine(; d..., form = "GENQEC", d_reactance = 0.782, d_subtransient_reactance = 0.31),
        RoundRotorMachine(; d..., d_reactance = 0.750, subtransient_reactance = 0.31),
        SalientPoleMachine(; d..., d_reactance = 0.731, subtransient_reactance = 0.31,
        q_subtransient_reactance = 0.31),
        TransientMachine(;
        place..., EXAMPLE_IRON..., windings = "field", d_reactance = 0.731,
        d_transient_reactance = 0.395))
        worst = max(worst, abs(Grids.operating_point(m).start_field_current - 0.806))
    end
    record("GR56", "field current of six machines against the printed 0.806", worst, 1e-3)
    # without load it is the voltage times one plus the factor, by definition
    worst = 0.0
    for form in ("GENQEC", "GENTPJ"),
        saturation in ("quadratic", "scaled quadratic", "power"),
        (v, s) in ((1.0, 0.1), (1.2, 0.4))
        m = SaturableMachine(;
            form, saturation, start_voltage = v, start_active_power = 0.0,
            start_reactive_power = 0.0)
        worst = max(worst, abs(Grids.operating_point(m).start_field_voltage - v * (1 + s)))
    end
    record("GR56", "  without load, for both given fluxes", worst, 1e-13)
end

@testset "saturation and current of a stator" begin
    worst = slopes = 0.0
    for saturation in ("quadratic", "scaled quadratic", "power"),
        (kis, share) in ((0.0, 1.0), (0.1, 0.9))

        curve = Grids.iron(SaturableMachine, (;
            saturation, factor_10 = 0.1, factor_12 = 0.4))
        m = Grids.SaturatedStator(0.01, 0.15, 0.1, 0.2, curve, kis, share)
        for (ed, eq, vd, vq) in ((0.3, 1.1, 0.4, 0.9), (0.2, 1.3, 0.0, 0.0), (
            -0.4, 0.8, 0.5, 1.1),
            (0.0, 1.0, 0.0, 1.0), (0.5, 1.4, 0.6, 1.2))
            s, id, iq, J = Grids.saturate(m, ed, eq, vd, vq)
            gd, gq = ed + 0.2 / (1 + share * s) * iq, eq - 0.1 / (1 + s) * id
            worst = max(
                worst, abs(vd - gd + 0.01id - 0.15iq), abs(vq - gq + 0.01iq + 0.15id),
                abs(s - Grids.factor(curve, hypot(gd, gq) + kis * hypot(id, iq))))
            at(a, b) = Grids.saturate(m, ed, eq, vd + a, vq + b)[2:3]
            h = 1e-6
            by_d, by_q = (at(h, 0.0) .- at(-h, 0.0)) ./ 2h,
            (at(0.0, h) .- at(0.0, -h)) ./ 2h
            slopes = max(slopes, maximum(abs, (
                J[1] - by_d[1], J[2] - by_q[1], J[3] - by_d[2],
                J[4] - by_q[2])))
        end
    end
    record("GR57", "voltages, currents and saturation belong together", worst, 1e-12)
    record("GR57", "  slopes against small steps", slopes, 1e-6)
end

"""
The rates of a machine of type GENQEC from its equivalent circuit: all inductances but the leakage of
the stator are divided by one plus the saturation, which is found by repeating until it stays.
"""
function iron_rates(w::Windings, m, curve, kw, x, field, power; fault = false)
    n = length(w.d[2])
    fd, fq = x[3:(2 + n)], x[(3 + n):end]
    e, reactance = fault ? (0.0, 0.1) : (1.0, BEHIND)
    ed, eq = e * sin(x[1]), e * cos(x[1])
    s, id, iq, gd, gq, rd, rq = zeros(7)
    for _ in 1:200
        smaller(axis) = (axis[1] / (1 + s), axis[2] ./ (1 + s), axis[3])
        d, q = smaller(w.d), smaller(w.q)
        try_(i, axis, f) = currents(axis, f, i)[2] - w.l * i
        d0, q0 = try_(0.0, d, fd), try_(0.0, q, fq)
        ld, lq = d0 - try_(1.0, d, fd), q0 - try_(1.0, q, fq)
        id, iq = [-m.stator_resistance lq+reactance; ld+reactance m.stator_resistance] \
                 [ed + q0, d0 - eq]
        (rd, gd), (rq, gq) = currents(d, fd, id), currents(q, fq, iq)
        next = Grids.factor(curve, hypot(gd, gq))
        abs(next - s) < 1e-15 && break
        s = next
    end
    # a part of the field current makes leakage only
    rotor = [rd[1] / (1 - clamp(kw * id, -0.4, 0.4)); rd[2:end]]
    drive = [field / w.d[1]; zeros(n - 1)]
    torque = (gd - w.l * id) * iq - (gq - w.l * iq) * id
    return [2pi * m.frequency * x[2];
            (power / (1 + x[2]) - torque - m.damping * x[2]) / 2m.inertia;
            w.d[3] .* (drive - rotor); -w.q[3] .* rq],
    w.d[1] * rotor[1]
end
"The history of the tests here: more field voltage, more power from 0.3 s, a short circuit from 0.6 to 0.7 s."
function history(rates, x, p; finer = 1)
    for (from, to, n, power, fault) in ((0.0, 0.3, 900, 0.0, false), (
        0.3, 0.6, 900, 0.1, false),
        (0.6, 0.7, 300, 0.1, true), (0.7, 1.5, 2400, 0.1, false))
        x = march(
            (x, t) -> rates(x, p.start_field_voltage + 0.5, p.start_power + power, fault)[1],
            x,
            to, finer * n; from)
    end
    return x, rates(x, p.start_field_voltage + 0.5, p.start_power + 0.1, false)[2]
end
function same_history(m)
    r = alone(m, 1.5; field = t -> 0.5, power = t -> t < 0.3 ? 0.0 : 0.1, stops = [0.3],
        line_faults = [1 0.1/BEHIND 0.6 0.7 0 0], iron_of(m)...)
    return [last(r, "m.rotor")[3], last(r, "m.speed"), last(r, "meter.field_current")]
end
"What the network has to know of the iron of a machine."
function iron_of(m)
    Grids.saturated_stator(m) === nothing && return (;)
    return (; saturation_curves = [m.saturation],
        saturated_machines = [
                              1 m.leakage_reactance m.factor_10 m.factor_12 m.current_saturation m.stator.share
                              ])
end

@testset "machines with saturated reactances" begin
    place = (;
        leaning(0.8, 1.03)..., stator_resistance = 0.01, damping = 0.5, inertia = 3.0)
    # With the second value the compensation is at its limit during the short circuit. Where it gets
    # there and leaves, fixed steps are less exact, so they are shorter.
    for kw in (0.1, 0.3)
        m = SaturableMachine(; place..., form = "GENQEC", field_compensation = kw,
            q_subtransient_reactance = 0.28)
        p = Grids.operating_point(m)
        w = Windings(0.2, wound(0.2, [1.8, 0.3, 0.25], [8.0, 0.03]), wound(
            0.2, [
                1.7, 0.5, 0.28], [0.8, 0.05]))
        # The states of the circuit are fluxes. The transient voltage of an axis is the flux of its first
        # winding, less the part that belongs to the leakage. In the q axis the sign is the other one.
        whole(axis) = 1 + axis[2][1] / axis[1]
        x = [m.start[1], 0.0, whole(w.d) * m.start[3],
            m.start[5], -whole(w.q) * m.start[4], -m.start[6]]
        rates(x, field, power, fault) = iron_rates(
            w, m, m.stator.curve, kw, x, field, power; fault)
        record("GR58", "GENQEC: at rest, also in its equivalent circuit",
            maximum(abs, rates(x, p.start_field_voltage, p.start_power, false)[1]), 1e-12)
        x, field = history(rates, x, p; finer = kw > 0.1 ? 5 : 1)
        record("GR58",
            "GENQEC: after a short circuit, against its equivalent circuit, K_w = $kw",
            maximum(abs, same_history(m) - [x[1], x[2], field]), 1e-8)
    end

    m = SaturableMachine(; place..., form = "GENTPJ", current_saturation = 0.08,
        q_subtransient_reactance = 0.28, saturation = "quadratic")
    p, c = Grids.operating_point(m), m.stator.curve
    # in the form in which the paper prints it
    function printed(x, efd, power, fault)
        δ, ω, e1q, e2q, e1d, e2d = x
        e, xe = fault ? (0.0, 0.1) : (1.0, BEHIND)
        vd0, vq0 = e * sin(δ), e * cos(δ)
        f = id = iq = 0.0
        for _ in 1:200
            sd, sq = 1 + f, 1 + 1.7 / 1.8 * f
            xds, xqs = (0.25 - 0.2) / sd + 0.2, (0.28 - 0.2) / sq + 0.2
            # Vq = E''q - Id X''d - Iq R = e cos δ + xe Id, Vd = E''d + Iq X''q - Id R = e sin δ - xe Iq
            id, iq = [xds+xe 0.01; 0.01 -(xqs + xe)] \ [e2q - vq0, e2d - vd0]
            vq, vd = vq0 + xe * id, vd0 - xe * iq
            el = hypot(vq + iq * 0.01 + id * 0.2, vd + id * 0.01 - iq * 0.2)
            next = Grids.factor(c, el + 0.08hypot(id, iq))
            abs(next - f) < 1e-15 && break
            f = next
        end
        sd, sq = 1 + f, 1 + 1.7 / 1.8 * f
        eq2 = (e2q - e1q + id * (0.3 - 0.25) / sd) * (1.8 - 0.25) / (0.3 - 0.25)
        eq1 = e2q - eq2 + id * (1.8 - 0.25) / sd
        ed2 = (e2d - e1d - iq * (0.5 - 0.28) / sq) * (1.7 - 0.28) / (0.5 - 0.28)
        ed1 = e2d - ed2 - iq * (1.7 - 0.28) / sq
        torque = (e2q - id * (0.05 / sd + 0.2)) * iq + (e2d + iq * (0.08 / sq + 0.2)) * id
        return [
            2pi * 50 * ω, (power / (1 + ω) - torque - 0.5ω) / 6.0, (efd - sd * eq1) / 8.0,
            -sd * eq2 * (0.3 - 0.25) / (1.8 - 0.25) / 0.03, -sq * ed1 / 0.8,
            -sq * ed2 * (0.5 - 0.28) / (1.7 - 0.28) / 0.05],
        sd * eq1
    end
    x, field = history(printed, m.start[[1, 2, 3, 5, 4, 6]], p)
    record("GR58", "GENTPJ: after a short circuit, against the printed equations",
        maximum(abs, same_history(m) - [x[1], x[2], field]), 1e-8)

    # the field winding alone, with iron
    m = TransientMachine(; place..., windings = "field", factor_10 = 0.1, factor_12 = 0.4)
    p, a = Grids.operating_point(m), (sqrt(0.1 / 0.48) * 1.2 - 1) / (sqrt(0.1 / 0.48) - 1)
    function single(x, efd, power, fault)
        δ, ω, eq = x
        e, xe = fault ? (0.0, 0.1) : (1.0, BEHIND)
        id, iq = [0.3+xe 0.01; 0.01 -(1.5 + xe)] \ [eq - e * cos(δ), -e * sin(δ)]
        current = eq + 0.48 / (1.2 - a)^2 * max(eq - a, 0)^2 + 1.3id
        return [2pi * 50 * ω, (power / (1 + ω) - (eq * iq + 1.2id * iq) - 0.5ω) / 6.0,
            (efd - current) / 6.0],
        current
    end
    x, field = history(single, m.start[1:3], p)
    record("GR58", "field winding alone with iron, after a short circuit",
        maximum(abs, same_history(m) - [x[1], x[2], field]), 1e-8)
end

@testset "saturated machines in a network, and many in one block" begin
    f, ratings = flow_of(NINE), [2.5, 2.0, 1.2]
    machines = [
        SaturableMachine(;
            Grids.terminal(f, 1; rating = 2.5)..., q_transient_reactance = 1.0,
            q_reactance = 1.0, q_transient_time = 999.0, d_reactance = 1.4, inertia = 9.0),
        SaturableMachine(;
            Grids.terminal(f, 2; rating = 2.0)..., form = "GENTPJ", saturation = "power",
            current_saturation = 0.1, q_subtransient_reactance = 0.3),
        RoundRotorMachine(; Grids.terminal(f, 3; rating = 1.2)...)]
    points = Grids.operating_point.(machines)
    blocks = Any["n" => GridNetwork(f, machines; ratings, constant_power = 0.3)]
    wires, inputs = Pair{String, String}[], Any[]
    for k in 1:3
        append!(blocks, ["m$k" => machines[k], "x$k" => GridMachineMeter()])
        append!(wires,
            ["m$k.rotor" => "n.machine_$k", "n.stator_$k" => "m$k.stator",
                "m$k.rotor" => "x$k.rotor", "n.stator_$k" => "x$k.stator"])
        append!(inputs,
            ["m$k.field_voltage" => t -> points[k].start_field_voltage,
                "m$k.mechanical" => t -> points[k].start_power])
    end
    r = simulate(blocks, wires, 1.0; inputs, reltol = 1e-10)
    record("GR59", "nine buses at rest with saturated machines",
        max(maximum(abs, r["n.voltage"] .- abs.(f.voltage)),
            maximum(maximum(abs, r["x$k.field_current"] .- points[k].start_field_current)
            for k in 1:3)),
        1e-8)

    # three equal machines, one by one and in one block, through a short circuit
    common = (; inertia = 5.0, d_reactance = 1.7)
    places = [Grids.terminal(f, k; rating = ratings[k]) for k in 1:3]
    singles = [RoundRotorMachine(; common..., q...) for q in places]
    points = Grids.operating_point.(singles)
    net = GridNetwork(f, singles; ratings, bus_faults = [7 0.2 0.28 0 0])
    each(name) = [getfield(q, name) for q in places]
    together = RoundRotorMachines(;
        count = 3, common..., start_voltage = each(:start_voltage),
        start_angle = each(:start_angle), start_active_power = each(:start_active_power),
        start_reactive_power = each(:start_reactive_power))
    one = simulate([["n" => net]; ["m$k" => singles[k] for k in 1:3]],
        [w for k in 1:3
         for w in ("m$k.rotor" => "n.machine_$k", "n.stator_$k" => "m$k.stator")], 1.5;
        inputs = [w for k in 1:3
                  for w in ("m$k.field_voltage" => (t -> points[k].start_field_voltage),
            "m$k.mechanical" => (t -> points[k].start_power))], reltol = 1e-10)
    all_ = simulate(["n" => net, "m" => together],
        [w for k in 1:3
         for w in ("m.rotor_$k" => "n.machine_$k", "n.stator_$k" => "m.stator_$k")], 1.5;
        inputs = ["m.field_voltage" => t -> [p.start_field_voltage for p in points],
            "m.mechanical" => t -> [p.start_power for p in points]], reltol = 1e-10)
    record("GR60", "three machines in one block against three blocks",
        maximum(max(abs(last(one, "m$k.speed") - last(all_, "m.speed")[k]),
                    maximum(abs, last(one, "m$k.rotor") - last(all_, "m.rotor_$k")))
        for k in 1:3), 1e-9)
end

@testset "generator with droop" begin
    ground_all!(c, names...) = ground!(c, ("$n.n" for n in names)...)
    function loaded_circuit(generators, R)
        c = Circuit()
        for (name, g) in generators
            place!(c, name, g)
        end
        place!(c,
            "load",
            ThreePhaseLoad(connection = "star with neutral", resistance = [R], inductance = [0.0]))
        join!(c, ("$(first(g)).abc" for g in generators)..., "load.abc")
        ground_all!(c, first.(generators)..., "load")
        return CircuitBlock(c;
            outputs = [["$(first(g)).$q" for g in generators
                        for q in ("frequency", "turbine_power")]; "load.branch_voltage"])
    end
    # one generator that begins with its load stays there
    g = DroopGenerator(rated_power = 1e5, start_active_power = 6e4)
    b = loaded_circuit(["g" => g], 400^2 / 6e4)
    r = simulate(["c" => b], [], 0.3; reltol = 1e-9, abstol = 1e-9,
        inputs = ["c.g_set_power" => t -> 6e4, "c.g_set_reactive_power" => t -> 0.0])
    record("GR61", "a generator that begins at rest: change of its frequency in Hz",
        maximum(abs, r["c.g_frequency"] .- 50), 1e-6)

    # Two unequal ones on one resistor. At rest both have the same frequency and the same voltage v:
    # p = set - w / droop - D w,  v = 1 + droop (set - q),  and there is no reactive load.
    D, S = 15.0, (1e5, 6e4)
    first_ = DroopGenerator(;
        rated_power = S[1], power_droop = 0.04, voltage_droop = 0.05, damping = D,
        inertia = 0.2, governor_time = 0.05, regulator_time = 0.05, start_active_power = 4e4)
    second = DroopGenerator(;
        rated_power = S[2], power_droop = 0.06, voltage_droop = 0.08, damping = D,
        inertia = 0.2, governor_time = 0.05, regulator_time = 0.05, start_active_power = 4e4)
    set, set_q = (3e4, 2e4), (0.0, 1.2e4)
    # q1 S1 + q2 S2 = 0 and equal voltages
    q1 = (0.05 * set_q[1] / S[1] - 0.08 * set_q[2] / S[2]) / (0.05 + 0.08 * S[1] / S[2])
    v = 1 + 0.05 * (set_q[1] / S[1] - q1)
    need, R = v^2 * 8e4, 400^2 / 8e4
    w = (sum(set) - need) / sum(S[k] * (1 / (0.04, 0.06)[k] + D) for k in 1:2)
    b = loaded_circuit(["one" => first_, "two" => second], R)
    r = simulate(["c" => b], [], 2.5; reltol = 1e-8, abstol = 1e-8,
        inputs = [
            "c.one_set_power" => t -> set[1], "c.one_set_reactive_power" => t -> set_q[1],
            "c.two_set_power" => t -> set[2], "c.two_set_reactive_power" => t -> set_q[2]])
    found = [last(r, "c.one_frequency") / 50 - 1, last(r, "c.two_frequency") / 50 - 1,
        last(r, "c.one_turbine_power") / S[1] - (set[1] / S[1] - w / 0.04),
        last(r, "c.two_turbine_power") / S[2] - (set[2] / S[2] - w / 0.06),
        sqrt(sum(abs2, last(r, "c.load_branch_voltage"))) / 400 - v]
    record("GR61", "two generators share a load by their droop",
        maximum(abs, found - [w, w, 0, 0, 0]), 1e-6)
end

@testset "saturated machines and simple parts: checks and refusals" begin
    for b in (SaturableMachine(), SaturableMachine(form = "GENTPJ", current_saturation = 0.1),
        RoundRotorMachines(), RoundRotorMachines(count = 2, start_active_power = [
        0.3, 0.9]),
        GridNetwork(saturated_machines = [1 0.15 0.1 0.4 0.05 0.9], line_currents = true), DroopGenerator(),
        MechanicalPower(), FieldWindingScale(), TransientMachine(factor_10 = 0.1, factor_12 = 0.4))
        @test check(b)
    end
    r = simulate(["p" => MechanicalPower(lowest_speed = 5.0)], [], 4.0;
        inputs = ["p.power" => t -> 600.0, "p.speed" => t -> 5t])
    record("GR62", "torque from power and speed",
        maximum(abs(r["p.torque"][k] - 600 / max(5.0, 5t)) for (k, t) in enumerate(r.t)), 1e-12)
    for (words, make) in ((
        "only for GENTPJ", () -> SaturableMachine(current_saturation = 0.1)),
        ("only for GENQEC",
        () -> SaturableMachine(form = "GENTPJ", field_compensation = 0.1)),
        ("have to grow", () -> SaturableMachine(q_transient_reactance = 0.1)),
        ("needs one number or 3", () -> RoundRotorMachines(start_voltage = [1.0, 1.0])),
        ("no curve",
        () -> GridNetwork(saturated_machines = [1 0.15 0.1 0.4 0 1], saturation_curves = ["x"])),
        ("between zero and its other",
        () -> GridNetwork(saturated_machines = [1 0.3 0.1 0.4 0 1])),
        ("highest power", () -> DroopGenerator(start_active_power = 2e6)))
        @test_throws words make()
    end
end
