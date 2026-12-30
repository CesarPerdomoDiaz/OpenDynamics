# The circuit parts as blocks with terminals. Their equations are in Circuits.

"""
Blocks with terminals take their settings in order or by name: `IdealDiode(0.7)` or
`IdealDiode(forward_voltage = 0.7)`.
"""
function (::Type{T})(ordered...; named...) where {T <: TerminalBlock}
    list = settings(T)
    length(ordered) <= length(list) || throw(Refusal(:value,
        "$(about(T).title) has $(length(list)) settings, not $(length(ordered)).", "", Int[]))
    return build(
        T, [[list[i].name => v for (i, v) in enumerate(ordered)];
            [String(k) => v for (k, v) in named]])
end

struct Resistor <: TerminalBlock
    resistance::Float64
    Resistor(::Checked, v...) = new(v...)
end
function about(::Type{Resistor})
    About("Resistor", "Passive parts",
        "Voltage and current are proportional.", "Ohm's law, v = R·i", "resistor")
end
function settings(::Type{Resistor})
    [Setting("resistance", :number, 10.0; unit = "Ω",
        help = "Voltage per current", POSITIVE...)]
end
terminals(::Resistor) = ["p", "n"]
parts(b::Resistor) = [Circuits.resistor("", 1, 2, b.resistance)]

struct Capacitor <: TerminalBlock
    capacitance::Float64
    start_voltage::Float64
    Capacitor(::Checked, v...) = new(v...)
end
function about(::Type{Capacitor})
    About("Capacitor", "Passive parts",
        "Stores charge. Its voltage cannot jump.", "i = C·dv/dt", "capacitor")
end
function settings(::Type{Capacitor})
    return [
        Setting("capacitance", :number, 1e-4; unit = "F", help = "Charge per voltage",
            POSITIVE...),
        Setting("start_voltage", :number, 0.0; unit = "V", help = "Voltage at the start")]
end
terminals(::Capacitor) = ["p", "n"]
parts(b::Capacitor) = [Circuits.capacitor("", 1, 2, b.capacitance; x0 = b.start_voltage)]

struct Inductor <: TerminalBlock
    inductance::Float64
    start_current::Float64
    Inductor(::Checked, v...) = new(v...)
end
function about(::Type{Inductor})
    About("Inductor", "Passive parts",
        "Stores magnetic flux. Its current cannot jump, so it needs a path at any time.",
        "v = L·di/dt", "inductor")
end
function settings(::Type{Inductor})
    return [
        Setting("inductance", :number, 1e-3; unit = "H", help = "Flux per current",
            POSITIVE...),
        Setting("start_current", :number, 0.0; unit = "A",
            help = "Current from a to b at the start")]
end
terminals(::Inductor) = ["a", "b"]
parts(b::Inductor) = [Circuits.inductor("", 1, 2, b.inductance; x0 = b.start_current)]

struct CoupledInductors <: TerminalBlock
    inductance1::Float64
    inductance2::Float64
    coupling::Float64
    start_current1::Float64
    start_current2::Float64
    CoupledInductors(::Checked, v...) = new(v...)
end
function about(::Type{CoupledInductors})
    About("Coupled inductors", "Passive parts",
        "Two windings that share a part of their flux. The dots are at a1 and a2.",
        "v1 = L1·di1/dt + M·di2/dt and v2 = M·di1/dt + L2·di2/dt with M = k·√(L1·L2)",
        "coupled_inductors")
end
function settings(::Type{CoupledInductors})
    return [
        Setting("inductance1", :number, 1e-3; unit = "H",
            help = "Inductance of the first winding alone", POSITIVE...),
        Setting("inductance2", :number, 1e-3; unit = "H",
            help = "Inductance of the second winding alone", POSITIVE...),
        Setting("coupling",
            :number,
            0.95;
            help = "Share of the flux that both have, below 1. " *
                   "For 1, put an ideal transformer beside an inductor",
            smallest = 0.0, largest = 1 - 1e-9),
        Setting("start_current1", :number, 0.0; unit = "A",
            help = "Current from a1 to b1 at the start"),
        Setting("start_current2", :number, 0.0; unit = "A",
            help = "Current from a2 to b2 at the start")]
end
terminals(::CoupledInductors) = ["a1", "b1", "a2", "b2"]
function parts(b::CoupledInductors)
    return [Circuits.inductor("winding1", 1, 2, b.inductance1; x0 = b.start_current1),
        Circuits.inductor("winding2", 3, 4, b.inductance2; x0 = b.start_current2)]
end
function couplings(b::CoupledInductors)
    [(1, 2) => b.coupling * sqrt(b.inductance1 * b.inductance2)]
end
function measures(::CoupledInductors)
    return ["voltage1" => (1, :v), "current1" => (1, :i), "voltage2" => (2, :v),
        "current2" => (2, :i)]
end

struct IdealTransformer <: TerminalBlock
    ratio::Float64
    IdealTransformer(::Checked, v...) = new(v...)
end
function about(::Type{IdealTransformer})
    About("Ideal transformer", "Passive parts",
        "Changes voltage and current by a fixed ratio, without losses and without any magnetizing " *
        "current. Beside an inductor it becomes a real one.",
        "v1 = n·v2 and i2 = −n·i1", "ideal_transformer")
