# Between their limits and without saturation all controllers are linear, and their answer to
# steps is known exactly.

const TIGHT = 1e-9

@testset "pieces" begin
    worst = 0.0
    for (lead, lag) in ((0.0, 0.3), (0.5, 0.2), (0.1, 2.0))
        b = LeadLag(; gain = 3.0, lead_time = lead, lag_time = lag)
        m = Exact([((3.0, 3lead), (1.0, lag))], [(1, -1, 1.0)], [[(1, 1.0)]], 1)
        worst = max(worst, against(b, m, [0.7]; base = [0.0]))
    end
    m = Exact([washed(2.0 * 1.5, 1.5)], [(1, -1, 1.0)], [[(1, 1.0)]], 1)
    worst = max(worst, against(
        Washout(gain = 2.0, time = 1.5), m, [0.7]; rest = [5.0], base = [0.0]))
    b = LimitedIntegrator(gain = 0.4, limit = "none", initial = 9.0)
    m = Exact([summed(0.4)], [(1, -1, 1.0)], [[(1, 1.0)]], 1)
    worst = max(worst, against(b, m, [0.7]; base = [9.0]))
    record("GR01", "lead-lag, washout and integrator against the exact answer", worst, TIGHT)
end

"An exciter whose terminal voltage and field current stay as they are."
struct Held{B} <: EB.SignalBlock
    inner::B
    voltage::Float64
    current::Float64
end
Held(b, v) = Held(b, v, 0.0)
function given(h::Held, u)
    length(inports(h.inner)) == 3 ?
    (fill(h.voltage), u[1], u[2]) :
    (fill(h.voltage), u[1], u[2], fill(h.current))
end
inports(::Held) = [Port("reference"), Port("stabiliser")]
outports(h::Held) = outports(h.inner)
feedthrough(::Held) = [false, false]
initial_continuous(h::Held) = initial_continuous(h.inner)
EB.initial_discrete(h::Held) = EB.initial_discrete(h.inner)
EB.start!(x, z, h::Held, u, t) = EB.start!(x, z, h.inner, u, t)
condition_count(h::Held) = condition_count(h.inner)
outputs!(y, h::Held, x, z, u, t) = outputs!(y, h.inner, x, z, given(h, u), t)
derivatives!(dx, h::Held, x, z, u, t) = derivatives!(dx, h.inner, x, z, given(h, u), t)
EB.conditions!(on, h::Held, x, z, u, t) = EB.conditions!(on, h.inner, x, z, given(h, u), t)
EB.event!(x, h::Held, k, on, z, u, t) = EB.event!(x, h.inner, k, on, z, given(h, u), t)

