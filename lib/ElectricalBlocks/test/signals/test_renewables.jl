# Wind turbine, power tracker, islands and converters that form a grid.

"The power coefficient again, in its own form: with s = 1/ratio' the best value is known exactly."
function coefficient(ratio, degrees)
    (s = 1 / (ratio + 0.08degrees) - 0.035 / (1 + degrees^3);
        (25.52s - 0.088degrees - 1.1) * exp(-12.5s))
end

"Rotor and generator as one mass."
struct Rotor <: SignalBlock
    inertia::Float64
    start::Float64
end
about(::Type{<:Rotor}) = TEXTS
inports(::Rotor) = [Port("torque"), Port("load")]
outports(::Rotor) = [Port("speed")]
feedthrough(::Rotor) = [false, false]
initial_continuous(b::Rotor) = [b.start]
outputs!(y, ::Rotor, x, z, u, t) = (y[1][] = x[1]; nothing)
derivatives!(dx, b::Rotor, x, z, u, t) = (dx[1] = (u[1][] - u[2][]) / b.inertia; nothing)

@testset "wind turbine and pitch controller" begin
    R, rho = 40.0, 1.225
    wind_power(v) = rho * pi * R^2 * v^3 / 2
    # The best tip speed ratio without pitch, from the derivative of the formula by hand
    s = (116 / 12.5 + 5) / 116
    best, ratio = 0.22 * 116 / 12.5 * exp(-12.5s), 1 / (s + 0.035)
    worst = 0.0
    for v in (6.0, 9.0)
        torque, power, cp, tip = evaluate(WindTurbine(), v, ratio * v / R, 0.0)
        worst = max(worst, abs(cp[] - best), abs(tip[] - ratio),
            abs(power[] / wind_power(v) - best),
            abs(torque[] * ratio * v / R / power[] - 1))
        # and nothing beside it is better
        @test all(q -> evaluate(WindTurbine(), v, q * ratio * v / R, 0.0)[3][] < best, (
            0.95, 1.05))
    end
    for (v, w, degrees) in ((11.0, 1.7, 0.0), (16.0, 1.9, 9.0), (22.0, 1.9, 21.0))
        worst = max(worst,
            abs(evaluate(WindTurbine(), v, w, deg2rad(degrees))[3][] -
                coefficient(R * w / v, degrees)))
    end
    record("SC55", "wind turbine: power coefficient, and its best value by hand", worst, 1e-12)
    @test all(iszero, first.(evaluate(WindTurbine(), 0.0, 1.0, 0.0))) &&
          isfinite(evaluate(WindTurbine(), 10.0, 0.0, 0.1)[1][])

    # Strong wind of 16 m/s: the blades have to find the pitch at which the power fits.
    J, W, P = 6e6, 1.9, 2e6
    power(v, w, pitch) = wind_power(v) * coefficient(R * w / v, rad2deg(pitch))
    function balance_pitch(v, P)
        lo, hi = 0.02, 1.0
        for _ in 1:60
            m = (lo + hi) / 2
            power(v, W, m) > P ? (lo = m) : (hi = m)
        end
        return lo
    end
    pitch = balance_pitch(16.0, P)
    slope(q) = -(power(16.0, W, q + 1e-5) - power(16.0, W, q - 1e-5)) / 2e-5
    # gains that fit at this pitch: a doubling pitch so large that it does not matter
    c = PitchController(rated_speed = W, inertia = J, sensitivity = slope(pitch),
        doubling_pitch = 1e9, natural_frequency = 0.5, damping = 0.8)
    r = simulate(["wind" => WindTurbine(), "rotor" => Rotor(J, 1.8), "pitch" => c],
        ["wind.torque" => "rotor.torque", "rotor.speed" => "wind.speed",
            "rotor.speed" => "pitch.speed", "pitch.pitch" => "wind.pitch"], 90.0; stops = [60.0],
        inputs = [
            "wind.wind_speed" => t -> 16.0, "rotor.load" =>
                t -> P / W * (t < 60 ? 1.0 : 0.99)])
    before = findlast(<(60.0), r.t)
    record("SC55", "  speed and pitch held in strong wind",
        max(abs(r["rotor.speed"][before] / W - 1), abs(r["pitch.pitch"][before] - pitch)),
        1e-5)
    # A little less load, against the linear loop: speed and integral
    torque(w, q) = power(16.0, w, q) / w
    a = (torque(W + 1e-5, pitch) - torque(W - 1e-5, pitch)) / 2e-5 / J
    b = (torque(W, pitch + 1e-5) - torque(W, pitch - 1e-5)) / 2e-5 / J
    base = J * W / slope(pitch)
    A = [a+b * 1.6 * 0.5 * base b; 0.25base 0]
    push = [0.01P / W / J, 0.0]
    exact(t) = (A \ ((exp(A * t) - I) * push))[1]
    ks = findall(>(60.0), r.t)
    peak = maximum(k -> exact(r.t[k] - 60), ks)
    record("SC55", "  answer to a step of the load against the linear loop, relative",
        maximum(k -> abs(r["rotor.speed"][k] - W - exact(r.t[k] - 60)), ks) / peak, 0.05)
    # limits: the rate, and no windup in weak wind
    c = PitchController()
    z = copy(initial_discrete(c))
    foreach(_ -> stepped!(c, z, 1.0), 1:10_000)
    @test z == [0.0, 0.0] && stepped!(c, z, 1.89)[1] == 0 &&
          stepped!(c, z, 1.9 * 1.5)[1] <= 0.14 / 100 + 1e-12
    list = [stepped!(c, z, 1.9 * 1.5)[1] for _ in 1:200]
    @test all(<=(0.14 / 100 + 1e-12), diff(list)) && list[end] > 0.2

    # Turbine and controller with nothing but their defaults, at the constant torque of 2 MW.
    # The defaults have to fit together. First the slope that the controller expects, from 12 to
    # 16 m/s, which are 3 to 20 degrees. Below 2 degrees the formula of the turbine has a ripple
    # that no straight line follows, and above 16 m/s the slope grows faster than the line.
    expected(q) = c.sensitivity * (1 + q / c.doubling_pitch)
    falls(v, q) = (power(v, W, q - 1e-5) - power(v, W, q + 1e-5)) / 2e-5
    record("SC55", "  slope the default controller expects, against the default turbine",
        maximum(12.0:0.5:16.0) do v
            q = balance_pitch(v, P)
            abs(expected(q) / falls(v, q) - 1)
        end, 0.2)
    # Then a gust from 14 to 19 m/s and back, within 2 s and 3 s
    corners = [30.0, 32.0, 34.0, 37.0]
    gust(t) = 14.0 + 5.0 * clamp((t - 30) / 2, 0, 1) - 5.0 * clamp((t - 34) / 3, 0, 1)
    r = simulate(
        [
            "wind" => WindTurbine(), "rotor" => Rotor(c.inertia, W), "pitch" =>
                PitchController()],
        ["wind.torque" => "rotor.torque", "rotor.speed" => "wind.speed",
            "rotor.speed" => "pitch.speed", "pitch.pitch" => "wind.pitch"], 60.0; stops = corners,
        inputs = ["wind.wind_speed" => gust, "rotor.load" => t -> P / W])
    speed = r["rotor.speed"]
    record("SC55", "  gust with the defaults: highest speed above the rated one",
        maximum(speed[findall(>(29.0), r.t)]) / W - 1, 0.1)
    record("SC55", "  gust with the defaults: speed from 10 s after it",
        maximum(k -> abs(speed[k] / W - 1), findall(>(47.0), r.t)), 0.01)
    record("SC55", "  gust with the defaults: pitch at the end, rad",
        abs(r["pitch.pitch"][end] - balance_pitch(14.0, P)), 2e-3)
