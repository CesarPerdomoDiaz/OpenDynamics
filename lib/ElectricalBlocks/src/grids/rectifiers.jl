# More exciters with controlled rectifiers. On their sources see exciters.jl.

"Exciter with a rectifier behind a compound source and a lag of the field circuit."
struct StaticExciterCompound <: Diagram
    filter_time::Float64
    proportional_gain::Float64
    integral_gain::Float64
    regulator_lower::Float64
    regulator_upper::Float64
    gain::Float64
    time::Float64
    lower::Float64
    upper::Float64
    source::String
    voltage_gain::Float64
    voltage_angle::Float64
    current_gain::Float64
    source_reactance::Float64
    commutation::Float64
    highest_supply::Float64
    exciter_constant::Float64
    exciter_time::Float64
    highest_voltage::Float64
    feedback_gain::Float64
    feedback_time::Float64
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start_active_current::Float64
    start_reactive_current::Float64
    start::Vector{Float64}
    limiters::Limiters
    supply::Source
    reference::Float64
end
function settings(::Type{<:StaticExciterCompound})
    [filter_setting();
     perunit("proportional_gain", 1.0, "Proportional gain of the voltage regulator, K_PR"; NONNEGATIVE...);
     number("integral_gain", 0.0, "Integral gain of the voltage regulator, K_IR";
         unit = "1/s", NONNEGATIVE...);
     regulator_limits(-1.0, 1.0); amplifier_settings(100.0, 0.1, 0.0, 1.0);
     source_settings(5.0; commutation = "commutation", loss = 0.5);
     perunit("exciter_constant", 1.0,
         "Part of the field voltage that the source has to make up for, K_E";
         NONNEGATIVE...);
     seconds("exciter_time", 0.5, "Time of the exciter, T_E"; POSITIVE...);
     perunit("highest_voltage", 6.0, "Highest field voltage"; POSITIVE...);
     feedback_settings(0.05, 1.0); limiter_settings(); start_voltages(); start_current();
     start_stator()]
end
function about(::Type{<:StaticExciterCompound})
    About("Static exciter with compound source"; group = "Exciters",
        help = "The rectifier is fed from terminal voltage and stator current together, and the regulator controls how much of it reaches the field. The field voltage never becomes negative. An exciter of type ST2C, after the description in its source.",
        source = "$STEPSS, after one description only", symbol = "exciter")
end
function make(T::Type{<:StaticExciterCompound}, given...)
    p = named(T, given)
    ordered(T, p.regulator_lower, p.regulator_upper, "voltage regulator")
    ordered(T, p.lower, p.upper, "output of the amplifier")
    working(T, p.proportional_gain, p.integral_gain, "voltage regulator")
    limiters = Limiters(p.underexcitation, p.overexcitation, 4)
    supply = Source(p, p.commutation, max(4, limiters.under, limiters.over))
    e, v = p.start_field_voltage, p.start_terminal_voltage
    reachable(T, e, 0.0, p.highest_voltage, "the field voltage")
    r = p.exciter_constant * e / supply_at_start(T, supply, p, p.start_field_current)
    reachable(T, r, p.lower, p.upper, "the output of the amplifier")
    reachable(T, r / p.gain, p.regulator_lower, p.regulator_upper,
        "the output of the voltage regulator")
    error, sum = atrest(p.proportional_gain, p.integral_gain, r / p.gain)
    # measurement, integral and its place, amplifier and its place, feedback, field voltage and
    # its place
    return T(given..., [v, sum, 0.0, r, 0.0, e, e, 0.0], limiters, supply, v + error)
end
function inports(b::StaticExciterCompound)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters); source_ports(b.supply)]
end
outports(::StaticExciterCompound) = field_voltage()
feedthrough(b::StaticExciterCompound) = fill(false, length(inports(b)))
marks(::StaticExciterCompound) = 10
function outputs!(y, b::StaticExciterCompound, x, z, u, t)
    y[1][] = limited(x, 7, 0.0, b.highest_voltage)
    return nothing
