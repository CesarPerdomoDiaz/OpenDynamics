# Loads that take a given power or current.

"The current of a load that takes a given power or a given current."
struct LoadCurrent <: SignalBlock
    kind::String
    lowest_voltage::Float64
    response_time::Float64
end
function inports(b::LoadCurrent)
    unit, what = b.kind == "constant power" ? ("W", "Power") : ("A", "Current")
    return [Port("voltage"; unit = "V", help = "Voltage of the load"),
        Port("demand"; unit, help = "$what that the load should take. Below 0 it gives")]
end
function outports(::LoadCurrent)
    [Port("load_current"; unit = "A",
        help = "Current of the load, without that of the capacitor")]
end
follows(b::LoadCurrent) = b.response_time > 0
feedthrough(b::LoadCurrent) = fill(!follows(b), 2)
initial_continuous(b::LoadCurrent) = zeros(follows(b) ? 1 : 0)
function asked(b::LoadCurrent, v, demand)
    low = b.lowest_voltage
    b.kind == "constant power" && return abs(v) >= low ? demand / v : demand * v / low^2
    return abs(v) >= low ? (v < 0 ? -demand : demand) : demand * v / low
end
taken(b, x, u) = follows(b) ? x[1] : asked(b, u[1][], u[2][])
function outputs!(y, b::LoadCurrent, x, z, u, t)
    y[1][] = taken(b, x, u)
    return nothing
end
function derivatives!(dx, b::LoadCurrent, x, z, u, t)
    follows(b) && (dx[1] = (asked(b, u[1][], u[2][]) - x[1]) / b.response_time)
    return nothing
end
# The solver stops at the corner of the curve.
condition_count(::LoadCurrent) = 1
function conditions!(on, b::LoadCurrent, x, z, u, t)
    on[1] = abs(u[1][]) >= b.lowest_voltage
    return nothing
end
function balance(b::LoadCurrent, x, z, u, t)
    power = u[1][] * taken(b, x, u)
    return (; supplied = power, lost = power, stored = zero(power))
end

"""
A load that takes a given power or a given current as long as its voltage is high enough.
"""
struct ControlledLoad <: Enclosed
    capacitance::Float64
    start_voltage::Float64
    inside::LoadCurrent
end
function settings(::Type{<:ControlledLoad})
    [
        Setting("kind", :choice, "constant power";
            options = ["constant power", "constant current"],
            help = "What the input \"demand\" sets"),
        Setting("lowest_voltage", :number, 10.0; unit = "V",
            help = "Below this voltage the load acts as a resistor", POSITIVE...),
        Setting("response_time", :number, 0.0; unit = "s",
            help = "Time constant with which the current follows, 0 for none", NONNEGATIVE...),
        Setting("capacitance", :number, 1e-4; unit = "F",
            help = "Capacitor across the terminals, 0 for none. Without a response time the current depends at once on the voltage, and then a capacitor has to be here or beside the load",
            NONNEGATIVE...),
        Setting("start_voltage", :number, 0.0; unit = "V",
            help = "Voltage of this capacitor at the start")]
end
function about(::Type{<:ControlledLoad})
    About("Load with constant power or current"; group = "Loads",
        help = "The current of a load that takes the power or the current that the input asks for. Below its lowest voltage it becomes the resistor that takes the same there.",
        source = "EPRI, OpenDSS documentation, Load Models That Nearly Always Converge: a straight line below the lowest voltage",
        symbol = "controlled_load")
end
terminals(::ControlledLoad) = ["p", "n"]
# The number 1 is the demand, 2 is the current of the load.
function parts(b::ControlledLoad)
    q = Assembly(b)
    top = ammeter!(q, "current", 1)
    add!(q, Circuits.currentsource("load", top, 2; input = 2))
    b.capacitance > 0 &&
        add!(q, Circuits.capacitor("store", top, 2, b.capacitance; x0 = b.start_voltage))
    return q.list
end
function measures(b::ControlledLoad)
    # The voltage of the capacitor is a state, so nothing has to wait for it.
    ["voltage" => (b.capacitance > 0 ? 3 : 2, :v, "Voltage from p to n"),
        "current" => (1, :i, "Current into p")]
end
