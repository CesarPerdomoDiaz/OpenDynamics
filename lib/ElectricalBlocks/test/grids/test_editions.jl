# Exciters in their form of 2016, the exciters that are new there, the stabiliser with two inputs
# and the controller of the load.

"Step all inputs of an exciter that is fed from a constant source."
function steps(b, m, sizes; stop = 4.0)
    rest = [p.name == "terminal_voltage" ? 1.0 : p.name == "field_current" ? 2.0 : 0.0
            for p in EB.inports(b)]
    return against(b, m, sizes; rest, base = [2.0], stop)
end
"The first pieces of a diagram: a regulator of three parts, then a lag for the measurement."
pid(p, i, d, t, tr) = [plain(p), summed(i), washed(d, t), lagged(1.0, tr)]
"Wires from the inputs voltage, reference and stabiliser to these pieces."
function entering()
    [(4, -1, 1.0);
     [(k, from, w) for k in 1:3 for (from, w) in ((-2, 1.0), (-3, 1.0), (4, -1.0))]]
end
all_three(to) = [(to, k, 1.0) for k in 1:3]
const SMALL = [0.004, 0.006, -0.004, 0.1]

@testset "2016: linear" begin
    b = ACExciter(; lead_time = 0.5, lag_time = 4.0, gain = 100.0, time = 0.03,
        exciter_constant = 1.1, exciter_time = 0.9, commutation = 0.15, demagnetisation = 0.35,
        feedback_gain = 0.04, feedback_time = 0.9, STRAIGHT..., underexcitation = "sum")
    m = Exact(
        [leading(0.5, 4.0), lagged(100.0, 0.03),
            ((1.0, 0.0), (1.1, 0.9)), washed(0.04, 0.9),
            plain(1.0)],
        [(1, -1, -1.0), (1, -2, 1.0), (1, -3, 1.0),
            (1, -5, 1.0), (1, 4, -1.0), (2, 1, 1.0),
            (3, 2, 1.0), (3, -4, -0.35), (5, 3, 1.1), (5, -4, 0.35), (4, 5, 1.0)],
        [[(3, 1.0), (-4, -0.15 / sqrt(3))]], 5)
    record("GR20", "alternator, 2016: steps of five inputs", steps(b, m, [SMALL; 0.005]), TIGHT)

    supply = 1.6
    fed = (; source = "independent", voltage_gain = supply)
    parts = (; proportional_gain = 12.0, integral_gain = 6.0, derivative_gain = 0.8,
        derivative_time = 0.1, filter_time = 0.02)
    b = DCExciterPID(; fed..., parts..., gain = 1.5, time = 0.04, exciter_constant = 0.9,
        exciter_time = 0.6, feedback_gain = 0.03, feedback_time = 0.7, STRAIGHT...)
    m = Exact(
        [pid(12.0, 6.0, 0.8, 0.1, 0.02); lagged(1.5, 0.04); ((1.0, 0.0), (0.9, 0.6));
         washed(0.03, 0.7)],
        [entering(); all_three(5); (6, 5, supply); (7, 6, 1.0);
         [(k, 7, -1.0) for k in 1:3]], [[(6, 1.0)]], 3)
    record("GR20", "DC machine with PID regulator, 2016: steps of three inputs",
        steps(b, m, SMALL[1:3]), TIGHT)

    machine = (; exciter_constant = 1.1, exciter_time = 0.9, commutation = 0.15,
        demagnetisation = 0.35, STRAIGHT...)
    b = ACExciterPID(; fed..., parts..., machine..., gain = 1.5, time = 0.03,
        stabiliser_place = "late")
    m = Exact(
        [pid(12.0, 6.0, 0.8, 0.1, 0.02); lagged(1.5, 0.03); ((1.0, 0.0), (1.1, 0.9))],
        [entering(); all_three(5); (6, 5, supply); (6, -4, -0.35)],
        [[(6, 1.0), (-4, -0.15 / sqrt(3))]], 4)
    record("GR20", "alternator with PID regulator: steps of four inputs", steps(b, m, SMALL), TIGHT)

    b = ACExciterFieldCurrent(;
        fed..., parts..., machine..., inner_proportional_gain = 8.0,
        inner_integral_gain = 3.0, voltage_feedback = 0.05, current_feedback = 0.1,
        feedback_gain = 0.02, feedback_time = 0.8)
    # 5 and 6: inner regulator, 7: exciter, 8: its field current, 9: feedback, 10: field voltage
    m = Exact(
        [pid(12.0, 6.0, 0.8, 0.1, 0.02); plain(8.0); summed(3.0); ((1.0, 0.0), (1.1, 0.9));
         plain(1.0); washed(0.02, 0.8); plain(1.0)],
        [entering(); [(k, 9, -1.0) for k in 1:3]; all_three(5); all_three(6);
         [(k, from, w) for k in 5:6 for (from, w) in ((10, -0.05), (8, -0.1))];
         (7, 5, supply); (7, 6, supply); (7, -4, -0.35); (8, 7, 1.1); (8, -4, 0.35);
         (9, 8, 1.0); (10, 7, 1.0); (10, -4, -0.15 / sqrt(3))], [[(10, 1.0)]], 4)
    record("GR20", "alternator with regulator of its field current: four inputs",
        steps(b, m, SMALL), TIGHT)
