# Exciters and their voltage regulators.
#
# The models are written after descriptions of the standard by others, which each block names. Nobody
# has compared them with the standard itself. The STEPSS documentation was read at its revision
# c5cb3af of 30 December 2026, the pages under src/content/docs and the figures under
# public/images. The voltage reference that keeps the operating point follows from the settings,
# so a block starts at rest; its input "reference" is what is added to it.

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
     limiter_settings(); start_voltages()]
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
marks(::DCExciter) = 4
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
    a = gates!(w, 1, b.limiters, u, leadlag(x, 2, b.lead_time, b.lag_time, error), GATE)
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
    form::String
    filter_time::Float64
    proportional_gain::Float64
    integral_gain::Float64
    derivative_gain::Float64
    derivative_time::Float64
    gain::Float64
    time::Float64
    lower::Float64
    upper::Float64
    source::String
    voltage_gain::Float64
    voltage_angle::Float64
    current_gain::Float64
    source_reactance::Float64
    source_commutation::Float64
    highest_supply::Float64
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
    start_active_current::Float64
    start_reactive_current::Float64
    start::Vector{Float64}
    curve::Saturation
    limiters::Limiters
    supply::Source
    slope::Float64
    reference::Float64
    old::Bool
end
function form_setting(old, what)
    Setting("form", :choice, "2016"; options = [old, "2016"],
        help = "The edition whose description is followed. $what")
end
function settings(::Type{<:DCExciterPID})
    [form_setting("2005",
         "In that of 2005 the terminal voltage feeds the regulator, and the settings of the source do not count");
     filter_setting(); pid_settings(20.0, 10.0, 2.0, 0.05);
     amplifier_settings(1.0, 0.05, -5.0, 5.0); source_settings(1.0; highest = 2.0);
     exciter_settings(0.8); saturation_settings(3.0, 0.1, 4.0, 0.3);
     feedback_settings(0.0, 1.0); limiter_settings(); start_voltages(); start_stator()]
end
function about(::Type{<:DCExciterPID})
    About("Exciter with DC machine and PID regulator"; group = "Exciters",
        help = "A direct-current machine with a newer digital regulator. In its form of 2016 it is an exciter of type DC4C: a rectifier with a source of its own stands between regulator and machine. In that of 2005 it is one of type DC4B.",
        source = "For the form of 2005 the diagram of type DC4B in $LECTURES; for that of 2016 $STEPSS, after one description only",
        symbol = "exciter")
end
function make(T::Type{<:DCExciterPID}, given...)
    p = named(T, given)
    ordered(T, p.lower, p.upper, "output of the regulator")
    working(T, p.proportional_gain, p.integral_gain, "regulator")
    curve = Saturation(T, p.saturation, p.voltage_1, p.factor_1, p.voltage_2, p.factor_2)
    e, v, old = p.start_field_voltage, p.start_terminal_voltage, p.form == "2005"
    e >= p.lowest_voltage || refuse(T, "it cannot start below its lowest field voltage.")
    slope = fieldslope(p, curve)
    needed = slope * e + added(curve, e)
    limiters = Limiters(p.underexcitation, p.overexcitation, 3)
    supply = Source(old ? merge(p, (; source = "independent")) : p, p.source_commutation,
        max(3, limiters.under, limiters.over))
    # the regulator gives all of the voltage, or a part of the supply
    r = old ? needed : needed / supply_at_start(T, supply, p, needed)
    scale = old ? v : 1.0
    reachable(T, r, scale * p.lower, scale * p.upper, "the output of the regulator")
    error, sum = atrest(p.proportional_gain, p.integral_gain, r / (p.gain * scale))
    # measurement, integral and its place, derivative, regulator and its place, feedback,
    # field voltage and its place
    start = [v, sum, 0.0, error, r, 0.0, e, e, 0.0]
    return T(given..., start, curve, limiters, supply, slope, v + error, old)
end
function inports(b::DCExciterPID)
    [regulator_inputs(); limiter_ports(b.limiters); source_ports(b.supply)]
end
outports(::DCExciterPID) = field_voltage()
feedthrough(b::DCExciterPID) = fill(false, length(inports(b)))
marks(::DCExciterPID) = 10
function outputs!(y, b::DCExciterPID, x, z, u, t)
    y[1][] = limited(x, 8, b.lowest_voltage, Inf)
    return nothing
