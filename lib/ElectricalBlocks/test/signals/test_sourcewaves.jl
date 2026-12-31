# The waves of sources against their formulas, at every corner, and as sources in a circuit.

"Straight lines through points, the last value after a jump."
function through(points, t)
    k = findlast(p -> p[1] <= t, points)
    k === nothing && return points[1][2]
    k == length(points) && return points[end][2]
    (t0, v0), (t1, v1) = points[k], points[k + 1]
    return v0 + (v1 - v0) * (t - t0) / (t1 - t0)
end
"Each wave: its settings, its formula as the manual of ngspice has it, and its corners."
const BYFORMULA = [
    ((; wave = "constant", offset = -4.0), t -> -4.0, Float64[]),
    (
        (; wave = "sine", offset = 1.0, amplitude = 5.0,
            frequency = 700.0, delay = 1e-3, damping = 300.0, phase = 0.5),
        t -> 1 + 5sin(0.5 + 1400pi * max(t - 1e-3, 0)) * exp(-300max(t - 1e-3, 0)), [1e-3]),
    (
        (; wave = "pulse", offset = -1.0, amplitude = 6.0, delay = 3e-4,
            rise_time = 2e-4, fall_time = 4e-4, width = 5e-4, period = 2.3e-3),
        t -> through([(0.0, -1.0), (2e-4, 5.0), (7e-4, 5.0), (1.1e-3, -1.0)],
            t < 3e-4 ? -1.0 : mod(t - 3e-4, 2.3e-3)),
        [3e-4 + n * 2.3e-3 + q for n in 0:4 for q in (0, 2e-4, 7e-4, 1.1e-3)]),
    # jumps, and pulses that touch
    (
        (; wave = "pulse", offset = 2.0, amplitude = -3.0, rise_time = 0.0,
            fall_time = 0.0, width = 1e-3, period = 1.5e-3),
        t -> mod(t, 1.5e-3) < 1e-3 ? -1.0 : 2.0, [n * 1.5e-3 + q for n in 0:6
                                                  for q in (0, 1e-3)]),
    (
        (; wave = "exponential", offset = 1.0, amplitude = 4.0, delay = 5e-4,
            width = 3e-3, rise_time_constant = 8e-4, fall_time_constant = 1.5e-3),
        t -> 1 + (t > 5e-4) * 4 * (1 - exp(-(t - 5e-4) / 8e-4)) -
             (t > 3.5e-3) * 4 * (1 - exp(-(t - 3.5e-3) / 1.5e-3)), [5e-4, 3.5e-3]),
    (
        (; wave = "points", times = [1e-3, 2e-3, 2e-3, 4e-3],
            values = [1.0, 6.0, -2.0, 3.0], delay = 2e-4, period = 5e-3),
        t -> (s = t < 2e-4 ? 0.0 : mod(t - 2e-4, 5e-3);
            s < 1e-3 ? 1.0 :
            through([(1e-3, 1.0), (2e-3, 6.0), (2e-3, -2.0), (4e-3, 3.0)], s)),
        [2e-4 + n * 5e-3 + q for n in 0:1 for q in (0, 1e-3, 2e-3, 4e-3) if n + q > 0]),
    (
        (; wave = "frequency modulation", offset = 1.0,
            amplitude = 5.0, frequency = 900.0, modulation_index = 4.0,
            modulation_frequency = 150.0, phase = 0.3, modulation_phase = -1.0),
        t -> 1 + 5sin(0.3 + 1800pi * t + 4sin(300pi * t - 1)), Float64[])]

@testset "waves of sources" begin
    worst, missed, stop = 0.0, 0, 9.7e-3
    for (kw, formula, edges_) in BYFORMULA, edges in (false, true), start in (0.0, 1.7e-3)
        r = simulate(["w" => SourceWave(; kw...)], [], stop; edges, start, maxstep = 4e-4)
        w = r["w.wave"]
        inside = filter(t -> start < t < stop, edges_)
        # Every corner has to be a point of the run.
        missed += count(t -> !any(q -> abs(q - t) < 1e-15, r.t), inside)
        for (k, t) in enumerate(r.t)
            any(q -> abs(q - t) < 1e-12, edges_) && continue
            worst = max(worst, abs(w[k] - formula(t)))
        end
    end
    record("SC53", "seven waves against their formulas", worst, 1e-11)
    record("SC53", "  corners that a run has missed", missed, 0)
    for (given, words) in ((; wave = "pulse", period = 1e-4) => "ends before the wave",
        (; wave = "points", times = [1.0]) => "same number",
        (; wave = "points", times = [1.0, 0.0]) => "cannot go back")
        @test_throws words SourceWave(; given...)
        @test_throws words WaveVoltageSource(; given...)
    end
end

"The voltage of a capacitor that a source charges through a resistor: its integral, piece by piece."
function charged(formula, corners_, tau, stop)
    marks = unique([0.0; sort(filter(t -> 0 < t < stop, corners_)); stop])
    return sum(zip(marks[1:(end - 1)], marks[2:end])) do (a, b)
        n = 4000                                   # Simpson, on each smooth piece
        h, inner = (b - a) / 2n, 1e-13 * (b - a)
        function f(k)
            (t = clamp(a + k * h, a + inner, b - inner);
                formula(t) * exp(-(stop - t) / tau) / tau)
        end
        h / 3 *
        (f(0) + f(2n) + 4sum(f(k) for k in 1:2:(2n - 1)) + 2sum(f(k) for k in 2:2:(2n - 2)))
    end
end

@testset "sources with a wave in a circuit" begin
    R, C, stop, worst, energy = 1e3, 1e-6, 9.7e-3, 0.0, 0.0
    for (kw, formula, edges_) in BYFORMULA, edges in (false, true)
        # the same voltage at the capacitor in both ways: a voltage in series, a current side by side
        small = (; kw...,
            (k => getfield(kw, k) / R
            for k in (:offset, :amplitude, :values) if haskey(kw, k))...)
        q = Circuit()
        for (name, block) in ("v" => WaveVoltageSource(; kw...), "r1" => Resistor(R), "c1" =>
            Capacitor(C),
            "i" => WaveCurrentSource(; small...), "r2" => Resistor(R), "c2" => Capacitor(C))
            place!(q, name, block)
        end
        join!(q, "v.p", "r1.p")
        join!(q, "r1.n", "c1.p")
        join!(q, "i.n", "r2.p", "c2.p")
        ground!(q, "v.n", "c1.n", "i.p", "r2.n", "c2.n")
        c = CircuitBlock(q; outputs = (
            "c1.voltage", "c2.voltage", "v.voltage", "i.current"))
        r = simulate(["c" => c], [], stop; edges)
        exact = charged(formula, edges_, R * C, stop)
        worst = max(worst, abs(last(r, "c.c1_voltage") - exact), abs(last(r, "c.c2_voltage") -
                                                                     exact))
        energy = max(energy, r.energy["c"])
        @test isempty(inports(c)) && last(r, "c.v_voltage") ≈ formula(stop) &&
              last(r, "c.i_current") ≈ formula(stop) / R
    end
    record("SC54", "a capacitor charged by each wave, voltage and current source", worst, 1e-8)
    record("SC54", "  energy balance", energy, 1e-9)
    b = WaveCurrentSource(; wave = "points", times = [0.0, 1.0], values = [2.0, 3.0])
    @test ElectricalBlocks.setting_values(b)[1] == ("wave" => "points") &&
          b.inside.values == [2.0, 3.0]
end
