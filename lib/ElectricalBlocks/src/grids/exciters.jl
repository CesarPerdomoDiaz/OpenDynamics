# Exciters and their voltage regulators.
#
# The models are written after descriptions of the standard by others, which each block names. Nobody
# has compared them with the standard itself. The STEPSS documentation was read at its revision
# c5cb3af of 30 December 2026, only the pages under src/content/docs. The voltage reference that
# keeps the operating point follows from the settings, so a block starts at rest; its input
# "reference" is what is added to it.

const LECTURES = "T. J. Overbye, Power System Stability, open lectures of ECEN 667, Texas A&M University, 2021, lectures 10 and 11"
const STEPSS = "STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0"
const IEEE1981 = "IEEE Committee Report, Excitation System Models for Power System Stability Studies, IEEE Transactions PAS-100, 1981"

function regulator_inputs()
    [
        Port("terminal_voltage"; unit = "pu",
            help = "Voltage at the terminals, or a compensated one"),
        Port("reference"; unit = "pu", help = "Added to the reference of the operating point"),
        Port("stabiliser"; unit = "pu", help = "Signal of the stabiliser")]
end
field_current() = Port("field_current"; unit = "pu", help = "Field current of the machine")
function field_voltage()
    [Port("field_voltage"; unit = "pu", help = "Field voltage of the machine")]
end
function start_voltages()
    [
        perunit("start_field_voltage", 2.0, "Field voltage at the start"; NONNEGATIVE...),
        perunit("start_terminal_voltage", 1.0, "Terminal voltage at the start"; POSITIVE...)]
end
function start_current()
    perunit("start_field_current", 2.0, "Field current at the start"; NONNEGATIVE...)
end
function filter_setting()
    seconds(
        "filter_time", 0.0, "Lag of the voltage measurement, T_R"; NONNEGATIVE...)
end
function leadlag_settings()
    [
        seconds("lead_time", 0.0, "Lead of the regulator, T_C"; NONNEGATIVE...),
        seconds("lag_time", 0.0, "Lag of the regulator, T_B"; NONNEGATIVE...)]
end
function amplifier_settings(gain, time, low, high)
    [
        perunit("gain", gain, "Gain of the regulator, K_A"; POSITIVE...),
        seconds("time", time, "Lag of the amplifier, T_A"; POSITIVE...),
        perunit("lower", low, "Lowest output of the regulator"),
        perunit("upper", high, "Highest output of the regulator")]
end
function feedback_settings(gain, time)
    [perunit("feedback_gain", gain, "Gain of the damping feedback, K_F"; NONNEGATIVE...),
        seconds("feedback_time", time, "Time of the damping feedback, T_F"; POSITIVE...)]
end

# ---------------------------------------------------------------- direct-current machine

"Exciter with a direct-current machine and a continuous regulator."
struct DCExciter <: Diagram
    filter_time::Float64
    lead_time::Float64
    lag_time::Float64
    gain::Float64
    time::Float64
    lower::Float64
    upper::Float64
    supply::String
    exciter_constant::Float64
    self_excited::Bool
    exciter_time::Float64
    lowest_voltage::Float64
    saturation::String
    voltage_1::Float64
    factor_1::Float64
    voltage_2::Float64
    factor_2::Float64
    feedback_gain::Float64
    feedback_time::Float64
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start::Vector{Float64}
    curve::Saturation
    limiters::Limiters
    slope::Float64                     # K_E, given or found
    reference::Float64
    follows::Bool                      # the limits follow the terminal voltage
end
function settings(::Type{<:DCExciter})
    [filter_setting(); leadlag_settings(); amplifier_settings(50.0, 0.05, -5.0, 5.0);
     Setting("supply", :choice, "independent"; options = ["independent", "terminals"],
         help = "What feeds the regulator. From the terminals, its limits are proportional to their voltage");
     exciter_settings(0.5);
     saturation_settings(3.0, 0.1, 4.0, 0.3); feedback_settings(0.05, 1.0);
     under_setting(); over_setting(); start_voltages()]
