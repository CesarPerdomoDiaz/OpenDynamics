# Simple parts of a power station: a generator with droop for circuits, the torque of a turbine, and
# the scale between a machine in per unit and the circuit that feeds its field.

const DROOP = "Swing equation, a governor and a voltage regulator with droop. The mechanical equation as in the $(lowercasefirst(DYNAMICS))"

"What sets the three voltages of a simple generator: its shaft, its governor and its regulator."
struct DroopInside <: Diagram
    rated_power::Float64
    voltage::Float64
    frequency::Float64
    power_droop::Float64
    voltage_droop::Float64
    inertia::Float64
    damping::Float64
    governor_time::Float64
    regulator_time::Float64
    highest_power::Float64
    size::Float64                      # of the inner voltage at the start, 1 is the rated one
    angle::Float64
    power::Float64
end
function droop_settings()
    [
        number("rated_power", 1e6, "Rated apparent power"; unit = "VA", POSITIVE...),
        number("voltage", 400.0, "Rated voltage between two phases, as RMS value";
            unit = "V", POSITIVE...),
        number("frequency", 50.0, "Rated frequency"; unit = "Hz", POSITIVE...),
        perunit("power_droop", 0.05,
            "By how much the frequency falls, as a part of the rated one, while the power rises by the rated one"; POSITIVE...),
        perunit("voltage_droop", 0.05,
            "By how much the voltage falls, as a part of the rated one, while the reactive power rises by the rated one";
            NONNEGATIVE...),
        seconds("inertia", 1.0,
            "Inertia constant H: energy at rated speed for each unit of the rating";
            POSITIVE...),
        perunit("damping", 0.0, "Torque that brakes for a change of speed"; NONNEGATIVE...),
        seconds("governor_time", 0.2, "Lag of governor and turbine"; POSITIVE...),
        seconds("regulator_time", 0.1, "Integral time of the voltage regulator"; POSITIVE...),
        perunit("highest_power", 1.0, "Highest power of the turbine. The lowest is zero"; POSITIVE...)]
end
function settings(::Type{<:DroopInside})
    [droop_settings(); perunit("size", 1.0, "Inner voltage at the start"; POSITIVE...);
     number("angle", 0.0, "Angle of this voltage at the start"; unit = "rad");
     perunit("power", 0.0, "Power of the turbine at the start"; NONNEGATIVE...)]
end
function about(::Type{<:DroopInside})
    About("Shaft and regulators with droop"; group = "Sources",
        help = "What sets the voltages of a simple generator.", source = DROOP,
        symbol = "synchronous_machine")
end
function inports(::DroopInside)
    [
        Port("voltage"; size = (3,), unit = "V", help = "Voltages at the terminals against n"),
        Port("current"; size = (3,), unit = "A", help = "Currents into the terminals"),
        Port("set_power"; unit = "W", help = "Active power that it gives at the rated frequency"),
        Port("set_reactive_power"; unit = "var",
            help = "Reactive power that it gives at the rated voltage")]
end
function outports(::DroopInside)
    [
        Port("inner_voltage"; size = (3,), unit = "V", help = "Voltages before the impedance"),
        Port("frequency"; unit = "Hz", help = "Frequency of the generator"),
        Port("turbine_power"; unit = "W", help = "Power of the turbine")]
end
feedthrough(::DroopInside) = fill(false, 4)
marks(::DroopInside) = 2
# States: angle against the rated frequency; speed, turbine and inner voltage in per unit.
initial_continuous(b::DroopInside) = [b.angle, 0.0, b.power, b.size]
function outputs!(y, b::DroopInside, x, z, u, t)
    turn = 2pi * b.frequency * t + x[1]
    for k in 1:3
        y[1][k] = sqrt(2) * b.voltage / ROOT3 * x[4] * cos(turn - 2pi * (k - 1) / 3)
    end
    y[2][], y[3][] = b.frequency * (1 + x[2]), b.rated_power * x[3]
    return nothing
end
function walk(w, b::DroopInside, x, u)
    v, i, s = u[1], u[2], b.rated_power
    # power out of the terminals, at each instant
    p = -(v[1] * i[1] + v[2] * i[2] + v[3] * i[3]) / s
    q = -((v[2] - v[3]) * i[1] + (v[3] - v[1]) * i[2] + (v[1] - v[2]) * i[3]) / (ROOT3 * s)
    size_ = sqrt(v[1]^2 + v[2]^2 + v[3]^2) / b.voltage
    drive!(w, 1, 2pi * b.frequency * x[2])
    drive!(w, 2, (x[3] - p - b.damping * x[2]) / 2b.inertia)
    goal = cut!(w, 1, u[3][] / s - x[2] / b.power_droop, 0.0, b.highest_power)
    drive!(w, 3, (goal - x[3]) / b.governor_time)
    drive!(w, 4, (1 + b.voltage_droop * (u[4][] / s - q) - size_) / b.regulator_time)
    return nothing
end

"A generator for circuits that shares active and reactive power with others by its droop."
struct DroopGenerator <: TerminalBlock
    rated_power::Float64
    voltage::Float64
    frequency::Float64
    power_droop::Float64
    voltage_droop::Float64
    inertia::Float64
    damping::Float64
    governor_time::Float64
    regulator_time::Float64
    highest_power::Float64
    resistance::Float64
    reactance::Float64
    start_active_power::Float64
    start_reactive_power::Float64
    start_angle::Float64
    current::ComplexF64
    inside::DroopInside
