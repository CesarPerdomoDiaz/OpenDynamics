# Converters without valves: their mean values over one period of the pulses.
#
# Sources take the place of the valves. The behaviour sets them so that at any moment the power that
# one side gives is the power that the other side takes. To do so it has to know the voltage of the
# supply. A capacitor there gives it. Without one, the voltage of the supply depends on the current
# that the converter draws, and that current on the voltage: the circuit is then refused, unless the
# supply is an ideal source.

const SUPPLY_CAPACITOR = "Capacitor across the supply, 0 for none. With a resistance or a coil in the supply it has to be there, with an ideal source it has to be 0 or the source \"steady\""
function start_supply(name)
    Setting(name, :number, 0.0; unit = "V",
        help = "Voltage of the capacitor across the supply at the start")
end

"The mean voltages and currents of a converter with one coil and two valves."
struct MeanCell <: SignalBlock
    kind::String
    second::String
    inductance::Float64
    frequency::Float64
    resistance::Float64
    forward_voltage::Float64
    diode_voltage::Float64
    function MeanCell(kind, second, L, f, r, vf, vd)
        second == "valve" && (vf > 0 || vd > 0) &&
            refuse(AverageDCConverter,
                "with two valves the current has both signs, so \"forward_voltage\" and \"diode_voltage\" have to be 0.")
        return new(kind, second, L, f, r, vf, vd)
    end
end
function inports(::MeanCell)
    [Port("input_voltage"; unit = "V"), Port("output_voltage"; unit = "V"),
        Port("coil_current"; unit = "A"),
        Port("duty"; help = "Part of the period in which the coil is charged. Limited to 0 to 1")]
end
function outports(::MeanCell)
    [Port("node_voltage"; unit = "V", help = "Mean voltage between the two valves"),
        Port("first_current"; unit = "A", help = "Mean current of the first valve"),
        Port("second_current"; unit = "A", help = "Mean current of the second one"),
        Port("rest"; help = "Part of the period in which the coil carries no current")]
end
"""
The voltage that charges the coil and the one that discharges it, both without resistances.
"""
function coil_voltages(b::MeanCell, input, output)
    b.kind == "buck" &&
        return input - output - b.forward_voltage, output + b.diode_voltage
    b.kind == "boost" &&
        return input - b.forward_voltage, output - input + b.diode_voltage
    return input - b.forward_voltage, b.diode_voltage - output
end
"""
The parts of the period in which the first and the second valve conduct. With a diode, the current
can have a gap. Then it is a triangle with the height d·u/(L·f), and its mean i tells how long the
second part lasts: i = height/2 · (d + d2).
"""
function shares(b::MeanCell, duty, i, up)
    d = clamp(duty, 0, 1)
    b.second == "diode" && d * up > 0 || return d, 1 - d
    return d, min(1 - d, max(2b.inductance * b.frequency * i / (d * up) - d, 0))
end
function means(b::MeanCell, u)
    input, output, i = u[1][], u[2][], u[3][]
    up, down = coil_voltages(b, input, output)
    d, d2 = shares(b, u[4][], i, up)
    while_on = i / (d + d2)              # mean current while there is one
    coil = d * up - d2 * down - b.resistance * i
    node = b.kind == "buck" ? output + coil : b.kind == "boost" ? input - coil : coil
    return node, d * while_on, d2 * while_on, 1 - d - d2
end
function outputs!(y, b::MeanCell, x, z, u, t)
    y[1][], y[2][], y[3][], y[4][] = means(b, u)
    return nothing
end
"""
What is taken from the input and not given on is heat. With gaps in the current one more thing is in
it: the mean current of a coil does not tell its energy then. While the current changes, a little
energy counts as lost or gained that is in the coil.
"""
function balance(b::MeanCell, x, z, u, t)
    node, first_, second_, _ = means(b, u)
    input, output, i = u[1][], u[2][], u[3][]
    power = b.kind == "buck" ? input * first_ - node * i :
            b.kind == "boost" ? node * i - output * second_ :
            input * first_ - node * i + output * second_
    return (; supplied = power, lost = power, stored = zero(power))
end

"""
A buck, boost or buck-boost converter without its ripple.
"""
struct AverageDCConverter <: Enclosed
    coil_resistance::Float64
    capacitance::Float64
    supply_capacitance::Float64
    start_current::Float64
    start_voltage::Float64
    start_supply_voltage::Float64
    inside::MeanCell