end
function exciter_settings(time)
    [
        perunit("exciter_constant", 1.0,
            "Resistance of the field circuit, K_E. Below 1 if the exciter feeds its own field"),
        Setting("self_excited", :flag, false;
            help = "Choose K_E so that the regulator has nothing to do in the operating point, as if its rheostat had been set by hand"),
        seconds("exciter_time", time, "Time of the exciter, T_E"; POSITIVE...),
        perunit("lowest_voltage", 0.0, "Lowest field voltage")]
end
function about(::Type{<:DCExciter})
    About("Exciter with DC machine"; group = "Exciters",
        help = "A direct-current machine feeds the field, and a regulator with a lag feeds the field of that machine. With an independent supply it is an exciter of type DC1C, fed from the terminals one of type DC2C, after the descriptions in its sources.",
        source = "Diagram of type DC1C in $LECTURES; for the supply from the terminals $STEPSS; documentation of the open program GridKit",
        symbol = "exciter")
end
"The factor K_E, given or chosen for a regulator at rest."
function fieldslope(p, curve)
    e = p.start_field_voltage
    p.self_excited && e > 0 || return p.exciter_constant
    return -added(curve, e) / e
end
function make(T::Type{<:DCExciter}, given...)
    p = named(T, given)
    proper(T, p.lead_time, p.lag_time)
    ordered(T, p.lower, p.upper, "output of the regulator")
    curve = Saturation(T, p.saturation, p.voltage_1, p.factor_1, p.voltage_2, p.factor_2)
    follows = p.supply == "terminals"
    e, v = p.start_field_voltage, p.start_terminal_voltage
    e >= p.lowest_voltage || refuse(T, "it cannot start below its lowest field voltage.")
    slope, scale = fieldslope(p, curve), follows ? v : 1.0
    r = slope * e + added(curve, e)
    reachable(T, r, scale * p.lower, scale * p.upper, "the output of the regulator")
    # measurement, lead-lag, regulator and its place, feedback, field voltage and its place
    start = [v, r / p.gain, r, 0.0, e, e, 0.0]
    return T(given..., start, curve, Limiters(p.underexcitation, p.overexcitation, 3),
        slope, v + r / p.gain, follows)
end
inports(b::DCExciter) = [regulator_inputs(); limiter_ports(b.limiters)]
outports(::DCExciter) = field_voltage()
feedthrough(b::DCExciter) = fill(false, length(inports(b)))
condition_count(::DCExciter) = 4
function outputs!(y, b::DCExciter, x, z, u, t)
    y[1][] = limited(x, 6, b.lowest_voltage, Inf)
    return nothing
end
function walk(w, b::DCExciter, x, u)
    v = u[1][]
    e = limited(x, 6, b.lowest_voltage, Inf)
    lag!(w, x, 1, b.filter_time, v)
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) -
            lag(x, 1, b.filter_time, v) - washout(x, 5, b.feedback_gain, b.feedback_time, e)
    lag!(w, x, 2, b.lag_time, error)
    lag!(w, x, 5, b.feedback_time, e)
    a = gates!(w, 1, b.limiters, u, leadlag(x, 2, b.lead_time, b.lag_time, error))
    scale = b.follows ? max(v, 0.0) : 1.0
    low, high = scale * b.lower, scale * b.upper
    r = limited(x, 3, low, high)
    limit!(w, 3, x, 3, (b.gain * a - r) / b.time, low, high)
    limit!(w, 4, x, 6, (r - b.slope * e - added(b.curve, e)) / b.exciter_time,
        b.lowest_voltage, Inf)
    return nothing
end

"Exciter with a direct-current machine and a regulator with three parts."
struct DCExciterPID <: Diagram
    filter_time::Float64
    proportional_gain::Float64
    integral_gain::Float64
    derivative_gain::Float64
    derivative_time::Float64
    gain::Float64
    time::Float64
    lower::Float64
    upper::Float64
    exciter_constant::Float64
    self_excited::Bool
    exciter_time::Float64
    lowest_voltage::Float64
    saturation::String
    voltage_1::Float64
    factor_1::Float64
    voltage_2::Float64
    factor_2::Float64
    feedback_gain::Float64
    feedback_time::Float64
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start::Vector{Float64}
    curve::Saturation
    limiters::Limiters
    slope::Float64
    reference::Float64
    alone::Bool                        # an integral and nothing else
