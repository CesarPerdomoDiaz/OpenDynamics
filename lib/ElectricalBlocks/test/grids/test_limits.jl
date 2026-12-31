# Limits: reached at the right instant, held, and left at the right instant. Every case is
# worked out by hand.

worst_of(f, r, name) = maximum(abs(v - f(t)) for (t, v) in zip(r.t, r[name]))

@testset "limits of the pieces" begin
    # The integral of cos t is sin t. It reaches 1/2 at π/6 and leaves when the cosine turns
    # negative, at π/2. It reaches -1 where sin t - 1/2 = -1, at 7π/6, and leaves at 3π/2.
    b = LimitedIntegrator(lower = -1.0, upper = 0.5)
    r = simulate(["b" => b], [], 6.0; inputs = ["b.in" => cos])
    exact(t) = t < pi / 6 ? sin(t) :
               t < pi / 2 ? 0.5 : t < 7pi / 6 ? sin(t) - 0.5 :
                                  t < 3pi / 2 ? -1.0 : sin(t)
    record("GR11", "integrator with a limited state", worst_of(exact, r, "b.out"), 1e-9)
    record("GR11", "  events that were not needed", max(0, r.events - 4), 0)

    # A lag of one second behind 3/2 - t/2. Free, it is 2 - t/2 - 2 exp(-t). Its limit of 1/2 is
    # left when the input falls below it, at t = 2; from there it is 2 - t/2 - exp(2 - t)/2.
    free(t) = 2 - t / 2 - 2exp(-t)
    lo, hi = 0.0, 1.0
    for _ in 1:60
        mid = (lo + hi) / 2
        free(mid) < 0.5 ? (lo = mid) : (hi = mid)
    end
    state(t) = t < lo ? free(t) : t < 2 ? 0.5 : 2 - t / 2 - exp(2 - t) / 2
    given = ["b.in" => t -> 1.5 - t / 2]
    lag(kind) = LeadLag(lag_time = 1.0, limit = kind, lower = -1.0, upper = 0.5)
    r = simulate(["b" => lag("state")], [], 5.0; inputs = given)
    record("GR11", "lag with a limited state", worst_of(state, r, "b.out"), 1e-9)
    r = simulate(["b" => lag("output")], [], 5.0; inputs = given)
    record("GR11", "lag with a limited output, which comes back later",
        worst_of(t -> clamp(free(t), -1, 0.5), r, "b.out"), 1e-9)

    r = simulate(
        ["b" => Washout(time = 2.0, limited = true, lower = -0.1, upper = 0.3)], [],
        6.0; inputs = ["b.in" => t -> t >= 1 ? 1.0 : 0.0], stops = [1.0])
    after = r.t .> 1
    record("GR11", "washout with a limited output",
        maximum(abs.(r["b.out"][after] - min.(0.3, exp.(-(r.t[after] .- 1) / 2)))), 1e-9)

    # a gate changes over where its inputs meet
    r = simulate(["b" => ValueGate(inputs = 3, takes = "lowest")], [], 6.0;
        inputs = ["b.in1" => sin, "b.in2" => cos, "b.in3" => t -> 0.2])
    record("GR11", "gate with three inputs",
        worst_of(t -> min(sin(t), cos(t), 0.2), r, "b.out"), 1e-12)
end

"A regulator that is nothing but the piece of the library."
struct Regulator <: Grids.Diagram
    proportional::Float64
    integral::Float64
    upper::Float64
    start::Vector{Float64}
end
inports(::Regulator) = [Port("error")]
outports(::Regulator) = [Port("out")]
Grids.marks(::Regulator) = 3
function Grids.walk(w, b::Regulator, x, u)
    alone = b.proportional == 0
    sum = b.proportional * u[1][] + Grids.integral(x, 1, -1.0, b.upper, alone)
    Grids.integral!(w, 1, x, 1, b.integral * u[1][], sum, -1.0, b.upper, alone)
    return Grids.cut!(w, 2, sum, -1.0, b.upper)
end
function outputs!(y, b::Regulator, x, z, u, t)
    (y[1][] = Grids.walk(Grids.Look(), b, x, u); nothing)
