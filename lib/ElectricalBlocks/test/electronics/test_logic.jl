# Logic against truth tables, and its moments against formulas.

"The times at which element k of a port rises above one half, and at which it falls."
function edges_of(s, name, k)
    v = s[name] isa Vector ? s[name] : s[name][k, :]
    ks = [q for q in 2:length(v) if (v[q] > 0.5) != (v[q - 1] > 0.5) && s.t[q] > 1e-15]
    return [s.t[q] for q in ks if v[q] > 0.5], [s.t[q] for q in ks if v[q] < 0.5]
end
const TRUTH = Dict("AND" => all, "NAND" => !all, "OR" => any, "NOR" => !any,
    "XOR" => (b -> isodd(count(b))), "XNOR" => (b -> iseven(count(b))),
    "NOT" => (b -> !b[1]), "buffer" => (b -> b[1]))

@testset "truth tables of the gates" begin
    V, Ro, RL = 5.0, 200.0, 1e3
    wrong = 0
    worst = 0.0
    for (operation, truth) in TRUTH, n in (operation in ("NOT", "buffer") ? (1,) : (2, 3))

        b = LogicGate(;
            operation, inputs = n, output_resistance = Ro, input_capacitance = 0.0,
            input_resistance = 1e6, delay = 1e-9)
        c = circuit(
            [["in$k" => VoltageSource() for k in 1:n]; "gate" => b;
             "rail" => SupplyRail(voltage = V); "load" => Resistor(RL)],
            [["in$k.p gate.in$k" for k in 1:n]; "rail.v gate.p"; "gate.out load.p"],
            join(["in$k.n" for k in 1:n], " ") * " gate.n load.n")
        block = CircuitBlock(c; outputs = ("load.voltage", "gate.gates"))
        for word in 0:(2 ^ n - 1)
            bits = [isodd(word >> (k - 1)) for k in 1:n]
            # first the opposite, so that every output has to come from a change
            s = simulate(["c" => block], [], 1e-7; stops = [5e-8],
                inputs = ["c.in$(k)_voltage" => t -> (t < 5e-8) ⊻ bits[k] ? 0.8V : 0.1V
                          for k in 1:n])
            out = truth(bits) ? V * RL / (RL + Ro) : 0.0
            worst = max(worst, abs(last(s, "c.load_voltage") - out))
            wrong += last(s, "c.gate_gates") != [truth(bits), !truth(bits)]
        end
    end
    record("EL07", "wrong lines in the truth tables of 14 gates", wrong, 0)
    record("EL07", "  voltage of the output with a load, V", worst, 1e-12)
end

@testset "delay, thresholds and short pulses" begin
    V, R, C, d = 3.3, 1e3, 2e-11, 3e-8
    tau = R * C
    # The input rises behind a resistor, falls again, and then comes a pulse shorter than the delay.
    on, off_, pulse = 1e-8, 2e-7, (4e-7, 4e-7 + 3e-8)
    worst = 0.0
    for (high, low) in ((0.5, 0.5), (0.7, 0.2)), edges in (false, true)

        b = LogicGate(operation = "buffer", inputs = 1, high_level = high, low_level = low,
            delay = d, input_capacitance = C)
        c = circuit(
            ["in" => VoltageSource(), "wire" => Resistor(R), "gate" => b,
                "rail" => SupplyRail(voltage = V), "end" => OpenEnd()],
            ["in.p wire.p", "wire.n gate.in1", "rail.v gate.p", "gate.out end.a"], "in.n gate.n")
        s = simulate(
            ["c" => CircuitBlock(c; outputs = ("gate.gates", "gate.inputs"))], [], 6e-7;
            edges, stops = [on, off_, pulse...],
            inputs = ["c.in_voltage" =>
                t -> on <= t < off_ || pulse[1] <= t < pulse[2] ? V : 0.0])
        rises, falls = edges_of(s, "c.gate_gates", 1)
        top = 1 - exp(-(off_ - on) / tau)
        # the pulse ends at the input when the voltage has fallen again, so it may be longer inside
        wanted = [on - tau * log(1 - high) + d], [off_ + tau * log(top / low) + d]
        left = top * exp(-(pulse[1] - off_) / tau)              # of the first pulse
        peak = 1 - (1 - left) * exp(-(pulse[2] - pulse[1]) / tau)
        t1 = pulse[1] + tau * log((1 - left) / (1 - high))
        t2 = pulse[2] + tau * log(peak / low)
        t2 - t1 >= d && (push!(wanted[1], t1 + d); push!(wanted[2], t2 + d))
        @test length.((rises, falls)) == length.(wanted)
        worst = max(worst, maximum(abs, rises - wanted[1]), maximum(abs, falls - wanted[2]))
        @test (t2 - t1 >= d) == (low == 0.2)
    end
    record("EL08", "edges of a gate behind a resistor, s", worst, 1e-15)
