# Amplifiers against their nodes solved by hand, below the limit and at it.

const RAILS = ["plus" => SupplyRail(voltage = 12.0), "minus" => SupplyRail(voltage = -12.0)]
"An amplifier `b` as \"cell\" with its rails, if it has terminals for them."
function amplifier(b, rest, joints, ground; stop, inputs = [], outputs = String[], kw...)
    own = "p" in EB.terminals(b)
    c = circuit(["cell" => b; own ? RAILS : []; rest],
        [own ? ["plus.v cell.p", "minus.v cell.n"] : String[]; joints], ground)
    return simulate(["c" => CircuitBlock(c; outputs)], [], stop; inputs, kw...)
end
const FEEDBACK = ["in" => VoltageSource(), "r1" => Resistor(1e3), "r2" => Resistor(1e4),
    "load" => Resistor(2e3)]
const INVERTING = ["in.p r1.p", "r1.n cell.in_n r2.p", "r2.n cell.out load.p"]
const FORMS = ("terminals", "fixed")

@testset "finite gain, at every point of a sine and at the limit" begin
    A, Ri, Ro, w = 500.0, 2e4, 100.0, 2pi * 1e3
    worst = energy = shared = 0.0
    for supply in FORMS, peak in (0.5, 3.0)

        b = OperationalAmplifier(; gain = A, bandwidth = 0.0, input_resistance = Ri,
            output_resistance = Ro, supply)
        extra = supply == "terminals" ? ["plus.current", "minus.current"] : String[]
        s = amplifier(b, FEEDBACK, INVERTING, "in.n cell.in_p load.n"; stop = 2e-3,
            maxstep = 2e-5, inputs = ["c.in_voltage" => t -> peak * sin(w * t)],
            outputs = [["load.voltage", "cell.current", "cell.input_voltage"]; extra])
        # nodes: the input in_n and the output, behind the source e with its resistance
        G = [1/1e3+1/1e4+1/Ri -1/1e4; -1/1e4 1/1e4+1/2e3+1/Ro]
        for (k, t) in enumerate(s.t[3:end])
            v = peak * sin(w * t)
            m, out = (G + [0 0; A/Ro 0]) \ [v / 1e3, 0.0]
            e = clamp(-A * m, -12, 12)
            m, out = G \ [v / 1e3, e / Ro]
            worst = max(worst, abs(s["c.load_voltage"][k + 2] - out) / 12,
                abs(s["c.cell_input_voltage"][k + 2] + m) / 12)
            supply == "terminals" || continue
            # The output current comes from one rail or goes to the other.
            i = (e - out) / Ro
            up, down = -s["c.plus_current"][k + 2], s["c.minus_current"][k + 2]
            shared = max(shared, abs(up - max(i, 0)), abs(down - max(-i, 0)))
        end
        energy = max(energy, s.energy["c"])
        clipped = maximum(abs, s["c.load_voltage"]) > 11
        @test clipped == (peak > 1)
    end
    # A diode counts as closed until it is beyond 10⁻⁹ of the largest voltage.
    record("EL01", "inverting amplifier with a finite gain, also at its limit", worst, 1e-8)
    record("EL01", "  output current that does not come from the right rail, A", shared, 1e-9)
    record("EL01", "  energy balance", energy, 1e-9)
end

