# Generators: three phases, constant or after a programme, and stairs.

const AMPLITUDE = Setting("amplitude", :number, 325.0;
    help = "Peak value of each phase, in the unit you want at the output")
const WAVE_FREQUENCY = Setting("frequency", :number, 50.0; unit = "Hz",
    help = "Frequency. A negative one turns backwards")
const WAVE_PHASE = Setting("phase", :number, 0.0; unit = "rad",
    help = "Angle of phase a at the time zero. Phase a is largest at the angle zero")
const WAVE_PORT = Port("phases"; size = (3,), help = "The phases a, b, c")
const COUNTED_ANGLE = Port("angle"; unit = "rad",
    help = "Angle of phase a. It counts on over all turns")

"Three phases with the peak value `size` at the angle `w`, in the order a, b, c or a, c, b."
function shifted(size, w, order = 1)
    third = order * 2pi / 3
    return (size * cos(w), size * cos(w - third), size * cos(w + third))
end

"Three sines, each a third of a period after the one before."
struct ThreePhaseSine <: SignalBlock
    amplitude::Float64
    frequency::Float64
    phase::Float64
    offset::Float64
    order::String
end
function settings(::Type{<:ThreePhaseSine})
    [AMPLITUDE, WAVE_FREQUENCY, WAVE_PHASE,
        Setting("offset", :number, 0.0; help = "Added to all three phases"),
        Setting("order", :choice, "a, b, c"; options = ["a, b, c", "a, c, b"],
            help = "Which phase follows which")]
end
function about(::Type{<:ThreePhaseSine})
    About("Three-phase sine"; group = "Sources",
        help = "Three equal sines, a third of a period apart, and their angle.",
        source = "Definition of a balanced set of three phases", symbol = "three_phase_sine")
end
outports(::ThreePhaseSine) = [WAVE_PORT, COUNTED_ANGLE]
function outputs!(y, b::ThreePhaseSine, x, z, u, t)
    w = 2pi * b.frequency * t + b.phase
    y[1] .= shifted(b.amplitude, w, b.order == "a, b, c" ? 1 : -1) .+ b.offset
    y[2][] = w
    return nothing
end

"""
Three phases whose amplitude, frequency and phase follow a programme, with harmonics and unequal
phases.
"""
struct ProgrammedThreePhase <: SignalBlock
    amplitude::Float64
    frequency::Float64
    phase::Float64
    times::Vector{Float64}
    amplitude_factors::Vector{Float64}
    frequency_changes::Vector{Float64}
    phase_changes::Vector{Float64}
    disturbance_factors::Vector{Float64}
    shape::String
    negative_sequence::Float64
    negative_phase::Float64
    zero_sequence::Float64
    zero_phase::Float64
    harmonic_orders::Vector{Float64}
    harmonic_parts::Vector{Float64}
    harmonic_phases::Vector{Float64}
    turned::Vector{Float64}       # turns up to each point of the programme, from its frequency
    function ProgrammedThreePhase(amplitude, frequency, phase, times, amplitude_factors,
            frequency_changes, phase_changes, disturbance_factors, shape, negative_sequence,
            negative_phase, zero_sequence, zero_phase, orders, parts, phases)
        no(text) = refuse(ProgrammedThreePhase, text)
        issorted(times) || no("\"times\" cannot go back.")
        for (name, list) in (("amplitude_factors", amplitude_factors),
            ("frequency_changes", frequency_changes), ("phase_changes", phase_changes),
            ("disturbance_factors", disturbance_factors))
            isempty(list) || length(list) == length(times) ||
                no("\"$name\" has $(length(list)) values, but \"times\" has $(length(times)). Leave it empty if nothing changes.")
        end
        length(orders) == length(parts) ||
            no("\"harmonic_orders\" and \"harmonic_parts\" need the same number of values.")
        isempty(phases) || length(phases) == length(orders) ||
            no("\"harmonic_phases\" needs one value for each harmonic, or none.")
        all(isinteger, orders) || no("\"harmonic_orders\" are whole numbers.")
        f(k) = frequency + (isempty(frequency_changes) ? 0.0 : frequency_changes[k])
        turned = Float64[]
        for k in eachindex(times)
            push!(turned,
                k == 1 ? f(1) * times[1] :
                turned[k - 1] +
                (times[k] - times[k - 1]) *
                (shape == "steps" ? f(k - 1) : (f(k - 1) + f(k)) / 2))
        end
        return new(
            amplitude, frequency, phase, times, amplitude_factors, frequency_changes,
            phase_changes, disturbance_factors, shape, negative_sequence, negative_phase,
            zero_sequence, zero_phase, orders, parts, phases, turned)
    end
