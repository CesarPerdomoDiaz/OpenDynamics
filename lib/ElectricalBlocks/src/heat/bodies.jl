# Heat in bodies and through walls. The temperature is a potential against the absolute zero, node 0,
# and the heat flow goes through the parts like a current. A heat capacity is then a capacitor.

const HEAT_DOCS = "documentation of the Modelica Standard Library 4.0.0 (Modelica Association, BSD licence), Thermal.HeatTransfer.Components"
const KUENZI = "R. Künzi, Thermal Design of Power Electronic Circuits, CERN-2015-003, arXiv:1607.01578 (CC BY 4.0)"
const START_TEMPERATURE = Setting("start_temperature", :number, 300.0; unit = "K",
    help = "Temperature at the start", NONNEGATIVE...)

"""
A body with one temperature that stores heat.
"""
struct HeatCapacity <: TerminalBlock
    heat_capacity::Float64
    start_temperature::Float64
end
function settings(::Type{<:HeatCapacity})
    [
        Setting("heat_capacity", :number, 100.0; unit = "J/K",
            help = "Heat for one kelvin: the mass times the specific heat of its material",
            POSITIVE...),
        START_TEMPERATURE]
end
function about(::Type{<:HeatCapacity})
    About("Heat capacity"; group = "Heat",
        help = "A body that stores heat and has the same temperature everywhere.",
        source = "C·dT/dt = heat flow into the body, with C = mass · specific heat: $HEAT_DOCS, HeatCapacitor",
        symbol = "heat_capacity")
end
terminals(::HeatCapacity) = ["a"]
kinds(::HeatCapacity) = [:heat]
function parts(b::HeatCapacity)
    [Circuits.capacitor("", 1, 0, b.heat_capacity; x0 = b.start_temperature)]
end
function measures(::HeatCapacity)
    ["temperature" => (1, :temperature, "Temperature, from the absolute zero"),
        "heat_flow" => (1, :heat, "Heat flow into the body")]
end

"""
Something that heat passes through: a joint with a known resistance, a flat wall, or a surface
with air or a liquid on the other side.
"""
struct HeatResistance <: TerminalBlock
    given_by::String
    resistance::Float64
    area::Float64
    thickness::Float64
    conductivity::Float64
    coefficient::Float64
end
function settings(::Type{<:HeatResistance})
    [
        Setting("given_by", :choice, "value"; options = ["value", "wall", "surface"],
            help = "Value: the resistance itself. Wall: thickness / (conductivity · area). Surface: 1 / (coefficient · area). Settings that are not needed have no effect"),
        Setting("resistance", :number, 1.0; unit = "K/W",
            help = "Difference of the temperatures per heat flow, for \"value\"", POSITIVE...),
        Setting("area", :number, 0.01; unit = "m²",
            help = "Area that the heat passes, for \"wall\" and \"surface\"", POSITIVE...),
        Setting("thickness", :number, 0.01; unit = "m", help = "Thickness of the wall",
            POSITIVE...),
        Setting("conductivity", :number, 1.0; unit = "W/(m·K)",
            help = "Conductivity of the material of the wall", POSITIVE...),
        Setting("coefficient", :number, 10.0; unit = "W/(m²·K)",
            help = "Heat flow from the surface per area and kelvin", POSITIVE...)]
end
function about(::Type{<:HeatResistance})
    About("Resistance to heat"; group = "Heat",
        help = "The heat flow is proportional to the difference of the temperatures. The resistance is given directly, or follows from a flat wall or from a surface in air or in a liquid.",
        source = "Wall: $KUENZI, equation 10. Surface: $HEAT_DOCS, Convection",
        symbol = "heat_resistance")
end
"The resistance in K/W, however it is given."
function resistance(b::HeatResistance)
    b.given_by == "wall" && return b.thickness / (b.conductivity * b.area)
    b.given_by == "surface" && return 1 / (b.coefficient * b.area)
    return b.resistance
end
terminals(::HeatResistance) = ["a", "b"]
kinds(::HeatResistance) = [:heat, :heat]
parts(b::HeatResistance) = [Circuits.resistor("", 1, 2, resistance(b))]
function measures(::HeatResistance)
    ["difference" => (1, :temperature, "Temperature of a less that of b"),
        "heat_flow" => (1, :heat, "Heat flow from a to b")]
end

# ---------------------------------------------------------------- ladders

function check_ladder(T, first_, second, names)
    length(first_) == length(second) >= 1 ||
        refuse(T, "\"$(names[1])\" and \"$(names[2])\" need the same number of values, at least one.")
end
const LADDER_RESISTANCES = Setting(
    "resistances", :numbers, [0.05, 0.1, 0.2, 0.1]; unit = "K/W",
    help = "Resistance of each stage, from the junction to the case", POSITIVE...)

"""
A row of layers between a chip and its case, each with a heat capacity and a resistance.
"""
struct CauerLadder <: TerminalBlock
    resistances::Vector{Float64}
    heat_capacities::Vector{Float64}
    start_temperature::Float64
    function CauerLadder(R, C, start)
        check_ladder(CauerLadder, R, C, ("resistances", "heat_capacities"))
        return new(R, C, start)
    end
end
function settings(::Type{<:CauerLadder})
    [LADDER_RESISTANCES,
        Setting("heat_capacities", :numbers, [0.02, 0.1, 0.5, 2.0]; unit = "J/K",
            help = "Heat capacity of each layer, from the junction to the case. Each comes before the resistance of the same number",
            POSITIVE...),
        START_TEMPERATURE]