end
function walk(w, b::StaticExciterCompound, x, u)
    e = limited(x, 7, 0.0, b.highest_voltage)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) -
            lag(x, 1, b.filter_time, u[1][]) -
            washout(x, 6, b.feedback_gain, b.feedback_time, e)
    lag!(w, x, 6, b.feedback_time, e)
    error = gates!(w, 1, b.limiters, u, error, GATE)
    a = regulate!(
        w, 3, x, 2, b.proportional_gain, b.integral_gain, error, b.regulator_lower,
        b.regulator_upper)
    r = limited(x, 4, b.lower, b.upper)
    limit!(w, 6, x, 4, (b.gain * a - r) / b.time, b.lower, b.upper)
    supply = supply!(w, 7, b.supply, u[1][], stator(b.supply, u), u[4][])
    return limit!(w, 10, x, 7, (r * supply - b.exciter_constant * e) / b.exciter_time, 0.0,
        b.highest_voltage)
end

"Exciter with a rectifier and an inner loop that holds the field voltage."
struct StaticExciterFieldVoltage <: Diagram
    filter_time::Float64
    lowest_error::Float64
    highest_error::Float64
    proportional_gain::Float64
    integral_gain::Float64
    regulator_lower::Float64
    regulator_upper::Float64
    lead_time::Float64
    lag_time::Float64
    gain::Float64
    lower::Float64
    upper::Float64
    inner_gain::Float64
    time::Float64
    bridge_lower::Float64
    bridge_upper::Float64
    inner_feedback::Float64
    highest_feedback::Float64
    source::String
    voltage_gain::Float64
    voltage_angle::Float64
    current_gain::Float64
    source_reactance::Float64
    commutation::Float64
    highest_supply::Float64
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start_active_current::Float64
    start_reactive_current::Float64
    start::Vector{Float64}
    limiters::Limiters
    supply::Source
    reference::Float64
end
function settings(::Type{<:StaticExciterFieldVoltage})
    [filter_setting(); perunit("lowest_error", -0.2, "Lowest voltage error that counts");
     perunit("highest_error", 0.2, "Highest voltage error that counts");
     perunit("proportional_gain", 1.0, "Proportional gain of the voltage regulator, K_PR"; NONNEGATIVE...);
     number("integral_gain", 0.0, "Integral gain of the voltage regulator, K_IR";
         unit = "1/s", NONNEGATIVE...);
     regulator_limits(-1.0, 1.0); leadlag_settings();
     perunit("gain", 200.0, "Gain behind the regulator, K_A"; POSITIVE...);
     perunit("lower", -10.0, "Lowest reference of the inner loop");
     perunit("upper", 10.0, "Highest reference of the inner loop");
     perunit("inner_gain", 8.0, "Gain of the inner loop, K_M"; POSITIVE...);
     seconds("time", 0.4, "Lag of the inner loop, T_M"; POSITIVE...);
     perunit("bridge_lower", 0.0, "Lowest signal of the rectifier");
     perunit("bridge_upper", 1.0, "Highest signal of the rectifier");
     perunit("inner_feedback", 1.0, "Part of the field voltage that the inner loop reads, K_G"; NONNEGATIVE...);
     perunit("highest_feedback", 6.0, "Highest value of this feedback");
     source_settings(6.0; commutation = "commutation", loss = 0.2); limiter_settings();
     start_voltages(); start_current(); start_stator()]
end
function about(::Type{<:StaticExciterFieldVoltage})
    About("Static exciter with loop of the field voltage"; group = "Exciters",
        help = "A controlled rectifier behind a source made of terminal voltage and stator current. The voltage regulator gives the reference for a loop that holds the field voltage. An exciter of type ST3C, after the description in its source.",
        source = "$STEPSS, after one description only", symbol = "exciter")
