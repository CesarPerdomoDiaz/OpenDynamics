# Saturation, the loaded rectifier, and exciters in which both work, against the same equations
# written in another form.

@testset "saturation and rectifier" begin
    # A worked example: T. J. Overbye, lectures of ECEN 667, lecture 11. The factor is 0.04 at
    # 2.8 and 0.33 at 3.73, which gives 0.1621 (E - 2.303)². At a field voltage of 3.22, with
    # K_E = -0.06, K_A = 50 and a terminal voltage of 1.0946, the regulator gives 0.244.
    points = (;
        saturation = "quadratic", voltage_1 = 2.8, factor_1 = 0.04, voltage_2 = 3.73,
        factor_2 = 0.33)
    b = DCExciter(; points..., gain = 50.0, time = 0.04, exciter_constant = -0.06,
        exciter_time = 0.6, lower = -1.0, upper = 1.0, start_field_voltage = 3.22,
        start_terminal_voltage = 1.0946)
    record("GR16", "worked example: the two numbers of the curve",
        max(abs(b.curve.b - 0.1621) / 0.1621, abs(b.curve.a - 2.303) / 2.303), 1e-3)
    record("GR16", "  output of the regulator against the printed, rounded 0.244",
        abs(b.start[3] - 0.244), 2e-3)
    worst = 0.0
    for form in ("quadratic", "scaled quadratic", "exponential")
        s = ExciterSaturation(; points..., saturation = form)
        for (e, factor) in ((2.8, 0.04), (3.73, 0.33))
            r = simulate(["s" => s], [], 1.0; inputs = ["s.voltage" => t -> e])
            worst = max(worst, abs(last(r, "s.factor") - factor),
                abs(last(r, "s.added") - e * factor))
        end
        @test check(s; inputs = [(fill(e),) for e in (-2.0, 0.0, 2.0, 3.0, 5.0)])
    end
    record("GR16", "all three curves go through their points", worst, 1e-14)

    # the formulas with rounded numbers, as they are printed in textbooks and program manuals
    printed(i) = i <= 0 ? 1.0 :
                 i <= 0.433 ? 1 - 0.577i :
                 i <= 0.75 ? sqrt(0.75 - i^2) :
                 i <= 1 ? 1.732 * (1 - i) : 0.0
    worst = maximum(abs(Grids.rectified(2.5, 2.5i) / 2.5 - printed(i))
    for i in -0.5:0.001:1.5)
    record("GR16", "loaded rectifier against the printed formulas", worst, 3e-4)
    worst = maximum(abs(Grids.rectified(Grids.unrectified(v, d), d) - v)
    for v in 0.0:0.1:3, d in 0.0:0.05:4)
    record("GR16", "  and back to the voltage before it", worst, 1e-13)
end