end
function settings(::Type{<:AverageDCConverter})
    [
        Setting("kind", :choice, "buck"; options = ["buck", "boost", "buck-boost"],
            help = "Buck: lowers the voltage. Boost: raises it. Buck-boost: both, and the output is negative"),
        Setting("second", :choice, "diode"; options = ["diode", "valve"],
            help = "What carries the current of the coil while the first valve is off. A diode: power flows from in to out, and the current may have gaps. A valve: power flows in both directions"),
        Setting("inductance", :number, 1e-4; unit = "H", help = "Inductance of the coil",
            POSITIVE...),
        Setting("coil_resistance", :number, 0.0; unit = "Ω",
            help = "Resistance of the coil, may be 0", NONNEGATIVE...),
        Setting("capacitance", :number, 1e-4; unit = "F",
            help = "Capacitance at the output", POSITIVE...),
        Setting("supply_capacitance", :number, 1e-4; unit = "F", help = SUPPLY_CAPACITOR,
            NONNEGATIVE...),
        Setting("frequency", :number, 50e3; unit = "Hz",
            help = "Pulses per second. It decides from which current on there are gaps",
            POSITIVE...),
        Setting("resistance", :number, 0.0; unit = "Ω",
            help = "Resistance of whichever valve conducts, may be 0", NONNEGATIVE...),
        Setting("forward_voltage", :number, 0.0; unit = "V",
            help = "Voltage over the first valve while it conducts", NONNEGATIVE...),
        Setting("diode_voltage", :number, 0.0; unit = "V",
            help = "Voltage over the diode while it conducts", NONNEGATIVE...),
        Setting("start_current", :number, 0.0; unit = "A",
            help = "Current of the coil at the start, positive when power flows from in to out"),
        Setting("start_voltage", :number, 0.0; unit = "V",
            help = "Voltage of the output at the start, negative for a buck-boost converter"),
        start_supply("start_supply_voltage")]
end
function about(::Type{<:AverageDCConverter})
    About("DC converter, mean values"; group = "Converters",
        help = "A buck, boost or buck-boost converter as it behaves on average over the pulses, for long runs and for the design of controllers. It takes the duty cycle, not gates, and shows no ripple. Gaps in the current of the coil are included.",
        source = "G. Spiazzi, Modeling approaches for switching converters, lecture at the University of Padova: switching cell, and full-order model with gaps in the current",
        symbol = "average_dc_converter")
end
terminals(::AverageDCConverter) = ["in", "n", "out"]
# The number 1 is the duty cycle, 2 to 4 are voltage and currents of the valves.
function parts(b::AverageDCConverter)
    q, kind = Assembly(b), b.inside.kind
    voltmeter!(q, "input_voltage", 1, 2)
    b.supply_capacitance > 0 && add!(q, Circuits.capacitor(
        "supply", 1, 2, b.supply_capacitance; x0 = b.start_supply_voltage))
    x = node!(q)
    add!(q, Circuits.source("node", x, 2; input = 2))
    a, c = kind == "buck" ? (x, 3) : kind == "boost" ? (1, x) : (x, 2)
    if b.inside.second == "diode"
        m = node!(q)
        add!(q, Circuits.diode("one_way", a, m))
        a = m
    end
    impedance!(
        q, "coil", a, b.coil_resistance, b.inside.inductance; to = c, b.start_current)
    kind == "boost" || add!(q, Circuits.currentsource("first", 1, 2; input = 3))
    kind == "buck" || add!(q, Circuits.currentsource("second",
        (kind == "boost" ? (2, 3) : (3, 2))...; input = 4))
    add!(q, Circuits.capacitor("output", 3, 2, b.capacitance; x0 = b.start_voltage))
    return q.list
end
function measures(b::AverageDCConverter)
    supply = b.supply_capacitance > 0 ? at(b, "supply") : 1
    ["input_voltage" => (supply, :v, "Voltage from in to n"),
        "output_voltage" => (at(b, "output"), :v, "Voltage from out to n"),
        "coil_current" => (at(b, "coil"), :i,
            "Current of the coil, positive when power flows from in to out")]
end

"The mean voltages of the legs of a bridge, and the current it draws from its supply."
struct MeanLegs <: SignalBlock
    phases::Int
end
function inports(b::MeanLegs)
    [Port("supply_voltage"; unit = "V"), Port("current"; size = (b.phases,), unit = "A"),
        Port("reference"; size = (b.phases,),
            help = "Mean voltage of each leg: −1 at the rail n, 1 at the rail p. Limited to this range")]
end
function outports(b::MeanLegs)
    [
        Port("leg_voltage"; size = (b.phases,), unit = "V",
            help = "Mean voltage of each leg from the rail n"),
        Port("drawn_current"; unit = "A", help = "Mean current that the legs draw from p")]
end
on_share(u, k) = (1 + clamp(u[3][k], -1, 1)) / 2
function outputs!(y, b::MeanLegs, x, z, u, t)
    drawn = zero(u[1][] * u[2][1] * u[3][1])
    for k in 1:(b.phases)
        y[1][k] = on_share(u, k) * u[1][]
        drawn += on_share(u, k) * u[2][k]
    end
    y[2][] = drawn
    return nothing
end
# The solver stops where a leg reaches its rail, because there the curve has a corner.
condition_count(b::MeanLegs) = b.phases
function conditions!(on, b::MeanLegs, x, z, u, t)
    foreach(k -> on[k] = abs(u[3][k]) > 1, 1:(b.phases))
    return nothing
end