end

@testset "oscillators made of gates" begin
    # Three inverting gates in a ring: each waits until the capacitor of its input has passed the
    # middle of the supply, then for its delay. A period is six times that. The first gate has a
    # second input that lets the ring begin. Without it, all three would change at the same time.
    V, Ro, C, d = 5.0, 100.0, 1e-11, 2e-8
    c = circuit(
        [["g$k" => LogicGate(operation = k == 1 ? "NAND" : "NOT", inputs = k == 1 ? 2 : 1,
              output_resistance = Ro, input_capacitance = C, delay = d) for k in 1:3];
         "rail" => SupplyRail(voltage = V); "begin" => VoltageSource();
         "wire" => Resistor(10.0)],
        ["rail.v g1.p g2.p g3.p", "g1.out g2.in1", "g2.out g3.in1", "g3.out g1.in1",
            "begin.p wire.p", "wire.n g1.in2"], "g1.n g2.n g3.n begin.n")
    s = simulate(
        ["c" => CircuitBlock(c; outputs = "g1.gates"),
            "begin" =>
                ProgrammedSignal(times = [0.0, 1e-7], values = [0.0, V], shape = "steps")],
        ["begin.value" => "c.begin_voltage"], 1.6e-6)
    rises, _ = edges_of(s, "c.g1_gates", 1)
    record("EL09", "period of three inverters in a ring",
        abs((rises[end] - rises[3]) / (length(rises) - 3) / (6 * (d + Ro * C * log(2))) -
            1), 1e-9)
    record("EL09", "  energy balance", s.energy["c"], 1e-9)
    # One Schmitt trigger with a resistor and a capacitor
    R, C, high, low = 1e4, 1e-9, 0.64, 0.31
    c = circuit(
        [
            "g" => LogicGate(
                operation = "NOT", inputs = 1, high_level = high, low_level = low,
                output_resistance = Ro, input_capacitance = C, delay = 0.0),
            "r" => Resistor(R), "rail" => SupplyRail(voltage = V)],
        ["rail.v g.p", "g.out r.p", "r.n g.in1"], "g.n")
    s = simulate(["c" => CircuitBlock(c; outputs = ("g.gates", "g.inputs"))], [], 2e-4)
    rises, falls = edges_of(s, "c.g_gates", 1)
    period = (R + Ro) * C * (log((1 - low) / (1 - high)) + log(high / low))
    record("EL09", "period of a Schmitt trigger with a resistor and a capacitor",
        abs((rises[end] - rises[2]) / (length(rises) - 2) / period - 1), 1e-9)
    record("EL09", "  part of the period in which it is high",
        abs((falls[2] - rises[1]) / ((R + Ro) * C * log((1 - low) / (1 - high))) - 1), 1e-9)
end

"Two inputs that follow words of zeros and ones, one word after the other."
function remembered(kind, words, step)
    b = LogicMemory(kind = kind, delay = 1e-9, input_capacitance = 0.0, input_resistance = 1e6)
    names = EB.terminals(b)[1:2]
    c = circuit(
        ["one" => VoltageSource(), "two" => VoltageSource(), "m" => b,
            "rail" => SupplyRail(), "e1" => OpenEnd(), "e2" => OpenEnd()],
        ["one.p m.$(names[1])", "two.p m.$(names[2])",
            "rail.v m.p", "m.q e1.a", "m.q_not e2.a"],
        "one.n two.n m.n")
    ends = step * eachindex(words)
    s = simulate(
        ["c" => CircuitBlock(c; outputs = "m.gates")], [], ends[end]; stops = ends,
        inputs = ["c.one_voltage" => stairs(ends, [5.0 * w[1] for w in words]),
            "c.two_voltage" => stairs(ends, [5.0 * w[2] for w in words])])
    g = s["c.m_gates"]
    return [(k = searchsortedlast(s.t, prevfloat(t)); (Int(g[1, k]), Int(g[3, k])))
            for t in ends]
end

