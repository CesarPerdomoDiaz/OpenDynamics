# Valves with their diodes, alone and as bridges.

"""
An IGBT, a MOSFET or a GTO as an ideal valve: open, or a voltage and a resistance.
"""
struct GatedValve <: TerminalBlock
    valve::String
    resistance::Float64
    forward_voltage::Float64
    diode_voltage::Float64
    diode_resistance::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
    function GatedValve(valve, r, v, more...)
        (check_valve(GatedValve, valve, v); new(valve, r, v, more...))
    end
end
settings(::Type{<:GatedValve}) = BRIDGE_SETTINGS
function about(::Type{<:GatedValve})
    About("IGBT, MOSFET or GTO"; group = "Valves",
        help = "A valve that its gate turns on and off. It conducts while the gate is on, so the gate of a GTO stays on as long as it should conduct. All of it is lossless until a voltage or a resistance is set.",
        source = VALVE_SOURCE, symbol = "gated_valve")
end
terminals(::GatedValve) = ["p", "n"]
inports(::GatedValve) = [GATE]
function assembly(b::GatedValve)
    q = Assembly(b)
    voltmeter!(q, "voltage", 1, 2)
    valve!(q, b, "valve", ammeter!(q, "current", 1), 2, 1)
    return q
end
parts(b::GatedValve) = assembly(b).list
function measures(::GatedValve)
    ["voltage" => (1, :v, "Voltage from p to n"),
        "current" => (2, :i, "Current into p, with that of diode and snubber")]
end

"""
Two valves in a row between the rails, with the output between them.
"""
struct HalfBridge <: TerminalBlock
    valve::String
    resistance::Float64
    forward_voltage::Float64
    diode_voltage::Float64
    diode_resistance::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
    function HalfBridge(valve, r, v, more...)
        (check_valve(HalfBridge, valve, v); new(valve, r, v, more...))
    end
end
settings(::Type{<:HalfBridge}) = BRIDGE_SETTINGS
function about(::Type{<:HalfBridge})
    About("Half bridge"; group = "Bridges",
        help = "Two valves between the rails p and n, with the output between them. Current can flow in both directions, the voltage has one sign: a chopper for two quadrants. If both gates are on, the supply is shorted.",
        source = "N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 7 and the one on inverters",
        symbol = "half_bridge")
end
terminals(::HalfBridge) = ["p", "n", "out"]
inports(::HalfBridge) = [gates(2, "Upper valve, lower valve. On above one half")]
function assembly(b::HalfBridge)
    q = Assembly(b)
    voltmeter!(q, "voltage", 3, 2)
    out = ammeter_to!(q, "current", 3)
    valve!(q, b, "upper", 1, out, 1)
    valve!(q, b, "lower", out, 2, 2)
    return q
end
parts(b::HalfBridge) = assembly(b).list
function measures(::HalfBridge)
    ["voltage" => (1, :v, "Voltage from out to n"),
        "current" => (2, :i, "Current out of the terminal out")]
end

"""
Two half bridges on the same rails, with the load between their outputs.
"""
struct FullBridge <: TerminalBlock
    valve::String
    resistance::Float64
    forward_voltage::Float64
    diode_voltage::Float64
    diode_resistance::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
    function FullBridge(valve, r, v, more...)
        (check_valve(FullBridge, valve, v); new(valve, r, v, more...))
    end
end
settings(::Type{<:FullBridge}) = BRIDGE_SETTINGS
function about(::Type{<:FullBridge})
    About("Full bridge"; group = "Bridges",
        help = "Four valves between the rails p and n, with the load between a and b. Voltage and current can have both signs: a chopper for four quadrants, or an inverter for one phase.",
        source = "N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 7 and the one on inverters",
        symbol = "full_bridge")
end
terminals(::FullBridge) = ["p", "n", "a", "b"]
function inports(::FullBridge)
    [gates(4, "Upper and lower valve of a, upper and lower valve of b. On above one half")]
end
function assembly(b::FullBridge)
    q = Assembly(b)
    voltmeter!(q, "voltage", 3, 4)
    a = ammeter_to!(q, "current", 3)
    valve!(q, b, "upper_a", 1, a, 1)
    valve!(q, b, "lower_a", a, 2, 2)
    valve!(q, b, "upper_b", 1, 4, 3)
    valve!(q, b, "lower_b", 4, 2, 4)
    return q
