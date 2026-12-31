# Switches that a voltage or a current of the circuit closes and opens.

"Whether a switch is closed, from the value that controls it."
struct ThresholdContact <: DueBlock
    threshold::Float64
    hysteresis::Float64
    begins::String
end
function inports(::ThresholdContact)
    [Port("control"; help = "The voltage or current that controls it")]
end
outports(::ThresholdContact) = [Port("closed"; help = "1 while the switch is closed")]
feedthrough(::ThresholdContact) = [false]
# States: closed, and the sign of a `DueBlock`. The discrete state is the time of the start.
initial_continuous(b::ThresholdContact) = [b.begins == "closed", 1.0]
initial_discrete(::ThresholdContact) = [0.0]
start!(x, z, ::ThresholdContact, u, t) = (z[1] = t; nothing)
function wants(b::ThresholdContact, x, u)
    over = u[1][] - b.threshold
    return x[1] > 0.5 ? !(over < -b.hysteresis / 2) : over > b.hysteresis / 2
end
is_due(b::ThresholdContact, x, z, u, t) = t > z[1] && wants(b, x, u) != (x[1] > 0.5)
handle!(x, b::ThresholdContact, z, u, t) = (x[1] = wants(b, x, u); nothing)
outputs!(y, ::ThresholdContact, x, z, u, t) = (y[1][] = x[1] > 0.5; nothing)

"""
A switch from p to n that closes when a value rises above a threshold, and opens when it falls below.
"""
abstract type ControlledSwitch <: Enclosed end
function switch_settings(unit, what)
    [
        Setting("threshold", :number, unit == "V" ? 1.0 : 0.01; unit,
            help = "$what in the middle between closing and opening. It counts from control_p to control_n"),
        Setting("hysteresis", :number, 0.0; unit, NONNEGATIVE...,
            help = "How much higher the value for closing is than that for opening. In between the switch stays as it is"),
        Setting("begins", :choice, "open"; options = ["open", "closed"],
            help = "How the switch is at the start, if the value lies between both"),
        Setting("resistance", :number, 0.01; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of the closed switch, may be 0"),
        Setting("open_resistance", :number, 0.0; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of the open switch, 0 for an ideal one that lets nothing pass")]
end
const SWITCH_SOURCE = "ngspice User's Manual, sections 3.3.15 and 3.3.16: switches with a threshold and a hysteresis"
terminals(::ControlledSwitch) = ["p", "n", "control_p", "control_n"]
function contact_parts!(q, b)
    add!(q, Circuits.switch("contact", 1, 2; gate = 1, r = b.resistance))
    b.open_resistance > 0 &&
        add!(q, Circuits.resistor("beside", 1, 2, b.open_resistance))
    return q.list
end
const SWITCH_MEASURES = ["voltage" => (2, :v, "Voltage from p to n"),
    "current" => (2, :i, "Current from p to n, without that of the open resistance")]

struct VoltageControlledSwitch <: ControlledSwitch
    resistance::Float64
    open_resistance::Float64
    inside::ThresholdContact
end
settings(::Type{<:VoltageControlledSwitch}) = switch_settings("V", "Voltage")
function about(::Type{<:VoltageControlledSwitch})
    About("Switch controlled by a voltage"; group = "Switches",
        help = "Closes when the voltage from control_p to control_n rises above the threshold, and opens when it falls below. The control takes no current. An ideal open switch cannot carry the current of a coil, so that needs another path.",
        source = SWITCH_SOURCE, symbol = "voltage_controlled_switch")
end
function parts(b::VoltageControlledSwitch)
    q = Assembly(b)
    voltmeter!(q, "control", 3, 4)
    return contact_parts!(q, b)
end
function measures(::VoltageControlledSwitch)
    ["control" => (1, :v, "Voltage from control_p to control_n"); SWITCH_MEASURES]
end

struct CurrentControlledSwitch <: ControlledSwitch
    resistance::Float64
    open_resistance::Float64
    inside::ThresholdContact
end
settings(::Type{<:CurrentControlledSwitch}) = switch_settings("A", "Current")
function about(::Type{<:CurrentControlledSwitch})
    About("Switch controlled by a current"; group = "Switches",
        help = "Closes when the current from control_p to control_n rises above the threshold, and opens when it falls below. Both control terminals are joined like by a wire. An ideal open switch cannot carry the current of a coil, so that needs another path.",
        source = SWITCH_SOURCE, symbol = "current_controlled_switch")
end
function parts(b::CurrentControlledSwitch)
    q = Assembly(b)
    add!(q, Circuits.transformer("control", 3, 4, 3, 3, 1.0))
    return contact_parts!(q, b)
end
function measures(::CurrentControlledSwitch)
    ["control" => (1, :i, "Current from control_p to control_n"); SWITCH_MEASURES]
end