@testset "exciters with curves" begin
    # The regulator works in absolute values here, without the operating point of the library:
    # the reference comes from outside, and all feedback is written with the rate of its source.
    voltage(t) = t < 0.5 ? 1.0 : 0.8
    signal(t) = t < 0.5 ? 0.0 : 0.02
    current(t) = t < 0.5 ? 2.0 : 3.5
    given(names...) = [["b.$n" => f
                        for (n, f) in (("terminal_voltage", voltage),
                           ("stabiliser", signal), ("reference", t -> 0.0))];
                       ["b.$n" => f for (n, f) in names]]
    b = ACExciter(;
        form = "1981", start_field_voltage = 3.0, commutation = 0.6, demagnetisation = 0.5,
        gain = 20.0, time = 0.05, lower = -30.0, upper = 30.0,
        feedback_gain = 0.05, saturation = "exponential")
    s = log(0.3 / 0.1) / (5.0 - 4.0)
    se(v) = 0.1exp(s * (v - 4.0))
    function alternator(x, t)
        regulator, exciter, memory = x
        iron = (1.0 + se(exciter)) * exciter + 0.5current(t)
        back = 0.05 * (iron - memory) / 1.0
        [(20 * (b.reference + signal(t) - voltage(t) - back) - regulator) / 0.05,
            (regulator - iron) / 1.0, (iron - memory) / 1.0]
    end
    x = [b.start[3], b.start[6], b.start[3]]
    x = march(alternator, march((x, t) -> alternator(x, 0.0), x, 0.5, 5000),
        2.0, 15000; from = 0.5)
    i = 0.6 * 3.5 / x[2]
    wanted = x[2] * (i <= 0.433012 ? 1 - i / sqrt(3) :
              i <= 0.75 ? sqrt(0.75 - i^2) :
              sqrt(3) * (1 - i))
    r = simulate(
        ["b" => b], [], 2.0; inputs = given("field_current" => current), stops = [0.5])
    record("GR17", "alternator with saturation and loaded rectifier",
        abs(last(r, "b.field_voltage") - wanted), 1e-8)

    b = DCExciterPID(; form = "2005", lower = -30.0, upper = 30.0, feedback_gain = 0.03,
        voltage_1 = 2.0, factor_1 = 0.1, voltage_2 = 4.0, factor_2 = 0.5)
    # sqrt(S) is a straight line through the two points
    root(e) = max(0.0, sqrt(0.1) + (sqrt(0.5) - sqrt(0.1)) * (e - 2.0) / 2.0)
    function direct(x, t)
        e, regulator, total, slow, memory = x
        error = b.reference + signal(t) - voltage(t) - 0.03 * (e - memory)
        [(regulator - e - e * root(e)^2) / 0.8,
            (voltage(t) * (20error + total + 2 * (error - slow) / 0.05) - regulator) / 0.05,
            10error, (error - slow) / 0.05, e - memory]
    end
    x = [2.0, b.start[5], b.start[2], 0.0, 2.0]
    x = march(direct, march((x, t) -> direct(x, 0.0), x, 0.5, 5000), 2.0, 15000; from = 0.5)
    r = simulate(["b" => b], [], 2.0; inputs = given(), stops = [0.5])
    record("GR17", "DC machine with saturation, fed from the terminals",
        abs(last(r, "b.field_voltage") - x[1]), 1e-8)

    # The source of voltage and current, in real numbers: with the angle a, the parts along and
    # across the voltage of K_P V + j (K_I + K_P X) I.
    b = SourceControlledExciter(; form = "2005",
        voltage_gain = 5.0, voltage_angle = 20.0, current_gain = 1.0,
        source_reactance = 0.1, commutation = 0.3, integral_gain = 0.0, lower = -9.0,
        upper = 9.0, inner_lower = -9.0, inner_upper = 9.0, inner_feedback = 0.1,
        inner_integral_gain = 2.0, highest_supply = 99.0)
    function source(v, p, q, field)
        c, s = 5cosd(20), 5sind(20)
        along = c * v - 0.1s * p + (1.0 + 0.1c) * q
        across = s * v + 0.1s * q + (1.0 + 0.1c) * p
        return hypot(along, across) - 0.3field / sqrt(3)
    end
    active(t) = t < 0.5 ? 0.8 : 1.1
    reactive(t) = t < 0.5 ? 0.3 : 0.6
    field(x, t) = (k = source(voltage(t), active(t), reactive(t), current(t));
        k * (x[1] + x[2]) / (1 + 0.1k))              # the output solves its own loop
    function static(x, t)
        e = field(x, t)
        [(4 * (b.reference + signal(t) - voltage(t)) - x[1]) / 0.02, 2 * (x[1] - 0.1e)]
    end
    x = [b.start[4], b.start[6]]
    x = march(static, march((x, t) -> static(x, 0.0), x, 0.5, 5000), 2.0, 15000; from = 0.5)
    r = simulate(["b" => b], [], 2.0;
        inputs = given("field_current" => current, "active_current" => active,
            "reactive_current" => reactive), stops = [0.5])
    record("GR17", "source of voltage and current with an inner loop",
        abs(last(r, "b.field_voltage") - field(x, 2.0)), 1e-8)
