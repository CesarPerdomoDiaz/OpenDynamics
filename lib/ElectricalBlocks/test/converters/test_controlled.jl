# Switches controlled by the circuit, the current limiter and the cable, against formulas.

@testset "switches controlled by a voltage and a current" begin
    # A sine between two thresholds 0.8 ± 0.3. The switch joins 10 V to a resistor.
    w, peak, mid, h, E, R, r = 2pi * 1e4, 3.0, 0.8, 0.6, 10.0, 100.0, 0.5
    up(n) = (2pi * n + asin((mid + h / 2) / peak)) / w
    down(n) = (2pi * n + pi - asin((mid - h / 2) / peak)) / w
    moments = level = energy = 0.0
    for (T, source, Rs) in ((VoltageControlledSwitch, VoltageSource(), 0.0),
        (CurrentControlledSwitch, CurrentSource(), 0.0),
        (VoltageControlledSwitch, VoltageSource(), 1e4))
        b = T(; threshold = mid, hysteresis = h, resistance = r, open_resistance = Rs)
        # a current source gives its current out of n
        ends = source isa CurrentSource ? ("n", "p") : ("p", "n")
        c = circuit(
            ["in" => source, "k" => b, "rail" => SupplyRail(voltage = E),
                "load" => Resistor(R)],
            ["in.$(ends[1]) k.control_p", "rail.v k.p", "k.n load.p"],
            "in.$(ends[2]) k.control_n load.n")
        block = CircuitBlock(c; outputs = ("k.closed", "load.voltage"))
        s = simulate(["c" => block], [], 3.4e-4; maxstep = 2e-6,
            inputs = ["c." * EB.inports(block)[1].name => t -> peak * sin(w * t)])
        v, on = s["c.load_voltage"], s["c.k_closed"]
        turns = [k for k in 2:length(on) if on[k] != on[k - 1]]
        @test length(turns) == 7
        wanted = [isodd(j) ? up((j - 1) / 2) : down(j / 2 - 1) for j in 1:7]
        moments = max(moments, maximum(abs, s.t[turns] - wanted))
        for k in 3:length(on)
            k in turns && continue
            i = on[k] > 0.5 ? E / (R + (Rs > 0 ? r * Rs / (r + Rs) : r)) :
                Rs > 0 ? E / (R + Rs) : 0.0
            level = max(level, abs(v[k] - R * i) / E)
        end
        energy = max(energy, s.energy["c"])
    end
    record("PE45", "moments of the controlled switches, s", moments, 1e-12)
    record("PE45", "  voltage of the load", level, 1e-12)
    record("PE45", "  energy balance", energy, 1e-9)
    # Between both thresholds the switch begins as it was told to.
    for begins in ("open", "closed")
        c = circuit(
            ["in" => SupplyRail(voltage = 1.0),
                "k" => VoltageControlledSwitch(;
                    threshold = 1.0, hysteresis = 0.5, begins),
                "load" => Resistor(1.0)],
            ["in.v k.control_p k.p", "k.n load.p"], "k.control_n load.n")
        s = simulate(["c" => CircuitBlock(c; outputs = "load.voltage")], [], 1e-3)
        @test (last(s, "c.load_voltage") > 0.5) == (begins == "closed")
    end
end

@testset "current limiter" begin
    V, w, R, r, high, low = 20.0, 2pi * 50, 10.0, 0.5, 1.2, 0.7
    limiter = CurrentLimiter(limit_forward = high, limit_backward = low, resistance = r)
    c = circuit(["in" => VoltageSource(), "l" => limiter, "r" => Resistor(R)],
        ["in.p l.p", "l.n r.p"], "in.n r.n")
    s = simulate(["c" => CircuitBlock(c; outputs = ("l.current", "l.voltage"))], [], 0.04;
        maxstep = 1e-4, inputs = ["c.in_voltage" => t -> V * sin(w * t)])
    worst = 0.0
    # the first two values are those before the circuit has begun
    for (t, i, v) in Iterators.drop(zip(s.t, s["c.l_current"], s["c.l_voltage"]), 2)
        wanted = clamp(V * sin(w * t) / (R + r), -low, high)
        worst = max(worst, abs(i - wanted), abs(v - (V * sin(w * t) - R * wanted)) / V)
    end
    record("PE46", "current limiter in front of a resistor", worst, 1e-8)
    record("PE46", "  energy balance", s.energy["c"], 1e-9)
    # With a coil the current rises to one limit, waits there, and runs to the other one.
    E, L, turn_, stop = 50.0, 0.02, 2e-3, 5e-3
    c = circuit(
        ["in" => VoltageSource(), "l" => limiter,
            "r" => Resistor(R), "coil" => Inductor(L)],
        ["in.p l.p", "l.n r.p", "r.n coil.a"], "in.n coil.b")
    # The voltage is asked for as well, so that the circuit reads the limits. Without it the
    # current that is shown was too small while the limiter holds the current of the coil.
    block = CircuitBlock(c; outputs = ("l.current", "l.limiter_voltage"))
    s = simulate(["c" => block], [], stop; stops = [turn_],
        maxstep = 2e-5, inputs = ["c.in_voltage" => t -> t < turn_ ? E : -E])
    aim, tau = E / (R + r), L / (R + r)
    worst = maximum(Iterators.drop(zip(s.t, s["c.l_current"]), 2)) do (t, i)
        t <= turn_ && return abs(i - min(aim * (1 - exp(-t / tau)), high))
        return abs(i - max(-aim + (high + aim) * exp(-(t - turn_) / tau), -low))
    end
    record("PE46", "current limiter in front of a coil", worst, 1e-8)
    record("PE46", "  energy balance", s.energy["c"], 1e-9)
end

@testset "cable with plugs" begin
    # Three wires with a load each, fed with 12 V. With and without inductance
    E, loads, long, rho, contact = 12.0, (5.0, 20.0, 100.0), 30.0, 0.02, 0.01
    worst = energy = 0.0
    for l in (0.0, 1e-6)
        c = circuit(
            ["rail" => VoltageSource(),
                "w" => WiredCable(wires = 3, length = long, resistance = rho,
                    inductance = l, contact_resistance = contact),
                ["r$k" => Resistor(loads[k]) for k in 1:3]...],
            ["rail.p w.a1 w.a2 w.a3", "w.b1 r1.p", "w.b2 r2.p", "w.b3 r3.p"],
            "rail.n r1.n r2.n r3.n")
        s = simulate(
            ["c" => CircuitBlock(c; outputs = ("w.current", "w.voltage"))], [], 2e-5;
            inputs = ["c.rail_voltage" => t -> E])
        for k in 1:3, j in 3:length(s.t)

            R = loads[k] + rho * long + 2contact
            i = E / R * (l == 0 ? 1 : 1 - exp(-s.t[j] * R / (l * long)))
            worst = max(worst, abs(s["c.w_current"][k, j] - i) * R / E,
                abs(s["c.w_voltage"][k, j] - (E - loads[k] * i)) / E)
        end
        energy = max(energy, s.energy["c"])
    end
    record("PE47", "cable with three wires", worst, 1e-8)
    record("PE47", "  energy balance", energy, 1e-9)
end

@testset "forms of the controlled switches, limiter and cable" begin
    forms = [VoltageControlledSwitch(hysteresis = 0.5, begins = "closed"),
        CurrentControlledSwitch(open_resistance = 1e6), CurrentLimiter(resistance = 0.0),
        WiredCable(resistance = 0.0, contact_resistance = 0.0),
        WiredCable(inductance = 1e-6, contact_resistance = 0.0, resistance = 0.0)]
    @test all(check, forms)
end
