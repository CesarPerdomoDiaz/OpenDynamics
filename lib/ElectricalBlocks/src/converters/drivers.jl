# From a command to the gates of valves, as a gate driver does it.
#
# Changes of the command are kept in the states with their time until they reach the gate, so
# every edge is known in advance as in signals/pulses.jl.

"""
Gate driver for one valve or for the two valves of a half bridge.
"""
struct GateDriver <: SignalBlock
    drives::String
    turn_on_delay::Float64
    turn_off_delay::Float64
    dead_time::Float64
    shortest_pulse::Float64
    function GateDriver(drives, on, off, dead, shortest)
        drives == "valve" && dead > 0 &&
            refuse(GateDriver, "one valve has no dead time, so \"dead_time\" has to be 0.")
        shortest <= min(on, off) || refuse(GateDriver,
            "a pulse can only be left out before its beginning has reached the gate, so \"shortest_pulse\" cannot be longer than the delays.")
        return new(drives, on, off, dead, shortest)
    end
end
function settings(::Type{<:GateDriver})
    seconds(name, v, help) = Setting(name, :number, v; unit = "s", help, NONNEGATIVE...)
    return [
        Setting("drives", :choice, "leg"; options = ["valve", "leg"],
            help = "One valve, or the upper and lower valve of a half bridge that take turns"),
        seconds("turn_on_delay", 1e-7, "From the command to the gate when a valve goes on"),
        seconds("turn_off_delay", 1e-7, "From the command to the gate when a valve goes off"),
        seconds("dead_time", 1e-6,
            "Only for a leg: at least this long both gates are off when the valves take turns"),
        seconds("shortest_pulse", 0.0,
            "Changes of the command that last for less are left out. Not longer than the delays, because the driver has to wait to see how long a pulse lasts")]
end
function about(::Type{<:GateDriver})
    About("Gate driver"; group = "Pulses",
        help = "Passes a command on to one valve or to the two valves of a half bridge, with delays, a dead time, and without pulses that are too short. A pulse that the delays shorten to nothing does not reach the gate.",
        source = "N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 28. Short pulses are left out like in the inertial delay of IEEE Std 1076",
        symbol = "gate_driver")
end
function inports(::GateDriver)
    [Port("command"; help = "On above one half. For a leg, on means the upper valve")]
end
function outports(b::GateDriver)
    b.drives == "valve" &&
        return [Port("gate"; help = "1 while the valve should conduct, else 0")]
    return [Port("gates"; size = (2,), help = "Upper valve, lower valve: 1 for on, 0 for off")]
end
feedthrough(::GateDriver) = [false]

# States of each valve: whether its gate is on, the number of changes on their way, and the
# times of their commands. They alternate, so the direction of each follows. The last state is
# zero until the command has been read for the first time.
const WAITING = 16
const VALVE = WAITING + 2
valves(b::GateDriver) = b.drives == "leg" ? 2 : 1
initial_continuous(b::GateDriver) = zeros(VALVE * valves(b) + 1)
initial_discrete(::GateDriver) = [0.0]
start!(x, z, ::GateDriver, u, t) = (z[1] = t; nothing)

place(v, k) = VALVE * (v - 1) + k
gate_on(x, v) = x[place(v, 1)] > 0.5
waiting(x, v) = tally(x[place(v, 2)])
"What the gate will be when all changes have arrived."
wanted(x, v) = gate_on(x, v) ⊻ isodd(waiting(x, v))
commanded(u, v) = (u[1][] > 0.5) ⊻ (v == 2)
"From a command to the gate of a valve that goes on or off."
function delay(b::GateDriver, on)
    on || return b.turn_off_delay
    return b.drives == "leg" ? max(b.turn_on_delay, b.turn_off_delay + b.dead_time) :
           b.turn_on_delay
end
due(b, x, v, k) = x[place(v, 2 + k)] + delay(b, !gate_on(x, v) ⊻ iseven(k))
"Does the next pulse vanish, because its end arrives no later than its beginning?"
vanishes(b, x, v) = waiting(x, v) >= 2 && due(b, x, v, 2) <= due(b, x, v, 1)
"When something next happens to the changes on their way to valve v."
function arrival(b, x, v)
    waiting(x, v) == 0 && return oftype(x[1], Inf)
    return due(b, x, v, vanishes(b, x, v) ? 2 : 1)
end

# One condition for what is due, and one for a new command in each direction. The command may change
# twice at the same instant. With a single condition for both directions it would hold before and
# after the first change was handled, and the simulator would never report the second.
condition_count(::GateDriver) = 3
function conditions!(on, b::GateDriver, x, z, u, t)
    fill!(on, false)
    t > z[1] || return nothing
    on[1] = x[end] < 0.5
    for v in 1:valves(b)
        on[1] |= t >= arrival(b, x, v)
    end
    on[2] = !wanted(x, 1) && commanded(u, 1)
    on[3] = wanted(x, 1) && !commanded(u, 1)
    return nothing
end
function next_edge(b::GateDriver, x, z, u, t)
    x[end] < 0.5 && return nextfloat(z[1])
    return minimum(v -> arrival(b, x, v), 1:valves(b))
end
function event!(x, b::GateDriver, k, on, z, u, t)
    t > z[1] || return nothing
    for v in 1:valves(b)
        # at the start as if the command had been like this for long
        x[end] < 0.5 && (x[place(v, 1)] = commanded(u, v))
        deliver!(x, b, v, t)
        wanted(x, v) == commanded(u, v) && continue
        n = waiting(x, v)
        last_ = n > 0 ? x[place(v, 2 + n)] : oftype(x[1], -Inf)
        if t - last_ < b.shortest_pulse || t <= last_
            # too short, or of no length at all: the change before is taken back, and this one with it
            x[place(v, 2)] = n - 1
        else
            n < WAITING || throw(Refusal(:value,
                "The command of the gate driver changes more than $WAITING times within its delay.",
                "Choose a \"shortest_pulse\" that leaves out most of these changes.", Int[]))
            x[place(v, 3 + n)] = t
            x[place(v, 2)] = n + 1
        end
        deliver!(x, b, v, t)
    end
    x[end] = 1
    return nothing
end
"Everything that has arrived at the gate of valve v by now."
function deliver!(x, b, v, t)
    while t >= arrival(b, x, v)
        gone = vanishes(b, x, v) ? 2 : 1
        gone == 1 && (x[place(v, 1)] = !gate_on(x, v))
        n = waiting(x, v)
        for k in 1:(n - gone)
            x[place(v, 2 + k)] = x[place(v, 2 + gone + k)]
        end
        x[place(v, 2)] = n - gone
    end
    return nothing
end
function outputs!(y, b::GateDriver, x, z, u, t)
    for v in 1:valves(b)
        y[1][v] = gate_on(x, v)
    end
    return nothing
end