end
function settings(::Type{<:DCExciterPID})
    [filter_setting();
     perunit("proportional_gain", 20.0, "Proportional gain, K_P"; NONNEGATIVE...);
     number("integral_gain", 10.0, "Integral gain, K_I"; unit = "1/s", NONNEGATIVE...);
     seconds("derivative_gain", 2.0, "Derivative gain, K_D"; NONNEGATIVE...);
     seconds("derivative_time", 0.05, "Lag of the derivative, T_D"; POSITIVE...);
     amplifier_settings(1.0, 0.05, -5.0, 5.0); exciter_settings(0.8);
     saturation_settings(3.0, 0.1, 4.0, 0.3); feedback_settings(0.0, 1.0);
     under_setting(); over_setting(); start_voltages()]
end
function about(::Type{<:DCExciterPID})
    About("Exciter with DC machine and PID regulator"; group = "Exciters",
        help = "A direct-current machine with a newer digital regulator that is fed from the terminals: an exciter of type DC4B, after the diagram in its source. The edition of 2016 adds a rectifier with a source of its own, which is not included.",
        source = "Diagram of type DC4B in $LECTURES",
        symbol = "exciter")
end
function make(T::Type{<:DCExciterPID}, given...)
    p = named(T, given)
    ordered(T, p.lower, p.upper, "output of the regulator")
    p.proportional_gain + p.integral_gain > 0 ||
        refuse(T, "it needs a proportional or an integral gain above zero.")
    curve = Saturation(T, p.saturation, p.voltage_1, p.factor_1, p.voltage_2, p.factor_2)
    e, v = p.start_field_voltage, p.start_terminal_voltage
    e >= p.lowest_voltage || refuse(T, "it cannot start below its lowest field voltage.")
    slope = fieldslope(p, curve)
    r = slope * e + added(curve, e)
    reachable(T, r, v * p.lower, v * p.upper, "the output of the regulator")
    sum = r / (p.gain * v)
    error = p.integral_gain > 0 ? 0.0 : sum / p.proportional_gain
    # measurement, integral and its place, derivative, regulator and its place, feedback,
    # field voltage and its place
    start = [v, p.integral_gain > 0 ? sum : 0.0, 0.0, error, r, 0.0, e, e, 0.0]
    return T(given..., start, curve, Limiters(p.underexcitation, p.overexcitation, 3),
        slope, v + error, p.proportional_gain == p.derivative_gain == 0)
end
inports(b::DCExciterPID) = [regulator_inputs(); limiter_ports(b.limiters)]
outports(::DCExciterPID) = field_voltage()
feedthrough(b::DCExciterPID) = fill(false, length(inports(b)))
condition_count(::DCExciterPID) = 7
function outputs!(y, b::DCExciterPID, x, z, u, t)
    y[1][] = limited(x, 8, b.lowest_voltage, Inf)
    return nothing
end
function walk(w, b::DCExciterPID, x, u)
    v = u[1][]
    e = limited(x, 8, b.lowest_voltage, Inf)
    lag!(w, x, 1, b.filter_time, v)
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) -
            lag(x, 1, b.filter_time, v) - washout(x, 7, b.feedback_gain, b.feedback_time, e)
    lag!(w, x, 7, b.feedback_time, e)
    low, high = b.lower / b.gain, b.upper / b.gain
    sum = b.proportional_gain * error + integral(x, 2, low, high, b.alone) +
          washout(x, 4, b.derivative_gain, b.derivative_time, error)
    integral!(w, 1, x, 2, b.integral_gain * error, sum, low, high, b.alone)
    lag!(w, x, 4, b.derivative_time, error)
    a = gates!(w, 4, b.limiters, u, cut!(w, 2, sum, low, high))
    supply = max(v, 0.0)
    r = limited(x, 5, supply * b.lower, supply * b.upper)
    limit!(
        w, 6, x, 5, (b.gain * supply * a - r) / b.time, supply * b.lower, supply * b.upper)
    limit!(w, 7, x, 8, (r - b.slope * e - added(b.curve, e)) / b.exciter_time,
        b.lowest_voltage, Inf)
    return nothing
