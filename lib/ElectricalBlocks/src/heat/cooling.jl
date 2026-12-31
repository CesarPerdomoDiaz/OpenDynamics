# Heat sinks, and a resistor that warms something.

"The value at s of the straight lines through the points. It stays the same beyond both ends."
function between(places, values, s)
    s <= places[1] && return values[1] + zero(s)
    s >= places[end] && return values[end] + zero(s)
    k = 1
    while k < length(places) - 1 && s >= places[k + 1]
        k += 1
    end
    return values[k] +
           (values[k + 1] - values[k]) * (s - places[k]) / (places[k + 1] - places[k])
end

const COOLING = "Still air: the heat per kelvin grows with the fourth root of the difference as long as the air flows smoothly, as in the formula of Churchill and Chu for an upright plate, printed under \"Nusselt number\" in Wikipedia. Moving air: the resistance as a table over the speed, as data sheets give it"
const COOLING_SETTINGS = [
    Setting("cooling", :choice, "still air"; options = ["still air", "fan"],
        help = "Still air: the warm air rises by itself. Fan: the speed of the air is an input"),
    Setting("resistance", :number, 1.0; unit = "K/W",
        help = "Resistance from the sink to still air at the difference \"rated_difference\"",
        POSITIVE...),
    Setting("rated_difference", :number, 50.0; unit = "K",
        help = "Difference between sink and air at which \"resistance\" holds",
        POSITIVE...),
    Setting("exponent", :number, 0.25;
        help = "The heat per kelvin grows with this power of the difference. A quarter for smooth flow, 0 for a constant resistance",
        FRACTION...),
    Setting("air_speeds", :numbers, [0.0, 1.0, 2.0, 5.0]; unit = "m/s",
        help = "Speeds of the air in the table for \"fan\", in rising order", NONNEGATIVE...),
    Setting("fan_resistances", :numbers, [1.0, 0.6, 0.4, 0.25]; unit = "K/W",
        help = "Resistance from the sink to the air at each speed", POSITIVE...)]
function check_speeds(T, speeds, R)
    length(speeds) >= 2 && issorted(speeds) && allunique(speeds) || refuse(T,
        "\"air_speeds\" needs at least two numbers, each one larger than the one before.")
    length(speeds) == length(R) ||
        refuse(T, "\"fan_resistances\" needs one number for each of the $(length(speeds)) speeds.")
end

"The heat that a sink gives to the air. It is what a heat sink does beyond its circuit."
struct SinkCooling <: SignalBlock
    cooling::String
    resistance::Float64
    rated_difference::Float64
    exponent::Float64
    air_speeds::Vector{Float64}
    fan_resistances::Vector{Float64}
    function SinkCooling(cooling, R, rated, exponent, speeds, fan)
        check_speeds(SinkCooling, speeds, fan)
        return new(cooling, R, rated, exponent, speeds, fan)
    end
end
settings(::Type{<:SinkCooling}) = COOLING_SETTINGS
function about(::Type{<:SinkCooling})
    About("Cooling of a heat sink"; group = "Heat",
        help = "The heat flow from a sink into still or moving air.", source = COOLING)
end
fan(b) = b.cooling == "fan"
const AIR = [Port("air_temperature"; unit = "K", help = "Temperature of the air"),
    Port("air_speed"; unit = "m/s", help = "Speed of the air at the sink")]
air_ports(b) = fan(b) ? AIR : AIR[1:1]
function inports(b::SinkCooling)
    return [Port("temperature"; unit = "K", help = "Temperature of the sink"); air_ports(b)]
end
function outports(::SinkCooling)
    [Port("heat_flow"; unit = "W", help = "Heat flow from the sink into the air")]
end
function outputs!(y, b::SinkCooling, x, z, u, t)
    d = u[1][] - u[2][]
    y[1][] = fan(b) ? d / between(b.air_speeds, b.fan_resistances, u[3][]) :
             d / b.resistance * (abs(d) / b.rated_difference)^b.exponent
    return nothing
