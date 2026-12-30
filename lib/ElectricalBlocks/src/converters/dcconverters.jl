# Converters from one direct voltage to another, with their coil and output capacitor.

"""
A buck, boost or buck-boost converter with coil and output capacitor.
"""
struct DCConverter <: TerminalBlock
    kind::String
    second::String
    inductance::Float64
    coil_resistance::Float64
    capacitance::Float64
    capacitor_resistance::Float64
    start_current::Float64
    start_voltage::Float64
    valve::String
    resistance::Float64
    forward_voltage::Float64
    diode_voltage::Float64
    diode_resistance::Float64
    snubber_capacitance::Float64
    snubber_resistance::Float64
    function DCConverter(kind, given...)
        b = new(kind, given...)
        check_valve(DCConverter, b.valve, b.forward_voltage)
        return b
    end
end
function settings(::Type{<:DCConverter})
    [Setting("kind", :choice, "buck"; options = ["buck", "boost", "buck-boost"],
         help = "Buck: lowers the voltage. Boost: raises it. Buck-boost: both, and the output is negative");
     Setting("second", :choice, "diode"; options = ["diode", "valve"],
         help = "What carries the current of the coil while the first valve is off. A diode: power flows from in to out. A valve: power flows in both directions");
     Setting("inductance", :number, 1e-4; unit = "H", help = "Inductance of the coil",
         POSITIVE...);
     Setting("coil_resistance", :number, 0.0; unit = "Ω",
         help = "Resistance of the coil, may be 0", NONNEGATIVE...);
     Setting("capacitance", :number, 1e-4; unit = "F",
         help = "Capacitance at the output", POSITIVE...);
     Setting("capacitor_resistance", :number, 0.0; unit = "Ω",
         help = "Resistance in series with the capacitor, may be 0", NONNEGATIVE...);
     Setting("start_current", :number, 0.0; unit = "A",
         help = "Current of the coil at the start, positive when power flows from in to out");
     Setting("start_voltage", :number, 0.0; unit = "V",
         help = "Voltage of the capacitor at the start, negative for a buck-boost converter");
     BRIDGE_SETTINGS]
end
function about(::Type{<:DCConverter})
    About("DC converter"; group = "Converters",
        help = "A buck, boost or buck-boost converter with its coil and output capacitor. Input and output share the terminal n. The supply is not part of it.",
        source = "R. W. Erickson, D. Maksimović, Fundamentals of Power Electronics: steady state, and chapter 5 for interrupted current; N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 7",
        symbol = "dc_converter")
end
terminals(::DCConverter) = ["in", "n", "out"]
function inports(b::DCConverter)
    b.second == "diode" && return [GATE]
    return [gates(2,
        b.kind == "boost" ?
        "Valve at the output, valve at n that charges the coil. On above one half" :
        "Valve at the input that charges the coil, second valve. On above one half")]
end
function assembly(b::DCConverter)
    q, two = Assembly(b), b.second == "valve"
    voltmeter!(q, "output_voltage", 3, 2)
    x = node!(q)              # between the two valves
    coil!(a, to) = impedance!(
        q, "coil", a, b.coil_resistance, b.inductance; to, b.start_current)
    # the second valve lies from p to n, and a diode in its place conducts from n to p
    second!(p, n, gate) = two ? valve!(q, b, "second", p, n, gate) :
                          diode!(q, b, "second", n, p)
    if b.kind == "buck"
        valve!(q, b, "first", 1, x, 1)
        second!(x, 2, 2)
        coil!(x, 3)
    elseif b.kind == "boost"
        second!(3, x, 1)
        valve!(q, b, "first", x, 2, two ? 2 : 1)
        coil!(1, x)
    else
        valve!(q, b, "first", 1, x, 1)
        second!(x, 3, 2)
        coil!(x, 2)
    end
    r = impedance!(q, "capacitor", 3, b.capacitor_resistance, 0.0)
    add!(q, Circuits.capacitor("capacitor", r, 2, b.capacitance; x0 = b.start_voltage))
    return q
end
parts(b::DCConverter) = assembly(b).list
function measures(b::DCConverter)
    ["output_voltage" => (1, :v, "Voltage from out to n"),
        "coil_current" => (at(b, "coil"), :i,
            "Current of the coil, positive when power flows from in to out"),
        "capacitor_voltage" => (at(b, "capacitor"), :v,
            "Voltage of the capacitor without its resistance")]
end
