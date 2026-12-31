# A stop is stiff but not rigid. A rigid one would have to take the energy of a mass in no time.

"""
The contact of a stop: how far the thing has moved, whether it touches, and how hard it is pushed.
"""
struct StopContact <: SignalBlock
    lowest::Float64
    highest::Float64
    stiffness::Float64
    damping::Float64
    start_position::Float64
    function StopContact(low, high, more...)
        check_stop(StopContact, low, high, more...)
        return new(low, high, more...)
    end
end
function check_stop(T, low, high, k, c, start)
    low < high || refuse(T, "\"lowest\" has to be below \"highest\".")
    low <= start <= high ||
        refuse(T, "\"start_position\" has to lie between \"lowest\" and \"highest\".")
end
const STOP_SETTINGS = [
    Setting("lowest", :number, -0.01; unit = "m",
        help = "Position of a against b at which it meets the lower stop"),
    Setting("highest", :number, 0.01; unit = "m",
        help = "Position at which it meets the upper stop"),
    Setting("stiffness", :number, 1e6; unit = "N/m",
        help = "Force per length that it goes into the stop", POSITIVE...),
    Setting("damping", :number, 100.0; unit = "N·s/m",
        help = "Force per speed while it touches. It takes the energy of the bounce",
        NONNEGATIVE...),
    Setting("start_position", :number, 0.0; unit = "m",
        help = "Position at the start, between both stops")]
settings(::Type{<:StopContact}) = STOP_SETTINGS
const STOP_SOURCE = "Spring and damper that act only in contact: $MECHANICS, Mechanics.Translational.Components, ElastoGap. That the contact never pulls is done here in the simplest way: the force ends when it reaches zero"
function about(::Type{<:StopContact})
    About(
        "Contact of a stop"; group = "Motion", help = "Position and contact at two stops.",
        source = STOP_SOURCE)
end
function inports(::StopContact)
    [Port("difference"; unit = "m/s", help = "Speed of a less that of b")]
end
function outports(::StopContact)
    [
        Port("spring_force"; unit = "N", help = "Force of the stop without that of its damper"),
        Port("touches"; help = "1 while it pushes, else 0"),
        Port("position"; unit = "m", help = "Position of a against b")]
end
feedthrough(::StopContact) = [false]

# States: the position, and the contact. 0: free. 1 or -1: the upper or lower stop pushes. 2 or -2:
# the thing is still inside that stop, but leaves faster than the stop can follow, so nothing pushes.
initial_continuous(b::StopContact) = [b.start_position, 0.0]
"How far it is inside the stop on this side."
depth(b::StopContact, x, side) = x[1] - (side > 0 ? b.highest : b.lowest)
"The force of spring and damper, if they touched."
function contact_force(b::StopContact, x, side, v)
    b.stiffness * depth(b, x, side) + b.damping * v
end
pushes(contact) = abs(contact) == 1
function outputs!(y, b::StopContact, x, z, u, t)
    contact = tally(x[2])
    y[1][] = pushes(contact) ? b.stiffness * depth(b, x, contact) : zero(x[1])
    y[2][] = pushes(contact)
    y[3][] = x[1]
    return nothing
end
derivatives!(dx, ::StopContact, x, z, u, t) = (dx[1] = u[1][]; dx[2] = 0; nothing)
function next_contact(b::StopContact, x, v)
    contact = tally(x[2])
    side = contact == 0 ? (x[1] > b.highest ? 1 : x[1] < b.lowest ? -1 : 0) : sign(contact)
    side == 0 && return 0
    side * depth(b, x, side) < 0 && return 0
    force = side * contact_force(b, x, side, v)
    return force > 0 ? side : force < 0 ? 2side : contact == 0 ? side : contact
end
condition_count(::StopContact) = 5
function conditions!(on, b::StopContact, x, z, u, t)
    contact = tally(x[2])
    due = next_contact(b, x, u[1][]) != contact
    for k in 1:5
        on[k] = due && k == contact + 3
    end
    return nothing
end
function event!(x, b::StopContact, k, on, z, u, t)
    x[2] = next_contact(b, x, u[1][])
    return nothing
end
function balance(b::StopContact, x, z, u, t)
    contact, v = tally(x[2]), u[1][]
    contact == 0 && return (; supplied = 0v, lost = 0v, stored = 0v)
    d = depth(b, x, sign(contact))
    P = b.stiffness * d * v
    stored = b.stiffness * d^2 / 2
    # What the spring still holds when the thing has left is lost.
    return pushes(contact) ? (; supplied = P, lost = 0P, stored) :
           (; supplied = 0P, lost = -P, stored)
end

"""
Two stops that limit how far something can move.
"""
struct LinearStop <: TerminalBlock
    lowest::Float64
    highest::Float64
    stiffness::Float64
    damping::Float64
    start_position::Float64
    function LinearStop(low, high, more...)
        check_stop(LinearStop, low, high, more...)
        return new(low, high, more...)
    end
end
settings(::Type{<:LinearStop}) = STOP_SETTINGS
function about(::Type{<:LinearStop})
    About("Stop"; group = "Motion",
        help = "Limits the way of a against b between two stiff stops, and tells the position. In between it does nothing. A stop pushes like a spring with a damper and never pulls.",
        source = STOP_SOURCE, symbol = "linear_stop")
end
terminals(::LinearStop) = ["a", "b"]
kinds(::LinearStop) = [:translation, :translation]
function behaviour(b::LinearStop)
    StopContact(b.lowest, b.highest, b.stiffness, b.damping, b.start_position)
end
function parts(b::LinearStop)
    q = Assembly(b)
    m = ammeter!(q, "load", 1)
    voltmeter!(q, "difference", 1, 2)
    add!(q, Circuits.currentsource("spring", m, 2; input = 1))
    if b.damping > 0
        s = node!(q)
        add!(q, Circuits.switch("contact", m, s; gate = 2))
        add!(q, Circuits.resistor("damper", s, 2, 1 / b.damping))
    end
    return q.list
end
function measures(::LinearStop)
    ["force" => (1, :force, "Force of the stops, from a to b"),
        "difference" => (2, :velocity, "Speed of a less that of b")]
end