end
function make(T::Type{<:StaticExciterFieldVoltage}, given...)
    p = named(T, given)
    proper(T, p.lead_time, p.lag_time)
    ordered(T, p.lowest_error, p.highest_error, "voltage error")
    ordered(T, p.regulator_lower, p.regulator_upper, "voltage regulator")
    ordered(T, p.lower, p.upper, "reference of the inner loop")
    ordered(T, p.bridge_lower, p.bridge_upper, "signal of the rectifier")
    working(T, p.proportional_gain, p.integral_gain, "voltage regulator")
    limiters = Limiters(p.underexcitation, p.overexcitation, 4)
    supply = Source(p, p.commutation, max(4, limiters.under, limiters.over))
    e, v = p.start_field_voltage, p.start_terminal_voltage
    s = e / supply_at_start(T, supply, p, p.start_field_current)
    reachable(T, s, p.bridge_lower, p.bridge_upper, "the signal of the rectifier")
    r = s / p.inner_gain + min(p.inner_feedback * e, p.highest_feedback)
    reachable(T, r, p.lower, p.upper, "the reference of the inner loop")
    a = r / p.gain
    reachable(
        T, a, p.regulator_lower, p.regulator_upper, "the output of the voltage regulator")
    error, sum = atrest(p.proportional_gain, p.integral_gain, a)
    reachable(T, error, p.lowest_error, p.highest_error, "the voltage error")
    # measurement, integral and its place, lead-lag, rectifier and its place
    return T(given..., [v, sum, 0.0, a, s, 0.0], limiters, supply, v + error)
end
function inports(b::StaticExciterFieldVoltage)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters); source_ports(b.supply)]
end
outports(::StaticExciterFieldVoltage) = field_voltage()
function feedthrough(b::StaticExciterFieldVoltage)
    return direct_inputs(length(inports(b)), b.supply, b.limiters, false, false)
end
marks(::StaticExciterFieldVoltage) = 14
function outputs!(y, b::StaticExciterFieldVoltage, x, z, u, t)
    y[1][] = limited(x, 5, b.bridge_lower, b.bridge_upper) *
             supply!(Look(), 1, b.supply, u[1][], stator(b.supply, u), u[4][])
    return nothing
end
function walk(w, b::StaticExciterFieldVoltage, x, u)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) -
            lag(x, 1, b.filter_time, u[1][])
    error = gates!(
        w, 3, b.limiters, u, cut!(w, 1, error, b.lowest_error, b.highest_error), GATE)
    a = regulate!(
        w, 5, x, 2, b.proportional_gain, b.integral_gain, error, b.regulator_lower,
        b.regulator_upper)
    lag!(w, x, 4, b.lag_time, a)
    r = cut!(w, 8, b.gain * leadlag(x, 4, b.lead_time, b.lag_time, a), b.lower, b.upper)
    s = limited(x, 5, b.bridge_lower, b.bridge_upper)
    e = s * supply!(w, 10, b.supply, u[1][], stator(b.supply, u), u[4][])
    bend!(w, 13, b.inner_feedback * e > b.highest_feedback)
    gap = r - min(b.inner_feedback * e, b.highest_feedback)
    return limit!(
        w, 14, x, 5, (b.inner_gain * gap - s) / b.time, b.bridge_lower, b.bridge_upper)
end

"Exciter whose limiters act on the reference of the voltage."
struct StaticExciterReference <: Diagram
    filter_time::Float64
    voltage_lead_time::Float64
    voltage_lag_time::Float64
    lowest_reference::Float64
    highest_reference::Float64
    gain::Float64
    lead_time::Float64
    lag_time::Float64
    lower::Float64
    upper::Float64
    feedback_gain::Float64
    feedback_time::Float64
    low_share::Float64
    high_share::Float64
    time::Float64
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start::Vector{Float64}
    limiters::Limiters
    reference::Float64
