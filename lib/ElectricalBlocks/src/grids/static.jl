# Exciters without a machine of their own: controlled rectifiers. On their sources see exciters.jl.

"Exciter with a thyristor bridge fed from the terminals."
struct StaticExciter <: Diagram
    form::String
    filter_time::Float64
    lowest_error::Float64
    highest_error::Float64
    lead_time::Float64
    lag_time::Float64
    second_lead_time::Float64
    second_lag_time::Float64
    gain::Float64
    time::Float64
    regulator_lower::Float64
    regulator_upper::Float64
    lower::Float64
    upper::Float64
    commutation::Float64
    feedback_gain::Float64
    feedback_time::Float64
    current_limit::Float64
    current_gain::Float64
    stabiliser_place::String
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start::Vector{Float64}
    limiters::Limiters
    reference::Float64
    late::Bool
    old::Bool
end
function settings(::Type{<:StaticExciter})
    [form_setting("1981",
         "In that of 1981 the regulator itself has no limits, and the current also lowers the lowest field voltage");
     filter_setting();
     perunit("lowest_error", -0.2, "Lowest voltage error that counts");
     perunit("highest_error", 0.2, "Highest voltage error that counts");
     leadlag_settings();
     seconds("second_lead_time", 0.0, "Lead of the second stage"; NONNEGATIVE...);
     seconds("second_lag_time", 0.0, "Lag of the second stage"; NONNEGATIVE...);
     perunit("gain", 200.0, "Gain of the regulator, K_A"; POSITIVE...);
     seconds("time", 0.01, "Lag of the amplifier, T_A. It may be zero"; NONNEGATIVE...);
     regulator_limits(-10.0, 10.0);
     perunit("lower", -5.0, "Lowest field voltage at the rated terminal voltage");
     perunit("upper", 6.0, "Highest field voltage at the rated terminal voltage");
     perunit("commutation", 0.05,
         "Voltage the bridge loses with the field current, K_C"; NONNEGATIVE...);
     feedback_settings(0.0, 1.0);
     perunit("current_limit", 5.0, "Field current above which the limiter works, I_LR");
     perunit("current_gain", 0.0,
         "Gain of the limiter of the field current, K_LR. Zero turns it off"; NONNEGATIVE...);
     stabiliser_setting("behind the regulator"); limiter_settings(THREE_PLACES);
     start_voltages(); start_current()]
end
function about(::Type{<:StaticExciter})
    About("Static exciter"; group = "Exciters",
        help = "A thyristor bridge feeds the field from the terminals, so its highest voltage falls with theirs. In its form of 2016 it is an exciter of type ST1C, in that of 1981 one of type ST1.",
        source = "For the form of 1981 $IEEE1981, as shown in $LECTURES, and the documentation of the open program PowerSimulationsDynamics.jl; for what that of 2016 adds $STEPSS, after one description only",
        symbol = "exciter")
end
function make(T::Type{<:StaticExciter}, given...)
    p, old = named(T, given), given[1] == "1981"
    proper(T, p.lead_time, p.lag_time)
    proper(T, p.second_lead_time, p.second_lag_time)
    ordered(T, p.lower, p.upper, "field voltage")
    ordered(T, p.regulator_lower, p.regulator_upper, "regulator")
    ordered(T, p.lowest_error, p.highest_error, "voltage error")
    p.time > 0 || p.feedback_gain == 0 ||
        refuse(T, "with the damping feedback, the amplifier needs a lag above zero.")
    e, v, i = p.start_field_voltage, p.start_terminal_voltage, p.start_field_current
    drop = p.commutation * i
    reachable(
        T, e, v * p.lower - (old ? drop : 0.0), v * p.upper - drop, "the field voltage")
    a = e + p.current_gain * max(i - p.current_limit, 0.0)
    old ||
        reachable(T, a, p.regulator_lower, p.regulator_upper, "the output of the regulator")
    reachable(T, a / p.gain, p.lowest_error, p.highest_error, "the voltage error")
    # measurement, both stages, amplifier and its place, feedback
    return T(given..., [v, a / p.gain, a / p.gain, a, 0.0, e],
        Limiters(p.underexcitation, p.overexcitation, 4), v + a / p.gain,
        p.stabiliser_place == "late", old)
