# Mean values against formulas, against the same equations by hand, and against valves that switch.

"An averaged converter between an ideal supply and a resistor."
function averaged(V, R, duty, stop; steps = Float64[], more...)
    b = AverageDCConverter(; supply_capacitance = 0.0, more...)
    return alone(b, ["supply" => VoltageSource(), "load" => Resistor(R)],
        ["supply.p cell.in", "cell.out load.p"], "supply.n load.n"; stop, stops = steps,
        outputs = ["load.voltage", "cell.coil_current", "cell.rest"],
        inputs = ["c.supply_voltage" => t -> V, "c.cell_duty" => t -> duty(t)])
end

@testset "mean values of DC converters" begin
    V, D, L, C, f = 48.0, 0.4, 1e-4, 1e-4, 50e3
    worst = energy = 0.0
    for kind in KINDS, (R, gaps) in ((5.0, false), (100.0, true))

        K = 2L * f / R
        M = !gaps ?
            Dict("buck" => D, "boost" => 1 / (1 - D), "buck-boost" => -D / (1 - D))[kind] :
            kind == "buck" ? 2 / (1 + sqrt(1 + 4K / D^2)) :
            kind == "boost" ? (1 + sqrt(1 + 4D^2 / K)) / 2 : -D / sqrt(K)
        s = averaged(
            V, R, t -> D, 30R * C; kind, inductance = L, capacitance = C, frequency = f,
            start_voltage = 0.9 * M * V)
        worst = max(worst, abs(last(s, "c.load_voltage") / (M * V) - 1))
        gaps || (energy = max(energy, s.energy["c"]))
        @test (last(s, "c.cell_rest") > 0.05) == gaps
    end
    record("PE38", "voltage ratio with and without gaps against the formulas", worst, 1e-6)
    record("PE38", "  energy balance without gaps", energy, 1e-9)

    # Two valves and a constant duty cycle: a linear circuit. With a diode and gaps: the equations
    # of the full-order model of Spiazzi, by small steps.
    r, RL, R = 0.02, 0.03, 6.0
    linear = gaps = 0.0
    for kind in KINDS
        e = kind == "buck-boost" ? -1.0 : 1.0
        on, off_ = kind == "buck" ? (1.0, 1.0) : (0.0, e)          # how much the output sees
        share = D * on + (1 - D) * off_
        A = [-(r + RL)/L -share/L; share/C -1/(R * C)]
        b = [(kind == "boost" ? V : D * V) / L, 0.0]
        x = after(A, b, [0.0, 0.0], 2e-3)
        s = averaged(
            V, R, t -> D, 2e-3; kind, second = "valve", inductance = L, capacitance = C,
            resistance = r, coil_resistance = RL)
        linear = max(linear, off(
            [
                last(s, "c.cell_coil_current"), last(s, "c.load_voltage")], x))
        energy = max(energy, s.energy["c"])

        vf, vd, load, v0 = 1.1, 0.7, 200.0, kind == "buck" ? 30.0 : e * 90.0
        function slopes(x, t)
            i, v = x
            up, down = kind == "buck" ? (V - v - vf, v + vd) :
                       kind == "boost" ? (V - vf, v - V + vd) : (V - vf, vd - v)
            d2 = 2L * f * i / (up * D) - D
            @assert 0 < d2 < 1 - D
            given = kind == "buck" ? i : i * d2 / (D + d2)
            [(D * up - d2 * down) / L, (e * given - v / load) / C]
        end
        # 0.7 of the current at which the gaps close
        i0 = 0.7 * D / 2L / f * (V - vf - (kind == "buck" ? v0 : 0.0))
        x = march(slopes, [i0, v0], 1e-3, 20_000)
        s = averaged(
            V, load, t -> D, 1e-3; kind, inductance = L, capacitance = C, frequency = f,
            forward_voltage = vf, diode_voltage = vd, start_current = i0, start_voltage = v0)
        gaps = max(gaps, off([last(s, "c.cell_coil_current"), last(s, "c.load_voltage")], x))
    end
    record("PE39", "two valves, start from rest, against the exact solution", linear, 1e-8)
    record("PE39", "a diode and gaps, against the same equations by hand", gaps, 1e-8)
    record("PE39", "  energy balance with two valves", energy, 1e-9)
end

