# Bridges and rectifiers, valve by valve.

"One of several values."
struct Pick <: SignalBlock
    count::Int
    which::Int
end
about(::Type{<:Pick}) = TEXTS
inports(b::Pick) = [Port("all"; size = (b.count,))]
outports(::Pick) = [Port("one")]
outputs!(y, b::Pick, x, z, u, t) = (y[1][] = u[1][b.which]; nothing)

"Two signals as one."
struct Pair_ <: SignalBlock end
about(::Type{<:Pair_}) = TEXTS
inports(::Pair_) = [Port("a"), Port("b")]
outports(::Pair_) = [Port("ab"; size = (2,))]
outputs!(y, ::Pair_, x, z, u, t) = (y[1] .= (u[1][], u[2][]); nothing)

# With the middle of the supply joined to the star of the load, each phase is alone: a coil, a
# resistor and an opposing voltage at one leg. A leg has two ways, for a current out of it and one
# into it, each a voltage against the middle and a resistance. P and N are the voltages of the rails.
"The ways through a leg with three levels, after its four gates."
function three_levels(kind, g; P, N, r, vf, vd, rd)
    if kind == "diodes to the middle"
        out = g[1] && g[2] ? (P - 2vf, 2r) : g[2] ? (-vd - vf, rd + r) : (N - 2vd, 2rd)
        into = g[3] && g[4] ? (N + 2vf, 2r) : g[3] ? (vd + vf, rd + r) : (P + 2vd, 2rd)
    else
        out = g[1] ? (P - vf, r) : g[2] ? (-vd - vf, rd + r) : (N - vd, rd)
        into = g[4] ? (N + vf, r) : g[3] ? (vd + vf, rd + r) : (P + vd, rd)
    end
    return out, into
end
function vienna(on; P, N, r, vd, rd)
    on ? ((0.0, r), (0.0, r)) : ((N - vd, rd), (P + vd, rd))
end

"""
Runs a bridge with a list of gates for each interval. `ways(gates of a phase)` are the two ways of
a leg. Returns the largest difference of the currents and the error of the energy balance.
"""
function legs_apart(
        bridge, patterns, lengths, ways; P, N, R = 1.5, L = 2e-3, E = (60.0, -90.0, 15.0))
    middle = "m" in ElectricalBlocks.terminals(bridge)
    c = circuit(
        ["upper" => VoltageSource(), "lower" => VoltageSource(), "bridge" => bridge,
            "coil" => ThreePhaseRLC(resistance = [R], inductance = [L]),
            "opposing" => ThreePhaseVoltageSource(0.0, 0.0)],
        ["upper.p bridge.p", "lower.n bridge.n",
            "bridge.abc coil.abc1", "coil.abc2 opposing.abc"],
        "upper.n lower.p opposing.n" * (middle ? " bridge.m" : ""))
    ends = cumsum(lengths)
    s = simulate(["c" => CircuitBlock(c; outputs = "bridge.current")], [], ends[end];
        stops = ends[1:(end - 1)],
        inputs = ["c.upper_voltage" => t -> P, "c.lower_voltage" => t -> -N,
            "c.opposing_voltage" => t -> E,
            "c.bridge_gates" => stairs(ends, [Float64.(reduce(vcat, g)) for g in patterns])])
    i, worst, peak = zeros(3), 0.0, 0.0
    for (gates, h, t) in zip(patterns, lengths, ends)
        i = [carry(i[k], ways(gates[k])..., E[k], R, L, h) for k in 1:3]
        peak = max(peak, maximum(abs, i))
        worst = max(worst, maximum(abs, before(s, "c.bridge_current", t) + i))
    end
    return worst / peak, s.energy["c"]
end
"Gates without a pattern: number n of the list `states`, for phase k in interval j."
function mixed_gates(states, intervals)
    [[states[1 + (5j * k + 3j + 7k) % length(states)] for k in 1:3]
     for j in 1:intervals]
end

