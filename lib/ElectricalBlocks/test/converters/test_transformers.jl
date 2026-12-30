# Transformers against the equations of their windings, written as impedances.

"""
Currents into windings with the voltages V behind impedances Z, all of them on one core:
V_k − Z_k i_k = R_k i_k + jw L_k i_k + n_k/n_1 · Zm · Σ n_j/n_1 i_j
"""
function windings(turns, R, L, Lm, Rc, w, V, Z)
    Zm = 1 / ((Lm > 0 ? 1 / (im * w * Lm) : 0.0) + (Rc > 0 ? 1 / Rc : 0.0))
    a = turns ./ turns[1]
    return (Diagonal(R .+ im * w .* L .+ Z) + Zm * a * a') \ complex.(V)
end

@testset "windings that are open, shorted and loaded" begin
    w = 2pi * 50
    turns, R, L = [230.0, 24.0, 60.0], [0.8, 0.02, 0.1], [4e-3, 5e-5, 3e-4]
    # 0: shorted, Inf: open, else the resistance of a load
    worst = 0.0
    for (Lm, Rc) in ((1.5, 900.0), (0.8, 0.0)),
        loads in ((Inf, Inf), (0.0, Inf), (Inf, 0.0),
            (0.0, 0.0), (2.0, 7.0))

        b = SinglePhaseTransformer(voltages = turns, resistances = R, leakages = L,
            magnetising_inductance = Lm, core_resistance = Rc)
        blocks, joints = Any["supply" => VoltageSource(), "t" => b], ["supply.p t.p1"]
        ground = "supply.n t.n1 t.n2 t.n3"
        for (k, Z) in zip(2:3, loads)
            Z == 0 && (ground *= " t.p$k"; continue)
            push!(blocks, "end$k" => (Z == Inf ? OpenEnd() : Resistor(Z)))
            push!(joints, Z == Inf ? "t.p$k end$k.a" : "t.p$k end$k.p")
            Z == Inf || (ground *= " end$k.n")
        end
        y = answer(
            CircuitBlock(circuit(blocks, joints, ground);
                outputs = (
                    "t.current1", "t.current2", "t.current3", "t.magnetising_current")), w)[
            :, 1]
        connected = [1; [k for (k, Z) in zip(2:3, loads) if Z < Inf]]
        i = zeros(ComplexF64, 3)
        i[connected] = windings(turns[connected], R[connected], L[connected], Lm, Rc, w,
            [1.0; zeros(length(connected) - 1)],
            [0.0; [Z for Z in loads if Z < Inf]])
        core = 1 - (R[1] + im * w * L[1]) * i[1]
        worst = max(worst, maximum(abs, y[1:3] - i) / maximum(abs, i),
            abs(y[4] / (core / (im * w * Lm)) - 1))
    end
    record("PE18", "three windings, open, shorted and loaded", worst, 1e-9)

    # The halves of a winding with a middle terminal, loaded unequally
    b = SinglePhaseTransformer(voltages = turns[1:2], resistances = R[1:2],
        leakages = L[1:2], centre_tap = true, core_resistance = 500.0)
    c = circuit(
        ["supply" => VoltageSource(), "t" => b, "one" => Resistor(3.0),
            "two" => Resistor(11.0)],
        ["supply.p t.p1", "t.p2 one.p", "t.n2 two.p"], "supply.n t.n1 t.c2 one.n two.n")
    y = answer(CircuitBlock(c; outputs = ("t.current1", "t.current2", "t.current2b")), w)[:, 1]
    # the second half counts from the middle to n2, so its load feels the opposite voltage
    i = windings([230.0, 12.0, 12.0], [R[1], R[2] / 2, R[2] / 2],
        [L[1], L[2] / 2, L[2] / 2], 1.0, 500.0, w, [1.0, 0, 0], [0.0, 3.0, 11.0])
    record("PE18", "  with a terminal in the middle", off(y, i), 1e-9)
end

@testset "rectifier behind a transformer with a middle terminal" begin
    V, w, R = 325.0, 2pi * 50, 10.0
    b = SinglePhaseTransformer(voltages = [230.0, 46.0], resistances = [0.0, 0.0],
        leakages = [0.0, 0.0], centre_tap = true)
    c = circuit(
        ["supply" => VoltageSource(), "t" => b,
            "d1" => IdealDiode(), "d2" => IdealDiode(),
            "load" => Resistor(R)],
        ["supply.p t.p1", "t.p2 d1.anode", "t.n2 d2.anode", "d1.cathode d2.cathode load.p"],
        "supply.n t.n1 t.c2 load.n")
    s = simulate(
        ["c" => CircuitBlock(c; outputs = "load.voltage", largest_step = 3e-4)], [],
        0.02; inputs = ["c.supply_voltage" => t -> V * sin(w * t)])
    v = [V * 46 / 230 / 2 * abs(sin(w * t)) for t in s.t]
    record("PE19", "rectified voltage at every instant", off(s["c.load_voltage"], v), 1e-9)
    record("PE19", "  energy balance", s.energy["c"], 1e-9)
end

@testset "the tap changes under load" begin
    # Seen from the second winding, everything is one coil and one resistor behind a·V sin(w t).
    V, w, R, L = 325.0, 2pi * 50, 8.0, 10e-3
    taps, changes = [0.85, 1.0, 1.2], [0.0, 0.0131, 0.0277, 0.05]
    order = [2, 3, 1]
    b = TapChangingTransformer(voltage1 = 230.0, voltage2 = 115.0, taps = taps,
        resistance = 0.2, leakage = 1e-3, core_resistance = 2e3)
    c = circuit(
        ["supply" => VoltageSource(), "t" => b,
            "coil" => Inductor(L), "load" => Resistor(R)],
        ["supply.p t.p1", "t.p2 coil.a", "coil.b load.p"], "supply.n t.n1 t.n2 load.n")
    s = simulate(
        ["c" => CircuitBlock(c; outputs = ("t.current1", "t.current2")),
            "gates" => PositionGates(3),
            "tap" => ProgrammedSignal(
                times = changes[1:3], values = Float64.(order), shape = "steps")],
        ["tap.value" => "gates.position", "gates.gates" => "c.t_gates"], changes[end];
        inputs = ["c.supply_voltage" => t -> V * sin(w * t)])
    i = 0.0
    for (k, t0, t1) in zip(order, changes[1:3], changes[2:4])
        i = Lagging(taps[k] / 2 * V, w, R + 0.2, L + 1e-3)(t1, t0, i)
    end
    t = changes[end]
    primary = taps[order[end]] / 2 * i + V * sin(w * t) / 2e3 + V / w * (1 - cos(w * t))
    record("PE20", "current after two changes of the tap",
        max(abs(last(s, "c.t_current2") / -i - 1), abs(last(s, "c.t_current1") / primary -
                                                       1)), 1e-8)
    record("PE20", "  energy balance", s.energy["c"], 1e-9)
end
