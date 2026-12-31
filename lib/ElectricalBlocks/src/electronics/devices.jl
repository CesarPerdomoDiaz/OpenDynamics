# A thyristor that is fired by a current, and a resistor at a temperature.

"Whether a thyristor is fired, and whether its current is large enough to stay."
struct GateLatch <: DueBlock
    trigger_current::Float64
    holding_current::Float64
    latching_current::Float64
    function GateLatch(trigger, holding, latching)
        latching >= holding || refuse(GateThyristor,
            "\"latching_current\" cannot be below \"holding_current\".")
        holding > 0 || latching == 0 ||
            refuse(GateThyristor,
                "a \"latching_current\" needs a \"holding_current\" above 0.")
        return new(trigger, holding, latching)
    end
end
function inports(::GateLatch)
    [Port("gate_current"; unit = "A", help = "Current into the gate"),
        Port("current"; unit = "A", help = "Current from anode to cathode")]
end
function outports(::GateLatch)
    [Port("gates"; size = (2,),
        help = "1 while the gate current fires the thyristor, 1 while its current may flow")]
end
feedthrough(::GateLatch) = [false, false]
# States: fired by the gate, path free, current has latched, and the sign of a `DueBlock`.
initial_continuous(::GateLatch) = [0.0, 0.0, 0.0, 1.0]
initial_discrete(::GateLatch) = [0.0]
start!(x, z, ::GateLatch, u, t) = (z[1] = t; nothing)
fires(b::GateLatch, u) = u[1][] >= b.trigger_current
"The three states as they have to be next."
function latch(b::GateLatch, x, u)
    fired, i = fires(b, u), u[2][]
    free, latched = fired || x[2] > 0.5, x[3] > 0.5
    b.holding_current > 0 || return fired, free, false
    # What was fired just now carries no current yet, so it is asked again after this event.
    latched = free && i >= (latched ? b.holding_current : b.latching_current)
    return fired, fired || latched, latched
end
function is_due(b::GateLatch, x, z, u, t)
    t > z[1] && latch(b, x, u) != (x[1] > 0.5, x[2] > 0.5, x[3] > 0.5)
end
function handle!(x, b::GateLatch, z, u, t)
    x[1], x[2], x[3] = latch(b, x, u)
    return nothing
end
function outputs!(y, ::GateLatch, x, z, u, t)
    y[1][1], y[1][2] = x[1] > 0.5, x[2] > 0.5
    return nothing
end

"""
A thyristor with a gate terminal: a current into the gate fires it.
"""
struct GateThyristor <: Enclosed
    forward_voltage::Float64
    resistance::Float64
    gate_voltage::Float64
    gate_resistance::Float64
    gate_shunt::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
    inside::GateLatch