@testset "legs of the bridges, one by one" begin
    lengths = 1e-4 .* [3, 1, 4, 0.2, 5, 9, 2, 6, 0.1, 5, 3, 7]
    n, P, N = length(lengths), 200.0, -140.0
    drop = (r = 0.08, vf = 1.7, vd = 1.1, rd = 0.03)
    set(kind, d) = (
        valve = kind, resistance = d.r, forward_voltage = d.vf, diode_voltage = d.vd,
        diode_resistance = d.rd)
    none = (r = 0.0, vf = 0.0, vd = 0.0, rd = 0.0)
    channel = (r = 0.08, vf = 0.0, vd = 9.0, rd = 0.03)     # a diode that a MOSFET keeps from conducting
    two = [[true, false], [false, false], [false, true]]
    four = [Bool[1, 1, 0, 0], Bool[0, 1, 0, 0], Bool[0, 1, 1, 0], Bool[0, 0, 1, 0],
        Bool[0, 0, 1, 1], Bool[0, 0, 0, 0]]
    function two_levels(kind, d)
        ways(g) = map(q -> (q[1] + N, q[2]), leg(g[1], g[2]; V = P - N, kind, d...))
        return legs_apart(
            ThreePhaseBridge(; set(kind, d)...), mixed_gates(two, n), lengths, ways; P, N)
    end
    cases = [("IGBT", drop), ("MOSFET", channel), ("MOSFET", none)]
    found = together(two_levels, cases)
    record("TP15", "bridge with two levels: currents of each leg", maximum(first, found), 1e-7)
    record("TP15", "  energy balance", maximum(last, found), 1e-9)
    # A GTO has no diode, so the current needs its gate: here always on, one for each direction.
    gto = legs_apart(ThreePhaseBridge(; set("GTO", drop)...),
        [[[true, false], [false, true], [true, false]] for _ in 1:3], [2e-3, 1e-3, 1e-3],
        g -> g[1] ? ((P - 1.7, 0.08), (Inf, 0.0)) : ((-Inf, 0.0), (N + 1.7, 0.08)); P, N)
    record("TP15", "  with GTOs, one direction each", gto[1], 1e-7)
    kinds = ["diodes to the middle", "valves to the middle"]
    found = together([(k, d) for k in kinds for d in (drop, none)]) do kind, d
        legs_apart(
            ThreeLevelBridge(; kind, set("IGBT", d)...), mixed_gates(four, n), lengths,
            g -> three_levels(kind, g; P, N, d...); P, N)
    end
    record("TP16", "bridges with three levels: currents of each leg", maximum(first, found), 1e-7)
    record("TP16", "  energy balance", maximum(last, found), 1e-9)
    vienna_ = legs_apart(ViennaRectifier(0.08, 1.1, 0.03),
        [Bool[isodd(j), j % 3 == 0, j % 4 < 2] for j in 1:n], lengths,
        on -> vienna(on; P, N, r = 0.08, vd = 1.1, rd = 0.03); P, N)
    record("TP16", "Vienna rectifier: currents of each leg", vienna_[1], 1e-7)
    record("TP16", "  energy balance", vienna_[2], 1e-9)
end

@testset "bridges with their modulator" begin
    # With a constant reference, the mean voltage of a leg over one period of the triangle is the
    # reference times half the supply, in both bridges.
    V, f, wanted = 600.0, 10e3, [0.7, -0.35, 0.05]
    worst = map((("two levels", ThreePhaseBridge(), 6),
        ("three levels", ThreeLevelBridge(), 12))) do (levels, bridge, n)
        middle = levels == "three levels"
        c = circuit(
            ["upper" => VoltageSource(), "lower" => VoltageSource(), "bridge" => bridge,
                "load" => ThreePhaseLoad(resistance = [5.0], inductance = [1e-3]),
                "meter" => ThreePhaseMeter()],
            ["upper.p bridge.p", "lower.n bridge.n",
                "bridge.abc meter.abc1", "meter.abc2 load.abc"],
            "upper.n lower.p meter.n" * (middle ? " bridge.m" : ""))
        s = simulate(
            ["m" => BridgeModulator(bridge = levels, frequency = f),
                "c" => CircuitBlock(c; outputs = "meter.voltage"),
                "mean" => MovingAverage(channels = 3, frequency = f)],
            ["m.gates" => "c.bridge_gates", "c.meter_voltage" => "mean.signal"], 5e-4;
            inputs = ["m.reference" => t -> wanted, "c.upper_voltage" => t -> V / 2,
                "c.lower_voltage" => t -> V / 2])
        return max(maximum(abs, last(s, "mean.mean") - wanted * V / 2) / V, s.energy["c"])
    end
    record("TP17", "mean voltages with two and with three levels", maximum(worst), 1e-9)

    # Natural sampling with a sine: the fundamental, and the harmonics around the triangle, which
    # are Bessel functions (Holmes and Lipo, chapter 3).
    M, ratio, f1 = 0.8, 21, 50.0
    bessel(n, x) = sum(cos(n * a - x * sin(a))
    for a in range(0, 2pi; length = 201)[1:200]) / 200
    orders = [1.0, ratio - 2, ratio, ratio + 2]
    c = circuit(
        ["supply" => VoltageSource(), "bridge" => ThreePhaseBridge(),
            "load" => ThreePhaseLoad(resistance = [5.0], inductance = [0.0])],
        ["supply.p bridge.p", "bridge.abc load.abc"], "supply.n bridge.n")
    pick(k) = Pick(3, k)
    s = simulate(
        ["m" => BridgeModulator(frequency = ratio * f1, sampling = "natural"),
            "c" => CircuitBlock(c; outputs = "bridge.voltage"), "a" => pick(1),
            "h" => HarmonicMeasurement(orders = orders, frequency = f1)],
        [
            "m.gates" => "c.bridge_gates", "c.bridge_voltage" => "a.all", "a.one" => "h.signal"], 0.02;
        inputs = ["c.supply_voltage" => t -> V,
            "m.reference" => t -> [M * cos(2pi * f1 * t - (k - 1) * 2pi / 3) for k in 1:3]])
    wanted = V * [M / 2; [2 / pi * abs(bessel(n, pi * M / 2)) for n in (-2, 0, 2)]]
    record("TP17", "harmonics of the bridge against Bessel functions",
        maximum(abs, last(s, "h.amplitude") - wanted) / V, 1e-6)
