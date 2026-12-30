# The programmed signal against its points.

"The value by hand: the line between the two points around the time within the period."
function drawn(times, values, shape, period, delay, t)
    t < delay && return values[1]
    q = period > 0 ? t - delay - period * floor((t - delay) / period) : t - delay
    k = count(<=(q), times)
    (k == 0 || k == length(times) || shape == "steps") && return values[max(k, 1)]
    share = (q - times[k]) / (times[k + 1] - times[k])
    return (1 - share) * values[k] + share * values[k + 1]
end

@testset "programmed signal" begin
    worst = edge = 0.0
    for (times, values, period) in (([0.0, 1e-3], [0.0, 5.0], 0.0),                    # a ramp
            ([0.0, 2e-3, 2e-3], [1.0, 1.0, -4.0], 0.0),                               # a step
            ([0.0, 1e-5, 4e-4, 4.1e-4], [0.0, 10.0, 10.0, 0.0], 1.1e-3),              # pulses
            ([2e-4, 5e-4, 5e-4, 9e-4], [2.0, -1.0, 3.0, 7.0], 9e-4),                  # with jumps
            ([3e-4], [2.0], 0.0)),
        shape in ("lines", "steps"), delay in (0.0, 3.3e-4), start in (0.0, 1.234e-3),
        edges in (false, true)
        b = ProgrammedSignal(; times, values, shape, period, delay)
        s = simulate(["s" => b], [], 6e-3; edges, start)
        corners = [delay + n * period + q for n in 0:(period > 0 ? 7 : 0) for q in times]
        period > 0 && append!(corners, [delay + n * period for n in 1:7])
        # next to a jump either side may be meant
        clear(t) = all(c -> abs(t - c) > 1e-12, corners)
        for (t, v) in zip(s.t, s["s.value"])
            clear(t) &&
                (worst = max(worst, abs(v - drawn(times, values, shape, period, delay, t))))
        end
        for c in filter(c -> start < c < 6e-3, corners)
            edge = max(edge, minimum(t -> abs(t - c), s.t))
        end
    end
    record("PE22", "values of ramps, steps, pulses and jumps", worst, 1e-10)
    record("PE22", "  time of every corner, s", edge, 1e-12)
    # A pulse of a nanosecond is seen, although the first steps may be as long as the run.
    b = ProgrammedSignal(times = [0.0, 0.5, 0.5 + 1e-9], values = [0.0, 1.0, 0.0], shape = "steps")
    @test maximum(simulate(["s" => b], [], 1.0)["s.value"]) == 1
end

@testset "programmable sources in a circuit" begin
    # A coil adds up the voltage and a capacitor the current, so the area of the pulses counts.
    rise, flat, fall, T, late, n = 2e-5, 3e-4, 5e-5, 1e-3, 1.7e-4, 5
    V, I, L, C = 40.0, 3.0, 2e-3, 5e-4
    pulses(top) = ProgrammedSignal(times = [0.0, rise, rise + flat, rise + flat + fall],
        values = [0.0, top, top, 0.0], period = T, delay = late)
    c = circuit(
        ["supply" => VoltageSource(), "coil" => Inductor(L), "drive" => CurrentSource(),
            "store" => Capacitor(C)],
        ["supply.p coil.a", "drive.n store.p"], "supply.n coil.b drive.p store.n")
    worst = energy = 0.0
    for edges in (false, true)
        s = simulate(
            ["c" => CircuitBlock(c; outputs = ("coil.current", "store.voltage")),
                "volts" => pulses(V), "amps" => pulses(I)],
            ["volts.value" => "c.supply_voltage", "amps.value" => "c.drive_current"],
            n * T; edges)
        area = n * (rise / 2 + flat + fall / 2)
        worst = max(worst, abs(last(s, "c.coil_current") / (V * area / L) - 1),
            abs(last(s, "c.store_voltage") / (I * area / C) - 1))
        energy = max(energy, s.energy["c"])
    end
    record("PE23", "pulses with slopes from a voltage and a current source", worst, 1e-9)
    record("PE23", "  energy balance", energy, 1e-9)
end
