# A fuse and the contacts of a relay: the current goes in, gates come out.

"""
A fuse that melts when the integral of its squared current reaches a limit.
"""
struct Fuse <: SignalBlock
    melting_integral::Float64
    holding_current::Float64
end
function settings(::Type{<:Fuse})
    [
        Setting("melting_integral", :number, 100.0; unit = "A²·s",
            help = "Integral of the squared current that melts the fuse when it is fast",
            POSITIVE...),
        Setting("holding_current", :number, 10.0; unit = "A",
            help = "Largest current that the fuse carries for ever, because it cools as fast as it is heated. 0: it never cools",
            NONNEGATIVE...)]
end
function about(::Type{<:Fuse})
    About("Fuse"; group = "Protection",
        help = "The gate goes off for ever when the fuse has melted. With a breaker behind it the current ends at its next zero, with an ideal switch at once. The voltage of the arc is left out.",
        source = "DigiKey, Fuse I²t rating, melting point, and interrupt rating: melting integral. Cooling: heat balance of a body with one temperature",
        symbol = "fuse")
end
inports(::Fuse) = [Port("current"; unit = "A", help = "Current through the fuse")]
function outports(::Fuse)
    [Port("gate"; help = "1 until the fuse has melted, then 0"),
        Port("heat"; help = "Heat in the wire, 1 when it melts")]
end
feedthrough(::Fuse) = [false]
# States: the heat, as a part of what melts the wire, and whether it has melted.
initial_continuous(::Fuse) = [0.0, 0.0]
function outputs!(y, ::Fuse, x, z, u, t)
    y[1][] = x[2] < 0.5
    y[2][] = x[1]
    return nothing
end
function derivatives!(dx, b::Fuse, x, z, u, t)
    dx[1] = x[2] > 0.5 ? zero(x[1]) :
            (u[1][]^2 - b.holding_current^2 * x[1]) / b.melting_integral
    dx[2] = 0
    return nothing
end
condition_count(::Fuse) = 1
conditions!(on, ::Fuse, x, z, u, t) = (on[1] = x[1] >= 1; nothing)
event!(x, ::Fuse, k, on, z, u, t) = (x[1] >= 1 && (x[2] = 1); nothing)

"""
The contacts of a relay, moved by the current of its coil.
"""
struct RelayContact <: SignalBlock
    pick_up_current::Float64
    drop_out_current::Float64
    operate_time::Float64
    release_time::Float64
    travel_time::Float64
    function RelayContact(up, down, operate, release, travel)
        down < up || refuse(RelayContact,
            "\"drop_out_current\" has to be below \"pick_up_current\".")
        travel <= min(operate, release) || refuse(RelayContact,
            "\"travel_time\" cannot be longer than \"operate_time\" or \"release_time\", which contain it.")
        return new(up, down, operate, release, travel)
    end
end
function settings(::Type{<:RelayContact})
    seconds(name, v, help) = Setting(name, :number, v; unit = "s", help, NONNEGATIVE...)
    [
        Setting("pick_up_current", :number, 0.05; unit = "A",
            help = "Current of the coil, in either direction, that pulls the contact", POSITIVE...),
        Setting("drop_out_current", :number, 0.01; unit = "A",
            help = "Current at which the coil lets go", NONNEGATIVE...),
        seconds("operate_time", 0.01, "From the pull until the first contact is closed"),
        seconds("release_time", 0.005, "From letting go until the second contact is closed"),
        seconds("travel_time", 0.001,
            "Part of these times in which both contacts are open")]
end
function about(::Type{<:RelayContact})
    About("Contacts of a relay"; group = "Protection",
        help = "Two gates for contacts that take turns: the first is closed while the relay is pulled, the second while it rests. They change after the times of the relay, without bouncing. If the coil lets go before the contact has moved, nothing happens. The relay is at rest at the start.",
        source = "Matsushita Electric Works, Relay Technical Information, Definition of Relay Terminology: pick-up, drop-out, operate and release time",
        symbol = "relay_contact")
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
function turns(b::RelayContact, x, i)
    pulls(x) ? abs(i) <= b.drop_out_current :
    abs(i) >= b.pick_up_current
end
function outputs!(y, ::RelayContact, x, z, u, t)
    y[1][1], y[1][2] = position_of(x) == 2, position_of(x) == 0
    return nothing
end
condition_count(::RelayContact) = 2
function conditions!(on, b::RelayContact, x, z, u, t)
    on[1] = t > z[1] && turns(b, x, u[1][])
    on[2] = about_to(x) && t >= x[4]
    return nothing
end
next_edge(::RelayContact, x, z, u, t) = about_to(x) ? x[4] : oftype(x[4], Inf)
function event!(x, b::RelayContact, k, on, z, u, t)
    move!(x, b, t)
    t > z[1] && turns(b, x, u[1][]) || return nothing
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
