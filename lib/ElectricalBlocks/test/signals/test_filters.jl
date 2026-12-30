# Filters with a signal for their frequency, and integrators for angles, against exact solutions.

@testset "low-pass filter with variable time constant" begin
    # A step while the time constant grows, T(t) = T0 + c t: 1 - (T0/T(t))^(1/c)
    T0, c = 0.01, 0.4
    r = simulate(["f" => VariableLowPass()], [], 0.1;
        inputs = ["f.signal" => t -> 1.0, "f.time_constant" => t -> T0 + c * t])
    worst = maximum(k -> abs(r["f.filtered"][k] - 1 + (T0 / (T0 + c * r.t[k]))^(1 / c)), eachindex(r.t))
    record("SC36", "low-pass filter while its time constant grows", worst, 1e-8)
    # The sampled filter has to agree with the continuous one whose inputs are held.
    f, wave, slow = 1000.0, t -> sin(80t) + 0.3, t -> 0.01 + 0.008sin(130t)
    ticks = (0:100) ./ f
    held(g) = t -> g(ticks[searchsortedlast(ticks, t)])
    r = simulate(
        ["s" => SampledLowPass(sampling_frequency = f, initial = 0.2),
            "c" => VariableLowPass(initial = 0.2)],
        [],
        0.1;
        inputs = ["s.signal" => wave, "s.time_constant" => slow,
            "c.signal" => held(wave), "c.time_constant" => held(slow)],
        stops = ticks[2:end])
    at = [findlast(t -> abs(t - k / f) < 1e-12, r.t) for k in 1:100]
    record("SC36", "  sampled against continuous with held inputs",
        maximum(k -> abs(r["s.filtered"][k] - r["c.filtered"][k]), at), 1e-9)
end

@testset "second-order filter with variable frequency" begin
    kinds = ["low", "high", "band", "all but a band"]
    # The gain and the phase at some frequencies, as the block for harmonics finds them
    d, w0, worst = 0.4, 2pi * 100, 0.0
    exact(kind, s) = (kind == "low" ? w0^2 :
                      kind == "high" ? s^2 : kind == "band" ? 2d * w0 * s : s^2 + w0^2) /
                     (s^2 + 2d * w0 * s + w0^2)
    cases = [(kind, f) for kind in kinds, f in (30.0, 100.0, 170.0)]
    worst = worst_of(cases) do kind, f
        r = simulate(
            ["f" => VariableSecondOrderFilter(passes = kind, damping = d),
                "h" => HarmonicMeasurement(frequency = f)],
            ["f.filtered" => "h.signal"], ceil(0.1f) / f + 1 / f;
            inputs = ["f.signal" => t -> cospi(2f * t), "f.frequency" => t -> 100.0])
        return abs(last(r, "h.amplitude") * cis(last(r, "h.phase")) -
                   exact(kind, 2im * pi * f))
    end
    record("SC37", "four kinds of filters: gain and phase at three frequencies", worst, 1e-6)
    # A step while the frequency rises. Both integrators keep step with it, so the answer is that of
    # a fixed filter after the same number of turns.
    turns(t) = 20t + 400t^2
    r = simulate(["f" => VariableSecondOrderFilter(damping = d)], [], 0.1;
        inputs = ["f.signal" => t -> 1.0, "f.frequency" => t -> 20 + 800t])
    q = sqrt(1 - d^2)
    worst = maximum(eachindex(r.t)) do k
        a = 2pi * turns(r.t[k])
        abs(r["f.filtered"][k] - 1 + exp(-d * a) * (cos(q * a) + d / q * sin(q * a)))
    end
    record("SC37", "  a step while the frequency rises", worst, 1e-8)
end

@testset "wrapped integrators" begin
    # speeds that go forward and back, and the exact integral
    speed(t) = 900cos(40t) + 200
    whole(t) = 900 / 40 * sin(40t) + 200t + 1.0
    r = simulate(["a" => WrappedIntegrator(lower = -pi, upper = pi, initial = 1.0)],
        [], 0.3; inputs = ["a.rate" => speed])
    v = r["a.value"]
    record("SC38", "wrapped integrator against the exact integral",
        maximum(k -> abs(rem2pi(v[k] - whole(r.t[k]), RoundNearest)), eachindex(v)), 1e-8)
    record("SC38", "  how far it leaves its range", max(maximum(v) - pi, -pi - minimum(v), 0.0), 1e-8)
    # In steps: a straight line is exact with trapezoids, and both rectangles are off by half a step.
    f, worst = 2000.0, 0.0
    for (method, side) in (("forward", -0.5), ("backward", 0.5), ("trapezoid", 0.0))
        r = simulate(
            ["a" =>
                SampledWrappedIntegrator(; method, sampling_frequency = f, lower = -1.0, upper = 2.0)],
            [],
            0.2;
            inputs = ["a.rate" => t -> 700t - 40])
        for k in 0:399
            t = k / f
            i = findlast(q -> abs(q - t) < 1e-12, r.t)
            e = r["a.value"][i] - (350t^2 - 40t + side * 700t / f)
            worst = max(worst, abs(e - 3round(e / 3)))
        end
    end
    record("SC38", "  sampled, three rules against their exact sums", worst, 1e-11)
    @test_throws "outside the range" WrappedIntegrator(initial = 7.0)
    @test_throws "has to be above" SampledWrappedIntegrator(upper = -1.0)
    for method in ("forward", "backward", "trapezoid")
        @test check(SampledWrappedIntegrator(; method))
    end
    for passes in ("low", "high", "band", "all but a band")
        @test check(VariableSecondOrderFilter(; passes))
    end
end