end

@testset "rectifiers" begin
    V, f, I0 = 325.0, 50.0, 20.0
    w, top = 2pi * f, 3sqrt(3) / pi * V
    ahead = 0.2              # at the angle zero two phases are equal, and a run should not begin there
    "A bridge that feeds a constant current. The diode takes it over until the first valve is fired."
    function fed(bridge, L, firing)
        thyristors = bridge isa ThyristorBridge
        c = circuit(
            ["grid" => ThreePhaseVoltageSource(0.0, L), "bridge" => bridge,
                "load" => CurrentSource(true), "free" => IdealDiode(), "open" => OpenEnd()],
            ["grid.abc bridge.abc", "grid.n open.a",
                "bridge.p load.p free.cathode", "bridge.n load.n free.anode"],
            "free.anode")
        blocks = Any[
            "c" => CircuitBlock(c; outputs = ("bridge.voltage", "bridge.current"),
                largest_step = 2e-4),
            "mean" => MovingAverage(frequency = f), "a" => Pick(3, 1),
            "h" => HarmonicMeasurement(orders = [1.0, 3, 5, 7, 11], frequency = f)]
        wires = ["c.bridge_voltage" => "mean.signal", "c.bridge_current" => "a.all",
            "a.one" => "h.signal"]
        inputs = ["c.grid_voltage" => waves(phases(V * cis(ahead), 0, 0), w),
            "c.load_current" => t -> I0]
        if thyristors
            push!(blocks, "p" => ThyristorPulses())
            push!(wires, "p.gates" => "c.bridge_gates")
            append!(inputs, ["p.angle" => t -> w * t + ahead, "p.firing" => t -> firing])
        end
        s = simulate(blocks, wires, 0.0405; inputs)
        return last(s, "mean.mean"), last(s, "h.amplitude"), last(s, "h.phase")
    end
    r = 1e-3                 # diodes that take turns at an ideal source need a resistance
    cases = [
        (DiodeRectifier(diode_resistance = r), 0.0, 0.0), (DiodeRectifier(), 2e-3, 0.0),
        (ThyristorBridge(), 0.0, 0.6), (ThyristorBridge(), 2e-3, 0.5)]
    found = together(fed, cases)
    means = [top * cos(a) - 6f * L * I0 for (_, L, a) in cases]
    means[1] -= 2r * I0
    record("TP18", "mean voltage with firing angle and overlap",
        maximum(abs.(first.(found) ./ means .- 1)), 1e-7)
    # without coils the currents are blocks of a third of a period
    blocks_ = 2sqrt(3) / pi * I0 ./ [1, Inf, 5, 7, 11]
    record("TP18", "harmonics 1, 3, 5, 7, 11 of the current",
        maximum(maximum(abs, found[k][2] - blocks_) for k in (1, 3)) / I0, 1e-6)
    record("TP18", "  its lag is the firing angle, rad",
        abs(rem2pi(found[3][3][1] - ahead + 0.6, RoundNearest)), 1e-6)

    # Power back into the grid: an opposing voltage drives the current, the firing angle is above π/2.
    R, E, firing = 2.0, 500.0, 2.3
    c = circuit(
        ["grid" => ThreePhaseVoltageSource(0.0, 0.0),
            "bridge" => ThyristorBridge(0.05, 1.0, 1e-7, 100.0), "coil" => Inductor(0.02),
            "wire" => Resistor(R), "source" => VoltageSource(true)],
        ["grid.abc bridge.abc", "bridge.p coil.a", "coil.b wire.p", "wire.n source.p",
            "source.n bridge.n"], "grid.n")
    s = simulate(
        [
            "c" => CircuitBlock(c; outputs = ("bridge.voltage", "bridge.output_current"),
                largest_step = 1e-4),
            "p" => ThyristorPulses(), "mean" => MovingAverage(channels = 2, frequency = f),
            "both" => Pair_()],
        ["p.gates" => "c.bridge_gates", "c.bridge_voltage" => "both.a",
            "c.bridge_output_current" => "both.b", "both.ab" => "mean.signal"], 0.2;
        inputs = [
            "c.grid_voltage" => waves(phases(V, 0, 0), w), "c.source_voltage" => t -> -E,
            "p.angle" => t -> w * t, "p.firing" => t -> firing])
    v, i = last(s, "mean.mean")
    wanted = (E + top * cos(firing) - 2.0) / (R + 0.1)
    record(
        "TP18", "current of an inverter with thyristors and snubbers", abs(i / wanted -
                                                                           1), 1e-6)
    record("TP18", "  energy balance", s.energy["c"], 1e-9)