end
inports(b::StaticExciter) = [regulator_inputs(); field_current(); limiter_ports(b.limiters)]
outports(::StaticExciter) = field_voltage()
function feedthrough(b::StaticExciter)
    l, now = b.limiters, b.time == 0
    return [i in (1, 4) || now || i == 3 && b.late ||
                i == l.under && l.under_place == OUTPUT ||
                i == l.over && l.over_place == OUTPUT
            for i in eachindex(inports(b))]
end
condition_count(::StaticExciter) = 12
function amplifier_limits(b::StaticExciter)
    return b.old ? (-Inf, Inf) : (b.regulator_lower, b.regulator_upper)
end
"What the regulator gives, and the voltage it wants from the bridge."
function wanted!(w, b::StaticExciter, x, u, regulator)
    a = regulator
    b.late && (a += u[3][])
    over = u[4][] - b.current_limit
    bend!(w, 6, over > 0)
    return gates!(w, 7, b.limiters, u, a - b.current_gain * max(over, 0.0), OUTPUT)
end
"The way from the voltage error to the amplifier."
function ahead!(w, b::StaticExciter, x, u, feedback)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] + (b.late ? 0.0 : u[3][]) + added(b.limiters, u) -
            lag(x, 1, b.filter_time, u[1][]) - feedback
    error = gates!(
        w, 3, b.limiters, u, cut!(w, 1, error, b.lowest_error, b.highest_error), GATE)
    lag!(w, x, 2, b.lag_time, error)
    a = leadlag(x, 2, b.lead_time, b.lag_time, error)
    lag!(w, x, 3, b.second_lag_time, a)
    return b.gain * leadlag(x, 3, b.second_lead_time, b.second_lag_time, a)
end
function bridge(b::StaticExciter, u)
    v, drop = max(u[1][], 0.0), b.commutation * u[4][]
    return v * b.lower - (b.old ? drop : 0.0), v * b.upper - drop
end
function outputs!(y, b::StaticExciter, x, z, u, t)
    low, high = amplifier_limits(b)
    regulator = b.time > 0 ? limited(x, 4, low, high) :
                clamp(ahead!(Look(), b, x, u, 0.0), low, high)
    y[1][] = clamp(wanted!(Look(), b, x, u, regulator), bridge(b, u)...)
    return nothing
end
function walk(w, b::StaticExciter, x, u)
    low, high = amplifier_limits(b)
    if b.time > 0
        regulator = limited(x, 4, low, high)
        e = wanted!(w, b, x, u, regulator)
        a = ahead!(w, b, x, u, washout(x, 6, b.feedback_gain, b.feedback_time, e))
        limit!(w, 5, x, 4, (a - regulator) / b.time, low, high)
        cut!(w, 11, 0.0, -Inf, Inf)
    else
        a = ahead!(w, b, x, u, 0.0)
        e = wanted!(w, b, x, u, cut!(w, 11, a, low, high))
        limit!(w, 5, x, 4, 0.0, -Inf, Inf)
    end
    lag!(w, x, 6, b.feedback_time, e)
    cut!(w, 9, e, bridge(b, u)...)
    return nothing
end

"Exciter with a controlled rectifier and two regulators, one behind the other."
struct SourceControlledExciter <: Diagram
    form::String
    filter_time::Float64
    proportional_gain::Float64
    integral_gain::Float64
    lower::Float64
    upper::Float64
    time::Float64
    inner_proportional_gain::Float64
    inner_integral_gain::Float64
    inner_lower::Float64
    inner_upper::Float64
    bridge_lower::Float64
    bridge_upper::Float64
    inner_feedback::Float64
    feedback_time::Float64
    highest_feedback::Float64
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
    late::Bool
    old::Bool
