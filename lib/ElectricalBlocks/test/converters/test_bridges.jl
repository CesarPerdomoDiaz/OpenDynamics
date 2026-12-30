# Valves and bridges against the current of a coil worked out by hand.

@testset "voltage and current of the valves" begin
    R, r, vf, vd, rd = 10.0, 0.1, 1.5, 0.8, 0.05
    worst = energy = 0.0
    for kind in ("MOSFET", "IGBT", "GTO"), V in (-100.0, 0.4, 100.0), gate in (0.0, 1.0)
        forward = kind == "MOSFET" ? 0.0 : vf
        b = GatedValve(; valve = kind, resistance = r, forward_voltage = forward,
            diode_voltage = vd, diode_resistance = rd)
        c = circuit(["supply" => VoltageSource(), "load" => Resistor(R), "valve" => b],
            ["supply.p load.p", "load.n valve.p"], "supply.n valve.n")
        s = simulate(
            ["c" => CircuitBlock(c; outputs = ("valve.voltage", "valve.current"))],
            [], 1e-6; inputs = ["c.supply_voltage" => t -> V, "c.valve_gate" => t -> gate])
        i = if V > 0
            gate == 1 && V > forward ? (V - forward) / (R + r) : 0.0
        elseif kind == "GTO"
            0.0
        elseif kind == "MOSFET" && gate == 1
            # the diode helps, because the channel alone would have more than its voltage
            u = (abs(V) / R + vd / rd) / (1 / r + 1 / rd + 1 / R)
            @test abs(V) / (R + r) * r > vd
            -(abs(V) - u) / R
        else
            -(abs(V) - vd) / (R + rd)
        end
        worst = max(worst, abs(last(s, "c.valve_current") - i),
            abs(last(s, "c.valve_voltage") - (V - R * i)) / 100)
        # without a current there is no power either, only rounding
        i == 0 || (energy = max(energy, s.energy["c"]))
    end
    record("PE01", "voltage and current of a MOSFET, an IGBT and a GTO, A", worst, 1e-12)
    record("PE01", "  their energy balance", energy, 1e-9)
end

@testset "snubber" begin
    # The valve opens at t0. Then the load charges the capacitor through both resistors.
    V, R, Rs, C, t0, h = 100.0, 10.0, 5.0, 1e-7, 2e-6, 1e-6
    worst = energy = 0.0
    for kind in ("MOSFET", "IGBT", "GTO")
        b = GatedValve(; valve = kind, snubber_capacitance = C, snubber_resistance = Rs)
        c = circuit(["supply" => VoltageSource(), "load" => Resistor(R), "valve" => b],
            ["supply.p load.p", "load.n valve.p"], "supply.n valve.n")
        s = simulate(
            ["c" => CircuitBlock(c; outputs = ("valve.voltage", "valve.current"))],
            [], t0 + h;
            stops = [t0],
            inputs = ["c.supply_voltage" => t -> V,
                "c.valve_gate" => t -> Float64(t < t0)])
        i = V / (R + Rs) * exp(-h / ((R + Rs) * C))
        worst = max(worst, abs(last(s, "c.valve_current") / i - 1),
            abs(last(s, "c.valve_voltage") / (V - R * i) - 1))
        energy = max(energy, s.energy["c"])
    end
    record("PE02", "valve with a snubber after it has opened", worst, 1e-8)
    record("PE02", "  its energy balance", energy, 1e-9)
end

"A bridge with a coil, a resistor and an opposing voltage between `out` and `back`."
function loaded(bridge, R, L, back)
    joints = ["supply.p bridge.p", "bridge.$(back == "" ? "out" : "a") coil.a",
        "coil.b load.p", "load.n opposing.p"]
    back == "" || push!(joints, "bridge.b opposing.n")
    c = circuit(
        ["supply" => VoltageSource(), "bridge" => bridge, "coil" => Inductor(L),
            "load" => Resistor(R), "opposing" => VoltageSource()], joints,
        back == "" ? "supply.n bridge.n opposing.n" : "supply.n bridge.n")
    return CircuitBlock(c; outputs = ("bridge.current", "bridge.voltage"))
end

"""
The current by hand after intervals with given gates, `ways(gates)` being the two ways through
the bridge, and the difference of the block from it. Also the energy balance.
"""
function compare(bridge, ways, pattern, lengths; V, E, R, L, back)
    i, ends = 0.0, cumsum(lengths)
    peak = 0.0
    for (g, h) in zip(pattern, lengths)
        i = carry(i, ways(g)..., E, R, L, h)
        peak = max(peak, abs(i))
    end
    gates = map(g -> Float64.(collect(g)), pattern)
    size(gates[1]) == (1,) && (gates = first.(gates))
    name = gates[1] isa Number ? "gate" : "gates"
    b = loaded(bridge, R, L, back)
    s = simulate(["b" => b], [], ends[end]; stops = ends[1:(end - 1)],
        inputs = ["b.supply_voltage" => t -> V, "b.opposing_voltage" => t -> E,
            "b.bridge_$name" => stairs(ends, gates)])
    return abs(last(s, "b.bridge_current") - i) / peak, s.energy["b"]