end
function about(::Type{<:CauerLadder})
    About("Layers of a chip (Cauer)"; group = "Heat",
        help = "The way of the heat from a chip to its case, layer by layer. Every node is a real place, so ladders can be joined to others and to a heat sink.",
        source = "$KUENZI, section 3.3, figure 9", symbol = "cauer_ladder")
end
terminals(::CauerLadder) = ["junction", "case"]
kinds(::CauerLadder) = [:heat, :heat]
function parts(b::CauerLadder)
    n = length(b.resistances)
    node(k) = k == 1 ? 1 : k > n ? 2 : k + 1
    return [[Circuits.capacitor("layer$k", node(k), 0, C; x0 = b.start_temperature)
             for (k, C) in enumerate(b.heat_capacities)];
            [Circuits.resistor("resistance$k", node(k), node(k + 1), R)
             for (k, R) in enumerate(b.resistances)]]
end
function measures(b::CauerLadder)
    n = length(b.resistances)
    return ["temperature" => (1, :temperature, "Temperature of the junction"),
        "layers" => (collect(1:n), :temperature, "Temperature of each layer"),
        "heat_flow" => (2n, :heat, "Heat flow into the case")]
end

"""
The way of the heat from a chip to its case as data sheets give it: a sum of exponentials.
"""
struct FosterLadder <: TerminalBlock
    resistances::Vector{Float64}
    time_constants::Vector{Float64}
    function FosterLadder(R, tau)
        check_ladder(FosterLadder, R, tau, ("resistances", "time_constants"))
        return new(R, tau)
    end
end
function settings(::Type{<:FosterLadder})
    [LADDER_RESISTANCES,
        Setting("time_constants", :numbers, [0.001, 0.01, 0.1, 0.5]; unit = "s",
            help = "Time constant of each stage, as in the data sheet", POSITIVE...)]
end
function about(::Type{<:FosterLadder})
    About("Layers of a chip (Foster)"; group = "Heat",
        help = "The way of the heat from a chip to its case, from the resistances and time constants of a data sheet. Its inner nodes are no places. All heat arrives at the case at once, so with a heat sink behind it the case warms up too early; layers (Cauer) do not have this fault. Junction and case have the same temperature at the start.",
        source = "$KUENZI, section 3.3, figure 10 and equation 8", symbol = "foster_ladder")
end
terminals(::FosterLadder) = ["junction", "case"]
kinds(::FosterLadder) = [:heat, :heat]
function parts(b::FosterLadder)
    q, n = Assembly(b), length(b.resistances)
    voltmeter!(q, "difference", 1, 2)
    voltmeter!(q, "temperature", 1, 0)
    a = ammeter!(q, "heat_flow", 1)
    for (k, (R, tau)) in enumerate(zip(b.resistances, b.time_constants))
        next = k == n ? 2 : node!(q)
        add!(q, Circuits.resistor("resistance$k", a, next, R))
        add!(q, Circuits.capacitor("stage$k", a, next, tau / R))
        a = next
    end
    return q.list
end
function measures(::FosterLadder)
    ["temperature" => (2, :temperature, "Temperature of the junction"),
        "difference" =>
            (1, :temperature, "Temperature of the junction less that of the case"),
        "heat_flow" => (3, :heat, "Heat flow into the junction, the same as into the case")]
end

# ---------------------------------------------------------------- sources

"""
Heat that flows into a body, whatever its temperature.
"""
struct HeatSource <: TerminalBlock end
function about(::Type{<:HeatSource})
    About("Source of heat"; group = "Heat",
        help = "The input is the heat flow into the terminal, such as the losses of a machine that are known as a signal.",
        source = "Definition: heat flow = input", symbol = "heat_source")
end
terminals(::HeatSource) = ["a"]
kinds(::HeatSource) = [:heat]
function inports(::HeatSource)
    [Port("heat_flow"; unit = "W", help = "Heat flow into the terminal")]
end
parts(::HeatSource) = [Circuits.currentsource("", 0, 1; input = 1)]
measures(::HeatSource) = ["heat_flow" => (1, :heat, "Heat flow into the terminal")]

const STEADY = Setting("steady", :flag, false;
    help = "The input changes only in steps. Only then may the source be joined directly to something that stores energy")

"""
Surroundings so large that their temperature does not depend on the heat they take.
"""
struct TemperatureSource <: TerminalBlock
    steady::Bool
end
settings(::Type{<:TemperatureSource}) = [STEADY]
function about(::Type{<:TemperatureSource})
    About("Surroundings"; group = "Heat",
        help = "Air, water or anything else whose temperature is the input, however much heat it takes.",
        source = "Definition: temperature = input", symbol = "temperature_source")
end
terminals(::TemperatureSource) = ["a"]
kinds(::TemperatureSource) = [:heat]
function inports(::TemperatureSource)
    [Port("temperature"; unit = "K", help = "Temperature of the surroundings")]
end
parts(::TemperatureSource) = [Circuits.source("", 1, 0; input = 1)]
steady(b::TemperatureSource) = b.steady ? [1] : Int[]
function measures(::TemperatureSource)
    ["heat_flow" => (1, :heat, "Heat flow into the surroundings")]
end
