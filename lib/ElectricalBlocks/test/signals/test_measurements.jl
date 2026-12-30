# Averages over a period against exact values.

part(p) = p - floor(p)
square(p) = part(p) < 0.5 ? 1.0 : -1.0
triangular(p) = 1 - 4abs(part(p) - 0.5)

@testset "sine, square and triangle" begin
    f, A, offset, late = 60.0, 3.0, 0.7, 0.13
    # RMS value without the mean, peak value of the fundamental, distortion; all for A = 1
    known = Dict(sinpi => (1 / sqrt(2), 1.0, 0.0),
        square => (1.0, 4 / pi, sqrt(pi^2 / 8 - 1)),
        triangular => (1 / sqrt(3), 8 / pi^2, sqrt(pi^4 / 96 - 1)))
    cases = [(shape, value..., parts, frequency_input)
             for (shape, value) in known, parts in (1, 4, 7),
    frequency_input in (false, true)]
    mean, rms_, distortion, sine = worst_of(cases) do shape, rms, first_, thd, parts,
    frequency_input
        wave(t) = offset +
                  A * (shape == sinpi ? sinpi(2(f * t - late)) : shape(f * t - late))
        kw = (; frequency = frequency_input ? 50.0 : f, frequency_input, parts)
        blocks = ["mean" => MovingAverage(; kw...), "rms" => RmsMeasurement(; kw...),
            "thd" => DistortionMeasurement(; kw...),
            "total" => DistortionMeasurement(; relative_to = "total", kw...)]
        inputs = Any["$(first(b)).signal" => wave for b in blocks]
        frequency_input &&
            append!(inputs, ["$(first(b)).frequency" => t -> f for b in blocks])
        local r = run_model(
            blocks, [], 2.6 / f; inputs, stops = [(k / 4 + late) / f for k in 0:10])
        # The harmonics are the root of a difference, so rounding shows with its root.
        found = max(abs(last(r, "thd.distortion") - thd),
            abs(last(r, "total.distortion") - thd / hypot(1, thd)))
        return (abs(last(r, "mean.mean") - offset) / A,
            max(abs(last(r, "rms.rms") - hypot(offset, A * rms)),
                abs(last(r, "thd.fundamental") - A * first_ / sqrt(2))) / A,
            shape == sinpi ? 0.0 : found, shape == sinpi ? found : 0.0)
    end
    record("SC17", "mean value of sine, square and triangle", mean, 1e-8)
    record("SC17", "  RMS values", rms_, 1e-8)
    record("SC17", "  distortion of square and triangle", distortion, 1e-7)
    record("SC17", "  distortion of a pure sine", sine, 1e-4)
    r = run_model(["thd" => DistortionMeasurement()], [], 0.05;
        inputs = ["thd.signal" => t -> 5sinpi(100t) + 0.05sinpi(700t + 0.3)])
    record("SC17", "  distortion of 1 %", abs(last(r, "thd.distortion") - 0.01), 1e-6)
end

@testset "a window that moves" begin
    # The mean value of t^2 over the last period, renewed at the end of each part and constant
    # between. Before the first period has passed: the setting, and "ready" is 0.
    f, parts, start, worst = 40.0, 5, 0.013, 0.0
    b = MovingAverage(; frequency = f, parts, initial = -7.0, channels = 2)
    for edges in (false, true)
        r = run_model(
            ["m" => b], [], 0.1; start, edges, inputs = ["m.signal" => t -> [t^2, 1 - t]])
        m, ready = r["m.mean"], r["m.ready"]
        for (k, t) in enumerate(r.t)
            n = floor(Int, (t - start) * f * parts + 1e-9)
            # a step that ends just before a renewal belongs to neither side
            abs((t - start) * f * parts - round((t - start) * f * parts)) < 1e-9 && continue
            @assert ready[k] == (n >= parts)
            e = start + n / (f * parts)
            wanted = n < parts ? (-7.0, -7.0) :
                     ((e^3 - (e - 1 / f)^3) / 3 * f, 1 - e + 1 / 2f)
            worst = max(worst, maximum(abs, m[:, k] .- wanted))
        end
    end
    record("SC18", "mean value of a parabola over the last period, at every moment", worst, 1e-11)
    # A frequency that rises: f(t) = 40 + 100 t turns 40 t + 50 t^2 times.
    turns(t) = 40t + 50t^2
    when(n) = (-40 + sqrt(1600 + 200n)) / 100
    b = MovingAverage(; frequency = 50.0, parts = 3, frequency_input = true)
    r = run_model(["m" => b], [], 0.2; inputs = [
        "m.signal" => identity, "m.frequency" => t -> 40 + 100t])
    n = floor(3turns(0.2)) / 3
    record("SC18", "  the same with a frequency that changes",
        abs(last(r, "m.mean") - (when(n) + when(n - 1)) / 2), 1e-9)