end
function settings(::Type{<:SourceControlledExciter})
    [form_setting("2005",
         "In that of 2005 the lag lies between the two regulators, and the rectifier has no limits of its own");
     filter_setting();
     perunit("proportional_gain", 4.0, "Proportional gain of the voltage regulator, K_PR";
         NONNEGATIVE...);
     number("integral_gain", 4.0, "Integral gain of the voltage regulator, K_IR";
         unit = "1/s", NONNEGATIVE...);
     perunit("lower", -1.0, "Lowest output of the voltage regulator");
     perunit("upper", 1.0, "Highest output of the voltage regulator");
     seconds("time", 0.02, "Lag, T_A. It may be zero"; NONNEGATIVE...);
     inner_settings(1.0, 0.0, -1.0, 1.0);
     perunit("bridge_lower", -1.0, "Lowest signal of the rectifier");
     perunit("bridge_upper", 1.0, "Highest signal of the rectifier");
     perunit("inner_feedback", 0.0,
         "Part of the field voltage that the inner regulator reads, K_G"; NONNEGATIVE...);
     seconds("feedback_time", 0.0, "Lag of this feedback, T_G"; NONNEGATIVE...);
     perunit("highest_feedback", 10.0, "Highest value of this feedback");
     source_settings(6.0; commutation = "commutation", loss = 0.1);
     stabiliser_setting(); limiter_settings(THREE_PLACES); start_voltages();
     start_current();
     start_stator()]
end
function about(::Type{<:SourceControlledExciter})
    About("Static exciter with two regulators"; group = "Exciters",
        help = "A controlled rectifier behind a source made of terminal voltage and stator current. An inner regulator can hold the field voltage. In its form of 2016 it is an exciter of type ST4C, in that of 2005 one of type ST4B.",
        source = "For the form of 2005 the diagram of type ST4B in $LECTURES and the documentation of the open program GridKit; for what that of 2016 changes $STEPSS, after one description only",
        symbol = "exciter")
end
function make(T::Type{<:SourceControlledExciter}, given...)
    p, old = named(T, given), given[1] == "2005"
    ordered(T, p.lower, p.upper, "voltage regulator")
    ordered(T, p.inner_lower, p.inner_upper, "inner regulator")
    ordered(T, p.bridge_lower, p.bridge_upper, "signal of the rectifier")
    working(T, p.proportional_gain, p.integral_gain, "voltage regulator")
    working(T, p.inner_proportional_gain, p.inner_integral_gain, "inner regulator")
    limiters = Limiters(p.underexcitation, p.overexcitation, 4)
    supply = Source(p, p.commutation, max(4, limiters.under, limiters.over))
    e, v = p.start_field_voltage, p.start_terminal_voltage
    m = e / supply_at_start(T, supply, p, p.start_field_current)
    reachable(T, m, p.inner_lower, p.inner_upper, "the output of the inner regulator")
    old || reachable(T, m, p.bridge_lower, p.bridge_upper, "the signal of the rectifier")
    gap, inner = atrest(p.inner_proportional_gain, p.inner_integral_gain, m)
    a = gap + min(p.inner_feedback * e, p.highest_feedback)
    reachable(T, a, p.lower, p.upper, "the output of the voltage regulator")
    error, sum = atrest(p.proportional_gain, p.integral_gain, a)
    # measurement, integral and its place, lag and its place, inner integral and its place,
    # feedback
    return T(given..., [v, sum, 0.0, old ? a : m, 0.0, inner, 0.0, p.inner_feedback * e],
        limiters, supply, v + error, p.stabiliser_place == "late", old)
end
function inports(b::SourceControlledExciter)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters); source_ports(b.supply)]
end
outports(::SourceControlledExciter) = field_voltage()
"""
Inputs that act on the output at once: always those of the supply; without a lag at the end also
the limiters at the last gates; without any lag all of them.
"""
function direct_inputs(n, supply, limiters, last, all)
    return [i in (1, 4) || supply.at > 0 && i >= supply.at || all ||
                last && (i == limiters.under && limiters.under_place == OUTPUT ||
                 i == limiters.over && limiters.over_place == OUTPUT) for i in 1:n]
end
function feedthrough(b::SourceControlledExciter)
    return direct_inputs(length(inports(b)), b.supply, b.limiters, b.old, b.time == 0)
end
condition_count(::SourceControlledExciter) = 17
"The regulator of the voltage."
function outer!(w, b::SourceControlledExciter, x, u)
    error = front!(w, 1, b, x, u, 0.0)
    return regulate!(
        w, 3, x, 2, b.proportional_gain, b.integral_gain, error, b.lower, b.upper)
