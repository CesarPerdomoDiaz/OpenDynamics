# Thyristor with a gate, parts with light, and a resistor at a temperature, against formulas.

@testset "thyristor with a gate" begin
    # A sine and a resistor. It is fired after 2 ms and blocks when the current falls below 1 A.
    V, w, R, r, vf, hold = 325.0, 2pi * 50, 20.0, 0.05, 1.2, 1.0
    b = GateThyristor(trigger_current = 0.03, forward_voltage = vf, resistance = r,
        holding_current = hold, latching_current = 2.0)
    around = ["in" => VoltageSource(), "load" => Resistor(R), "gate" => CurrentSource()]
    joints = ["in.p load.p", "load.n cell.anode", "gate.n cell.gate"]
    run_(b, pulse, stop, stops; more = [], wires = joints, u = t -> V * sin(w * t)) = begin
        c = circuit([around; "cell" => b; more], wires, "in.n cell.cathode gate.p")
        simulate(["c" => CircuitBlock(c; outputs = ("cell.current", "cell.gates"))], [],
            stop; stops, maxstep = 1e-4,
            inputs = ["c.in_voltage" => u,
                "c.gate_current" => pulse])
    end
    fire = t -> 2e-3 <= t < 2.1e-3 ? 0.05 : 5e-3 <= t < 5.1e-3 ? 0.05 : 0.0
    s = run_(b, fire, 0.032, [2e-3, 2.1e-3, 5e-3, 5.1e-3])
    last_ = (pi - asin((hold * (R + r) + vf) / V)) / w
    worst = 0.0
    for (t, i) in zip(s.t, s["c.cell_current"])
        # at the two edges themselves both values are right
        (abs(t - 2e-3) < 1e-9 || abs(t - last_) < 1e-9) && continue
        wanted = 2e-3 < t < last_ ? (V * sin(w * t) - vf) / (R + r) : 0.0
        worst = max(worst, abs(i - wanted) * R / V)
    end
    ended = s.t[findfirst(j -> s.t[j] > 5.2e-3 && s["c.cell_current"][j] == 0, eachindex(s.t))]
    record("EL16", "thyristor in front of a resistor", worst, 1e-9)
    record("EL16", "  moment at which it blocks, s", abs(ended - last_), 1e-11)
    record("EL16", "  energy balance", s.energy["c"], 1e-9)
    # Too small a current into the gate does nothing.
    s = run_(b, t -> 0.029, 0.01, Float64[])
    @test all(iszero, s["c.cell_current"])
    # Behind a coil the current needs time to latch. The diode takes it if the pulse was too short.
    E, L, need = 100.0, 0.1, 2.0
    time_ = -L / (R + r) * log(1 - need * (R + r) / (E - vf))
    coil = ["coil" => Inductor(L), "free" => IdealDiode()]
    wires = ["in.p load.p free.cathode", "load.n coil.a", "coil.b cell.anode free.anode",
        "gate.n cell.gate"]
    for (length_, stays) in ((0.999, false), (1.001, true))
        s = run_(b, t -> t < length_ * time_ ? 0.05 : 0.0, 0.05, [length_ * time_];
            more = coil, wires, u = t -> E)
        i = last(s, "c.cell_current")
        @test stays ? isapprox(i, (E - vf) / (R + r); rtol = 1e-4) : i == 0
    end
    # Without a holding current it conducts to the end of the half wave, also with a coil.
    s = run_(GateThyristor(forward_voltage = 0.0, resistance = 0.0),
        t -> 2e-3 <= t < 2.1e-3 ?
             0.05 : 0.0,
        0.032, [2e-3, 2.1e-3]; more = ["coil" => Inductor(0.05)],
        wires = ["in.p load.p", "load.n coil.a", "coil.b cell.anode", "gate.n cell.gate"])
    Z, phi, tau = hypot(R, w * 0.05), atan(w * 0.05, R), 0.05 / R
    current(t) = V / Z * (sin(w * t - phi) - sin(w * 2e-3 - phi) * exp(-(t - 2e-3) / tau))
    low, high = 0.0101, 0.018
    for _ in 1:80
        mid = (low + high) / 2
        current(mid) > 0 ? (low = mid) : (high = mid)
    end
    worst = maximum(abs(i - (2e-3 < t < low ? current(t) : 0.0)) * Z / V
    for (t, i) in zip(s.t, s["c.cell_current"]))
    record("EL16", "thyristor in front of a coil, until its current ends", worst, 1e-8)
end