end

@testset "regulator with a limit" begin
    # The error of 1 takes the sum over the limit of 1/2 at once, so the integral waits. When the
    # error falls to 1/5 at t = 1, the regulator is free at that instant: 1/5 + (t - 1)/5.
    b = Regulator(1.0, 1.0, 0.5, [0.0, 0.0])
    r = simulate(["b" => b], [], 2.0; inputs = ["b.error" => t -> t < 1 ? 1.0 : 0.2],
        stops = [1.0])
    exact(t) = t < 1 ? 0.5 : 0.2 + (t - 1) / 5
    late = [k for k in eachindex(r.t) if r.t[k] != 1]
    record("GR12", "regulator that waits and is free at once",
        maximum(abs(r["b.out"][k] - exact(r.t[k])) for k in late), 1e-9)

    # The error falls as 1 - t/2, and the integral gain is 4. The sum comes back to the limit at
    # t = 1. The integral alone would push it out again, so it glides until the error falls
    # faster than the integral grows, 4 (1 - t/2) = 1/2, at t = 7/4. There the integral is 3/8.
    # Two rules that contradict each other would switch for ever here.
    b = Regulator(1.0, 4.0, 0.5, [0.0, 0.0])
    r = simulate(["b" => b], [], 2.5; inputs = ["b.error" => t -> 1 - t / 2])
    grown(t) = 4 * (t - t^2 / 4)
    glide(t) = t < 7 / 4 ? 0.5 : min(0.5, 1 - t / 2 + 3 / 8 + grown(t) - grown(7 / 4))
    record("GR12", "regulator that glides along its limit", worst_of(glide, r, "b.out"), 1e-5)
    record("GR12", "  steps this takes", r.steps, 1000)

    # without a proportional part the integral itself is limited, as in the first case
    b = Regulator(0.0, 1.0, 0.5, [0.0, 0.0])
    r = simulate(["b" => b], [], 3.0; inputs = ["b.error" => cos])
    only(t) = t < pi / 6 ? sin(t) : t < pi / 2 ? 0.5 : sin(t) - 0.5
    record("GR12", "integral alone", worst_of(only, r, "b.out"), 1e-9)
end

"Two lags in a row, T1 y' = a - y and T2 z' = y - k z, after a step of a."
function twolags(t, y0, z0, a, T1, T2, k)
    y = a + (y0 - a) * exp(-t / T1)
    part = (y0 - a) / (k - T2 / T1)
    return y, a / k + part * exp(-t / T1) + (z0 - a / k - part) * exp(-k * t / T2)
end

@testset "ceiling of an exciter" begin
    # A step of the reference sends the regulator to its ceiling. It gets there after a time that
    # follows from its lag, and leaves at the instant of the step back.
    for (supply, name) in (("independent", "constant ceiling"),
        ("terminals", "ceiling that falls with the terminal voltage"))
        ta, te, ke, ka, high = 0.1, 0.8, 1.2, 50.0, 4.0
        b = DCExciter(; gain = ka, time = ta, exciter_time = te, exciter_constant = ke,
            feedback_gain = 0.0, STRAIGHT..., lower = -4.0, upper = high, supply,
            start_field_voltage = 1.5)
        # with the terminals as supply, their voltage falls to 0.9 at t = 0.5
        dip = supply == "terminals" ? 0.9 : 1.0
        r = simulate(["b" => b], [], 2.0;
            inputs = ["b.terminal_voltage" => t -> 0.5 <= t ? dip : 1.0,
                "b.reference" => t -> t < 1 ? 0.2 : dip - 1.0, "b.stabiliser" => t -> 0.0],
            stops = [0.5, 1.0])
        first_, target = 1.8, 1.8 + 0.2ka
        reach = ta * log((target - first_) / (target - high))
        _, z1 = twolags(reach, first_, 1.5, target, ta, te, ke)
        level(t, z, a) = a / ke + (z - a / ke) * exp(-ke * t / te)
        z2 = level(0.5 - reach, z1, high)
        z3 = level(0.5, z2, dip * high)
        function exact(t)
            t < reach && return twolags(t, first_, 1.5, target, ta, te, ke)[2]
            t < 0.5 && return level(t - reach, z1, high)
            t < 1 && return level(t - 0.5, z2, dip * high)
            return twolags(t - 1, dip * high, z3, first_, ta, te, ke)[2]
        end
        record("GR13", name, worst_of(exact, r, "b.field_voltage"), 1e-9)
    end

    b = StaticExciter(; form = "1981",
        gain = 100.0, time = 0.0, lower = -4.0, upper = 5.0, commutation = 0.1,
        start_field_current = 1.5, lowest_error = -1.0, highest_error = 1.0)
    v(t) = t < 1 ? 0.6 : 1.0
    r = simulate(["b" => b], [], 2.0;
        inputs = ["b.terminal_voltage" => v, "b.reference" => t -> 0.0,
            "b.stabiliser" => t -> 0.0, "b.field_current" => t -> 1.5], stops = [1.0])
    # 100 times the error is far above 0.6 · 5 - 0.1 · 1.5
    record("GR13", "static exciter while the terminal voltage is low",
        maximum(abs(y - (t < 1 ? 2.85 : 2.0))
        for (t, y) in zip(r.t, r["b.field_voltage"]) if
        t != 1), 1e-12)
