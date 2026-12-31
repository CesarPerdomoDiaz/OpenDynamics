# More exciters with an alternator and diodes. On their sources see exciters.jl, on the
# alternator pieces.jl.

const GATED = [PLACES[1:2]; "output gate"]

"Exciter whose regulator lives on its own field voltage."
struct ACExciterSelfFed <: Diagram
    filter_time::Float64
    proportional_gain::Float64
    integral_gain::Float64
    derivative_gain::Float64
    derivative_time::Float64
    regulator_lower::Float64
    regulator_upper::Float64
    lead_time::Float64
    lag_time::Float64
    gain::Float64
    time::Float64
    lower::Float64
    upper::Float64
    own_supply::Float64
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
    bend_voltage::Float64
    gain_beyond::Float64
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start::Vector{Float64}
    machine::Alternator
    limiters::Limiters
    reference::Float64
end
function settings(::Type{<:ACExciterSelfFed})
    [filter_setting(); pid_settings(1.0, 0.0, 0.0, 0.1); regulator_limits(-5.0, 5.0);
     leadlag_settings(); amplifier_settings(40.0, 0.02, -1.0, 1.0);
     perunit("own_supply", 4.0,
         "Voltage of the regulator's supply, as a multiple of the field voltage, K_R";
         POSITIVE...);
     alternator_settings(); feedback_settings(0.1, 1.0);
     perunit("bend_voltage", 2.5, "Field voltage at which the gain of the feedback changes, E_FDN");
     perunit("gain_beyond", 0.05, "Gain of the feedback above this voltage, K_N"; NONNEGATIVE...);
     limiter_settings(GATED); start_voltages(); start_current()]
end
function about(::Type{<:ACExciterSelfFed})
    About("Exciter with alternator that feeds its regulator"; group = "Exciters",
        help = "An alternator with diodes. The regulator takes its power from the field voltage itself, so the drive of the exciter is a product of both. An exciter of type AC3C, after the description in its source.",
        source = "$STEPSS, after one description only", symbol = "exciter")
end
"Field voltage, seen by the feedback: with one gain up to a voltage and with another above it."
function bent_gain(b::ACExciterSelfFed, voltage)
    return b.feedback_gain * min(voltage, b.bend_voltage) +
           b.gain_beyond * max(voltage - b.bend_voltage, 0.0)
end
function make(T::Type{<:ACExciterSelfFed}, given...)
    p = named(T, given)
    proper(T, p.lead_time, p.lag_time)
    ordered(T, p.regulator_lower, p.regulator_upper, "voltage regulator")
    ordered(T, p.lower, p.upper, "output of the amplifier")
    working(T, p.proportional_gain, p.integral_gain, "voltage regulator")
    p.start_field_voltage > 0 ||
        refuse(T, "it feeds itself, so it cannot start without a field voltage.")
    machine = Alternator(T, p, true)
    e, drive = alternator_at_start(T, machine, p)
    r = drive / (p.own_supply * p.start_field_voltage)
    reachable(T, r, p.lower, p.upper, "the output of the amplifier")
    a = r / p.gain
    reachable(
        T, a, p.regulator_lower, p.regulator_upper, "the output of the voltage regulator")
    error, sum = atrest(p.proportional_gain, p.integral_gain, a)
    v, fed = p.start_terminal_voltage, p.start_field_voltage
    fed = p.feedback_gain * min(fed, p.bend_voltage) +
          p.gain_beyond * max(fed - p.bend_voltage, 0.0)
    # measurement, integral and its place, derivative, lead-lag, amplifier and its place,
    # feedback, exciter voltage and its place
    return T(given..., [v, sum, 0.0, error, a, r, 0.0, fed, e, 0.0], machine,
        Limiters(p.underexcitation, p.overexcitation, 4), v + error)
end
function inports(b::ACExciterSelfFed)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters)]
end
outports(::ACExciterSelfFed) = field_voltage()
feedthrough(b::ACExciterSelfFed) = [i == 4 for i in eachindex(inports(b))]
marks(::ACExciterSelfFed) = 10
function outputs!(y, b::ACExciterSelfFed, x, z, u, t)
    y[1][] = output!(Look(), 1, b.machine, voltage(b.machine, x, 9, u[4][]), u[4][])
    return nothing
