# Several blocks at work together. The three runs are worked out side by side, and each returns
# what it measured: (test, what, value, limit).
const PHASE = ("a", "b", "c")

function fault_behind_a_line()
    list = []
    note(q...) = push!(list, q)
    # Grid, transformer Dyn11, breaker, line and load. Phases b and c touch earth at the end of the
    # line. The breaker opens, the fault goes out, the breaker closes again.
    w, V1, V2 = 2pi * 50, 1000.0, 400.0
    Rs, Ls, R1, L1, R2, L2, Lm = 0.05, 3e-4, 0.6, 4e-3, 0.1, 1e-4, 4.0
    l, r1, l1, r0, l0, c1, c0 = 2e3, 2e-4, 1e-6, 5e-4, 3e-6, 4e-9, 2.5e-9
    Rload, Rf, Re = [4.0, 6.0, 9.0], 0.3, 0.2
    # Dyn11 and a line of one section, by hand. x: windings of side 1, currents into side 2,
    # voltages at the near end, currents of the line, voltages at the far end.
    D, one_ = [1.0 -1 0; 0 1 -1; -1 0 1], Matrix(1.0I, 3, 3)
    n = V2 / sqrt(3) / V1
    mutual(p, q) = p * one_ + (q - p) / 3 * ones(3, 3)          # from positive and zero sequence
    C, Lline, Rline = l / 2 * mutual(c1, c0), l * mutual(l1, l0), l * mutual(r1, r0)
    O = zeros(3, 3)
    E = [(L1 + Lm)*one_+Ls * D * D' n*Lm*one_ O O O; n*Lm*one_ (L2 + n^2 * Lm)*one_ O O O
         O O C O O; O O O Lline O; O O O O C]
    function fault_matrix(on)
        P = one_[:, on]
        return P * ((Rf * I + Re * ones(count(on), count(on))) \ P')
    end
    A(on) = [-(R1 * one_ + Rs * D * D') O O O O; O -R2*one_ one_ O O; O -one_ O -one_ O
             O O one_ -Rline -one_; O O O one_ -Diagonal(1 ./ Rload)-fault_matrix(on)]
    ways(closed) = Matrix(1.0I, 15, 15)[:, [fill(true, 3); closed; fill(true, 9)]]
    amplitudes = phases(V1 * sqrt(2 / 3), 0, 0)
    m = ByHand(
        E, A, [D; zeros(12, 3)], ways, x -> -x[4:6], (x, on) -> fault_matrix(on) * x[13:15],
        amplitudes, w)
    on, no, bc = fill(true, 3), fill(false, 3), [false, true, true]
    t1, t2, t3, t4, stop = 0.0213, 0.0408, 0.0553, 0.0621, 0.08
    seen, opened = run_by_hand(m,
        [(0.0, on, no), (t1, on, bc), (t2, no, bc), (t3, no, no), (t4, on, no)], stop)

    c = circuit(
        ["grid" => ThreePhaseVoltageSource(Rs, Ls),
            "transformer" => ThreePhaseTransformer(connection1 = "delta",
                connection2 = "star with neutral", clock = 11, voltage1 = V1, voltage2 = V2,
                resistance1 = R1, leakage1 = L1, resistance2 = R2, leakage2 = L2,
                magnetising_inductance = Lm, core_resistance = 0.0),
            "breaker" => ThreePhaseBreaker(),
            "line" =>
                ThreePhaseLine(length = l, sections = 1, resistance = r1, inductance = l1,
                    zero_resistance = r0, zero_inductance = l0, capacitance = c1,
                    zero_capacitance = c0),
            "fault" =>
                ThreePhaseFault(phases = "bc", resistance = Rf, earth_resistance = Re),
            "load" => ThreePhaseLoad(connection = "star with neutral", resistance = Rload,
                inductance = [0.0])],
        ["grid.abc transformer.abc1",
            "transformer.abc2 breaker.abc1", "breaker.abc2 line.abc1",
            "line.abc2 fault.abc load.abc"], "grid.n transformer.n2 line.n fault.n load.n")
    s = simulate(
        ["c" => CircuitBlock(c;
            outputs = ("breaker.current", "line.voltage2",
                "fault.current", "transformer.current1"),
            largest_step = 2e-4)], [], stop; stops = [t1, t2, t3, t4],
        inputs = ["c.grid_voltage" => waves(amplitudes, w),
            "c.breaker_gate" => t -> Float64(!(t2 <= t < t4)),
            "c.fault_gate" => t -> Float64(t1 <= t < t3)])
    worst, late = zeros(3), 0.0
    for (x, t) in zip(seen[2:end], (t1, t2, t3, t4, stop))
        found = (before(s, "c.breaker_current", t), before(s, "c.line_voltage2", t),
            before(s, "c.transformer_current1", t))
        for (k, (y, z)) in enumerate(zip(found, (-x[4:6], x[13:15], D' * x[1:3])))
            name = ("c.breaker_current", "c.line_voltage2", "c.transformer_current1")[k]
            worst[k] = max(worst[k], maximum(abs, y - z) / maximum(abs, s[name]))
        end
    end
    println("      opened: ",
        join(("$what $(PHASE[j]) at $(round(t; digits = 5)) s" for (what, j, t) in opened), ", "))
    note("TP12", "openings that are missing or too many",
        abs(count(q -> q[1] == :pole, opened) - 3) +
        abs(count(q -> q[1] == :fault, opened) - 2), 0)
    for (what, j, t) in opened
        name = what == :pole ? "c.breaker_current" : "c.fault_current"
        late = max(late, abs(ending(s, name, j, what == :pole ? t4 : stop) - t))
    end
    note("TP12", "fault, breaker, transformer and line against matrix exponentials", maximum(worst), 1e-7)
    note("TP12", "  times at which poles and fault open, s", late, 1e-8)
    note("TP12", "  energy balance", s.energy["c"], 1e-9)
    return list
end

function machine_on_an_uneven_network()
    list = []
    note(q...) = push!(list, q)
    # The machine is a block with voltages as inputs and currents as outputs. At a fixed speed each
    # sequence sees its equivalent circuit, with the slip s or 2 - s. The transformer has a small
    # magnetising inductance, so that what the start leaves behind has faded away at the end.
    f, p, slip = 50.0, 2, 0.05
    w, beside = 2pi * f, 60.0
    R, Rr, l, lr, Lm = 0.8, 5.0, 4e-3, 6e-3, 0.06
    machine = InductionMachine(
        resistance = R, rotor_resistance = Rr, leakage_inductance = l,
        rotor_leakage_inductance = lr, magnetising_inductance = Lm, pole_pairs = p)
    t = ThreePhaseTransformer(
        connection1 = "star with neutral", connection2 = "delta", clock = 1,
        voltage1 = 800.0, voltage2 = 400.0, resistance1 = 2.0, leakage1 = 4e-3,
        resistance2 = 0.3, leakage2 = 3e-3, magnetising_inductance = 0.02, core_resistance = 0.0)
    c = circuit(
        ["grid" => ThreePhaseVoltageSource(0.5, 2e-3),
            "t" => t, "meter" => ThreePhaseMeter(),
            "machine" => ThreePhaseCurrentSource(beside)],
        ["grid.abc t.abc1", "t.abc2 meter.abc1", "meter.abc2 machine.abc"],
        "grid.n t.n1 meter.n machine.n")
    E = 6.5 * UNEVEN
    stop = 0.65
    s = simulate(
        [
            "c" => CircuitBlock(c; outputs = ("meter.current", "meter.voltage")), "m" =>
                machine],
        ["m.current" => "c.machine_current", "c.meter_voltage" => "m.voltage"], stop;
        inputs = ["c.grid_voltage" => waves(E, w), "m.angle" => t -> 0.0,
            "m.speed" => t -> (1 - slip) * w / p])
    side_by_side(x, y) = x * y / (x + y)
    Z(s) = side_by_side(beside,
        R + im * w * l + side_by_side(im * w * Lm, Rr / s + im * w * lr))
    # the star of the machine is open, so in the zero sequence only the resistors are left
    i = map((1, -1), sequences(E)[1:2], (Z(slip), Z(2 - slip))) do sign_, e, z
        n = 2cispi(sign_ / 6)
        first_, second = 2.5 + im * w * 6e-3, (0.3 + im * w * 3e-3) / 3
        u = e / first_ / (1 / first_ + 1 / (im * w * 0.02) + 1 / (4 * (second + z)))
        u / n / (second + z)
    end
    wanted = real.(phases(i[1], i[2], 0) * cis(w * stop))
    note("TP13", "machine behind a transformer, both sequences",
        maximum(abs, last(s, "c.meter_current") - wanted) /
        maximum(abs, phases(i[1], i[2], 0)), 1e-7)
    note("TP13", "  energy balance", max(s.energy["c"], s.energy["m"]), 1e-9)
    return list
end

function rectifier_with_overlap()
    list = []
    note(q...) = push!(list, q)
    # A constant current I behind coils L: the mean voltage is 3√3/π V - 3 w L I/π, and without
    # resistance the grid gives what the load takes.
    V, f, L, I0 = 325.0, 50.0, 2e-3, 20.0
    w = 2pi * f
    c = circuit(
        ["grid" => ThreePhaseVoltageSource(0.0, 0.0), "meter" => ThreePhaseMeter(),
            "coils" => ThreePhaseRLC(resistance = [0.0], inductance = [L]),
            ["$side$p" => IdealDiode() for side in ("up_", "down_") for p in PHASE]...,
            "load" => CurrentSource(true),
            "heater" =>
                ThreePhaseLoad(connection = "star with neutral", resistance = [50.0],
                    inductance = [0.0])],
        ["grid.abc meter.abc1 heater.abc", "meter.abc2 coils.abc1",
            ["coils.$(p)2 up_$p.anode down_$p.cathode" for p in PHASE]...,
            "up_a.cathode up_b.cathode up_c.cathode load.p",
            "grid.n meter.n heater.n"],
        "down_a.anode down_b.anode down_c.anode load.n")
    s = simulate(
        [
            "c" => CircuitBlock(
                c; outputs = ("load.voltage", "meter.voltage", "meter.current"),
                largest_step = 1e-4),
            "mean" => MovingAverage(frequency = f), "power" =>
                PowerMeasurement(frequency = f)],
        ["c.load_voltage" => "mean.signal", "c.meter_voltage" => "power.voltage",
            "c.meter_current" => "power.current"], 0.05;
        inputs = [
            "c.grid_voltage" => waves(phases(V, 0, 0), w), "c.load_current" => t -> I0])
    mean_ = 3sqrt(3) / pi * V - 3w * L * I0 / pi
    note(
        "TP14", "rectifier: mean voltage with overlap", abs(last(s, "mean.mean") /
                                                            mean_ - 1), 1e-7)
    note(
        "TP14", "  power through the meter", abs(last(s, "power.active") / (mean_ * I0) -
                                                 1), 1e-7)
    # The heater is there for this. Without any loss, the balance would be measured against the little
    # that goes in and out of the coils and not against what passes through.
    note("TP14", "  energy balance", s.energy["c"], 1e-9)
    return list
end

@testset "networks at work" begin
    cases = [
        (fault_behind_a_line,), (machine_on_an_uneven_network,), (rectifier_with_overlap,)]
    for list in together(f -> f(), cases), q in list

        record(q...)
    end
end
