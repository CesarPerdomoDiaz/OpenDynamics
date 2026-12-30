# Sensors and decoders at a shaft that slows down, stops and turns back. The angle is
# w0 t - a t^2/2, so every edge has an exact time.

const W0, SLOWS = 60.0, 400.0                          # it turns back after 0.15 s
moving(t) = W0 * t - SLOWS * t^2 / 2 + 0.2
speed_then(t) = W0 - SLOWS * t
"All times until `stop` at which the shaft passes the angle `place`, with the direction."
function passes(place, stop)
    root = W0^2 - 2SLOWS * (place - 0.2)
    root <= 0 && return Tuple{Float64, Int}[]
    both = ((W0 - sqrt(root)) / SLOWS, 1), ((W0 + sqrt(root)) / SLOWS, -1)
    return [q for q in both if 0 < q[1] < stop]
end
"Times at which a signal changes, and whether it rises."
function changes(r, name, k = 1)
    v = r[name] isa Vector ? r[name] : r[name][k, :]
    return [(r.t[n], v[n] > v[n - 1]) for n in 2:length(v) if v[n] != v[n - 1]]
end
function edge_error(found, wanted)
    length(found) == length(wanted) && last.(found) == last.(wanted) || return Inf
    return maximum(abs.(first.(found) - first.(wanted)); init = 0.0)
end

const STOP = 0.32
"Encoder and decoder. Returns the errors of all edges, of the angle in steps, and of the speed."
function encoder_run()
    lines, offset, f = 50, 0.7, 1000.0
    e = IncrementalEncoder(; lines, offset, largest_step = 1e-3)
    r = simulate(
        ["e" => e, "d" => QuadratureDecoder(; lines, offset, sampling_frequency = f)],
        ["e.a" => "d.a", "e.b" => "d.b", "e.index" => "d.index"], STOP;
        inputs = ["e.angle" => moving])
    # each signal is on between two angles in every period
    step, turn = 2pi / 4lines, 2pi
    function edges(from, to, every)
        low, high = extrema(moving, 0:1e-4:STOP)
        n = (floor(Int, (low - offset) / every) - 1):(ceil(Int, (high - offset) / every) + 1)
        all_ = [[(t, way == 1) for k in n
                 for (t, way) in passes(offset + k * every + from, STOP)];
                [(t, way == -1) for k in n
                 for (t, way) in passes(offset + k * every + to, STOP)]]
        return sort!(all_)
    end
    signals = max(edge_error(changes(r, "e.a"), edges(0, 2step, 4step)),
        edge_error(changes(r, "e.b"), edges(step, 3step, 4step)),
        edge_error(changes(r, "e.index"), edges(0, step, turn)))
    found = findfirst(>(0.5), r["d.found"])
    angle = maximum(abs(r["d.angle"][k] - moving(r.t[k])) for k in found:length(r.t)) / step
    before = [mod(r["d.angle"][k] - moving(r.t[k]) + step / 2, step) for k in 2:(found - 1)]
    # the speed by hand: the last edge before each sample, from the exact times
    low, high = extrema(moving, 0:1e-4:STOP)
    marks = sort!([(t, offset + k * step)
                   for k in floor(Int, (low - offset) / step):ceil(Int, (high - offset) / step)
                   for (t, _) in passes(offset + k * step, STOP)])
    rate, last_, worst = 0.0, marks[1], 0.0
    for n in 1:(round(Int, STOP * f) - 1)
        T = n / f
        k = searchsortedlast(first.(marks), T)
        k == 0 && continue
        if marks[k][1] > last_[1]
            rate = (marks[k][2] - last_[2]) / (marks[k][1] - last_[1])
            last_ = marks[k]
        else
            rate = clamp(rate, -step / (T - last_[1]), step / (T - last_[1]))
        end
        seen = r["d.speed"][searchsortedlast(r.t, T + 1e-9)]
        worst = max(worst, abs(seen - rate))
    end
    return (; signals, angle, lost = last(r, "d.lost"), speed = worst / W0,
        number = length(marks), before = isempty(before) ? 0.0 :
                                         maximum(abs, before .- step / 2) / step)
end

