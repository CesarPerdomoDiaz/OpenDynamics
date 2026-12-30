# Switches with several positions, a breaker and a fault.

"""
A switch with one or more poles that move together, each with one or more positions.
"""
struct PositionSwitch <: TerminalBlock
    poles::Int
    positions::Int
    resistance::Float64
end
function settings(::Type{<:PositionSwitch})
    [
        Setting("poles", :whole, 1; help = "Circuits that are switched together",
            smallest = 1, largest = 8),
        Setting("positions", :whole, 2; help = "Contacts of each pole",
            smallest = 1, largest = 16),
        Setting("resistance", :number, 0.0; unit = "Ω",
            help = "Resistance of a closed contact, may be 0", NONNEGATIVE...)]
end
function about(::Type{<:PositionSwitch})
    About("Switch with positions"; group = "Switches",
        help = "Joins the common terminal of each pole to one of its contacts, or to none. The poles are called a, b, c and so on, and the contacts of pole a are a1, a2 and so on. There is one gate for each position, and the block \"Gates of a position\" makes them from a number.",
        source = "Kirchhoff's laws: a closed contact is a resistance, an open one carries no current",
        symbol = "position_switch")
end
pole(k) = string('a' + k - 1)
function terminals(b::PositionSwitch)
    return [k == 0 ? pole(j) : pole(j) * string(k) for j in 1:(b.poles)
            for k in 0:(b.positions)]
end
function inports(b::PositionSwitch)
    [gates(b.positions, "One for each position, the same for all poles. On above one half")]
end
function parts(b::PositionSwitch)
    common(j) = (j - 1) * (b.positions + 1) + 1
    return [Circuits.switch(pole(j) * string(k), common(j), common(j) + k; gate = k,
                r = b.resistance) for j in 1:(b.poles) for k in 1:(b.positions)]
end
function measures(b::PositionSwitch)
    return [name * "_" * pole(j) * string(k) => ((j - 1) * b.positions + k, quantity)
            for (name, quantity) in (("voltage", :v), ("current", :i))
            for j in 1:(b.poles) for k in 1:(b.positions)]
end

"""
Turns the number of a position into one gate for each position.
"""
struct PositionGates <: SignalBlock
    positions::Int
end
function settings(::Type{<:PositionGates})
    [Setting("positions", :whole, 2; help = "How many positions there are",
        smallest = 1, largest = 64)]
end
function about(::Type{<:PositionGates})
    About("Gates of a position"; group = "Switches",
        help = "Turns on the gate whose number is nearest to the input. At 0, or beyond the last position, all gates are off.",
        source = "Definition: gate k is 1 while the input rounds to k", symbol = "position_gates")
end
inports(::PositionGates) = [Port("position"; help = "Number of the position, 0 for none")]
function outports(b::PositionGates)
    [Port("gates"; size = (b.positions,), help = "1 for the chosen position, else 0")]
end
function outputs!(y, b::PositionGates, x, z, u, t)
    for k in 1:(b.positions)
        y[1][k] = k - 0.5 <= u[1][] < k + 0.5
    end
    return nothing
end

# Two thyristors back to back whose gates are on while the contacts are closed. When the gates go
# off, the one that carries the current goes on until the current ends.
function untilzero!(q, a, b, r)
    add!(q, Circuits.thyristor("forward", a, b; gate = 1, r))
    add!(q, Circuits.thyristor("back", b, a; gate = 1, r))
end

"""
A breaker that is told to open and does so when its current passes zero.
"""
struct Breaker <: TerminalBlock
    resistance::Float64
end
function settings(::Type{<:Breaker})
    [Setting("resistance", :number, 0.0; unit = "Ω",
        help = "Resistance while it is closed, may be 0", NONNEGATIVE...)]
end
function about(::Type{<:Breaker})
    About("Circuit breaker"; group = "Switches",
        help = "Closed while its gate is on. When the gate goes off, it opens at the next moment at which its current is zero, as the arc in a breaker ends there. The voltage of the arc is left out, so it cannot interrupt a direct current.",
        source = "A. Greenwood, Electrical Transients in Power Systems: interruption of the current at its zero",
        symbol = "breaker")
end
terminals(::Breaker) = ["a", "b"]
inports(::Breaker) = [Port("gate"; help = "Closed above one half")]
function parts(b::Breaker)
    q = Assembly(b)
    m = ammeter!(q, "current", 1)
    untilzero!(q, m, 2, b.resistance)
    return q.list
end
measures(::Breaker) = ["voltage" => (2, :v), "current" => (1, :i)]

"""
A fault between two points: a resistance that is there while the gate is on.
"""
struct Fault <: TerminalBlock
    resistance::Float64
    clears::String
end
function settings(::Type{<:Fault})
    [
        Setting("resistance", :number, 0.01; unit = "Ω",
            help = "Resistance of the fault, may be 0", NONNEGATIVE...),
        Setting("clears", :choice, "at_zero"; options = ["at_zero", "at_once"],
            help = "When the fault ends after its gate has gone off: when its current passes zero, as an arc does, or at once. At once needs another path for the current of any coil")]
end
function about(::Type{<:Fault})
    About("Fault"; group = "Switches",
        help = "Joins two points through a resistance while its gate is on. For a fault to earth, connect b to the reference.",
        source = "J. J. Grainger, W. D. Stevenson, Power System Analysis: a fault through an impedance",
        symbol = "fault")
end
terminals(::Fault) = ["a", "b"]
inports(::Fault) = [Port("gate"; help = "The fault begins when it rises above one half")]
function parts(b::Fault)
    q = Assembly(b)
    m = ammeter!(q, "current", 1)
    b.clears == "at_zero" ? untilzero!(q, m, 2, b.resistance) :
    add!(q, Circuits.switch("contact", m, 2; gate = 1, r = b.resistance))
    return q.list
end
measures(::Fault) = ["voltage" => (2, :v), "current" => (1, :i)]
