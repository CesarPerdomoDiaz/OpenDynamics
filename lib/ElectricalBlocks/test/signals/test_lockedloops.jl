# Phase-locked loops against the linear model of the loop, and in a disturbed grid.

const GRID = 2pi * 50
three(angle, A = 1.0) = [A * cos(angle - 2pi * k / 3) for k in 0:2]
"Grid angle less estimated angle at every moment after t0."
function angle_errors(r, name, angle, t0)
    est = r[name]
    return [(t, rem2pi(angle(t) - est[k], RoundNearest))
            for (k, t) in enumerate(r.t) if t >= t0]
end
"A grid that jumps at t0: its angle by `phase`, its speed by `speed`."
jumping(t0, phase, speed) = t -> GRID * t + (t >= t0 ? phase + speed * (t - t0) : 0.0)

@testset "small jumps without the filter" begin
    # s^2 + 2 d wn s + wn^2 with the damping d: the error after a jump, in closed form
    t0 = 0.01
    cases = [(wn, d, phase, speed, A)
             for (wn, d) in ((100.0, 0.7), (250.0, 0.4)),
    (phase, speed) in ((1e-3, 0.0), (0.0, 0.05)), A in (1.0, 325.0)]
    worst = worst_of(cases) do wn, d, phase, speed, A
        b = PhaseLockedLoop(filter = false, natural_frequency = wn, damping = d, smallest_amplitude = 0.1)
        grid = jumping(t0, phase, speed)
        r = run_model(["pll" => b], [], t0 + 8 / (d * wn); stops = [t0],
            inputs = ["pll.voltage" => t -> three(grid(t), A)])
        s, w = d * wn, wn * sqrt(1 - d^2)
        exact(t) = exp(-s * t) *
                   (phase * (cos(w * t) - s / w * sin(w * t)) + speed / w * sin(w * t))
        scale = phase + speed / wn
        # the first point at t0 lies before the jump
        errors = angle_errors(r, "pll.angle", grid, t0 + 1e-9)
        return max(maximum(q -> abs(q[2] - exact(q[1] - t0)), errors) / scale,
            abs(last(r, "pll.frequency") - (GRID + speed) / 2pi) / 50)
    end
    record("SC24", "small jumps of phase and frequency against the linear model", worst, 1e-3)
end

"""
The loop with its filter, seen from axes that turn with the grid. There nothing turns any more,
so it is linear for small deviations. `y`: both outputs of the filter as complex numbers, the
estimated angle less that of the grid, and the estimated speed less that of the grid.
"""
function turning_model(y, w, wn, d, gain)
    follow, late, angle, speed = complex(y[1], y[2]), complex(y[3], y[4]), y[5], y[6]
    tuned = w + speed
    positive = (follow + im * late) / 2
    off = imag(positive * cis(-angle)) / abs(positive)
    df = tuned * (gain * (1 - follow) - late) - im * w * follow
    dl = tuned * follow - im * w * late
    return [real(df), imag(df), real(dl), imag(dl), speed + 2d * wn * off, wn^2 * off]
end
"The estimated angle at the times ts after a jump, from the linear model."
function linear_answer(ts, phase, speed, wn, d, gain)
    w, rest = GRID + speed, [1.0, 0, 0, -1, 0, 0]
    h = 1e-6
    A = reduce(hcat,
        (turning_model(rest + h * e, w, wn, d, gain) -
         turning_model(rest - h * e, w, wn, d, gain)) / 2h
        for e in eachcol(Matrix(1.0I, 6, 6)))
    # before the jump everything stood still in axes that lag by `phase`
    turn = cis(-phase)
    before = [real(turn), imag(turn), real(-im * turn), imag(-im * turn), -phase, -speed]
    return [(exp(A * t) * (before - rest))[5] for t in ts]
end