end
function settings(::Type{IdealTransformer})
    [Setting("ratio", :number, 1.0;
        help = "Voltage between p1 and n1 per voltage between p2 and n2", POSITIVE...)]
end
terminals(::IdealTransformer) = ["p1", "n1", "p2", "n2"]
parts(b::IdealTransformer) = [Circuits.transformer("", 1, 2, 3, 4, b.ratio)]
measures(::IdealTransformer) = ["voltage1" => (1, :v), "current1" => (1, :i)]

const STEADY = Setting("steady", :flag, false;
    help = "The input changes only in steps. Only then may the source be joined directly to a " *
           "capacitor (voltage) or an inductor (current)")

struct VoltageSource <: TerminalBlock
    steady::Bool
    VoltageSource(::Checked, v...) = new(v...)
end
function about(::Type{VoltageSource})
    About("Voltage source", "Sources",
        "The voltage from p to n is the input, whatever the current.", "v = u", "voltage_source")
end
settings(::Type{VoltageSource}) = [STEADY]
terminals(::VoltageSource) = ["p", "n"]
inports(::VoltageSource) = [Port("voltage"; unit = "V", help = "Voltage from p to n")]
parts(::VoltageSource) = [Circuits.source("", 1, 2; input = 1)]
steady(b::VoltageSource) = b.steady ? [1] : Int[]

struct CurrentSource <: TerminalBlock
    steady::Bool
    CurrentSource(::Checked, v...) = new(v...)
end
function about(::Type{CurrentSource})
    About("Current source", "Sources",
        "The current from p through the source to n is the input, whatever the voltage.", "i = u",
        "current_source")
end
settings(::Type{CurrentSource}) = [STEADY]
terminals(::CurrentSource) = ["p", "n"]
function inports(::CurrentSource)
    return [Port("current"; unit = "A", help = "Current from p through the source to n")]
end
parts(::CurrentSource) = [Circuits.currentsource("", 1, 2; input = 1)]
steady(b::CurrentSource) = b.steady ? [1] : Int[]

const ON_RESISTANCE = Setting("resistance", :number, 0.0; unit = "Ω",
    help = "Resistance while it conducts, may be 0", NONNEGATIVE...)
const FORWARD_VOLTAGE = Setting("forward_voltage", :number, 0.0; unit = "V",
    help = "Voltage from which it conducts", NONNEGATIVE...)
const GATE = Port("gate"; help = "On above one half")
const VALVE_SOURCE = "Mohan, Undeland, Robbins, Power Electronics, chapter 2: idealized valves"

struct IdealSwitch <: TerminalBlock
    resistance::Float64
    IdealSwitch(::Checked, v...) = new(v...)
end
function about(::Type{IdealSwitch})
    About("Ideal switch", "Valves",
        "Conducts in both directions while its gate is on and is open otherwise.", VALVE_SOURCE,
        "ideal_switch")
end
settings(::Type{IdealSwitch}) = [ON_RESISTANCE]
terminals(::IdealSwitch) = ["a", "b"]
inports(::IdealSwitch) = [GATE]
parts(b::IdealSwitch) = [Circuits.switch("", 1, 2; gate = 1, r = b.resistance)]

struct IdealDiode <: TerminalBlock
    forward_voltage::Float64
    resistance::Float64
    IdealDiode(::Checked, v...) = new(v...)
end
function about(::Type{IdealDiode})
    About("Ideal diode", "Valves",
        "Conducts from anode to cathode and blocks the other way.", VALVE_SOURCE, "ideal_diode")
end
settings(::Type{IdealDiode}) = [FORWARD_VOLTAGE, ON_RESISTANCE]
terminals(::IdealDiode) = ["anode", "cathode"]
function parts(b::IdealDiode)
    return [Circuits.diode("", 1, 2; r = b.resistance, vf = b.forward_voltage)]
end

struct IdealThyristor <: TerminalBlock
    forward_voltage::Float64
    resistance::Float64
    IdealThyristor(::Checked, v...) = new(v...)
end
function about(::Type{IdealThyristor})
    About("Ideal thyristor", "Valves",
        "Conducts from anode to cathode once its gate was on, until its current ends.",
        VALVE_SOURCE, "ideal_thyristor")
end
settings(::Type{IdealThyristor}) = [FORWARD_VOLTAGE, ON_RESISTANCE]
terminals(::IdealThyristor) = ["anode", "cathode"]
inports(::IdealThyristor) = [GATE]
function parts(b::IdealThyristor)
    return [Circuits.thyristor(
        "", 1, 2; gate = 1, r = b.resistance, vf = b.forward_voltage)]
end

struct OpenEnd <: TerminalBlock
    OpenEnd(::Checked) = new()
end
function about(::Type{OpenEnd})
    About("Open end", "Connections",
        "Marks a terminal that is left open on purpose. No current flows.", "i = 0", "open_end")
end
terminals(::OpenEnd) = ["a"]
measures(::OpenEnd) = Pair{String, Tuple{Int, Symbol}}[]

"The types of block that a circuit file may name. A package adds its own when it loads one."
const TERMINALBLOCKS = [Resistor, Capacitor, Inductor, CoupledInductors, IdealTransformer,
    VoltageSource, CurrentSource, IdealSwitch, IdealDiode, IdealThyristor, OpenEnd]
