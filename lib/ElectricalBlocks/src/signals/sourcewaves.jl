# The waves of the sources that circuit simulators have, as a signal and as sources with terminals.
#
# Each wave is made of smooth pieces, and the times at which one piece ends are known. The states
# are the number of the period and of the pieces that have ended in it. So a solver can stop at
# every corner, and no pulse is missed.

import ..ElectricalBlocks: setting_values

const WAVES = ["constant", "sine", "pulse", "exponential", "points", "frequency modulation"]

"One of the usual waves of a source: constant, sine, pulse, exponential, points, or a modulated sine."
struct SourceWave <: SignalBlock
    wave::String
    offset::Float64
    amplitude::Float64
    delay::Float64
    frequency::Float64
    phase::Float64
    damping::Float64
    rise_time::Float64
    width::Float64
    fall_time::Float64
    period::Float64
    rise_time_constant::Float64
    fall_time_constant::Float64
    times::Vector{Float64}
    values::Vector{Float64}
    modulation_index::Float64
    modulation_frequency::Float64
    modulation_phase::Float64
    function SourceWave(given::Vararg{Any, 18})
        b = new(given...)
        no(text, hint = "") = refuse(SourceWave, text, hint)
        if b.wave == "points"
            isempty(b.times) && no("\"times\" is empty.")
            length(b.times) == length(b.values) ||
                no("\"times\" and \"values\" need the same number of points.")
            issorted(b.times) || no("\"times\" cannot go back.")
        end
        b.period == 0 ||
            b.wave in ("pulse", "points") && b.period < last_corner(b) &&
            no(
                "the period of $(b.period) s ends before the wave does, after $(last_corner(b)) s.",
                "0 lets the wave come only once.")
        return b
    end
end
function settings(::Type{<:SourceWave})
    number(name, default, unit, help; more...) = Setting(
        name, :number, default; unit, help, more...)
    seconds(name, default, help; more...) = number(
        name, default, "s", help; NONNEGATIVE..., more...)
    return [
        Setting("wave", :choice, "sine"; options = WAVES,
            help = "The other settings say for which wave they count"),
        number("offset",
            0.0,
            "",
            "Constant: the value. Sine and frequency modulation: the mean value. Pulse and exponential: the value before and after"),
        number("amplitude",
            1.0,
            "",
            "Sine and frequency modulation: the peak value. Pulse and exponential: how far the wave rises above the offset"),
        seconds("delay",
            0.0,
            "All but constant: time at which the wave begins. Before, it has the value of its first moment"),
        number("frequency", 1e3, "Hz",
            "Sine and frequency modulation: the frequency, without modulation";
            NONNEGATIVE...),
        number("phase", 0.0, "rad", "Sine and frequency modulation: the angle at the beginning"),
        number("damping", 0.0, "1/s",
            "Sine: how fast it dies away, as exp(-damping t)"; NONNEGATIVE...),
        seconds("rise_time", 1e-6, "Pulse: time for the rise, 0 for a jump"),
        seconds("width",
            0.5e-3,
            "Pulse: time at the top. Exponential: time from the beginning of the rise to that of the fall"),
        seconds("fall_time", 1e-6, "Pulse: time for the fall, 0 for a jump"),
        seconds("period", 0.0, "Pulse and points: time after which the wave comes again, 0 for only once"),
        number("rise_time_constant", 1e-4, "s",
            "Exponential: time constant of the rise"; POSITIVE...),
        number("fall_time_constant", 1e-4, "s",
            "Exponential: time constant of the fall"; POSITIVE...),
        Setting("times", :numbers, [0.0, 1e-3]; unit = "s", NONNEGATIVE...,
            help = "Points: when they are reached, counted from the delay, in rising order. The same time twice makes a jump"),
        Setting("values", :numbers, [0.0, 1.0];
            help = "Points: the value at each, with straight lines between them"),
        number("modulation_index",
            1.0,
            "",
            "Frequency modulation: how far the angle swings, in radians. The frequency swings by this times the modulation frequency"),
        number("modulation_frequency", 100.0, "Hz",
            "Frequency modulation: how often it swings per second"; NONNEGATIVE...),
        number("modulation_phase", 0.0, "rad", "Frequency modulation: angle of the swing at the beginning")]
end
const NGSPICE = "Definitions of the independent sources: ngspice manual, sections on pulse, sinusoidal, exponential, piece-wise linear and single-frequency FM sources, compared with the program"
function about(::Type{<:SourceWave})
    About("Wave of a source"; group = "Sources",
        help = "The waves that sources have in circuit simulators, as a signal: constant, damped sine, pulse, exponential rise and fall, lines through points, and a sine with a swinging frequency. Every corner is known in advance.",
        source = NGSPICE, symbol = "source_wave")
end
outports(::SourceWave) = [Port("wave"; help = "The present value")]

"How many corners a period has, and the time of corner k after its beginning."
function corners(b::SourceWave)
    b.wave == "constant" && return 0
    return b.wave == "pulse" ? 4 :
           b.wave == "exponential" ? 2 : b.wave == "points" ? length(b.times) : 1