@testset "small jumps with the filter" begin
    t0 = 1.0         # long enough for the slower of the two loops to lock first
    cases = [(jump..., loop...)
             for jump in ((1e-4, 0.0), (0.0, 1e-2)), loop in ((100.0, 1.4), (60.0, 0.9))]
    worst = worst_of(cases) do phase, speed, wn, gain
        grid = jumping(t0, phase, speed)
        b = PhaseLockedLoop(natural_frequency = wn, filter_gain = gain)
        r = run_model(["pll" => b], [], t0 + 0.15; stops = [t0],
            inputs = ["pll.voltage" => t -> three(grid(t), 325.0)])
        found = angle_errors(r, "pll.angle", grid, t0 + 1e-9)[1:5:end]
        exact = linear_answer([t - t0 for (t, _) in found], phase, speed, wn, 0.7, gain)
        return maximum(abs, last.(found) + exact) / (phase + speed / wn)
    end
    record("SC25", "with the filter: small jumps against the linear model", worst, 1e-3)
end

"""
The loop for one phase, programmed in another form: both outputs of the filter are one complex
number `f`, seen from axes that turn with the grid, and angles count from the grid. Classical
Runge-Kutta steps of h. The result is the grid angle less the estimated one at the times after a
jump of the grid at the time zero, by `phase` and `speed`, at which the loop was locked.
"""
function envelope(phase, speed, wn, d, gain, h, n)
    w = GRID + speed
    function rates(t, f, e, missing_)       # e: grid less estimate; missing_: speeds likewise
        turn, tuned = cis(w * t + phase), w - missing_
        x = f * turn                          # follow + im * late
        x1, x2 = reim(x)
        dx = complex(tuned * (gain * (real(turn) - x1) - x2), tuned * x1)
        off = imag(x * conj(turn) * cis(e)) / abs(x)
        return dx * conj(turn) - im * w * f, missing_ - 2d * wn * off, -wn^2 * off
    end
    # before the jump the filter followed the old angle
    state, list = (cis(-phase) + 0im, phase, speed), [phase]
    for k in 0:(n - 1)
        t = k * h
        a = rates(t, state...)
        b = rates(t + h / 2, (state .+ h / 2 .* a)...)
        c = rates(t + h / 2, (state .+ h / 2 .* b)...)
        q = rates(t + h, (state .+ h .* c)...)
        state = state .+ h / 6 .* (a .+ 2 .* b .+ 2 .* c .+ q)
        push!(list, state[2])
    end
    return list
end

@testset "jumps with one phase" begin
    # The grid angle at the jump is a whole number of turns, as in the other form.
    t0, wn, d, gain, h = 0.6, 60.0, 0.7, 1.4, 2e-5
    settled, rough = zeros(3), zeros(3)
    worst = worst_of(enumerate(((0.02, 0.0), (0.0, 1.0), (1.2, 0.0)))) do k, (phase, speed)
        grid = jumping(t0, phase, speed)
        b = PhaseLockedLoop(phases = "one", natural_frequency = wn, filter_gain = gain)
        times = t0 .+ (0.002:0.002:0.1)
        r = run_model(["pll" => b], [], t0 + 0.6; stops = [t0; times],
            inputs = ["pll.voltage" => t -> 325cos(grid(t))])
        found = angle_errors(r, "pll.angle", grid, t0 + 1e-9)
        settled[k] = max(
            abs(found[end][2]), abs(last(r, "pll.frequency") - (GRID + speed) / 2pi),
            abs(last(r, "pll.amplitude") / 325 - 1))
        other = envelope(phase, speed, wn, d, gain, h, 5000)
        at(t) = found[findlast(q -> q[1] == t, found)][2]
        # the linear model of the literature, in which the filter is only a lag: what the detector
        # sees, grid angle less estimated angle, and the speed that is missing
        lag = 2 / (gain * GRID)
        A = [-1/lag 1/lag 0; -2d*wn 0 1; -wn^2 0 0]
        phase < 1 && (rough[k] = maximum(times) do t
            abs(at(t) - (exp(A * (t - t0)) * [0.0, phase, speed])[2])
        end / (phase + speed / wn))
        return maximum(enumerate(times)) do (i, t)
            abs(rem2pi(at(t) - other[100i + 1], RoundNearest))
        end
    end
    record("SC26", "one phase: angle after a jump against another form, in rad", worst, 1e-6)
    record("SC26", "  small jumps against the averaged linear model, relative", maximum(rough), 0.25)
    record("SC26", "  error of angle, frequency and amplitude at the end", maximum(settled), 1e-6)
end

"The largest value less the smallest, halved, over the last period of the grid."
function ripple(r, name, angle)
    e = last.(angle_errors(r, name, angle, r.t[end] - 0.02))
    return (maximum(e) - minimum(e)) / 2
