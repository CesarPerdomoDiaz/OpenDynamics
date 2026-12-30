# Phase-locked loops: angle, frequency and amplitude of one or three voltages.
#
# The voltage is a vector in standing axes. Seen from axes that turn with the estimated angle, its
# q component shows how far the estimate is off. A controller with a proportional and an integral
# part turns the axes until it is zero. Dividing by the length of the vector makes the loop as
# fast at a low voltage as at a high one.
#
# With one phase the second axis is missing. A filter that is tuned to the present frequency
# delivers it: x1 follows the voltage, and x2 follows a quarter turn later. With three phases two
# such filters give the positive sequence alone.

"Angle, frequency and amplitude of a voltage with one or three phases."
struct PhaseLockedLoop <: SignalBlock
    phases::String
    filter::Bool
    frequency::Float64
    natural_frequency::Float64
    damping::Float64
    filter_gain::Float64
    smallest_amplitude::Float64
    function PhaseLockedLoop(
            phases, filter, frequency, natural_frequency, damping, filter_gain,
            smallest_amplitude)
        # With the filter as a lag of 2/(gain * w) the linear model is stable below this limit.
        limit = damping * filter_gain * 2pi * frequency
        (filter || phases == "one") && natural_frequency >= limit &&
            refuse(PhaseLockedLoop,
                "with the filter the loop is unstable from a natural frequency of $(round(limit; sigdigits = 3)) rad/s on.",
                "Values up to a third of that work well.")
        return new(phases, filter, frequency, natural_frequency, damping, filter_gain,
            smallest_amplitude)
    end
end
function settings(::Type{<:PhaseLockedLoop})
    [
        Setting("phases", :choice, "three"; options = ["three", "one"],
            help = "Phases of the voltage"),
        Setting("filter", :flag, true;
            help = "Take only the positive sequence of three phases, so that unequal phases do no harm. It makes the loop slower. One phase always needs the filter"),
        Setting("frequency", :number, 50.0; unit = "Hz", POSITIVE...,
            help = "Usual frequency, with which the loop starts. The filter follows from half to one and a half times this value"),
        Setting("natural_frequency", :number, 100.0; unit = "rad/s", POSITIVE...,
            help = "How fast the loop is. With the filter it has to stay well below damping * filter_gain * 2π * frequency"),
        Setting("damping", :number, 0.7; POSITIVE...,
            help = "Damping of the loop, 1 for no oscillation"),
        Setting("filter_gain", :number, 1.4; POSITIVE...,
            help = "Width of the filter: a smaller value suppresses harmonics better and reacts later"),
        Setting("smallest_amplitude", :number, 1.0; unit = "V", POSITIVE...,
            help = "Below this amplitude the loop reacts less and less. Without a voltage it keeps its frequency")]
end
function about(::Type{<:PhaseLockedLoop})
    About("Phase-locked loop"; group = "Measurements",
        help = "Angle, frequency and amplitude of a voltage. At the start it assumes the usual frequency, the angle 0 and the amplitude 0; the outputs are right only after it has locked, some 5/(damping * natural frequency) seconds later.",
        source = "Loop and filter: Y. Han, M. Luo, X. Zhao, J. M. Guerrero, L. Xu, Comparative Performance Evaluation of Orthogonal-Signal-Generators-Based Single-Phase PLL Algorithms, IEEE Transactions on Power Electronics 31 (2016) 5; one phase: M. Ciobotaru, R. Teodorescu, F. Blaabjerg, A new single-phase PLL structure based on second order generalized integrator, PESC 2006; positive sequence: P. Rodriguez and others, New positive-sequence voltage detector for grid synchronization of power converters under faulty grid conditions, PESC 2006",
        symbol = "pll")
end
single(b::PhaseLockedLoop) = b.phases == "one"
function inports(b::PhaseLockedLoop)
    [channel_port("voltage", single(b) ? 1 : 3, "What the loop follows"; unit = "V")]
end
function outports(::PhaseLockedLoop)
    [
        Port("angle"; unit = "rad",
            help = "Angle from -π to π. The voltage of phase a is largest at zero"),
        Port("frequency"; unit = "Hz",
            help = "Frequency from the integral part of the loop. It does not jump with the angle"),
        Port("amplitude"; unit = "V",
            help = "Peak value of the voltage, smoothed with the time constant 1/natural_frequency")]
end
feedthrough(::PhaseLockedLoop) = [false]

# States: angle, speed in rad/s, amplitude, and the two filters.
initial_continuous(b::PhaseLockedLoop) = [0.0, 2pi * b.frequency, 0, 0, 0, 0, 0]
function outputs!(y, ::PhaseLockedLoop, x, z, u, t)
    (foreach((q, v) -> q[] = v, y, (x[1], x[2] / 2pi, x[3])); nothing)
end

"The rates of a filter for the signal v that is tuned to the speed w."
quadrature(v, x1, x2, w, gain) = (w * (gain * (v - x1) - x2), w * x1)
function derivatives!(dx, b::PhaseLockedLoop, x, z, u, t)
    v = u[1]
    alpha, beta = single(b) ? (v[1], zero(v[1])) : clarke(v[1], v[2], v[3])
    w = clamp(x[2], pi * b.frequency, 3pi * b.frequency)
    if single(b) || b.filter
        dx[4], dx[5] = quadrature(alpha, x[4], x[5], w, b.filter_gain)
        dx[6], dx[7] = single(b) ? (zero(alpha), zero(alpha)) :
                       quadrature(beta, x[6], x[7], w, b.filter_gain)
        # x[5] and x[7] are a quarter turn behind: this is what the negative sequence cancels in
        alpha, beta = single(b) ? (x[4], x[5]) : ((x[4] - x[7]) / 2, (x[5] + x[6]) / 2)
    else
        dx[4] = dx[5] = dx[6] = dx[7] = 0
    end
    size = hypot(alpha, beta)
    off = park(alpha, beta, x[1])[2] / max(size, b.smallest_amplitude)
    dx[1] = x[2] + 2b.damping * b.natural_frequency * off
    dx[2] = b.natural_frequency^2 * off
    dx[3] = b.natural_frequency * (size - x[3])
    return nothing
end

# The angle starts again after each turn, so that it does not grow without limit.
condition_count(::PhaseLockedLoop) = 1
conditions!(on, ::PhaseLockedLoop, x, z, u, t) = (on[1] = !(-pi <= x[1] < pi); nothing)
function event!(x, ::PhaseLockedLoop, k, on, z, u, t)
    while !(-pi <= x[1] < pi)
        x[1] = wrap(x[1])
    end
    return nothing
end