end
function walk(w, b::ACExciterSelfFed, x, u)
    i = u[4][]
    e = voltage(b.machine, x, 9, i)
    out = output!(w, 1, b.machine, e, i)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) -
            lag(x, 1, b.filter_time, u[1][])
    a = regulate!(w, 3, b, x, 2, error, b.regulator_lower, b.regulator_upper)
    lag!(w, x, 5, b.lag_time, a)
    a = gates!(w, 6, b.limiters, u, leadlag(x, 5, b.lead_time, b.lag_time, a), OUTPUT)
    bend!(w, 8, out > b.bend_voltage)
    fed = bent_gain(b, out)
    a -= washout(x, 8, 1.0, b.feedback_time, fed)
    lag!(w, x, 8, b.feedback_time, fed)
    r = limited(x, 6, b.lower, b.upper)
    limit!(w, 9, x, 6, (b.gain * a - r) / b.time, b.lower, b.upper)
    return excite!(w, 10, b.machine, x, 9, e, i, r * b.own_supply * out)
end

"Exciter with an alternator and thyristors instead of diodes."
struct ACExciterControlled <: Diagram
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
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start::Vector{Float64}
    limiters::Limiters
    reference::Float64
end
function settings(::Type{<:ACExciterControlled})
    [filter_setting(); perunit("lowest_error", -0.2, "Lowest voltage error that counts");
     perunit("highest_error", 0.2, "Highest voltage error that counts"); leadlag_settings();
     perunit("gain", 200.0, "Gain of the regulator, K_A"; POSITIVE...);
     seconds("time", 0.02, "Lag of the rectifier, T_A"; POSITIVE...);
     perunit("lower", -5.0, "Lowest field voltage");
     perunit("upper", 6.0, "Highest field voltage without field current");
     perunit("commutation", 0.05,
         "Voltage the rectifier loses with the field current, K_C"; NONNEGATIVE...);
     limiter_settings(); start_voltages(); start_current()]
end
function about(::Type{<:ACExciterControlled})
    About("Exciter with alternator and thyristors"; group = "Exciters",
        help = "An alternator with a constant voltage feeds the field through a controlled rectifier. Its ceiling does not depend on the terminals. An exciter of type AC4C, after the description in its source.",
        source = "$STEPSS, after one description only", symbol = "exciter")
end
function make(T::Type{<:ACExciterControlled}, given...)
    p = named(T, given)
    proper(T, p.lead_time, p.lag_time)
    ordered(T, p.lower, p.upper, "field voltage")
    ordered(T, p.lowest_error, p.highest_error, "voltage error")
    e, v = p.start_field_voltage, p.start_terminal_voltage
    reachable(
        T, e, p.lower, p.upper - p.commutation * p.start_field_current, "the field voltage")
    reachable(T, e / p.gain, p.lowest_error, p.highest_error, "the voltage error")
    # measurement, lead-lag, rectifier and its place
    return T(given..., [v, e / p.gain, e, 0.0],
        Limiters(p.underexcitation, p.overexcitation, 4), v + e / p.gain)
end
function inports(b::ACExciterControlled)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters)]
end
outports(::ACExciterControlled) = field_voltage()
feedthrough(b::ACExciterControlled) = [i == 4 for i in eachindex(inports(b))]
marks(::ACExciterControlled) = 5
top(b::ACExciterControlled, u) = max(b.lower, b.upper - b.commutation * u[4][])
function outputs!(y, b::ACExciterControlled, x, z, u, t)
    y[1][] = limited(x, 3, b.lower, top(b, u))
    return nothing
end
function walk(w, b::ACExciterControlled, x, u)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) -
            lag(x, 1, b.filter_time, u[1][])
    error = cut!(w, 1, error, b.lowest_error, b.highest_error)
    lag!(w, x, 2, b.lag_time, error)
    a = gates!(w, 3, b.limiters, u, leadlag(x, 2, b.lead_time, b.lag_time, error), GATE)
    high = top(b, u)
    return limit!(
        w, 5, x, 3, (b.gain * a - limited(x, 3, b.lower, high)) / b.time, b.lower, high)
end

"Exciter whose regulator is fed from the terminals, with a limiter of the exciter's field current."
struct ACExciterTerminalFed <: Diagram
    filter_time::Float64
    gain::Float64
    lead_time::Float64
    time::Float64
    second_lead_time::Float64
    second_lag_time::Float64
    lower::Float64
    upper::Float64
    lowest_drive::Float64
    highest_drive::Float64
    limiter_reference::Float64
    limiter_gain::Float64
    limiter_lead_time::Float64
    limiter_lag_time::Float64
    limiter_highest::Float64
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
    underexcitation::String
    overexcitation::String
    start_field_voltage::Float64
    start_terminal_voltage::Float64
    start_field_current::Float64
    start::Vector{Float64}
    machine::Alternator
    limiters::Limiters
    reference::Float64
