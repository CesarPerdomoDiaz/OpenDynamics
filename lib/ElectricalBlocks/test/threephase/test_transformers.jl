# Transformers against their equivalent circuits, one for each sequence.

"What a side does in the zero sequence, and the turns of a coil per volt between the phases."
kind(connection) = first(split(connection))
grounded(connection) = endswith(connection, "neutral")
function turns(connection, V)
    kind(connection) == "star" ? V / sqrt(3) : kind(connection) == "delta" ? V : V / 3
end

"""
Currents into both sides, in sequences, for voltages E behind Zs on side 1 and loads Z on side 2
from each terminal to earth. The neutrals are earthed.
"""
function by_sequences(b, w, E, Zs, Z)
    Z1, Z2 = b.resistance1 + im * w * b.leakage1, b.resistance2 + im * w * b.leakage2
    core(L) = 1 / (1 / (im * w * L) + (b.core_resistance > 0 ? 1 / b.core_resistance : 0))
    star(connection, Z) = kind(connection) == "delta" ? Z / 3 : Z
    # Positive and negative sequence: a T of the leakages, as in a star, with the core between
    # them, and a ratio that turns by the clock number, for the negative sequence the other way.
    found = map((1, -1), E[1:2]) do s, e
        n = b.voltage1 / b.voltage2 * cispi(s * b.clock / 6)
        inside = Zs + star(b.connection1, Z1)
        Zm = star(b.connection1, core(b.magnetising_inductance))
        out = abs2(n) * (star(b.connection2, Z2) + Z)
        u = e / inside / (1 / inside + 1 / Zm + 1 / out)
        # power in = power out: v1 = n v2 and i1' = i2/conj(n)
        return [(e - u) / inside, -u / out * conj(n)]
    end
    # Zero sequence, for one volt per turn: the core, and a winding in delta that is a short
    # circuit behind its impedance. Only a star with neutral joins the terminals with the core. The
    # halves of a zigzag cancel each other there, so with a neutral only its impedance is left.
    c1, c2, L0 = b.connection1, b.connection2, b.zero_magnetising_inductance
    t1, t2 = turns(c1, b.voltage1), turns(c2, b.voltage2)
    # From star to star, 2, 6 and 10 need coils that are turned round, for this sequence too.
    kind(c1) == kind(c2) == "star" && b.clock % 4 == 2 && (t2 = -t2)
    Y = t1^2 / core(L0 > 0 ? L0 : b.magnetising_inductance) * (kind(c1) == "zigzag" ? 3 : 1)
    push = 0.0im
    for (c, t, z, outside, e) in ((c1, t1, Z1, Zs, E[3]), (c2, t2, Z2, Z, 0.0))
        kind(c) == "delta" && (Y += t^2 / z)
        c == "star with neutral" &&
            (Y += t^2 / (z + outside); push += t * e / (z + outside))
    end
    u = push / Y
    zero_(c, t, z, e) = !grounded(c) ? 0.0im : (e - (kind(c) == "star" ? t * u : 0)) / z
    return [found[1][1], found[2][1], zero_(c1, t1, Z1 + Zs, E[3])],
    [found[1][2], found[2][2], zero_(c2, t2, Z2 + Z, 0.0)]
end

const KINDS = ["star", "star with neutral", "delta", "zigzag", "zigzag with neutral"]
function clocks(c1, c2)
    [k for k in 0:11 if iseven(k) == ((kind(c1) == "star") == (kind(c2) == "star"))]
end

@testset "transformer in all connections" begin
    w, Zs, Z = 2pi * 50, 2.0, 6.0
    # a core with another inductance for equal fluxes only matters once for each pair
    cases = [(c1, c2, clock, L0) for c1 in KINDS for c2 in KINDS for clock in clocks(c1, c2)
             for L0 in (clock < 2 ? (0.0, 0.05) : (0.0,))]
    results = together(cases) do c1, c2, clock, L0
        b = ThreePhaseTransformer(connection1 = c1, connection2 = c2, clock = clock,
            voltage1 = 400.0, voltage2 = 150.0, resistance1 = 0.3, leakage1 = 2e-3,
            resistance2 = 0.05, leakage2 = 4e-4, magnetising_inductance = 0.8,
            zero_magnetising_inductance = L0, core_resistance = 700.0)
        ground = "grid.n load.n" *
                 join(" t.n$k" for (k, c) in ((1, c1), (2, c2)) if grounded(c))
        blocks(R) = ["grid" => ThreePhaseVoltageSource(Zs, 0.0), "t" => b,
            "load" => ThreePhaseLoad(connection = "star with neutral", resistance = [R],
                inductance = [0.0])]
        joints = ["grid.abc t.abc1", "t.abc2 load.abc"]
        y = answer(
            CircuitBlock(circuit(blocks(Z), joints, ground); outputs = (
                "t.current1", "t.current2")),
            w, "grid_voltage" => UNEVEN)
        i1, i2 = by_sequences(b, w, sequences(UNEVEN), Zs, Z)
        worst = max(off(y["t_current1"], FROM_SEQUENCES * i1),
            off(y["t_current2"], FROM_SEQUENCES * i2))
        # almost without load, the voltages between the phases show ratio and clock number
        L0 == 0 || return (worst, 0.0)
        free = ThreePhaseTransformer(connection1 = c1, connection2 = c2, clock = clock,
            voltage1 = 400.0, voltage2 = 150.0, resistance1 = 0.0, leakage1 = 1e-6,
            resistance2 = 0.0, leakage2 = 1e-6, magnetising_inductance = 100.0,
            core_resistance = 0.0)
        y = answer(
            CircuitBlock(
                circuit(
                    ["grid" => ThreePhaseVoltageSource(0.0, 0.0), "t" => free,
                        "load" => ThreePhaseLoad(connection = "star with neutral",
                            resistance = [1e4], inductance = [0.0])], joints, ground);
                outputs = "load.branch_voltage"),
            w, "grid_voltage" => phases(1, 0, 0))
        return (worst, abs(y["load_branch_voltage"][1] * 400 / 150 - cispi(-clock / 6)))
    end
    println("      cases: ", length(cases))
    record("TP06", "unbalanced load in all connections and clock numbers", maximum(first, results), 1e-9)
    record("TP06", "  ratio and shift of the voltages without load", maximum(last, results), 1e-6)