@testset "finite bandwidth, and back from the limit" begin
    # A square wave. The gain stage is a capacitor, so between the edges everything is one
    # exponential. At the limit it stops, and it leaves at once when the input turns.
    A, f, Ri = 1e5, 1e6, 1e6
    a = (1 / 1e3) / (1 / 1e3 + 1 / 1e4 + 1 / Ri)             # share of the input at in_n
    c = (1 / 1e4) / (1 / 1e3 + 1 / 1e4 + 1 / Ri)             # share of the output there
    worst = energy = 0.0
    for supply in FORMS, high in (0.6, 5.0)

        ends = [4e-6, 9e-6, 11e-6, 20e-6]
        levels = [high, -high, 0.7high, -0.2high]
        b = OperationalAmplifier(; gain = A, bandwidth = f, input_resistance = Ri,
            output_resistance = 0.0, supply)
        s = amplifier(b, FEEDBACK, INVERTING, "in.n cell.in_p load.n"; stop = ends[end],
            stops = ends[1:3], inputs = ["c.in_voltage" => stairs(ends, levels)],
            outputs = ["load.voltage"])
        # dy/dt = 2π f (−(a u + c y) − y / A), and between the rails only
        rate = 2pi * f * (c + 1 / A)
        # With terminals the run begins at the lower rail, because the capacitor is empty.
        y, t0 = supply == "terminals" ? -12.0 : 0.0, 0.0
        for (t1, u) in zip(ends, levels)
            aim = -2pi * f * a * u / rate
            y = clamp(aim + (y - aim) * exp(-rate * (t1 - t0)), -12, 12)
            worst = max(worst, abs(s["c.load_voltage"][findfirst(==(t1), s.t)] - y) / 12)
            t0 = t1
        end
        energy = max(energy, s.energy["c"])
    end
    record("EL02", "amplifier with a finite bandwidth, square wave, also at its limit", worst, 1e-8)
    record("EL02", "  energy balance", energy, 1e-9)
end

@testset "an amplifier with positive feedback" begin
    # The usual oscillator: the output charges C through R, two resistors give half of the output
    # back. An ideal amplifier has the period 2 R C ln((1 + 1/2) / (1 − 1/2)).
    R, C = 1e4, 1e-8
    ideal = 2R * C * log(3)
    around = ["r" => Resistor(R), "c" => Capacitor(C, 0.1), "ra" => Resistor(1e4),
        "rb" => Resistor(1e4)]
    joints = ["cell.out r.p ra.p", "r.n c.p cell.in_n", "ra.n rb.p cell.in_p"]
    for supply in FORMS
        b = OperationalAmplifier(; gain = 1e5, bandwidth = 1e8, input_resistance = 1e12,
            output_resistance = 0.0, supply)
        s = amplifier(b, around, joints, "c.n rb.n"; stop = 6ideal, maxstep = ideal / 50,
            outputs = ["r.voltage", "ra.voltage"])
        v = s["c.ra_voltage"]
        rises = [s.t[k] for k in 2:length(v) if v[k] > 0 >= v[k - 1]]
        period = (rises[end] - rises[2]) / (length(rises) - 2)
        record("EL03", "period of an oscillator with one amplifier, supply $supply",
            abs(period / ideal - 1), 1e-3)
        record("EL03", "  energy balance", s.energy["c"], 1e-9)
    end
end

@testset "two outputs around a common voltage" begin
    # Four resistors make a gain of 4. By hand: the nodes of both inputs and both outputs.
    A, Ri, Ro, vc, u = 300.0, 5e4, 80.0, 1.5, 0.4
    b = OperationalAmplifier(; gain = A, bandwidth = 0.0, input_resistance = Ri,
        output_resistance = Ro, outputs = "two")
    s = amplifier(b,
        ["in" => VoltageSource(), "mid" => VoltageSource(), "g1" => Resistor(1e3),
            "g2" => Resistor(1e3), "f1" => Resistor(4e3), "f2" => Resistor(4e3),
            "load" => Resistor(600.0)],
        ["in.p g1.p", "g1.n cell.in_p f1.p", "f1.n cell.out_n load.n",
            "g2.n cell.in_n f2.p", "f2.n cell.out_p load.p", "mid.p cell.common"],
        "in.n g2.p mid.n"; stop = 1e-6,
        inputs = ["c.in_voltage" => t -> u, "c.mid_voltage" => t -> vc],
        outputs = ["load.voltage", "f1.voltage", "f2.voltage", "cell.current_p"])
    # unknown: in_p, in_n, out_p, out_n
    g, f, i, l, o = 1 / 1e3, 1 / 4e3, 1 / Ri, 1 / 600, 1 / Ro
    M = [g+f+i -i 0 -f; -i g+f+i -f 0; 0 -f f+l+o -l; -f 0 -l f+l+o]
    M[3, 1:2] += [-A / 2, A / 2] * o
    M[4, 1:2] += [A / 2, -A / 2] * o
    x = M \ [g * u, 0, vc * o, vc * o]
    record("EL04", "amplifier with two outputs",
        off(
            [last(s, "c.load_voltage"), last(s, "c.f1_voltage"), last(s, "c.f2_voltage"),
                1e3last(s, "c.cell_current_p")],
            [x[3] - x[4], x[1] - x[4], x[2] - x[3],
                1e3 * ((x[3] - x[4]) * l + (x[3] - x[2]) * f)]),
        1e-10)
    record("EL04", "  energy balance", s.energy["c"], 1e-9)