end

@testset "power tracker" begin
    # A source whose best point is known: i = I (1 - (v/V)^m), best at V / (m + 1)^(1/m)
    m, V = 12, 400.0
    current(v, I) = I * (1 - (max(v, 0.0) / V)^m)
    at = V / (m + 1)^(1 / m)
    for (method, limit) in (("perturb and observe", 2e-3), (
        "incremental conductance", 2e-3))
        b = PowerTracker(; method, start_voltage = 380.0, step = 3.0, interval = 1e-3)
        z, voltages = copy(initial_discrete(b)), Float64[]
        for n in 1:4000
            I = n <= 2000 ? 10.0 : 4.0
            v = z[1]
            push!(voltages, stepped!(b, z, v, current(v, I))[1])
        end
        missing_(ks) = 1 -
                       sum(v -> v * current(v, 1.0), voltages[ks]) / length(ks) /
                       (at * current(at, 1.0))
        record("SC56", "$method: power missing from the best, relative",
            max(missing_(1000:2000), missing_(3000:4000)), limit)
        method == "incremental conductance" && record("SC56",
            "  steps after it has come to rest",
            count(!=(0), diff(voltages[1000:2000])) +
            count(!=(0), diff(voltages[3000:4000])),
            0)
        @test abs(voltages[2000] - at) <= 10
    end
    @test_throws "outside the limits" PowerTracker(start_voltage = 2000.0)
end