"Three Hall sensors, one or all of them a little out of place."
function hall_run(misplacement)
    p = 3
    r = simulate(
        ["h" => HallSensors(; pole_pairs = p, misplacement, largest_step = 1e-3),
            "d" => HallDecoder(pole_pairs = p)],
        ["h.hall" => "d.hall"],
        STOP;
        inputs = ["h.angle" => moving])
    worst = 0.0
    for k in 1:3
        middle = (k - 1) * 2pi / 3 + misplacement[k]
        wanted = sort!([(t, way == side) for n in -20:20 for side in (1, -1)
                        for (t, way) in passes((middle - side * pi / 2 + 2pi * n) / p, STOP)])
        worst = max(worst, edge_error(changes(r, "h.hall", k), wanted))
    end
    off = [r["d.angle"][k] - moving(r.t[k]) for k in 2:length(r.t)]
    off .-= 2pi / p * round(off[end] / (2pi / p))
    return worst, maximum(abs, off) / (pi / 3p), minimum(r["d.valid"][3:end])
end
"At a constant speed the decoder is exact from the third edge on, in both directions."
function hall_steady(speed)
    p = 3
    r = simulate(
        ["h" => HallSensors(pole_pairs = p, largest_step = 1e-3),
            "d" => HallDecoder(pole_pairs = p)],
        ["h.hall" => "d.hall"],
        0.1;
        inputs = ["h.angle" => t -> speed * t + 0.1])
    from = findfirst(>(3.1 * pi / 3p / abs(speed)), r.t)
    return max(maximum(abs(r["d.speed"][k] / speed - 1) for k in from:length(r.t)),
        maximum(abs(r["d.angle"][k] - speed * r.t[k] - 0.1) for k in from:length(r.t)))
end

"The voltages of a resolver at a constant speed, against the solution with complex numbers."
function resolver_run()
    b, f, V, speed = Resolver(periods = 2), 5000.0, 6.0, 900.0
    r = simulate(["r" => b], [], 0.01; maxstep = 5e-6,
        inputs = [
            "r.excitation" => t -> V * sin(2pi * f * t), "r.angle" => t -> speed * t + 0.4,
            "r.speed" => t -> speed])
    w, M = 2pi * f, b.ratio * b.inductance
    I = V / (b.resistance + im * w * b.inductance)
    # The flux linkages M i sin(2 angle) as two vectors that turn with w + 2 speed and w - 2 speed.
    # Their voltages follow by a multiplication with the speed of each.
    up, down = w + 2speed, w - 2speed
    worst, size = 0.0, 0.0
    for k in findfirst(>(0.005), r.t):length(r.t)
        t = r.t[k]
        A, B = M * I * cis(up * t + 0.8), M * I * cis(down * t - 0.8)
        # i = Im(I e^jwt); sin a sin b and sin a cos b as sums
        s = (real(im * down * B) - real(im * up * A)) / 2
        c = (imag(im * up * A) + imag(im * down * B)) / 2
        worst = max(worst, abs(r["r.sine"][k] - s), abs(r["r.cosine"][k] - c),
            b.ratio * abs(w * b.inductance) * abs(r["r.current"][k] - imag(I * cis(w * t))))
        size = max(size, abs(s))
    end
    return worst / size, r.energy["r"]
end

"The loop at a shaft that slows down evenly and turns back: the lag has an exact value."
function converter_lag(modulated)
    n, wn = 2, 2000.0
    c = ResolverConverter(; signals = modulated ? "modulated" : "demodulated", periods = n,
        natural_frequency = wn, initial_angle = 0.2, signal_amplitude = modulated ? 1.0 :
                                                                        3.0,
        excitation_amplitude = 2.0)
    sensor = modulated ? Resolver(periods = n, resistance = 0.0) :
             InductivePositionSensor(periods = n, amplitude = 3.0)
    wires = ["r.sine" => "c.sine", "r.cosine" => "c.cosine"]
    inputs = Any["r.angle" => moving]
    if modulated
        push!(wires, "c.excitation" => "r.excitation")
        push!(inputs, "r.speed" => speed_then)
    end
    stop = modulated ? 0.05 : 0.2
    r = simulate(
        ["r" => sensor, "c" => c], wires, stop; inputs, maxstep = modulated ? 1e-6 : 1e-3,
        reltol = modulated ? 1e-8 : 1e-10)
    lag = asin(n * SLOWS / wn^2) / n          # ahead, because the shaft slows down
    from = stop - 0.01
    # The voltage from the speed makes the estimate swing at twice the high frequency, and the
    # product with that frequency has a mean.
    modulated && (lag += 0.7 * wn * speed_then(stop - 0.005) / (2 * (2pi * 10e3)^2))
    k = findfirst(>=(from), r.t):length(r.t)
    average_of(v) = sum((v[1:(end - 1)] + v[2:end]) / 2 .* diff(r.t[k])) /
                    (r.t[end] - r.t[k[1]])
    # the speed lags, too, by 2 damping / natural frequency
    return average_of(r["c.angle"][k] - moving.(r.t[k])) / lag - 1,
    average_of(r["c.speed"][k] - speed_then.(r.t[k])) / (2 * 0.7 / wn * SLOWS) - 1
