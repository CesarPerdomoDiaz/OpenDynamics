# The exciters of the form of 2016 that came last: with a second stage, a regulator that feeds
# itself, thyristors, a chopper, and a path for each limiter. And the stabiliser with integrators.

const FED = (; source = "independent", voltage_gain = 1.6)

"A limiter that is in charge from the start, and a constant signal of the stabiliser."
function incharge(b, limiter, level, m, inputs)
    r = simulate(["b" => b], [], 2.0;
        inputs = ["b.terminal_voltage" => t -> 1.0, "b.reference" => t -> 0.0,
            "b.stabiliser" => t -> 0.001, "b.field_current" => t -> 2.0,
            "b.$limiter" => t -> level], reltol = 1e-11, abstol = 1e-13)
    keep = 2:7:length(r.t)
    wanted = answers(m, [0.0], reshape(inputs, :, 1), r.t[keep])
    return maximum(abs(r["b.field_voltage"][k] - 2.0 - v[1])
    for (k, v) in zip(keep, wanted))
end

@testset "more exciters: linear" begin
    machine = (; exciter_constant = 1.1, exciter_time = 0.9, commutation = 0.15,
        demagnetisation = 0.35, STRAIGHT...)
    behind = (-4, -0.15 / sqrt(3))                     # what the diodes lose
    exciter = ((1.0, 0.0), (1.1, 0.9))
    b = ACExciter(; machine..., lead_time = 0.5, lag_time = 4.0, gain = 100.0, time = 0.03,
        second_gain = 1.5, current_feedback = 0.3, feedback_gain = 0.04, feedback_time = 0.9,
        underexcitation = "sum")
    # 5: field current of the exciter, 6: second stage
    m = Exact(
        [leading(0.5, 4.0), lagged(100.0, 0.03), exciter, washed(0.04, 0.9), plain(1.0),
            plain(1.5)],
        [(1, -1, -1.0), (1, -2, 1.0), (1, -3, 1.0),
            (1, -5, 1.0), (1, 4, -1.0), (2, 1, 1.0),
            (6, 2, 1.0), (6, 5, -0.3), (3, 6, 1.0), (3, -4, -0.35), (5, 3, 1.1),
            (5, -4, 0.35), (4, 5, 1.0)], [[(3, 1.0), behind]], 5)
    record("GR45", "alternator with a second stage: steps of five inputs",
        steps(b, m, [SMALL; 0.005]), TIGHT)

    b = ACExciter(; machine..., gain = 100.0, time = 0.03, feedback_from = "regulator",
        feedback_gain = 0.04, feedback_time = 0.9, feedback_lead_time = 0.3,
        feedback_lag_time = 0.1)
    m = Exact([lagged(100.0, 0.03), exciter, washed(0.04, 0.9), leading(0.3, 0.1)],
        [(1, -1, -1.0), (1, -2, 1.0), (1, -3, 1.0), (1, 4, -1.0), (2, 1, 1.0),
            (2, -4, -0.35), (3, 1, 1.0), (4, 3, 1.0)], [[(2, 1.0), behind]], 4)
    record("GR45", "feedback from the regulator: steps of four inputs", steps(b, m, SMALL), TIGHT)

    b = ACExciterControlled(; lead_time = 1.0, lag_time = 10.0, filter_time = 0.02)
    m = Exact([leading(1.0, 10.0), lagged(200.0, 0.02), lagged(1.0, 0.02)],
        [(3, -1, 1.0), (1, 3, -1.0), (1, -2, 1.0), (1, -3, 1.0), (2, 1, 1.0)], [[(2, 1.0)]], 4)
    record("GR45", "alternator and thyristors: steps of four inputs", steps(b, m, SMALL), TIGHT)

    worst = 0.0
    for (from, acts) in ((15.0, 0.0), (1.0, 1.0))      # the limiter rests, or works all the time
        b = ACExciterTerminalFed(; machine..., gain = 50.0, second_lead_time = 0.5,
            second_lag_time = 4.0, limiter_reference = from, limiter_gain = 5.0)
        m = Exact(
            [((50.0, 5.0), (1.0, 0.05)), leading(0.5, 4.0), exciter, plain(1.0),
                ((5.0, 0.1), (1.0, 0.1))],
            [(1, -1, -1.0), (1, -2, 1.0), (1, -3, 1.0), (2, 1, 1.0), (3, 2, 1.0),
                (3, 5, -acts), (3, -4, -0.35), (4, 3, 1.1), (4, -4, 0.35), (5, 4, 1.0)],
            [[(3, 1.0), behind]], 4)
        worst = max(worst, steps(b, m, SMALL))
    end
    record("GR45", "regulator fed from the terminals, its limiter at rest and at work", worst, TIGHT)

    b = ACExciterPowerStage(;
        FED..., machine..., proportional_gain = 12.0, integral_gain = 6.0,
        derivative_gain = 0.8, derivative_time = 0.1, filter_time = 0.02,
        inner_integral_gain = 3.0)
    # 5: measured field current, 6 and 7: inner regulator, 8: amplifier, 10: field current
    m = Exact(
        [pid(12.0, 6.0, 0.8, 0.1, 0.02); lagged(0.2, 0.01); plain(5.0); summed(3.0);
         lagged(20.0, 0.005); exciter; plain(1.0)],
        [entering(); (5, 10, 1.0); all_three(6); all_three(7); (6, 5, -1.0); (7, 5, -1.0);
         (8, 6, 1.0); (8, 7, 1.0); (9, 8, 1.6); (9, -4, -0.35); (10, 9, 1.1);
         (10, -4, 0.35)],
        [[(9, 1.0), behind]], 4)
    record("GR45", "alternator with power stage: steps of four inputs", steps(b, m, SMALL), TIGHT)

    # the regulator with three parts is K (1 + 1 / (s T)) times a lead of 0.5 + 0.5/4 and a lag of 0.5/4
    three(k, t) = [leading(0.625, 0.125), plain(k), summed(k / t)]
    worst = 0.0
    for (place, late) in (("error", 0.0), ("own path while a limiter acts", 0.0), (
        "own path", 1.0))
        b = ACExciterPaths(; FED..., machine..., gain = 10.0, integral_time = 1.5,
            filter_time = 0.02, stabiliser_place = place)
        m = Exact([lagged(1.0, 0.02); three(10.0, 1.5); three(10.0, 1.5); exciter],
            [(1, -1, 1.0); (2, 1, -1.0); (2, -2, 1.0); (2, -3, 1 - late); (3, 2, 1.0);
             (4, 2, 1.0); (5, -3, late); (6, 5, 1.0); (7, 5, 1.0);
             [(8, k, 1.6) for k in (3, 4, 6, 7)]; (8, -4, -0.35)], [[(8, 1.0), behind]], 4)
        worst = max(worst, steps(b, m, SMALL))
    end
    record("GR45", "alternator with three regulators, places of the stabiliser", worst, TIGHT)
    # A limiter at its gate from the start. Its regulator is in charge at once, and the signal of
    # the stabiliser, 0.001, takes its own path.
    worst = 0.0
    for (limiter, level, own, first) in ((
        "underexcitation", 0.004, [plain(8.0), summed(8.0 / 3)], 1.0),
        ("overexcitation", -0.004, [plain(5.0), summed(5.0 / 4)], 0.0))
        b = ACExciterPaths(; FED..., machine..., gain = 10.0, integral_time = 1.5,
            under_gain = 8.0, under_integral_time = 3.0, over_gain = 5.0,
            over_integral_time = 4.0, stabiliser_place = "own path while a limiter acts",
            (Symbol(limiter) => "gate",)...)
        lead = first == 1 ? leading(0.625, 0.125) : plain(1.0)
        m = Exact([lead; own; three(10.0, 1.5); exciter],
            [(1, -1, 1.0); (2, 1, 1.0); (3, 1, 1.0); (4, -2, 1.0); (5, 4, 1.0); (6, 4, 1.0);
             [(7, k, 1.6) for k in (2, 3, 5, 6)]], [[(7, 1.0)]], 2)
        worst = max(worst, incharge(b, limiter, level, m, [level, 0.001]))
    end
    record("GR45", "  each limiter in charge, with the stabiliser in its own path", worst, TIGHT)