end
function settings(::Type{<:ProgrammedThreePhase})
    change(name, help; more...) = Setting(name, :numbers, Float64[]; help, more...)
    part(name, help) = Setting(name, :number, 0.0; help, NONNEGATIVE...)
    angle_(name, help) = Setting(name, :number, 0.0; unit = "rad", help)
    return [AMPLITUDE, WAVE_FREQUENCY, WAVE_PHASE,
        change("times",
            "Points of the programme, in rising order. The same time twice makes a jump. Empty: nothing changes";
            unit = "s", NONNEGATIVE...),
        change("amplitude_factors", "Factor of the amplitude at each point, 1 for no change. Empty: always 1"),
        change("frequency_changes",
            "What is added to the frequency at each point. Empty: nothing"; unit = "Hz"),
        change("phase_changes", "What is added to the angle at each point. Empty: nothing"; unit = "rad"),
        change("disturbance_factors",
            "Factor of the harmonics and of the unequal phases at each point: 0 without, 1 as they are set. Empty: always 1"),
        Setting("shape", :choice, "lines"; options = ["lines", "steps"],
            help = "Straight lines from point to point, or each value until the next point. Before the first point its values hold, after the last one likewise"),
        part("negative_sequence",
            "Peak value of a set that turns backwards, as a part of the amplitude. It makes the phases unequal"),
        angle_("negative_phase", "Its phase"),
        part("zero_sequence",
            "Peak value of a sine that all phases have in common, as a part of the amplitude"),
        angle_("zero_phase", "Its phase"),
        Setting("harmonic_orders", :numbers, Float64[]; smallest = 2.0, largest = 1000.0,
            help = "Orders of the harmonics, such as 5 and 7. Each has the order of phases that it has in a grid: 7 forward, 5 backward, 3 the same in all"),
        Setting("harmonic_parts", :numbers, Float64[]; NONNEGATIVE...,
            help = "Their peak values, as parts of the amplitude"),
        Setting("harmonic_phases", :numbers, Float64[]; unit = "rad",
            help = "Their phases in phase a. Empty: all zero")]
end
function about(::Type{<:ProgrammedThreePhase})
    About("Programmed three-phase wave"; group = "Sources",
        help = "Three phases whose amplitude, frequency and phase go through points, in lines or steps: a voltage dip, a drifting grid, a jump of the angle. Harmonics and unequal phases can be added, also for a while only. The angle is the exact integral of the frequency.",
        source = "Definitions of balanced sets, symmetrical components and harmonics. Harmonic h of a phase that comes later by a third of a period is later by h thirds of its own",
        symbol = "programmed_three_phase")
end
function outports(::ProgrammedThreePhase)
    [WAVE_PORT, COUNTED_ANGLE,
        Port("frequency"; unit = "Hz", help = "The present frequency, without changes of the phase")]
end

# The state is the number of points that have passed.
initial_continuous(::ProgrammedThreePhase) = [0.0]
next_point(b::ProgrammedThreePhase, k) = k < length(b.times) ? b.times[k + 1] : Inf
function pass!(x, b::ProgrammedThreePhase, t)
    while t >= next_point(b, Int(round(x[1])))
        x[1] = round(x[1]) + 1
    end
    return nothing
end
start!(x, z, b::ProgrammedThreePhase, u, t) = (x[1] = 0; pass!(x, b, t))
condition_count(::ProgrammedThreePhase) = 1
function conditions!(on, b::ProgrammedThreePhase, x, z, u, t)
    on[1] = t >= next_point(b, Int(round(x[1])))
    return nothing
end
next_edge(b::ProgrammedThreePhase, x, z, u, t) = next_point(b, Int(round(x[1])))
event!(x, b::ProgrammedThreePhase, k, on, z, u, t) = pass!(x, b, t)

