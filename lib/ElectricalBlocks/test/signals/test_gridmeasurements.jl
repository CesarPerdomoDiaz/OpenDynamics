# Phasors against exact signals, and impedances against those of the parts.

"""
The reports of a phasor measurement for phases given as functions of time: for each the moment that
it belongs to, amplitude, angle, frequency and rate.
"""
function reports(b, phases, stop)
    T, z, y = 1 / (b.frequency * b.samples), copy(initial_discrete(b)),
    Tuple(zeros(p.size) for p in outports(b))
    list, last_ = Vector{Float64}[], fill(NaN, 4)
    for n in 0:round(Int, stop / T)
        t = n * T
        outputs!(y, b, Float64[], z, (phases(t),), t)
        now = [v[] for v in y]
        if now[5] == 1 && now[1:4] != last_
            push!(list, [t - (1 + b.periods) / b.frequency; now[1:4]])
            last_ = now[1:4]
        end
        next = copy(z)
        update!(next, b, Float64[], z, (phases(t),), t)
        z = next
    end
    return list
end
"The same by hand: each phase by itself, then the positive sequence, all from the definition."
function phasor_by_hand(phases, t, f0, N)
    a, T = cispi(2 / 3), 1 / (f0 * N)
    X = [sum((N - abs(k)) / N^2 * 2phases(t + k * T)[p] * cispi(-2 * f0 * (t + k * T))
         for k in (1 - N):(N - 1)) for p in 1:3]
    return (X[1] + a * X[2] + a^2 * X[3]) / 3
end
turns_off(x) = abs(rem2pi(x, RoundNearest))

@testset "phasor measurement" begin
    f0, N, A = 50.0, 32, 100.0
    # Rated frequency, with a negative sequence, a common part, harmonics and an offset
    dirty(t) = three(100pi * t + 0.4, A) + 20three(-100pi * t + 1, 1.0) +
               8three(-500pi * t, 1.0) +
               6three(700pi * t + 2, 1.0) .+ 5cos(300pi * t) .+ 3
    q = reports(PhasorMeasurement(), dirty, 0.3)
    record("SC48", "phasor in a dirty grid of the rated frequency",
        maximum(
            r -> max(abs(r[2] - A) / A, turns_off(r[3] - 0.4), abs(r[4] - 50), abs(r[5]) /
                                                                               100), q), 1e-11)
    @test length(q) >= 1
    # Other frequencies: amplitude, angle and frequency stay exact
    worst = 0.0
    for f in (45.0, 49.3, 52.0), periods in (1, 2), samples in (16, 48)
        q = reports(PhasorMeasurement(; samples, periods), t -> three(2pi * f * t + 0.4, A), 0.4)
        worst = max(worst,
            maximum(
                r -> max(abs(r[2] - A) / A, turns_off(r[3] - 0.4 - 2pi * (f - 50) * r[1]),
                    abs(r[4] - f), abs(r[5]) / 100),
                q))
    end
    record("SC48", "  between 45 and 55 Hz", worst, 1e-11)
    # A ramp of 1 Hz/s around the rated frequency. The limits of the standard, as the article quotes
    # them, are 1 % for the vector and 0.01 Hz.
    ramp(t) = 2pi * (49t + t^2 / 2)
    q = reports(PhasorMeasurement(), t -> three(ramp(t), A), 2.0)
    vector(r, w) = abs(r[2] / A * cis(r[3]) - cis(w - 100pi * r[1]))
    record("SC48", "  ramp of the frequency: error of the vector", maximum(r -> vector(r, ramp(r[1])), q), 1e-3)
    record("SC48", "  ramp of the frequency: error of the frequency in Hz",
        maximum(r -> abs(r[4] - 49 - r[1]), q), 1e-5)
    record(
        "SC48", "  ramp of the frequency: error of its rate in Hz/s", maximum(
            r -> abs(r[5] -
                     1), q), 1e-3)
    # Modulation of amplitude and angle with 2 Hz, against the definition worked out for each phase
    wave(t) = three(100pi * t + 0.1cos(4pi * t + 1), A * (1 + 0.1cos(4pi * t)))
    q = reports(PhasorMeasurement(), wave, 1.0)
    gain(f) = (sinpi((f - 50) / 50) / (32sinpi((f - 50) / 1600)))^2
    record("SC49", "modulation of 2 Hz, against the definition for each phase",
        maximum(
            r -> (X = phasor_by_hand(wave, r[1], f0, N);
                abs(r[2] * (r[4] == 50 ? 1.0 : gain(r[4])) * cis(r[3]) - X) / A),
            q), 1e-11)
    record("SC49", "  against the signal itself",
        maximum(
            r -> abs(r[2] * cis(r[3]) / A -
                     (1 + 0.1cos(4pi * r[1])) * cis(0.1cos(4pi * r[1] + 1))), q), 1e-2)
    # A step of the angle by 10 degrees: only reports whose two periods contain it can be wrong.
    step_at = 0.2013
    q = reports(PhasorMeasurement(), t -> three(100pi * t + (t >= step_at ? pi / 18 : 0.0), A), 0.5)
    right(r) = turns_off(r[3] - (r[1] >= step_at ? pi / 18 : 0.0)) < 1e-11 &&
               abs(r[2] / A - 1) < 1e-11
    record("SC49", "  step of the angle: wrong phasors more than two periods away",
        count(r -> !right(r) && abs(r[1] - step_at) > 0.04, q), 0)
    # in the simulator, with a programmed wave and a sampled block beside it
    r = simulate(
        [
            "w" =>
                ProgrammedThreePhase(amplitude = A, times = [0.0], frequency_changes = [0.8]),
            "p" => PhasorMeasurement(initial = -1.0)],
        ["w.phases" => "p.phases"], 0.3)
    record("SC49", "  in a run with a programmed wave of 50.8 Hz",
        max(abs(last(r, "p.frequency") - 50.8), abs(last(r, "p.amplitude") / A - 1)), 1e-9)
    @test r["p.amplitude"][1] == -1 && r["p.ready"][1] == 0