end

@testset "harmonics" begin
    f, start, worst = 50.0, 0.0037, 0.0
    content = [0 => (0.4, 0.0), 1 => (10.0, 0.6), 2 => (1.5, -2.0),
        5 => (2.0, 3.0), 7 => (0.3, -0.9)]
    for frequency_input in (false, true), parts in (1, 6)

        b = HarmonicMeasurement(; orders = first.(content), frequency = f, frequency_input, parts)
        since = frequency_input ? start : 0.0
        wave(t) = sum(A * cos(2pi * h * f * (t - since) + p) for (h, (A, p)) in content)
        inputs = Any["h.signal" => wave]
        frequency_input && push!(inputs, "h.frequency" => t -> f)
        r = run_model(["h" => b], [], 0.05; start, inputs)
        worst = max(
            worst, maximum(abs, last(r, "h.amplitude") - [q[2][1] for q in content]),
            maximum(abs, last(r, "h.phase") - [q[2][2] for q in content]))
    end
    record("SC19", "amplitudes and phases of five harmonics", worst, 1e-7)
    @test_throws "whole numbers" HarmonicMeasurement(orders = [1.0, 2.5])
    @test_throws "is empty" HarmonicMeasurement(orders = Float64[])
end

@testset "power" begin
    w, worst = 2pi * 50, 0.0
    # unequal phases with a third harmonic: amplitude and phase of voltage and current
    V = [(325.0, 0.0), (310.0, -2.2), (290.0, 2.0)]
    I = [(12.0, -0.5), (7.0, -2.0), (15.0, 1.0)]
    v3, i3 = 20.0, 3.0
    voltage(t) = [A * cos(w * t + p) + v3 * cos(3w * t + k) for (k, (A, p)) in enumerate(V)]
    current(t) = [A * cos(w * t + p) + i3 * cos(3w * t + k + 0.8)
                  for (k, (A, p)) in enumerate(I)]
    for n in (1, 3)
        pick(q) = n == 1 ? t -> q(t)[1] : q
        r = run_model(["p" => PowerMeasurement(phases = n)], [], 0.047;
            inputs = ["p.voltage" => pick(voltage), "p.current" => pick(current)])
        P = sum(V[k][1] * I[k][1] / 2 * cos(V[k][2] - I[k][2]) + v3 * i3 / 2 * cos(0.8)
        for k in 1:n)
        Q = sum(V[k][1] * I[k][1] / 2 * sin(V[k][2] - I[k][2]) for k in 1:n)
        S = sqrt(sum(V[k][1]^2 + v3^2 for k in 1:n) * sum(I[k][1]^2 + i3^2 for k in 1:n)) /
            2
        found = [last(r, "p.$q") for q in ("active", "reactive", "apparent")]
        worst = max(worst, maximum(abs, found - [P, Q, S]) / S, abs(last(r, "p.power_factor") -
                                                                    P / S))
    end
    record("SC20", "active, reactive, apparent power of unequal phases", worst, 1e-8)
    # The power of the instant, from the voltages between the phases. Its mean value is the
    # active power of the other block.
    r = run_model(
        [
            "now" => InstantaneousPower(), "mean" => MovingAverage(), "p" =>
                PowerMeasurement()],
        ["now.active" => "mean.signal"], 0.047;
        inputs = ["now.voltage" => voltage, "now.current" => current,
            "p.voltage" => voltage, "p.current" => current])
    worst, active, reactive, zero_ = 0.0, r["now.active"], r["now.reactive"], r["now.zero"]
    for (k, t) in enumerate(r.t)
        v, i = voltage(t), current(t)
        q = ((v[2] - v[3]) * i[1] + (v[3] - v[1]) * i[2] + (v[1] - v[2]) * i[3]) / sqrt(3)
        worst = max(worst, abs(active[k] - dot(v, i)), abs(reactive[k] - q),
            abs(zero_[k] - sum(v) * sum(i) / 3))
    end
    record("SC21", "power of the instant against another form, in W", worst, 1e-10)
    record("SC21", "  its mean value against the active power",
        abs(last(r, "mean.mean") - last(r, "p.active")) / last(r, "p.active"), 1e-9)
    # a coil takes reactive power
    coil = run_model(
        ["p" => PowerMeasurement(phases = 1), "now" => InstantaneousPower()], [], 0.041;
        inputs = ["p.voltage" => t -> cos(w * t), "p.current" => t -> sin(w * t),
            "now.voltage" => t -> cos.(w * t .- [0, 2pi / 3, 4pi / 3]),
            "now.current" => t -> sin.(w * t .- [0, 2pi / 3, 4pi / 3])])
    @test last(coil, "p.reactive") ≈ 0.5 && last(coil, "now.reactive") ≈ 1.5