end
function settings(::Type{<:StaticExciterReference})
    [filter_setting();
     seconds("voltage_lead_time", 0.0, "Lead of the measured voltage, T_G"; NONNEGATIVE...);
     seconds("voltage_lag_time", 0.0, "Lag of the measured voltage, T_F"; NONNEGATIVE...);
     perunit("lowest_reference", 0.8, "Lowest reference of the voltage");
     perunit("highest_reference", 1.2, "Highest reference of the voltage");
     perunit("gain", 40.0, "Gain of the regulator, K_PA"; POSITIVE...); leadlag_settings();
     perunit("lower", -4.0, "Lowest field voltage at the rated terminal voltage");
     perunit("upper", 5.0, "Highest field voltage at the rated terminal voltage");
     perunit("feedback_gain", 1.0, "Part of the field voltage that is fed back, K_IA"; NONNEGATIVE...);
     seconds("feedback_time", 3.0, "Lag of this feedback, T_IA"; POSITIVE...);
     perunit("low_share", 0.2, "Part of the feedback in the lower limit behind the gain, K_H"; NONNEGATIVE...);
     perunit("high_share", 0.2, "Part of the feedback in the upper limit behind the gain, K_L"; NONNEGATIVE...);
     seconds("time", 0.01, "Lag of the rectifier, T_A. It may be zero"; NONNEGATIVE...);
     limiter_settings(THREE_PLACES); start_voltages()]
end
function about(::Type{<:StaticExciterReference})
    About("Static exciter with limited reference"; group = "Exciters",
        help = "A thyristor bridge at the terminals. The limiters change the reference of the voltage, which has limits of its own, and a slow feedback of the field voltage replaces an integral. An exciter of type ST7C, after the descriptions in its sources. In both, the feedback lowers the limits behind the gain; with K_L = K_H = 1 the upper one is then below many usual operating points.",
        source = "$STEPSS; compared with the model of the open program Dynawo (RTE, MPL 2.0), which is wired in the same way", symbol = "exciter")
end
function make(T::Type{<:StaticExciterReference}, given...)
    p = named(T, given)
    proper(T, p.lead_time, p.lag_time)
    proper(T, p.voltage_lead_time, p.voltage_lag_time)
    ordered(T, p.lowest_reference, p.highest_reference, "reference of the voltage")
    ordered(T, p.lower, p.upper, "field voltage")
    e, v = p.start_field_voltage, p.start_terminal_voltage
    reachable(T, e, v * p.lower, v * p.upper, "the field voltage")
    back = p.feedback_gain * e
    a = e + back
    low, high = v * p.lower - p.low_share * back, v * p.upper - p.high_share * back
    reachable(T, a, low, high, "the output of the regulator")
    reference = v + a / p.gain
    reachable(T, reference, p.lowest_reference,
        p.highest_reference, "the reference of the voltage")
    # measurement and its lead-lag, lead-lag of the regulator, feedback, rectifier and its place
    return T(given..., [v, v, a, back, e, 0.0],
        Limiters(p.underexcitation, p.overexcitation, 3), reference)
end
inports(b::StaticExciterReference) = [regulator_inputs(); limiter_ports(b.limiters)]
outports(::StaticExciterReference) = field_voltage()
function feedthrough(b::StaticExciterReference)
    [i == 1 || b.time == 0 for i in eachindex(inports(b))]
end
marks(::StaticExciterReference) = 11
"What the rectifier is asked for."
function wanted!(w, b::StaticExciterReference, x, u)
    lag!(w, x, 1, b.filter_time, u[1][])
    v = lag(x, 1, b.filter_time, u[1][])
    lag!(w, x, 2, b.voltage_lag_time, v)
    v = leadlag(x, 2, b.voltage_lead_time, b.voltage_lag_time, v)
    reference = gates!(
        w, 1, b.limiters, u, b.reference + u[2][] + added(b.limiters, u), GATE)
    reference = cut!(w, 3, reference, b.lowest_reference, b.highest_reference)
    a, terminal_ = b.gain * (reference + u[3][] - v), max(u[1][], 0.0)
    low, high = terminal_ * b.lower - b.low_share * x[4],
    terminal_ * b.upper - b.high_share * x[4]
    bend!(w, 5, a < low)
    bend!(w, 6, max(a, low) > high)
    a = min(max(a, low), high)
    lag!(w, x, 3, b.lag_time, a)
    a = leadlag(x, 3, b.lead_time, b.lag_time, a) - x[4]
    return gates!(w, 7, b.limiters, u, a, OUTPUT)