end

@testset "transconductance amplifier" begin
    # A constant input charges a capacitor in a straight line until the rail stops it.
    g, C, u = 2e-3, 1e-8, 0.05
    worst = energy = 0.0
    for supply in FORMS, s_ in (1, -1)

        b = TransconductanceAmplifier(; transconductance = g, output_resistance = 0.0, supply)
        due = 12 * C / (g * u)
        s = amplifier(b, ["in" => VoltageSource(), "store" => Capacitor(C)],
            ["in.p cell.in_p", "cell.out store.p"], "in.n cell.in_n store.n"; stop = 1.5due,
            stops = [due / 3], inputs = ["c.in_voltage" => t -> s_ * u],
            outputs = ["store.voltage", "cell.current"])
        v, i = s["c.store_voltage"], s["c.cell_current"]
        k = findfirst(q -> abs(q) < 1e-9, i[3:end]) + 2
        worst = max(
            worst, abs(s.t[k] / due - 1), abs(last(s, "c.store_voltage") / 12s_ - 1),
            abs(v[findfirst(==(due / 3), s.t)] / 4s_ - 1), abs(i[4] / (g * u * s_) - 1))
        energy = max(energy, s.energy["c"])
    end
    # A diode closes within 10⁻⁹ of the largest voltage, here 24 V. That puts the capacitor on the
    # rail, 2·10⁻⁹ of its 12 V away from where it was, and its energy changes by twice as much.
    record("EL05", "transconductance amplifier into a capacitor, until the rail", worst, 1e-8)
    record("EL05", "  energy balance", energy, 1e-8)
end

@testset "push-pull output" begin
    ub, B, Rb, RL = 0.65, 80.0, 25.0, 50.0
    b = PushPullOutput(base_voltage = ub, current_gain = B, base_resistance = Rb)
    worst = energy = 0.0
    for u in (-14.0, -12.7, -3.0, -0.6, 0.0, 0.6, 0.7, 5.0, 12.4, 12.9, 14.0)
        s = amplifier(b, ["in" => VoltageSource(), "load" => Resistor(RL)],
            ["in.p cell.in", "cell.out load.p"], "in.n load.n"; stop = 1e-6,
            inputs = ["c.in_voltage" => t -> u], outputs = [
                "load.voltage", "in.current", "plus.current"])
        # out = (B + 1) RL i, u − ub = Rb i + out, and no more than the rail
        free = max(abs(u) - ub, 0) * (B + 1) * RL / (Rb + (B + 1) * RL)
        out = sign(u) * min(free, 12.0)
        worst = max(worst, abs(last(s, "c.load_voltage") - out))
        base = free < 12 ? free / RL / (B + 1) : (abs(u) - ub - 12) / Rb
        worst = max(worst, abs(-last(s, "c.in_current") - sign(u) * base))
        energy = max(energy, s.energy["c"])
    end
    record("EL06", "push-pull output between dead zone and saturation, V and A", worst, 1e-9)
    record("EL06", "  energy balance", energy, 1e-9)
end