end

# ---------------------------------------------------------------- alternator and rectifier

"Exciter with an alternator and diodes."
struct ACExciter <: Diagram
    filter_time::Float64
    lead_time::Float64
    lag_time::Float64
    gain::Float64
    time::Float64
    lower::Float64
    upper::Float64
    exciter_constant::Float64
    exciter_time::Float64
    commutation::Float64
    demagnetisation::Float64
    saturation::String
    voltage_1::Float64
    factor_1::Float64
    voltage_2::Float64
    factor_2::Float64
    feedback_gain::Float64
    feedback_time::Float64
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start::Vector{Float64}
    curve::Saturation
    reference::Float64
end
function settings(::Type{<:ACExciter})
    [filter_setting(); leadlag_settings(); amplifier_settings(200.0, 0.02, -10.0, 10.0);
     perunit("exciter_constant", 1.0, "Resistance of the field circuit, K_E");
     seconds("exciter_time", 1.0, "Time of the exciter, T_E"; POSITIVE...);
     perunit("commutation", 0.2,
         "Voltage the rectifier loses with the field current, K_C"; NONNEGATIVE...);
     perunit("demagnetisation", 0.4,
         "How strongly the field current weakens the alternator, K_D"; NONNEGATIVE...);
     saturation_settings(4.0, 0.1, 5.0, 0.3); feedback_settings(0.03, 1.0);
     start_voltages(); start_current()]
end
function about(::Type{<:ACExciter})
    About("Exciter with alternator and diodes"; group = "Exciters",
        help = "An alternator feeds the field through diodes, often without brushes. Its field current is the damping feedback. An exciter of type AC1 in its form of 1981, after the descriptions in its sources, without the limit of the exciter field current of later editions.",
        source = "$IEEE1981, type AC1, as shown in $LECTURES. Equations also in the documentation of the open programs PowerSimulationsDynamics.jl and GridKit",
        symbol = "exciter")
end
function make(T::Type{<:ACExciter}, given...)
    p = named(T, given)
    proper(T, p.lead_time, p.lag_time)
    ordered(T, p.lower, p.upper, "output of the regulator")
    curve = Saturation(T, p.saturation, p.voltage_1, p.factor_1, p.voltage_2, p.factor_2)
    e = unrectified(p.start_field_voltage, p.commutation * p.start_field_current)
    r = p.exciter_constant * e + added(curve, e) + p.demagnetisation * p.start_field_current
    reachable(T, r, p.lower, p.upper, "the output of the regulator")
    v = p.start_terminal_voltage
    # measurement, lead-lag, regulator and its place, feedback, exciter voltage and its place
    start = [v, r / p.gain, r, 0.0, r, e, 0.0]
    return T(given..., start, curve, v + r / p.gain)
end
inports(::ACExciter) = [regulator_inputs(); field_current()]
outports(::ACExciter) = field_voltage()
feedthrough(::ACExciter) = [false, false, false, true]
condition_count(::ACExciter) = 4
function outputs!(y, b::ACExciter, x, z, u, t)
    y[1][] = rectified(limited(x, 6, 0.0, Inf), b.commutation * u[4][])
    return nothing
end
function walk(w, b::ACExciter, x, u)
    v, i, e = u[1][], u[4][], limited(x, 6, 0.0, Inf)
    needed = b.exciter_constant * e + added(b.curve, e) + b.demagnetisation * i
    rectified!(w, 1, e, b.commutation * i)
    lag!(w, x, 1, b.filter_time, v)
    error = b.reference + u[2][] + u[3][] - lag(x, 1, b.filter_time, v) -
            washout(x, 5, b.feedback_gain, b.feedback_time, needed)
    lag!(w, x, 2, b.lag_time, error)
    lag!(w, x, 5, b.feedback_time, needed)
    r = limited(x, 3, b.lower, b.upper)
    a = leadlag(x, 2, b.lead_time, b.lag_time, error)
    limit!(w, 3, x, 3, (b.gain * a - r) / b.time, b.lower, b.upper)
    limit!(w, 4, x, 6, (r - needed) / b.exciter_time, 0.0, Inf)
    return nothing