end
function bridge(b::StaticExciterReference, u)
    v = max(u[1][], 0.0)
    return v * b.lower, v * b.upper
end
function outputs!(y, b::StaticExciterReference, x, z, u, t)
    y[1][] = b.time > 0 ? limited(x, 5, bridge(b, u)...) :
             clamp(wanted!(Look(), b, x, u), bridge(b, u)...)
    return nothing
end
function walk(w, b::StaticExciterReference, x, u)
    a, (low, high) = wanted!(w, b, x, u), bridge(b, u)
    now = cut!(w, 9, a, low, high)
    e = b.time > 0 ? limited(x, 5, low, high) : now
    lag!(w, x, 4, b.feedback_time, b.feedback_gain * e)
    b.time > 0 || return limit!(w, 11, x, 5, 0.0, -Inf, Inf)
    return limit!(w, 11, x, 5, (a - e) / b.time, low, high)
end

"Exciter that reads the rate of the voltage, with one time for the regulator and one for a limiter."
struct StaticExciterDifferential <: Diagram
    filter_time::Float64
    derivative_gain::Float64
    derivative_time::Float64
    deadband::Float64
    gain::Float64
    integral_time::Float64
    under_integral_time::Float64
    lower::Float64
    upper::Float64
    bridge_gain::Float64
    time::Float64
    source::String
    voltage_gain::Float64
    voltage_angle::Float64
    current_gain::Float64
    source_reactance::Float64
    commutation::Float64
    highest_supply::Float64
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start_active_current::Float64
    start_reactive_current::Float64
    start::Vector{Float64}
    limiters::Limiters
    supply::Source
    reference::Float64
end
function settings(::Type{<:StaticExciterDifferential})
    [filter_setting();
     seconds("derivative_gain", 0.02, "How strongly the rate of the voltage counts, T_CD"; NONNEGATIVE...);
     seconds("derivative_time", 0.02, "Lag of this rate, T_BD"; POSITIVE...);
     perunit("deadband", 0.05, "Rate that is ignored, to each side, Z_A"; NONNEGATIVE...);
     perunit("gain", 10.0, "Gain of the regulator, K_A"; POSITIVE...);
     seconds("integral_time", 2.0, "Integral time of the regulator, T_A"; POSITIVE...);
     seconds("under_integral_time", 2.0,
         "Integral time while the underexcitation limiter has taken over, T_AUEL"; POSITIVE...);
     perunit("lower", -0.8, "Lowest output of the regulator");
     perunit("upper", 1.0, "Highest output of the regulator");
     perunit("bridge_gain", 1.0, "Gain of the rectifier, K_AS"; POSITIVE...);
     seconds("time", 0.005, "Lag of the rectifier, T_AS"; POSITIVE...);
     source_settings(6.0; commutation = "commutation", loss = 0.1); limiter_settings();
     start_voltages(); start_current(); start_stator()]
end
function about(::Type{<:StaticExciterDifferential})
    About("Static exciter with differential part"; group = "Exciters",
        help = "A controlled rectifier. Fast changes of the terminal voltage act on it directly, outside a dead band. Its integral is a feedback of its own limited output, so it never runs away. An exciter of type ST9C, after the description in its source; the change between the two integral times is sharp.",
        source = "$STEPSS, after one description only", symbol = "exciter")