@testset "exciters" begin
    worst = 0.0
    for (tr, tc, tb) in ((0.0, 0.0, 0.0), (0.02, 1.0, 8.0))
        b = DCExciter(; filter_time = tr, lead_time = tc, lag_time = tb, gain = 40.0,
            time = 0.06, exciter_constant = 0.9, exciter_time = 0.5, feedback_gain = 0.08,
            feedback_time = 0.8, STRAIGHT..., underexcitation = "sum", overexcitation = "sum",
            start_field_voltage = 1.8)
        m = Exact(
            [leading(tc, tb), lagged(40.0, 0.06), ((1.0, 0.0), (0.9, 0.5)),
                washed(0.08, 0.8), lagged(1.0, tr)],
            [(5, -1, 1.0), (1, -2, 1.0), (1, -3, 1.0), (1, -4, 1.0), (1, -5, 1.0),
                (1, 5, -1.0), (1, 4, -1.0), (2, 1, 1.0), (3, 2, 1.0), (4, 3, 1.0)],
            [[(3, 1.0)]], 5)
        worst = max(worst,
            against(b, m, [0.01, 0.02, -0.01, 0.01, -0.02];
                rest = [1.0, 0, 0, 0, 0], base = [1.8]))
    end
    record("GR02", "exciter with DC machine: steps of five inputs", worst, TIGHT)

    # the regulator is fed from the terminals, so with a constant voltage it is linear
    b = DCExciterPID(; form = "2005",
        proportional_gain = 10.0, integral_gain = 5.0, derivative_gain = 1.0,
        derivative_time = 0.1, gain = 2.0, time = 0.05, exciter_constant = 0.8,
        exciter_time = 0.7, feedback_gain = 0.05, feedback_time = 1.2, STRAIGHT...,
        start_terminal_voltage = 1.05, filter_time = 0.03)
    m = Exact(
        [plain(10.0), summed(5.0), washed(1.0, 0.1), lagged(2.0 * 1.05, 0.05),
            ((1.0, 0.0), (0.8, 0.7)), washed(0.05, 1.2)],
        [[(k, i, w) for k in 1:3 for (i, w) in ((-1, 1.0), (-2, 1.0), (6, -1.0))];
         [(4, k, 1.0) for k in 1:3]; (5, 4, 1.0); (6, 5, 1.0)],
        [[(5, 1.0)]], 2)
    held = Held(b, 1.05)
    worst = against(held, m, [0.01, -0.03]; base = [2.0])
    record("GR03", "exciter with PID regulator: steps of reference and stabiliser", worst, TIGHT)

    b = ACExciter(;
        form = "1981", filter_time = 0.01, lead_time = 0.5, lag_time = 4.0, gain = 100.0,
        time = 0.03, exciter_constant = 1.1, exciter_time = 0.9, commutation = 0.15,
        demagnetisation = 0.35, feedback_gain = 0.04, feedback_time = 0.9, STRAIGHT...)
    # the first range of the rectifier loses K_C I / √3
    m = Exact(
        [leading(0.5, 4.0), lagged(100.0, 0.03),
            ((1.0, 0.0), (1.1, 0.9)), washed(0.04, 0.9),
            lagged(1.0, 0.01), plain(1.0)],
        [(5, -1, 1.0), (1, -2, 1.0), (1, -3, 1.0),
            (1, 5, -1.0), (1, 4, -1.0), (2, 1, 1.0),
            (3, 2, 1.0), (3, -4, -0.35), (6, 3, 1.1), (6, -4, 0.35), (4, 6, 1.0)],
        [[(3, 1.0), (-4, -0.15 / sqrt(3))]], 4)
    worst = against(b, m, [0.01, 0.02, -0.01, 0.3]; rest = [1.0, 0, 0, 2.0], base = [2.0])
    record("GR04", "exciter with alternator: steps of four inputs", worst, TIGHT)

    worst = 0.0
    for (ta, kf, tr) in ((0.02, 0.02, 0.02), (0.0, 0.0, 0.0))
        b = StaticExciter(; form = "1981",
            filter_time = tr, lead_time = 1.0, lag_time = 5.0, gain = 150.0,
            time = ta, feedback_gain = kf, feedback_time = 0.7)
        m = Exact(
            [leading(1.0, 5.0), lagged(150.0, ta), washed(kf, 0.7), lagged(1.0, tr)],
            [(4, -1, 1.0), (1, -2, 1.0), (1, -3, 1.0), (1, 4, -1.0), (1, 3, -1.0),
                (2, 1, 1.0), (3, 2, 1.0)],
            [[(2, 1.0)]], 4)
        worst = max(worst, against(b, m, [0.01, 0.02, -0.01, 0.3];
            rest = [1.0, 0, 0, 2.0], base = [2.0]))
    end
    record("GR05", "static exciter: steps of four inputs", worst, TIGHT)

    worst = 0.0
    for (kpm, kim, kg) in ((1.0, 0.0, 0.0), (0.8, 3.0, 0.12), (0.0, 5.0, 0.12))
        b = SourceControlledExciter(;
            form = "2005", proportional_gain = 3.0, integral_gain = 2.0,
            time = 0.03, inner_proportional_gain = kpm, inner_integral_gain = kim,
            inner_feedback = kg, voltage_gain = 6.0, commutation = 0.2, filter_time = 0.0)
        supply = 6.0 - 0.2 * 2.0 / sqrt(3)
        m = Exact(
            [plain(3.0), summed(2.0), lagged(1.0, 0.03), plain(kpm), summed(kim),
                plain(supply)],
            [[(k, i, 1.0) for k in 1:2 for i in (-1, -2)]; (3, 1, 1.0); (3, 2, 1.0);
             [(k, i, w) for k in 4:5 for (i, w) in ((3, 1.0), (6, -kg))];
             (6, 4, 1.0); (6, 5, 1.0)],
            [[(6, 1.0)]], 2)
        worst = max(worst, against(
            Held(b, 1.0, 2.0), m, [0.01, -0.02]; base = [2.0], stop = 3.0))
    end
    record("GR06", "exciter with two regulators: steps of reference and stabiliser", worst, TIGHT)
end