end

# ---------------------------------------------------------------- thyristors at the terminals

"Exciter with a thyristor bridge fed from the terminals."
struct StaticExciter <: Diagram
    filter_time::Float64
    lowest_error::Float64
    highest_error::Float64
    lead_time::Float64
    lag_time::Float64
    gain::Float64
    time::Float64
    lower::Float64
    upper::Float64
    commutation::Float64
    feedback_gain::Float64
    feedback_time::Float64
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start::Vector{Float64}
    reference::Float64
end
function settings(::Type{<:StaticExciter})
    [filter_setting();
     perunit("lowest_error", -0.2, "Lowest voltage error that counts");
     perunit("highest_error", 0.2, "Highest voltage error that counts");
     leadlag_settings();
     perunit("gain", 200.0, "Gain of the regulator, K_A"; POSITIVE...);
     seconds("time", 0.01, "Lag of the amplifier, T_A. It may be zero"; NONNEGATIVE...);
     perunit("lower", -5.0, "Lowest field voltage at the rated terminal voltage");
     perunit("upper", 6.0, "Highest field voltage at the rated terminal voltage");
     perunit("commutation", 0.05,
         "Voltage the bridge loses with the field current, K_C"; NONNEGATIVE...);
     feedback_settings(0.0, 1.0); start_voltages(); start_current()]
end
function about(::Type{<:StaticExciter})
    About("Static exciter"; group = "Exciters",
        help = "A thyristor bridge feeds the field from the terminals, so its highest voltage falls with theirs. An exciter of type ST1 in its form of 1981, after the descriptions in its sources, without the inputs and the field current limiter of later editions.",
        source = "$IEEE1981, type ST1, as shown in $LECTURES. Equations also in the documentation of the open program PowerSimulationsDynamics.jl",
        symbol = "exciter")
end
function make(T::Type{<:StaticExciter}, given...)
    p = named(T, given)
    proper(T, p.lead_time, p.lag_time)
    ordered(T, p.lower, p.upper, "field voltage")
    p.time > 0 || p.feedback_gain == 0 ||
        refuse(T, "with the damping feedback, the amplifier needs a lag above zero.")
    e, v, drop = p.start_field_voltage, p.start_terminal_voltage,
    p.commutation * p.start_field_current
    reachable(T, e, v * p.lower - drop, v * p.upper - drop, "the field voltage")
    reachable(T, e / p.gain, p.lowest_error, p.highest_error, "the voltage error")
    # measurement, lead-lag, amplifier, feedback
    return T(given..., [v, e / p.gain, e, e], v + e / p.gain)
end
inports(::StaticExciter) = [regulator_inputs(); field_current()]
outports(::StaticExciter) = field_voltage()
feedthrough(b::StaticExciter) = [true, b.time == 0, b.time == 0, true]
condition_count(::StaticExciter) = 4
function error!(w, b::StaticExciter, x, u)
    error = b.reference + u[2][] + u[3][] - lag(x, 1, b.filter_time, u[1][]) -
            washout(x, 4, b.feedback_gain, b.feedback_time, x[3])
    return cut!(w, 1, error, b.lowest_error, b.highest_error)
end
function outputs!(y, b::StaticExciter, x, z, u, t)
    a = x[3]
    if b.time == 0
        error = error!(Look(), b, x, u)
        a = b.gain * leadlag(x, 2, b.lead_time, b.lag_time, error)
    end
    v, drop = max(u[1][], 0.0), b.commutation * u[4][]
    y[1][] = clamp(a, v * b.lower - drop, v * b.upper - drop)
    return nothing
end
function walk(w, b::StaticExciter, x, u)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = error!(w, b, x, u)
    lag!(w, x, 2, b.lag_time, error)
    a = b.gain * leadlag(x, 2, b.lead_time, b.lag_time, error)
    lag!(w, x, 3, b.time, a)
    lag!(w, x, 4, b.feedback_time, x[3])
    v, drop = max(u[1][], 0.0), b.commutation * u[4][]
    cut!(w, 3, b.time > 0 ? x[3] : a, v * b.lower - drop, v * b.upper - drop)
    return nothing