end

@testset "transformer against the equations of its windings" begin
    # Dyn11 written out by hand: winding a of side 1 lies between a1 and b1, and shares its limb
    # with the winding from a2 to n2. Yzn11: half of a2 is on limb a, the other half on limb b.
    w = 2pi * 50
    R1, L1, R2, L2, Lm, V1, V2 = 0.3, 2e-3, 0.05, 4e-4, 0.8, 400.0, 150.0
    worst = 0.0
    cases = (
        ("delta", "star with neutral", 11, Lm,
            [1 -1 0; 0 1 -1; -1 0 1], [1 0 0; 0 1 0; 0 0 1] * (V2 / sqrt(3) / V1)),
        ("star with neutral", "zigzag with neutral", 11, Lm / 1,
            [1 0 0; 0 1 0; 0 0 1], [1 0 -1; -1 1 0; 0 -1 1] * (V2 / 3 / (V1 / sqrt(3)))))
    for (c1, c2, clock, L, D, N) in cases
        b = ThreePhaseTransformer(connection1 = c1, connection2 = c2, clock = clock,
            voltage1 = V1, voltage2 = V2, resistance1 = R1, leakage1 = L1, resistance2 = R2,
            leakage2 = L2, magnetising_inductance = Lm, core_resistance = 0.0)
        loads = [2.0, 7.0, 25.0]
        c = circuit(
            ["grid" => ThreePhaseVoltageSource(1.5, 0.0), "t" => b,
                "load" =>
                    ThreePhaseLoad(connection = "star with neutral", resistance = loads,
                        inductance = [0.0])],
            ["grid.abc t.abc1", "t.abc2 load.abc"],
            "grid.n load.n t.n2" * (grounded(c1) ? " t.n1" : ""))
        y = answer(CircuitBlock(c), w, "grid_voltage" => UNEVEN)
        # unknown: currents of the windings of side 1, and into the terminals of side 2. The flux of
        # a limb follows from the sum of its ampere-turns.
        Zm = im * w * L
        A = [(R1+im * w * L1+Zm)*I+1.5D*D' Zm*N;
             N'*Zm (R2+im * w * L2)*I+N'*Zm*N+Diagonal(loads)]
        i = A \ [D * UNEVEN; zeros(3)]
        worst = max(worst, off(y["t_current1"], D' * i[1:3]), off(y["t_current2"], i[4:6]),
            off(y["t_magnetising_current"], i[1:3] + N * i[4:6]))
    end
    record("TP07", "Dyn11 and YNzn11 with uneven loads against winding equations", worst, 1e-9)
end

@testset "earthing transformer" begin
    # A network without neutral, behind a transformer in delta. A resistor from phase a to earth
    # draws a current that only the earthing transformer lets return.
    w, R, L, Lm, Rc = 2pi * 50, 0.6, 5e-3, 3.0, 5e3
    earthing = EarthingTransformer(R, L, Lm, Rc)
    c = circuit(["grid" => ThreePhaseVoltageSource(0.2, 0.0), "z" => earthing],
        ["grid.abc z.abc"], "grid.n z.n")
    Z1, Z0 = 1 / (1 / (im * w * Lm) + 1 / Rc) + R + im * w * L, R + im * w * L
    y = answer(CircuitBlock(c), w, "grid_voltage" => UNEVEN)
    i = FROM_SEQUENCES * (sequences(UNEVEN) ./ (0.2 .+ [Z1, Z1, Z0]))
    worst = max(off(y["z_current"], i), abs(y["z_neutral_current"] / -sum(i) - 1))

    E, Zs, Rf = 11e3, 0.5 + im * w * 4e-3, 8.0
    c = circuit(
        ["grid" => ThreePhaseVoltageSource(0.5, 4e-3),
            "z" => earthing, "leak" => Resistor(1e6),
            "fault" => ThreePhaseFault(phases = "a", resistance = Rf, clears = "at once")],
        ["grid.abc z.abc fault.abc", "grid.n leak.p"], "z.n fault.n leak.n")
    y = answer(CircuitBlock(c), w, "grid_voltage" => phases(E, 0, 0); on = ["fault_gate"])
    side(Z) = Zs * Z / (Zs + Z)
    e = E * Z1 / (Zs + Z1)
    # the leak of 1 MΩ lets a little current return through the neutral of the grid
    wanted = 3e / (2side(Z1) + (Z0 * (Zs + 3e6) / (Z0 + Zs + 3e6)) + 3Rf)
    worst = max(worst, abs(y["fault_current"][1] / wanted - 1),
        abs(y["fault_earth_current"] / wanted - 1))
    record("TP08", "earthing transformer: sequences, and a fault to earth", worst, 1e-9)
end