end
function walk(w, b::DCExciterPID, x, u)
    v = u[1][]
    e = limited(x, 8, b.lowest_voltage, Inf)
    needed = b.slope * e + added(b.curve, e)
    lag!(w, x, 1, b.filter_time, v)
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) -
            lag(x, 1, b.filter_time, v) - washout(x, 7, b.feedback_gain, b.feedback_time, e)
    lag!(w, x, 7, b.feedback_time, e)
    a = regulate!(w, 1, b, x, 2, error, b.lower / b.gain, b.upper / b.gain)
    a = gates!(w, 4, b.limiters, u, a, GATE)
    supply = supply!(w, 8, b.supply, v, stator(b.supply, u), needed)
    scale = b.old ? max(v, 0.0) : 1.0
    r = limited(x, 5, scale * b.lower, scale * b.upper)
    limit!(w, 6, x, 5, (b.gain * scale * a - r) / b.time, scale * b.lower, scale * b.upper)
    drive = b.old ? r : r * supply
    limit!(w, 7, x, 8, (drive - needed) / b.exciter_time, b.lowest_voltage, Inf)
    return nothing
end

# ---------------------------------------------------------------- alternator and diodes

"Exciter with an alternator and diodes."
struct ACExciter <: Diagram
    form::String
    filter_time::Float64
    lead_time::Float64
    lag_time::Float64
    gain::Float64
    time::Float64
    lower::Float64
    upper::Float64
    second_gain::Float64
    current_feedback::Float64
    lowest_drive::Float64
    highest_drive::Float64
    exciter_constant::Float64
    exciter_time::Float64
    lowest_voltage::Float64
    highest_field_current::Float64
    commutation::Float64
    demagnetisation::Float64
    saturation::String
    voltage_1::Float64
    factor_1::Float64
    voltage_2::Float64
    factor_2::Float64
    feedback_from::String
    feedback_gain::Float64
    feedback_time::Float64
    feedback_lead_time::Float64
    feedback_lag_time::Float64
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start::Vector{Float64}
    machine::Alternator
    limiters::Limiters
    reference::Float64
    old::Bool
    own::Bool                          # the regulator's own output is fed back
end
function settings(::Type{<:ACExciter})
    [form_setting("1981",
         "In that of 1981 only the regulator is limited, and the voltage of the exciter does not fall below zero");
     filter_setting(); leadlag_settings(); amplifier_settings(200.0, 0.02, -10.0, 10.0);
     perunit("second_gain", 1.0, "Gain of a second stage, K_B"; POSITIVE...);
     perunit("current_feedback", 0.0,
         "Part of the exciter's field current that the second stage reads, K_H"; NONNEGATIVE...);
     perunit("lowest_drive", -8.0, "Lowest field voltage of the exciter");
     perunit("highest_drive", 8.0, "Highest field voltage of the exciter");
     alternator_settings();
     Setting("feedback_from", :choice, "field current";
         options = ["field current", "regulator"],
         help = "What the damping feedback reads: the field current of the exciter, or the output of the regulator");
     feedback_settings(0.03, 1.0);
     seconds("feedback_lead_time", 0.0, "Lead in this feedback, T_F3"; NONNEGATIVE...);
     seconds("feedback_lag_time", 0.0, "Second lag in this feedback, T_F2"; NONNEGATIVE...);
     limiter_settings([PLACES[1:2]; "output gate"]); start_voltages(); start_current()]
end
function about(::Type{<:ACExciter})
    About("Exciter with alternator and diodes"; group = "Exciters",
        help = "An alternator feeds the field through diodes, often without brushes. In its form of 2016 it is an exciter of type AC1C, which also limits voltage and current of the exciter's field. With a second stage that reads this current it is one of type AC2C, and with a feedback from the regulator one of type AC5C. In its form of 1981 it is one of type AC1.",
        source = "For the form of 1981 $IEEE1981, as shown in $LECTURES, and the documentation of the open programs PowerSimulationsDynamics.jl and GridKit; for what that of 2016 adds $STEPSS, after one description only",
        symbol = "exciter")
end
function make(T::Type{<:ACExciter}, given...)
    p, old = named(T, given), given[1] == "1981"
    proper(T, p.lead_time, p.lag_time)
    proper(T, p.feedback_lead_time, p.feedback_lag_time)
    ordered(T, p.lower, p.upper, "output of the regulator")
    ordered(T, p.lowest_drive, p.highest_drive, "field voltage of the exciter")
    machine = Alternator(T, p, !old)
    e, drive = alternator_at_start(T, machine, p)
    r = drive / p.second_gain + p.current_feedback * drive
    own = p.feedback_from == "regulator"
    reachable(T, r, p.lower, p.upper, "the output of the regulator")
    old ||
        reachable(
            T, drive, p.lowest_drive, p.highest_drive, "the field voltage of the exciter")
    v = p.start_terminal_voltage
    # measurement, lead-lag, regulator and its place, feedback, exciter voltage and its place,
    # second stage of the feedback
    start = [v, r / p.gain, r, 0.0, own ? r : drive, e, 0.0, 0.0]
    return T(given..., start, machine, Limiters(p.underexcitation, p.overexcitation, 4),
        v + r / p.gain, old, own)