end
"From the sum of the inner regulator to the rectifier, through its limits and gates."
function passed!(w, k, b::SourceControlledExciter, u, sum)
    m = gates!(w, k, b.limiters, u, clamp(sum, b.inner_lower, b.inner_upper), OUTPUT)
    b.old && return m
    return cut!(w, k + 2, m, b.bridge_lower, b.bridge_upper)
end
"The signal of the rectifier. `a` is the output of the first regulator."
function signal(b::SourceControlledExciter, x, u, supply, a)
    q, m = b.inner_proportional_gain,
    integral(x, 6, b.inner_lower, b.inner_upper, b.inner_proportional_gain == 0)
    top = b.highest_feedback
    b.feedback_time > 0 && return passed!(Look(), 1, b, u, q * (a - min(x[8], top)) + m)
    back = b.inner_feedback * supply
    s = passed!(Look(), 1, b, u, closed(q * a + m, q * back))
    return back * s <= top ? s : passed!(Look(), 1, b, u, q * (a - top) + m)
end
function rectifier(b::SourceControlledExciter, x, u, supply)
    !b.old && b.time > 0 && return limited(x, 4, b.bridge_lower, b.bridge_upper)
    return signal(b, x, u, supply, b.old && b.time > 0 ? x[4] : outer!(Look(), b, x, u))
end
function outputs!(y, b::SourceControlledExciter, x, z, u, t)
    supply = supply!(Look(), 1, b.supply, u[1][], stator(b.supply, u), u[4][])
    y[1][] = supply * rectifier(b, x, u, supply)
    return nothing
end
function walk(w, b::SourceControlledExciter, x, u)
    supply = supply!(w, 6, b.supply, u[1][], stator(b.supply, u), u[4][])
    s = rectifier(b, x, u, supply)
    a = outer!(w, b, x, u)
    first_ = b.old ? lag(x, 4, b.time, a) : a
    back = b.inner_feedback * supply * s
    lag!(w, x, 8, b.feedback_time, back)
    read = lag(x, 8, b.feedback_time, back)
    bend!(w, 9, read > b.highest_feedback)
    error = first_ - min(read, b.highest_feedback)
    m = regulate!(w, 10, x, 6, b.inner_proportional_gain, b.inner_integral_gain, error,
        b.inner_lower, b.inner_upper)
    m = passed!(w, 13, b, u, m)
    b.old && cut!(w, 15, 0.0, -Inf, Inf)
    low, high = b.old ? (-Inf, Inf) : (b.bridge_lower, b.bridge_upper)
    # the lag stands behind the first regulator, or before the rectifier
    into, now = b.old ? (a, x[4]) : (m, s)
    return limit!(w, 17, x, 4, b.time > 0 ? (into - now) / b.time : 0.0, low, high)
end

"Exciter with a rectifier at the terminals and a way of its own for each limiter."
struct StaticExciterPaths <: Diagram
    filter_time::Float64
    gain::Float64
    regulator_times::Vector{Float64}
    under_times::Vector{Float64}
    over_times::Vector{Float64}
    lower::Float64
    upper::Float64
    commutation::Float64
    time::Float64
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start::Vector{Float64}
    limiters::Limiters
    reference::Float64
end
function times_setting(name, what)
    Setting(name, :numbers, [1.0, 5.0, 0.5, 0.1]; unit = "s",
        help = "Two stages $what: first lead, first lag, second lead, second lag", NONNEGATIVE...)
end
function settings(::Type{<:StaticExciterPaths})
    [filter_setting(); perunit("gain", 200.0, "Gain of the regulator, K_R"; POSITIVE...);
     times_setting("regulator_times", "of the voltage regulator");
     times_setting("under_times", "while the underexcitation limiter has taken over");
     times_setting("over_times", "while the overexcitation limiter has taken over");
     perunit("lower", -5.0, "Lowest output, also at the rated terminal voltage");
     perunit("upper", 6.0, "Highest output, also at the rated terminal voltage");
     perunit("commutation", 0.05,
         "Voltage the bridge loses with the field current, K_C"; NONNEGATIVE...);
     seconds("time", 0.005, "Lag of the thyristor bridge, T_1"; POSITIVE...);
     limiter_settings(); start_voltages(); start_current()]