end

@testset "more exciters: linear, static" begin
    supply = 5.0
    fed = (; source = "independent", voltage_gain = supply, commutation = 0.0)
    b = StaticExciterCompound(; fed..., proportional_gain = 1.2, integral_gain = 0.5,
        gain = 20.0, exciter_constant = 0.9, feedback_gain = 0.05, feedback_time = 0.8,
        filter_time = 0.02)
    m = Exact(
        [plain(1.2), summed(0.5), lagged(20.0, 0.1), ((1.0, 0.0), (0.9, 0.5)),
            washed(0.05, 0.8), lagged(1.0, 0.02)],
        [(6, -1, 1.0);
         [(k, from, w) for k in 1:2
          for (from, w) in ((6, -1.0), (-2, 1.0), (-3, 1.0), (5, -1.0))];
         (3, 1, 1.0); (3, 2, 1.0); (4, 3, supply); (5, 4, 1.0)], [[(4, 1.0)]], 4)
    record("GR46", "compound source: steps of four inputs", steps(b, m, SMALL), TIGHT)

    b = StaticExciterFieldVoltage(; fed..., proportional_gain = 1.2, integral_gain = 0.5,
        lead_time = 1.0, lag_time = 5.0, gain = 40.0, inner_gain = 4.0, inner_feedback = 0.5,
        filter_time = 0.02)
    m = Exact(
        [plain(1.2), summed(0.5), leading(1.0, 5.0), lagged(4.0, 0.4), lagged(1.0, 0.02)],
        [(5, -1, 1.0);
         [(k, from, w) for k in 1:2 for (from, w) in ((5, -1.0), (-2, 1.0), (-3, 1.0))];
         (3, 1, 1.0); (3, 2, 1.0); (4, 3, 40.0); (4, 4, -0.5supply)], [[(4, supply)]], 4)
    record("GR46", "loop of the field voltage: steps of four inputs", steps(b, m, SMALL), TIGHT)

    worst = 0.0
    for time in (0.01, 0.0)
        b = StaticExciterReference(; time, filter_time = 0.02, voltage_lead_time = 0.05,
            voltage_lag_time = 0.1, lead_time = 0.5, lag_time = 2.0)
        m = Exact(
            [lagged(1.0, 0.02), leading(0.05, 0.1), leading(0.5, 2.0), lagged(1.0, time),
                lagged(1.0, 3.0)],
            [(1, -1, 1.0), (2, 1, 1.0), (3, 2, -40.0), (3, -2, 40.0), (3, -3, 40.0),
                (4, 3, 1.0), (4, 5, -1.0), (5, 4, 1.0)], [[(4, 1.0)]], 3)
        worst = max(worst, steps(b, m, SMALL[1:3]))
    end
    record("GR46", "limited reference, with and without a lag of the rectifier", worst, TIGHT)

    b = StaticExciterDifferential(;
        fed..., deadband = 0.0, bridge_gain = 1.2, filter_time = 0.02,
        derivative_gain = 0.03)
    m = Exact(
        [lagged(1.0, 0.02), washed(0.03, 0.02),
            plain(10.0), summed(5.0), lagged(1.2, 0.005)],
        [(1, -1, 1.0); (2, 1, 1.0);
         [(k, from, w) for k in 3:4
          for (from, w) in ((1, -1.0), (2, -1.0), (-2, 1.0), (-3, 1.0))];
         (5, 3, 1.0); (5, 4, 1.0)], [[(5, supply)]], 4)
    record("GR46", "differential part: steps of four inputs", steps(b, m, SMALL), TIGHT)

    times = (; regulator_times = [1.0, 5.0, 0.3, 0.1], under_times = [0.5, 2.0, 0.0, 0.05],
        over_times = [0.2, 0.4, 0.1, 0.06])
    fed = (; fed..., voltage_gain = 1.2, gain = 100.0)
    two(q) = [leading(q[3], q[4]), leading(q[1], q[2])]
    worst = 0.0
    for (place, late) in (("error", 0.0), ("own path while a limiter acts", 0.0), (
        "own path", 1.0))
        b = StaticExciterStages(; fed..., times..., filter_time = 0.02, stabiliser_place = place)
        m = Exact(
            [lagged(1.0, 0.02); two(times.regulator_times); two(times.regulator_times);
             lagged(100.0, 0.005)],
            [(1, -1, 1.0), (2, 1, -1.0), (2, -2, 1.0), (2, -3, 1 - late), (3, 2, 1.0),
                (4, -3, late), (5, 4, 1.0), (6, 3, 1.0), (6, 5, 1.0)], [[(6, 1.2)]], 4)
        worst = max(worst, steps(b, m, SMALL))
    end
    record("GR46", "paths with two stages, places of the stabiliser", worst, TIGHT)
    worst = 0.0
    rest = 2.0 / 1.2 / 100                             # what enters the paths at rest
    for (limiter, q, level) in (("underexcitation", times.under_times, 0.022),
        ("overexcitation", times.over_times, 0.012))
        b = StaticExciterStages(; fed..., times...,
            stabiliser_place = "own path while a limiter acts", (Symbol(limiter) => "gate",)...)
        m = Exact([two(q); two(times.regulator_times); lagged(100.0, 0.005)],
            [(1, -1, 1.0), (2, 1, 1.0), (3, -2, 1.0),
                (4, 3, 1.0), (5, 2, 1.0), (5, 4, 1.0)],
            [[(5, 1.2)]], 2)
        worst = max(worst, incharge(b, limiter, level, m, [level - rest, 0.001]))
    end
    record("GR46", "  each limiter in charge, with the stabiliser in its own path", worst, TIGHT)
