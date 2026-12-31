# Timer, crystal, voltage-controlled oscillator and multiplier against formulas.

"""
How long the output of the timer is high and low as an oscillator. The capacitor C goes up through
Ra + Rb and down through Rb, while the switch Rd holds the middle down. The levels are Vc / 2 and
Vc, and everything happens a delay later.
"""
function high_and_low(V, Vc, Ra, Rb, C, Rd, delay)
    up, down = (Ra + Rb) * C, (Rb + Ra * Rd / (Ra + Rd)) * C
    aim = V * Rd / (Ra + Rd)
    top = V - (V - Vc) * exp(-delay / up)
    bottom = aim + (Vc / 2 - aim) * exp(-delay / down)
    return up * log((V - bottom) / (V - Vc)) + delay,
    down * log((top - aim) / (Vc / 2 - aim)) + delay
end

@testset "timer as an oscillator" begin
    V, Ra, Rb, C, Rd = 9.0, 4.7e3, 1e4, 1e-8, 20.0
    worst = energy = 0.0
    for delay in (0.0, 3e-6), Vc in (nothing, 4.0)

        c = circuit(
            ["t" => ThresholdTimer(; delay, discharge_resistance = Rd),
                "rail" => SupplyRail(voltage = V), "a" => Resistor(Ra), "b" => Resistor(Rb),
                "c" => Capacitor(C), "load" => Resistor(1e3),
                "control" => Vc === nothing ? OpenEnd() : SupplyRail(voltage = Vc)],
            ["rail.v t.p t.reset a.p", "a.n b.p t.discharge",
                "b.n c.p t.trigger t.threshold", "t.out load.p",
                Vc === nothing ? "t.control control.a" : "t.control control.v"],
            "t.n c.n load.n")
        s = simulate(["c" => CircuitBlock(c; outputs = ("t.gates", "c.voltage"))], [], 1.2e-3)
        rises, falls = edges_of(s, "c.t_gates", 1)
        high, low = high_and_low(V, something(Vc, 2V / 3), Ra, Rb, C, Rd, delay)
        # The first period begins with an empty capacitor, so it is left out.
        filter!(>(falls[1]), rises)
        @test length(rises) >= 3
        for k in 1:(length(rises) - 1)
            worst = max(worst, abs((falls[k + 1] - rises[k]) / high - 1),
                abs((rises[k + 1] - falls[k + 1]) / low - 1))
        end
        energy = max(energy, s.energy["c"])
    end
    record("EL12", "timer as an oscillator, how long high and low", worst, 1e-9)
    record("EL12", "  energy balance", energy, 1e-9)
end

@testset "timer for one pulse, and who wins" begin
    V, R, C, Rd = 5.0, 1e4, 1e-9, 10.0
    c = circuit(
        ["t" => ThresholdTimer(delay = 0.0, discharge_resistance = Rd),
            "rail" => SupplyRail(voltage = V), "r" => Resistor(R), "c" => Capacitor(C),
            "start" => VoltageSource(), "stop" => VoltageSource(), "e1" => OpenEnd(),
            "e2" => OpenEnd()],
        ["rail.v t.p r.p", "r.n c.p t.discharge t.threshold", "start.p t.trigger",
            "stop.p t.reset", "t.control e1.a", "t.out e2.a"],
        "t.n c.n start.n stop.n")
    # a short pulse, one that is ended by the reset, and one held by the trigger
    ends = [1e-6, 1.1e-6, 4e-5, 4.1e-5, 4.5e-5, 5e-5, 7e-5, 9e-5]
    s = simulate(["c" => CircuitBlock(c; outputs = "t.gates")], [], 1.2e-4; stops = ends,
        inputs = ["c.start_voltage" => stairs(ends, [V, 0, V, 0, V, V, V, 0, V]),
            "c.stop_voltage" => stairs(ends, [V, V, V, V, V, 0, V, V, V])])
    rises, falls = edges_of(s, "c.t_gates", 1)
    rest_ = V * Rd / (R + Rd)
    @test length(rises) == length(falls) == 3
    wanted = [1e-6 + R * C * log((V - rest_) / (V / 3)), 4.5e-5, 9e-5]
    record("EL12", "timer: ends of three pulses, s",
        max(maximum(abs, rises - [1e-6, 4e-5, 7e-5]), maximum(abs, falls - wanted)), 1e-14)
end

@testset "crystal" begin
    # A step behind a resistor. The three states follow from a matrix exponential.
    f, R, Cs, Cp, Rs, U = 1e5, 2e3, 1e-13, 5e-12, 1e5, 10.0
    L = 1 / ((2pi * f)^2 * Cs)
    c = circuit(
        ["in" => VoltageSource(), "r" => Resistor(Rs),
            "q" => Crystal(series_frequency = f, resistance = R, series_capacitance = Cs,
                parallel_capacitance = Cp)],
        ["in.p r.p", "r.n q.a"], "in.n q.b")
    stops = [k * 0.317 / f for k in 1:60]
    s = simulate(
        ["c" => CircuitBlock(c; outputs = ("q.voltage", "q.current", "q.motion_current"))],
        [], stops[end]; stops, inputs = ["c.in_voltage" => t -> U])
    A = [-1/(Rs * Cp) -1/Cp 0; 1/L -R/L -1/L; 0 1/Cs 0]
    rest_ = [U, 0, U]
    worst = 0.0
    for t in stops
        k = findfirst(>=(t * (1 - 1e-12)), s.t)
        v, i, _ = rest_ - exp(A * s.t[k]) * rest_
        worst = max(worst, abs(s["c.q_voltage"][k] - v) / U,
            abs(s["c.q_motion_current"][k] - i) * sqrt(L / Cs) / U,
            abs(s["c.q_current"][k] - (U - v) / Rs) * Rs / U)
    end
    record("EL13", "crystal after a step, 19 periods", worst, 1e-7)
    record("EL13", "  energy balance", s.energy["c"], 1e-9)