end

"Exciter with a controlled rectifier behind a source made of voltage and current."
struct SourceControlledExciter <: Diagram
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
    inner_feedback::Float64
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
    reference::Float64
    alone::Bool
    inner_alone::Bool
    current_at::Int                    # first of the two inputs for the current, 0 without
end
function settings(::Type{<:SourceControlledExciter})
    [filter_setting();
     perunit("proportional_gain", 4.0, "Proportional gain of the voltage regulator, K_PR";
         NONNEGATIVE...);
     number("integral_gain", 4.0, "Integral gain of the voltage regulator, K_IR";
         unit = "1/s", NONNEGATIVE...);
     perunit("lower", -1.0, "Lowest output of the voltage regulator");
     perunit("upper", 1.0, "Highest output of the voltage regulator");
     seconds("time", 0.02, "Lag of the voltage regulator, T_A"; POSITIVE...);
     perunit("inner_proportional_gain", 1.0,
         "Proportional gain of the inner regulator, K_PM"; NONNEGATIVE...);
     number("inner_integral_gain", 0.0, "Integral gain of the inner regulator, K_IM";
         unit = "1/s", NONNEGATIVE...);
     perunit("inner_lower", -1.0, "Lowest output of the inner regulator");
     perunit("inner_upper", 1.0, "Highest output of the inner regulator");
     perunit("inner_feedback", 0.0,
         "Part of the field voltage that the inner regulator reads, K_G"; NONNEGATIVE...);
     perunit("voltage_gain", 6.0, "Source voltage from the terminal voltage, K_P";
         NONNEGATIVE...);
     number("voltage_angle", 0.0, "Angle of this part"; unit = "deg", smallest = -180.0,
         largest = 180.0);
     perunit("current_gain", 0.0, "Source voltage from the stator current, K_I";
         NONNEGATIVE...);
     perunit("source_reactance", 0.0, "Reactance of the source, X_L"; NONNEGATIVE...);
     perunit("commutation", 0.1,
         "Voltage the bridge loses with the field current, K_C"; NONNEGATIVE...);
     perunit("highest_supply", 8.0, "Highest voltage behind the source"; POSITIVE...);
     Setting("underexcitation", :choice, "none"; options = ["none", "sum"],
         help = "Input for an underexcitation limiter, added to the voltage error");
     Setting("overexcitation", :choice, "none"; options = ["none", "gate"],
         help = "Input for an overexcitation limiter, which takes over from the inner regulator where it is lower");
     start_voltages(); start_current();
     perunit("start_active_current", 0.8, "Active stator current at the start");
     perunit("start_reactive_current", 0.3, "Reactive stator current at the start")]
end
function about(::Type{<:SourceControlledExciter})
    About("Static exciter with two regulators"; group = "Exciters",
        help = "A controlled rectifier behind a source made of terminal voltage and stator current. An inner regulator can hold the field voltage. An exciter of type ST4B, after the descriptions in its sources.",
        source = "Type ST4B as shown in $LECTURES. Equations also in the documentation of the open program GridKit",
        symbol = "exciter")
end
"The voltage behind the rectifier: its size without load, less what the field current costs."
function supply!(w, k, b, v, active, reactive, field)
    # terminal voltage along the real axis, the current lags for a machine that gives reactive power
    p = b.voltage_gain * cis(deg2rad(b.voltage_angle))
    source = abs(p * v +
                 im * (b.current_gain + p * b.source_reactance) *
                 complex(active, -reactive))
    voltage = rectified!(w, k, source, b.commutation * field)
    bend!(w, k + 2, voltage > b.highest_supply)
    return min(voltage, b.highest_supply)