end

@testset "more exciters: with their curves" begin
    # As in GR24, the equations are written once more in another form and solved with fixed steps.
    late(a, b) = t -> t < 0.5 ? a : b
    v, vs, i = late(1.0, 0.85), late(0.0, 0.02), late(2.0, 3.0)
    active, reactive = late(0.8, 1.1), late(0.3, 0.6)
    signals = Dict("terminal_voltage" => v, "stabiliser" => vs, "reference" => t -> 0.0,
        "field_current" => i, "active_current" => active, "reactive_current" => reactive)
    gross(t) = hypot(1.2v(t) + (0.3 + 0.12) * reactive(t), (0.3 + 0.12) * active(t))
    source = (; voltage_gain = 1.2, current_gain = 0.3,
        source_reactance = 0.1, highest_supply = 9.0)
    wide = (; lower = -99.0, upper = 99.0)
    regulator = (; regulator_lower = -99.0, regulator_upper = 99.0)
    curve = (; voltage_1 = 2.0, factor_1 = 0.1, voltage_2 = 4.0, factor_2 = 0.5)
    root(e) = max(0.0, sqrt(0.1) + (sqrt(0.5) - sqrt(0.1)) * (e - 2.0) / 2.0)
    machine = (;
        curve..., commutation = 0.5, demagnetisation = 0.4, highest_field_current = 99.0)
    iron(e, t) = e + e * root(e)^2 + 0.4i(t)
    function ended(f, x, b)
        x = march((x, t) -> f(x, 0.0), x, 0.5, 4000)
        x = march(f, x, 2.0, 24000; from = 0.5)
        r = simulate(["b" => b], [], 2.0; stops = [0.5], reltol = 1e-10, abstol = 1e-12,
            inputs = ["b.$(p.name)" => signals[p.name] for p in EB.inports(b)])
        return x, last(r, "b.field_voltage")
    end

    b = ACExciterSelfFed(; wide..., regulator..., machine..., gain = 5.0,
        integral_gain = 0.5, bend_voltage = 1.9)
    function itself(x, t)
        e, amplifier, total, memory = x
        out = loaded(e, 0.5i(t))
        error = b.reference + vs(t) - v(t)
        fed = out < 1.9 ? 0.1out : 0.19 + 0.05 * (out - 1.9)
        [4amplifier * out - iron(e, t),
            (5 * (error + total - fed + memory) - amplifier) / 0.02,
            0.5error, fed - memory]
    end
    x, found = ended(itself, [b.start[9], b.start[6], b.start[2], b.start[8]], b)
    record("GR47", "regulator fed from the field voltage", abs(found - loaded(x[1], 1.5)), 1e-8)

    second = (; second_gain = 0.2, second_commutation = 0.01)
    b = ACExciterPowerStage(;
        source..., source_commutation = 0.1, regulator..., lower = -999.0,
        upper = 999.0,
        machine..., second..., inner_lower = -99.0, inner_upper = 99.0,
        inner_integral_gain = 2.0)
    function stage(x, t)
        e, amplifier, total, inner_, current = x
        needed, error = iron(e, t), b.reference + vs(t) - v(t)
        gap = 10error + total - current
        more = loaded(0.2hypot(active(t), reactive(t)), 0.01needed)
        [amplifier * loaded(gross(t), 0.1needed) + more - needed,
            (20 * (5gap + inner_) - amplifier) / 0.005, 10error, 2gap,
            (0.2needed - current) / 0.01]
    end
    x, found = ended(stage, b.start[[10, 8, 2, 6, 5]], b)
    record("GR47", "power stage with two sources", abs(found - loaded(x[1], 1.5)), 1e-8)

    b = ACExciterPaths(; source..., source_commutation = 0.1, wide..., regulator...,
        machine..., second..., second_constant = 0.1, second_below = 0.9)
    function helped(x, t)
        e, slow, total = x
        needed, error = iron(e, t), b.reference + vs(t) - v(t)
        fast = 5error - 4slow
        more = v(t) < 0.9 ? loaded(0.1 + 0.2hypot(active(t), reactive(t)), 0.01needed) : 0.0
        [(20fast + total) * loaded(gross(t), 0.1needed) + more - needed,
            (error - slow) / 0.125, 10fast]
    end
    x, found = ended(helped, [b.start[13], 0.0, b.start[3]], b)
    record("GR47", "three regulators, helped while the voltage is low",
        abs(found - loaded(x[1], 1.5)), 1e-8)

    b = StaticExciterCompound(; source..., commutation = 0.1, wide..., regulator...,
        integral_gain = 0.5, highest_voltage = 99.0)
    function compound(x, t)
        e, amplifier, total, memory = x
        error = b.reference + vs(t) - v(t) - 0.05 * (e - memory)
        [(amplifier * loaded(gross(t), 0.1i(t)) - e) / 0.5,
            (100 * (error + total) - amplifier) / 0.1, 0.5error, e - memory]
    end
    x, found = ended(compound, b.start[[7, 4, 2, 6]], b)
    record("GR47", "compound source", abs(found - x[1]), 1e-8)

    b = StaticExciterFieldVoltage(; source..., commutation = 0.1, wide..., regulator...,
        bridge_lower = -99.0, bridge_upper = 99.0, gain = 20.0, integral_gain = 0.5,
        inner_feedback = 0.5, highest_feedback = 1.2)
    function voltageloop(x, t)
        s, total = x
        error = b.reference + vs(t) - v(t)
        [
            (8 * (20 * (error + total) - min(0.5s * loaded(gross(t), 0.1i(t)), 1.2)) - s) /
            0.4,
            0.5error]
    end
    x, found = ended(voltageloop, b.start[[5, 2]], b)
    record("GR47", "loop of the field voltage", abs(found - x[1] * loaded(gross(2.0), 0.3)), 1e-8)

    b = StaticExciterDifferential(; source..., commutation = 0.1, wide...)
    function differential(x, t)
        s, total, slow = x
        rate = v(t) - slow
        a = 10 * (b.reference + vs(t) - v(t) - sign(rate) * max(abs(rate) - 0.05, 0.0))
        [(a + total - s) / 0.005, a / 2, rate / 0.02]
    end
    x, found = ended(differential, b.start[[4, 3, 2]], b)
    record("GR47", "differential part with its dead band",
        abs(found - x[1] * loaded(gross(2.0), 0.3)), 1e-8)

    # The voltage error is so large that both limits of the regulator count, and fall with the
    # slow feedback.
    b = StaticExciterReference(; feedback_time = 0.5, start_field_voltage = 1.5)
    function reference(x, t)
        e, back = x
        a = min(40 * (b.reference + vs(t) - v(t)), 5v(t) - 0.2back) - back
        [(min(a, 5v(t)) - e) / 0.01, (e - back) / 0.5]
    end
    x, found = ended(reference, b.start[[5, 4]], b)
    record("GR47", "limited reference at the limit behind its gain", abs(found - x[1]), 1e-8)