end

@testset "2016: linear, static" begin
    # the limiter of the field current works all the time, above 1.5
    b = StaticExciter(; lead_time = 1.0, lag_time = 5.0, second_lead_time = 0.1,
        second_lag_time = 0.02, gain = 100.0, time = 0.02, feedback_gain = 0.02,
        feedback_time = 0.7, current_limit = 1.5, current_gain = 0.8, stabiliser_place = "late",
        filter_time = 0.02)
    m = Exact(
        [leading(1.0, 5.0), leading(0.1, 0.02), lagged(100.0, 0.02), plain(1.0),
            washed(0.02, 0.7), lagged(1.0, 0.02)],
        [(6, -1, 1.0), (1, 6, -1.0), (1, -2, 1.0),
            (1, 5, -1.0), (2, 1, 1.0), (3, 2, 1.0),
            (4, 3, 1.0), (4, -3, 1.0), (4, -4, -0.8), (5, 4, 1.0)], [[(4, 1.0)]], 4)
    record("GR21", "static exciter, 2016: steps of four inputs", steps(b, m, SMALL), TIGHT)

    supply, worst = 5.0, 0.0
    fed = (; source = "independent", voltage_gain = supply, commutation = 0.0)
    for (ta, tg) in ((0.03, 0.05), (0.03, 0.0), (0.0, 0.05), (0.0, 0.0))
        b = SourceControlledExciter(; fed..., proportional_gain = 3.0, integral_gain = 2.0,
            time = ta, inner_proportional_gain = 1.5, inner_integral_gain = 4.0,
            inner_feedback = 0.12, feedback_time = tg)
        m = Exact(
            [plain(3.0), summed(2.0), plain(1.5), summed(4.0), lagged(1.0, ta),
                plain(supply), lagged(0.12, tg)],
            [[(k, from, w) for k in 1:2 for (from, w) in ((-1, -1.0), (-2, 1.0), (-3, 1.0))];
             [(k, from, w) for k in 3:4 for (from, w) in ((1, 1.0), (2, 1.0), (7, -1.0))];
             (5, 3, 1.0); (5, 4, 1.0); (6, 5, 1.0); (7, 6, 1.0)], [[(6, 1.0)]], 4)
        worst = max(worst, steps(b, m, SMALL; stop = 3.0))
    end
    record("GR21", "two regulators, 2016, with and without lags", worst, TIGHT)

    worst, supply = 0.0, 1.3
    for (ta, tg) in ((0.02, 0.05), (0.0, 0.05), (0.0, 0.0))
        b = StaticExciterFeedforward(;
            fed..., voltage_gain = supply, proportional_gain = 10.0,
            integral_gain = 20.0, direct_gain = 0.7, inner_gain = 1.4, inner_feedback = 0.9,
            time = ta, feedback_time = tg)
        m = Exact(
            [plain(10.0), summed(20.0), plain(1.0),
                lagged(1.0, ta), plain(supply), lagged(0.9, tg)],
            [[(k, from, w) for k in 1:2 for (from, w) in ((-1, -1.0), (-2, 1.0), (-3, 1.0))];
             (3, 1, 2.1); (3, 2, 2.1); (3, 6, -1.4); (4, 3, 1.0); (5, 4, 1.0); (6, 5, 1.0)],
            [[(5, 1.0)]], 4)
        worst = max(worst, steps(b, m, SMALL; stop = 3.0))
    end
    record("GR21", "direct way past the inner regulator, with and without lags", worst, TIGHT)

    b = StaticExciterFieldCurrent(; fed..., voltage_gain = supply, proportional_gain = 4.0,
        integral_gain = 8.0, inner_proportional_gain = 3.0, inner_integral_gain = 6.0,
        current_feedback = 0.9, feedback_time = 0.04, gain = 1.2, time = 0.02)
    m = Exact(
        [plain(4.0), summed(8.0), lagged(0.9, 0.04),
            plain(3.0), summed(6.0), lagged(1.2, 0.02)],
        [[(k, from, w) for k in 1:2 for (from, w) in ((-1, -1.0), (-2, 1.0), (-3, 1.0))];
         (3, -4, 1.0);
         [(k, from, w) for k in 4:5 for (from, w) in ((1, 1.0), (2, 1.0), (3, -1.0))];
         (6, 4, 1.0); (6, 5, 1.0)], [[(6, supply)]], 4)
    record("GR21", "regulator of the field current: steps of four inputs", steps(b, m, SMALL), TIGHT)

    # Three paths. With a limiter at its gate from the start, its path takes over at once, and
    # what enters it jumps from the error at rest to the signal of the limiter.
    worst = 0.0
    times = (; regulator_times = [1.0, 5.0, 0.3, 0.1], under_times = [0.5, 2.0, 0.0, 0.05],
        over_times = [0.2, 0.4, 0.1, 0.06])
    path(q) = [leading(q[1], q[2]), leading(q[3], q[4]), lagged(1.0, 0.01)]
    chain(gain) = [(1, -1, 1.0), (2, 1, 1.0), (3, 2, gain)]
    b = StaticExciterPaths(; times..., gain = 100.0, time = 0.01, commutation = 0.05)
    m = Exact(path(times.regulator_times),
        [(1, -1, -1.0); (1, -2, 1.0); (1, -3, 1.0); chain(100.0)[2:3]; (3, -4, -0.05)],
        [[(3, 1.0)]], 4)
    worst = max(worst, steps(b, m, SMALL))
    still = ["b.terminal_voltage" => t -> 1.0, "b.reference" => t -> 0.0,
        "b.stabiliser" => t -> 0.0, "b.field_current" => t -> 2.0]
    for (limiter, q, level) in (("underexcitation", times.under_times, 0.025),
        ("overexcitation", times.over_times, 0.015))
        b = StaticExciterPaths(; times..., gain = 100.0, time = 0.01, (Symbol(limiter) => "gate",)...)
        r = simulate(["b" => b], [], 2.0; inputs = [still; "b.$limiter" => t -> level],
            reltol = 1e-11, abstol = 1e-13)
        keep = 2:7:length(r.t)
        wanted = answers(Exact(path(q), chain(100.0), [[(3, 1.0)]], 1), [0.0],
            fill(level - 0.021, 1, 1), r.t[keep])       # (2 + 0.05 · 2) / 100 at rest
        worst = max(worst, maximum(abs(r["b.field_voltage"][k] - 2.0 - v[1])
        for (k, v) in zip(keep, wanted)))
    end
    record("GR21", "three paths, each of them in charge", worst, TIGHT)