end
function make(T::Type{<:StaticExciterDifferential}, given...)
    p = named(T, given)
    ordered(T, p.lower, p.upper, "output of the regulator")
    limiters = Limiters(p.underexcitation, p.overexcitation, 4)
    supply = Source(p, p.commutation, max(4, limiters.under, limiters.over))
    e, v = p.start_field_voltage, p.start_terminal_voltage
    s = e / supply_at_start(T, supply, p, p.start_field_current)
    reachable(T, s / p.bridge_gain, p.lower, p.upper, "the output of the regulator")
    # measurement, its rate, integral, rectifier
    return T(given..., [v, v, s / p.bridge_gain, s], limiters, supply, v)
end
function inports(b::StaticExciterDifferential)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters); source_ports(b.supply)]
end
outports(::StaticExciterDifferential) = field_voltage()
function feedthrough(b::StaticExciterDifferential)
    return direct_inputs(length(inports(b)), b.supply, b.limiters, false, false)
end
marks(::StaticExciterDifferential) = 9
function outputs!(y, b::StaticExciterDifferential, x, z, u, t)
    y[1][] = x[4] * supply!(Look(), 1, b.supply, u[1][], stator(b.supply, u), u[4][])
    return nothing
end
function walk(w, b::StaticExciterDifferential, x, u)
    lag!(w, x, 1, b.filter_time, u[1][])
    v = lag(x, 1, b.filter_time, u[1][])
    rate = washout(x, 2, b.derivative_gain, b.derivative_time, v)
    lag!(w, x, 2, b.derivative_time, v)
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) - v -
            deadband!(w, 1, rate, b.deadband, true)
    a = higher!(w, 3, b.limiters, u, b.gain * error, GATE)
    time = a > b.gain * error ? b.under_integral_time : b.integral_time
    a = lower!(w, 6, b.limiters, u, cut!(w, 4, a + x[3], b.lower, b.upper), GATE)
    drive!(w, 3, (a - x[3]) / time)
    supply!(w, 7, b.supply, u[1][], stator(b.supply, u), u[4][])
    return drive!(w, 4, (b.bridge_gain * a - x[4]) / b.time)
end

"Exciter with two stages for voltage regulator, limiters and stabiliser each."
struct StaticExciterStages <: Diagram
    filter_time::Float64
    gain::Float64
    regulator_times::Vector{Float64}
    under_times::Vector{Float64}
    over_times::Vector{Float64}
    stabiliser_lower::Float64
    stabiliser_upper::Float64
    lower::Float64
    upper::Float64
    time::Float64
    source::String
    voltage_gain::Float64
    voltage_angle::Float64
    current_gain::Float64
    source_reactance::Float64
    commutation::Float64
    highest_supply::Float64
    stabiliser_place::String
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start_active_current::Float64
    start_reactive_current::Float64
    start::Vector{Float64}
    limiters::Limiters
    supply::Source
    reference::Float64
    place::Int
end
function settings(::Type{<:StaticExciterStages})
    [filter_setting(); perunit("gain", 400.0, "Gain of the regulator, K_R"; POSITIVE...);
     times_setting("regulator_times", "of the voltage regulator and of the stabiliser's path");
     times_setting("under_times", "while the underexcitation limiter has taken over");
     times_setting("over_times", "while the overexcitation limiter has taken over");
     path_limits(); perunit("lower", -5.0, "Lowest signal of the rectifier");
     perunit("upper", 6.0, "Highest signal of the rectifier");
     seconds("time", 0.005, "Lag of the rectifier, T_1"; POSITIVE...);
     source_settings(1.0; commutation = "commutation", loss = 0.05, highest = 2.0);
     path_setting(); limiter_settings(LIMITER_PLACES); start_voltages(); start_current();
     start_stator()]
end
function about(::Type{<:StaticExciterStages})
    About("Static exciter with path for the stabiliser"; group = "Exciters",
        help = "A controlled rectifier. Voltage regulator, limiters and stabiliser each have two stages of lead and lag, and the stabiliser can go on working while a limiter is in charge. An exciter of type ST10C, after the description in its source.",
        source = "$STEPSS, after one description only", symbol = "exciter")
