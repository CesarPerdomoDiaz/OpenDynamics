# An analog multiplier. A behaviour gives the product, and the stage behind it is that of the
# amplifiers.

"The product of two voltages, as a voltage."
struct VoltageProduct <: SignalBlock
    scale_voltage::Float64
end
function inports(::VoltageProduct)
    [Port("x_voltage"; unit = "V", help = "Voltage from x_p to x_n"),
        Port("y_voltage"; unit = "V", help = "Voltage from y_p to y_n")]
end
function outports(::VoltageProduct)
    [Port("product"; unit = "V", help = "The product, without bandwidth and limits")]
end
function outputs!(y, b::VoltageProduct, x, z, u, t)
    y[1][] = u[1][] * u[2][] / b.scale_voltage
    return nothing
end

"""
A multiplier for voltages of either sign.
"""
struct AnalogMultiplier <: Enclosed
    bandwidth::Float64
    input_resistance::Float64
    output_resistance::Float64
    supply::String
    highest_output::Float64
    lowest_output::Float64
    inside::VoltageProduct
end
function settings(::Type{<:AnalogMultiplier})
    [Setting("scale_voltage", :number, 10.0; unit = "V", POSITIVE...,
         help = "The output is the product of both input voltages divided by this");
     Setting("bandwidth", :number, 1e6; unit = "Hz", NONNEGATIVE...,
         help = "Frequency at which the output has fallen by 3 dB. 0: the output follows at once, and then it may not act back on the inputs without a capacitor or a coil in between");
     INPUT_RESISTANCE;
     Setting("output_resistance", :number, 10.0; unit = "Ω", NONNEGATIVE...,
         help = "Resistance in series with the output, may be 0");
     SUPPLY]
end
function about(::Type{<:AnalogMultiplier})
    About("Multiplier"; group = "Amplifiers",
        help = "Its output is the voltage from x_p to x_n times that from y_p to y_n, divided by a fixed voltage. Both may have either sign, and the output stays between the rails. Offset and errors of the scale are left out. If the supply is an ideal source, mark it as steady.",
        source = "Texas Instruments, MPY634 Wide Bandwidth Precision Analog Multiplier, SBFS017: transfer function",
        symbol = "analog_multiplier")
end
function terminals(b::AnalogMultiplier)
    ends = ["x_p", "x_n", "y_p", "y_n", "out"]
    return b.supply == "terminals" ? [ends; "p"; "n"] : ends
end
function parts(b::AnalogMultiplier)
    q, own = Assembly(b), b.supply == "terminals"
    p, n = own ? (6, 7) : (0, 0)
    add!(q, Circuits.resistor("input_x", 1, 2, b.input_resistance))
    add!(q, Circuits.resistor("input_y", 3, 4, b.input_resistance))
    high, low = own ? (copied!(q, "copy_p", p), copied!(q, "copy_n", n)) : (0, 0)
    m, y = node!(q), node!(q)
    add!(q, Circuits.source("product", m, 0; input = 1))
    add!(q, Circuits.resistor("stage", m, y, 1 / STAGE))
    b.bandwidth > 0 &&
        add!(q, Circuits.capacitor("pole", y, 0, STAGE / (2pi * b.bandwidth)))
    output_stage!(q, b, "", 5, y, p, n, high, low)
    return q.list
end
function measures(b::AnalogMultiplier)
    ["x_voltage" => (1, :v, "Voltage from x_p to x_n"),
        "y_voltage" => (2, :v, "Voltage from y_p to y_n"),
        "current" => (at(b, "current"), :i, "Current out of the terminal out")]
end