end
# Nothing happens at a corner of the table, but the solver should not step over it.
condition_count(b::SinkCooling) = fan(b) ? 1 : 0
function conditions!(on, b::SinkCooling, x, z, u, t)
    fan(b) && (on[1] = isodd(count(<=(u[3][]), b.air_speeds)))
    return nothing
end

"""
A body of metal with fins that gives heat to still air or to the air of a fan.
"""
struct HeatSink <: TerminalBlock
    heat_capacity::Float64
    start_temperature::Float64
    cooling::String
    resistance::Float64
    rated_difference::Float64
    exponent::Float64
    air_speeds::Vector{Float64}
    fan_resistances::Vector{Float64}
    function HeatSink(C, start, cooling, R, rated, exponent, speeds, fan)
        check_speeds(HeatSink, speeds, fan)
        return new(C, start, cooling, R, rated, exponent, speeds, fan)
    end
end
function settings(::Type{<:HeatSink})
    [Setting("heat_capacity", :number, 200.0; unit = "J/K", help = "Heat for one kelvin",
         POSITIVE...);
     START_TEMPERATURE; COOLING_SETTINGS]
end
function about(::Type{<:HeatSink})
    About("Heat sink"; group = "Heat",
        help = "Stores heat and gives it to the air, still or moved by a fan. The temperature of the air is an input. What the air of a closed box takes up is the output \"heat_flow\", for a source of heat at that box.",
        source = COOLING, symbol = "heat_sink")
end
terminals(::HeatSink) = ["a"]
kinds(::HeatSink) = [:heat]
inports(b::HeatSink) = air_ports(b)
function behaviour(b::HeatSink)
    SinkCooling(b.cooling, b.resistance, b.rated_difference, b.exponent, b.air_speeds,
        b.fan_resistances)
end
function parts(b::HeatSink)
    [Circuits.capacitor("body", 1, 0, b.heat_capacity; x0 = b.start_temperature),
        Circuits.currentsource("cooling", 1, 0; input = length(inports(b)) + 1)]
end
function measures(::HeatSink)
    ["temperature" => (1, :temperature, "Temperature of the sink")]
end

# ---------------------------------------------------------------- a resistor that warms something

"The power that a resistor turns into heat."
struct JouleHeat <: SignalBlock
    resistance::Float64
end
const HEATING_RESISTANCE = Setting("resistance", :number, 10.0; unit = "Ω",
    help = "Voltage per current. It does not change with the temperature", POSITIVE...)
settings(::Type{<:JouleHeat}) = [HEATING_RESISTANCE]
function about(::Type{<:JouleHeat})
    About("Heat of a resistor"; group = "Heat", help = "Resistance times current squared.",
        source = "Joule's law, P = R·i²")
end
inports(::JouleHeat) = [Port("current"; unit = "A", help = "Current of the resistor")]
function outports(::JouleHeat)
    [Port("heat_flow"; unit = "W", help = "Heat flow out of the resistor")]
end
outputs!(y, b::JouleHeat, x, z, u, t) = (y[1][] = b.resistance * u[1][]^2; nothing)

"""
A resistor whose loss warms what is joined to its terminal for heat.
"""
struct HeatingResistor <: TerminalBlock
    resistance::Float64
end
settings(::Type{<:HeatingResistor}) = [HEATING_RESISTANCE]
function about(::Type{<:HeatingResistor})
    About("Resistor with heat"; group = "Heat",
        help = "A resistor whose loss flows out of its terminal \"heat\" as heat. It stores none itself; join a heat capacity for that.",
        source = "Ohm's law, v = R·i, and Joule's law, P = R·i²", symbol = "heating_resistor")
end
terminals(::HeatingResistor) = ["p", "n", "heat"]
kinds(::HeatingResistor) = [:electric, :electric, :heat]
behaviour(b::HeatingResistor) = JouleHeat(b.resistance)
function parts(b::HeatingResistor)
    [Circuits.resistor("resistor", 1, 2, b.resistance),
        Circuits.currentsource("loss", 0, 3; input = 1)]
end
function measures(::HeatingResistor)
    [
        "voltage" => (1, :v, "Voltage from p to n"), "current" =>
            (1, :i, "Current from p to n")]
end
