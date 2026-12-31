# A constant supply with one terminal, and a busbar.

"A constant voltage."
struct RailVoltage <: SignalBlock
    voltage::Float64
end
function outports(::RailVoltage)
    [Port("rail_voltage"; unit = "V", help = "The voltage that was set")]
end
outputs!(y, b::RailVoltage, x, z, u, t) = (y[1][] = b.voltage; nothing)

"""
A constant voltage from the reference, with one terminal.
"""
struct SupplyRail <: Enclosed
    inside::RailVoltage
end
function settings(::Type{<:SupplyRail})
    [Setting("voltage", :number, 5.0; unit = "V",
        help = "Voltage of the rail from the reference, below 0 for a negative one")]
end
function about(::Type{<:SupplyRail})
    About("Supply rail"; group = "Sources",
        help = "Holds its terminal at a constant voltage from the reference, whatever the current. It may be joined directly to a capacitor that begins at the same voltage.",
        source = "v = constant", symbol = "supply_rail")
end
terminals(::SupplyRail) = ["v"]
parts(::SupplyRail) = [Circuits.source("rail", 1, 0; input = 1)]
steady(::SupplyRail) = [1]
function measures(::SupplyRail)
    ["voltage" => (1, :v, "Voltage of the rail"),
        "current" => (1, :i, "Current into the rail: negative while it gives power")]
end

"""
A pair of bars to which several circuits are connected.
"""
struct DCBusbar <: TerminalBlock
    connections::Int
    capacitance::Float64
    resistance::Float64
    start_voltage::Float64
end
function settings(::Type{<:DCBusbar})
    [
        Setting("connections", :whole, 3; help = "Number of terminals at the bar",
            smallest = 1, largest = 16),
        Setting("capacitance", :number, 0.0; unit = "F",
            help = "Capacitor between the bar and n, 0 for none", NONNEGATIVE...),
        Setting("resistance", :number, 0.0; unit = "Ω",
            help = "Resistance between each terminal and the bar, may be 0", NONNEGATIVE...),
        Setting("start_voltage", :number, 0.0; unit = "V",
            help = "Voltage of the capacitor at the start")]
end
function about(::Type{<:DCBusbar})
    About("Busbar for direct current"; group = "Connections",
        help = "Joins several circuits and measures the current of each. It can have a capacitor, and a resistance at each connection.",
        source = "Kirchhoff's current law", symbol = "busbar")
end
terminals(b::DCBusbar) = [["bar$k" for k in 1:(b.connections)]; "n"]
function parts(b::DCBusbar)
    q, n = Assembly(b), b.connections + 1
    bar = node!(q)
    for k in 1:(b.connections)
        # a meter from the terminal to the bar, with the resistance in between
        x = b.resistance > 0 ? node!(q) : k
        add!(q, Circuits.transformer("current$k", x, bar, x, x, 1.0))
        b.resistance > 0 && add!(q, Circuits.resistor("joint$k", k, x, b.resistance))
    end
    b.capacitance > 0 ?
    add!(q, Circuits.capacitor("store", bar, n, b.capacitance; x0 = b.start_voltage)) :
    voltmeter!(q, "voltage", bar, n)
    return q.list
end
function measures(b::DCBusbar)
    [
        "voltage" => (at(b, b.capacitance > 0 ? "store" : "voltage"), :v,
            "Voltage from the bar to n"),
        "current" => ([at(b, "current$k") for k in 1:(b.connections)], :i,
            "Current from each terminal into the bar")]
end