"""
A half bridge, full bridge or three-phase bridge without its pulses.
"""
struct AverageBridge <: Enclosed
    inductance::Float64
    resistance::Float64
    supply_capacitance::Float64
    start_supply_voltage::Float64
    inside::MeanLegs
end
function settings(::Type{<:AverageBridge})
    [
        Setting("phases", :whole, 3;
            help = "Legs of the bridge. 1 is a chopper for two quadrants, 2 one for four quadrants or an inverter for one phase, 3 a converter for three phases",
            smallest = 1, largest = 6),
        Setting("inductance", :number, 1e-3; unit = "H",
            help = "Coil in series with each leg, 0 for none. Then the load has to have one, because the bridge has to know its currents",
            NONNEGATIVE...),
        Setting("resistance", :number, 0.0; unit = "Ω",
            help = "Resistance of a leg and its coil together, may be 0", NONNEGATIVE...),
        Setting("supply_capacitance", :number, 1e-3; unit = "F", help = SUPPLY_CAPACITOR,
            NONNEGATIVE...),
        start_supply("start_supply_voltage")]
end
function about(::Type{<:AverageBridge})
    About("Bridge, mean values"; group = "Converters",
        help = "A voltage source converter as it behaves on average over the pulses, for long runs and for the design of controllers. It takes the references of the modulator, not gates. Between p and n the legs draw as much power as they give to a, b, c. Dead time and a bridge with all gates off are not described.",
        source = "C. Arghir, T. Jouini, F. Dörfler, Grid-forming Control for Power Converters based on Matching of Synchronous Machines, arXiv:1706.09495, equations 3: the bridge without losses",
        symbol = "average_bridge")
end
terminals(b::AverageBridge) = ["p"; "n"; pole.(1:(b.inside.phases))]
# The first numbers are the references, then come the voltages of the legs and the drawn current.
function parts(b::AverageBridge)
    q, n = Assembly(b), b.inside.phases
    for k in 1:n
        m = ammeter_to!(q, "current_" * pole(k), 2 + k)
        ideal = b.resistance == 0 && b.inductance == 0
        x = ideal ? m : node!(q)
        add!(q, Circuits.source("leg_" * pole(k), x, 2; input = n + k))
        ideal || path!(q, "coil_" * pole(k), x, m, b.resistance, b.inductance)
    end
    voltmeter!(q, "supply_voltage", 1, 2)
    add!(q, Circuits.currentsource("drawn", 1, 2; input = 2n + 1))
    b.supply_capacitance > 0 && add!(q, Circuits.capacitor(
        "supply", 1, 2, b.supply_capacitance; x0 = b.start_supply_voltage))
    return q.list
end
"Resistor and coil from x to m, at least one of them."
function path!(q, name, x, m, R, L)
    L > 0 && return impedance!(q, name, x, R, L; to = m)
    return add!(q, Circuits.resistor(name * "_resistance", x, m, R))
end
function measures(b::AverageBridge)
    supply = b.supply_capacitance > 0 ? "supply" : "supply_voltage"
    list = parts(b)
    find(name) = findfirst(p -> p.name == name, list)::Int
    return ["supply_voltage" => (find(supply), :v, "Voltage from p to n"),
        "current" => ([find("current_" * pole(k)) for k in 1:(b.inside.phases)], :i,
            "Current out of the terminals a, b, c, …")]
end

"The product of a voltage and a current, and its integral."
struct PowerCounter <: SignalBlock end
about(::Type{PowerCounter}) = about(PowerSensor)
function inports(::PowerCounter)
    [Port("voltage"; unit = "V"), Port("current"; unit = "A")]
end
function outports(::PowerCounter)
    [Port("power"; unit = "W", help = "Power that flows from a to b"),
        Port("energy"; unit = "J", help = "Energy that has flowed from a to b since the start")]
end
initial_continuous(::PowerCounter) = [0.0]
function outputs!(y, ::PowerCounter, x, z, u, t)
    y[1][], y[2][] = u[1][] * u[2][], x[1]
    return nothing
end
derivatives!(dx, ::PowerCounter, x, z, u, t) = (dx[1] = u[1][] * u[2][]; nothing)

"""
Measures the power that flows through a pair of wires.
"""
struct PowerSensor <: TerminalBlock end
function about(::Type{<:PowerSensor})
    About("Power sensor"; group = "Measurements",
        help = "Measures voltage, current and power without changing the circuit. The current flows from a to b, the voltage is measured from there to n.",
        source = "Power is voltage times current", symbol = "power_sensor")
end
terminals(::PowerSensor) = ["a", "b", "n"]
function parts(::PowerSensor)
    return [Circuits.transformer("current", 1, 2, 1, 1, 1.0),
        Circuits.transformer("voltage", 1, 3, 4, 3, 1.0)]
end
function measures(::PowerSensor)
    [
        "voltage" => (2, :v, "Voltage from a to n"), "current" =>
            (1, :i, "Current from a to b")]
end
behaviour(::PowerSensor) = PowerCounter()