end

@testset "loops that act at once" begin
    # The value at the rectifier acts back on itself. The test looks for it by halving, with the
    # limits and gates in their order, for 20000 random inputs and states of each exciter.
    seed = Ref(1)
    draw(low, high) = (seed[] = (seed[] * 48271) % 2147483647;
        low + (high - low) * seed[] / 2147483647)
    function halving(f)                            # f falls, so v - f(v) rises
        low, high = -1e3, 1e3
        for _ in 1:70
            mid = (low + high) / 2
            mid < f(mid) ? (low = mid) : (high = mid)
        end
        return (low + high) / 2
    end
    y, z = (fill(0.0),), [0.0]
    for (name, make) in (("two regulators", SourceControlledExciter),
        ("direct way", StaticExciterFeedforward))
        two = make === SourceControlledExciter
        common = (;
            time = 0.0, feedback_time = 0.0, source = "independent", voltage_gain = 2.0,
            commutation = 0.0, underexcitation = "output gate", overexcitation = "output gate",
            integral_gain = 0.0, start_field_voltage = 1.0, bridge_lower = -0.9,
            bridge_upper = 0.8)
        b = two ?
            make(; common..., inner_feedback = 0.4, highest_feedback = 0.5,
            inner_lower = -0.6, inner_upper = 0.7, proportional_gain = 1.0, lower = -2.0,
            upper = 2.0, inner_proportional_gain = 1.5) :
            make(; common..., inner_feedback = 0.4, lower = -0.6, upper = 0.7,
            proportional_gain = 1.0, current_limit = 1.0, current_gain = 1.0,
            regulator_lower = -2.0, regulator_upper = 2.0, start_field_current = 0.1)
        worst, hits = 0.0, Dict{Symbol, Int}()
        for _ in 1:20_000
            a, i = draw(-1.9, 1.9), draw(0.0, 1.6)
            under, over = draw(-1.5, 1.0), draw(-1.3, 1.5)
            top = two ? Inf : max(1.0 - i, -0.6)
            function at_rectifier(v)
                back = 0.4 * 2.0 * v
                sum = two ? 1.5 * (a - min(back, 0.5)) :
                      (c = clamp(a, -2.0, min(2.0, top)); c + (c - back))
                steps = [:lower => max(sum, -0.6), :upper => 0.7, :under => under,
                    :over => over, :top => top, :low => -0.9, :high => 0.8]
                q, why = steps[1][2],
                sum < -0.6 ? :lower : two && back > 0.5 ? :feedback : :free
                for (k, (what, limit)) in enumerate(steps[2:end])
                    new = what in (:under, :low) ? max(q, limit) : min(q, limit)
                    new != q && (why = what)
                    q = new
                end
                return q, why
            end
            v = halving(q -> at_rectifier(q)[1])
            why = at_rectifier(v)[2]
            hits[why] = get(hits, why, 0) + 1
            u = Tuple(fill(q) for q in (1.0, a - b.reference + 1.0, 0.0, i, under, over))
            outputs!(y, b, b.start, z, u, 0.0)
            worst = max(worst, abs(y[1][] - 2.0v))
        end
        record("GR22", "$name: output against a search by halving", worst, 1e-12)
        expected = (
            :free, :lower, :upper, :under, :over, :low, :high, two ? :feedback : :top)
        record("GR22", "  limits that were not reached at least 20 times",
            count(q -> get(hits, q, 0) < 20, expected), 0)
    end
