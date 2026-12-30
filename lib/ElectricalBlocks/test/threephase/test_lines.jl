# Lines against the two-ports of their sections, one for each sequence.

"[V1, I1] = two-port · [V2, I2], with I2 leaving at the far end"
inseries(Z) = [1 Z; 0 1]
across(Y) = [1 0; Y 1]
function chain(n, ends, Z, Y)
    ends == "coils" && return (inseries(Z / 2n) * across(Y / n) * inseries(Z / 2n))^n
    return (across(Y / 2n) * inseries(Z / n) * across(Y / 2n))^n
end

@testset "impedance with its return" begin
    R1, L1, R0, L0 = 0.4, 2e-3, 1.3, 7e-3
    worst = 0.0
    for (R0, L0) in ((1.3, 7e-3), (0.4, 1e-3)), w in (314.0, 5e3)     # the second acts between coils with a minus

        c = circuit(
            ["grid" => ThreePhaseVoltageSource(0.0, 0.0),
                "wire" => ThreePhaseImpedance(R1, L1, R0, L0),
                "load" => ThreePhaseLoad(connection = "star with neutral",
                    resistance = [3.0, 5.0, 11.0], inductance = [0.0])],
            ["grid.abc wire.abc1", "wire.abc2 load.abc"], "grid.n load.n")
        y = answer(CircuitBlock(c), w, "grid_voltage" => UNEVEN)
        Z = between_phases(R1 + im * w * L1, R1 + im * w * L1, R0 + im * w * L0)
        i = (Z + Diagonal([3.0, 5.0, 11.0])) \ UNEVEN
        worst = max(worst, off(y["wire_current"], i), off(y["wire_voltage"], Z * i))
    end
    record("TP04", "mutual resistance and inductance against sequences", worst, 1e-9)
end

@testset "line against its two-ports" begin
    l = 30e3
    R1, L1, R0, L0, C1, C0 = 1e-4, 1.1e-6, 3.5e-4, 3.7e-6, 1.2e-11, 5e-12
    worst = modes = 0.0
    for n in (1, 3), ends in ("capacitors", "coils"), f in (50.0, 1200.0)
        w = 2pi * f
        line = ThreePhaseLine(; length = l, sections = n, ends, resistance = R1,
            inductance = L1, zero_resistance = R0, zero_inductance = L0, capacitance = C1,
            zero_capacitance = C0)
        c = CircuitBlock(circuit(
            ["grid" => ThreePhaseVoltageSource(5.0, 0.0), "line" => line,
                "load" => ThreePhaseLoad(connection = "star with neutral",
                    resistance = [80.0, 200.0, 900.0])],
            ["grid.abc line.abc1", "line.abc2 load.abc"], "grid.n line.n load.n"))
        two(R, L, C) = chain(n, ends, l * (R + im * w * L), im * w * l * C)
        T1, T0 = two(R1, L1, C1), two(R0, L0, C0)
        for E in (UNEVEN, phases(1, 0, 0), phases(0, 1, 0), phases(0, 0, 1))
            y = answer(c, w, "grid_voltage" => E)
            near = [sequences(y["line_voltage1"]) sequences(y["line_current1"])]
            far = [sequences(y["line_voltage2"]) -sequences(y["line_current2"])]
            for (k, T) in enumerate((T1, T1, T0))
                wanted = T * far[k, :]
                for (j, size_) in enumerate((
                    maximum(abs, near[:, 1]), maximum(abs, near[:, 2])))
                    worst = max(worst, abs(near[k, j] - wanted[j]) / size_)
                end
            end
        end
        # with equal loads each sequence stays alone, and what goes in is known beforehand
        c = CircuitBlock(circuit(
            ["grid" => ThreePhaseVoltageSource(5.0, 0.0), "line" => line,
                "load" =>
                    ThreePhaseLoad(connection = "star with neutral", resistance = [300.0],
                        inductance = [0.0])],
            ["grid.abc line.abc1", "line.abc2 load.abc"], "grid.n line.n load.n"))
        for (k, T) in enumerate((T1, T1, T0))
            E = FROM_SEQUENCES[:, k]
            y = answer(c, w, "grid_voltage" => E)
            a = T * [1, 1 / 300]
            modes = max(modes, off(y["line_voltage2"], E / (a[1] + 5a[2])),
                off(y["line_current1"], E * a[2] / (a[1] + 5a[2])))
        end
    end
    record("TP05", "line with uneven loads against its two-ports", worst, 1e-9)
    record("TP05", "  positive, negative and zero sequence alone", modes, 1e-9)
end