"The value and the slope of a list after k points, `since` the last of them."
function along(b::ProgrammedThreePhase, list, k, since, otherwise)
    isempty(list) && return (otherwise, 0.0)
    (b.shape == "steps" || k == 0 || k == length(list)) && return (list[max(k, 1)], 0.0)
    slope = (list[k + 1] - list[k]) / (b.times[k + 1] - b.times[k])
    return (list[k] + slope * since, slope)
end
function outputs!(y, b::ProgrammedThreePhase, x, z, u, t)
    k = Int(round(x[1]))
    since = t - (k == 0 ? 0.0 : b.times[k])
    factor, _ = along(b, b.amplitude_factors, k, since, 1.0)
    change, rise = along(b, b.frequency_changes, k, since, 0.0)
    later, _ = along(b, b.phase_changes, k, since, 0.0)
    disturbed, _ = along(b, b.disturbance_factors, k, since, 1.0)
    f = b.frequency + change
    turns = (k == 0 ? 0.0 : b.turned[k]) + (f - rise * since / 2) * since
    w = 2pi * turns + b.phase + later
    all_ = b.amplitude * factor
    size = all_ * disturbed
    y[1] .= shifted(all_, w) .+
            shifted(size * b.negative_sequence, w + b.negative_phase, -1) .+
            size * b.zero_sequence * cos(w + b.zero_phase)
    for j in eachindex(b.harmonic_orders)
        h = b.harmonic_orders[j]
        p = isempty(b.harmonic_phases) ? 0.0 : b.harmonic_phases[j]
        y[1] .+= shifted(size * b.harmonic_parts[j], h * w + p, h)
    end
    y[2][] = w
    y[3][] = f
    return nothing
end

"A value that rises or falls in equal steps."
struct StairGenerator <: SignalBlock
    first_value::Float64
    step::Float64
    steps::Int
    duration::Float64
    delay::Float64
    afterwards::String
end
function settings(::Type{<:StairGenerator})
    [
        Setting("first_value", :number, 0.0; help = "Value of the first stair"),
        Setting("step", :number, 1.0; help = "From one stair to the next, negative to go down"),
        Setting("steps", :whole, 5; smallest = 1.0, largest = 1e6,
            help = "How many steps there are. Stairs are one more"),
        Setting(
            "duration", :number, 0.1; unit = "s", help = "Time on each stair", POSITIVE...),
        Setting("delay", :number, 0.0; unit = "s", NONNEGATIVE...,
            help = "Time at which it begins. The first value holds before"),
        Setting(
            "afterwards", :choice, "stay"; options = ["stay", "begin again", "go back"],
            help = "What follows the last stair: it holds, the first one comes again, or the same stairs lead back, up and down without end")]
end
function about(::Type{<:StairGenerator})
    About("Stairs"; group = "Sources",
        help = "A value that rises or falls in equal steps, once or again and again. For any other list of values take the programmed signal.",
        source = "Definition: first value plus number of the stair times step",
        symbol = "stairs")
end
outports(::StairGenerator) = [Port("value"; help = "The present stair")]
# The state is the number of stairs that have ended.
initial_continuous(::StairGenerator) = [0.0]
next_stair(b::StairGenerator, x) = b.delay + (round(x[1]) + 1) * b.duration
function start!(x, z, b::StairGenerator, u, t)
    x[1] = max(0.0, floor((t - b.delay) / b.duration) - 1)
    return event!(x, b, 1, true, z, u, t)
end
"The present stair, counted from zero."
function stair(b::StairGenerator, x)
    n, k = b.steps, round(x[1])
    b.afterwards == "stay" && return min(k, n)
    b.afterwards == "begin again" && return mod(k, n + 1)
    k = mod(k, 2n)
    return k <= n ? k : 2n - k
end
function outputs!(y, b::StairGenerator, x, z, u, t)
    (y[1][] = b.first_value + stair(b, x) * b.step; nothing)
end
condition_count(::StairGenerator) = 1
conditions!(on, b::StairGenerator, x, z, u, t) = (on[1] = t >= next_stair(b, x); nothing)
next_edge(b::StairGenerator, x, z, u, t) = next_stair(b, x)
function event!(x, b::StairGenerator, k, on, z, u, t)
    while t >= next_stair(b, x)
        x[1] = round(x[1]) + 1
    end
    return nothing
end