end

@testset "bridges with a coil, by hand" begin
    V, R, L, r, vf, vd, rd = 300.0, 5.0, 1e-3, 0.01, 1.2, 0.9, 0.01
    T, dead = 1e-4, 4e-6
    common = (; resistance = r, diode_voltage = vd, diode_resistance = rd)
    # pulses of a leg with gaps in which both valves are off, and duty cycles without a pattern
    duty(k, m) = 0.5 + 0.35sin(1.7k + 2m)
    function legs(count, K)
        pattern, lengths = Vector{Bool}[], Float64[]
        for k in 1:K
            edges = sort!([0.0; T;
                           [duty(k, m) * T + d for m in 1:count for d in (0.0, dead)];
                           T - dead])
            for (a, b) in zip(edges[1:(end - 1)], edges[2:end])
                b > a || continue
                q = (a + b) / 2
                push!(lengths, b - a)
                push!(pattern,
                    reduce(vcat, [[q < duty(k, m) * T,
                                      duty(k, m) * T + dead < q < T - dead]
                                  for m in 1:count]))
            end
        end
        return pattern, lengths
    end
    function gathered(id, what, cases)
        found = together(cases) do bridge, ways, pattern, lengths, E, back
            compare(bridge, ways, pattern, lengths; V, E, R, L, back)
        end
        record(id, what, maximum(first, found), 1e-8)
        record(id, "  energy balance", maximum(last, found), 1e-9)
    end
    kinds = (("MOSFET", 0.0), ("IGBT", vf))
    gathered("PE03", "half bridge with dead time, 50 periods",
        [(HalfBridge(; valve = kind, forward_voltage = v, common...),
             g -> leg(g...; V, kind, r, vf = v, vd, rd), legs(1, 50)..., E, "")
         for (kind, v) in kinds for E in (0.0, 140.0, 260.0)])
    gathered("PE04", "full bridge with dead time in all four quadrants, 50 periods",
        [(FullBridge(; valve = kind, forward_voltage = v, common...),
             g -> between(leg(g[1:2]...; V, kind, r, vf = v, vd, rd),
                 leg(g[3:4]...; V, kind, r, vf = v, vd, rd)), legs(2, 50)..., E, "b")
         for (kind, v) in kinds for E in (-200.0, 0.0, 200.0)])
    # Two valves on, one of them, or none: the current keeps its direction and can end.
    single(k, m) = [(mod(k, 5) != 0, true), (true, false), (false, true), (false, false)][m]
    pattern = [collect(single(k, m)) for k in 1:50 for m in 1:4]
    lengths = [T * (0.25 + 0.2sin(k + m)) for k in 1:50 for m in 1:4]
    one_way(ways) = (ways[1], (Inf, 0.0))
    gathered("PE05", "asymmetric half bridge, 50 periods",
        [(AsymmetricBridge(; valve = "GTO", forward_voltage = vf, common...),
             g -> one_way(between(leg(g[1], false; V, r, vf, vd, rd),
                 leg(false, g[2]; V, r, vf, vd, rd))), pattern, lengths, E, "b")
         for E in (-50.0, 0.0, 80.0)])
    pattern = [[isodd(k)] for k in 1:100]
    lengths = [T * (isodd(k) ? 0.4 + 0.1sin(k) : 0.6) for k in 1:100]
    gathered("PE06", "chopper for one quadrant with interrupted current, 50 periods",
        [[(OneQuadrantChopper(; valve = "GTO", forward_voltage = vf, common...),
              g -> one_way(leg(g[1], false; V, r, vf, vd, rd)), pattern, lengths, E, "")
          for E in (0.0, 100.0, 290.0)];
         [(
              OneQuadrantChopper(;
                  quadrant = "second", valve = "GTO", forward_voltage = vf,
                  common...),
              g -> ((-Inf, 0.0), leg(false, g[1]; V, r, vf, vd, rd)[2]), pattern, lengths,
              E, "") for E in (60.0, 180.0, 250.0)]])
end