end

@testset "2016: limits" begin
    # The highest field current of an exciter, for every form of saturation: at the highest
    # voltage the field current is exactly that.
    worst = 0.0
    for saturation in ("quadratic", "scaled quadratic", "exponential"), i in 0.0:0.5:9.0

        b = ACExciter(; saturation, highest_field_current = 9.0, demagnetisation = 0.4)
        v = Grids.highest(b.machine, i)
        worst = max(worst, abs(Grids.field(b.machine, v, i) - 9.0))
    end
    record("GR23", "field current at the highest voltage", worst, 1e-12)

    # A step of the reference sends the drive to 6. The voltage rises until the field current is
    # at its limit of 5, follows the limit when the load falls, and leaves as soon as the drive,
    # which decays after the step back, is below 5.
    ta, te, ke, kd = 0.05, 0.4, 1.0, 0.5
    b = ACExciter(; gain = 100.0, time = ta, exciter_time = te, exciter_constant = ke,
        demagnetisation = kd, commutation = 0.0, STRAIGHT..., feedback_gain = 0.0,
        lower = -20.0, upper = 20.0, highest_drive = 6.0, highest_field_current = 5.0)
    load(t) = t < 1.5 ? 2.0 : 1.0
    r = simulate(["b" => b], [], 3.0;
        inputs = ["b.terminal_voltage" => t -> 1.0, "b.stabiliser" => t -> 0.0,
            "b.reference" => t -> t < 2 ? 0.1 : 0.0, "b.field_current" => load], stops = [
            1.5, 2.0])
    t1 = ta * log(10 / 7)                                # regulator from 3 towards 13, at 6
    _, z1 = twolags(t1, 2.0, 2.0, 12.0, ta, te, ke)      # all less the load of 1
    t2 = t1 + te * log((5.0 - z1) / (5.0 - 4.0))         # from there towards 6 - 1, up to 5 - 1
    top = 13 - 10exp(-2 / ta)                            # the regulator at t = 2, behind the limit
    t3 = 2 + ta * log((top - 3) / 2)
    function exact(t)
        t < t1 && return twolags(t, 2.0, 2.0, 12.0, ta, te, ke)[2]
        t < t2 && return 5 + (z1 - 5) * exp(-(t - t1) / te)
        t < t3 && return 5 - 0.5load(t)
        return twolags(t - t3, 4.5, 4.5, 2.5, ta, te, ke)[2]
    end
    late = [k for k in eachindex(r.t) if r.t[k] != 1.5]
    record("GR23", "exciter at its highest field current",
        maximum(abs(r["b.field_voltage"][k] - exact(r.t[k])) for k in late), 1e-9)

    # The limiter of the field current: above 1.5 it takes 4 times the excess from the voltage.
    b = StaticExciter(; gain = 100.0, time = 0.1, current_limit = 1.5, current_gain = 4.0,
        start_field_current = 1.0, commutation = 0.0)
    r = simulate(["b" => b], [], 3.0;
        inputs = ["b.terminal_voltage" => t -> 1.0, "b.stabiliser" => t -> 0.0,
            "b.reference" => t -> 0.0, "b.field_current" => t -> 1.0 + t / 4])
    record("GR23", "limiter of the field current, static exciter",
        worst_of(t -> 2.0 - max(0.0, t - 2), r, "b.field_voltage"), 1e-9)
    # and the one at a gate: it leaves 10 (3 - I)
    b = StaticExciterFeedforward(; time = 0.0, feedback_time = 0.0, inner_feedback = 0.0,
        source = "independent", commutation = 0.0, current_limit = 3.0, current_gain = 10.0)
    r = simulate(["b" => b], [], 3.0;
        inputs = ["b.terminal_voltage" => t -> 1.0, "b.stabiliser" => t -> 0.0,
            "b.reference" => t -> 0.0, "b.field_current" => t -> 2.0 + t / 2])
    # the voltage regulator gives 1, limited to the same value, and passes with a gain of 2,
    # but not below -4
    record("GR23", "limiter of the field current at a gate",
        worst_of(
            t -> (q = max(10 * (1 - t / 2), -4.0); min(q, max(2min(1.0, q), -4.0))), r,
            "b.field_voltage"), 1e-9)