end
inports(b::ACExciter) = [regulator_inputs(); field_current(); limiter_ports(b.limiters)]
outports(::ACExciter) = field_voltage()
feedthrough(b::ACExciter) = [i == 4 for i in eachindex(inports(b))]
marks(::ACExciter) = 8
function outputs!(y, b::ACExciter, x, z, u, t)
    y[1][] = output!(Look(), 1, b.machine, voltage(b.machine, x, 6, u[4][]), u[4][])
    return nothing
end
function walk(w, b::ACExciter, x, u)
    i = u[4][]
    e = voltage(b.machine, x, 6, i)
    needed = field(b.machine, e, i)
    output!(w, 1, b.machine, e, i)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) -
            lag(x, 1, b.filter_time, u[1][])
    r = limited(x, 3, b.lower, b.upper)
    fed = b.own ? r : needed
    back = washout(x, 5, b.feedback_gain, b.feedback_time, fed)
    lag!(w, x, 5, b.feedback_time, fed)
    lag!(w, x, 8, b.feedback_lag_time, back)
    error -= leadlag(x, 8, b.feedback_lead_time, b.feedback_lag_time, back)
    lag!(w, x, 2, b.lag_time, error)
    a = leadlag(x, 2, b.lead_time, b.lag_time, error)
    limit!(w, 3, x, 3, (b.gain * a - r) / b.time, b.lower, b.upper)
    second = b.second_gain * (r - b.current_feedback * needed)
    low, high = b.old ? (-Inf, Inf) : (b.lowest_drive, b.highest_drive)
    drive = cut!(w, 7, gates!(w, 5, b.limiters, u, second, OUTPUT), low, high)
    return excite!(w, 4, b.machine, x, 6, e, i, drive)
end

const THREE_PLACES = [PLACES[1:3]; "output gate"]

"Exciter with alternator and diodes, a regulator with three parts, and a source of its own."
struct ACExciterPID <: Diagram
    filter_time::Float64
    proportional_gain::Float64
    integral_gain::Float64
    derivative_gain::Float64
    derivative_time::Float64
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
    source_commutation::Float64
    highest_supply::Float64
    exciter_constant::Float64
    exciter_time::Float64
    lowest_voltage::Float64
    highest_field_current::Float64
    commutation::Float64
    demagnetisation::Float64
    saturation::String
    voltage_1::Float64
    factor_1::Float64
    voltage_2::Float64
    factor_2::Float64
    stabiliser_place::String
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start_active_current::Float64
    start_reactive_current::Float64
    start::Vector{Float64}
    machine::Alternator
    limiters::Limiters
    supply::Source
    reference::Float64
    late::Bool
end
function regulator_limits(low, high)
    [perunit("regulator_lower", low, "Lowest output of the voltage regulator"),
        perunit("regulator_upper", high, "Highest output of the voltage regulator")]
end
function settings(::Type{<:ACExciterPID})
    [filter_setting(); pid_settings(50.0, 10.0, 10.0, 0.05); regulator_limits(-10.0, 10.0);
     amplifier_settings(1.0, 0.02, -10.0, 10.0); source_settings(1.0; highest = 2.0);
     alternator_settings(); stabiliser_setting(); limiter_settings(THREE_PLACES);
     start_voltages(); start_current(); start_stator()]
end
function about(::Type{<:ACExciterPID})
    About("Exciter with alternator and PID regulator"; group = "Exciters",
        help = "An alternator with diodes. A digital regulator with three parts drives it through a rectifier with a source of its own. An exciter of type AC8C, after the description in its source; with a constant source it is close to the older AC8B.",
        source = "$STEPSS, after one description only", symbol = "exciter")