end
function about(::Type{<:StaticExciterPaths})
    About("Static exciter with three paths"; group = "Exciters",
        help = "A thyristor bridge at the terminals. Voltage regulator and limiters each have two stages of lead and lag of their own, and the path of the one that acts drives the bridge. An exciter of type ST5C, after the description in its source.",
        source = "$STEPSS, after one description only", symbol = "exciter")
end
function make(T::Type{<:StaticExciterPaths}, given...)
    p = named(T, given)
    ordered(T, p.lower, p.upper, "field voltage")
    for times in (p.regulator_times, p.under_times, p.over_times)
        length(times) == 4 || refuse(T, "the times of a path are a list of four numbers.")
        proper(T, times[1], times[2])
        proper(T, times[3], times[4])
    end
    e, v = p.start_field_voltage, p.start_terminal_voltage
    reachable(T, e, v * p.lower, v * p.upper, "the field voltage")
    a = e + p.commutation * p.start_field_current
    reachable(T, a, p.lower, p.upper, "the output of the regulator")
    # measurement, two stages of each path, bridge and its place
    return T(given..., [v; fill(a / p.gain, 6); e; 0.0],
        Limiters(p.underexcitation, p.overexcitation, 4), v + a / p.gain)
end
function inports(b::StaticExciterPaths)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters)]
end
outports(::StaticExciterPaths) = field_voltage()
feedthrough(b::StaticExciterPaths) = [i == 1 for i in eachindex(inports(b))]
condition_count(::StaticExciterPaths) = 11
function outputs!(y, b::StaticExciterPaths, x, z, u, t)
    v = max(u[1][], 0.0)
    y[1][] = limited(x, 8, v * b.lower, v * b.upper)
    return nothing
end
"One path. The output of its first stage is limited, its state is not."
function path!(w, k, b::StaticExciterPaths, x, i, times, input)
    lag!(w, x, i, times[2], input)
    a = leadlag(x, i, times[1], times[2], input)
    a = cut!(w, k, a, b.lower / b.gain, b.upper / b.gain)
    lag!(w, x, i + 1, times[4], a)
    return leadlag(x, i + 1, times[3], times[4], a)
end
function walk(w, b::StaticExciterPaths, x, u)
    lag!(w, x, 1, b.filter_time, u[1][])
    l = b.limiters
    error = b.reference + u[2][] + added(l, u) - lag(x, 1, b.filter_time, u[1][])
    above = higher!(w, 1, l, u, error, GATE)
    below = lower!(w, 2, l, u, above, GATE)
    input = below + u[3][]
    a = path!(w, 3, b, x, 2, b.regulator_times, input)
    under = path!(w, 5, b, x, 4, b.under_times, input)
    over = path!(w, 7, b, x, 6, b.over_times, input)
    a = below < above ? over : above > error ? under : a
    a = cut!(w, 9, b.gain * a, b.lower, b.upper)
    v = max(u[1][], 0.0)
    e = limited(x, 8, v * b.lower, v * b.upper)
    return limit!(
        w, 11, x, 8, (a - b.commutation * u[4][] - e) / b.time, v * b.lower, v * b.upper)
end

"Exciter with a direct way past its inner regulator, and a limiter of the field current."
struct StaticExciterFeedforward <: Diagram
    filter_time::Float64
    proportional_gain::Float64
    integral_gain::Float64
    regulator_lower::Float64
    regulator_upper::Float64
    direct_gain::Float64
    inner_gain::Float64
    inner_feedback::Float64
    feedback_time::Float64
    lower::Float64
    upper::Float64
    bridge_lower::Float64
    bridge_upper::Float64
    time::Float64
    current_limit::Float64
    current_gain::Float64
    source::String
    voltage_gain::Float64
    voltage_angle::Float64
    source_current_gain::Float64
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
const FOUR_PLACES = [PLACES[1:3]; "late sum"; "output gate"]
function renamed(q::Setting, name)
    Setting(
        name, q.kind, q.default, q.unit, q.help, q.smallest, q.largest, q.options)