end
function settings(::Type{<:ACExciterTerminalFed})
    [filter_setting(); perunit("gain", 400.0, "Gain of the regulator, K_A"; POSITIVE...);
     seconds("lead_time", 0.1, "Lead of the first stage, T_K"; NONNEGATIVE...);
     seconds("time", 0.05, "Lag of the first stage, T_A"; POSITIVE...);
     seconds("second_lead_time", 2.0, "Lead of the second stage, T_C"; NONNEGATIVE...);
     seconds("second_lag_time", 8.0, "Lag of the second stage, T_B"; NONNEGATIVE...);
     perunit("lower", -60.0, "Lowest output of the second stage");
     perunit("upper", 60.0, "Highest output of the second stage");
     perunit("lowest_drive", -30.0, "Lowest field voltage of the exciter at the rated terminal voltage");
     perunit("highest_drive", 40.0, "Highest field voltage of the exciter at the rated terminal voltage");
     perunit("limiter_reference", 15.0, "Field current of the exciter above which its limiter works, V_FELIM");
     perunit("limiter_gain", 50.0, "Gain of this limiter, K_H"; NONNEGATIVE...);
     seconds("limiter_lead_time", 0.02, "Lead of this limiter, T_J"; NONNEGATIVE...);
     seconds("limiter_lag_time", 0.1, "Lag of this limiter, T_H"; POSITIVE...);
     perunit("limiter_highest", 60.0, "Most that this limiter takes away"; NONNEGATIVE...);
     alternator_settings(); limiter_settings(GATED); start_voltages(); start_current()]
end
function about(::Type{<:ACExciterTerminalFed})
    About(
        "Exciter with alternator and regulator fed from the terminals"; group = "Exciters",
        help = "An alternator with diodes. The electronic regulator lives on the terminal voltage, so its limits fall with it, and a limiter of the exciter's field current takes away from its output. An exciter of type AC6C, after the description in its source.",
        source = "$STEPSS, after one description only", symbol = "exciter")
end
function make(T::Type{<:ACExciterTerminalFed}, given...)
    p = named(T, given)
    proper(T, p.second_lead_time, p.second_lag_time)
    ordered(T, p.lower, p.upper, "output of the second stage")
    ordered(T, p.lowest_drive, p.highest_drive, "field voltage of the exciter")
    machine, v = Alternator(T, p, true), p.start_terminal_voltage
    e, drive = alternator_at_start(T, machine, p)
    reachable(T, drive, v * p.lowest_drive, v * p.highest_drive,
        "the field voltage of the exciter")
    over = drive - p.limiter_reference
    a = drive + clamp(p.limiter_gain * over, 0.0, p.limiter_highest)
    reachable(T, a, p.lower, p.upper, "the output of the second stage")
    # measurement, both stages, limiter, exciter voltage and its place
    return T(given..., [v, a / p.gain, a, over, e, 0.0], machine,
        Limiters(p.underexcitation, p.overexcitation, 4), v + a / p.gain)
end
function inports(b::ACExciterTerminalFed)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters)]
end
outports(::ACExciterTerminalFed) = field_voltage()
feedthrough(b::ACExciterTerminalFed) = [i == 4 for i in eachindex(inports(b))]
marks(::ACExciterTerminalFed) = 11
function outputs!(y, b::ACExciterTerminalFed, x, z, u, t)
    y[1][] = output!(Look(), 1, b.machine, voltage(b.machine, x, 5, u[4][]), u[4][])
    return nothing
end
function walk(w, b::ACExciterTerminalFed, x, u)
    i = u[4][]
    e = voltage(b.machine, x, 5, i)
    output!(w, 1, b.machine, e, i)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) -
            lag(x, 1, b.filter_time, u[1][])
    lag!(w, x, 2, b.time, error)
    a = b.gain * leadlag(x, 2, b.lead_time, b.time, error)
    lag!(w, x, 3, b.second_lag_time, a)
    a = cut!(
        w, 3, leadlag(x, 3, b.second_lead_time, b.second_lag_time, a), b.lower, b.upper)
    a = gates!(w, 5, b.limiters, u, a, OUTPUT)
    over = field(b.machine, e, i) - b.limiter_reference
    lag!(w, x, 4, b.limiter_lag_time, over)
    over = leadlag(x, 4, b.limiter_lead_time, b.limiter_lag_time, over)
    a -= cut!(w, 7, b.limiter_gain * over, 0.0, b.limiter_highest)
    v = max(u[1][], 0.0)
    return excite!(w, 11, b.machine, x, 5, e, i,
        cut!(w, 9, a, v * b.lowest_drive, v * b.highest_drive))