end

@testset "sequences" begin
    w, worst, a = 2pi * 50, 0.0, cispi(2 / 3)
    positive, negative, zero_ = 230cis(0.4), 31cis(-2.5), 12cis(1.7)
    phasors = [positive + negative + zero_, a^2 * positive + a * negative + zero_,
        a * positive + a^2 * negative + zero_]
    for order in (1, 5)
        # with a mean value and another harmonic, which must not matter
        wave(t) = [real(p * cis(order * w * t)) + 5 + 9cos(3w * t + k)
                   for (k, p) in enumerate(phasors)]
        r = run_model(["s" => SequenceMeasurement(; order)], [], 0.047; inputs = ["s.phases" =>
            wave])
        found = last(r, "s.amplitude") .* cis.(last(r, "s.phase"))
        worst = max(worst, maximum(abs, found - [positive, negative, zero_]) / 230)
    end
    record("SC22", "positive, negative and zero sequence", worst, 1e-8)
end

"The voltage of a leg and that between two legs, from their gates. Rails at -1 and 1."
struct TwoLegs <: SignalBlock end
about(::Type{<:TwoLegs}) = TEXTS
inports(::TwoLegs) = [Port("gates"; size = (4,))]
outports(::TwoLegs) = [Port("leg"), Port("line")]
function outputs!(y, ::TwoLegs, x, z, u, t)
    y[1][] = 2u[1][1] - 1
    y[2][] = 2u[1][1] - 2u[1][3]
    return nothing
end

@testset "measured from switched voltages" begin
    f0, p, M = 50.0, 21, 0.8
    orders = [1, 2, 3, 19, 21, 23, 40, 41, 43]
    for sampling in ("natural", "once")
        r = run_model(
            ["pulses" => BridgeModulator(; phases = 2, frequency = p * f0, sampling),
                "legs" => TwoLegs(),
                "leg" => DistortionMeasurement(), "line" => RmsMeasurement(),
                "harmonics" => HarmonicMeasurement(orders = orders)],
            ["pulses.gates" => "legs.gates",
                "legs.leg" => "leg.signal", "legs.line" => "line.signal",
                "legs.leg" => "harmonics.signal"], 0.0401;
            inputs = ["pulses.reference" =>
                t -> [M * cospi(2 * f0 * t), M * cospi(2 * f0 * t - 2 / 3)]])
        series = [published(h, M, p, sampling) for h in orders]
        found = last(r, "harmonics.amplitude") .* cis.(last(r, "harmonics.phase"))
        record("SC23",
            "sampling $sampling: harmonics of a bridge, measured against the series",
            maximum(abs, found - series), 1e-8)
        # A leg has the RMS value 1, so its distortion follows from the fundamental alone.
        first_ = abs(series[1]) / sqrt(2)
        inside = [k for k in 2:length(r.t) if 0.02 < r.t[k] <= 0.04 + 1e-15]
        leg = r["legs.leg"]
        mean = f0 * sum((r.t[k] - r.t[k - 1]) * leg[k - 1] for k in inside)
        record("SC23", "  distortion of a leg",
            abs(last(r, "leg.distortion") - sqrt(1 - mean^2 - first_^2) / first_), 1e-8)
        # The voltage between the legs is 2 or 0 in size: its RMS value from the edges alone.
        line = r["legs.line"]
        on = sum(r.t[k] - r.t[k - 1] for k in inside if line[k - 1] != 0)
        record(
            "SC23", "  RMS value between two legs", abs(last(r, "line.rms") -
                                                        sqrt(4on * f0)), 1e-8)
    end
end

@testset "settings of the measurements" begin
    for T in (MovingAverage, RmsMeasurement, HarmonicMeasurement, DistortionMeasurement,
            PowerMeasurement, SequenceMeasurement), frequency_input in (false, true),
        parts in (1, 5)
        @test check(T(; frequency_input, parts))
    end
    @test check(MovingAverage(channels = 3)) && check(PowerMeasurement(phases = 1)) &&
          check(HarmonicMeasurement(orders = [0, 1, 5]))
    # nothing measured is not a number that looks like a result
    r = run_model(
        ["d" => DistortionMeasurement(), "p" => PowerMeasurement(phases = 1)], [], 0.05;
        inputs = ["d.signal" => t -> 0.0, "p.voltage" => t -> 0.0, "p.current" => t -> 0.0])
    @test last(r, "d.distortion") == 0 && last(r, "p.power_factor") == 0
end