end
function settings(::Type{<:StaticExciterFeedforward})
    source = [q.name == "current_gain" ? renamed(q, "source_current_gain") : q
              for q in source_settings(1.0; commutation = "commutation", loss = 0.02, highest = 2.0)]
    [filter_setting();
     perunit("proportional_gain", 20.0, "Proportional gain of the voltage regulator, K_PA";
         NONNEGATIVE...);
     number("integral_gain", 40.0, "Integral gain of the voltage regulator, K_IA";
         unit = "1/s", NONNEGATIVE...);
     regulator_limits(-5.0, 5.0);
     perunit("direct_gain", 1.0, "Gain past the inner regulator, K_FF"; NONNEGATIVE...);
     perunit("inner_gain", 1.0, "Gain of the inner regulator, K_M"; NONNEGATIVE...);
     perunit("inner_feedback", 1.0,
         "Part of the field voltage that the inner regulator reads, K_G"; NONNEGATIVE...);
     seconds("feedback_time", 0.02, "Lag of this feedback, T_G"; NONNEGATIVE...);
     perunit("lower", -4.0, "Lowest output of the inner regulator");
     perunit("upper", 5.0, "Highest output of the inner regulator");
     perunit("bridge_lower", -4.0, "Lowest signal of the rectifier");
     perunit("bridge_upper", 5.0, "Highest signal of the rectifier");
     seconds("time", 0.01, "Lag of the rectifier, T_A. It may be zero"; NONNEGATIVE...);
     perunit("current_limit", 5.0, "Field current at which the limiter leaves nothing, K_CI I_LR");
     perunit("current_gain", 15.0, "Gain of the limiter of the field current, K_LR"; POSITIVE...);
     source; limiter_settings(FOUR_PLACES); start_voltages(); start_current();
     start_stator()]
end
function about(::Type{<:StaticExciterFeedforward})
    About("Static exciter with limiter of the field current"; group = "Exciters",
        help = "A controlled rectifier. The voltage regulator acts through an inner regulator of the field voltage and past it, and a limiter of the field current takes over at a gate. An exciter of type ST6C, after the descriptions in its sources.",
        source = "$STEPSS; the documentation of the open program PowerSimulationsDynamics.jl describes the older type ST6B with the same inner regulator and limiter",
        symbol = "exciter")
end
function make(T::Type{<:StaticExciterFeedforward}, given...)
    p = named(T, given)
    ordered(T, p.regulator_lower, p.regulator_upper, "voltage regulator")
    ordered(T, p.lower, p.upper, "inner regulator")
    ordered(T, p.bridge_lower, p.bridge_upper, "signal of the rectifier")
    working(T, p.proportional_gain, p.integral_gain, "voltage regulator")
    working(T, p.direct_gain, p.inner_gain, "way to the rectifier")
    limiters = Limiters(p.underexcitation, p.overexcitation, 4)
    supply = Source(merge(p, (; current_gain = p.source_current_gain)), p.commutation,
        max(4, limiters.under, limiters.over))
    e, v, i = p.start_field_voltage, p.start_terminal_voltage, p.start_field_current
    s, top = e / supply_at_start(T, supply, p, i), p.current_gain * (p.current_limit - i)
    reachable(T, s, max(p.lower, p.bridge_lower), min(p.upper, p.bridge_upper),
        "the signal of the rectifier")
    s <= top || refuse(T, "at the start the limiter of the field current would act.",
        "Raise its limit or its gain.")
    a = (s + p.inner_gain * p.inner_feedback * e) / (p.direct_gain + p.inner_gain)
    reachable(T, a, p.regulator_lower, min(p.regulator_upper, top),
        "the output of the voltage regulator")
    error, sum = atrest(p.proportional_gain, p.integral_gain, a)
    # measurement, integral and its place, rectifier and its place, feedback
    return T(
        given..., [v, sum, 0.0, s, 0.0, p.inner_feedback * e], limiters, supply, v + error)
end
function inports(b::StaticExciterFeedforward)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters); source_ports(b.supply)]
end
outports(::StaticExciterFeedforward) = field_voltage()
function feedthrough(b::StaticExciterFeedforward)
    return direct_inputs(length(inports(b)), b.supply, b.limiters, false, b.time == 0)
end
condition_count(::StaticExciterFeedforward) = 18
"What the limiter of the field current allows."
function allowed!(w, k, b::StaticExciterFeedforward, u)
    top = b.current_gain * (b.current_limit - u[4][])
    bend!(w, k, top < b.lower)
    return max(top, b.lower)