end

@testset "a disturbed grid" begin
    grid(t) = GRID * t
    lock(b, voltage; maxstep = Inf) = run_model(
        ["pll" => b], [], 0.5; maxstep, inputs = ["pll.voltage" => voltage])
    # Without phase b the positive sequence is 2/3 and keeps the angle of phase a.
    r = lock(PhaseLockedLoop(), t -> three(grid(t), 325.0) .* (1, 0, 1))
    found = angle_errors(r, "pll.angle", grid, 0.48)
    record("SC27", "one phase missing: angle, frequency and amplitude",
        max(maximum(q -> abs(q[2]), found), abs(last(r, "pll.frequency") - 50),
            abs(last(r, "pll.amplitude") / (325 * 2 / 3) - 1)), 1e-6)
    # Small ripple from the linear model: what a negative sequence and the harmonics 5 and 7 do
    # to the angle of the voltage vector, times the answer of the loop to that.
    wn, d, gain = 100.0, 0.7, 1.4
    loop(w) = (2im * d * wn * w + wn^2) / (-w^2 + 2im * d * wn * w + wn^2)
    function filtered(w)       # what the filter lets through at the speed w of a vector
        below = -w^2 + 1im * gain * GRID * w + GRID^2
        return (1im * gain * GRID * w + 1im * gain * GRID^2) / below / 2
    end
    unequal(t) = three(grid(t), 325.0) + 0.01three(-grid(t), 325.0)
    harmonic_(t) = three(grid(t), 325.0) + 0.02three(-5grid(t) + 0.4, 325.0) +
                   0.01three(7grid(t) + 1, 325.0)
    six(g5, g7) = abs(0.01g7 * cis(1.0) - conj(0.02g5 * cis(0.4))) * abs(loop(6GRID))
    cases = ((false, unequal, 0.01abs(loop(2GRID))), (false, harmonic_, six(1, 1)),
        (true, harmonic_, six(filtered(-5GRID), filtered(7GRID))))
    worst = worst_of(cases) do filter, voltage, wanted
        local r = lock(PhaseLockedLoop(; filter), voltage; maxstep = 1e-4)
        abs(ripple(r, "pll.angle", grid) / wanted - 1)
    end
    record("SC28", "ripple of the angle from unequal phases and harmonics, relative", worst, 0.02)
    # The filter takes the negative sequence away completely.
    r = lock(PhaseLockedLoop(), unequal)
    record("SC28", "  what the filter leaves of unequal phases, in rad", ripple(r, "pll.angle", grid), 1e-8)
end

@testset "a measured frequency" begin
    # The loop finds 47 Hz and tells the other blocks how long a period is.
    grid(t) = 2pi * 47t
    wave(t) = 325cos(grid(t)) + 20cos(3grid(t))
    kw = (; frequency_input = true)
    r = run_model(
        ["pll" => PhaseLockedLoop(), "rms" => RmsMeasurement(; kw...),
            "thd" => DistortionMeasurement(; kw...),
            "pulses" => ThyristorPulses()],
        ["pll.frequency" => "rms.frequency",
            "pll.frequency" => "thd.frequency", "pll.angle" => "pulses.angle"], 0.5;
        inputs = ["pll.voltage" => t -> three(grid(t), 325.0),
            "rms.signal" => wave, "thd.signal" => wave,
            "pulses.firing" => t -> 0.5])
    record("SC29", "RMS value at a frequency that a loop has found",
        abs(last(r, "rms.rms") / sqrt((325^2 + 20^2) / 2) - 1), 1e-8)
    record("SC29", "  distortion", abs(last(r, "thd.distortion") - 20 / 325), 1e-8)
    fired = last(edges_of(r, "pulses.gates")[1].rises, 2)       # the first of the double pulses
    record("SC29", "  firing angle of a thyristor in rad",
        minimum(t -> abs(rem2pi(grid(t) + pi / 3 - 0.5, RoundNearest)), fired), 1e-8)
    for phases in ("three", "one"), filter in (false, true)

        @test check(PhaseLockedLoop(; phases, filter))
    end
    @test_throws "unstable from" PhaseLockedLoop(natural_frequency = 400.0)
    @test PhaseLockedLoop(natural_frequency = 400.0, filter = false).filter == false
end
