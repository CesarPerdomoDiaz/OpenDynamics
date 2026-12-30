# A fuse and a relay: a behaviour gets a current and moves the contacts.

const OPENS = Setting("opens", :choice, "at once"; options = ["at once", "at zero"],
    help = "How a contact ends its current. At once needs another path for the current of any " *
           "coil. At zero waits until the current passes zero, as an arc does with alternating " *
           "current, and never ends a direct current")
"A contact from a to b that opens in the chosen way."
function contact!(q, name, a, b, R, opens, gate)
    opens == "at zero" && return until_zero!(q, a, b, R; gate, name = name * "_")
    return add!(q, Circuits.switch(name, a, b; gate, r = R))
end

"The heat in a fuse, and whether it is still whole."
struct FuseHeat <: SignalBlock
    melting_integral::Float64
    holding_current::Float64
end
inports(::FuseHeat) = [Port("current"; unit = "A", help = "Current through the fuse")]
function outports(::FuseHeat)
    [Port("whole"; help = "1 until the fuse has melted, then 0"),
        Port("heat"; help = "Heat in the wire, 1 when it melts")]
end
feedthrough(::FuseHeat) = [false]
# States: the heat, as a part of what melts the wire, and whether it has melted.
initial_continuous(::FuseHeat) = [0.0, 0.0]
function outputs!(y, ::FuseHeat, x, z, u, t)
    y[1][] = x[2] < 0.5
    y[2][] = x[1]
    return nothing
end
function derivatives!(dx, b::FuseHeat, x, z, u, t)
    dx[1] = x[2] > 0.5 ? zero(x[1]) :
            (u[1][]^2 - b.holding_current^2 * x[1]) / b.melting_integral
    dx[2] = 0
    return nothing
end
condition_count(::FuseHeat) = 1
conditions!(on, ::FuseHeat, x, z, u, t) = (on[1] = x[1] >= 1; nothing)
event!(x, ::FuseHeat, k, on, z, u, t) = (x[1] >= 1 && (x[2] = 1); nothing)

"""
A fuse that melts when the integral of its squared current reaches a limit.
"""
struct Fuse <: Enclosed
    resistance::Float64
    opens::String
    inside::FuseHeat
end
function settings(::Type{<:Fuse})
    [
        Setting("melting_integral", :number, 100.0; unit = "A²·s",
            help = "Integral of the squared current that melts the fuse when it is fast",
            POSITIVE...),
        Setting("holding_current", :number, 10.0; unit = "A",
            help = "Largest current that the fuse carries for ever, because it cools as fast as it is heated. 0: it never cools",
            NONNEGATIVE...),
        Setting("resistance", :number, 1e-3; unit = "Ω",
            help = "Resistance of the fuse, may be 0", NONNEGATIVE...),
        OPENS]
end
function about(::Type{<:Fuse})
    About("Fuse"; group = "Protection",
        help = "Melts when the integral of its squared current reaches a limit, and stays open for ever. The voltage of the arc is left out.",
        source = "DigiKey, Fuse I²t rating, melting point, and interrupt rating: melting integral. Cooling: heat balance of a body with one temperature",
        symbol = "fuse")
end
terminals(::Fuse) = ["a", "b"]
function parts(b::Fuse)
    q = Assembly(b)
    contact!(q, "wire", ammeter!(q, "current", 1), 2, b.resistance, b.opens, 1)
    return q.list
end
measures(::Fuse) = CONTACT_MEASURES

"The contact of a relay, moved by the current of its coil."
struct RelayContact <: SignalBlock
    pick_up_current::Float64
    drop_out_current::Float64
    operate_time::Float64
    release_time::Float64
    travel_time::Float64
    function RelayContact(up, down, operate, release, travel)
        down < up || refuse(RelaySwitch,
            "\"drop_out_current\" has to be below \"pick_up_current\".")
        travel <= min(operate, release) || refuse(RelaySwitch,
            "\"travel_time\" cannot be longer than \"operate_time\" or \"release_time\", which contain it.")
        return new(up, down, operate, release, travel)
    end
end
inports(::RelayContact) = [Port("current"; unit = "A", help = "Current of the coil")]
function outports(::RelayContact)
    [Port("gates"; size = (2,),
        help = "Contact that closes when the relay is pulled, contact that opens then. 1 for closed")]
end
feedthrough(::RelayContact) = [false]
# States: whether the coil pulls, where the contact is (0 at rest, 1 on its way, 2 pulled),
# whether it is about to change, and when. The discrete state is the time of the start.
initial_continuous(::RelayContact) = [0.0, 0.0, 0.0, 0.0]
initial_discrete(::RelayContact) = [0.0]
start!(x, z, ::RelayContact, u, t) = (z[1] = t; nothing)
pulls(x) = x[1] > 0.5
position_of(x) = x[2] < 0.5 ? 0 : x[2] < 1.5 ? 1 : 2
about_to(x) = x[3] > 0.5
lets_go(b::RelayContact, x, i) = pulls(x) && abs(i) <= b.drop_out_current
pulls_now(b::RelayContact, x, i) = !pulls(x) && abs(i) >= b.pick_up_current
function outputs!(y, ::RelayContact, x, z, u, t)
    y[1][1], y[1][2] = position_of(x) == 2, position_of(x) == 0
    return nothing