end
function outer!(w, b::StaticExciterFeedforward, x, u, top)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] + added(b.limiters, u) - lag(x, 1, b.filter_time, u[1][])
    error = gates!(w, 1, b.limiters, u, error, GATE) + u[3][] + added(b.limiters, u, LATE)
    bend!(w, 3, top < b.regulator_upper)
    high = max(b.regulator_lower, min(b.regulator_upper, top))
    return regulate!(w, 4, x, 2, b.proportional_gain, b.integral_gain, error,
        b.regulator_lower, high)
end
function passed!(w, k, b::StaticExciterFeedforward, u, sum, top)
    s = gates!(w, k + 2, b.limiters, u, cut!(w, k, sum, b.lower, b.upper), OUTPUT)
    bend!(w, k + 4, s > top)
    return cut!(w, k + 5, min(s, top), b.bridge_lower, b.bridge_upper)
end
function rectifier(b::StaticExciterFeedforward, x, u, supply, top)
    b.time > 0 && return limited(x, 4, b.bridge_lower, b.bridge_upper)
    a, back = (b.direct_gain + b.inner_gain) * outer!(Look(), b, x, u, top), b.inner_gain
    b.feedback_time > 0 && return passed!(Look(), 1, b, u, a - back * x[6], top)
    return passed!(Look(), 1, b, u, closed(a, back * b.inner_feedback * supply), top)
end
function outputs!(y, b::StaticExciterFeedforward, x, z, u, t)
    supply = supply!(Look(), 1, b.supply, u[1][], stator(b.supply, u), u[4][])
    y[1][] = supply * rectifier(b, x, u, supply, allowed!(Look(), 1, b, u))
    return nothing
end
function walk(w, b::StaticExciterFeedforward, x, u)
    supply = supply!(w, 7, b.supply, u[1][], stator(b.supply, u), u[4][])
    top = allowed!(w, 10, b, u)
    s = rectifier(b, x, u, supply, top)
    a = outer!(w, b, x, u, top)
    back = b.inner_feedback * supply * s
    lag!(w, x, 6, b.feedback_time, back)
    sum = b.direct_gain * a + b.inner_gain * (a - lag(x, 6, b.feedback_time, back))
    into = passed!(w, 11, b, u, sum, top)
    return limit!(w, 18, x, 4, b.time > 0 ? (into - s) / b.time : 0.0, b.bridge_lower,
        b.bridge_upper)
end

"Exciter with an inner regulator of the machine's field current."
struct StaticExciterFieldCurrent <: Diagram
    filter_time::Float64
    proportional_gain::Float64
    integral_gain::Float64
    regulator_lower::Float64
    regulator_upper::Float64
    inner_proportional_gain::Float64
    inner_integral_gain::Float64
    inner_lower::Float64
    inner_upper::Float64
    current_feedback::Float64
    feedback_time::Float64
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
    second_gain::Float64
    second_commutation::Float64
    second_highest::Float64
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
function settings(::Type{<:StaticExciterFieldCurrent})
    [filter_setting();
     perunit("proportional_gain", 5.0, "Proportional gain of the voltage regulator, K_PR";
         NONNEGATIVE...);
     number("integral_gain", 10.0, "Integral gain of the voltage regulator, K_IR";
         unit = "1/s", NONNEGATIVE...);
     regulator_limits(0.0, 5.0); inner_settings(5.0, 5.0, -5.0, 6.0);
     perunit("current_feedback", 1.0,
         "Part of the field current that the inner regulator reads, K_F"; NONNEGATIVE...);
     seconds("feedback_time", 0.01, "Lag of this measurement, T_F"; NONNEGATIVE...);
     perunit("gain", 1.0, "Gain of the rectifier, K_A"; POSITIVE...);
     seconds("time", 0.01, "Lag of the rectifier, T_A"; POSITIVE...);
     perunit("lower", -5.0, "Lowest signal of the rectifier");
     perunit("upper", 6.0, "Highest signal of the rectifier");
     source_settings(1.0; commutation = "commutation", loss = 0.05, highest = 2.0);
     perunit("second_gain", 0.0,
         "Voltage of a second source for the stator current, which is added, K_I2"; NONNEGATIVE...);
     perunit(
         "second_commutation", 0.0, "Voltage its rectifier loses with the field current";
         NONNEGATIVE...);
     perunit("second_highest", 1.0, "Highest voltage of the second source"; NONNEGATIVE...);
     limiter_settings(); start_voltages(); start_current(); start_stator()]
