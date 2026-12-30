# Governors with their turbines. The power that keeps the operating point is a setting, and the
# input "load_reference" is what is added to it. Speed is its difference from the rated one.

const IEEE1973 = "IEEE Committee Report, Dynamic Models for Steam and Hydro Turbines in Power System Studies, IEEE Transactions PAS-92, 1973"

function governor_inputs()
    [
        Port("speed"; unit = "pu", help = "Speed less the rated speed"),
        Port("load_reference"; unit = "pu", help = "Added to the reference of the operating point")]
end
function power_out()
    Port("power"; unit = "pu", help = "Mechanical power given to the shaft")
end
function start_power()
    perunit("start_power", 0.8, "Mechanical power at the start"; NONNEGATIVE...)
end

"Droop, one valve and a turbine with one lead and lag."
struct SteamGovernor <: Diagram
    droop::Float64
    valve_time::Float64
    lower::Float64
    upper::Float64
    lead_time::Float64
    lag_time::Float64
    damping::Float64
    start_power::Float64
    start::Vector{Float64}
end
function settings(::Type{<:SteamGovernor})
    [
        perunit(
            "droop", 0.05, "Change of speed that moves the valve through its whole way";
            POSITIVE...),
        seconds("valve_time", 0.4, "Lag of the valve and the steam behind it"; POSITIVE...),
        perunit("lower", 0.0, "Lowest position of the valve"),
        perunit("upper", 1.0, "Highest position of the valve"),
        seconds("lead_time", 2.0,
            "Lead of the turbine: share of the high pressure times the reheater time";
            NONNEGATIVE...),
        seconds("lag_time", 7.0, "Time of the reheater"; NONNEGATIVE...),
        perunit("damping", 0.0, "Power the turbine loses with speed"; NONNEGATIVE...),
        start_power()]
end
function about(::Type{<:SteamGovernor})
    About("Governor with droop"; group = "Governors",
        help = "The simplest governor: the valve follows the speed with a droop, and a steam turbine with a reheater follows the valve. A governor of type TGOV1, after the descriptions in its sources.",
        source = "Documentation of the open programs PowerSimulationsDynamics.jl and GridKit; P. Kundur, Power System Stability and Control, chapter 9",
        symbol = "governor")
end
function make(T::Type{<:SteamGovernor}, given...)
    p = named(T, given)
    proper(T, p.lead_time, p.lag_time)
    ordered(T, p.lower, p.upper, "valve")
    reachable(T, p.start_power, p.lower, p.upper, "the valve")
    return T(given..., [p.start_power, 0.0, p.start_power])
end
inports(::SteamGovernor) = governor_inputs()
outports(::SteamGovernor) = [power_out()]
feedthrough(b::SteamGovernor) = [b.damping > 0, false]
condition_count(::SteamGovernor) = 1
function outputs!(y, b::SteamGovernor, x, z, u, t)
    valve = limited(x, 1, b.lower, b.upper)
    y[1][] = leadlag(x, 3, b.lead_time, b.lag_time, valve)
    b.damping > 0 && (y[1][] -= b.damping * u[1][])
    return nothing
end
function walk(w, b::SteamGovernor, x, u)
    valve = limited(x, 1, b.lower, b.upper)
    wanted = b.start_power + u[2][] - u[1][] / b.droop
    limit!(w, 1, x, 1, (wanted - valve) / b.valve_time, b.lower, b.upper)
    lag!(w, x, 3, b.lag_time, valve)
    return nothing
end

"Governor and steam turbine with up to four stages on one or two shafts."
struct SteamTurbineGovernor <: Diagram
    gain::Float64
    lead_time::Float64
    lag_time::Float64
    deadband::Float64
    deadband_form::String
    servo_time::Float64
    opening_rate::Float64
    closing_rate::Float64
    lower::Float64
    upper::Float64
    valve_curve::Matrix{Float64}
    stage_times::Vector{Float64}
    first_shaft::Vector{Float64}
    second_shaft::Vector{Float64}
    start_power::Float64
    start::Vector{Float64}
    offset::Bool