end

"Exciter with a regulator of the exciter's field current and a thyristor bridge or a chopper."
struct ACExciterPowerStage <: Diagram
    filter_time::Float64
    proportional_gain::Float64
    integral_gain::Float64
    derivative_gain::Float64
    derivative_time::Float64
    regulator_lower::Float64
    regulator_upper::Float64
    current_feedback::Float64
    current_time::Float64
    inner_proportional_gain::Float64
    inner_integral_gain::Float64
    inner_lower::Float64
    inner_upper::Float64
    gain::Float64
    time::Float64
    lower::Float64
    upper::Float64
    power_stage::String
    on_above::Float64
    reversed_below::Float64
    transition::Float64
    freewheel_gain::Float64
    freewheel_lowest::Float64
    freewheel_highest::Float64
    source::String
    voltage_gain::Float64
    voltage_angle::Float64
    current_gain::Float64
    source_reactance::Float64
    source_commutation::Float64
    highest_supply::Float64
    second_gain::Float64
    second_commutation::Float64
    second_highest::Float64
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
    chopper::Bool
end
function second_source_settings()
    [
        perunit("second_gain", 0.0,
            "Voltage of a second source for the stator current, which is added"; NONNEGATIVE...),
        perunit("second_commutation", 0.0, "Voltage its rectifier loses with its current"; NONNEGATIVE...),
        perunit("second_highest", 1.0, "Highest voltage of the second source"; NONNEGATIVE...)]
end
function settings(::Type{<:ACExciterPowerStage})
    [filter_setting(); pid_settings(10.0, 10.0, 0.0, 0.05); regulator_limits(0.0, 5.0);
     perunit("current_feedback", 0.2,
         "Part of the exciter's field current that the inner regulator reads, K_F";
         NONNEGATIVE...);
     seconds("current_time", 0.01, "Lag of this measurement, T_F"; NONNEGATIVE...);
     inner_settings(5.0, 0.0, -1.0, 1.0); amplifier_settings(20.0, 0.005, -20.0, 20.0);
     Setting("power_stage", :choice, "thyristors"; options = ["thyristors", "chopper"],
         help = "Thyristors give the voltage of the amplifier. A chopper gives it, nothing, or the voltage of its freewheeling path reversed");
     perunit("on_above", 0.0, "Chopper: output of the inner regulator from which it gives voltage, V_LIM1");
     perunit("reversed_below", -0.1, "Chopper: output below which its voltage is reversed, V_LIM2");
     perunit("transition",
         0.01,
         "Chopper: range below each level over which its voltage goes to the next one. The source describes a jump, which could repeat without end";
         POSITIVE...);
     perunit("freewheel_gain", 0.4,
         "Chopper: reversed voltage as a part of the exciter's field current, K_FW";
         NONNEGATIVE...);
     perunit("freewheel_lowest", 0.0, "Chopper: lowest reversed voltage");
     perunit("freewheel_highest", 10.0, "Chopper: highest reversed voltage");
     source_settings(1.0; highest = 2.0); second_source_settings(); alternator_settings();
     limiter_settings(); start_voltages(); start_current(); start_stator()]
end
function about(::Type{<:ACExciterPowerStage})
    About("Exciter with alternator and power stage"; group = "Exciters",
        help = "An alternator with diodes. A voltage regulator gives the reference for a regulator of the exciter's field current, which drives a thyristor bridge or a chopper. A second source may add voltage from the stator current. An exciter of type AC9C, after the description in its source; only the narrow transitions of the chopper are an addition.",
        source = "$STEPSS, after one description only", symbol = "exciter")
