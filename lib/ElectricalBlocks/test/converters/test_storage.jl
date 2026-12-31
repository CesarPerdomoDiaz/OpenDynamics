# Batteries and supercapacitors against formulas and against the same physics in another form.

@testset "battery with a constant current" begin
    Q, E, K, A, B, R, C, n, m = 2.5, 3.6, 0.015, 0.3, 6.0, [0.02, 0.05], [500.0, 9000.0], 4,
    3
    b(; more...) = inside(Battery(;
        capacity = Q, full_voltage = E, fall = K, extra_voltage = A,
        extra_rate = B, resistance = 0.03, pair_resistances = R, pair_capacitances = C,
        cells_in_series = n, strings = m, more...))
    # discharge and charge, for most of the capacity
    worst = energy = 0.0
    for (start, I, t) in ((1.0, 5.0, 1500.0), (0.9, 1.0, 7000.0), (0.1, -2.0, 3500.0))
        s = simulate(["b" => b(start_level = start)], [], t;
            inputs = ["b.current" => t -> -I * m])
        it = Q * (1 - start) + I * t / 3600          # what has been taken, in A·h
        # equation 1 of Tremblay and Dessaint without its resistances, with K / Q as their K
        v = E - K / Q * Q / (Q - it) * it + A * exp(-B / Q * it) -
            sum(I * R .* (1 .- exp.(-t ./ (R .* C))))
        worst = max(worst, abs(last(s, "b.inner_voltage") / (n * v) - 1),
            abs(last(s, "b.level") - (1 - it / Q)))
        energy = max(energy, s.energy["b"])
        @test all(iszero, s["b.limit"])
    end
    record("PE24", "battery with a constant current against its formula", worst, 1e-9)
    record("PE24", "  chemical and electrical energy and heat", energy, 1e-9)

    # empty and full: the moment, the message, and nothing lost if it goes on
    late = energy = 0.0
    for (start, I, level, flag, word) in (
        (0.5, 6.0, 0.05, -1.0, "empty"), (0.8, -3.0, 1.0, 1.0, "full"))
        due = (start - level) * Q * 3600 / I
        s = simulate(["b" => b(start_level = start, at_limit = "go on")], [], 1.3due;
            inputs = ["b.current" => t -> -I * m])
        late = max(late, abs(s.t[findfirst(==(flag), s["b.limit"])] - due) / due)
        energy = max(energy, s.energy["b"])
        @test last(s, "b.level") ≈ start - 1.3 * (start - level)
        e = try
            simulate(["b" => b(start_level = start)], [], 1.3due;
                inputs = ["b.current" => t -> -I * m])
        catch e
            e
        end
        @test e isa Refusal &&
              occursin("$word at t = $(round(due; sigdigits = 6))", e.reason)
    end
    record("PE25", "moment at which the battery is empty or full", late, 1e-9)
    record("PE25", "  energy balance beyond it", energy, 1e-9)
end

@testset "battery from tables" begin
    levels, volts = [0.0, 0.2, 0.7, 1.0], [3.0, 3.5, 3.8, 4.2]
    Rs, Cs = [0.05 0.02; 0.03 0.01; 0.02 0.01; 0.025 0.02],
    [800.0 3e4; 1500.0 2e4; 2000.0 5e4; 1000.0 4e4]
    b = TableBattery(capacity = 3.0; levels, voltages = volts,
        resistances = [0.05, 0.03, 0.02, 0.02], pair_resistances = Rs, pair_capacitances = Cs,
        start_level = 0.95)
    look(table, s) = (k = clamp(searchsortedlast(levels, s), 1, 3);
        table[k] +
        (s - levels[k]) * (table[k + 1] - table[k]) / (levels[k + 1] - levels[k]))
    I = 4.0
    # by hand from corner to corner of the tables, with the charge as the measure of time
    x, s0, bends = zeros(2), 0.95, [0.7, 0.2, 0.08]
    for s1 in bends
        t = (s0 - s1) * 3 * 3600 / I
        level(q) = s0 + (s1 - s0) * q / t
        # just inside the piece, so that no look falls beyond its end
        inside(q) = clamp(level(q), s1 + 1e-14, s0 - 1e-14)
        x = march(
            (v, q) -> [-I / look(Cs[:, k], inside(q)) -
                       v[k] / look(Rs[:, k], inside(q)) / look(Cs[:, k], inside(q))
                       for k in 1:2],
            x,
            t,
            4000)
        s0 = s1
    end
    s = simulate(["b" => b], [], (0.95 - 0.08) * 3 * 3600 / I; reltol = 1e-10,
        inputs = ["b.current" => t -> -I])
    record("PE26", "battery from tables, two pairs",
        abs(last(s, "b.voltage") / (look(volts, 0.08) + sum(x)) - 1), 1e-9)
    record("PE26", "  energy balance", s.energy["b"], 1e-9)
    @test last(s, "b.resistance") ≈ look([0.05, 0.03, 0.02, 0.02], 0.08)
    # many points on the curve of the other battery give nearly the same battery
    a = Battery(start_level = 1.0)
    s = range(0.05, 1; length = 400)
    c = TableBattery(levels = collect(s),
        voltages = [3.7 - 0.02(1 - q) / q + 0.4exp(5(q - 1)) for q in s],
        resistances = fill(0.02, 400), pair_resistances = fill(0.01, 400, 1),
        pair_capacitances = fill(2000.0, 400, 1))
    run(q) = simulate(["b" => q], [], 3000.0; inputs = ["b.current" => t -> -5.0])
    ends = [last(run(inside(a)), "b.inner_voltage"), last(run(c), "b.voltage")]
    record("PE26", "  against the formula, 400 levels", abs(ends[2] / ends[1] - 1), 1e-5)