end

@testset "operating points and refusals" begin
    # every controller stays where it starts, also behind a loaded rectifier and with saturation
    v, i = 1.03, 2.4
    start = (; start_field_voltage = 2.2, start_terminal_voltage = v)
    fed = (; start..., start_field_current = i)
    worst = 0.0
    for b in (DCExciter(; start..., lead_time = 1.0, lag_time = 5.0),
        DCExciter(; start..., self_excited = true, factor_1 = 0.2, voltage_1 = 2.0),
        DCExciterPID(; start...), DCExciterPID(; start..., integral_gain = 0.0),
        ACExciter(; fed..., commutation = 0.9), StaticExciter(; fed...),
        SourceControlledExciter(; fed..., current_gain = 1.0),
        SourceControlledExciter(; fed..., inner_integral_gain = 1.0, integral_gain = 0.0,
        inner_feedback = 0.2, upper = 2.0),
        SteamGovernor(damping = 1.0), SteamTurbineGovernor(), HydroGovernor(),
        SpeedStabiliser(), Washout(), DCExciterPID(; start..., current_gain = 0.2),
        ACExciter(; fed..., underexcitation = "sum"), ACExciterPID(; fed..., current_gain = 0.2),
        ACExciterFieldCurrent(; fed..., inner_integral_gain = 1.0),
        ACExciterFieldCurrent(; fed..., supplied_by = "field voltage"),
        StaticExciter(; fed..., time = 0.0, current_gain = 1.0, current_limit = 2.0),
        SourceControlledExciter(; fed..., time = 0.0, inner_feedback = 0.1),
        StaticExciterPaths(; fed...), StaticExciterFeedforward(; fed..., time = 0.0),
        StaticExciterFeedforward(; fed..., current_gain = 9.0),
        StaticExciterFieldCurrent(; fed..., second_gain = 0.2), DualStabiliser(), LoadController(),
        DualStabiliser(compensation = "integrators"),
        ACExciter(; fed..., second_gain = 2.0, current_feedback = 0.1),
        ACExciter(; fed..., feedback_from = "regulator", feedback_lag_time = 0.1),
        ACExciterSelfFed(; fed...), ACExciterSelfFed(; fed..., integral_gain = 1.0, bend_voltage = 1.0),
        ACExciterControlled(; fed...), ACExciterTerminalFed(; fed...),
        ACExciterTerminalFed(; fed..., limiter_reference = 1.0, limiter_gain = 5.0),
        ACExciterPowerStage(; fed..., second_gain = 0.2, second_commutation = 0.1),
        ACExciterPowerStage(; fed..., power_stage = "chopper", inner_integral_gain = 1.0),
        ACExciterPaths(; fed..., current_gain = 0.2, second_constant = 0.1, second_below = 1.1),
        StaticExciterCompound(; fed..., current_gain = 1.0),
        StaticExciterFieldVoltage(; fed..., integral_gain = 1.0, highest_feedback = 1.0),
        StaticExciterReference(; start...), StaticExciterReference(; start..., time = 0.0),
        StaticExciterDifferential(; fed..., current_gain = 1.0),
        StaticExciterStages(; fed..., stabiliser_place = "own path"))
        values = Dict(
            "terminal_voltage" => v, "field_current" => i, "active_current" => 0.8,
            "reactive_current" => 0.3, "in" => 7.0, "first" => 1.0, "second" => 0.8,
            "power" => 0.8)
        inputs = ["b.$(p.name)" => (t -> get(values, p.name, 0.0)) for p in EB.inports(b)]
        r = simulate(["b" => b], [], 5.0; inputs, reltol = 1e-10)
        for p in EB.outports(b)
            y = r["b.$(p.name)"]
            worst = max(worst, maximum(abs, y .- y[1]))
            p.name == "field_voltage" && (worst = max(worst, abs(y[1] - 2.2)))
        end
    end
    record("GR18", "all controllers stay in their operating point", worst, 1e-9)
    b = DCExciter(self_excited = true, start_field_voltage = 3.5)
    record("GR18", "a self-excited exciter needs no regulator at the start", abs(b.start[3]), 1e-15)

    for (words, make) in ((
        "outside its limits", () -> DCExciter(start_field_voltage = 50.0)),
        ("higher factor than the first", () -> ACExciter(factor_2 = 0.05)),
        ("a lead time needs a lag time", () -> StaticExciter(lead_time = 1.0)),
        ("needs a lag above zero", () -> StaticExciter(time = 0.0, feedback_gain = 0.1)),
        ("nowhere zero",
        () -> ExciterSaturation(saturation = "exponential", factor_1 = 0.0)),
        ("a gain above zero",
        () -> SourceControlledExciter(proportional_gain = 0.0, integral_gain = 0.0)),
        ("no error would ever count", () -> LoadController(deadband = 0.5)),
        ("switch off at a lower", () -> DualStabiliser(switched = true, power_off = 0.5)),
        ("limiter of the field current would act",
        () -> StaticExciterFeedforward(current_limit = 2.05)),
        ("list of four numbers", () -> StaticExciterPaths(over_times = [1.0])),
        ("list of four numbers", () -> StaticExciterStages(under_times = [1.0])),
        ("lag above zero", () -> StaticExciterStages(over_times = [1.0, 0.0, 0.0, 0.0])),
        ("without a field voltage", () -> ACExciterSelfFed(start_field_voltage = 0.0)),
        ("chopper would give no voltage",
        () -> ACExciterPowerStage(power_stage = "chopper", on_above = 0.9)),
        ("reference of the voltage", () -> StaticExciterReference(gain = 5.0)),
        ("resistance above zero", () -> ACExciter(exciter_constant = 0.0)),
        ("ring for ever", () -> SpeedStabiliser(filter_a2 = 0.1)),
        ("two columns", () -> SteamTurbineGovernor(valve_curve = [0.0 0.0; 1.0 0.0])),
        ("lists of four", () -> SteamTurbineGovernor(stage_times = [1.0])),
        ("is for a lag", () -> LeadLag(limit = "state", lead_time = 1.0)),
        ("above the upper one", () -> LimitedIntegrator(lower = 2.0)))
        @test_throws words make()
    end
    # the forms that the defaults do not reach
    for b in (DCExciter(underexcitation = "gate", overexcitation = "gate", supply = "terminals"),
        DCExciter(underexcitation = "sum", overexcitation = "gate"),
        DCExciterPID(underexcitation = "gate", overexcitation = "sum", current_gain = 1.0),
        SourceControlledExciter(overexcitation = "gate", current_gain = 1.0, underexcitation = "sum"),
        StaticExciter(time = 0.0), LeadLag(limit = "state"), LeadLag(limit = "output"),
        LimitedIntegrator(limit = "output"), Washout(limited = true),
        SpeedStabiliser(filter_a1 = 0.1, filter_a2 = 0.01, filter_a6 = 0.001),
        SteamTurbineGovernor(deadband = 0.1, deadband_form = "offset"),
        ACExciter(underexcitation = "output gate", feedback_from = "regulator"),
        ACExciterSelfFed(underexcitation = "output gate", overexcitation = "output gate"),
        ACExciterPowerStage(power_stage = "chopper", second_gain = 0.2),
        ACExciterPaths(underexcitation = "gate", overexcitation = "output gate",
        stabiliser_place = "own path while a limiter acts", second_gain = 0.2,
        second_below = 1.1),
        StaticExciterReference(time = 0.0, underexcitation = "gate", overexcitation = "output gate"),
        StaticExciterStages(underexcitation = "gate", overexcitation = "gate",
        stabiliser_place = "own path", current_gain = 0.2),
        DualStabiliser(compensation = "integrators", integrator_times = [
        0.1, 0.1, 0.1, 0.0]))
        @test check(b)
    end
end