end

@testset "more exciters: limits" begin
    none = (; commutation = 0.0, demagnetisation = 0.0, STRAIGHT...)
    fixed = (; source = "independent", voltage_gain = 1.0)
    still = ["b.stabiliser" => t -> 0.0, "b.field_current" => t -> 2.0]
    run(b, stop; stops = Float64[], inputs...) = simulate(["b" => b], [], stop; stops,
        inputs = [filter(q -> !haskey(inputs, Symbol(q[1][3:end])), still);
                  ["b.$n" => f for (n, f) in pairs(inputs)]], reltol = 1e-12, abstol = 1e-14)
    one, much = t -> 1.0, t -> 0.5
    out = "b.field_voltage"

    # An error of 0.5 counts as 0.05, so the voltage goes towards 200 · 0.05 = 10. The upper limit
    # falls with the field current.
    b = ACExciterControlled(; highest_error = 0.05)
    current(t) = 2 + t
    r = run(b, 1.0; terminal_voltage = one, reference = much, field_current = current)
    record("GR48", "thyristors: limits of the error and of the field voltage",
        worst_of(t -> min(10 - 8exp(-t / 0.02), 6 - 0.05current(t)), r, out), 1e-9)

    # The regulator feeds itself, so at its limit the voltage grows without end.
    b = ACExciterSelfFed(; none..., feedback_gain = 0.0, gain_beyond = 0.0, upper = 0.5,
        highest_field_current = 1e6)
    goal = 40 * (b.reference - 0.5)                    # the regulator, from 0.25 to there
    t1 = 0.02log((goal - 0.25) / (goal - 0.5))
    grown(t) = (4goal - 1) * t - 4 * (goal - 0.25) * 0.02 * (1 - exp(-t / 0.02))
    r = run(b, 1.0; terminal_voltage = one, reference = much)
    record("GR48", "regulator that feeds itself, at its limit",
        worst_of(t -> 2exp(t < t1 ? grown(t) : grown(t1) + (4 * 0.5 - 1) * (t - t1)), r, out), 1e-9)

    # The second stage gives its 60, of which the limiter takes its 52. At t = 1 the voltage
    # falls to 0.5, and with it the limit from 10 to 5.
    b = ACExciterTerminalFed(; none..., second_lead_time = 0.0, second_lag_time = 0.0,
        lead_time = 0.05, highest_drive = 10.0, limiter_reference = 0.0, limiter_gain = 1000.0,
        limiter_highest = 52.0)
    r = run(
        b, 2.0; terminal_voltage = t -> t < 1 ? 1.0 : 0.5, reference = much, stops = [1.0])
    e1 = 8 - 6exp(-1)
    record("GR48", "limits that fall with the terminal voltage",
        worst_of(t -> t < 1 ? 8 - 6exp(-t) : 5 + (e1 - 5) * exp(1 - t), r, out), 1e-9)

    # The chopper after a step down of the reference: the inner regulator gives 1 - E. That is
    # below -0.2 while E > 1.2, and there the voltage is fully reversed. It goes to zero until -0.1,
    # so E' = -E - 5 E (E - 1.1). From there up to 0, at E = 1, there is no voltage.
    b = ACExciterPowerStage(; none..., fixed..., integral_gain = 0.0, current_time = 0.0,
        inner_proportional_gain = 5.0, power_stage = "chopper", freewheel_gain = 0.5,
        transition = 0.1, on_above = 0.1)
    down = (0.4 + 0.1 / 5 - 0.2) / 10                  # from what the outer regulator gave at rest
    # E' = 4.5 E - 5 E² has the solution 1 / E = 10/9 + (1 / 1.2 - 10/9) exp(-4.5 t)
    t1 = log(2 / 1.2) / 1.5
    t2 = t1 + log((10 / 9 - 1 / 1.2) / (10 / 9 - 1 / 1.1)) / 4.5
    t3 = t2 + log(1.1 / 1.001)
    r = run(b, t3; terminal_voltage = one, reference = t -> -down)
    function chopped(t)
        t < t1 && return 2exp(-1.5t)
        t < t2 && return 1 / (10 / 9 - (10 / 9 - 1 / 1.2) * exp(-4.5 * (t - t1)))
        return 1.1exp(t2 - t)
    end
    record("GR48", "chopper: reversed, then without voltage", worst_of(chopped, r, out), 1e-9)
    # Where it needs a voltage between two of its levels it comes to rest, and does not switch
    # without end: at its first level with less than the full voltage, and at the second.
    for (b, down) in ((
        ACExciterPowerStage(; power_stage = "chopper", on_above = 0.05), 0.02),
        (
        ACExciterPowerStage(; power_stage = "chopper", inner_integral_gain = 2.0,
            second_gain = 1.6, second_highest = 9.0),
        0.02))
        r = simulate(["b" => b], [], 4.0; most = 20_000, stops = [0.2, 2.0],
            inputs = [still;
                      ["b.terminal_voltage" => one,
                          "b.reference" => t -> 0.2 <= t < 2 ? -down : 0.0];
                      [q
                       for q in [
                               "b.active_current" => t -> 0.8, "b.reactive_current" =>
                                   t -> 0.3]
                       if b.supply.at > 0]])
        record("GR48", "  events of a chopper between its levels", r.events, 60)
    end

    # The regulator is held at 2. Below a voltage of 0.8, at t = 1, the second source comes in, and
    # at 0.7, at t = 1.5, it adds its whole 0.5.
    helper = (; none..., fixed..., upper = 2.0, second_constant = 0.5)
    b = ACExciterPaths(; helper..., second_below = 0.8, second_range = 0.1)
    function more(t)
        t < 1 && return 2.0
        t < 1.5 && return t + exp(1 - t)
        return 2.5 + (exp(-0.5) - 1) * exp(1.5 - t)
    end
    r = run(b, 2.0; terminal_voltage = t -> 1 - 0.2t, reference = much)
    record("GR48", "second source that helps below a voltage", worst_of(more, r, out), 1e-9)
    # The terminal voltage follows as 0.4 times the field voltage: 0.8 alone, 1.0 with all the
    # help. So it comes to rest where 0.4 (2 + 0.5 (0.9 - V) / 0.01) = V, without endless switching.
    b = ACExciterPaths(; helper..., second_below = 0.9, start_terminal_voltage = 0.8)
    r = simulate(["b" => b, "m" => LeadLag(gain = 0.4, lag_time = 1.0, initial = 0.8)],
        ["b.field_voltage" => "m.in", "m.out" => "b.terminal_voltage"], 40.0; most = 40_000,
        inputs = ["b.reference" => one; still])
    record("GR48", "  at rest with a part of the help", abs(last(r, "m.out") - 18.8 / 21), 1e-7)

    # Amplifier from 0.4 towards its limit of 1, field voltage up to its limit of 3.
    b = StaticExciterCompound(; fixed..., voltage_gain = 5.0, commutation = 0.0,
        feedback_gain = 0.0, highest_voltage = 3.0)
    goal = 100 * min(b.reference - 0.5, 1.0)
    t1 = 0.1log((goal - 0.4) / (goal - 1))
    first(t) = twolags(t, 2.0, 2.0, 5goal, 0.1, 0.5, 1.0)[2]
    r = run(b, 1.0; terminal_voltage = one, reference = much)
    record("GR48", "highest field voltage behind a compound source",
        worst_of(
            t -> min(3.0, t < t1 ? first(t) : 5 + (first(t1) - 5) * exp((t1 - t) / 0.5)), r,
            out), 1e-9)

    # The reference of the inner loop is held at 0.5, so its signal goes from 0.4 towards
    # 8 · 0.5 = 4 and stops at 1.
    b = StaticExciterFieldVoltage(; fixed..., voltage_gain = 5.0, commutation = 0.0,
        inner_feedback = 0.0, upper = 0.5)
    r = run(b, 1.0; terminal_voltage = one, reference = much)
    record("GR48", "limits of the inner loop and of the rectifier",
        worst_of(t -> 5min(1.0, 4 - 3.6exp(-t / 0.4)), r, out), 1e-9)

    # The limiter gives 0.1 to the regulator, whose integral then has the time 0.5 instead of 2.
    b = StaticExciterDifferential(; fixed..., voltage_gain = 5.0, commutation = 0.0,
        underexcitation = "gate", under_integral_time = 0.5, upper = 0.8)
    r = run(
        b, 2.0; terminal_voltage = one, reference = t -> 0.0, underexcitation = t -> 0.1)
    t1 = 1.5                                           # 0.4 + 0.1 + 0.1 t / 0.5 = 0.8
    ramp(t) = 0.5 + 0.2t - 0.001 - 0.099exp(-t / 0.005)       # behind the lag of the rectifier
    record("GR48", "another integral time while a limiter acts",
        worst_of(t -> 5 * (t < t1 ? ramp(t) : 0.8 - 0.001exp((t1 - t) / 0.005)), r, out), 1e-9)

    # The first stage is held at 2.2, so that the jump behind it is the whole range of 11.
    b = StaticExciterStages(; fixed..., commutation = 0.0, gain = 10.0, upper = 6.0,
        regulator_times = [0.5, 1.0, 0.0, 0.0], start_field_voltage = 1.0)
    r = run(
        b, 3.0; terminal_voltage = one, reference = t -> t < 1 ? 5.0 : -5.0, stops = [1.0])
    function held(x, t)
        s, slow = x
        a = t < 1 ? 2.2 : -2.2
        [(clamp(10 * (0.5a + 0.5slow), -5.0, 6.0) - s) / 0.005, a - slow]
    end
    x = march((x, t) -> held(x, 0.0), [1.0, 0.1], 1.0, 8000)
    x = march((x, t) -> held(x, 2.0), x, 3.0, 16000; from = 1.0)
    record("GR48", "stage that is held", abs(last(r, out) - x[1]), 1e-9)
