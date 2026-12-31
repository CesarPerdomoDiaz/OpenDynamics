# Fuel cell and electrolyser: the same cell, once giving and once taking power.
#
# A reaction current j flows behind the charge layer of the electrodes. The voltage between j and
# the ideal voltage is the overvoltage n(j). The layer is a capacitor beside the reaction, so
# C·dn/dt = i − j. With j as the state nothing has to be solved, and the terminal current i acts
# on the voltage only through the state. The resistor is a part of the circuit, as for a battery.

const FARADAY = 96485.33212          # charge of a mole of electrons in A·s

"The reaction in a stack of cells."
abstract type HydrogenCell <: SignalBlock end
inports(::HydrogenCell) = [INTO]
feedthrough(::HydrogenCell) = [false]
# States: j, or what stands for it, and the charge that has reacted.
initial_continuous(::HydrogenCell) = [0.0, 0.0]
"1 if the reaction runs with the current into the positive terminal, −1 if against it."
function direction end
"From the first state: the current j, the overvoltage, and its slope over that state."
function reaction end
"The inverse of sinh, without the loss of digits for large negative numbers."
arsinh(q) = q < 0 ? -log(sqrt(q^2 + 1) - q) : log(q + sqrt(q^2 + 1))
"Overvoltage of the activation by the law of Butler and Volmer, and its slope over j."
function activation(b, j)
    b.activation_voltage * arsinh(j / 2b.exchange_current),
    b.activation_voltage / sqrt(j^2 + 4b.exchange_current^2)
end

function outputs!(y, b::HydrogenCell, x, z, u, t)
    j, over, _ = reaction(b, x[1])
    y[1][] = b.cells * (b.ideal_voltage + direction(b) * over)
    y[2][] = b.cells * j / 2FARADAY
    return nothing
end
function derivatives!(dx, b::HydrogenCell, x, z, u, t)
    j, _, slope = reaction(b, x[1])
    dx[1] = (direction(b) * u[1][] - j) / (b.layer_capacitance * slope)
    dx[2] = j
    return nothing
end
"""
Counts as stored: the free energy of the hydrogen since the start, and the energy of the layer.
What the overvoltage takes is heat. The heat that the reaction itself takes up or gives off
because of its entropy is not part of it.
"""
function balance(b::HydrogenCell, x, z, u, t)
    j, over, _ = reaction(b, x[1])
    v = b.ideal_voltage + direction(b) * over
    return (; supplied = b.cells * v * u[1][], lost = b.cells * over * j,
        stored = b.cells * (b.layer_capacitance * v^2 / 2 +
                  direction(b) * b.ideal_voltage * x[2]))
end

function cell_settings(; ideal, activation, exchange, resistance, layer, cells)
    [Setting("cells", :whole, cells; help = "Cells in a row", smallest = 1, largest = 1e6),
        Setting("ideal_voltage", :number, ideal; unit = "V",
            help = "Voltage of a cell without any losses. For hydrogen and oxygen at 25 °C and standard pressure it is 1.229 V",
            POSITIVE...),
        Setting("activation_voltage", :number, activation; unit = "V",
            help = "Slope of the overvoltage over the logarithm of a large current",
            POSITIVE...),
        Setting("exchange_current", :number, exchange; unit = "A",
            help = "Current from which on the overvoltage grows with the logarithm",
            POSITIVE...),
        Setting("resistance", :number, resistance; unit = "Ω",
            help = "Resistance of a cell, may be 0", NONNEGATIVE...),
        Setting("layer_capacitance", :number, layer; unit = "F",
            help = "Capacitance of the charge layer of a cell", POSITIVE...),
        Setting("one_way", :flag, true;
            help = "An ideal diode in series keeps the current from flowing back")]
end

struct FuelReaction <: HydrogenCell
    cells::Int
    ideal_voltage::Float64
    activation_voltage::Float64
    exchange_current::Float64
    layer_capacitance::Float64
    limiting_current::Float64
    concentration_voltage::Float64
end
function outports(::FuelReaction)
    [INNER, Port("hydrogen"; unit = "mol/s", help = "Hydrogen that the reaction uses")]
end
direction(::FuelReaction) = -1
# The state is w = −limit · ln(1 − j / limit). It is nearly j for small currents, and no step of a
# solver can go beyond the limit.
function reaction(b::FuelReaction, w)
    limit = b.limiting_current
    j = -limit * expm1(-w / limit)
    over, slope = activation(b, j)
    return j, over + b.concentration_voltage * w / limit,
    slope * exp(-w / limit) + b.concentration_voltage / limit
end

"""
A stack of fuel cells.
"""
struct FuelCell <: Enclosed
    resistance::Float64
    one_way::Bool
    inside::FuelReaction
end
function settings(::Type{<:FuelCell})
    [cell_settings(; ideal = 1.2, activation = 0.05, exchange = 0.05, resistance = 2e-3,
         layer = 2.0, cells = 50);
     Setting("limiting_current", :number, 100.0; unit = "A",
         help = "Largest lasting current, because no more gas reaches the electrodes",
         POSITIVE...);
     Setting("concentration_voltage", :number, 0.03; unit = "V",
         help = "How the voltage falls near this current: by this times −ln(1 − i / limit)",
         POSITIVE...)]
end
function about(::Type{<:FuelCell})
    About("Fuel cell"; group = "Sources",
        help = "A stack of hydrogen fuel cells at a fixed temperature and pressure, with the losses of activation, resistance and gas supply, and the charge layer that holds the voltage for a moment.",
        source = "U.S. Department of Energy, Fuel Cell Handbook, seventh edition (2004), equations 2-20 and 2-29. V. Liso and others, Energies 11 (2018) 3273, equation 31: activation also for small currents",
        symbol = "fuel_cell")
end
terminals(::FuelCell) = ["p", "n"]
function parts(b::FuelCell)
    cell_parts(b.inside.cells * b.resistance; way = b.one_way ? :out : :both)
end
measures(::FuelCell) = CELL_MEASURES

struct SplittingReaction <: HydrogenCell
    cells::Int
    ideal_voltage::Float64
    activation_voltage::Float64
    exchange_current::Float64
    layer_capacitance::Float64
end
function outports(::SplittingReaction)
    [INNER, Port("hydrogen"; unit = "mol/s", help = "Hydrogen that the reaction makes")]
end
direction(::SplittingReaction) = 1
function reaction(b::SplittingReaction, j)
    over, slope = activation(b, j)
    return j, over, slope
end

"""
A stack of cells that split water.
"""
struct Electrolyser <: Enclosed
    resistance::Float64
    one_way::Bool
    inside::SplittingReaction
end
function settings(::Type{<:Electrolyser})
    cell_settings(; ideal = 1.2, activation = 0.06, exchange = 0.01, resistance = 2e-3,
        layer = 5.0, cells = 20)
end
function about(::Type{<:Electrolyser})
    About("Electrolyser"; group = "Storage",
        help = "A stack of cells that make hydrogen from water, at a fixed temperature and pressure, with the losses of activation and resistance, and the charge layer.",
        source = "V. Liso and others, Modelling and Experimental Analysis of a Polymer Electrolyte Membrane Water Electrolysis Cell at Different Operating Temperatures, Energies 11 (2018) 3273, equations 27 to 36",
        symbol = "electrolyser")
end
terminals(::Electrolyser) = ["p", "n"]
function parts(b::Electrolyser)
    cell_parts(b.inside.cells * b.resistance; way = b.one_way ? :in : :both)
end
measures(::Electrolyser) = CELL_MEASURES