end
function make(T::Type{<:ACExciterPowerStage}, given...)
    p = named(T, given)
    ordered(T, p.regulator_lower, p.regulator_upper, "voltage regulator")
    ordered(T, p.inner_lower, p.inner_upper, "inner regulator")
    ordered(T, p.lower, p.upper, "output of the amplifier")
    ordered(T, p.reversed_below, p.on_above - p.transition, "levels of the chopper")
    ordered(T, p.freewheel_lowest, p.freewheel_highest, "reversed voltage of the chopper")
    working(T, p.proportional_gain, p.integral_gain, "voltage regulator")
    working(T, p.inner_proportional_gain, p.inner_integral_gain, "inner regulator")
    machine, limiters = Alternator(T, p, true),
    Limiters(p.underexcitation, p.overexcitation, 4)
    supply = Source(p, p.source_commutation, max(4, limiters.under, limiters.over);
        more = p.second_gain > 0)
    e, drive = alternator_at_start(T, machine, p)
    second = second_supply!(Look(), 1, p,
        complex(p.start_active_current, p.start_reactive_current), drive)
    r = (drive - second) / supply_at_start(T, supply, p, drive)
    reachable(T, r, p.lower, p.upper, "the output of the amplifier")
    m, chopper = r / p.gain, p.power_stage == "chopper"
    reachable(T, m, p.inner_lower, p.inner_upper, "the output of the inner regulator")
    chopper && m < p.on_above &&
        refuse(T, "at the start the chopper would give no voltage.", "Lower the level \"on_above\".")
    gap, inner_ = atrest(p.inner_proportional_gain, p.inner_integral_gain, m)
    a = gap + p.current_feedback * drive
    reachable(
        T, a, p.regulator_lower, p.regulator_upper, "the output of the voltage regulator")
    error, sum = atrest(p.proportional_gain, p.integral_gain, a)
    v = p.start_terminal_voltage
    # measurement, integral and its place, derivative, field current, inner integral and its
    # place, amplifier and its place, exciter voltage and its place
    return T(given...,
        [v, sum, 0.0, error, p.current_feedback * drive, inner_, 0.0, r, 0.0, e, 0.0],
        machine, limiters, supply, v + error, chopper)
end
function inports(b::ACExciterPowerStage)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters); source_ports(b.supply)]
end
outports(::ACExciterPowerStage) = field_voltage()
feedthrough(b::ACExciterPowerStage) = [i == 4 for i in eachindex(inports(b))]
marks(::ACExciterPowerStage) = 24
function outputs!(y, b::ACExciterPowerStage, x, z, u, t)
    y[1][] = output!(Look(), 1, b.machine, voltage(b.machine, x, 10, u[4][]), u[4][])
    return nothing
end
function walk(w, b::ACExciterPowerStage, x, u)
    i = u[4][]
    e = voltage(b.machine, x, 10, i)
    needed = field(b.machine, e, i)
    output!(w, 1, b.machine, e, i)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] + u[3][] + added(b.limiters, u) -
            lag(x, 1, b.filter_time, u[1][])
    a = regulate!(w, 3, b, x, 2, error, b.regulator_lower, b.regulator_upper)
    lag!(w, x, 5, b.current_time, b.current_feedback * needed)
    a = gates!(w, 6, b.limiters, u,
        a - lag(x, 5, b.current_time, b.current_feedback * needed), GATE)
    a = regulate!(w, 8, x, 6, b.inner_proportional_gain, b.inner_integral_gain, a,
        b.inner_lower, b.inner_upper)
    r = limited(x, 8, b.lower, b.upper)
    limit!(w, 11, x, 8, (b.gain * a - r) / b.time, b.lower, b.upper)
    current = stator(b.supply, u)
    given_ = r * supply!(w, 12, b.supply, u[1][], current, needed)
    second = second_supply!(w, 15, b, current, needed)
    reversed = cut!(
        w, 18, b.freewheel_gain * needed, b.freewheel_lowest, b.freewheel_highest)
    on = cut!(w, 20, (a - b.on_above) / b.transition + 1, 0.0, 1.0)
    back = cut!(w, 22, (b.reversed_below - a) / b.transition, 0.0, 1.0)
    b.chopper && (given_ = on * given_ - back * reversed)
    return excite!(w, 24, b.machine, x, 10, e, i, given_ + second)
end

const LIMITER_PLACES = THREE_PLACES
"Where the stabiliser enters an exciter with a path for each limiter."
function path_setting()
    Setting("stabiliser_place", :choice, "error";
        options = ["error", "own path while a limiter acts", "own path"],
        help = "The stabiliser is added to the voltage error, or has a regulator of its own whose output is added, always or only while a limiter has taken over at the first gates")