end
parts(b::FullBridge) = assembly(b).list
function measures(::FullBridge)
    ["voltage" => (1, :v, "Voltage from a to b"),
        "current" => (2, :i, "Current out of the terminal a and back into b")]
end

"""
Two valves and two diodes: the current keeps its direction, the voltage can have both signs.
"""
struct AsymmetricBridge <: TerminalBlock
    valve::String
    resistance::Float64
    forward_voltage::Float64
    diode_voltage::Float64
    diode_resistance::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
    function AsymmetricBridge(valve, r, v, more...)
        check_valve(AsymmetricBridge, valve, v)
        return new(valve, r, v, more...)
    end
end
settings(::Type{<:AsymmetricBridge}) = BRIDGE_SETTINGS
function about(::Type{<:AsymmetricBridge})
    About("Asymmetric half bridge"; group = "Bridges",
        help = "One valve leads from p to a, the other from b to n, and two diodes return the current to the supply. Current flows only from a through the load to b, the voltage can have both signs: a chopper for two quadrants.",
        source = "R. W. Erickson, D. Maksimović, Fundamentals of Power Electronics: converters with two transistors",
        symbol = "asymmetric_bridge")
end
terminals(::AsymmetricBridge) = ["p", "n", "a", "b"]
function inports(::AsymmetricBridge)
    [gates(2, "Valve from p to a, valve from b to n. On above one half")]
end
function assembly(b::AsymmetricBridge)
    q = Assembly(b)
    voltmeter!(q, "voltage", 3, 4)
    a = ammeter_to!(q, "current", 3)
    valve!(q, b, "upper", 1, a, 1)
    valve!(q, b, "lower", 4, 2, 2)
    diode!(q, b, "lower_return", 2, a)
    diode!(q, b, "upper_return", 4, 1)
    return q
end
parts(b::AsymmetricBridge) = assembly(b).list
function measures(::AsymmetricBridge)
    ["voltage" => (1, :v, "Voltage from a to b"),
        "current" => (2, :i, "Current out of the terminal a and back into b")]
end

"""
One valve and one diode between the rails, with the output between them.
"""
struct OneQuadrantChopper <: TerminalBlock
    quadrant::String
    valve::String
    resistance::Float64
    forward_voltage::Float64
    diode_voltage::Float64
    diode_resistance::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
    function OneQuadrantChopper(quadrant, valve, r, v, more...)
        check_valve(OneQuadrantChopper, valve, v)
        return new(quadrant, valve, r, v, more...)
    end
end
function settings(::Type{<:OneQuadrantChopper})
    [Setting("quadrant", :choice, "first"; options = ["first", "second"],
         help = "First: the valve leads from p to the output and drives a current into the load. Second: it leads from the output to n, and the load returns energy to p");
     BRIDGE_SETTINGS]
end
function about(::Type{<:OneQuadrantChopper})
    About("Chopper for one quadrant"; group = "Bridges",
        help = "One valve and one diode between the rails p and n, with the output between them. For one quadrant only, choose a GTO: the diode beside another valve lets a load with a higher voltage than the supply feed back.",
        source = "N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 7",
        symbol = "chopper")
end
terminals(::OneQuadrantChopper) = ["p", "n", "out"]
inports(::OneQuadrantChopper) = [GATE]
function assembly(b::OneQuadrantChopper)
    q = Assembly(b)
    voltmeter!(q, "voltage", 3, 2)
    out = ammeter_to!(q, "current", 3)
    if b.quadrant == "first"
        valve!(q, b, "valve", 1, out, 1)
        diode!(q, b, "freewheel", 2, out)
    else
        valve!(q, b, "valve", out, 2, 1)
        diode!(q, b, "return", out, 1)
    end
    return q
end
parts(b::OneQuadrantChopper) = assembly(b).list
function measures(::OneQuadrantChopper)
    ["voltage" => (1, :v, "Voltage from out to n"),
        "current" => (2, :i, "Current out of the terminal out")]
end