end

"Three ideal legs at a supply, as a signal: gates in, voltages of the phases out."
struct IdealLegs <: SignalBlock
    supply::Float64
end
about(::Type{<:IdealLegs}) = TEXTS
inports(::IdealLegs) = [Port("gates"; size = (6,))]
outports(::IdealLegs) = [Port("voltage"; size = (3,))]
function outputs!(y, b::IdealLegs, x, z, u, t)
    foreach(k -> y[1][k] = u[1][2k - 1] > 0.5 ? b.supply : 0.0, 1:3)
    return nothing
end

@testset "drive with a permanent-magnet machine" begin
    # The machine at the bridge in a circuit, and at ideal legs without a circuit: the same
    # controller has to bring both to the same speed on the same way.
    V, stop = 300.0, 0.012
    data = (
        resistance = 0.05, inductance_d = 0.5e-3, inductance_q = 1e-3, magnet_flux = 0.1,
        pole_pairs = 4)
    c = circuit(
        ["supply" => VoltageSource(), "bridge" => ThreePhaseBridge(),
            "meter" => ThreePhaseMeter(),
            "machine" => ThreePhaseCurrentSource(1e4)],
        ["supply.p bridge.p", "bridge.abc meter.abc1", "meter.abc2 machine.abc"],
        "supply.n bridge.n meter.n machine.n")
    runs = together([(true,), (false,)]) do circuit_
        legs = circuit_ ?
               CircuitBlock(c; outputs = ("meter.voltage", "bridge.supply_current")) :
               IdealLegs(V)
        gates_, voltage = circuit_ ? ("i.bridge_gates", "i.meter_voltage") :
                          ("i.gates", "i.voltage")
        wires = [
            "k.reference" => "p.reference", "p.gates" => gates_, voltage => "m.voltage",
            "m.torque" => "s.torque", "s.angle" => "m.angle", "s.speed" => "m.speed",
            "m.current" => "k.current", "s.angle" => "k.angle", "s.speed" => "k.speed"]
        circuit_ && push!(wires, "m.current" => "i.machine_current")
        simulate(
            ["k" => SynchronousControl(; data..., voltage_limit = 1.15),
                "p" => BridgeModulator(common_mode = "space vector"), "i" => legs,
                "m" => PermanentMagnetMachine(; data...), "s" => Shaft(inertia = 0.002)],
            wires, stop;
            inputs = ["k.torque_reference" => t -> t < 0.008 ? 20.0 : -10.0,
                "k.supply_voltage" => t -> V, "s.load" => t -> 2.0,
                (circuit_ ? ["i.supply_voltage" => t -> V] : [])...], stops = [0.008])
    end
    a, b = runs
    record("TP19", "drive: speed and currents at a bridge and at ideal legs",
        max(abs(last(a, "s.speed") / last(b, "s.speed") - 1),
            off(last(a, "m.current"), last(b, "m.current"))), 1e-7)
    @test last(a, "s.speed") > 40
    record("TP19", "  energy balance", a.energy["i"], 1e-9)
end
