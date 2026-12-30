"""
Help for blocks that are made of several parts: lists of parts that grow, meters, valves with their
diodes, and contacts that open when their current passes zero. A library that needs it says
`using ..Assemblies`.
"""
module Assemblies

using ..ElectricalBlocks: Circuits, TerminalBlock, Port, Setting, POSITIVE, NONNEGATIVE,
                          refuse,
                          terminals, parts

export Assembly, node!, add!, at, voltmeter!, ammeter!, ammeter_to!, impedance!, valve!,
       diode!,
       until_zero!, check_valve, gates, GATE, VALVE_SOURCE, VALVE_SETTINGS, DIODE_SETTINGS,
       SNUBBER_SETTINGS, BRIDGE_SETTINGS

"The parts of a block while they are listed, how many nodes they use, and which coils are coupled."
mutable struct Assembly
    const list::Vector{Circuits.Part}
    nodes::Int
    const coupled::Vector{Pair{Tuple{Int, Int}, Float64}}
end
Assembly(b::TerminalBlock) = Assembly(Circuits.Part[], length(terminals(b)), [])
node!(q::Assembly) = q.nodes += 1
"Add a part and return its number."
add!(q::Assembly, p) = (push!(q.list, p); length(q.list))
"The number of the part with this name, for `measures`."
at(b::TerminalBlock, name) = findfirst(p -> p.name == name, parts(b))::Int

# Voltages over several parts and sums of currents belong to no single part. Two uses of the ideal
# transformer measure them exactly: with an open second winding it carries no current, and with a
# shorted one it has no voltage.

"A part whose voltage is the one from a to b. It carries no current."
function voltmeter!(q, name, a, b)
    add!(q, Circuits.transformer(name, a, b, node!(q), b, 1.0))
end
"A part whose current is the one that leaves node a for a new node, which is returned."
function ammeter!(q, name, a)
    m = node!(q)
    add!(q, Circuits.transformer(name, a, m, a, a, 1.0))
    return m
end
"The same for a current that arrives at the terminal `b` from inside."
function ammeter_to!(q, name, b)
    m = node!(q)
    add!(q, Circuits.transformer(name, m, b, b, b, 1.0))
    return m
end

"""
A resistor and a coil in series, from node a to node `to`, or else to a new node, which is
returned. One with the value 0 is left out; with `to` there has to be a coil.
"""
function impedance!(q, name, a, R, L; to = 0, start_current = 0.0)
    if R > 0
        m = node!(q)
        add!(q, Circuits.resistor(name * "_resistance", a, m, R))
        a = m
    end
    if L > 0
        m = to > 0 ? to : node!(q)
        add!(q, Circuits.inductor(name, a, m, L; x0 = start_current))
        a = m
    end
    return a
end

const VALVE_SOURCE = "N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics: idealized valves, and chapter 27 on snubbers"
const VALVE_SETTINGS = [
    Setting("valve", :choice, "MOSFET"; options = ["MOSFET", "IGBT", "GTO"],
        help = "What a gate that is on allows. MOSFET: current in both directions, with a " *
               "diode beside it. IGBT: current forwards only, with a diode beside it. GTO: " *
               "current forwards only, without a diode"),
    Setting("resistance", :number, 0.0; unit = "Ω",
        help = "Resistance of a valve while it conducts, may be 0", NONNEGATIVE...),
    Setting("forward_voltage", :number, 0.0; unit = "V",
        help = "Voltage from which an IGBT or a GTO conducts. A MOSFET has none",
        NONNEGATIVE...)]
const DIODE_SETTINGS = [
    Setting("diode_voltage", :number, 0.0; unit = "V",
        help = "Voltage from which a diode conducts", NONNEGATIVE...),
    Setting("diode_resistance", :number, 0.0; unit = "Ω",
        help = "Resistance of a diode while it conducts, may be 0", NONNEGATIVE...)]
const SNUBBER_SETTINGS = [
    Setting("snubber_capacitance", :number, 0.0; unit = "F",
        help = "Capacitor beside each valve, in series with a resistor, 0 for none",
        NONNEGATIVE...),
    Setting("snubber_resistance", :number, 10.0; unit = "Ω",
        help = "Resistor in series with the capacitor beside a valve", POSITIVE...)]
const BRIDGE_SETTINGS = [VALVE_SETTINGS; DIODE_SETTINGS; SNUBBER_SETTINGS]

function check_valve(T, valve, forward_voltage)
    valve == "MOSFET" && forward_voltage > 0 &&
        refuse(T, "a MOSFET has no forward voltage, so \"forward_voltage\" has to be 0.",
            "Choose an IGBT, or give the MOSFET a resistance.")
end

"""
A valve from p to n with what stands beside it. `b` is a block with the settings
`BRIDGE_SETTINGS`.
"""
function valve!(q, b, name, p, n, gate)
    one_way = b.valve != "MOSFET"
    m = one_way ? node!(q) : n
    add!(q, Circuits.switch(name, p, m; gate, r = b.resistance))
    one_way && add!(q, Circuits.diode(name * "_forward", m, n; vf = b.forward_voltage))
    b.valve == "GTO" || diode!(q, b, name * "_diode", n, p)
    if b.snubber_capacitance > 0
        s = node!(q)
        add!(q, Circuits.resistor(name * "_snubber", p, s, b.snubber_resistance))
        add!(q, Circuits.capacitor(name * "_capacitor", s, n, b.snubber_capacitance))
    end
    return nothing
end
function diode!(q, b, name, anode, cathode)
    add!(q, Circuits.diode(
        name, anode, cathode; r = b.diode_resistance, vf = b.diode_voltage))
end

const GATE = Port("gate"; help = "On above one half")
gates(n, help) = Port("gates"; size = (n,), help)

"""
Contacts from a to b, made of two thyristors back to back whose gates are on while the contacts are
closed. When the gates go off, the one that carries the current goes on until the current ends.
"""
function until_zero!(q, a, b, r; gate = 1, name = "")
    add!(q, Circuits.thyristor(name * "forward", a, b; gate, r))
    add!(q, Circuits.thyristor(name * "back", b, a; gate, r))
end

end