end
function settings(::Type{<:SteamTurbineGovernor})
    [
        perunit(
            "gain", 20.0, "Change of the valve for a change of speed, one over the droop";
            NONNEGATIVE...),
        seconds("lead_time", 0.0, "Lead of the speed relay"; NONNEGATIVE...),
        seconds("lag_time", 0.0, "Lag of the speed relay"; NONNEGATIVE...),
        perunit("deadband", 0.0, "Change of speed that is ignored, to each side"; NONNEGATIVE...),
        Setting("deadband_form", :choice, "step"; options = ["step", "offset"],
            help = "Outside the dead band, the whole change of speed counts, or only what lies beyond its edge"),
        seconds("servo_time", 0.2, "Time of the servo motor"; POSITIVE...),
        number(
            "opening_rate", 0.2, "Fastest opening of the valve"; unit = "1/s", POSITIVE...),
        number(
            "closing_rate", 0.3, "Fastest closing of the valve"; unit = "1/s", POSITIVE...),
        perunit("lower", 0.0, "Lowest position of the valve"),
        perunit("upper", 1.0, "Highest position of the valve"),
        Setting("valve_curve", :table, [0.0 0.0; 1.0 1.0];
            help = "Steam flow for the position of the valve: one row for each point, with position and flow, both rising"),
        Setting("stage_times", :numbers, [0.3, 7.0, 0.5, 0.0]; unit = "s",
            help = "Lags of the steam: inlet, reheater, crossover, second reheater. Zero leaves one out",
            NONNEGATIVE...),
        Setting("first_shaft", :numbers, [0.3, 0.3, 0.4, 0.0];
            help = "Share of the power behind each lag, on the first shaft", NONNEGATIVE...),
        Setting("second_shaft", :numbers, [0.0, 0.0, 0.0, 0.0];
            help = "Share of the power behind each lag, on the second shaft", NONNEGATIVE...),
        perunit("start_power", 0.8, "Mechanical power of both shafts at the start";
            NONNEGATIVE...)]
end
function about(::Type{<:SteamTurbineGovernor})
    About("Governor and steam turbine"; group = "Governors",
        help = "A valve with limits on its speed and its way, and a steam turbine of up to four stages on one or two shafts. A governor of type IEEEG1, after the descriptions in its sources. The dead band at the valve, a loose gear, is not included.",
        source = "$IEEE1973, and the documentation of the open program GridKit",
        symbol = "governor")
end
function make(T::Type{<:SteamTurbineGovernor}, given...)
    p = named(T, given)
    proper(T, p.lead_time, p.lag_time)
    ordered(T, p.lower, p.upper, "valve")
    all(q -> length(q) == 4, (p.stage_times, p.first_shaft, p.second_shaft)) ||
        refuse(T, "the times and the shares of the stages are lists of four numbers.")
    share = sum(p.first_shaft) + sum(p.second_shaft)
    share > 0 || refuse(T, "at least one stage needs a share of the power.")
    c = p.valve_curve
    size(c, 2) == 2 && size(c, 1) >= 2 && all(>(0), diff(c; dims = 1)) ||
        refuse(T, "the curve of the valve needs two columns and at least two rows that rise.")
    flow = p.start_power / share
    reachable(T, flow, c[1, 2], c[end, 2], "the steam flow")
    k = clamp(searchsortedlast(view(c, :, 2), flow), 1, size(c, 1) - 1)
    valve = c[k, 1] +
            (flow - c[k, 2]) * (c[k + 1, 1] - c[k, 1]) / (c[k + 1, 2] - c[k, 2])
    reachable(T, valve, p.lower, p.upper, "the valve")
    # relay, valve and its place, four stages
    return T(given..., [0.0, valve, 0.0, flow, flow, flow, flow], p.deadband_form ==
                                                                  "offset")
end
inports(::SteamTurbineGovernor) = governor_inputs()
function outports(::SteamTurbineGovernor)
    [Port("first_power"; unit = "pu", help = "Mechanical power given to the first shaft"),
        Port("second_power"; unit = "pu", help = "Mechanical power given to the second shaft")]
end
feedthrough(::SteamTurbineGovernor) = [false, false]
condition_count(b::SteamTurbineGovernor) = 5 + size(b.valve_curve, 1)
"The curve through the points, level beyond its ends."
function steam!(w, k, c, valve)
    n = size(c, 1)
    j = 1
    for i in 1:n
        bend!(w, k + i - 1, valve > c[i, 1])
        i < n && valve > c[i, 1] && (j = i)
    end
    part = clamp((valve - c[j, 1]) / (c[j + 1, 1] - c[j, 1]), 0.0, 1.0)
    return c[j, 2] + part * (c[j + 1, 2] - c[j, 2])
