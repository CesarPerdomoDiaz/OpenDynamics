# Loads that take a given power or current.

"""
A load that takes a given power or a given current as long as its voltage is high enough.
"""
struct ControlledLoad <: SignalBlock
    kind::String
    lowest_voltage::Float64
    response_time::Float64
end
function settings(::Type{<:ControlledLoad})
    [
        Setting("kind", :choice, "constant power";
            options = ["constant power", "constant current"],
            help = "What the input \"demand\" sets"),
        Setting("lowest_voltage", :number, 10.0; unit = "V",
            help = "Below this voltage the load acts as a resistor", POSITIVE...),
        Setting("response_time", :number, 0.0; unit = "s",
            help = "Time constant with which the current follows, 0 for none. Without one the current depends at once on the voltage, and a circuit needs a capacitor there",
            NONNEGATIVE...)]
end
function about(::Type{<:ControlledLoad})
    About("Load with constant power or current"; group = "Loads",
        help = "The current of a load that takes the power or the current that the input asks for. Below its lowest voltage it becomes the resistor that takes the same there. In a circuit it is a current source beside a capacitor.",
        source = "EPRI, OpenDSS documentation, Load Models That Nearly Always Converge: a straight line below the lowest voltage",
        symbol = "controlled_load")
end
function inports(b::ControlledLoad)
    unit, what = b.kind == "constant power" ? ("W", "Power") : ("A", "Current")
    return [Port("voltage"; unit = "V", help = "Voltage of the load"),
        Port("demand"; unit, help = "$what that the load should take. Below 0 it gives")]
end
function outports(::ControlledLoad)
    [Port("current"; unit = "A", help = "Current into the positive terminal")]
end
follows(b::ControlledLoad) = b.response_time > 0
feedthrough(b::ControlledLoad) = fill(!follows(b), 2)
initial_continuous(b::ControlledLoad) = zeros(follows(b) ? 1 : 0)
function asked(b::ControlledLoad, v, demand)
    low = b.lowest_voltage
    b.kind == "constant power" && return abs(v) >= low ? demand / v : demand * v / low^2
    return abs(v) >= low ? (v < 0 ? -demand : demand) : demand * v / low
end
taken(b, x, u) = follows(b) ? x[1] : asked(b, u[1][], u[2][])
function outputs!(y, b::ControlledLoad, x, z, u, t)
    y[1][] = taken(b, x, u)
    return nothing
end
function derivatives!(dx, b::ControlledLoad, x, z, u, t)
    follows(b) && (dx[1] = (asked(b, u[1][], u[2][]) - x[1]) / b.response_time)
    return nothing
end
# The solver stops at the corner of the curve.
condition_count(::ControlledLoad) = 1
function conditions!(on, b::ControlledLoad, x, z, u, t)
    on[1] = abs(u[1][]) >= b.lowest_voltage
    return nothing
end
function balance(b::ControlledLoad, x, z, u, t)
    power = u[1][] * taken(b, x, u)
    return (; supplied = power, lost = power, stored = zero(power))
end