@testset "bridges in a closed loop" begin
    # A sampled controller for the current, the modulator with dead time, and the bridge.
    V, R, L, E, r, vd, rd = 300.0, 1.0, 2e-3, 60.0, 0.01, 0.9, 0.01
    f, N, dead = 10_000, 200, 2e-6
    T = 1 / f
    common = (; resistance = r, diode_voltage = vd, diode_resistance = rd)
    half, full = HalfBridge(; common...), FullBridge(; valve = "IGBT", common...)
    cases = [(half, 1, "", false), (half, 1, "", true), (full, 2, "b", true)]
    found = together(cases) do bridge, count, back, known
        c = Regulator(1 // f, 0.01, 0.002, -0.9, 0.9, 0.0, count)
        wanted(k) = k < 100 ? 20.0 : -15.0        # changes between two samples
        kind = count == 1 ? "MOSFET" : "IGBT"
        # by hand
        i, sum_ = 0.0, c.first
        for k in 0:(N - 1)
            e = wanted(k) - i
            w = regulate(c, e, sum_)
            sum_ += c.ki * e
            d = [(1 + (m == 1 ? w : -w)) / 2 for m in 1:count]
            edges = sort!([0.0; T;
                           [(1 + s * d[m]) / 2 * T + q for m in 1:count
                            for s in (-1, 1) for q in (0.0, dead)]])
            for (a, b) in zip(edges[1:(end - 1)], edges[2:end])
                b > a || continue
                q = (a + b) / 2
                on(m) = (1 - d[m]) / 2 * T + dead < q < (1 + d[m]) / 2 * T
                off_(m) = q < (1 - d[m]) / 2 * T || q > (1 + d[m]) / 2 * T + dead
                ways = [leg(on(m), off_(m); V, kind, r, vd, rd) for m in 1:count]
                i = carry(
                    i, (count == 1 ? ways[1] : between(ways...))..., E, R, L, b - a)
            end
        end
        s = simulate(
            ["b" => loaded(bridge, R, L, back), "control" => c,
                "modulator" => BridgeModulator(
                    phases = count, frequency = f, dead_time = dead),
                "wanted" => ProgrammedSignal(
                    times = [0.0, 0.01 - T / 2], values = [20.0, -15.0], shape = "steps")],
            ["b.bridge_current" => "control.measured",
                "wanted.value" => "control.wanted",
                "control.output" => "modulator.reference",
                "modulator.gates" => "b.bridge_gates"], N * T; edges = known,
            inputs = ["b.supply_voltage" => t -> V, "b.opposing_voltage" => t -> E])
        return abs(last(s, "b.bridge_current") / i - 1), i, s.energy["b"]
    end
    @test all(q -> abs(q[2] + 15) < 2, found)
    record("PE07", "half and full bridge with a current controller, 200 periods",
        maximum(first, found), 1e-8)
    record("PE07", "  energy balance", maximum(last, found), 1e-9)

    # One valve or two, with one duty cycle
    cases = ((OneQuadrantChopper(; valve = "GTO", common...), 0, ""),
        (AsymmetricBridge(; valve = "GTO", common...), 2, "b"))
    found = together(cases) do bridge, count, back
        c = Regulator(1 // f, 0.01, 0.002, 0.0, 0.95, 0.0, 0)
        i, sum_ = 0.0, c.first
        for k in 0:(N - 1)
            d = regulate(c, 20.0 - i, sum_)
            sum_ += c.ki * (20.0 - i)
            for (on, h) in ((false, (1 - d) / 2), (true, d), (false, (1 - d) / 2))
                ways = leg(on, false; V, r, vd, rd)
                count == 2 && (ways = between(ways, leg(false, on; V, r, vd, rd)))
                i = carry(i, ways[1], (Inf, 0.0), E, R, L, h * T)
            end
        end
        blocks = Any["b" => loaded(bridge, R, L, back), "control" => c,
            "pwm" => PulseWidthModulator(frequency = f)]
        wires = [
            "b.bridge_current" => "control.measured", "control.output" => "pwm.duty"]
        if count == 2
            push!(blocks, "both" => Fan(2))
            append!(wires, ["pwm.gate" => "both.one", "both.many" => "b.bridge_gates"])
        else
            push!(wires, "pwm.gate" => "b.bridge_gate")
        end
        s = simulate(blocks,
            wires,
            N * T;
            inputs = ["b.supply_voltage" => t -> V,
                "b.opposing_voltage" => t -> E, "control.wanted" => t -> 20.0])
        return abs(last(s, "b.bridge_current") / i - 1), i, s.energy["b"]
    end
    @test all(q -> abs(q[2] - 20) < 3 && q[3] < 1e-9, found)
    record("PE07", "chopper and asymmetric half bridge with a controller, 200 periods",
        maximum(first, found), 1e-8)
end