end

@testset "battery in a circuit" begin
    # It feeds a resistor through a coil. By hand: three equations.
    R0, RL, L = 0.02, 0.5, 0.4
    b = Battery(start_level = 0.9)          # its resistance is R0
    s = alone(b, ["coil" => Inductor(L), "load" => Resistor(RL)],
        ["cell.p coil.a", "coil.b load.p"], "load.n"; stop = 600.0,
        outputs = ["load.voltage", "cell.level", "cell.voltage", "cell.current"])
    E(q) = 3.7 - 0.02(1 - q) / q + 0.4exp(-5(1 - q))
    x = march(
        (x, t) -> [-x[3] / 18000, -x[3] / 2000 - x[2] / 20,
            (E(x[1]) + x[2] - (R0 + RL) * x[3]) / L],
        [0.9, 0.0, 0.0],
        600.0,
        20_000)
    record("PE27", "battery, coil and resistor in a circuit",
        max(abs(last(s, "c.load_voltage") / (RL * x[3]) - 1), abs(last(s, "c.cell_level") /
                                                                  x[1] - 1)), 1e-8)
    record("PE27", "  energy balance of battery and circuit",
        s.energy["c"], 1e-9)
    @test last(s, "c.cell_current") ≈ -x[3] rtol = 1e-7
    @test last(s, "c.cell_voltage") ≈ last(s, "c.load_voltage") rtol = 1e-2
end

@testset "supercapacitor" begin
    # The matrices of equations 5 and 6 of Zucca and others, with the current of the leak in y.
    Ri, Rd, Rl, C0, C1, Cd, Cl, Rq = 0.02, 1.5, 12.0, 80.0, 25.0, 12.0, 30.0, 400.0
    den = Ri * Rl + Ri * Rd + Rd * Rl
    terminal(v, y) = (Rd * Rl * v[1] + Ri * Rl * v[2] + Ri * Rd * v[3] + Ri * Rd * Rl * y) /
                     den
    # y = i − terminal / Rq, solved for y
    beside(v, i) = (i - terminal(v, 0.0) / Rq) / (1 + Ri * Rd * Rl / den / Rq)
    function slopes(v, i)
        C = [C0 + C1 * v[1], Cd, Cl]
        A = [-(Rd + Rl) Rl Rd; Rl -(Rl + Ri) Ri; Rd Ri -(Ri + Rd)]
        return (A * v + [Rd * Rl, Rl * Ri, Rd * Ri] * beside(v, i)) ./ (den * C)
    end
    n, m, steps = 6, 2, [(30.0, 8.0), (60.0, 0.0), (25.0, -6.0)]
    b = Supercapacitor(capacitance = C0, capacitance_slope = C1, resistance = Ri,
        slow_resistances = [Rd, Rl], slow_capacitances = [Cd, Cl], leakage_resistance = Rq,
        start_voltage = 0.4, highest_voltage = 2.0, cells_in_series = n, strings = m)
    v, ends = fill(0.4, 3), cumsum(first.(steps))
    for (t, i) in steps
        v = march((v, _) -> slopes(v, i), v, t, 20_000)
    end
    R = 1 / (1 / Ri + 1 / Rd + 1 / Rl + 1 / Rq)
    i(t) = m * stairs(ends, last.(steps))(t)
    s = simulate(
        ["b" => inside(b)], [], ends[end]; stops = ends[1:2], inputs = ["b.current" => i])
    record("PE28", "supercapacitor with three branches, charge, rest and discharge",
        abs((last(s, "b.inner_voltage") + n / m * R * i(ends[end])) /
            (n * terminal(v, beside(v, -6.0))) - 1), 1e-9)
    record("PE28", "  energy balance", s.energy["b"], 1e-9)
    @test any(==(1), s["b.limit"]) && s["b.limit"][1] == 0
    # one branch: charge C0 v + slope v² / 2 grows with the time
    b = Supercapacitor(
        capacitance = C0, capacitance_slope = C1, slow_resistances = Float64[],
        slow_capacitances = Float64[], start_voltage = 0.5)
    s = simulate(["b" => inside(b)], [], 20.0; inputs = ["b.current" => t -> 7.0])
    q = C0 * 0.5 + C1 / 2 * 0.25 + 140
    record("PE28", "  one branch against its charge",
        abs(last(s, "b.inner_voltage") / ((sqrt(C0^2 + 2C1 * q) - C0) / C1) - 1), 1e-9)

    # The same three branches as parts of a circuit, with a constant capacitance
    pack = Supercapacitor(capacitance = C0, capacitance_slope = 0.0, resistance = Ri,
        slow_resistances = [Rd, Rl], slow_capacitances = [Cd, Cl], leakage_resistance = Rq,
        start_voltage = 1.5)
    load = ["load" => Resistor(0.3)]
    a = alone(
        pack, load, ["cell.p load.p"], "load.n"; stop = 40.0, outputs = ["cell.voltage"])
    branches = [q
                for (k, (r, c)) in enumerate(((Ri, C0), (Rd, Cd), (Rl, Cl)))
                for q in ("r$k" => Resistor(r), "c$k" => Capacitor(c, 1.5))]
    c = circuit([branches; "leak" => Resistor(Rq); load],
        ["r1.p r2.p r3.p leak.p load.p"; ["r$k.n c$k.p" for k in 1:3]],
        "c1.n c2.n c3.n leak.n load.n")
    d = simulate(["c" => CircuitBlock(c; outputs = "load.voltage")], [], 40.0)
    record("PE28", "  against its branches as parts of a circuit",
        abs(last(a, "c.cell_voltage") / last(d, "c.load_voltage") - 1), 1e-9)
    record("PE28", "  energy balance in the circuit", a.energy["c"], 1e-9)
end