end
function outputs!(y, b::SteamTurbineGovernor, x, z, u, t)
    flow = steam!(Look(), 1, b.valve_curve, limited(x, 2, b.lower, b.upper))
    first = second = 0.0
    for i in 1:4
        flow = lag(x, 3 + i, b.stage_times[i], flow)
        first += b.first_shaft[i] * flow
        second += b.second_shaft[i] * flow
    end
    y[1][], y[2][] = first, second
    return nothing
end
function walk(w, b::SteamTurbineGovernor, x, u)
    counted = deadband!(w, 1, u[1][], b.deadband, b.offset)
    lag!(w, x, 1, b.lag_time, b.gain * counted)
    relay = leadlag(x, 1, b.lead_time, b.lag_time, b.gain * counted)
    valve = limited(x, 2, b.lower, b.upper)
    wanted = b.start[2] + u[2][] - relay
    rate = cut!(w, 3, (wanted - valve) / b.servo_time, -b.closing_rate, b.opening_rate)
    limit!(w, 5, x, 2, rate, b.lower, b.upper)
    flow = steam!(w, 6, b.valve_curve, valve)
    for i in 1:4
        lag!(w, x, 3 + i, b.stage_times[i], flow)
        flow = lag(x, 3 + i, b.stage_times[i], flow)
    end
    return nothing
end

"Governor and water turbine for small changes."
struct HydroGovernor <: Diagram
    droop::Float64
    transient_droop::Float64
    reset_time::Float64
    pilot_time::Float64
    servo_time::Float64
    opening_rate::Float64
    closing_rate::Float64
    lower::Float64
    upper::Float64
    water_time::Float64
    flow_head::Float64
    flow_gate::Float64
    torque_head::Float64
    torque_gate::Float64
    start_power::Float64
    start::Vector{Float64}
end
function settings(::Type{<:HydroGovernor})
    [
        perunit("droop", 0.05, "Lasting droop, from the gate back to the speed"; NONNEGATIVE...),
        perunit("transient_droop", 0.4, "Additional droop for fast changes"; NONNEGATIVE...),
        seconds("reset_time", 5.0, "Time after which the additional droop has faded"; POSITIVE...),
        seconds("pilot_time", 0.05, "Lag of the pilot valve"; POSITIVE...),
        seconds("servo_time", 0.2, "Time of the servo motor of the gate"; POSITIVE...),
        number(
            "opening_rate", 0.15, "Fastest opening of the gate"; unit = "1/s", POSITIVE...),
        number(
            "closing_rate", 0.15, "Fastest closing of the gate"; unit = "1/s", POSITIVE...),
        perunit("lower", 0.0, "Lowest position of the gate"),
        perunit("upper", 1.0, "Highest position of the gate"),
        seconds(
            "water_time", 1.0, "Time the head needs to bring the water to its rated speed";
            POSITIVE...),
        perunit("flow_head", 0.5, "Change of flow for a change of head, a11"; POSITIVE...),
        perunit("flow_gate", 1.0, "Change of flow for a change of gate, a13"; NONNEGATIVE...),
        perunit("torque_head", 1.5, "Change of torque for a change of head, a21"; NONNEGATIVE...),
        perunit("torque_gate", 1.0, "Change of torque for a change of gate, a23"; POSITIVE...),
        start_power()]
end
function about(::Type{<:HydroGovernor})
    About("Governor and water turbine"; group = "Governors",
        help = "A gate with limits on its speed and its way, an additional droop for fast changes, and a water turbine for small changes. When the gate opens, the power falls at first, because the water has to gain speed. A governor of type IEEEG3, after the descriptions in its sources. The load reference is a position of the gate.",
        source = "$IEEE1973, as shown in T. J. Overbye, open lectures of ECEN 667, Texas A&M University, 2021, lecture 13; P. Kundur, Power System Stability and Control, chapter 9",
        symbol = "governor")
end
function make(T::Type{<:HydroGovernor}, given...)
    p = named(T, given)
    ordered(T, p.lower, p.upper, "gate")
    gate = p.start_power / p.torque_gate
    reachable(T, gate, p.lower, p.upper, "the gate")
    # speed of the gate and its place, gate and its place, additional droop, water
    return T(given..., [0.0, 0.0, gate, 0.0, gate, gate])
