# Sources, wires and loads against Ohm's law in complex numbers, and the filter against what it
# was asked to do.

"""
Currents into three branches behind the impedances Zs, with voltages E against the reference. The
common point of a star without neutral takes the potential at which the currents add up to zero.
"""
function branch_currents(connection, E, Zs, Z)
    if connection == "delta"
        # voltages of the branches: D (E - Zs D' i) = Z i
        D = [1 -1 0; 0 1 -1; -1 0 1]
        i = (Diagonal(Z) + D * Diagonal(Zs) * D') \ (D * E)
        return D' * i, i
    end
    y = 1 ./ (Zs .+ Z)
    common = connection == "star" ? sum(y .* E) / sum(y) : 0
    i = y .* (E .- common)
    return i, i
end

@testset "loads in star and delta behind uneven wires" begin
    worst = 0.0
    R, L, C = [4.0, 0.0, 7.0], [20e-3, 10e-3, 0.0], [0.0, 3e-4, 5e-4]
    Rs, Ls = [0.5, 0.9, 0.2], [2e-3, 1e-3, 4e-3]
    for connection in ("star", "star with neutral", "delta"),
        arrangement in ("in series", "side by side")

        w = 2pi * (arrangement == "in series" ? 50.0 : 350.0)
        c = circuit(
            ["grid" => ThreePhaseVoltageSource(resistance = 0.1, inductance = 1e-3),
                "wire" => ThreePhaseRLC(resistance = Rs, inductance = Ls),
                "meter" => ThreePhaseMeter(),
                "load" => ThreePhaseLoad(; connection, arrangement, resistance = R,
                    inductance = L, capacitance = C)],
            ["grid.abc wire.abc1", "wire.abc2 meter.abc1", "meter.abc2 load.abc"],
            connection == "star with neutral" ? "grid.n meter.n load.n" : "grid.n meter.n")
        y = answer(CircuitBlock(c), w, "grid_voltage" => UNEVEN)
        Zs = 0.1 .+ im * w * 1e-3 .+ Rs .+ im * w .* Ls
        Z = impedance.(arrangement, R, L, C, w)
        i, branch = branch_currents(connection, UNEVEN, Zs, Z)
        v = UNEVEN - Zs .* i
        worst = max(
            worst, off(y["load_current"], i), off(y["load_branch_current"], branch),
            off(y["load_branch_voltage"], Z .* branch), off(y["meter_current"], i),
            off(y["grid_current"], -i), off(y["meter_voltage"], v),
            off(y["meter_line_voltage"], v - v[[2, 3, 1]]),
            off(y["wire_voltage"], (Rs .+ im * w .* Ls) .* i), off(y["wire_current"], i),
            off(y["grid_voltage"], UNEVEN - (0.1 + im * w * 1e-3) * i))
    end
    record("TP01", "uneven loads, series and parallel, in star and delta", worst, 1e-9)

    # currents given instead of voltages, and the resistor beside them
    c = circuit(
        ["source" => ThreePhaseCurrentSource(resistance = 50.0),
            "load" => ThreePhaseLoad(connection = "delta", resistance = [5.0, 9.0, 12.0])],
        ["source.abc load.abc"], "source.n")
    w = 314.0
    y = answer(CircuitBlock(c), w, "source_current" => UNEVEN)
    D, Z = [1 -1 0; 0 1 -1; -1 0 1], [5.0, 9.0, 12.0] .+ im * w * 0.01
    v = -(D' * Diagonal(1 ./ Z) * D + I / 50) \ UNEVEN
    record("TP01", "  fed by currents",
        max(off(y["source_voltage"], v), off(y["source_current"], UNEVEN + v / 50),
            off(y["load_current"], -UNEVEN - v / 50)), 1e-9)
end

@testset "loads take their rated power" begin
    V, f = 690.0, 60.0
    worst = 0.0
    for connection in ("star", "star with neutral", "delta"),
        arrangement in ("in series", "side by side"),
        (P, QL, QC) in (([9e3], [4e3], [1e3]), ([9e3], [0.0], [0.0]), (
            [0.0], [3e3], [0.0]),
            ([3e3], [1e3], [2e3]), ([1e3, 2e3, 5e3], [4e3, 0.0, 1e3], [0.0, 3e3, 1e3]))

        # In a star without neutral the common point only stays at zero if the loads are equal.
        length(P) == 3 && connection == "star" && continue
        load = ThreePhaseRatedLoad(; connection, arrangement, voltage = V, frequency = f,
            active_power = P, inductive_power = QL, capacitive_power = QC)
        # a capacitor needs a resistance before a source, so the power follows from V²/Z
        c = circuit(["grid" => ThreePhaseVoltageSource(0.01, 0.0), "load" => load],
            ["grid.abc load.abc"], "grid.n" *
                                   (connection == "star with neutral" ? " load.n" : ""))
        y = answer(CircuitBlock(c), 2pi * f, "grid_voltage" =>
            phases(V * sqrt(2 / 3), 0, 0))
        U = connection == "delta" ? V : V / sqrt(3)
        S = U^2 * conj(y["load_branch_current"] ./ y["load_branch_voltage"])
        share(p) = length(p) == 1 ? fill(p[1] / 3, 3) : p
        worst = max(worst, off(S, share(P) + im * (share(QL) - share(QC))))
        # what goes in at the terminals is what the branches take
        inside = sum(y["load_branch_voltage"] .* conj(y["load_branch_current"]))
        total = sum(y["grid_voltage"] .* conj(y["load_current"]))
        worst = max(worst, abs(total / inside - 1))
    end
    record("TP02", "power of rated loads in star and delta", worst, 1e-9)
end

@testset "filters" begin
    V, f, Q = 400.0, 50.0, 12e3
    w = 2pi * f
    tuned = power = values_ = 0.0
    for kind in ("tuned", "high-pass", "C-type"), connection in ("star", "delta"),
        h in (3.0, 4.7, 11.0), quality in (2.5, 30.0)
        filter_ = HarmonicFilter(; kind, connection, voltage = V, frequency = f,
            reactive_power = Q, order = h, quality)
        c = CircuitBlock(circuit(
            ["grid" => ThreePhaseVoltageSource(0.0, 0.0), "filter" => filter_],
            ["grid.abc filter.abc"], "grid.n"))
        Z(n) = (y = answer(c, n * w, "grid_voltage" => phases(1.0, 0, 0));
            y["filter_branch_voltage"][1] / y["filter_branch_current"][1])
        U = connection == "delta" ? V : V / sqrt(3)
        power = max(power, abs(imag(3U^2 / conj(Z(1))) / -Q - 1))
        tuned = max(tuned, abs(imag(Z(h)) / real(Z(h))))
        if kind == "C-type"
            # equations 4, 6 and 7 of Abdel Aleem and Zobaa, from the impedance at h
            v = ElectricalBlocks.ThreePhase.filter_values(filter_)
            X, RF = 3U^2 / Q, real(Z(h))
            wanted = [
                X, (X^2 + (h * RF)^2) / (h^2 * RF), (X^2 + (h * RF)^2) / (X * (h^2 - 1))]
            found = [1 / (w * v.C), v.R, w * v.L]
            values_ = max(values_, maximum(abs, found ./ wanted .- 1),
                abs(w^2 * v.L * v.C2 - 1), abs(real(Z(1)) / X))
        elseif kind == "tuned"
            values_ = max(values_, abs(real(Z(2h)) / real(Z(h)) - 1))
        end
    end
    record("TP03", "filters: reactive power at the grid frequency", power, 1e-9)
    record("TP03", "  reactance at the tuned harmonic, of the resistance", tuned, 1e-9)
    record("TP03", "  elements of the C-type against the published equations", values_, 1e-9)
end