end
"What the stabiliser adds to the error, and what enters its own path. `acts`: a limiter has taken over."
function divided_signal(b, u, acts)
    b.place == 1 && return u[3][], zero(u[3][])
    (b.place == 3 || acts) && return zero(u[3][]), u[3][]
    return u[3][], zero(u[3][])
end
"""
Measurement in state 1, reference and gates. It returns what enters all paths without the
stabiliser, and which path is in charge: 1 the voltage regulator, 2 and 3 the limiter of
underexcitation and overexcitation.
"""
function contest!(w, k, b, x, u)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] + added(b.limiters, u) - lag(x, 1, b.filter_time, u[1][])
    above = higher!(w, k, b.limiters, u, error, GATE)
    below = lower!(w, k + 1, b.limiters, u, above, GATE)
    return below, below < above ? 3 : above > error ? 2 : 1
end

"Exciter with a regulator of its own for each limiter and for the stabiliser."
struct ACExciterPaths <: Diagram
    filter_time::Float64
    gain::Float64
    integral_time::Float64
    under_gain::Float64
    under_integral_time::Float64
    over_gain::Float64
    over_integral_time::Float64
    derivative_gain::Float64
    derivative_time::Float64
    regulator_lower::Float64
    regulator_upper::Float64
    stabiliser_lower::Float64
    stabiliser_upper::Float64
    lower::Float64
    upper::Float64
    source::String
    voltage_gain::Float64
    voltage_angle::Float64
    current_gain::Float64
    source_reactance::Float64
    source_commutation::Float64
    highest_supply::Float64
    second_gain::Float64
    second_constant::Float64
    second_commutation::Float64
    second_highest::Float64
    second_below::Float64
    second_range::Float64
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
    place::Int
end
function path_limits()
    [perunit("stabiliser_lower", -3.0, "Lowest output of the stabiliser's own path"),
        perunit("stabiliser_upper", 3.0, "Highest output of the stabiliser's own path")]
end
function settings(::Type{<:ACExciterPaths})
    [filter_setting();
     perunit("gain", 20.0, "Gain of the voltage regulator, K_PA"; POSITIVE...);
     seconds("integral_time", 2.0, "Integral time of the voltage regulator, T_IA"; POSITIVE...);
     perunit("under_gain", 20.0, "Gain of the regulator for underexcitation, K_PU"; POSITIVE...);
     seconds("under_integral_time", 2.0, "Integral time of this regulator, T_IU"; POSITIVE...);
     perunit("over_gain", 20.0, "Gain of the regulator for overexcitation, K_PO"; POSITIVE...);
     seconds("over_integral_time", 2.0, "Integral time of this regulator, T_IO"; POSITIVE...);
     number("derivative_gain",
         4.0,
         "How much more fast changes count in the first two regulators and in the stabiliser's path, K_B";
         NONNEGATIVE...);
     seconds("derivative_time", 0.5, "Time of this part, T_B"; POSITIVE...);
     regulator_limits(-10.0, 10.0); path_limits();
     perunit("lower", 0.0, "Lowest sum of regulator and stabiliser");
     perunit("upper", 10.0, "Highest sum of regulator and stabiliser");
     source_settings(1.0; highest = 2.0); second_source_settings()[1:1];
     perunit("second_constant", 0.0, "Constant part of the second source, K_BOOST"; NONNEGATIVE...);
     second_source_settings()[2:3];
     perunit("second_below", 0.0,
         "Terminal voltage below which the second source is added, V_BOOST. Zero leaves it out");
     perunit("second_range",
         0.01,
         "Range below this voltage over which the second source comes in. The source describes a switch, which could work without end";
         POSITIVE...);
     alternator_settings(); path_setting(); limiter_settings(LIMITER_PLACES);
     start_voltages();
     start_current(); start_stator()]
end
function about(::Type{<:ACExciterPaths})
    About("Exciter with alternator and three regulators"; group = "Exciters",
        help = "An alternator with diodes. Voltage regulator, limiters and stabiliser each have a regulator of their own, and the one in charge drives the exciter. A second source can help while the terminal voltage is low. An exciter of type AC11C, after the description in its source; only the narrow range in which the second source comes in is an addition.",
        source = "$STEPSS, after one description only", symbol = "exciter")