end
function corner(b::SourceWave, k)
    b.wave == "points" && return b.times[k]
    k == 1 && return 0.0
    b.wave == "exponential" && return b.width
    return k == 2 ? b.rise_time :
           k == 3 ? b.rise_time + b.width :
           b.rise_time + b.width + b.fall_time
end
last_corner(b::SourceWave) = corners(b) == 0 ? 0.0 : corner(b, corners(b))
repeats(b::SourceWave) = b.period > 0 && b.wave in ("pulse", "points")

initial_continuous(::SourceWave) = [0.0, 0.0]
wave_begins(b::SourceWave, n) = b.delay + n * b.period
function next_corner(b::SourceWave, x)
    n, k = round(x[1]), tally(x[2])
    k < corners(b) && return wave_begins(b, n) + corner(b, k + 1)
    return repeats(b) ? wave_begins(b, n + 1) : oftype(n, Inf)
end
function start!(x, z, b::SourceWave, u, t)
    x[1] = repeats(b) ? max(0.0, floor((t - b.delay) / b.period) - 1) : 0.0
    x[2] = 0
    return event!(x, b, 1, true, z, u, t)
end
condition_count(::SourceWave) = 1
conditions!(on, b::SourceWave, x, z, u, t) = (on[1] = t >= next_corner(b, x); nothing)
next_edge(b::SourceWave, x, z, u, t) = next_corner(b, x)
function event!(x, b::SourceWave, k, on, z, u, t)
    while t >= next_corner(b, x)
        if tally(x[2]) < corners(b)
            x[2] = tally(x[2]) + 1
        else
            x[1], x[2] = round(x[1]) + 1, 0
        end
    end
    return nothing
end
"The value of the wave in period n after k corners."
function wave_value(b::SourceWave, n, k, t)
    b.wave == "constant" && return b.offset
    since = t - wave_begins(b, n)
    if b.wave == "sine"
        k == 0 && return b.offset + b.amplitude * sin(b.phase)
        return b.offset +
               b.amplitude * exp(-b.damping * since) *
               sin(2pi * b.frequency * since + b.phase)
    elseif b.wave == "frequency modulation"
        k == 0 && (since = zero(since))
        swing = b.modulation_index *
                sin(2pi * b.modulation_frequency * since + b.modulation_phase)
        return b.offset + b.amplitude * sin(2pi * b.frequency * since + b.phase + swing)
    elseif b.wave == "pulse"
        # between two corners there is some time, so nothing is divided by zero
        k == 1 && return b.offset + b.amplitude * since / b.rise_time
        k == 3 && return b.offset + b.amplitude * (corner(b, 4) - since) / b.fall_time
        return k == 2 ? b.offset + b.amplitude : b.offset
    elseif b.wave == "exponential"
        rise = k >= 1 ? -expm1(-since / b.rise_time_constant) : 0.0
        fall = k >= 2 ? -expm1(-(since - b.width) / b.fall_time_constant) : 0.0
        return b.offset + b.amplitude * (rise - fall)
    end
    (k == 0 || k == length(b.times)) && return b.values[max(k, 1)]
    slope = (b.values[k + 1] - b.values[k]) / (b.times[k + 1] - b.times[k])
    return b.values[k] + slope * (since - b.times[k])
end
function outputs!(y, b::SourceWave, x, z, u, t)
    y[1][] = wave_value(b, round(x[1]), tally(x[2]), t)
    return nothing
end

# ---------------------------------------------------------------- sources with terminals

"A source that makes its wave itself, a block with terminals around a [`SourceWave`](@ref)."
abstract type WaveSource <: TerminalBlock end
settings(::Type{<:WaveSource}) = settings(SourceWave)
make(T::Type{<:WaveSource}, given...) = T(SourceWave(given...))
setting_values(b::WaveSource) = setting_values(b.inside)
behaviour(b::WaveSource) = b.inside
terminals(::WaveSource) = ["p", "n"]

"A voltage source with one of the usual waves."
struct WaveVoltageSource <: WaveSource
    inside::SourceWave
end
function about(::Type{<:WaveVoltageSource})
    About("Voltage source with a wave"; group = "Sources",
        help = "The voltage from p to n follows a wave of its own, whatever the current: constant, damped sine, pulse, exponential, lines through points, or a sine with a swinging frequency.",
        source = NGSPICE, symbol = "wave_voltage_source")
end
parts(::WaveVoltageSource) = [Circuits.source("", 1, 2; input = 1)]

"A current source with one of the usual waves."
struct WaveCurrentSource <: WaveSource
    inside::SourceWave
end
function about(::Type{<:WaveCurrentSource})
    About("Current source with a wave"; group = "Sources",
        help = "The current from p through the source to n follows a wave of its own, whatever the voltage: constant, damped sine, pulse, exponential, lines through points, or a sine with a swinging frequency.",
        source = NGSPICE, symbol = "wave_current_source")
end
parts(::WaveCurrentSource) = [Circuits.currentsource("", 1, 2; input = 1)]
