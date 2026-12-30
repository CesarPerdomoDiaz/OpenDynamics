# Controllers against the behaviour for which they were designed, and against recursions by hand.

"One sample of a block by itself: its outputs as a list. `z` becomes the next state."
function stepped!(b, z, u...)
    inputs = map(v -> fill(Float64(v)), u)
    y = Tuple(zeros(p.size) for p in outports(b))
    outputs!(y, b, Float64[], z, inputs, 0.0)
    next = copy(z)
    update!(next, b, Float64[], z, inputs, 0.0)
    z .= next
    return map(v -> length(v) == 1 ? v[1] : copy(v), y)
end

"A plant of the first order: T dy/dt = gain u + disturbance - y."
struct Plant <: SignalBlock
    gain::Float64
    time_constant::Float64
    disturbance::Float64
end
about(::Type{<:Plant}) = TEXTS
inports(::Plant) = [Port("in")]
outports(::Plant) = [Port("out")]
feedthrough(::Plant) = [false]
initial_continuous(::Plant) = [0.0]
outputs!(y, ::Plant, x, z, u, t) = (y[1][] = x[1]; nothing)
function derivatives!(dx, b::Plant, x, z, u, t)
    dx[1] = (b.gain * u[1][] + b.disturbance - x[1]) / b.time_constant
    return nothing
end

"A delay of whole samples."
struct Late <: SignalBlock
    period::Rational{Int}
    samples::Int
end
about(::Type{<:Late}) = TEXTS
inports(::Late) = [Port("in")]
outports(::Late) = [Port("out")]
feedthrough(::Late) = [false]
sample_time(b::Late) = b.period
initial_discrete(b::Late) = zeros(b.samples)
outputs!(y, ::Late, x, z, u, t) = (y[1][] = z[end]; nothing)
function update!(znext, ::Late, x, z, u, t)
    (znext[2:end] = z[1:(end - 1)]; znext[1] = u[1][]; nothing)
end

@testset "RST controller" begin
    # Pole placement by hand for y(k+1) = a y(k) + b u(k) with an integral part: the closed loop
    # shall have both poles at p, and the reference gets rid of one of them.
    f, T, K = 200.0, 0.05, 3.0
    a, p = exp(-1 / (f * T)), 0.8
    b = K * (1 - a)
    s = [(1 + a - 2p) / b, (p^2 - a) / b]
    q = [(1 - p) / b, -p * (1 - p) / b]
    c = RSTController(r = [1.0, -1.0], s = s, t = q, sampling_frequency = f)
    r = simulate(["c" => c, "p" => Plant(K, T, 0.0)],
        ["c.output" => "p.in", "p.out" => "c.measured"], 0.2;
        inputs = ["c.reference" => t -> 2.0])
    worst = maximum(0:40) do k
        abs(r["p.out"][findlast(t -> abs(t - k / f) < 1e-12, r.t)] - 2(1 - p^k))
    end
    record("SC39", "RST controller: a step against the poles it was designed for", worst, 1e-9)
    # a constant disturbance is removed by the integral part
    r = simulate(["c" => c, "p" => Plant(K, T, 1.5)],
        ["c.output" => "p.in", "p.out" => "c.measured"], 0.6;
        inputs = ["c.reference" => t -> 2.0])
    record("SC39", "  what is left of a constant disturbance", abs(last(r, "p.out") - 2), 1e-9)
    # with limits, a recovery polynomial and long polynomials: against the formula with all past
    # values in lists
    R, S, Q, A = [2.0, -1.0, 0.3, -0.2], [1.0, 0.5, -0.7, 0.1, 0.05], [0.8, -0.1],
    [0.5, -0.3, 0.05]
    c = RSTController(
        r = R, s = S, t = Q, recovery = A, lower_limit = -0.6, upper_limit = 0.9)
    z, worst, limited = copy(initial_discrete(c)), 0.0, 0
    refs, ys, us, raws = Float64[], Float64[], Float64[], Float64[]
    back(list, k) = k < length(list) ? list[end - k] : 0.0
    for k in 1:300
        push!(refs, 2sin(0.13k))
        push!(ys, cos(0.31k))
        # recovery v = T w - S y + (recovery - R) u, both made to begin with 1
        A1, R1 = A ./ A[1], R ./ R[1]
        older(P, list, j) = j < length(P) ? P[j + 1] * back(list, j - 1) : 0.0
        raw = sum(Q[j + 1] * back(refs, j) for j in 0:1) / R[1] -
              sum(S[j + 1] * back(ys, j) for j in 0:4) / R[1] +
              sum(older(A1, us, j) - older(R1, us, j) - older(A1, raws, j) for j in 1:4)
        push!(raws, raw)
        push!(us, clamp(raw, -0.6, 0.9))
        limited += raw != us[end]
        worst = max(worst, abs(stepped!(c, z, refs[end], ys[end])[1] - us[end]))
    end
    record("SC39", "  with limits, against equation 66 with lists", worst, 1e-12)
    @test 50 < limited < 250 && check(RSTController(calculation_delay = true))
    @test_throws "cannot be zero" RSTController(r = [0.0, 1.0])
    @test_throws "one to 9" RSTController(s = zeros(10))