end

"The voltage behind a rectifier, in the three ranges of its load."
function loaded(v, drop)
    i = drop / v
    return v * (i <= sqrt(3) / 4 ? 1 - i / sqrt(3) :
            i <= 0.75 ? sqrt(0.75 - i^2) : sqrt(3) * max(1 - i, 0.0))
end

@testset "2016: with their curves" begin
    # As in GR17, the equations are written once more in another form and solved with fixed steps.
    v(t) = t < 0.5 ? 1.0 : 0.85
    vs(t) = t < 0.5 ? 0.0 : 0.02
    i(t) = t < 0.5 ? 2.0 : 3.0
    active(t) = t < 0.5 ? 0.8 : 1.1
    reactive(t) = t < 0.5 ? 0.3 : 0.6
    given(b) = ["b.$(p.name)" => Dict("terminal_voltage" => v, "stabiliser" => vs,
                    "reference" => (t -> 0.0), "field_current" => i, "active_current" =>
                        active,
                    "reactive_current" => reactive)[p.name] for p in EB.inports(b)]
    # K_P V + j (K_I + K_P X) I in real numbers
    gross(t) = hypot(1.2v(t) + (0.3 + 0.12) * reactive(t), (0.3 + 0.12) * active(t))
    source = (; voltage_gain = 1.2, current_gain = 0.3, source_reactance = 0.1,
        source_commutation = 0.1, highest_supply = 9.0)
    # the limits are far away, because they have tests of their own
    wide = (; lower = -99.0, upper = 99.0)
    regulator = (; regulator_lower = -99.0, regulator_upper = 99.0)
    inner = (; inner_lower = -999.0, inner_upper = 999.0)
    function ended(f, x, b)
        x = march((x, t) -> f(x, 0.0), x, 0.5, 4000)
        x = march(f, x, 2.0, 12000; from = 0.5)
        r = simulate(["b" => b], [], 2.0; inputs = given(b), stops = [0.5])
        return x, last(r, "b.field_voltage")
    end
    root(e) = max(0.0, sqrt(0.1) + (sqrt(0.5) - sqrt(0.1)) * (e - 2.0) / 2.0)
    curve = (; voltage_1 = 2.0, factor_1 = 0.1, voltage_2 = 4.0, factor_2 = 0.5)

    b = DCExciterPID(; source..., wide..., curve..., feedback_gain = 0.03)
    function direct(x, t)
        e, amplifier, total, slow, memory = x
        iron = e + e * root(e)^2
        error = b.reference + vs(t) - v(t) - 0.03 * (e - memory)
        [(amplifier * loaded(gross(t), 0.1iron) - iron) / 0.8,
            (20error + total + 2 * (error - slow) / 0.05 - amplifier) / 0.05, 10error,
            (error - slow) / 0.05, e - memory]
    end
    x, found = ended(direct, [2.0, b.start[5], b.start[2], 0.0, 2.0], b)
    record("GR24", "DC machine with a source of its own", abs(found - x[1]), 1e-8)

    machine = (;
        curve..., commutation = 0.5, demagnetisation = 0.4, highest_field_current = 99.0)
    b = ACExciterPID(; source..., wide..., regulator..., machine..., derivative_gain = 1.0)
    function alternator(x, t)
        e, amplifier, total, slow = x
        iron = e + e * root(e)^2 + 0.4i(t)
        error = b.reference + vs(t) - v(t)
        [amplifier * loaded(gross(t), 0.1iron) - iron,
            (50error + total + (error - slow) / 0.05 - amplifier) / 0.02, 10error,
            (error - slow) / 0.05]
    end
    x, found = ended(alternator, [b.start[7], b.start[5], b.start[2], 0.0], b)
    record("GR24", "alternator with PID regulator", abs(found - loaded(x[1], 0.5 * 3.0)), 1e-8)

    for (supplied_by, name) in (("source", "fed from the source"),
        ("field voltage", "fed from the field voltage"))
        b = ACExciterFieldCurrent(;
            source..., regulator..., inner..., machine..., supplied_by, own_supply = 0.4,
            inner_integral_gain = 2.0, voltage_feedback = 0.05, feedback_gain = 0.02)
        function nested(x, t)
            e, total, second, memory = x
            iron, out = e + e * root(e)^2 + 0.4i(t), loaded(e, 0.5i(t))
            error = b.reference + vs(t) - v(t) - 0.02 * (iron - memory)
            gap = 20error + total - 0.05out - 0.1iron
            power = supplied_by == "source" ? loaded(gross(t), 0.1iron) : 0.4out
            [(20gap + second) * power - iron, 5error, 2gap, iron - memory]
        end
        x, found = ended(nested, [b.start[8], b.start[2], b.start[5], b.start[7]], b)
        record("GR24", "regulator of the exciter's field current, $name",
            abs(found - loaded(x[1], 1.5)), 1e-8)
    end

    # the second source, which adds voltage from the stator current
    b = StaticExciterFieldCurrent(;
        wide..., regulator..., inner..., second_gain = 0.5, second_commutation = 0.05,
        source = "independent", voltage_gain = 1.2, commutation = 0.1, inner_integral_gain = 0.0)
    function added_to(x, t)
        s, total, current = x
        a = 5 * (b.reference + vs(t) - v(t)) + total
        [
            (5 * (a - current) - s) / 0.01, 10 * (b.reference + vs(t) - v(t)), (i(t) -
                                                                                current) /
                                                                               0.01]
    end
    volts(s, t) = s * loaded(1.2, 0.1i(t)) +
                  loaded(0.5hypot(active(t), reactive(t)), 0.05i(t))
    x, found = ended(added_to, [b.start[7], b.start[2], 2.0], b)
    record("GR24", "static exciter with a second source", abs(found - volts(x[1], 2.0)), 1e-8)
