# Converters without pulses.

@testset "averaged converter" begin
    # With constant references everything is linear: a capacitor behind a resistor and three coils
    # that are joined in a star.
    V, Rs, C, L, R, Rl, v0 = 400.0, 0.5, 2e-3, 1.5e-3, 0.05, 3.0, 100.0
    reference, stop = [0.6, -0.9, 1.7], 5e-3           # the last one is beyond its rail
    share = (1 .+ clamp.(reference, -1, 1)) / 2
    c = circuit(
        ["supply" => VoltageSource(), "wire" => Resistor(Rs),
            "bridge" => AverageBridge(inductance = L, resistance = R,
                supply_capacitance = C, start_supply_voltage = v0),
            "load" => ThreePhaseLoad(resistance = [Rl], inductance = [0.0])],
        ["supply.p wire.p", "wire.n bridge.p", "bridge.abc load.abc"], "supply.n bridge.n")
    s = simulate(
        ["c" => CircuitBlock(c; outputs = (
            "bridge.current", "bridge.supply_voltage", "wire.current"))],
        [], stop;
        inputs = ["c.supply_voltage" => t -> V, "c.bridge_reference" => t -> reference])
    # x: currents out of the legs, voltage of the capacitor
    star = share .- sum(share) / 3
    A = [-(R + Rl) / L*Matrix(1.0I, 3, 3) star/L; -share'/C -1/(Rs * C)]
    x = after(A, [zeros(3); V / (Rs * C)], [zeros(3); v0], stop)
    record("TP23", "averaged converter against a matrix exponential",
        max(off(last(s, "c.bridge_current"), x[1:3]),
            abs(last(s, "c.bridge_supply_voltage") / x[4] - 1),
            abs(last(s, "c.wire_current") / ((V - x[4]) / Rs) - 1)), 1e-8)
    record("TP23", "  energy balance", s.energy["c"], 1e-9)

    # Against pulses: a grid is fed through coils, and what remains is the ripple.
    w, E, Vdc = 2pi * 50, 200.0, 600.0
    wave(t) = [0.72cos(w * t + 0.1 - (k - 1) * 2pi / 3) for k in 1:3]
    function grid(bridge, coil)
        circuit(
            ["supply" => VoltageSource(), "bridge" => bridge,
                "coil" => ThreePhaseRLC(resistance = [0.5], inductance = [coil]),
                "grid" => ThreePhaseVoltageSource(0.0, 0.0), "open" => OpenEnd()],
            ["supply.p bridge.p", "grid.n open.a",
                "bridge.abc coil.abc1", "coil.abc2 grid.abc"], "supply.n bridge.n")
    end
    both = (outputs = "bridge.current",)
    given = ["$c.$q" => f for c in ("a", "b")
             for (q, f) in (
        "supply_voltage" => (t -> Vdc), "grid_voltage" => waves(phases(E, 0, 0), w))]
    s = simulate(
        ["m" => BridgeModulator(frequency = 20e3, sampling = "natural"),
            "a" => CircuitBlock(grid(ThreePhaseBridge(), 4e-3); both...),
            "b" => CircuitBlock(
                grid(AverageBridge(inductance = 1e-3, supply_capacitance = 0.0), 3e-3); both...)],
        ["m.gates" => "a.bridge_gates"], 0.008;
        inputs = [given; "m.reference" => wave; "b.bridge_reference" => wave])
    # a coil moves by at most Vdc/L times a quarter of a period of the pulses
    ripple = maximum(abs, s["a.bridge_current"] + s["b.bridge_current"])      # one counts into the bridge, the other out of it
    @test maximum(abs, s["b.bridge_current"]) > 20
    record("TP23", "distance from a bridge with pulses, of the largest ripple",
        ripple / (Vdc / 4e-3 / 20e3 / 4), 1.0)
end

@testset "averaged rectifier" begin
    V, f, Lc, r, vf, R, L = 325.0, 50.0, 1e-3, 0.02, 0.9, 12.0, 5e-3
    w, top = 2pi * f, 3sqrt(3) / pi * 325.0
    function settled(valves, firing)
        c = circuit(
            ["grid" => ThreePhaseVoltageSource(0.0, 0.0),
                "bridge" => AverageRectifier(valves, Lc, f, r, vf, L, 0.0), "load" =>
                    Resistor(R)],
            ["grid.abc bridge.abc", "bridge.p load.p"], "grid.n bridge.n load.n")
        inputs = Any["c.grid_voltage" => waves(phases(V, 0, 0), w)]
        valves == "thyristors" && push!(inputs, "c.bridge_firing" => t -> firing)
        s = simulate(
            ["c" => CircuitBlock(c; outputs = (
                "bridge.voltage", "bridge.current", "bridge.power_factor"))],
            [], 0.02; inputs)
        i = (top * cos(firing) - 2vf) / (R + 2r + 6f * Lc)
        lag = acos(cos(firing) - 6f * Lc * i / top)
        abc = real.(phases(2sqrt(3) / pi * i * cis(-lag), 0, 0) * cis(w * 0.02))
        return max(abs(last(s, "c.bridge_voltage") / (R * i) - 1),
            off(last(s, "c.bridge_current"), abc),
            abs(last(s, "c.bridge_power_factor") / cos(lag) - 1)),
        s.energy["c"]
    end
    found = settled.(["diodes", "thyristors", "thyristors"], [0.0, 0.4, 1.2])
    record("TP24", "averaged rectifier: voltage, currents, power factor", maximum(first, found), 1e-7)
    record("TP24", "  energy balance", maximum(last, found), 1e-9)

    # The same bridge valve by valve: mean values, and the fundamental of the current. The formula
    # of the averages for the size of the current takes no notice of the rounded corners.
    I0, firing = 15.0, 0.4
    c = circuit(
        ["grid" => ThreePhaseVoltageSource(0.0, Lc), "bridge" => ThyristorBridge(),
            "load" => CurrentSource(true), "free" => IdealDiode(), "open" => OpenEnd()],
        ["grid.abc bridge.abc", "grid.n open.a",
            "bridge.p load.p free.cathode", "bridge.n load.n free.anode"],
        "free.anode")
    s = simulate(
        [
            "c" =>
                CircuitBlock(c; outputs = ("bridge.voltage", "bridge.current"), largest_step = 2e-4),
            "p" => ThyristorPulses(), "mean" => MovingAverage(frequency = f),
            "q" => SequenceMeasurement(frequency = f)],
        ["p.gates" => "c.bridge_gates", "c.bridge_voltage" => "mean.signal",
            "c.bridge_current" => "q.phases"], 0.045;
        inputs = [
            "c.grid_voltage" => waves(phases(V, 0, 0), w), "c.load_current" => t -> I0,
            "p.angle" => t -> w * t, "p.firing" => t -> firing])
    averages = AverageRectifier("thyristors", Lc, f, 0.0, 0.0, 0.0, 0.0)
    c = circuit(
        ["grid" => ThreePhaseVoltageSource(0.0, 0.0), "bridge" => averages,
            "coil" => Inductor(1.0, I0), "load" => Resistor(1e-6)],
        ["grid.abc bridge.abc", "bridge.p coil.a", "coil.b load.p"], "grid.n bridge.n load.n")
    y = simulate(
        ["c" => CircuitBlock(c; outputs = ("bridge.voltage", "bridge.current"))], [], 1e-9;
        inputs = [
            "c.grid_voltage" => waves(phases(V, 0, 0), w), "c.bridge_firing" => t -> firing])
    vector = sequences(complex.(last(y, "c.bridge_current")))[1] * 2
    measured = last(s, "q.amplitude")[1] * cis(last(s, "q.phase")[1])
    record("TP24", "mean voltage of the averages and of a bridge with valves",
        abs(last(y, "c.bridge_voltage") / last(s, "mean.mean") - 1), 1e-6)
    println("      fundamental: averages ", round(abs(vector); digits = 4), " A at ",
        round(angle(vector); digits = 4), ", valves ", round(abs(measured); digits = 4), " A at ",
        round(angle(measured); digits = 4))
    record(
        "TP24", "  fundamental of the currents, in size and angle", abs(vector /
                                                                        measured - 1), 0.01)
end