@testset "islands" begin
    (; R, C, L, opens) = ISLAND
    quiet, active, shifted = fetch(LONG.islands)
    tripped(r) = (
        k = findfirst(==(1), r["watch.island"]); k === nothing ? Inf : r.t[k] - opens)
    # Load and power match, so limits alone see nothing. With the feedback the island is found.
    record("SC57", "an island whose load matches: limits alone, 1 for a message",
        Float64(isfinite(tripped(quiet))), 0)
    @test abs(last(quiet, "pll.frequency") - 50) < 0.01
    record("SC57", "  with a frequency that drives itself away: time to the message in s", tripped(active), 1.0)
    record(
        "SC57", "  message while the grid is there, 1 for yes", Float64(tripped(active) <
                                                                        0), 0)
    # A constant shift moves the island to the frequency at which the load has just this angle.
    angle_, f = pi / 2 * 0.06, last(shifted, "pll.frequency")
    record("SC57", "  a constant angle: frequency of the island against the load, in Hz",
        abs(f - (tan(angle_) / R + sqrt((tan(angle_) / R)^2 + 4C / L)) / 2C / 2pi), 1e-3)
    # Each limit after its delay, from the first sample beyond it
    b = IslandingDetection(sampling_frequency = 1000.0, delay = 0.05, largest_rate = 2.0)
    function samples_to_message(signal)
        z = copy(initial_discrete(b))
        for n in 0:2000
            stepped!(b, z, signal(n / 1000)..., 0.0)[1] == 1 && return n
        end
        return -1
    end
    @test samples_to_message(t -> (t < 0.1 ? 325.0 : 280.0, 50.0)) == 149
    @test samples_to_message(t -> (325.0, t < 0.1 ? 50.0 : t < 0.14 ? 50.0 : 50.0)) == -1
    @test samples_to_message(t -> (325.0, 50 + 0.9sin(2t))) == -1
    @test 100 < samples_to_message(t -> (325.0, t < 0.1 ? 50.0 : 50 - 4(t - 0.1))) < 250
    @test_throws "have to include" IslandingDetection(lowest_frequency = 50.5)
end

@testset "converters that form a grid" begin
    # A constant power: the frequency falls like the speed of a rotor, 1 - exp(-t / (2 H droop))
    H, droop, I, T = 1.5, 0.03, 12.0, 1e-3
    b = GridFormingController(;
        inertia_constant = H, frequency_droop = droop, voltage_droop = 0.0,
        virtual_resistance = 0.0, sampling_frequency = 1 / T)
    z, worst, P, turns = copy(initial_discrete(b)), 0.0, 1.5 * 325 * I, 0.0
    for n in 0:300
        w = z[1]
        y = Tuple(zeros(p.size) for p in outports(b))
        u = (three(w, I), fill(700.0), fill(0.0), fill(0.0))
        outputs!(y, b, Float64[], z, u, 0.0)
        next = copy(z)
        update!(next, b, Float64[], z, u, 0.0)
        worst = max(worst,
            abs(y[3][] - 50 * (1 - droop * P / 1e4 * (1 - exp(-n * T / (2H * droop))))),
            abs(y[4][] - P) / P,
            abs(y[5][]) / P)
        z = next
    end
    record("SC58", "frequency at a constant power against a rotor, in Hz", worst, 1e-10)
    # Two converters share a load in inverse proportion to their droops, without a wire between them.
    r = fetch(LONG.sharing)
    share = freq = 0.0
    for t in (0.999, 2.0)
        k = findlast(<=(t), r.t)
        P1, P2 = r["cone.active"][k], r["ctwo.active"][k]
        share = max(share, abs(P1 / P2 - 2))
        freq = max(freq, abs(r["cone.frequency"][k] - 50 * (1 - 0.02P1 / 1e4)),
            abs(r["cone.frequency"][k] - r["ctwo.frequency"][k]))
        P1 + P2 > 0.9 * (t < 1 ? 1 : 2) * 1.5 * 325^2 / 30 || @test false
    end
    record("SC58", "  two converters: ratio of their powers less 2", share, 1e-3)
    record("SC58", "  their frequencies against the droop, in Hz", freq, 1e-3)
    # At a strong grid: it gives what is asked for, and gets there like a generator swings.
    r, P = fetch(LONG.swing), 5e3
    record(
        "SC58", "  power at a strong grid after a swing, relative", abs(last(r, "c.active") /
                                                                        P - 1), 2e-2)
    Z = complex(0.05 + 0.1 + 0.2, GRID * 5e-3)
    given(d) = 1.5 * (E = 325cis(d); real((E - 0.2 * (E - 325) / Z) * conj((E - 325) / Z)))
    state, h, model = [0.0, 0.0], 1e-4, Float64[]
    rates(s) = [s[2], (0.02GRID * (P - given(s[1])) / 1e4 - s[2]) / (2 * 2.0 * 0.02)]
    for _ in 0:5000
        push!(model, given(state[1]))
        a = rates(state)
        state += h * rates(state + h / 2 * a)
    end
    ks = findall(t -> 0.5 < t < 1.0, r.t)
    active = r["c.active"]
    record("SC58",
        "  the swing against a rotor behind the same impedance, relative to the step",
        maximum(k -> abs(active[k] - model[round(Int, (r.t[k] - 0.5) / h) + 1]), ks) / P, 0.1)
end
