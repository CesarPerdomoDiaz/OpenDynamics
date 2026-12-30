# Controllers that decide about the valves themselves, at the instant at which something happens.
# What they remember is a continuous state with the rate zero, which only events change.
#
# Each position has a condition of its own. Several events can come at the same instant, such as a
# new angle from a sensor just after the first look at it. With a single condition, which simply
# goes on to hold, a simulator would not see that there is something to do once more.

"Three legs with two valves each."
const SIX_GATES = Port("gates"; size = (6,),
    help = "Phase by phase, the upper valve before the lower one")

"""
Turns on the two valves that drive a brushless machine forward in its present position, one step
after the other.
"""
struct SixStepCommutation <: SignalBlock
    pole_pairs::Int
    advance::Float64
    chopping::String
end
function settings(::Type{<:SixStepCommutation})
    [pole_pairs(4),
        Setting(
            "advance", :number, 0.0; unit = "rad", smallest = -pi / 3, largest = pi / 3,
            help = "Electrical angle by which each step comes earlier when the shaft turns forward"),
        Setting("chopping", :choice, "upper"; options = ["upper", "both"],
            help = "Which valves the pulse interrupts. Upper: the current goes on through the lower valve and a diode. Both: it goes back to the supply")]
end
function about(::Type{<:SixStepCommutation})
    About("Six-step commutation"; group = "Control",
        help = "Connects two of the three phases of a brushless machine to the supply, those whose induced voltage is at its flat top. The third is off. A pulse input sets how much of the supply is used.",
        source = "R. Krishnan, Permanent Magnet Synchronous and Brushless DC Motor Drives, chapter on brushless DC machines",
        symbol = "six_step")
end
function inports(::SixStepCommutation)
    [SHAFT_ANGLE,
        Port("drive"; help = "1 drives forward, -1 backward, 0 opens all valves"),
        Port("pulse"; help = "Gate signal of a modulator. Always 1 for the whole supply")]
end
outports(::SixStepCommutation) = [SIX_GATES]
feedthrough(::SixStepCommutation) = [false, true, true]

# The state is the number of the step, 0 to 5, or -1 before the first event. The magnets lie on
# phase a at the angle zero. Step n reaches from 30 + 60n to 90 + 60n degrees.
initial_continuous(::SixStepCommutation) = [-1.0]
initial_discrete(::SixStepCommutation) = [0.0]
start!(x, z, ::SixStepCommutation, u, t) = (z[1] = t; nothing)
step_at(b, angle) = mod(floor(Int, (b.pole_pairs * angle + b.advance) / (pi / 3) - 0.5), 6)
step_now(x) = tally(x[1])
const FED = (2, 3, 3, 1, 1, 2)               # the phase at the upper rail in each step
const DRAINED = (1, 1, 2, 2, 3, 3)           # the phase at the lower rail
function outputs!(y, b::SixStepCommutation, x, z, u, t)
    n, drive, pulse = step_now(x), u[2][], u[3][] > 0.5
    fill!(y[1], 0)
    n in 0:5 && abs(drive) > 0.5 || return nothing
    high, low = drive > 0 ? (FED[n + 1], DRAINED[n + 1]) : (DRAINED[n + 1], FED[n + 1])
    y[1][2high - 1] = pulse
    y[1][2low] = pulse || b.chopping == "upper"
    return nothing
end
condition_count(::SixStepCommutation) = 7
function conditions!(on, b::SixStepCommutation, x, z, u, t)
    n = step_now(x)
    leaves = t > z[1] && step_at(b, u[1][]) != n
    for k in 1:7
        on[k] = leaves && n == k - 2
    end
    return nothing
end
event!(x, b::SixStepCommutation, k, on, z, u, t) = (x[1] = step_at(b, u[1][]); nothing)

"""
Keeps the current of each phase within a band around its reference by switching its leg.
"""
struct HysteresisControl <: SignalBlock
    band::Float64
end
function settings(::Type{<:HysteresisControl})
    [Setting("band", :number, 1.0; unit = "A", POSITIVE...,
        help = "The leg switches when the current is this far from its reference")]
end
function about(::Type{<:HysteresisControl})
    About("Hysteresis current control"; group = "Control",
        help = "Switches each leg of an inverter so that the current of its phase stays near its reference. The frequency of the pulses follows by itself. In a star without neutral the phases disturb each other, and a current can go up to twice as far.",
        source = "D. M. Brod, D. W. Novotny, Current Control of VSI-PWM Inverters, IEEE Transactions on Industry Applications 21 (1985), pages 562-570",
        symbol = "hysteresis")
end
function inports(::HysteresisControl)
    [
        Port("current_reference"; size = (3,), unit = "A", help = "Wanted currents of the phases"),
        TERMINAL_CURRENT]
end
outports(::HysteresisControl) = [SIX_GATES]
feedthrough(::HysteresisControl) = [false, false]

# One state for each phase: 1 if its upper valve is on, 0 if the lower one is.
initial_continuous(::HysteresisControl) = zeros(3)
initial_discrete(::HysteresisControl) = [0.0]
start!(x, z, ::HysteresisControl, u, t) = (z[1] = t; nothing)
function wants_change(b::HysteresisControl, x, u, k)
    e = u[1][k] - u[2][k]
    return x[k] > 0.5 ? e < -b.band : e > b.band
end
function outputs!(y, ::HysteresisControl, x, z, u, t)
    for k in 1:3
        y[1][2k - 1], y[1][2k] = x[k] > 0.5, x[k] <= 0.5
    end
    return nothing
end
condition_count(::HysteresisControl) = 6          # for each phase: leave the lower, leave the upper valve
function conditions!(on, b::HysteresisControl, x, z, u, t)
    for k in 1:3
        leaves = t > z[1] && wants_change(b, x, u, k)
        on[2k - 1], on[2k] = leaves && !(x[k] > 0.5), leaves && x[k] > 0.5
    end
    return nothing
end
function event!(x, b::HysteresisControl, c, on, z, u, t)
    k = cld(c, 2)
    wants_change(b, x, u, k) && (x[k] = x[k] > 0.5 ? 0 : 1)
    return nothing
end