end
function about(::Type{<:StaticExciterFieldCurrent})
    About("Static exciter with regulator of the field current"; group = "Exciters",
        help = "A controlled rectifier. The voltage regulator gives the reference for an inner regulator of the field current. A second source can add voltage from the stator current. An exciter of type ST8C, after the descriptions in its sources.",
        source = "$STEPSS; documentation of the open program PowerSimulationsDynamics.jl, without the second source and the limiters",
        symbol = "exciter")
end
"Voltage of the second source."
function second_supply!(w, k, b, current, load)
    v = rectified!(w, k, b.second_gain * abs(current), b.second_commutation * load)
    bend!(w, k + 2, v > b.second_highest)
    return min(v, b.second_highest)
end
function make(T::Type{<:StaticExciterFieldCurrent}, given...)
    p = named(T, given)
    ordered(T, p.regulator_lower, p.regulator_upper, "voltage regulator")
    ordered(T, p.inner_lower, p.inner_upper, "inner regulator")
    ordered(T, p.lower, p.upper, "signal of the rectifier")
    working(T, p.proportional_gain, p.integral_gain, "voltage regulator")
    working(T, p.inner_proportional_gain, p.inner_integral_gain, "inner regulator")
    limiters = Limiters(p.underexcitation, p.overexcitation, 4)
    supply = Source(p, p.commutation, max(4, limiters.under, limiters.over);
        more = p.second_gain > 0)
    e, v, i = p.start_field_voltage, p.start_terminal_voltage, p.start_field_current
    second = second_supply!(
        Look(), 1, p, complex(p.start_active_current, p.start_reactive_current), i)
    s = (e - second) / supply_at_start(T, supply, p, i)
    reachable(T, s, p.lower, p.upper, "the signal of the rectifier")
    reachable(
        T, s / p.gain, p.inner_lower, p.inner_upper, "the output of the inner regulator")
    gap, inner = atrest(p.inner_proportional_gain, p.inner_integral_gain, s / p.gain)
    a = gap + p.current_feedback * i
    reachable(
        T, a, p.regulator_lower, p.regulator_upper, "the output of the voltage regulator")
    error, sum = atrest(p.proportional_gain, p.integral_gain, a)
    # measurement, integral and its place, field current, inner integral and its place,
    # rectifier and its place
    return T(given..., [v, sum, 0.0, p.current_feedback * i, inner, 0.0, s, 0.0], limiters,
        supply, v + error)
end
function inports(b::StaticExciterFieldCurrent)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters); source_ports(b.supply)]
end
outports(::StaticExciterFieldCurrent) = field_voltage()
function feedthrough(b::StaticExciterFieldCurrent)
    return direct_inputs(length(inports(b)), b.supply, b.limiters, false, false)
end
condition_count(::StaticExciterFieldCurrent) = 15
function output!(w, k, b::StaticExciterFieldCurrent, x, u)
    current = stator(b.supply, u)
    first_ = supply!(w, k, b.supply, u[1][], current, u[4][])
    return limited(x, 7, b.lower, b.upper) * first_ +
           second_supply!(w, k + 3, b, current, u[4][])
end
function outputs!(y, b::StaticExciterFieldCurrent, x, z, u, t)
    y[1][] = output!(Look(), 1, b, x, u)
    return nothing
end
function walk(w, b::StaticExciterFieldCurrent, x, u)
    output!(w, 1, b, x, u)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) -
            lag(x, 1, b.filter_time, u[1][])
    a = regulate!(
        w, 7, x, 2, b.proportional_gain, b.integral_gain, error, b.regulator_lower,
        b.regulator_upper)
    i = b.current_feedback * u[4][]
    lag!(w, x, 4, b.feedback_time, i)
    a = gates!(w, 10, b.limiters, u, a - lag(x, 4, b.feedback_time, i), GATE)
    a = regulate!(w, 12, x, 5, b.inner_proportional_gain, b.inner_integral_gain, a,
        b.inner_lower, b.inner_upper)
    s = limited(x, 7, b.lower, b.upper)
    return limit!(w, 15, x, 7, (b.gain * a - s) / b.time, b.lower, b.upper)
end