end

@testset "takeover by limiters" begin
    # a limiter at a gate replaces the regulator, which has a lag of 0.1 s behind it
    b = DCExciter(; gain = 10.0, time = 0.1, exciter_time = 0.8, exciter_constant = 1.0,
        feedback_gain = 0.0, STRAIGHT..., underexcitation = "gate", overexcitation = "gate",
        start_field_voltage = 2.0)
    run(under, over) = simulate(["b" => b], [], 2.0;
        inputs = ["b.terminal_voltage" => t -> 1.0, "b.reference" => t -> 0.0,
            "b.stabiliser" => t -> 0.0, "b.underexcitation" => t -> under,
            "b.overexcitation" => t -> over])
    worst = 0.0
    for (under, over, a) in ((0.0, 1.0, 2.0), (0.3, 1.0, 3.0), (0.0, 0.1, 1.0), (
        0.3, 0.1, 1.0))
        r = run(under, over)
        worst = max(worst,
            worst_of(t -> twolags(t, 2.0, 2.0, a, 0.1, 0.8, 1.0)[2], r, "b.field_voltage"))
    end
    record("GR14", "limiters at the gates, the lower value last", worst, 1e-9)
    b = SourceControlledExciter(;
        form = "2005", overexcitation = "output gate", inner_proportional_gain = 2.0,
        inner_feedback = 0.1, commutation = 0.0)
    r = simulate(["b" => b], [], 1.0;
        inputs = ["b.terminal_voltage" => t -> 1.0, "b.reference" => t -> 0.0,
            "b.stabiliser" => t -> 0.0, "b.field_current" => t -> 2.0,
            "b.overexcitation" => t -> 0.5 - t])
    # the output of the inner regulator is 2/6 at the start, and 6 times the signal below it
    record("GR14", "limiter behind the inner regulator",
        worst_of(t -> 6min(1 / 3, 0.5 - t), r, "b.field_voltage"), 1e-9)
end