end
function make(T::Type{<:ACExciterPID}, given...)
    p = named(T, given)
    ordered(T, p.regulator_lower, p.regulator_upper, "voltage regulator")
    ordered(T, p.lower, p.upper, "output of the amplifier")
    working(T, p.proportional_gain, p.integral_gain, "voltage regulator")
    machine, limiters = Alternator(T, p, true),
    Limiters(p.underexcitation, p.overexcitation, 4)
    supply = Source(p, p.source_commutation, max(4, limiters.under, limiters.over))
    e, drive = alternator_at_start(T, machine, p)
    r = drive / supply_at_start(T, supply, p, drive)
    reachable(T, r, p.lower, p.upper, "the output of the amplifier")
    a = r / p.gain
    reachable(
        T, a, p.regulator_lower, p.regulator_upper, "the output of the voltage regulator")
    error, sum = atrest(p.proportional_gain, p.integral_gain, a)
    v = p.start_terminal_voltage
    # measurement, integral and its place, derivative, amplifier and its place, exciter voltage
    # and its place
    return T(given..., [v, sum, 0.0, error, r, 0.0, e, 0.0], machine, limiters, supply,
        v + error, p.stabiliser_place == "late")
end
function inports(b::ACExciterPID)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters); source_ports(b.supply)]
end
outports(::ACExciterPID) = field_voltage()
feedthrough(b::ACExciterPID) = [i == 4 for i in eachindex(inports(b))]
marks(::ACExciterPID) = 14
function outputs!(y, b::ACExciterPID, x, z, u, t)
    y[1][] = output!(Look(), 1, b.machine, voltage(b.machine, x, 7, u[4][]), u[4][])
    return nothing
end
function walk(w, b::ACExciterPID, x, u)
    i = u[4][]
    e = voltage(b.machine, x, 7, i)
    output!(w, 1, b.machine, e, i)
    error = front!(w, 3, b, x, u, 0.0)
    a = regulate!(w, 5, b, x, 2, error, b.regulator_lower, b.regulator_upper)
    a = gates!(w, 8, b.limiters, u, a, OUTPUT)
    r = limited(x, 5, b.lower, b.upper)
    limit!(w, 10, x, 5, (b.gain * a - r) / b.time, b.lower, b.upper)
    supply = supply!(w, 11, b.supply, u[1][], stator(b.supply, u), field(b.machine, e, i))
    return excite!(w, 14, b.machine, x, 7, e, i, r * supply)
end

"Exciter with alternator and diodes, and an inner regulator of the field current."
struct ACExciterFieldCurrent <: Diagram
    filter_time::Float64
    proportional_gain::Float64
    integral_gain::Float64
    derivative_gain::Float64
    derivative_time::Float64
    regulator_lower::Float64
    regulator_upper::Float64
    inner_proportional_gain::Float64
    inner_integral_gain::Float64
    inner_lower::Float64
    inner_upper::Float64
    voltage_feedback::Float64
    current_feedback::Float64
    supplied_by::String
    own_supply::Float64
    negative_share::Float64
    source::String
    voltage_gain::Float64
    voltage_angle::Float64
    current_gain::Float64
    source_reactance::Float64
    source_commutation::Float64
    highest_supply::Float64
    exciter_constant::Float64
    exciter_time::Float64
    lowest_voltage::Float64
    highest_field_current::Float64
    commutation::Float64
    demagnetisation::Float64
    saturation::String
    voltage_1::Float64
    factor_1::Float64
    voltage_2::Float64
    factor_2::Float64
    feedback_gain::Float64
    feedback_time::Float64
    stabiliser_place::String
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start_active_current::Float64
    start_reactive_current::Float64
    start::Vector{Float64}
    machine::Alternator
    limiters::Limiters
    supply::Source
    reference::Float64
    late::Bool
    own::Bool                          # the inner regulator lives on the field voltage
end
function inner_settings(gain, integral_gain, low, high)
    [
        perunit(
            "inner_proportional_gain", gain, "Proportional gain of the inner regulator";
            NONNEGATIVE...),
        number(
            "inner_integral_gain", integral_gain, "Integral gain of the inner regulator";
            unit = "1/s", NONNEGATIVE...),
        perunit("inner_lower", low, "Lowest output of the inner regulator"),
        perunit("inner_upper", high, "Highest output of the inner regulator")]