end
function make(T::Type{<:SourceControlledExciter}, given...)
    p = named(T, given)
    ordered(T, p.lower, p.upper, "voltage regulator")
    ordered(T, p.inner_lower, p.inner_upper, "inner regulator")
    p.proportional_gain + p.integral_gain > 0 ||
        refuse(T, "the voltage regulator needs a gain above zero.")
    p.inner_proportional_gain + p.inner_integral_gain > 0 ||
        refuse(T, "the inner regulator needs a gain above zero.")
    e, v = p.start_field_voltage, p.start_terminal_voltage
    supply = supply!(Look(), 1, p, v, p.start_active_current, p.start_reactive_current,
        p.start_field_current)
    supply > 0 || refuse(T, "at the start there is no voltage behind the rectifier.")
    m = e / supply
    reachable(T, m, p.inner_lower, p.inner_upper, "the output of the inner regulator")
    inner = p.inner_integral_gain > 0
    a = p.inner_feedback * e + (inner ? 0.0 : m / p.inner_proportional_gain)
    reachable(T, a, p.lower, p.upper, "the output of the voltage regulator")
    outer = p.integral_gain > 0
    error = outer ? 0.0 : a / p.proportional_gain
    limiters = Limiters(p.underexcitation, p.overexcitation, 4)
    current = p.current_gain > 0 || p.source_reactance > 0
    # measurement, integral and its place, lag, inner integral and its place
    start = [v, outer ? a : 0.0, 0.0, a, inner ? m : 0.0, 0.0]
    return T(given..., start, limiters, v + error, p.proportional_gain == 0,
        p.inner_proportional_gain == 0,
        current ? max(4, limiters.under, limiters.over) + 1 : 0)
end
function inports(b::SourceControlledExciter)
    ports = [regulator_inputs(); field_current(); limiter_ports(b.limiters)]
    b.current_at > 0 && push!(ports,
        Port("active_current"; unit = "pu",
            help = "Part of the stator current in phase with the voltage, given by the machine"),
        Port("reactive_current"; unit = "pu",
            help = "Part of the stator current that lags by a quarter period, given by the machine"))
    return ports
end
outports(::SourceControlledExciter) = field_voltage()
function feedthrough(b::SourceControlledExciter)
    return [i in (1, 4) || i == b.limiters.over || b.current_at > 0 && i >= b.current_at
            for i in eachindex(inports(b))]
end
condition_count(::SourceControlledExciter) = 10
"""
Supply, limited and unlimited output of the inner regulator, and the voltage it reads. Its output
acts back on its input at once, so the sum is solved for the output.
"""
function inner!(w, b::SourceControlledExciter, x, u)
    k = b.current_at
    active, reactive = k > 0 ? (u[k][], u[k + 1][]) : (0.0, 0.0)
    supply = supply!(w, 1, b, u[1][], active, reactive, u[4][])
    q, low, high = b.inner_proportional_gain, b.inner_lower, b.inner_upper
    m = integral(x, 5, low, high, b.inner_alone)
    ceiling = b.limiters.over_gate ? u[b.limiters.over][] : Inf
    loop = b.inner_feedback * supply
    sum = (q * x[4] + m) / (1 + q * loop)
    sum > ceiling && (sum = q * (x[4] - loop * ceiling) + m)
    out = cut!(w, 4, sum, low, high)
    bend!(w, 6, out > ceiling)
    e = supply * min(out, ceiling)
    return e, q * (x[4] - b.inner_feedback * e) + m
end
function outputs!(y, b::SourceControlledExciter, x, z, u, t)
    y[1][] = inner!(Look(), b, x, u)[1]
    return nothing
end
function walk(w, b::SourceControlledExciter, x, u)
    e, sum = inner!(w, b, x, u)
    integral!(w, 7, x, 5, b.inner_integral_gain * (x[4] - b.inner_feedback * e), sum,
        b.inner_lower, b.inner_upper, b.inner_alone)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) -
            lag(x, 1, b.filter_time, u[1][])
    sum = b.proportional_gain * error + integral(x, 2, b.lower, b.upper, b.alone)
    integral!(w, 8, x, 2, b.integral_gain * error, sum, b.lower, b.upper, b.alone)
    lag!(w, x, 4, b.time, cut!(w, 9, sum, b.lower, b.upper))
    return nothing
end