@testset "valves" begin
    turbine = (; stage_times = zeros(4), first_shaft = [1.0, 0.0, 0.0, 0.0])
    at(r, name, t) = r[name][findlast(<=(t), r.t)]
    # The load reference rises by 0.15. The valve opens at 0.2 per second until the servo asks
    # for less, at a distance of 0.04, and then closes in with 0.2 s.
    b = SteamTurbineGovernor(; turbine..., servo_time = 0.2, opening_rate = 0.2,
        closing_rate = 0.3, start_power = 0.8)
    still = "b.speed" => t -> 0.0
    r = simulate(["b" => b], [], 2.0; inputs = [still, "b.load_reference" => t -> 0.15])
    slow(t) = t < 0.55 ? 0.8 + 0.2t : 0.95 - 0.04exp(-(t - 0.55) / 0.2)
    record("GR15", "valve with a limited speed", worst_of(slow, r, "b.first_power"), 1e-9)
    # The same with the valve open at 0.9, from 0.5 s on. The reference goes back at t = 2. The
    # valve leaves at once, closes at 0.3 per second to a distance of 0.06, and closes in.
    b = SteamTurbineGovernor(; turbine..., servo_time = 0.2, opening_rate = 0.2,
        closing_rate = 0.3, start_power = 0.8, upper = 0.9)
    r = simulate(["b" => b], [], 4.0;
        inputs = [still, "b.load_reference" => t -> t < 2 ? 0.15 : 0.0], stops = [2.0])
    t3 = 2 + 0.04 / 0.3
    full(t) = t < 0.5 ? 0.8 + 0.2t :
              t < 2 ? 0.9 : t < t3 ? 0.9 - 0.3 * (t - 2) :
                            0.8 + 0.06exp(-(t - t3) / 0.2)
    record("GR15", "valve that is fully open", worst_of(full, r, "b.first_power"), 1e-9)
    # Dead bands: the speed rises to 0.004, of which 0.001 is ignored
    worst = 0.0
    for (form, counted) in (("step", 0.004), ("offset", 0.003))
        b = SteamTurbineGovernor(; turbine..., gain = 20.0, deadband = 0.001,
            deadband_form = form, opening_rate = 9.0, closing_rate = 9.0)
        for (speed, change) in ((0.004, -20counted), (0.0009, 0.0), (-0.004, 20counted))
            r = simulate(["b" => b], [], 1.0;
                inputs = ["b.speed" => t -> speed, "b.load_reference" => t -> 0.0])
            worst = max(worst, worst_of(t -> 0.8 + change * (1 - exp(-t / 0.2)), r, "b.first_power"))
        end
    end
    record("GR15", "dead band of the speed, in both forms", worst, 1e-9)
    # a bent curve of the valve: 0.8 of the steam at 0.6 of the way
    b = SteamTurbineGovernor(; turbine..., valve_curve = [0.0 0.0; 0.6 0.8; 1.0 1.0],
        start_power = 0.4, opening_rate = 0.5, servo_time = 0.01)
    r = simulate(["b" => b], [], 1.0; inputs = [still, "b.load_reference" => t -> 0.6])
    bent(t) = (p = 0.3 + 0.5t; p < 0.6 ? p * 4 / 3 : 0.8 + (p - 0.6) / 2)
    record("GR15", "valve with a bent curve", worst_of(bent, r, "b.first_power"), 1e-9)

    b = SteamGovernor(valve_time = 0.5, upper = 0.9, lead_time = 0.0, lag_time = 0.0)
    r = simulate(["b" => b], [], 4.0;
        inputs = [still, "b.load_reference" => t -> t < 2 ? 0.2 : 0.0], stops = [2.0])
    t1 = 0.5log(2)
    simple(t) = t < t1 ? 1 - 0.2exp(-2t) : t < 2 ? 0.9 : 0.8 + 0.1exp(-2 * (t - 2))
    record("GR15", "governor with droop at its limit", worst_of(simple, r, "b.power"), 1e-9)

    # The gate of a water turbine. With a long pilot time and a slow servo, its speed rises to
    # the limit of 0.1 per second at a known instant.
    b = HydroGovernor(
        droop = 0.0, transient_droop = 0.0, pilot_time = 1.0, servo_time = 1.0,
        opening_rate = 0.1, closing_rate = 0.1, upper = 0.7, start_power = 0.5,
        torque_head = 0.0)
    r = simulate(["b" => b], [], 5.0;
        inputs = ["b.speed" => t -> t < 3 ? -0.2 : 0.2, "b.load_reference" => t -> 0.0],
        stops = [3.0])
    # speed of the gate 0.2 (1 - exp(-t)) up to 0.1, at ln 2; fully open at 0.7; after t = 3 the
    # speed runs from 0.1 towards -0.2 and passes zero after ln 1.5
    t1 = log(2)
    g1 = 0.5 + 0.2 * (t1 - 1 + exp(-t1))
    t2, t4 = t1 + (0.7 - g1) / 0.1, 3 + log(1.5)
    t5 = 3 + log(3)                                      # and reaches -0.1
    move(t) = -0.2 * (t - t4) + 0.3 * (exp(-(t4 - 3)) - exp(-(t - 3)))
    gate(t) = t < t1 ? 0.5 + 0.2 * (t - 1 + exp(-t)) :
              t < t2 ? g1 + 0.1 * (t - t1) :
              t < t4 ? 0.7 : t < t5 ? 0.7 + move(t) : 0.7 + move(t5) - 0.1 * (t - t5)
    record("GR15", "gate of a water turbine", worst_of(gate, r, "b.power"), 1e-9)