end
# One condition for each direction, so that a current that jumps twice at the same instant is
# reported twice, as in the gate driver.
condition_count(::RelayContact) = 3
function conditions!(on, b::RelayContact, x, z, u, t)
    on[1] = t > z[1] && pulls_now(b, x, u[1][])
    on[2] = t > z[1] && lets_go(b, x, u[1][])
    on[3] = about_to(x) && t >= x[4]
    return nothing
end
next_edge(::RelayContact, x, z, u, t) = about_to(x) ? x[4] : oftype(x[4], Inf)
function event!(x, b::RelayContact, k, on, z, u, t)
    move!(x, b, t)
    t > z[1] && (pulls_now(b, x, u[1][]) || lets_go(b, x, u[1][])) || return nothing
    x[1] = !pulls(x)
    there = pulls(x) ? 2 : 0
    x[3] = position_of(x) != there
    if x[3] > 0.5
        x[4] = t + (position_of(x) == 1 ? b.travel_time :
                (pulls(x) ? b.operate_time : b.release_time) - b.travel_time)
    end
    return move!(x, b, t)
end
"Everything that the contact has done by now."
function move!(x, b::RelayContact, t)
    while about_to(x) && t >= x[4]
        if position_of(x) == 1
            x[2], x[3] = pulls(x) ? 2 : 0, 0
        else
            x[2], x[4] = 1, x[4] + b.travel_time
        end
    end
    return nothing
end

"""
A relay: a coil and the contacts that it moves.
"""
struct RelaySwitch <: Enclosed
    coil_resistance::Float64
    coil_inductance::Float64
    poles::Int
    contacts::String
    contact_resistance::Float64
    opens::String
    inside::RelayContact
end
function settings(::Type{<:RelaySwitch})
    seconds(name, v, help) = Setting(name, :number, v; unit = "s", help, NONNEGATIVE...)
    [
        Setting("pick_up_current", :number, 0.05; unit = "A",
            help = "Current of the coil, in either direction, that pulls the contact", POSITIVE...),
        Setting("drop_out_current", :number, 0.01; unit = "A",
            help = "Current at which the coil lets go", NONNEGATIVE...),
        seconds("operate_time", 0.01, "From the pull until the first contact is closed"),
        seconds("release_time", 0.005, "From letting go until the second contact is closed"),
        seconds("travel_time", 0.001,
            "Part of these times in which both contacts are open"),
        Setting("coil_resistance", :number, 200.0; unit = "Ω",
            help = "Resistance of the coil, may be 0", NONNEGATIVE...),
        Setting("coil_inductance", :number, 0.5; unit = "H",
            help = "Inductance of the coil, the same in all positions", POSITIVE...),
        Setting("poles", :whole, 1; help = "Circuits that are switched together",
            smallest = 1, largest = 8),
        Setting("contacts", :choice, "both"; options = ["both", "closing", "opening"],
            help = "Which contacts each pole has: one that closes when the relay is pulled, one that opens then, or both"),
        Setting("contact_resistance", :number, 0.0; unit = "Ω",
            help = "Resistance of a closed contact, may be 0", NONNEGATIVE...),
        OPENS]
end
function about(::Type{<:RelaySwitch})
    About("Relay"; group = "Protection",
        help = "A coil between p and n that moves contacts. Pole a joins its terminal a to a1 while the relay is pulled and to a2 while it rests, pole b does the same with b1 and b2, and so on. The contacts change after the times of the relay, without bouncing. If the coil lets go before the contact has moved, nothing happens. The relay is at rest at the start.",
        source = "Matsushita Electric Works, Relay Technical Information, Definition of Relay Terminology: pick-up, drop-out, operate and release time",
        symbol = "relay")
end
"The numbers of the contacts that each pole has: 1 closes when the relay is pulled, 2 opens."
function contacts_of(b::RelaySwitch)
    b.contacts == "both" ? (1, 2) : b.contacts == "closing" ? (1,) : (2,)
end
function terminals(b::RelaySwitch)
    return ["p"; "n";
            [k == 0 ? pole(j) : pole(j) * string(k)
             for j in 1:(b.poles) for k in (0, contacts_of(b)...)]]
end
function parts(b::RelaySwitch)
    q, own = Assembly(b), contacts_of(b)
    voltmeter!(q, "voltage", 1, 2)
    impedance!(q, "coil", 1, b.coil_resistance, b.coil_inductance; to = 2)
    for j in 1:(b.poles)
        common = 3 + (j - 1) * (1 + length(own))
        for (e, k) in enumerate(own)
            name = pole(j) * string(k)
            contact!(q, "contact_" * name, ammeter!(q, "current_" * name, common),
                common + e, b.contact_resistance, b.opens, k)
        end
    end
    return q.list
end
function measures(b::RelaySwitch)
    list = ["voltage" => (1, :v, "Voltage of the coil from p to n"),
        "current" => (at(b, "coil"), :i, "Current of the coil from p to n")]
    for j in 1:(b.poles), k in contacts_of(b)

        name = "current_" * pole(j) * string(k)
        push!(list, name => (at(b, name), :i, "Current from $(pole(j)) to $(pole(j))$k"))
    end
    return list
end