end

@testset "stabiliser with integrators" begin
    worst, times, gains = 0.0, [0.3, 0.2, 0.25, 0.4], [6.0, 2.0, 0.5, 1.5]
    for n in 2:4
        b = DualStabiliser(; lower_1 = -9.0, upper_1 = 9.0, lower_2 = -9.0, upper_2 = 9.0,
            lower = -9.0, upper = 9.0, washouts_1 = [2.0, 3.0], transducer_1 = 0.02,
            washouts_2 = [2.5, 0.0], transducer_2 = 1.5, gain_2 = 0.4, gain_3 = 0.8,
            ramp_stages = 0, gain = 6.0, compensation = "integrators", direct_gain = 5.0,
            integrator_times = [times[1:n]; zeros(4 - n)], integrator_gains = gains)
        # 6: what is left at the entrance of the chain, then its integrators
        m = Exact(
            [[washed(2.0, 2.0), washed(3.0, 3.0), lagged(1.0, 0.02), washed(2.5, 2.5),
                 lagged(0.4, 1.5), plain(1.0)]; [summed(1 / q) for q in times[1:n]]],
            [(1, -1, 1.0); (2, 1, 1.0); (3, 2, 1.0); (4, -2, 1.0); (5, 4, 1.0); (6, 3, 6.0);
             (6, 5, 6 * (0.8 - 1)); [(6, 6 + k, -1.0) for k in 1:n];
             [(6 + k, 5 + k, 1.0) for k in 1:n]],
            [[(6, 5.0); [(6 + k, gains[k]) for k in 1:n]]], 2)
        worst = max(worst, against(b, m, [0.01, 0.05]; rest = [1.0, 0.8], base = [0.0]))
    end
    record("GR49", "stabiliser with two, three and four integrators", worst, TIGHT)
    @test_throws "first two integrators" DualStabiliser(
        compensation = "integrators", integrator_times = [0.1, 0.0, 0.0, 0.0])
end