end
function make(T::Type{<:StaticExciterStages}, given...)
    p = named(T, given)
    ordered(T, p.lower, p.upper, "signal of the rectifier")
    ordered(T, p.stabiliser_lower, p.stabiliser_upper, "path of the stabiliser")
    reachable(T, 0.0, p.stabiliser_lower, p.stabiliser_upper, "the path of the stabiliser")
    for times in (p.regulator_times, p.under_times, p.over_times)
        length(times) == 4 || refuse(T, "the times of a path are a list of four numbers.")
        times[1] > 0 && times[2] > 0 ||
            refuse(T, "the first stage of a path needs a lead and a lag above zero.")
        proper(T, times[3], times[4])
    end
    limiters = Limiters(p.underexcitation, p.overexcitation, 4)
    supply = Source(p, p.commutation, max(4, limiters.under, limiters.over))
    e, v = p.start_field_voltage, p.start_terminal_voltage
    s = e / supply_at_start(T, supply, p, p.start_field_current)
    reachable(T, s, p.lower, p.upper, "the signal of the rectifier")
    a, times = s / p.gain, p.regulator_times
    edge = (p.upper - p.lower) * times[2] / (p.gain * times[1])
    reachable(T, a, -edge, edge, "the output of the second stage")
    # measurement; two stages for voltage, underexcitation, overexcitation and stabiliser;
    # rectifier and its place
    return T(given..., [v; fill(a, 6); 0.0; 0.0; s; 0.0], limiters, supply, v + a,
        findfirst(==(p.stabiliser_place), path_setting().options))
end
function inports(b::StaticExciterStages)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters); source_ports(b.supply)]
end
outports(::StaticExciterStages) = field_voltage()
function feedthrough(b::StaticExciterStages)
    return direct_inputs(length(inports(b)), b.supply, b.limiters, false, false)
end
marks(::StaticExciterStages) = 20
function outputs!(y, b::StaticExciterStages, x, z, u, t)
    y[1][] = limited(x, 10, b.lower, b.upper) *
             supply!(Look(), 1, b.supply, u[1][], stator(b.supply, u), u[4][])
    return nothing
end
"""
One path. The stage with the second times comes first, and its output is limited so that the jump
of the other stage behind it covers the whole range of the rectifier and no more.
"""
function stages!(w, k, b::StaticExciterStages, x, i, times, input, range)
    lag!(w, x, i, times[4], input)
    edge = range * times[2] / (b.gain * times[1])
    a = cut!(w, k, leadlag(x, i, times[3], times[4], input), -edge, edge)
    lag!(w, x, i + 1, times[2], a)
    return b.gain * leadlag(x, i + 1, times[1], times[2], a)
end
function walk(w, b::StaticExciterStages, x, u)
    error, charge = contest!(w, 1, b, x, u)
    toerror, own = divided_signal(b, u, charge > 1)
    error += toerror
    range = b.upper - b.lower
    paths = (stages!(w, 3, b, x, 2, b.regulator_times, error, range),
        stages!(w, 5, b, x, 4, b.under_times, error, range),
        stages!(w, 7, b, x, 6, b.over_times, error, range))
    a = gates!(w, 13, b.limiters, u, cut!(w, 11, paths[charge], b.lower, b.upper), OUTPUT)
    own = stages!(
        w, 9, b, x, 8, b.regulator_times, own, b.stabiliser_upper - b.stabiliser_lower)
    a += cut!(w, 15, own, b.stabiliser_lower, b.stabiliser_upper)
    s = limited(x, 10, b.lower, b.upper)
    limit!(w, 17, x, 10, (a - s) / b.time, b.lower, b.upper)
    supply!(w, 18, b.supply, u[1][], stator(b.supply, u), u[4][])
    return nothing
end