@testset "stabiliser" begin
    worst = 0.0
    base = (; gain = 5.0, transducer_time = 0.02, washout_time = 3.0, lead_1 = 0.2,
        lag_1 = 0.03, lead_2 = 0.15, lag_2 = 0.04, lower = -9.0, upper = 9.0)
    ends = [lagged(5.0, 0.02), washed(3.0, 3.0), leading(0.2, 0.03), leading(0.15, 0.04)]
    m = Exact(ends, [(1, -1, 1.0), (2, 1, 1.0), (3, 2, 1.0), (4, 3, 1.0)], [[(4, 1.0)]], 1)
    worst = against(SpeedStabiliser(; base...), m, [0.01]; rest = [1.0], base = [0.0])
    # with the filter (1 + a5 s + a6 s²) / ((1 + a1 s + a2 s²) (1 + a3 s + a4 s²))
    a1, a2, a3, a4, a5, a6 = 0.06, 0.004, 0.02, 0.0005, 0.01, 0.003
    b = SpeedStabiliser(; base..., filter_a1 = a1, filter_a2 = a2, filter_a3 = a3,
        filter_a4 = a4, filter_a5 = a5, filter_a6 = a6)
    # pieces 5 and 6: rate and value of the first filter, 7 and 8: of the second
    m = Exact([ends; [summed(1.0) for _ in 1:4]],
        [(1, -1, 1.0), (2, 1, 1.0), (5, 2, 1 / a2), (5, 5, -a1 / a2), (5, 6, -1 / a2),
            (6, 5, 1.0), (7, 6, (1 - a6 / a2) / a4), (7, 5, (a5 - a6 * a1 / a2) / a4),
            (7, 2, a6 / a2 / a4), (7, 7, -a3 / a4), (7, 8, -1 / a4), (8, 7, 1.0),
            (3, 8, 1.0), (4, 3, 1.0)],
        [[(4, 1.0)]], 1)
    worst = max(worst, against(b, m, [0.01]; rest = [1.0], base = [0.0]))
    record("GR07", "stabiliser, with and without its filter", worst, TIGHT)
end

@testset "governors" begin
    b = SteamGovernor(droop = 0.05, valve_time = 0.3, lead_time = 2.0, lag_time = 6.0,
        damping = 0.4, start_power = 0.5)
    m = Exact([lagged(1.0, 0.3), leading(2.0, 6.0)],
        [(1, -1, -20.0), (1, -2, 1.0), (2, 1, 1.0)], [[(2, 1.0), (-1, -0.4)]], 2)
    record("GR08", "governor with droop",
        against(b, m, [0.004, 0.1]; base = [0.5]), TIGHT)

    b = SteamTurbineGovernor(
        gain = 25.0, lead_time = 0.5, lag_time = 2.0, servo_time = 0.5,
        opening_rate = 5.0, closing_rate = 5.0, stage_times = [0.2, 6.0, 0.4, 3.0],
        first_shaft = [0.2, 0.0, 0.3, 0.1], second_shaft = [0.0, 0.25, 0.0, 0.15],
        start_power = 0.5)
    m = Exact(
        [((25.0, 12.5), (1.0, 2.0)), ((1.0, 0.0), (1.0, 0.5)), lagged(1.0, 0.2),
            lagged(1.0, 6.0), lagged(1.0, 0.4), lagged(1.0, 3.0)],
        [(1, -1, 1.0), (2, 1, -1.0), (2, -2, 1.0), (3, 2, 1.0), (4, 3, 1.0), (5, 4, 1.0),
            (6, 5, 1.0)],
        [[(3, 0.2), (5, 0.3), (6, 0.1)], [(4, 0.25), (6, 0.15)]], 2)
    record("GR09", "governor and steam turbine, both shafts",
        against(b, m, [0.004, 0.1]; base = [0.3, 0.2]), TIGHT)

    # For an ideal turbine without losses the power follows the gate as (1 - s T) / (1 + s T/2)
    b = HydroGovernor(
        droop = 0.05, transient_droop = 0.4, reset_time = 5.0, pilot_time = 0.05,
        servo_time = 0.2, water_time = 1.3, start_power = 0.5, opening_rate = 5.0,
        closing_rate = 5.0)
    m = Exact(
        [lagged(5.0, 0.05), summed(1.0), washed(2.0, 5.0), leading(-1.3, 0.65)],
        [(1, -1, -1.0), (1, -2, 0.05), (1, 2, -0.05),
            (1, 3, -1.0), (2, 1, 1.0), (3, 2, 1.0),
            (4, 2, 1.0)],
        [[(4, 1.0)]], 2)
    record("GR10", "governor and water turbine",
        against(b, m, [0.004, 0.1]; base = [0.5]), TIGHT)
end