end
inports(::HydroGovernor) = governor_inputs()
outports(::HydroGovernor) = [power_out()]
feedthrough(::HydroGovernor) = [false, false]
condition_count(::HydroGovernor) = 2
function outputs!(y, b::HydroGovernor, x, z, u, t)
    lead = b.flow_head - b.flow_gate * b.torque_head / b.torque_gate
    y[1][] = b.torque_gate *
             leadlag(x, 6, lead, b.flow_head, limited(x, 3, b.lower, b.upper))
    return nothing
end
function walk(w, b::HydroGovernor, x, u)
    speed = limited(x, 1, -b.closing_rate, b.opening_rate)
    gate = limited(x, 3, b.lower, b.upper)
    error = b.droop * (b.start[3] + u[2][] - gate) - u[1][] -
            washout(x, 5, b.transient_droop * b.reset_time, b.reset_time, gate)
    limit!(w, 1, x, 1, (error / b.servo_time - speed) / b.pilot_time,
        -b.closing_rate, b.opening_rate)
    limit!(w, 2, x, 3, speed, b.lower, b.upper)
    lag!(w, x, 5, b.reset_time, gate)
    lag!(w, x, 6, b.flow_head * b.water_time, gate)
    return nothing
end

"Slow controller of the load, which moves the reference of a governor."
struct LoadController <: Diagram
    transducer_time::Float64
    frequency_bias::Float64
    deadband::Float64
    highest_error::Float64
    proportional_gain::Float64
    integral_gain::Float64
    limit::Float64
    start_power::Float64
    start::Vector{Float64}
end
function settings(::Type{<:LoadController})
    [seconds("transducer_time", 1.0, "Lag of the measured power"; NONNEGATIVE...),
        perunit("frequency_bias", 10.0,
            "Power that a change of speed is worth, so that the controller does not work against the governor";
            NONNEGATIVE...),
        perunit("deadband", 0.0, "Error that is ignored, to each side"; NONNEGATIVE...),
        perunit("highest_error", 0.1, "Highest error that counts, to each side"; NONNEGATIVE...),
        perunit("proportional_gain", 0.0, "Proportional gain, K_P"; NONNEGATIVE...),
        number("integral_gain", 0.02, "Integral gain, K_I"; unit = "1/s", NONNEGATIVE...),
        perunit("limit", 0.2, "Largest change of the reference, up or down"; NONNEGATIVE...),
        perunit("start_power", 0.8, "Electrical power at the start")]
end
function about(::Type{<:LoadController})
    About("Load controller"; group = "Governors",
        help = "Brings the electrical power back to its set value within minutes. It moves the load reference of a governor. A controller of type LCFB1, after the description in its source.",
        source = "$STEPSS, after one description only", symbol = "governor")
end
function make(T::Type{<:LoadController}, given...)
    p = named(T, given)
    p.deadband <= p.highest_error ||
        refuse(T, "with this dead band no error would ever count.")
    return T(given..., [p.start_power, 0.0, 0.0])
end
function inports(::LoadController)
    [Port("power"; unit = "pu", help = "Electrical power of the machine"),
        Port("speed"; unit = "pu", help = "Speed less the rated speed"),
        Port("load_setting"; unit = "pu", help = "Added to the power of the operating point")]
end
function outports(::LoadController)
    [Port("load_reference"; unit = "pu", help = "Goes to the governor")]
end
function feedthrough(b::LoadController)
    now = b.proportional_gain > 0
    return [now && b.transducer_time == 0, now, now]
end
condition_count(::LoadController) = 7
function error!(w, b::LoadController, x, u)
    error = b.start_power + u[3][] - lag(x, 1, b.transducer_time, u[1][]) -
            b.frequency_bias * u[2][]
    error = deadband!(w, 1, error, b.deadband, true)
    return cut!(w, 3, error, -b.highest_error, b.highest_error)
end
"The integral has a limit of its own, and so has the output."
function result(w, b::LoadController, x, u)
    a = limited(x, 2, -b.limit, b.limit)
    b.proportional_gain > 0 && (a += b.proportional_gain * error!(Look(), b, x, u))
    return cut!(w, 5, a, -b.limit, b.limit)
end
function outputs!(y, b::LoadController, x, z, u, t)
    y[1][] = result(Look(), b, x, u)
    return nothing
end
function walk(w, b::LoadController, x, u)
    lag!(w, x, 1, b.transducer_time, u[1][])
    result(w, b, x, u)
    return limit!(w, 7, x, 2, b.integral_gain * error!(w, b, x, u), -b.limit, b.limit)
end
