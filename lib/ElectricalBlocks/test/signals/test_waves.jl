# Three-phase waves and stairs against the same waves from phasors and lists.

@testset "programmed three-phase wave" begin
    times = [0.02, 0.05, 0.05, 0.08, 0.08, 0.12]
    factors, changes = [1.0, 0.4, 0.7, 0.7, 1.0, 1.0], [0.0, 3.0, 3.0, -5.0, 0.0, 0.0]
    phases, disturbed = [0.0, 0.0, 0.5, 0.5, 0.5, 0.0], [0.0, 1.0, 1.0, 0.5, 0.0, 0.0]
    a, worst, jumps_missed = cispi(2 / 3), 0.0, 0
    "A list at the time t, on the side of a jump that `after` says."
    function value(list, t, after, shape)
        k = after ? searchsortedlast(times, t) : searchsortedfirst(times, t) - 1
        k == 0 && return list[1]
        k == length(times) && return list[end]
        shape == "steps" && return list[k]
        return list[k] +
               (list[k + 1] - list[k]) * (t - times[k]) / (times[k + 1] - times[k])
    end
    for shape in ("lines", "steps"), edges in (false, true)

        b = ProgrammedThreePhase(; amplitude = 230.0, frequency = 50.0, phase = 0.3, times,
            amplitude_factors = factors, frequency_changes = changes, phase_changes = phases,
            disturbance_factors = disturbed, shape, negative_sequence = 0.1, negative_phase = 0.7,
            zero_sequence = 0.05, zero_phase = -1.0, harmonic_orders = [5, 7, 9],
            harmonic_parts = [0.06, 0.04, 0.02], harmonic_phases = [0.1, 0.2, 0.3])
        r = simulate(["w" => b], [], 0.15; edges, maxstep = 1e-3)
        jumps_missed += count(t -> !any(q -> abs(q - t) < 1e-15, r.t), times)
        wave, angle_, frequency = r["w.phases"], r["w.angle"], r["w.frequency"]
        # The angle is summed up piece by piece, each with its mean frequency.
        for (k, t) in enumerate(r.t)
            any(q -> 0 < abs(t - q) < 1e-12, times) && continue          # just beside a jump
            marks = [0.0; filter(<(t), times); t]
            turns = sum(
                (q - p) *
                (100 + value(changes, p, true, shape) + value(changes, q, false, shape)) /
                2
                for (p, q) in zip(marks[1:(end - 1)], marks[2:end]);
                init = 0.0)
            w = 2pi * turns + 0.3 + value(phases, t, true, shape)
            size, d = 230value(factors, t, true, shape), value(disturbed, t, true, shape)
            # phasors: the positive sequence, the negative one, the zero one; harmonics turn as
            # their order says
            z = size * cis(w) .* [1, a^2, a] + d * size * 0.1cis(w + 0.7) .* [1, a, a^2] .+
                d * size * 0.05cis(w - 1) + d * size * 0.06cis(5w + 0.1) .* [1, a, a^2] +
                d * size * 0.04cis(7w + 0.2) .* [1, a^2, a] .+ d * size * 0.02cis(9w + 0.3)
            worst = max(
                worst, maximum(abs, wave[:, k] - real(z)) / 230, abs(angle_[k] - w),
                abs(frequency[k] - 50 - value(changes, t, true, shape)))
        end
    end
    record("SC30", "programmed three-phase wave against phasors", worst, 1e-11)
    record("SC30", "  points of the programme that a run has missed", jumps_missed, 0)
end

@testset "waves and measurements together" begin
    # What is set has to be what the measurements find.
    b = ProgrammedThreePhase(amplitude = 100.0, frequency = 60.0, negative_sequence = 0.08,
        negative_phase = 0.5, zero_sequence = 0.03, harmonic_orders = [5.0], harmonic_parts = [0.1])
    r = simulate(
        ["w" => b, "s" => SequenceMeasurement(frequency = 60.0),
            "s5" => SequenceMeasurement(frequency = 60.0, order = 5),
            "even" => ThreePhaseSine(amplitude = 7.0, frequency = 60.0,
                phase = 0.2, order = "a, c, b", offset = 1.0),
            "se" => SequenceMeasurement(frequency = 60.0)],
        ["w.phases" => "s.phases", "w.phases" => "s5.phases", "even.phases" => "se.phases"], 0.04)
    record("SC31", "sequences found in the programmed wave",
        max(maximum(abs, last(r, "s.amplitude") - [100, 8, 3]) / 100,
            maximum(abs, last(r, "s5.amplitude") - [0, 10, 0]) / 100, abs(last(r, "s.phase")[2] -
                                                                          0.5)), 1e-8)
    record("SC31", "  and in three sines in the other order",
        max(maximum(abs, last(r, "se.amplitude") - [0, 7, 0]) / 7, abs(last(r, "se.phase")[2] -
                                                                       0.2)), 1e-8)
end

@testset "stairs" begin
    worst, wrong = 0.0, 0
    lists = Dict(
        "stay" => [0, 1, 2, 3, 3, 3, 3, 3, 3], "begin again" => [0, 1, 2, 3, 0, 1, 2, 3, 0],
        "go back" => [0, 1, 2, 3, 2, 1, 0, 1, 2])
    for (afterwards, list) in lists, edges in (false, true), start in (0.0, 0.033)
        b = StairGenerator(; first_value = 5.0, step = -2.0, steps = 3,
            duration = 0.01, delay = 0.004, afterwards)
        r = simulate(["s" => b], [], 0.09; edges, start)
        v = r["s.value"]
        at(t) = 5.0 - 2list[max(0, floor(Int, (t - 0.004) / 0.01)) + 1]
        found = [r.t[k] for k in 2:length(v) if v[k] != v[k - 1]]
        wanted = [0.004 + 0.01k
                  for k in 1:8 if list[k + 1] != list[k] && 0.004 + 0.01k > start]
        worst = max(worst, distance(found, wanted))
        wrong += count(
            k -> all(q -> abs(r.t[k] - 0.004 - 0.01q) > 1e-12, 0:9) && v[k] != at(r.t[k]),
            eachindex(v))
    end
    record("SC32", "stairs: largest error of a step in s", worst, 1e-12)
    record("SC32", "  wrong values", wrong, 0)
    for (given, words) in ((:times => [1.0, 0.5], "cannot go back"),
        (:amplitude_factors => [1.0], "has 1 values"),
        (:harmonic_orders => [5.0], "same number of values"))
        @test_throws words ProgrammedThreePhase(; (given,)...)
    end
end