@testset "diode with light, and diode that takes it" begin
    V, R, vf, r, share = 5.0, 220.0, 1.8, 12.0, 0.4
    c = circuit(
        ["in" => VoltageSource(), "r" => Resistor(R),
            "d" => LightEmittingDiode(forward_voltage = vf, resistance = r,
                light_per_current = share)], ["in.p r.p", "r.n d.anode"], "in.n d.cathode")
    s = simulate(["c" => CircuitBlock(c; outputs = ("d.light", "d.current"))], [], 1e-3;
        maxstep = 1e-5, inputs = ["c.in_voltage" => t -> V * sin(2pi * 1e3 * t)])
    wanted = [max(V * sin(2pi * 1e3 * t) - vf, 0) / (R + r) for t in s.t]
    record("EL17", "light of a diode, W", maximum(abs, s["c.d_light"] - share * wanted), 1e-10)
    record("EL17", "  energy balance", s.energy["c"], 1e-9)
    # A photodiode with a voltage backwards, in a light that is at last too strong for the resistor
    E, RL, Rs, Rp, C, way, vf = 5.0, 1e5, 50.0, 1e7, 2e-11, 0.6, 0.5
    ends, lights = [1e-5, 2e-5, 4e-5, 6e-5], [0.0, 5e-5, 2e-4, -1.0]
    G, worst, energy, corner = 1 / Rp + 1 / (RL + Rs), 0.0, 0.0, E + vf
    for r in (0.0, 2e3)
        c = circuit(
            ["rail" => SupplyRail(voltage = E), "load" => Resistor(RL),
                "d" => Photodiode(current_per_light = way, forward_voltage = vf,
                    junction_resistance = r, shunt_resistance = Rp, series_resistance = Rs,
                    capacitance = C)],
            ["rail.v d.cathode", "d.anode load.p"], "load.n")
        s = simulate(
            ["c" => CircuitBlock(c; outputs = ("load.voltage", "d.photocurrent"))], [],
            ends[end]; stops = ends[1:3], inputs = ["c.d_light" => stairs(ends, lights)])
        # Behind the contacts. Where the diode begins or ends to conduct, another exponential
        # takes over, and without a resistance the voltage stays at this corner.
        v, t0 = E, 0.0
        for (t1, light) in zip(ends, lights)
            left, current = t1 - t0, E / Rp + way * max(light, 0)
            for _ in 1:2
                on = v > corner || v == corner && current > G * corner
                on && r == 0 && break
                g = on ? G + 1 / r : G
                aim = (current + (on ? corner / r : 0)) / g
                crosses = (aim - corner) * (v - corner) < 0
                h = crosses ? C / g * log((v - aim) / (corner - aim)) : Inf
                h < left || (v = aim + (v - aim) * exp(-left * g / C); break)
                v, left = corner, left - h
            end
            k = findfirst(==(t1), s.t)
            worst = max(worst, abs(s["c.load_voltage"][k] - v * RL / (RL + Rs)) / E)
            t0 = t1
        end
        @test (maximum(s["c.load_voltage"]) * (RL + Rs) / RL > corner + 1e-3) == (r > 0)
        energy = max(energy, s.energy["c"])
    end
    record("EL17", "photodiode with a voltage backwards, also saturated", worst, 1e-8)
    record("EL17", "  energy balance", energy, 1e-9)
end

@testset "optocoupler" begin
    E, Rc, Rd, U, ratio, low, vf, r = 5.0, 1e3, 390.0, 5.0, 0.8, 0.15, 1.1, 8.0
    dark = 1e6
    i = (U - vf) / (Rd + r)
    worst = energy = 0.0
    for tau in (4e-6, 0.0)
        c = circuit(
            ["in" => VoltageSource(), "rd" => Resistor(Rd),
                "rail" => SupplyRail(voltage = E),
                "rc" => Resistor(Rc),
                "o" => Optocoupler(transfer_ratio = ratio, forward_voltage = vf,
                    resistance = r, saturation_voltage = low, dark_resistance = dark,
                    time_constant = tau)],
            ["in.p rd.p", "rd.n o.anode", "rail.v rc.p", "rc.n o.collector"],
            "in.n o.cathode o.emitter")
        s = simulate(
            ["c" => CircuitBlock(c; outputs = ("o.voltage", "o.current"))], [], 5e-5;
            stops = [2e-5], maxstep = 2e-7,
            inputs = ["c.in_voltage" => t -> t < 2e-5 ? U : 0.0])
        for (t, v) in zip(s.t, s["c.o_voltage"])
            t in (0, 2e-5) && continue            # both sides of a jump
            base = tau == 0 ? (t < 2e-5 ? i : 0.0) :
                   t < 2e-5 ? i * (1 - exp(-t / tau)) :
                   i * (1 - exp(-2e-5 / tau)) * exp(-(t - 2e-5) / tau)
            # node of the collector: the transistor and the resistance beside it take the current
            free = (E / Rc + low / dark - ratio * base) / (1 / Rc + 1 / dark)
            worst = max(worst, abs(v - max(free, low)) / E)
        end
        @test minimum(s["c.o_voltage"]) ≈ low rtol = 1e-7
        energy = max(energy, s.energy["c"])
    end
    record("EL18", "optocoupler, into saturation and back", worst, 1e-8)
    record("EL18", "  energy balance", energy, 1e-9)
    # A voltage backwards is blocked.
    c = circuit(
        ["in" => SupplyRail(), "rd" => Resistor(Rd), "rail" => SupplyRail(voltage = -E),
            "rc" => Resistor(Rc), "o" => Optocoupler()],
        ["in.v rd.p", "rd.n o.anode", "rail.v rc.p", "rc.n o.collector"],
        "o.cathode o.emitter")
    s = simulate(["c" => CircuitBlock(c; outputs = "o.current")], [], 5e-5)
    @test maximum(abs, s["c.o_current"]) < 1e-12
