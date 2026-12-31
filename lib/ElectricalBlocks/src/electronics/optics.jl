# Parts that give or take light. Their characteristics are straight lines: nothing below the forward
# voltage, a resistance above it.

const JUNCTION_VOLTAGE = "Voltage from which the diode conducts"

"The light of a diode."
struct DiodeLight <: SignalBlock
    light_per_current::Float64
end
inports(::DiodeLight) = [Port("current"; unit = "A", help = "Current of the diode")]
outports(::DiodeLight) = [Port("light"; unit = "W", help = "Power of the light")]
function outputs!(y, b::DiodeLight, x, z, u, t)
    y[1][] = b.light_per_current * u[1][]
    return nothing
end

"""
A light-emitting diode with a straight characteristic.
"""
struct LightEmittingDiode <: Enclosed
    forward_voltage::Float64
    resistance::Float64
    inside::DiodeLight
end
function settings(::Type{<:LightEmittingDiode})
    [
        Setting("forward_voltage", :number, 1.8; unit = "V", NONNEGATIVE...,
            help = JUNCTION_VOLTAGE),
        Setting("resistance", :number, 10.0; unit = "Ω", NONNEGATIVE...,
            help = "How much the voltage rises with the current from there, may be 0"),
        Setting("light_per_current", :number, 0.5; unit = "W/A", NONNEGATIVE...,
            help = "Power of the light per current")]
end
function about(::Type{<:LightEmittingDiode})
    About("Light-emitting diode"; group = "Light",
        help = "A diode with a forward voltage and a resistance, whose light is in proportion to its current. It needs a resistor in series. That the light rises more slowly at large currents and when warm is left out.",
        source = "Lumileds, AB20-3 Electrical Design Considerations: linear forward voltage model, light roughly in proportion to the current",
        symbol = "light_emitting_diode")
end
terminals(::LightEmittingDiode) = ["anode", "cathode"]
function parts(b::LightEmittingDiode)
    return [Circuits.diode("junction", 1, 2; r = b.resistance, vf = b.forward_voltage)]
end
function measures(::LightEmittingDiode)
    ["voltage" => (1, :v, "Voltage from anode to cathode"),
        "current" => (1, :i, "Current from anode to cathode")]
end

"The current that light sets free."
struct LightCurrent <: SignalBlock
    current_per_light::Float64
end
function inports(::LightCurrent)
    [Port("light"; unit = "W", help = "Power of the light on the diode. Below 0 counts as 0")]
end
function outports(::LightCurrent)
    [Port("photocurrent"; unit = "A", help = "Current that the light sets free")]
end
function outputs!(y, b::LightCurrent, x, z, u, t)
    y[1][] = b.current_per_light * max(u[1][], 0)
    return nothing
end

"""
A photodiode: a current source in proportion to the light beside a diode.
"""
struct Photodiode <: Enclosed
    forward_voltage::Float64
    junction_resistance::Float64
    series_resistance::Float64
    shunt_resistance::Float64
    capacitance::Float64
    inside::LightCurrent
