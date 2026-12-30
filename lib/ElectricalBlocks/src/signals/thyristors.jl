# Pulses for thyristor bridges.
#
# The angle of the grid is an input, so the moment of a pulse is not known in advance. What makes
# it safe is that everything is counted along the angle. A long step can hide nothing: the first
# pulse that is due stays due until the event has been handled.

"""
Gates of a thyristor bridge with 6 pulses, or of two such bridges with 12, from the angle of the
grid and the firing angle.
"""
struct ThyristorPulses <: SignalBlock
    pulses::String
    width::Float64
    double::Bool
    shift::Float64
    largest_step::Float64
    enable_input::Bool
    function ThyristorPulses(pulses, width, double, shift, largest_step, enable_input)
        double && width > pi / 3 &&
            refuse(ThyristorPulses, "double pulses follow each other after π/3, so \"width\" cannot be larger.")
        return new(pulses, width, double, shift, largest_step, enable_input)
    end
end
function settings(::Type{<:ThyristorPulses})
    [
        Setting("pulses", :choice, "6"; options = ["6", "12"],
            help = "Pulses in each period: one bridge or two"),
        Setting("width", :number, 0.35; unit = "rad", help = "Length of a pulse",
            smallest = 1e-6, largest = 2pi / 3),
        Setting("double", :flag, true;
            help = "Each valve gets a second pulse when the next one is fired. A bridge needs it to begin, and when its current has gaps"),
        Setting("shift", :number, pi / 6; unit = "rad", smallest = -pi, largest = pi,
            help = "How far the voltages of the second bridge lag behind those of the first"),
        Setting("largest_step", :number, 2e-3; unit = "s", POSITIVE...,
            help = "Longest step of the solver. It has to be shorter than a third of a period of the grid, because an angle that has gone much further cannot be told from one that went back"),
        Setting("enable_input", :flag, false;
            help = "An input switches all pulses on and off, for example to change between two bridges")]
end
function about(::Type{<:ThyristorPulses})
    About("Thyristor pulses"; group = "Pulses",
        help = "Fires the valves of a bridge one after the other, a sixth of a period apart. The firing angle counts from the moment at which a diode would take over, and is limited to 0 to π.",
        source = "N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 6",
        symbol = "pulses")
end
function inports(b::ThyristorPulses)
    ports = [
        Port("angle"; unit = "rad",
            help = "Angle of the grid: the voltage of phase a is largest at zero. It may jump by whole turns"),
        Port("firing"; unit = "rad", help = "Firing angle, 0 to π")]
    b.enable_input &&
        push!(ports, Port("enable"; help = "Without it, below one half, no gate is on"))
    return ports
end
function outports(b::ThyristorPulses)
    [Port("gates"; size = (6bridges(b),),
        help = "Bridge by bridge and phase by phase, the upper valve before the lower one")]
end
feedthrough(b::ThyristorPulses) = b.enable_input ? [false, false, true] : [false, false]
largest_step(b::ThyristorPulses) = b.largest_step
bridges(b::ThyristorPulses) = b.pulses == "12" ? 2 : 1

# States of each bridge: the angle in whole sixths of a turn, counted on over all turns, the
# number of the next pulse, and for each valve whether its gate is on and the angle at which that
# ends. Pulse n belongs to valve n modulo 6 in the order of firing, where 0 is the upper valve of
# phase a. The last state is zero until the angle has been read for the first time.
const PLACE = (1, 6, 3, 2, 5, 4)       # order of firing => place in the port
const SIXTH = pi / 3
const EACH = 14
initial_continuous(b::ThyristorPulses) = zeros(EACH * bridges(b) + 1)
initial_discrete(::ThyristorPulses) = [0.0]
start!(x, z, ::ThyristorPulses, u, t) = (z[1] = t; nothing)
gate_at(g, v) = EACH * (g - 1) + 3 + 2mod(Int(v), 6)       # the end is stored behind it

grid_angle(b, g, u) = u[1][] - (g - 1) * b.shift
firing(u) = clamp(u[2][], 0.0, Float64(pi))
"How far the angle is beyond the counted sixths, and the angle counted over all turns."
function counted(b, x, g, u)
    m = round(x[EACH * (g - 1) + 1])
    beyond = wrap(grid_angle(b, g, u) - mod(m, 6) * SIXTH)
    return beyond, m * SIXTH + beyond
end
"The angle at which pulse n begins."
begins(n, u) = firing(u) + (n - 1) * SIXTH
over(x, k, angle) = x[k] > 0.5 && angle >= x[k + 1]

condition_count(::ThyristorPulses) = 1
function conditions!(on, b::ThyristorPulses, x, z, u, t)
    on[1] = t > z[1] && (x[end] < 0.5 || any(g -> due(b, x, g, u), 1:bridges(b)))
    return nothing
end
function due(b, x, g, u)
    beyond, angle = counted(b, x, g, u)
    return abs(beyond) >= SIXTH || angle >= begins(round(x[EACH * (g - 1) + 2]), u) ||
           any(v -> over(x, gate_at(g, v), angle), 0:5)
end
function event!(x, b::ThyristorPulses, k, on, z, u, t)
    t > z[1] || return nothing
    for g in 1:bridges(b)
        count, next = EACH * (g - 1) + 1, EACH * (g - 1) + 2
        if x[end] < 0.5
            # as if it had run before: pulses that have begun are still on
            x[count] = floor(grid_angle(b, g, u) / SIXTH)
            x[next] = floor((counted(b, x, g, u)[2] - firing(u)) / SIXTH) - 1
        end
        while due(b, x, g, u)
            beyond, angle = counted(b, x, g, u)
            if abs(beyond) >= SIXTH
                x[count] = round(x[count]) + sign(beyond)
                continue
            end
            for v in 0:5
                over(x, gate_at(g, v), angle) && (x[gate_at(g, v)] = 0)
            end
            n = round(x[next])
            angle >= begins(n, u) || continue
            x[next] = n + 1
            # exactly the beginning of the next pulse if they touch, so that no gap is left
            finish = b.width == SIXTH ? begins(n + 1, u) : begins(n, u) + b.width
            angle < finish || continue       # its time has passed already
            for v in (b.double ? (n - 1, n) : (n,))
                x[gate_at(g, v)], x[gate_at(g, v) + 1] = 1, finish
            end
        end
    end
    x[end] = 1
    return nothing
end
function outputs!(y, b::ThyristorPulses, x, z, u, t)
    enabled = !b.enable_input || u[end][] > 0.5
    for g in 1:bridges(b), v in 0:5
        y[1][6(g - 1) + PLACE[v + 1]] = enabled && x[gate_at(g, v)] > 0.5
    end
    return nothing
end