end

@testset "resistor at a temperature" begin
    # The usual platinum resistor: 100 Ω at 0 °C and 138.51 Ω at 100 °C. The coefficients and this
    # value are those of the standard for such sensors, IEC 60751, cited from memory.
    b = TemperatureResistor(resistance = 100.0, linear_coefficient = 3.9083e-3,
        quadratic_coefficient = -5.775e-7, nominal_temperature = 273.15, temperature = 373.15)
    c = circuit(["in" => CurrentSource(), "r" => b], ["in.n r.p"], "in.p r.n")
    s = simulate(["c" => CircuitBlock(c; outputs = "r.voltage")], [], 1e-3;
        inputs = ["c.in_current" => t -> 1.0])
    record("EL19", "platinum resistor at 100 °C, Ω", abs(last(s, "c.r_voltage") - 138.51), 5e-3)
end

@testset "timer, light and gate together" begin
    # The timer drives an optocoupler. On the other side, with a supply of its own, a gate turns
    # the signal round. Both sides have the same period.
    V, Ra, Rb, C, Rd = 12.0, 1e4, 2.2e4, 1e-8, 10.0
    c = circuit(
        ["t" => ThresholdTimer(delay = 0.0, discharge_resistance = Rd),
            "rail" => SupplyRail(voltage = V), "a" => Resistor(Ra), "b" => Resistor(Rb),
            "c" => Capacitor(C), "e" => OpenEnd(), "rd" => Resistor(1e3),
            "o" => Optocoupler(), "other" => SupplyRail(voltage = 3.3),
            "rc" => Resistor(4.7e3),
            "g" => LogicGate(operation = "NOT", inputs = 1, high_level = 0.7,
                low_level = 0.3), "load" => Resistor(1e3)],
        ["rail.v t.p t.reset a.p", "a.n b.p t.discharge",
            "b.n c.p t.trigger t.threshold",
            "t.control e.a", "t.out rd.p", "rd.n o.anode", "other.v rc.p g.p",
            "rc.n o.collector g.in1", "g.out load.p"],
        "t.n c.n o.cathode o.emitter g.n load.n")
    s = simulate(["c" => CircuitBlock(c; outputs = ("t.gates", "g.gates"))], [], 3e-3)
    period = sum(high_and_low(V, 2V / 3, Ra, Rb, C, Rd, 0.0))
    worst = maximum(("t", "g")) do q
        rises, _ = edges_of(s, "c.$(q)_gates", 1)
        @test length(rises) >= 5
        abs((rises[end] - rises[3]) / (length(rises) - 3) / period - 1)
    end
    record("EL21", "timer, optocoupler and gate, period on both sides", worst, 1e-8)
    record("EL21", "  energy balance", s.energy["c"], 1e-9)
end

@testset "forms and refusals of timers and devices" begin
    forms = [ThresholdTimer(delay = 0.0), Crystal(parallel_capacitance = 0.0),
        VoltageControlledOscillator(shape = "square"),
        VoltageControlledOscillator(shape = "triangle", highest_frequency = 1e4),
        AnalogMultiplier(supply = "fixed"),
        AnalogMultiplier(bandwidth = 0.0, output_resistance = 0.0),
        GateThyristor(holding_current = 0.05, latching_current = 0.1),
        GateThyristor(holding_current = 0.05, latching_current = 0.05,
            snubber_capacitance = 1e-7),
        LightEmittingDiode(resistance = 0.0),
        Photodiode(
            series_resistance = 0.0, junction_resistance = 0.0),
        Photodiode(capacitance = 1e-11),
        Optocoupler(time_constant = 0.0, saturation_voltage = 0.0, resistance = 0.0)]
    @test all(check, forms)
    @test_throws "below" GateThyristor(holding_current = 0.2, latching_current = 0.1)
    @test_throws "above 0" GateThyristor(latching_current = 0.1)
    @test_throws "between" VoltageControlledOscillator(center_frequency = 2e5)
    @test_throws "would not be above 0" TemperatureResistor(
        linear_coefficient = -0.1, temperature = 320.0)
end