end
"A small step of the angle against the step response of the linear loop of second order."
function converter_step()
    wn, damping, step = 1500.0, 0.6, 1e-5
    c = ResolverConverter(; signals = "demodulated", natural_frequency = wn, damping,
        signal_amplitude = 1.0)
    r = simulate(["r" => InductivePositionSensor(periods = 1), "c" => c],
        ["r.sine" => "c.sine", "r.cosine" => "c.cosine"], 0.006; inputs = ["r.angle" =>
            t -> step],
        abstol = 1e-16)
    w = wn * sqrt(1 - damping^2)
    exact(t) = 1 - exp(-damping * wn * t) * (cos(w * t) - damping * wn / w * sin(w * t))
    return apart(r["c.angle"] ./ step, exact.(r.t))
end
"Errors of the position sensor: the angle of its signals against first-order formulas."
function sensor_errors()
    n, small, worst = 3, 1e-4, 0.0
    for (name, value, formula) in (
        (:mismatch, small, w -> small * sin(2w) / 2),
        (:sine_offset, small, w -> small * cos(w)), (
        :cosine_offset, small, w -> -small * sin(w)),
        (:phase_error, small, w -> small * sin(w)^2))
        b = InductivePositionSensor(; periods = n, amplitude = 1.0, (name => value,)...)
        for q in 0.0:0.1:2.0
            y = (fill(0.0), fill(0.0))
            outputs!(y, b, Float64[], Float64[], (fill(q),), 0.0)
            off = rem2pi(atan(y[1][], y[2][]) - n * q, RoundNearest)
            worst = max(worst, abs(off - formula(n * q)) / small)
        end
    end
    return worst
end

"""
A permanent-magnet drive that turns from 60 to -60 rad/s. The controllers read the true angle and
speed, or those of a sensor. Returns angle and speed at the end and the largest torque.
"""
function sensed_drive(sensor)
    p, V = 4, 200.0
    blocks = Pair{String, Any}[
        "m" => PermanentMagnetMachine(), "s" => Shaft(inertia = 0.01),
        "c" => SynchronousControl(bandwidth = 1500.0), "v" => average(V),
        "n" => SpeedController(proportional_gain = 0.5, integral_time = 0.05, torque_limit = 15.0)]
    wires = ["s.angle" => "m.angle", "s.speed" => "m.speed", "m.current" => "c.current",
        "m.torque" => "s.torque", "c.reference" => "v.in1", "v.out" => "m.voltage",
        "n.torque_reference" => "c.torque_reference"]
    from = "d"
    if sensor == "none"
        from = "s"
    elseif sensor == "encoder"
        append!(blocks, ["e" => IncrementalEncoder(lines = 256),
            "d" => QuadratureDecoder(lines = 256)])
        append!(wires, [
            "s.angle" => "e.angle", "e.a" => "d.a", "e.b" => "d.b", "e.index" => "d.index"])
    elseif sensor == "resolver"
        b = Resolver(periods = p)
        early = atan(b.resistance / (2pi * 10e3 * b.inductance))
        append!(blocks,
            ["e" => b,
                "d" =>
                    ResolverConverter(periods = p, signal_amplitude = 2cos(early), delay_angle = early)])
        append!(wires,
            ["s.angle" => "e.angle", "s.speed" => "e.speed",
                "d.excitation" => "e.excitation",
                "e.sine" => "d.sine", "e.cosine" => "d.cosine"])
    else
        append!(blocks,
            ["e" => InductivePositionSensor(periods = p),
                "d" =>
                    ResolverConverter(signals = "demodulated", periods = p, signal_amplitude = 1.0)])
        append!(wires, [
            "s.angle" => "e.angle", "e.sine" => "d.sine", "e.cosine" => "d.cosine"])
    end
    append!(wires, [
        "$from.angle" => "c.angle", "$from.speed" => "c.speed", "$from.speed" => "n.speed"])
    r = simulate(
        blocks, wires, 0.25; edges = true, reltol = 1e-7, abstol = 1e-9, stops = [0.1],
        inputs = ["n.speed_reference" => t -> t < 0.1 ? 60.0 : -60.0, "s.load" => t -> 2.0,
            "c.supply_voltage" => t -> V])
    return [r["s.speed"][searchsortedlast(r.t, t)] for t in 0.005:0.005:0.25]