@testset "latches and flip-flop" begin
    off_, set, both = (0, 1), (1, 0), (0, 0)
    @test remembered("SR latch",
        [(0, 0), (1, 0), (0, 0), (0, 1), (0, 0), (1, 1), (1, 0), (1, 1), (0, 0)], 1e-8) ==
          [off_, set, set, off_, off_, both, set, both, off_]
    @test remembered("D latch", [(1, 0), (1, 1), (0, 1), (1, 1), (1, 0), (0, 0), (0, 1)], 1e-8) ==
          [off_, set, off_, set, set, set, off_]
    # the last step changes both at once: the clock takes what was there before
    @test remembered("D flip-flop",
        [(1, 0), (1, 1), (0, 1), (0, 0), (0, 1), (1, 1), (1, 0), (0, 1), (0, 0), (1, 1)], 1e-8) ==
          [off_, set, set, set, off_, off_, off_, set, set, off_]
    # Two flip-flops that feed their opposite back divide the clock by four.
    f = 1e7
    c = circuit(
        ["clock" => VoltageSource(), "wire" => Resistor(10.0),
            "a" => LogicMemory(), "b" => LogicMemory(),
            "rail" => SupplyRail(), "e1" => OpenEnd(), "e2" => OpenEnd()],
        ["clock.p wire.p", "wire.n a.clock",
            "a.q_not a.d b.clock", "b.q_not b.d", "rail.v a.p b.p",
            "a.q e1.a", "b.q e2.a"], "clock.n a.n b.n")
    s = simulate(
        ["c" => CircuitBlock(c; outputs = ("a.gates", "b.gates")),
            "clock" => ProgrammedSignal(times = [0.0, 0.5 / f], values = [0.0, 5.0],
                shape = "steps", period = 1 / f)], ["clock.value" => "c.clock_voltage"], 2.05e-6)
    counts = [length(edges_of(s, "c.$(q)_gates", 1)[1]) for q in ("a", "b")]
    rises = edges_of(s, "c.b_gates", 1)[1]
    # the second one also counts the moment at which q_not of the first goes up at the start
    @test counts == [10, 6]
    record(
        "EL10", "period behind two flip-flops, of the clock", abs(maximum(diff(rises)) *
                                                                  f - 4), 1e-9)
    record("EL10", "  energy balance", s.energy["c"], 1e-9)
end

@testset "comparator" begin
    # A sine between two thresholds 1.2 ± 0.4 V, then the delay
    w, peak, mid, h, d = 2pi * 1e4, 3.0, 1.2, 0.8, 2e-6
    worst = 0.0
    for output in ("push-pull", "open collector")
        b = Comparator(; threshold = mid, hysteresis = h, delay = d, output)
        c = circuit(
            ["in" => VoltageSource(), "k" => b, "rail" => SupplyRail(voltage = 12.0),
                "pull" => Resistor(1e3)],
            ["in.p k.in_p", "rail.v k.p pull.p", "pull.n k.out"], "in.n k.in_n k.n")
        s = simulate(
            ["c" => CircuitBlock(c; outputs = ("k.gates", "pull.voltage"))], [], 3.4e-4;
            maxstep = 2e-6, inputs = ["c.in_voltage" => t -> peak * sin(w * t)])
        rises, falls = edges_of(s, "c.k_gates", 1)
        up(n) = (2pi * n + asin((mid + h / 2) / peak)) / w + d
        down(n) = (2pi * n + pi - asin((mid - h / 2) / peak)) / w + d
        @test length(rises) == 4 && length(falls) == 3
        worst = max(worst, maximum(abs, rises - up.(0:3)), maximum(abs, falls - down.(0:2)))
        # low: the resistor feeds 50 Ω. High: nothing flows, or both ends are at the rail.
        v = s["c.pull_voltage"]
        at_(t) = v[searchsortedlast(s.t, t)]
        @test at_(up(1) + 1e-6) ≈ 0 atol = 1e-9
        @test at_(down(1) + 1e-6) ≈ 12 * 1000 / 1050
    end
    record("EL11", "moments of a comparator with two thresholds, s", worst, 1e-12)
end

@testset "forms and refusals of the electronics" begin
    forms = [LogicGate(operation = "XOR", inputs = 8), LogicGate(input_capacitance = 0.0),
        LogicGate(operation = "NOT", inputs = 1, high_level = 0.7, low_level = 0.3),
        LogicMemory(kind = "SR latch"), LogicMemory(kind = "D latch", input_resistance = 1e5),
        Comparator(output = "open collector"), PushPullOutput(base_resistance = 0.0),
        OperationalAmplifier(supply = "fixed"), OperationalAmplifier(bandwidth = 0.0),
        OperationalAmplifier(outputs = "two", output_resistance = 0.0),
        OperationalAmplifier(outputs = "two", supply = "fixed"),
        TransconductanceAmplifier(supply = "fixed", output_resistance = 0.0)]
    @test all(check, forms)
    @test_throws "one input" LogicGate(operation = "NOT")
    @test_throws "above" LogicGate(high_level = 0.2)
end
