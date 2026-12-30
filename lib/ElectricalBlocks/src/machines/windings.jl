# What all machines with three phases share: the connection of their windings, their settings and
# their ports.
#
# The equations of a machine are written for its windings, in alpha, beta and zero. These two
# functions are all that knows how the windings are connected.

const CONNECTIONS = ["star", "star with neutral", "delta"]

"""
The voltages of the three windings as `(alpha, beta, zero)`, from those of the terminals. In a
star without neutral the zero part is no voltage of a winding, and nobody reads it. In delta the
winding of phase a lies between the terminals a and b, the next between b and c.
"""
function winding_voltages(connection, v)
    a, b, c = v[1], v[2], v[3]
    return connection == "delta" ? clarke(a - b, b - c, c - a) : clarke(a, b, c)
end
"The currents into the terminals `(a, b, c)`, from those of the windings."
function terminal_currents(connection, alpha, beta, zero)
    a, b, c = unclarke(alpha, beta, zero)
    return connection == "delta" ? (a - c, b - a, c - b) : (a, b, c)
end
"Can the three windings carry a current that is the same in all of them?"
carries_zero(connection) = connection != "star"

"The power that goes in at three terminals."
terminal_power(v, i) = v[1] * i[1] + v[2] * i[2] + v[3] * i[3]

const CONNECTION = Setting("connection", :choice, "star"; options = CONNECTIONS,
    help = "Connection of the windings. With a neutral, voltages count against it")
function pole_pairs(default)
    Setting("pole_pairs", :whole, default; smallest = 1.0, help = "Pairs of poles")
end
function resistance(default)
    Setting("resistance", :number, default; unit = "Ohm",
        help = "Resistance of one phase of the stator", NONNEGATIVE...)
end
function zero_inductance(default)
    Setting("zero_inductance", :number, default; unit = "H",
        help = "Inductance for a current that is the same in all phases. It counts with a neutral or in delta",
        POSITIVE...)
end

const TERMINAL_VOLTAGE = Port("voltage"; size = (3,), unit = "V",
    help = "Voltages of the terminals a, b, c against a common point")
const SHAFT_ANGLE = Port("angle"; unit = "rad", help = "Angle of the shaft")
const SHAFT_SPEED = Port("speed"; unit = "rad/s", help = "Speed of the shaft")
const FIELD_VOLTAGE = Port("field_voltage"; unit = "V", help = "Voltage of the field winding")
const TERMINAL_CURRENT = Port("current"; size = (3,), unit = "A",
    help = "Currents into the terminals a, b, c")
const ROTOR_TORQUE = Port("torque"; unit = "N*m",
    help = "Torque on the rotor, positive drives forward")