end

"""
A signal that changes twice at the instant t = 1, by two events one after the other, as a chain of
blocks can make it: from 1 to `first` to `second`.
"""
struct TwiceAtOnce <: EB.SignalBlock
    first::Float64
    second::Float64
end
outports(::TwiceAtOnce) = [Port("out")]
initial_continuous(::TwiceAtOnce) = [0.0]
condition_count(::TwiceAtOnce) = 2
EB.derivatives!(dx, ::TwiceAtOnce, x, z, u, t) = (dx[1] = 0; nothing)
function outputs!(y, b::TwiceAtOnce, x, z, u, t)
    (y[1][] = (1.0, b.first, b.second)[round(Int, x[1]) + 1]; nothing)
end
function EB.conditions!(on, ::TwiceAtOnce, x, z, u, t)
    on[1], on[2] = t >= 1 && x[1] < 0.5, 0.5 < x[1] < 1.5
    return nothing
end
EB.event!(x, ::TwiceAtOnce, k, on, z, u, t) = (on && (x[1] = k); nothing)

@testset "two changes at the same instant" begin
    # The integral of 1 is held at its limit of 1/2 from t = 1/2. At t = 1 its input turns to -1,
    # which frees it, and at the same instant to 1 again, which holds it. Then it has to stay; and
    # with the opposite order it has to go down.
    integral = LimitedIntegrator(lower = -9.0, upper = 0.5)
    for (one, two, after) in ((-1.0, 1.0, t -> 0.5), (1.0, -1.0, t -> 1.5 - t),
        (-1.0, -0.5, t -> 0.5 - (t - 1) / 2))
        r = simulate(["a" => TwiceAtOnce(one, two), "b" => integral], ["a.out" => "b.in"], 2.0)
        record("GR44", "integral at its limit, input 1, then $one and $two at once",
            worst_of(t -> t < 1 ? min(t, 0.5) : after(t), r, "b.out"), 1e-9)
    end
    # The ceiling of an exciter falls with the terminal voltage to 0.5, below the state, which is
    # held there. At the same instant the voltage rises to 2, so the regulator turns back. The
    # field voltage has to fall to zero.
    b = DCExciter(; supply = "terminals", upper = 3.0, lower = -3.0)
    r = simulate(
        ["a" => TwiceAtOnce(0.5, 2.0), "b" => b], ["a.out" => "b.terminal_voltage"], 9.0;
        inputs = ["b.reference" => t -> 0.0, "b.stabiliser" => t -> 0.0])
    record("GR44", "ceiling that falls onto the state and rises again at once",
        last(r, "b.field_voltage"), 1e-12)
    # the switch of a stabiliser: its power falls and comes back within the same instant
    b = DualStabiliser(;
        switched = true, washouts_1 = [0.0, 0.0], ramp_stages = 0, gain = 1.0,
        gain_2 = 0.0, gain_3 = 0.0, leads = zeros(4), lags = zeros(4), lower = -9.0, upper = 9.0)
    for (one, two, works) in ((0.0, 1.0, true), (0.0, 0.1, false))
        r = simulate(["a" => TwiceAtOnce(one, two), "b" => b], ["a.out" => "b.power"], 2.0;
            inputs = ["b.first" => t -> 0.5, "b.second" => t -> 0.0])
        record("GR44", "stabiliser, power 1, then $one and $two at once",
            abs(last(r, "b.signal") - (works ? 0.5 : 0.0)), 1e-12)
    end
end