end

@testset "impedance scan" begin
    # A grid behind a coil, a cable and a load, by hand in axes that turn
    (; R, L, C, G), w = SCANNED_GRID, GRID
    J, E = [0.0 -1; 1 0], [1.0 0; 0 1]
    impedance(s) = inv(inv((R + s * L) * E + w * L * J) + (G + s * C) * E + w * C * J)
    frequencies, r = SCANNED, fetch(LONG.impedance)
    found(name) = complex.(last(r, "$name.resistance"), last(r, "$name.reactance"))
    A = [1 im; 1 -im]
    direct = reduce(hcat, vec(impedance(2im * pi * f)) for f in frequencies)
    sequences_ = reduce(hcat, vec(A * impedance(2im * pi * f) / A) for f in frequencies)
    record("SC50", "impedance in d and q at three frequencies, relative",
        maximum(abs, found("dq") - direct) / maximum(abs, direct), 1e-6)
    record(
        "SC50", "  by sequences", maximum(abs, found("pn") - sequences_) /
                                  maximum(abs, direct), 1e-6)
    # what the forward sequence sees is the impedance of one phase at f + 50 Hz
    phase(s) = 1 / (1 / (R + s * L) + G + s * C)
    record("SC50", "  forward sequence against one phase at f + 50 Hz",
        maximum(k -> abs(found("pn")[1, k] - phase(2im * pi * (frequencies[k] + 50))), 1:3) /
        maximum(abs, direct), 1e-6)
    @test last(r, "dq.finished") == 3 && all(==(0), last(r, "dq.disturbance"))
    @test all(iszero, r["dq.disturbance"][:, r.t .< 0.05])
    @test_throws "a whole number of times" ImpedanceScan(frequencies = [12.0])
end