end
function settings(::Type{<:Photodiode})
    [
        Setting("current_per_light", :number, 0.5; unit = "A/W", POSITIVE...,
            help = "Current per power of the light, called responsivity"),
        Setting("forward_voltage", :number, 0.5; unit = "V", NONNEGATIVE...,
            help = JUNCTION_VOLTAGE *
                   ". Without a load the light can hardly raise it further"),
        Setting("junction_resistance", :number, 1.0; unit = "Ω", NONNEGATIVE...,
            help = "How much the voltage of the junction rises with its current from there. With 0 and a capacitance, a simulator has to meet the forward voltage exactly"),
        Setting("shunt_resistance", :number, 1e8; unit = "Ω", POSITIVE...,
            help = "Resistance beside the diode. With a voltage backwards it gives the current in the dark"),
        Setting("series_resistance", :number, 10.0; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of the contacts, may be 0"),
        Setting("capacitance", :number, 0.0; unit = "F", NONNEGATIVE...,
            help = "Capacitance of the junction, 0 for none. A usual one has some picofarads and needs steps of nanoseconds, so give it only where the speed matters. That it falls with the voltage is left out")]
end
function about(::Type{<:Photodiode})
    About("Photodiode"; group = "Light",
        help = "Light sets a current free that flows from cathode to anode. Without a voltage it works as a small solar cell, with a voltage backwards as a sensor whose current is in proportion to the light.",
        source = "OSI Optoelectronics, Photodiode Characteristics and Applications: equivalent circuit in figure 3, responsivity",
        symbol = "photodiode")
end
terminals(::Photodiode) = ["anode", "cathode"]
# The number 1 is the light from outside, 2 the current that it sets free.
function parts(b::Photodiode)
    q = Assembly(b)
    voltmeter!(q, "voltage", 1, 2)
    m = ammeter!(q, "current", 1)
    x = b.series_resistance > 0 ? node!(q) : m
    b.series_resistance > 0 &&
        add!(q, Circuits.resistor("contacts", m, x, b.series_resistance))
    add!(q, Circuits.currentsource("light", 2, x; input = 2))
    add!(q, Circuits.diode(
        "junction", x, 2; r = b.junction_resistance, vf = b.forward_voltage))
    add!(q, Circuits.resistor("beside", x, 2, b.shunt_resistance))
    b.capacitance > 0 && add!(q, Circuits.capacitor("store", x, 2, b.capacitance))
    return q.list
end
function measures(::Photodiode)
    ["voltage" => (1, :v, "Voltage from anode to cathode"),
        "current" => (2, :i, "Current into the anode: negative while light drives it")]
end

"""
A light-emitting diode that drives a transistor without a conductor between them.
"""
struct Optocoupler <: TerminalBlock
    transfer_ratio::Float64
    forward_voltage::Float64
    resistance::Float64
    saturation_voltage::Float64
    dark_resistance::Float64
    time_constant::Float64
end
function settings(::Type{<:Optocoupler})
    [
        Setting("transfer_ratio", :number, 1.0; POSITIVE...,
            help = "Current of the collector per current of the diode, while the transistor is not saturated"),
        Setting("forward_voltage", :number, 1.2; unit = "V", NONNEGATIVE...,
            help = JUNCTION_VOLTAGE),
        Setting("resistance", :number, 5.0; unit = "Ω", NONNEGATIVE...,
            help = "How much the voltage of the diode rises with its current, may be 0"),
        Setting("saturation_voltage", :number, 0.2; unit = "V", NONNEGATIVE...,
            help = "Lowest voltage from collector to emitter while the transistor conducts"),
        Setting("dark_resistance", :number, 1e8; unit = "Ω", POSITIVE...,
            help = "Resistance beside the transistor. It gives the current of the collector in the dark"),
        Setting("time_constant", :number, 5e-6; unit = "s", NONNEGATIVE...,
            help = "Time constant with which the transistor follows the light, 0 for none")]
end
function about(::Type{<:Optocoupler})
    About("Optocoupler"; group = "Light",
        help = "Carries a signal between two circuits that are not joined. The current of the transistor follows that of the diode, until the circuit around it allows no more. The transistor blocks a voltage backwards. The capacitance between both sides is left out.",
        source = "Vishay, Application Note 02, Optocouplers and Solid-State Relays: current transfer ratio. The time constant is a simplification of ours",
        symbol = "optocoupler")
end
terminals(::Optocoupler) = ["anode", "cathode", "collector", "emitter"]
function parts(b::Optocoupler)
    q = Assembly(b)
    voltmeter!(q, "voltage", 3, 4)
    m = node!(q)
    add!(q, Circuits.diode("junction", 1, m; r = b.resistance, vf = b.forward_voltage))
    # A small circuit on the reference, whose voltage is the current of the diode after its delay
    y = node!(q)
    add!(q, Circuits.current_to_current("light", 0, y, m, 2, 1.0))
    add!(q, Circuits.resistor("follows", y, 0, 1.0))
    b.time_constant > 0 && add!(q, Circuits.capacitor("base", y, 0, b.time_constant))
    # The source takes its current from the collector. What the circuit does not give runs in a
    # circle through the diode beside it, and then the transistor is saturated.
    x, c = node!(q), ammeter!(q, "current", 3)
    add!(q, Circuits.diode("saturation", c, x; vf = b.saturation_voltage))
    add!(q, Circuits.voltage_to_current("transistor", x, 4, y, 0, b.transfer_ratio))
    add!(q, Circuits.diode("rest", 4, x))
    add!(q, Circuits.resistor("dark", x, 4, b.dark_resistance))
    return q.list
end
function measures(b::Optocoupler)
    ["diode_current" => (2, :i, "Current from anode to cathode"),
        "voltage" => (1, :v, "Voltage from collector to emitter"),
        "current" => (at(b, "current"), :i, "Current into the collector")]
end