end
function settings(::Type{<:GateThyristor})
    [
        Setting("trigger_current", :number, 0.02; unit = "A", POSITIVE...,
            help = "Current of the gate that fires the thyristor, without that of the resistor beside it"),
        Setting("gate_voltage", :number, 0.8; unit = "V", NONNEGATIVE...,
            help = "Voltage from which the gate takes a current"),
        Setting("gate_resistance", :number, 10.0; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of the gate above this voltage, may be 0"),
        Setting("gate_shunt", :number, 1e3; unit = "Ω", POSITIVE...,
            help = "Resistor from the gate to the cathode, beside the rest of the gate"),
        Setting("forward_voltage", :number, 1.0; unit = "V", NONNEGATIVE...,
            help = "Voltage from anode to cathode from which it conducts"),
        Setting("resistance", :number, 0.01; unit = "Ω", NONNEGATIVE...,
            help = "Resistance while it conducts, may be 0"),
        Setting("holding_current", :number, 0.0; unit = "A", NONNEGATIVE...,
            help = "Below this current it blocks. The rest of the current ends at once, so a coil in series then needs another path, such as the capacitor beside the thyristor. 0: it conducts until the current is zero"),
        Setting("latching_current", :number, 0.0; unit = "A", NONNEGATIVE...,
            help = "Current that has to be reached before the gate current ends, or the thyristor blocks again. Not below the holding current"),
        SNUBBER_SETTINGS...]
end
function about(::Type{<:GateThyristor})
    About("Thyristor with gate"; group = "Valves",
        help = "Blocks until a current into its gate fires it, and then conducts from anode to cathode without the gate, until its current is too small. The gate behaves like a diode to the cathode. Firing by a steep or a high voltage, the recovery time and the influence of the temperature are left out.",
        source = "STMicroelectronics, AN302 Thyristors and TRIACs: holding current. Idealized valves as for the other valves",
        symbol = "gate_thyristor")
end
terminals(::GateThyristor) = ["anode", "cathode", "gate"]
function parts(b::GateThyristor)
    q, holds = Assembly(b), b.inside.holding_current > 0
    voltmeter!(q, "voltage", 1, 2)
    add!(q, Circuits.diode("gate", 3, 2; r = b.gate_resistance, vf = b.gate_voltage))
    add!(q, Circuits.resistor("beside", 3, 2, b.gate_shunt))
    x = holds ? node!(q) : 2
    add!(q, Circuits.thyristor(
        "path", 1, x; gate = 1, r = b.resistance, vf = b.forward_voltage))
    holds && add!(q, Circuits.switch("holds", x, 2; gate = 2))
    if b.snubber_capacitance > 0
        s = node!(q)
        add!(q, Circuits.resistor("snubber", 1, s, b.snubber_resistance))
        add!(q, Circuits.capacitor("capacitor", s, 2, b.snubber_capacitance))
    end
    return q.list
end
function measures(b::GateThyristor)
    ["voltage" => (1, :v, "Voltage from anode to cathode"),
        "gate_current" => (
            2, :i, "Current of the gate, without that of the resistor beside it"),
        "current" => (
            at(b, "path"), :i,
            "Current from anode to cathode, without that of the capacitor beside")]
end

"""
A resistor at a given temperature.
"""
struct TemperatureResistor <: TerminalBlock
    resistance::Float64
    linear_coefficient::Float64
    quadratic_coefficient::Float64
    temperature::Float64
    nominal_temperature::Float64
    function TemperatureResistor(R, a, b, T, T0)
        1 + a * (T - T0) + b * (T - T0)^2 > 0 || refuse(TemperatureResistor,
            "at $T K its resistance would not be above 0.",
            "The coefficients hold only near the nominal temperature.")
        return new(R, a, b, T, T0)
    end
end
function settings(::Type{<:TemperatureResistor})
    [
        Setting("resistance", :number, 1e3; unit = "Ω", POSITIVE...,
            help = "Resistance at the nominal temperature"),
        Setting("linear_coefficient", :number, 0.0; unit = "1/K",
            help = "Relative change of the resistance per kelvin"),
        Setting("quadratic_coefficient", :number, 0.0; unit = "1/K²",
            help = "The same with the square of the difference"),
        Setting("temperature", :number, 300.15; unit = "K", POSITIVE...,
            help = "Temperature of the resistor. It stays the same during a run"),
        Setting("nominal_temperature", :number, 300.15; unit = "K", POSITIVE...,
            help = "Temperature at which the resistance was measured")]
end
function about(::Type{<:TemperatureResistor})
    About("Resistor with temperature"; group = "Passive parts",
        help = "A resistor whose value depends on a temperature that is given as a setting, by a linear and a quadratic coefficient.",
        source = "ngspice User's Manual, section 3.3.3, equation 14: R = R₀ (1 + a (T − T₀) + b (T − T₀)²)",
        symbol = "resistor")
end
terminals(::TemperatureResistor) = ["p", "n"]
function parts(b::TemperatureResistor)
    d = b.temperature - b.nominal_temperature
    return [Circuits.resistor("", 1, 2,
        b.resistance * (1 + b.linear_coefficient * d + b.quadratic_coefficient * d^2))]
end