end

@testset "stabiliser with two inputs" begin
    open_ = (; lower_1 = -9.0, upper_1 = 9.0, lower_2 = -9.0, upper_2 = 9.0, lower = -9.0,
        upper = 9.0)
    b = DualStabiliser(; open_..., washouts_1 = [2.0, 3.0], transducer_1 = 0.02,
        washouts_2 = [2.5, 0.0], transducer_2 = 1.5, gain_2 = 0.4, gain_3 = 0.8,
        ramp_lead = 0.2, ramp_lag = 0.1, ramp_lags = 2, ramp_stages = 2, gain = 6.0,
        leads = [0.2, 0.15, 0.0, 0.1], lags = [0.03, 0.04, 0.0, 0.05])
    m = Exact(
        [washed(2.0, 2.0), washed(3.0, 3.0), lagged(1.0, 0.02), washed(2.5, 2.5),
            lagged(0.4, 1.5), leading(0.2, 0.1), lagged(1.0, 0.1), leading(0.2, 0.1),
            lagged(1.0, 0.1), leading(0.2, 0.03), leading(0.15, 0.04), leading(0.1, 0.05)],
        [(1, -1, 1.0), (2, 1, 1.0), (3, 2, 1.0), (4, -2, 1.0), (5, 4, 1.0), (6, 3, 1.0),
            (6, 5, 0.8), (7, 6, 1.0), (8, 7, 1.0), (9, 8, 1.0), (10, 9, 6.0), (10, 5, -6.0),
            (11, 10, 1.0), (12, 11, 1.0)], [[(12, 1.0)]], 2)
    record("GR25", "stabiliser with two inputs: steps of both",
        against(b, m, [0.01, 0.05]; rest = [1.0, 0.8], base = [0.0]), TIGHT)

    # What the filter is for: a turbine that slowly gives more power is no swing. While the power
    # rises steadily and the speed stays, the signal dies away, although nothing washes it out.
    b = DualStabiliser(; open_..., washouts_1 = [0.0, 0.0], washouts_2 = [0.0, 0.0],
        transducer_2 = 2.0)
    r = simulate(
        ["b" => b], [], 40.0; inputs = ["b.first" => t -> 0.0, "b.second" => t -> 0.1t],
        reltol = 1e-11)
    @test maximum(abs, r["b.signal"]) > 1e-3
    record("GR25", "signal left while the power rises steadily", abs(last(r, "b.signal")), 1e-7)

    # The switch: off below 0.2, on above 0.3. The power is 0.4 - 0.1 t up to t = 3, then rises.
    b = DualStabiliser(;
        open_..., switched = true, washouts_1 = [1.0, 0.0], ramp_stages = 0,
        gain = 1.0, gain_3 = 0.0, gain_2 = 0.0, leads = zeros(4), lags = zeros(4))
    r = simulate(["b" => b], [], 6.0;
        inputs = ["b.first" => t -> t, "b.second" => t -> 0.0,
            "b.power" => t -> 0.1 + 0.1abs(t - 3)])
    # the washout makes 1 - exp(-t) of the ramp
    record("GR25", "switched off and on by the power",
        worst_of(t -> t < 2 || t >= 5 ? 1 - exp(-t) : 0.0, r, "b.signal"), 1e-9)