end

@testset "Smith predictor" begin
    # With a perfect model the plant follows exactly as without its delay, only later.
    f, d, K, T, kp, ki = 1000.0, 37, 2.0, 0.08, 3.0, 40.0
    b = SmithPredictor(
        proportional_gain = kp, integral_gain = ki, model_gain = K, model_time_constant = T,
        delay_samples = d, lower_limit = -1.0, upper_limit = 1.2, sampling_frequency = f)
    # by hand: the plant without delay and a controller with limits
    a, y, integral, list = exp(-1 / (f * T)), 0.0, 0.0, Float64[]
    limited = 0
    for k in 0:400
        push!(list, y)
        raw = kp * (1 - y) + integral
        u = clamp(raw, -1.0, 1.2)
        limited += raw != u
        integral += ki / f * (1 - y + (u - raw) / kp)
        y = a * y + (1 - a) * K * u
    end
    r = simulate(["c" => b, "late" => Late(1 // 1000, d), "p" => Plant(K, T, 0.0)],
        ["c.output" => "late.in", "late.out" => "p.in", "p.out" => "c.measured"], 0.4; inputs = ["c.reference" =>
            t -> 1.0])
    worst = maximum(0:400) do k
        i = findlast(t -> abs(t - k / f) < 1e-12, r.t)
        max(abs(r["p.out"][i] - (k < d ? 0.0 : list[k - d + 1])), abs(r["c.predicted"][i] -
                                                                      list[k + 1]))
    end
    record("SC40", "Smith predictor: the plant against itself without delay", worst, 1e-9)
    @test limited > 3
    # the same controller without the model swings more and more
    r = simulate(
        [
            "c" => RSTController(r = [1.0, -1.0], s = [kp + ki / f, -kp],
                t = [kp + ki / f, -kp], sampling_frequency = f),
            "late" => Late(1 // 1000, d), "p" => Plant(K, T, 0.0)],
        ["c.output" => "late.in", "late.out" => "p.in", "p.out" => "c.measured"], 0.8; inputs = ["c.reference" =>
            t -> 1.0])
    @test maximum(abs, r["p.out"]) > 10
    # a disturbance is removed, although the model does not know it
    r = simulate(["c" => b, "late" => Late(1 // 1000, d), "p" => Plant(K, T, 0.5)],
        ["c.output" => "late.in", "late.out" => "p.in", "p.out" => "c.measured"], 2.0; inputs = ["c.reference" =>
            t -> 1.0])
    record("SC40", "  what is left of a constant disturbance", abs(last(r, "p.out") - 1), 1e-9)
    @test check(SmithPredictor(delay_samples = 0))
end

@testset "adaptive controller" begin
    # dy/dt = -a y + b u + d is not known. The gains that make it equal to the model are.
    a, b, d, T, rate = 1.5, 4.0, 0.6, 0.2, 6.0
    wanted(t) = sinpi(0.5t) > 0 ? 1.0 : -0.6
    "Runge-Kutta steps of the whole loop in continuous time, a form of its own."
    function continuous(stop, h)
        rates(s, r) = (y = s[1]; m = s[2]; e = y - m;
            [-a * y + b * (s[3] * r - s[4] * y + s[5]) + d,
                (r - m) / T, -rate * e * r, rate * e * y, -rate * e])
        s = zeros(5)
        for k in 0:(round(Int, stop / h) - 1)
            r = wanted((k + 0.5) * h)
            q1 = rates(s, r)
            q2 = rates(s + h / 2 * q1, r)
            q3 = rates(s + h / 2 * q2, r)
            s += h / 6 * (q1 + 2q2 + 2q3 + rates(s + h * q3, r))
        end
        return s
    end
    "The same loop with the sampled block and the exact answer of the plant from sample to sample."
    function sampled(stop, f)
        c = AdaptiveController(model_time_constant = T, adaptation = rate,
            offset_adaptation = rate, sampling_frequency = f)
        z, y, q = copy(initial_discrete(c)), 0.0, exp(-a / f)
        for k in 0:(round(Int, stop * f) - 1)
            u = stepped!(c, z, wanted((k + 0.5) / f), y)[1]
            y = q * y + (1 - q) / a * (b * u + d)
        end
        return [y; z]
    end
    # The error of the sampled loop falls with its period. Two of them give the value for none.
    exact = continuous(3.0, 1e-3)
    one_, two = sampled(3.0, 1000.0), sampled(3.0, 2000.0)
    record(
        "SC41", "adaptive controller at 1 kHz against continuous time", maximum(abs, one_ -
                                                                                     exact), 2e-2)
    record("SC41", "  carried on to endless sampling", maximum(abs, 2two - one_ - exact), 1e-4)
    # The gains with which plant and model agree at every sample
    q, p = exp(-a / 1000), exp(-1 / (1000T))
    ideal = [(1 - p) / (1 - q) * a / b, (q - p) / (1 - q) * a / b, -d / b]
    final = sampled(300.0, 1000.0)
    record(
        "SC41", "  gains after 300 s against those that fit exactly", maximum(abs, final[3:5] -
                                                                                   ideal), 1e-6)
    # together with a plant in the simulator: the error dies away
    c = AdaptiveController(model_time_constant = T, adaptation = 30.0,
        offset_adaptation = 30.0, sampling_frequency = 500.0)
    r = simulate(["c" => c, "p" => Plant(b / a, 1 / a, d / a)],
        ["c.output" => "p.in", "p.out" => "c.measured"], 60.0;
        inputs = ["c.reference" => wanted], stops = 0:2:60)
    # Between the samples the model is held while the plant moves, so only samples count.
    out, model = r["p.out"], r["c.model"]
    at = Dict(round(Int, 500t) => k
    for (k, t) in enumerate(r.t) if abs(500t - round(500t)) < 1e-9)
    off(range_) = maximum(n -> abs(out[at[n]] - model[at[n]]), range_)
    record("SC41", "  error at the samples of the last 4 s, relative to the first",
        off(28_000:30_000) / off(0:2000), 1e-5)
    # nothing is adjusted at a limit or within the dead zone
    for kw in ((; upper_limit = 0.1), (; dead_zone = 0.5))
        c = AdaptiveController(; reference_gain = 1.0, kw...)
        z = copy(initial_discrete(c))
        stepped!(c, z, 1.0, 0.3)
        @test z[2:4] == [1.0, 0.0, 0.0]
    end
end

"A mass that a force pushes, with a disturbance that nobody knows."
struct Mass <: SignalBlock end
about(::Type{<:Mass}) = TEXTS
inports(::Mass) = [Port("force"), Port("disturbance")]
outports(::Mass) = [Port("error"), Port("rate")]       # reference zero, less place and speed
feedthrough(::Mass) = [false, false]
initial_continuous(::Mass) = [-1.0, 0.0]
outputs!(y, ::Mass, x, z, u, t) = (y[1][] = -x[1]; y[2][] = -x[2]; nothing)
derivatives!(dx, ::Mass, x, z, u, t) = (dx[1] = x[2]; dx[2] = u[1][] + u[2][]; nothing)

@testset "sliding mode controller" begin
    slope, k = 4.0, 10.0
    run_(b, disturbance, stop) = simulate(["c" => b, "m" => Mass()],
        ["m.error" => "c.error", "m.rate" => "c.rate", "c.output" => "m.force"], stop;
        inputs = ["m.disturbance" => disturbance, "c.known" => t -> 0.0])
    b = SlidingModeController(; slope, switching_gain = k, sampling_frequency = 20e3)
    # Until the line is reached, s falls evenly from slope * 1 with the rate k + d. The error
    # follows from de/dt + slope e = s.
    d = 3.0
    reach = slope / (k + d)
    r = run_(b, t -> t < 1 ? d : -2.0 + sin(30t), 2.5)
    s, e = r["c.distance"], r["m.error"]
    first_ = r.t[findfirst(k -> s[k] <= 0, eachindex(s))]
    record("SC42", "time until the line is reached, in s", abs(first_ - reach), 1e-4)
    # On the line the error dies away as if there were no disturbance.
    B = -(k + d) / slope
    A = (slope - B) / slope
    e0, i = A + B * reach + (1 - A) * exp(-slope * reach),
    findall(t -> reach + 0.01 < t, r.t)
    record("SC42", "  error on the line against exp(-slope t)",
        maximum(j -> abs(e[j] - e0 * exp(-slope * (r.t[j] - reach))), i), 1e-3)
    # With a boundary layer it comes to rest where the proportional part cancels the disturbance.
    layer = 0.05
    b = SlidingModeController(; slope, switching_gain = k, boundary_layer = layer)
    r = run_(b, t -> d, 6.0)
    record(
        "SC42", "  distance at rest in the boundary layer", abs(last(r, "c.distance") +
                                                                layer * d / k), 1e-9)
    record("SC42", "  error at rest", abs(last(r, "m.error") + layer * d / k / slope), 1e-9)
    # without the rate as an input: the difference of two samples, 0 at the first
    b = SlidingModeController(rate_input = false, plant_gain = 2.0, slope = 2.0,
        boundary_layer = 100.0, switching_gain = 100.0,
        linear_gain = 0.5, sampling_frequency = 10.0)
    z = copy(initial_discrete(b))
    @test all(isapprox.(stepped!(b, z, 3.0, 1.0), ((1 + 1.5 * 6) / 2, 6.0)))
    @test all(isapprox.(stepped!(b, z, 3.5, 1.0), ((1 + 2 * 5 + 1.5 * 12) / 2, 12.0)))
    for rate_input in (false, true), calculation_delay in (false, true)

        @test check(SlidingModeController(; rate_input, calculation_delay))
    end
    @test_throws "has to be above" SlidingModeController(lower_limit = 1.0, upper_limit = 0.0)
end