end
function settings(::Type{<:DroopGenerator})
    [droop_settings();
     perunit("resistance", 0.005, "Resistance of the stator, may be 0"; NONNEGATIVE...);
     perunit("reactance", 0.2, "Reactance of the stator"; POSITIVE...);
     number("start_active_power", 0.0, "Active power at the start";
         unit = "W", NONNEGATIVE...);
     number("start_reactive_power", 0.0, "Reactive power at the start"; unit = "var");
     number("start_angle", 0.0, "Angle of the voltage of phase a at the start"; unit = "deg")]
end
function about(::Type{<:DroopGenerator})
    About("Simple generator with droop"; group = "Sources",
        help = "Three sines behind an impedance, whose frequency follows from a shaft with a governor and whose size a regulator sets. Both have droop, so several of them on one network share its load without any other connection. A machine without windings of its own: good for a micro grid or as a grid with a finite strength.",
        source = DROOP, symbol = "synchronous_machine")
end
function make(T::Type{<:DroopGenerator}, given...)
    p = named(T, given)
    v = p.voltage / ROOT3 * cis(deg2rad(p.start_angle))
    i = conj(complex(p.start_active_power, p.start_reactive_power) / 3v)
    e = v + complex(p.resistance, p.reactance) * p.voltage^2 / p.rated_power * i
    # the shaft feels the power at the terminals
    power = p.start_active_power / p.rated_power
    power <= p.highest_power ||
        refuse(T, "at the start it would give more than its highest power.")
    return T(given..., sqrt(2) * i,
        DroopInside(given[1:10]..., abs(e) / (p.voltage / ROOT3), angle(e), power))
end
behaviour(b::DroopGenerator) = b.inside
terminals(::DroopGenerator) = ["a", "b", "c", "n"]
function parts(b::DroopGenerator)
    base = b.voltage^2 / b.rated_power
    # the inputs from outside come first, then the three inner voltages
    return behind_impedance(
        b, b.resistance * base, b.reactance * base / (2pi * b.frequency), b.current;
        input = 2)
end
measures(b::DroopGenerator) = source_measures(parts(b))

"Torque of a turbine or an engine that gives a certain power."
struct MechanicalPower <: Diagram
    lowest_speed::Float64
end
function settings(::Type{<:MechanicalPower})
    [number("lowest_speed", 10.0,
        "Below this speed the torque stays as it is there, because a machine at rest cannot take any power";
        unit = "rad/s", POSITIVE...)]
end
function about(::Type{<:MechanicalPower})
    About("Mechanical power"; group = "Sources",
        help = "The torque with which a turbine, an engine or a brake turns power into motion, for the shaft of a machine. Negative power brakes a shaft that turns forward.",
        source = "Power is torque times speed", symbol = "shaft")
end
function inports(::MechanicalPower)
    [Port("power"; unit = "W", help = "Power that goes into the shaft"),
        Port("speed"; unit = "rad/s", help = "Speed of the shaft")]
end
outports(::MechanicalPower) = [Port("torque"; unit = "N*m", help = "Torque on the shaft")]
initial_continuous(::MechanicalPower) = Float64[]
marks(::MechanicalPower) = 1
function walk(w, b::MechanicalPower, x, u)
    bend!(w, 1, u[2][] > b.lowest_speed)
    return u[1][] / max(u[2][], b.lowest_speed)
end
outputs!(y, b::MechanicalPower, x, z, u, t) = (y[1][] = walk(Look(), b, x, u); nothing)

"Scale between a machine in per unit and the circuit of its field winding."
struct FieldWindingScale <: SignalBlock
    base_voltage::Float64
    base_current::Float64
end
function settings(::Type{<:FieldWindingScale})
    [
        number("base_voltage", 100.0,
            "Voltage of the field winding at which the machine has its rated voltage without load and saturation"; unit = "V", POSITIVE...),
        number("base_current", 500.0, "Current of the field winding at that point";
            unit = "A", POSITIVE...)]
end
function about(::Type{<:FieldWindingScale})
    About("Scale of a field winding"; group = "Machines for grids",
        help = "Joins the field of a machine in per unit to a circuit, such as a rectifier. In the circuit the winding is a current source: it takes the current from here and gives back the voltage at its terminals. Resistance and inductance of the winding are already in the machine.",
        source = "Per unit values of the field winding, as in the $(lowercasefirst(DYNAMICS))", symbol = "meter")
end
function inports(::FieldWindingScale)
    [
        Port("voltage"; unit = "V", help = "Voltage at the terminals of the winding, in the circuit"),
        Port("field_current"; unit = "pu", help = "Field current of the machine, from its meter")]
end
function outports(::FieldWindingScale)
    [Port("field_voltage"; unit = "pu", help = "For the machine"),
        Port("current"; unit = "A", help = "For the current source that stands for the winding")]
end
# each output follows one input only, so there is no loop between machine and circuit
dependence(::FieldWindingScale) = [true false; false true]
function outputs!(y, b::FieldWindingScale, x, z, u, t)
    y[1][], y[2][] = u[1][] / b.base_voltage, u[2][] * b.base_current
    return nothing
end
initial_continuous(::FieldWindingScale) = Float64[]
initial_discrete(::FieldWindingScale) = Float64[]
start!(x, z, ::FieldWindingScale, u, t) = nothing
derivatives!(dx, ::FieldWindingScale, x, z, u, t) = nothing
condition_count(::FieldWindingScale) = 0
conditions!(on, ::FieldWindingScale, x, z, u, t) = nothing
event!(x, ::FieldWindingScale, k, on, z, u, t) = nothing