end

@testset "load controller" begin
    b = LoadController(
        transducer_time = 0.5, frequency_bias = 5.0, proportional_gain = 0.3,
        integral_gain = 0.2, highest_error = 1.0, limit = 1.0)
    m = Exact([lagged(1.0, 0.5), plain(0.3), summed(0.2)],
        [(1, -1, 1.0);
         [(k, from, w) for k in 2:3 for (from, w) in ((1, -1.0), (-2, -5.0), (-3, 1.0))]],
        [[(2, 1.0), (3, 1.0)]], 3)
    record("GR26", "load controller: steps of three inputs",
        against(b, m, [0.02, 0.002, 0.03]; rest = [0.8, 0, 0], base = [0.0]), TIGHT)

    # The set value rises by 0.3, of which 0.1 counts. The reference rises by 0.02 per second up
    # to its limit of 0.05, at t = 2.5. At t = 4 the set value falls by 0.05 below the power; with
    # a dead band of 0.01 the reference falls by 0.008 per second.
    b = LoadController(integral_gain = 0.2, limit = 0.05, deadband = 0.01)
    r = simulate(["b" => b], [], 6.0;
        inputs = ["b.power" => t -> 0.8, "b.speed" => t -> 0.0,
            "b.load_setting" => t -> t < 4 ? 0.3 : -0.05], stops = [4.0])
    record("GR26", "load controller at its limits",
        worst_of(t -> t < 4 ? min(0.05, 0.02t) : 0.05 - 0.008 * (t - 4), r, "b.load_reference"), 1e-9)

    # Behind a governor, on a grid that holds the speed. The grid runs slow by 0.001: the governor
    # opens the valve, and the controller lets it, as far as the change of speed is worth.
    parts = [
        "load" => LoadController(transducer_time = 0.5, integral_gain = 0.1,
            frequency_bias = 20.0, highest_error = 1.0),
        "governor" => SteamGovernor(droop = 0.05, lead_time = 0.0, lag_time = 0.5)]
    r = simulate(parts,
        ["load.load_reference" => "governor.load_reference",
            "governor.power" => "load.power"],
        4.0;
        inputs = ["load.speed" => t -> -0.001, "governor.speed" => t -> -0.001,
            "load.load_setting" => t -> t < 1 ? 0.0 : 0.05], stops = [1.0], reltol = 1e-11,
        abstol = 1e-13)
    m = Exact([lagged(1.0, 0.5), summed(0.1), lagged(1.0, 0.4), lagged(1.0, 0.5)],
        [(1, 4, 1.0), (2, 1, -1.0), (2, -1, -20.0),
            (2, -2, 1.0), (3, 2, 1.0), (3, -1, -20.0),
            (4, 3, 1.0)], [[(4, 1.0)]], 2)
    keep = [k for k in 2:5:length(r.t) if r.t[k] != 1]
    wanted = answers(m, [0.0, 1.0], [-0.001 -0.001; 0.0 0.05], r.t[keep])
    record("GR26", "with a governor and its turbine",
        maximum(abs(r["governor.power"][k] - 0.8 - w[1]) for (k, w) in zip(keep, wanted)), 1e-9)
end