"""
The largest difference between an averaged converter and one that switches, at the ends of the
periods, of the largest voltage. The duty cycle jumps at t1.
"""
function against_valves(
        kind, R; V = 48.0, L = 1e-4, C = 1e-4, f = 50e3, t1 = 2e-4, stop = 8e-4)
    duty(t) = t < t1 ? 0.3 : 0.45
    N = round(Int, stop * f)
    ends = [(k + q) / f for k in 0:(N - 1) for q in (duty((k + 0.5) / f), 1)]
    start = Dict("buck" => 14.0, "boost" => 68.0, "buck-boost" => -20.0)[kind]
    mean_ = averaged(V, R, duty, stop; steps = ends[2:2:(end - 1)], kind, inductance = L,
        capacitance = C, frequency = f, start_voltage = start)
    b = DCConverter(; kind, inductance = L, capacitance = C, start_voltage = start)
    exact = alone(b, ["supply" => VoltageSource(), "load" => Resistor(R)],
        ["supply.p cell.in", "cell.out load.p"], "supply.n load.n"; stop,
        stops = ends[1:(end - 1)], outputs = ["load.voltage"],
        inputs = ["c.supply_voltage" => t -> V,
            "c.cell_gate" => stairs(ends, repeat([1.0, 0.0], N))])
    look(s) = [s["c.load_voltage"][searchsortedlast(s.t, t * (1 + 1e-12))]
               for t in ends[2:2:end]]
    return off(look(mean_), look(exact))
end

@testset "mean values against valves that switch" begin
    # Some have gaps in the current all the time, some never, and some only for a while.
    found = together(against_valves, [(kind, R) for kind in KINDS
                                      for R in (5.0, 25.0, 150.0)])
    println("      buck, boost, buck-boost with 5, 25 and 150 Ω: ", round.(found; sigdigits = 2))
    record("PE40", "voltage of nine converters after a jump of the duty cycle", maximum(found), 0.03)

    # A full bridge with pulses of 20 kHz and its mean values, with a sine as reference
    w, RL, LL, tend = 2pi * 50, 4.0, 5e-3, 0.013
    wave(t) = 0.8sin(w * t)
    load = ["supply" => VoltageSource(), "coil" => Inductor(LL), "load" => Resistor(RL)]
    joints(top) = ["supply.p cell.p", "cell.a coil.a", "coil.b load.p", "load.n cell.b"]
    c = circuit(["cell" => FullBridge(); load], joints(1), "cell.n supply.n")
    s = simulate(
        ["c" => CircuitBlock(c; outputs = "coil.current"),
            "m" => BridgeModulator(phases = 2, frequency = 20e3, sampling = "twice")],
        ["m.gates" => "c.cell_gates"], tend; edges = true,
        inputs = [
            "m.reference" => t -> [wave(t), -wave(t)], "c.supply_voltage" => t -> 300.0])
    a = alone(AverageBridge(phases = 2, inductance = 0.0, supply_capacitance = 0.0), load,
        joints(1), "supply.n"; stop = tend, outputs = ["coil.current", "cell.current"],
        inputs = [
            "c.cell_reference" => t -> [wave(t), -wave(t)], "c.supply_voltage" =>
                t -> 300.0])
    i = Lagging(240.0, w, RL, LL)(tend)
    @test last(a, "c.coil_current") ≈ i rtol = 1e-8
    @test last(a, "c.cell_current") ≈ [i, -i] rtol = 1e-8
    record("PE40", "full bridge with 20 kHz against its mean values",
        abs(last(s, "c.coil_current") / i - 1), 0.01)
end