end
function settings(::Type{<:ACExciterFieldCurrent})
    [filter_setting(); pid_settings(20.0, 5.0, 0.0, 0.05); regulator_limits(-5.0, 5.0);
     inner_settings(20.0, 0.0, -20.0, 20.0);
     perunit("voltage_feedback", 0.0,
         "Part of the field voltage that the inner regulator reads, K_F1"; NONNEGATIVE...);
     perunit("current_feedback", 0.1,
         "Part of the exciter's field current that the inner regulator reads, K_F2"; NONNEGATIVE...);
     Setting("supplied_by", :choice, "source"; options = ["source", "field voltage"],
         help = "What the inner regulator's rectifier is fed from: the source, or the field voltage itself");
     perunit("own_supply", 1.0, "Part of the field voltage in the second case, K_R"; NONNEGATIVE...);
     perunit("negative_share", 0.0,
         "How far the drive of the exciter may be negative, as a part of its field current, K_L";
         NONNEGATIVE...);
     source_settings(1.0; highest = 2.0); alternator_settings();
     feedback_settings(0.0, 1.0);
     stabiliser_setting(); limiter_settings_apart(); start_voltages(); start_current();
     start_stator()]
end
function limiter_settings_apart()
    [under_setting(THREE_PLACES), over_setting([THREE_PLACES; "last gate"])]
end
function about(::Type{<:ACExciterFieldCurrent})
    About("Exciter with alternator and regulator of its field current"; group = "Exciters",
        help = "An alternator with diodes. The voltage regulator gives the reference for an inner regulator, which reads field current and field voltage. An exciter of type AC7C, after the description in its source.",
        source = "$STEPSS, after one description only", symbol = "exciter")
end
function make(T::Type{<:ACExciterFieldCurrent}, given...)
    p = named(T, given)
    own = p.supplied_by == "field voltage"
    ordered(T, p.regulator_lower, p.regulator_upper, "voltage regulator")
    ordered(T, p.inner_lower, p.inner_upper, "inner regulator")
    working(T, p.proportional_gain, p.integral_gain, "voltage regulator")
    working(T, p.inner_proportional_gain, p.inner_integral_gain, "inner regulator")
    machine, limiters = Alternator(T, p, true),
    Limiters(p.underexcitation, p.overexcitation, 4)
    supply = Source(p, p.source_commutation, max(4, limiters.under, limiters.over))
    e, drive = alternator_at_start(T, machine, p)
    power = own ? p.own_supply * p.start_field_voltage :
            supply_at_start(T, supply, p, drive)
    power > 0 || refuse(T, "at the start the inner regulator has no supply.")
    reachable(
        T, drive / power, p.inner_lower, p.inner_upper, "the output of the inner regulator")
    gap, inner = atrest(p.inner_proportional_gain, p.inner_integral_gain, drive / power)
    a = gap + p.voltage_feedback * p.start_field_voltage + p.current_feedback * drive
    reachable(
        T, a, p.regulator_lower, p.regulator_upper, "the output of the voltage regulator")
    error, sum = atrest(p.proportional_gain, p.integral_gain, a)
    v = p.start_terminal_voltage
    # measurement, integral and its place, derivative, inner integral and its place, feedback,
    # exciter voltage and its place
    return T(given..., [v, sum, 0.0, error, inner, 0.0, drive, e, 0.0], machine, limiters,
        supply, v + error, p.stabiliser_place == "late", own)
end
function inports(b::ACExciterFieldCurrent)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters); source_ports(b.supply)]
end
outports(::ACExciterFieldCurrent) = field_voltage()
feedthrough(b::ACExciterFieldCurrent) = [i == 4 for i in eachindex(inports(b))]
marks(::ACExciterFieldCurrent) = 18
function outputs!(y, b::ACExciterFieldCurrent, x, z, u, t)
    y[1][] = output!(Look(), 1, b.machine, voltage(b.machine, x, 8, u[4][]), u[4][])
    return nothing
end
function walk(w, b::ACExciterFieldCurrent, x, u)
    i = u[4][]
    e = voltage(b.machine, x, 8, i)
    needed, out = field(b.machine, e, i), output!(w, 1, b.machine, e, i)
    error = front!(w, 3, b, x, u, washout(x, 7, b.feedback_gain, b.feedback_time, needed))
    lag!(w, x, 7, b.feedback_time, needed)
    a = regulate!(w, 5, b, x, 2, error, b.regulator_lower, b.regulator_upper)
    a = gates!(w, 8, b.limiters, u, a, OUTPUT)
    a = regulate!(w, 10, x, 5, b.inner_proportional_gain, b.inner_integral_gain,
        a - b.voltage_feedback * out - b.current_feedback * needed, b.inner_lower, b.inner_upper)
    a = lower!(w, 13, b.limiters, u, a, LAST)
    supply = supply!(w, 14, b.supply, u[1][], stator(b.supply, u), needed)
    drive, least = a * (b.own ? b.own_supply * out : supply), -b.negative_share * needed
    bend!(w, 17, drive < least)
    return excite!(w, 18, b.machine, x, 8, e, i, max(drive, least))
end