end

@testset "oscillator with a voltage" begin
    f0, K, w, peak, V, middle = 2e4, 3e3, 2pi * 700, 4.0, 2.5, 1.0
    shapes = ("sine" => p -> sinpi(2p), "square" => p -> mod(p, 1) < 0.5 ? 1.0 : -1.0,
        "triangle" => p -> (q = mod(p, 1); q < 0.5 ? 4q - 1 : 3 - 4q))
    worst = 0.0
    for (shape, wave) in shapes
        b = VoltageControlledOscillator(; shape, center_frequency = f0, sensitivity = K,
            amplitude = V, offset = middle, output_resistance = 1e3)
        c = circuit(["in" => VoltageSource(), "k" => b, "load" => Resistor(1e3)],
            ["in.p k.in", "k.out load.p"], "in.n k.n load.n")
        s = simulate(["c" => CircuitBlock(c; outputs = "load.voltage")], [], 1e-3;
            maxstep = 1e-6, inputs = ["c.in_voltage" => t -> peak * sin(w * t)])
        for (t, v) in zip(s.t, s["c.load_voltage"])
            phase = f0 * t + K * peak * (1 - cos(w * t)) / w
            # at the edge of a square wave both values are right
            shape == "square" && abs(phase - round(2phase) / 2) < 1e-7 && continue
            worst = max(worst, abs(v - (middle + V * wave(phase)) / 2) / V)
        end
    end
    record("EL14", "three waves whose frequency follows a sine", worst, 1e-7)
    # beyond both limits, with edges at every half period
    worst = 0.0
    for (u, f) in ((20.0, 5e4), (-20.0, 4e3), (-2.0, f0 - 2K))
        b = VoltageControlledOscillator(shape = "square", center_frequency = f0,
            sensitivity = K, lowest_frequency = 4e3, highest_frequency = 5e4)
        c = circuit(["in" => VoltageSource(), "k" => b, "load" => Resistor(1e3)],
            ["in.p k.in", "k.out load.p"], "in.n k.n load.n")
        s = simulate(["c" => CircuitBlock(c; outputs = "load.voltage")], [], 2e-3;
            inputs = ["c.in_voltage" => t -> u])
        rises, falls = edges_of(s, "c.load_voltage", 1)
        @test length(rises) >= 7
        worst = max(worst, maximum(abs, rises * f - (1:length(rises))),
            maximum(abs, falls * f - ((1:length(falls)) .- 0.5)))
    end
    record("EL14", "  edges at the limits of the frequency, in periods", worst, 1e-9)
end

@testset "multiplier" begin
    U, Ro, RL = 2.0, 100.0, 900.0
    first_, second_ = t -> 5sin(2pi * 1e3 * t), t -> 4cos(2pi * 300 * t) + 3
    worst = shared = energy = 0.0
    around = ["one" => VoltageSource(), "two" => VoltageSource(), "load" => Resistor(RL)]
    joints = ["one.p cell.x_p", "two.p cell.y_n", "cell.out load.p"]       # y backwards
    for supply in FORMS
        b = AnalogMultiplier(; scale_voltage = U, bandwidth = 0.0, output_resistance = Ro,
            supply)
        extra = supply == "terminals" ? ["plus.current", "minus.current"] : String[]
        s = amplifier(
            b, around, joints, "one.n two.n cell.x_n cell.y_p load.n"; stop = 3e-3,
            maxstep = 2e-5, outputs = [["load.voltage"]; extra],
            inputs = ["c.one_voltage" => first_, "c.two_voltage" => second_])
        limited = false
        for (k, t) in enumerate(s.t)
            free = -first_(t) * second_(t) / U
            limited |= abs(free) > 12
            i = clamp(free, -12, 12) / (Ro + RL)
            worst = max(worst, abs(s["c.load_voltage"][k] - i * RL) / 12)
            supply == "terminals" || continue
            shared = max(shared, abs(-s["c.plus_current"][k] - max(i, 0)),
                abs(s["c.minus_current"][k] - max(-i, 0)))
        end
        @test limited
        energy = max(energy, s.energy["c"])
    end
    record("EL15", "multiplier in all four quadrants, also at its limit", worst, 1e-8)
    record("EL15", "  output current that does not come from the right rail, A", shared, 1e-9)
    record("EL15", "  energy balance", energy, 1e-9)
    # With a bandwidth it follows a step like a resistor and a capacitor, and at the limit it stops.
    f, ends, aims = 1e5, [1e-6, 8e-6, 1.1e-5], [-6.0, 30.0, 4.0]
    worst = 0.0
    for supply in FORMS
        b = AnalogMultiplier(; bandwidth = f, output_resistance = 0.0, supply)
        s = amplifier(b, around, joints, "one.n two.n cell.x_n cell.y_p load.n";
            stop = ends[end], stops = ends[1:2], outputs = ["load.voltage"],
            inputs = ["c.one_voltage" => t -> 10.0, "c.two_voltage" => stairs(ends, -aims)])
        y, t0 = 0.0, 0.0
        for (t1, aim) in zip(ends, aims)
            y = clamp(aim + (y - aim) * exp(-2pi * f * (t1 - t0)), -12, 12)
            worst = max(worst, abs(s["c.load_voltage"][findfirst(==(t1), s.t)] - y) / 12)
            t0 = t1
        end
    end
    record("EL15", "multiplier with a bandwidth, back from its limit", worst, 1e-8)
end