end
"Voltage of the source that helps while the terminal voltage is low. Conditions `k` to `k + 4`."
function boost!(w, k, b, terminal, current, load)
    v = rectified!(w, k, b.second_gain * abs(current) + b.second_constant,
        b.second_commutation * load)
    bend!(w, k + 2, v > b.second_highest)
    return min(v, b.second_highest) *
           cut!(w, k + 3, (b.second_below - terminal) / b.second_range, 0.0, 1.0)
end
function make(T::Type{<:ACExciterPaths}, given...)
    p = named(T, given)
    ordered(T, p.regulator_lower, p.regulator_upper, "regulators")
    ordered(T, p.stabiliser_lower, p.stabiliser_upper, "path of the stabiliser")
    ordered(T, p.lower, p.upper, "sum of regulator and stabiliser")
    reachable(T, 0.0, p.stabiliser_lower, p.stabiliser_upper, "the path of the stabiliser")
    machine, limiters = Alternator(T, p, true),
    Limiters(p.underexcitation, p.overexcitation, 4)
    supply = Source(p, p.source_commutation, max(4, limiters.under, limiters.over);
        more = p.second_gain > 0)
    e, drive = alternator_at_start(T, machine, p)
    v = p.start_terminal_voltage
    second = boost!(
        Look(), 1, p, v, complex(p.start_active_current, p.start_reactive_current), drive)
    a = (drive - second) / supply_at_start(T, supply, p, drive)
    reachable(T, a, max(p.lower, p.regulator_lower), min(p.upper, p.regulator_upper),
        "the output of the voltage regulator")
    # measurement; lead-lag, integral and its place for voltage and underexcitation; integral and
    # its place for overexcitation; lead-lag, integral and its place for the stabiliser; exciter
    # voltage and its place
    return T(
        given..., [v, 0.0, a, 0.0, 0.0, a, 0.0, a, 0.0, 0.0, 0.0, 0.0, e, 0.0], machine,
        limiters, supply, v, findfirst(==(p.stabiliser_place), path_setting().options))
end
function inports(b::ACExciterPaths)
    [regulator_inputs(); field_current(); limiter_ports(b.limiters); source_ports(b.supply)]
end
outports(::ACExciterPaths) = field_voltage()
feedthrough(b::ACExciterPaths) = [i == 4 for i in eachindex(inports(b))]
marks(::ACExciterPaths) = 29
function outputs!(y, b::ACExciterPaths, x, z, u, t)
    y[1][] = output!(Look(), 1, b.machine, voltage(b.machine, x, 13, u[4][]), u[4][])
    return nothing
end
"""
A regulator with all three parts in the form K (1 + 1 / (s T)) (1 + s K_B T_B / (K_B + s T_B)). Its
last factor is a lead of T_B (1 + 1 / K_B) and a lag of T_B / K_B.
"""
function threefold!(w, k, b::ACExciterPaths, x, i, gain, time, input, low, high)
    if b.derivative_gain > 0
        lag_ = b.derivative_time / b.derivative_gain
        lag!(w, x, i, lag_, input)
        input = leadlag(x, i, b.derivative_time + lag_, lag_, input)
    else
        drive!(w, i, 0.0)
    end
    return regulate!(w, k, x, i + 1, gain, gain / time, input, low, high)
end
function walk(w, b::ACExciterPaths, x, u)
    i = u[4][]
    e = voltage(b.machine, x, 13, i)
    needed = field(b.machine, e, i)
    output!(w, 1, b.machine, e, i)
    error, charge = contest!(w, 3, b, x, u)
    toerror, own = divided_signal(b, u, charge > 1)
    error += toerror
    low, high = b.regulator_lower, b.regulator_upper
    paths = (threefold!(w, 5, b, x, 2, b.gain, b.integral_time, error, low, high),
        threefold!(w, 8, b, x, 5, b.under_gain, b.under_integral_time, error, low, high),
        regulate!(
            w, 11, x, 8, b.over_gain, b.over_gain / b.over_integral_time, error, low, high))
    a = gates!(w, 14, b.limiters, u, paths[charge], OUTPUT)
    a += threefold!(w, 16, b, x, 10, b.gain, b.integral_time, own, b.stabiliser_lower,
        b.stabiliser_upper)
    a = cut!(w, 19, a, b.lower, b.upper)
    current = stator(b.supply, u)
    drive = a * supply!(w, 21, b.supply, u[1][], current, needed) +
            boost!(w, 24, b, u[1][], current, needed)
    return excite!(w, 29, b.machine, x, 13, e, i, drive)
end
