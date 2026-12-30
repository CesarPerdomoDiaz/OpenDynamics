# Pulses whose edges are known in advance.
#
# This block is the pattern for all others of that kind. The time of the next edge follows from
# the states, and the only condition is that it has come. However long the steps of a solver are,
# no edge can be missed, not even both edges of a very short pulse: the condition holds until the
# event has been handled, and only then does the state name the following edge.

"""
One gate signal by pulse-width modulation. At the beginning of each period the block reads the
duty cycle and keeps it until the next one.
"""
struct PulseWidthModulator <: SignalBlock
    frequency::Float64
    phase::Float64
    alignment::String
end
function settings(::Type{<:PulseWidthModulator})
    [
        Setting("frequency", :number, 10e3; unit = "Hz",
            help = "Pulses per second", POSITIVE...),
        Setting("phase", :number, 0.0;
            help = "Delay of all periods, as a part of one", FRACTION...),
        Setting("alignment", :choice, "centre"; options = ["centre", "start", "end"],
            help = "Where in the period the pulse lies")]
end
function about(::Type{<:PulseWidthModulator})
    About("Pulse-width modulator"; group = "Pulses",
        help = "Turns a duty cycle into pulses. The duty cycle is read once in each period.",
        source = "N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 7",
        symbol = "pulses")
end

function inports(::PulseWidthModulator)
    [Port("duty"; help = "Part of the period that is on, 0 to 1")]
end
outports(::PulseWidthModulator) = [Port("gate"; help = "1 while the pulse lasts, else 0")]
feedthrough(::PulseWidthModulator) = [false]       # the duty cycle only counts when a period begins

# States: the number of the period, the times at which its pulse begins and ends, and the stage:
# 0 before the pulse, 1 during it, 2 after it. The discrete state is the time of the start.
initial_continuous(::PulseWidthModulator) = [0.0, 0.0, 0.0, 2.0]
initial_discrete(::PulseWidthModulator) = [0.0]
beginning(b::PulseWidthModulator, n) = (n + b.phase) / b.frequency
stage(x) = x[4] < 0.5 ? 0 : x[4] < 1.5 ? 1 : 2
function nextedge(b::PulseWidthModulator, x)
    s = stage(x)
    return s == 0 ? x[2] : s == 1 ? x[3] : beginning(b, round(x[1]) + 1)
end

function start!(x, z, b::PulseWidthModulator, u, t)
    x[1] = floor(t * b.frequency - b.phase) - 1      # so the present period is due at once
    x[4] = 2
    z[1] = t
    return nothing
end
outputs!(y, ::PulseWidthModulator, x, z, u, t) = (y[1][] = stage(x) == 1; nothing)
condition_count(::PulseWidthModulator) = 1
function conditions!(on, b::PulseWidthModulator, x, z, u, t)
    on[1] = t >= nextedge(b, x) && t > z[1]
    return nothing
end
next_edge(b::PulseWidthModulator, x, z, u, t) = max(nextedge(b, x), nextfloat(z[1]))
function event!(x, b::PulseWidthModulator, k, on, z, u, t)
    while t >= nextedge(b, x) && t > z[1]
        if stage(x) < 2
            x[4] = stage(x) + 1
            continue
        end
        x[1] = round(x[1]) + 1
        duty, now = clamp(u[1][], 0.0, 1.0), beginning(b, x[1])
        before = b.alignment == "centre" ? (1 - duty) / 2 :
                 b.alignment == "start" ? 0.0 : 1 - duty
        x[2] = now + before / b.frequency
        x[3] = duty == 1 ? beginning(b, x[1] + 1) : now + (before + duty) / b.frequency
        x[4] = 0
    end
    return nothing
end