end
"The brushless drive as a circuit, commutated with the true angle or with Hall sensors: mean torque."
function hall_drive(hall)
    b = BrushlessMachine()
    blocks, wires = brushless_circuit(b,
        Shaft(inertia = 0.003, viscous_friction = 0.0, initial_speed = -20.0), SixStepCommutation())
    push!(blocks, "r" => BrushlessCurrentController(chopping = "upper"))
    append!(wires, ["i.out" => "r.current", "r.duty" => "pwm.duty", "r.drive" => "c.drive"])
    if hall
        append!(blocks, ["h" => HallSensors(largest_step = 1e-3), "d" => HallDecoder()])
        filter!(w -> last(w) != "c.angle", wires)
        append!(wires,
            ["s.angle" => "h.angle", "h.hall" => "d.hall", "d.angle" => "c.angle",
                "d.angle" => "r.angle", "d.speed" => "r.speed"])
    else
        append!(wires, ["s.angle" => "r.angle", "s.speed" => "r.speed"])
    end
    r = simulate(blocks, wires, 0.06; edges = true, reltol = 1e-6, abstol = 1e-8,
        inputs = ["p.supply_voltage" => t -> 60.0, "r.supply_voltage" => t -> 60.0,
            "s.load" => t -> 0.0, "r.current_reference" => t -> 20.0])
    return [r["s.speed"][searchsortedlast(r.t, t)] for t in 0.002:0.002:0.06]
end

const SENSORS = at_start(encoder = encoder_run, hall = () -> hall_run([0.0, 0.0, 0.0]),
    moved = () -> hall_run([0.1, -0.2, 0.05]),
    steady = () -> max(hall_steady(40.0), hall_steady(-25.0)), resolver = resolver_run,
    lag = () -> converter_lag(false), carried = () -> converter_lag(true), step = converter_step,
    true_ = () -> sensed_drive("none"), pulses = () -> sensed_drive("encoder"),
    waves = () -> sensed_drive("resolver"), coils = () -> sensed_drive("inductive"),
    six = () -> hall_drive(false), six_hall = () -> hall_drive(true))
sensed(name) = fetch(SENSORS[name])

@testset "encoder and decoder" begin
    q = sensed(:encoder)
    record("MD26", "$(q.number) steps of an encoder that turns back, times in seconds", q.signals, 1e-12)
    record("MD26", "  angle of the decoder, error by one step", q.angle, 0.5 + 1e-9)
    record("MD26", "  its speed against the exact times of the edges", q.speed, 1e-9)
    record("MD26", "  before the index, the angle within a step", q.before, 0.5 + 1e-9)
    @test q.lost == 0 && q.number > 300
end
@testset "Hall sensors" begin
    times, angle, valid = sensed(:hall)
    record("MD27", "three Hall sensors at the same shaft, times in seconds", times, 1e-12)
    record("MD27", "  angle of the decoder, error by a sixth of a turn", angle, 1.01)
    record("MD27", "  sensors out of place, times in seconds", sensed(:moved)[1], 1e-12)
    record("MD27", "  decoder at constant speeds, both directions", sensed(:steady), 1e-9)
    @test valid == 1
    @test_throws "there are 3 sensors" HallSensors(misplacement = [0.1])
end
@testset "resolver and position sensor" begin
    record("MD28", "voltages of a turning resolver against complex numbers", sensed(:resolver)[1], 1e-7)
    record("MD28", "  its energy balance", sensed(:resolver)[2], 1e-9)
    record("MD28", "position sensor with errors against formulas of first order", sensor_errors(), 1e-3)
end
@testset "converter" begin
    record("MD29", "step of the angle against the loop of second order", sensed(:step), 1e-6)
    record("MD29", "lag while the shaft slows down and turns back", abs(sensed(:lag)[1]), 1e-6)
    record("MD29", "  the same with a resolver, on average", abs(sensed(:carried)[1]), 1e-3)
    record("MD29", "  lag of its speed", abs(sensed(:lag)[2]), 1e-6)
    record("MD29", "  the same with a resolver, on average", abs(sensed(:carried)[2]), 2e-2)
end
@testset "drives with sensors" begin
    for (name, what) in ((:pulses, "encoder and decoder"), (
        :waves, "resolver and converter"),
        (:coils, "inductive sensor and converter"))
        record("MD30", "speed of a drive that turns back, $what against true angle",
            apart(sensed(name), sensed(:true_)), 1e-2)
    end
    record("MD31", "brushless drive that turns back, Hall sensors against true angle",
        apart(sensed(:six_hall), sensed(:six)), 2e-2)
    @test last(sensed(:true_)) < -59 && last(sensed(:six)) > 10
end