@testset "mean values of a bridge for three phases" begin
    # A stiff supply and a load in star without a neutral. By hand: one phasor for each phase.
    V, m, w, R, L = 600.0, 0.85, 2pi * 60, 3.0, 4e-3
    reference(t) = [m * sin(w * t - 2pi * k / 3) for k in 0:2]
    b = AverageBridge(inductance = L, resistance = 0.2, start_supply_voltage = V)
    star = ["r$k" => Resistor(R) for k in 1:3]
    joints = [
        "supply.p cell.p", "cell.a r1.p", "cell.b r2.p", "cell.c r3.p", "r1.n r2.n r3.n"]
    s = alone(b, ["supply" => VoltageSource(steady = true); star], joints, "supply.n";
        stop = 0.02, outputs = ["cell.current", "cell.drawn_current", "supply.current"],
        inputs = ["c.supply_voltage" => t -> V, "c.cell_reference" => reference])
    function phase(k, t)
        # the sine of phase k is at the angle −2πk/3 when the run begins
        z = hypot(R + 0.2, w * L)
        lasting(t) = m * V / 2 / z * sin(w * t - 2pi * k / 3 - atan(w * L, R + 0.2))
        return lasting(t) - lasting(0.0) * exp(-t * (R + 0.2) / L)
    end
    i = [phase(k, 0.02) for k in 0:2]
    drawn = sum(reference(0.02) .* i) / 2
    record("PE41", "bridge for three phases, currents and supply",
        max(off(last(s, "c.cell_current"), i),
            abs(last(s, "c.cell_drawn_current") / drawn - 1),
            abs(-last(s, "c.supply_current") / drawn - 1)), 1e-8)
    record("PE41", "  energy balance", s.energy["c"], 1e-9)
    # A supply with a resistance and the capacitor of the block, one leg: two states and a product
    Rs, Cs, E = 0.5, 2e-3, 100.0
    d(t) = 0.5 + 0.3sin(200t)
    x = march(
        (x, t) -> [(d(t) * x[2] - (R + 0.2) * x[1]) / L,
            ((E - x[2]) / Rs - d(t) * x[1]) / Cs],
        [0.0, 90.0],
        0.03,
        20_000)
    b = AverageBridge(
        phases = 1, inductance = L, resistance = 0.2, supply_capacitance = Cs,
        start_supply_voltage = 90.0)
    s = alone(
        b, ["supply" => VoltageSource(), "wire" => Resistor(Rs), "load" => Resistor(R)],
        ["supply.p wire.p", "wire.n cell.p", "cell.a load.p"], "supply.n load.n"; stop = 0.03,
        outputs = ["cell.current", "cell.supply_voltage"],
        inputs = ["c.supply_voltage" => t -> E, "c.cell_reference" => t -> [2d(t) - 1]])
    record("PE41", "  one leg behind a supply with a resistance",
        off([last(s, "c.cell_current")[1], last(s, "c.cell_supply_voltage")], x), 1e-8)
    record("PE41", "  energy balance", s.energy["c"], 1e-9)
    # references beyond the rails are limited, and without the capacitor the reason is given
    over = alone(AverageBridge(phases = 1, supply_capacitance = 0.0),
        ["supply" => VoltageSource(), "load" => Resistor(R)],
        ["supply.p cell.p", "cell.a load.p"], "supply.n load.n"; stop = 0.05,
        outputs = ["cell.current"],
        inputs = ["c.supply_voltage" => t -> E, "c.cell_reference" => t -> [1.7]])
    @test last(over, "c.cell_current")[1] ≈ E / R rtol = 1e-6
    e = try
        alone(AverageBridge(phases = 1, supply_capacitance = 0.0),
            ["supply" => VoltageSource(), "wire" => Resistor(Rs), "load" => Resistor(R)],
            ["supply.p wire.p", "wire.n cell.p", "cell.a load.p"], "supply.n load.n"; stop = 1.0)
    catch e
        e
    end
    @test e isa Refusal && e.code === :circle
end

@testset "power sensor" begin
    V, w, R, L, t = 325.0, 2pi * 50, 5.0, 0.02, 0.031
    s = alone(PowerSensor(),
        ["supply" => VoltageSource(), "coil" => Inductor(L), "load" => Resistor(R)],
        ["supply.p cell.a", "cell.b coil.a", "coil.b load.p"], "supply.n load.n"; stop = t,
        outputs = ["cell.power", "cell.energy", "cell.voltage", "cell.current"],
        inputs = ["c.supply_voltage" => t -> V * sin(w * t)])
    i = Lagging(V, w, R, L)
    # the energy by Simpson's rule
    n = 20_000
    p(t) = V * sin(w * t) * i(t)
    e = t / 3n * sum((k in (0, n) ? 1 : isodd(k) ? 4 : 2) * p(k * t / n) for k in 0:n)
    record("PE42", "power and energy of a lagging load",
        max(abs(last(s, "c.cell_power") / p(t) - 1), abs(last(s, "c.cell_energy") / e - 1)), 1e-8)
    record("PE42", "  energy balance", s.energy["c"], 1e-9)
end
