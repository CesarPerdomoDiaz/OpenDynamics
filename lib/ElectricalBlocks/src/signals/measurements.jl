# Measurements over one period: mean and RMS value, harmonics, distortion, power, sequences.
#
# All of them are averages over a window that moves along. A window needs the past, but the number
# of states is fixed. So the window is divided into parts. Within a part a state integrates, which
# is exact also across the edges of pulses. When the part ends, its integral takes the place of the
# oldest one, and the results are renewed. Between those moments they do not change.
#
# If the frequency is a setting, the end of each part is known in advance, as in pulses.jl. If it
# is an input, the block counts turns and a part ends when its share of a turn has passed.

"Averages over one period. A type says what it averages and what it makes of the averages."
abstract type PeriodMeasurement <: SignalBlock end

# What a type has to say: how many averages it needs, the value of number k at this moment, for
# the angle `w` of the fundamental, and the outputs `y` from the averages `m`. `x[m + k]` is
# average number k.
function averages end
function momentary end
function results! end

const FREQUENCY = Setting("frequency", :number, 50.0; unit = "Hz", POSITIVE...,
    help = "One period of it is the window. With \"frequency_input\" the usual frequency: the input counts from a tenth to ten times this value")
const WINDOW = [
    FREQUENCY,
    Setting("frequency_input", :flag, false;
        help = "The frequency comes from an input, for example from a phase-locked loop"),
    Setting("parts", :whole, 4; smallest = 1.0, largest = 200.0,
        help = "How often in a period the results are renewed"),
    Setting("initial", :number, 0.0;
        help = "What all outputs show until the first full period has passed. Until then the output \"ready\" is 0")]
const RENEWED = "The results belong to the last full period and are renewed several times in each, see \"parts\". Before the first period has passed they show the setting \"initial\"."
const FREQUENCY_PORT = Port("frequency"; unit = "Hz", help = "Frequency of the fundamental")
const READY_PORT = Port("ready"; help = "1 when the results are measured, 0 during the first period")
with_frequency(b, ports) = b.frequency_input ? [ports; FREQUENCY_PORT] : ports
channel_port(name, n, help; unit = "") = Port(name; size = n == 1 ? () : (n,), unit, help)
function channels(help)
    Setting("channels", :whole, 1; smallest = 1.0, largest = 100.0, help)
end

# States: how many parts have ended; the share of the present part that has passed (only with the
# input); then the averages over the window; then the integrals of the present part, the last of
# them for its duration; then those of all parts, one after the other. Integrals are divided by
# the usual duration of a part, so that they are as large as what is measured.
# The discrete state is the time of the start.
const PARTS_DONE, SHARE = 1, 2
present(b) = 2 + averages(b)
stored(b, j) = present(b) + (j + 1) * (averages(b) + 1)
initial_continuous(b::PeriodMeasurement) = zeros(stored(b, b.parts))
initial_discrete(::PeriodMeasurement) = [0.0]
start!(x, z, ::PeriodMeasurement, u, t) = (z[1] = t; nothing)
feedthrough(b::PeriodMeasurement) = fill(false, length(inports(b)))
done(x) = round(x[PARTS_DONE])

"Turns of the fundamental per second."
function turning(b, u)
    b.frequency_input ? clamp(u[end][], b.frequency / 10, 10b.frequency) : b.frequency
end
"The angle of the fundamental. It is zero at the time zero, or at the start if its frequency is an input."
function fundamental(b, x, t)
    b.frequency_input || return 2pi * rem(b.frequency * t, 1)
    return 2pi * (mod(done(x), b.parts) + x[SHARE]) / b.parts
end
function derivatives!(dx, b::PeriodMeasurement, x, z, u, t)
    fill!(dx, 0)
    n, p, w = averages(b), present(b), fundamental(b, x, t)
    scale = b.frequency * b.parts
    b.frequency_input && (dx[SHARE] = turning(b, u) * b.parts)
    for k in 1:n
        dx[p + k] = scale * momentary(b, k, u, w)
    end
    dx[p + n + 1] = scale
    return nothing
end

condition_count(::PeriodMeasurement) = 1
"When the present part ends, if that is known in advance."
part_ends(b, x, z) = z[1] + (done(x) + 1) / (b.frequency * b.parts)
part_over(b, x, z, t) = b.frequency_input ? x[SHARE] >= 1 : t >= part_ends(b, x, z)
conditions!(on, b::PeriodMeasurement, x, z, u, t) = (on[1] = part_over(b, x, z, t); nothing)
next_edge(b::PeriodMeasurement, x, z, u, t) = b.frequency_input ? Inf : part_ends(b, x, z)
function event!(x, b::PeriodMeasurement, k, on, z, u, t)
    n, p = averages(b), present(b)
    while part_over(b, x, z, t)
        place = stored(b, mod(Int(done(x)), b.parts))
        for i in 1:(n + 1)
            x[place + i] = x[p + i]
            x[p + i] = 0
        end
        x[PARTS_DONE] = done(x) + 1
        b.frequency_input && (x[SHARE] -= 1)
        done(x) >= b.parts || continue
        for i in 1:n
            total = duration = 0.0
            for j in 0:(b.parts - 1)
                total += x[stored(b, j) + i]
                duration += x[stored(b, j) + n + 1]
            end
            x[2 + i] = total / duration
        end
    end
    return nothing
end
function outputs!(y, b::PeriodMeasurement, x, z, u, t)
    if done(x) >= b.parts
        results!(y, b, x, 2)
        y[end][] = 1
    else
        foreach(v -> fill!(v, b.initial), y)
        y[end][] = 0
    end
    return nothing
end

"The phasor `A cis(p)` of `A cos(h w + p)`, from its averages with `cos(h w)` and `sin(h w)`."
phasor(x, k) = complex(2x[k], -2x[k + 1])
"Number k = 1 or 2: a value times the cosine or the sine of an angle."
turned(v, k, w) = v * (k == 1 ? cos(w) : sin(w))

# ---------------------------------------------------------------- one signal

"Mean value over one period."
struct MovingAverage <: PeriodMeasurement
    channels::Int
    frequency::Float64
    frequency_input::Bool
    parts::Int
    initial::Float64
end
function settings(::Type{<:MovingAverage})
    [channels("Signals, each with a mean value of its own"); WINDOW]
end
function about(::Type{<:MovingAverage})
    About("Moving average"; group = "Measurements",
        help = "Mean value over the last period of a frequency. $RENEWED",
        source = "Definition of the mean value: the integral over a period, divided by its duration",
        symbol = "average")
end
function inports(b::MovingAverage)
    with_frequency(b, [channel_port("signal", b.channels, "What is measured")])
end
function outports(b::MovingAverage)
    [channel_port("mean", b.channels, "Mean value of the last period"), READY_PORT]
end
averages(b::MovingAverage) = b.channels
momentary(::MovingAverage, k, u, w) = u[1][k]
results!(y, b::MovingAverage, x, m) = foreach(k -> y[1][k] = x[m + k], 1:(b.channels))

"RMS value over one period."
struct RmsMeasurement <: PeriodMeasurement
    channels::Int
    frequency::Float64
    frequency_input::Bool
    parts::Int
    initial::Float64
end
function settings(::Type{<:RmsMeasurement})
    [channels("Signals, each with an RMS value of its own"); WINDOW]
end
function about(::Type{<:RmsMeasurement})
    About("RMS value"; group = "Measurements",
        help = "Root of the mean square over the last period, with the mean value and all harmonics. $RENEWED",
        source = "Definition of the RMS value: the root of the mean of the square over a period",
        symbol = "rms")
end
function inports(b::RmsMeasurement)
    with_frequency(b, [channel_port("signal", b.channels, "What is measured")])
end
function outports(b::RmsMeasurement)
    [channel_port("rms", b.channels, "RMS value of the last period"), READY_PORT]
end
averages(b::RmsMeasurement) = b.channels
momentary(::RmsMeasurement, k, u, w) = u[1][k]^2
function results!(y, b::RmsMeasurement, x, m)
    foreach(k -> y[1][k] = sqrt(max(x[m + k], 0.0)), 1:(b.channels))
end

"Amplitude and phase of chosen harmonics."
struct HarmonicMeasurement <: PeriodMeasurement
    orders::Vector{Float64}
    frequency::Float64
    frequency_input::Bool
    parts::Int
    initial::Float64
    function HarmonicMeasurement(orders, frequency, frequency_input, parts, initial)
        isempty(orders) && refuse(HarmonicMeasurement, "\"orders\" is empty.")
        all(isinteger, orders) ||
            refuse(HarmonicMeasurement,
                "\"orders\" are whole numbers, but one is $(orders[findfirst(!isinteger, orders)]).")
        return new(orders, frequency, frequency_input, parts, initial)
    end
end
function settings(::Type{<:HarmonicMeasurement})
    [Setting("orders", :numbers, [1.0]; smallest = 0.0, largest = 1000.0,
         help = "Which harmonics: 1 is the fundamental, 0 the mean value"); WINDOW]
end
function about(::Type{<:HarmonicMeasurement})
    About("Harmonics"; group = "Measurements",
        help = "Amplitude and phase of chosen harmonics. Harmonic h is A cos(h w t + phase), with t from the time zero, or from the start of the run if the frequency is an input. For the order 0 the amplitude is the mean value with its sign. $RENEWED",
        source = "Fourier series: the coefficients are averages over a period",
        symbol = "harmonics")
end
function inports(b::HarmonicMeasurement)
    with_frequency(b, [Port("signal"; help = "What is measured")])
end
function outports(b::HarmonicMeasurement)
    n = length(b.orders)
    return [channel_port("amplitude", n, "Peak value of each harmonic"),
        channel_port("phase", n, "Phase of each harmonic, from -π to π"; unit = "rad"), READY_PORT]
end
averages(b::HarmonicMeasurement) = 2length(b.orders)
function momentary(b::HarmonicMeasurement, k, u, w)
    return turned(u[1][], mod1(k, 2), b.orders[(k + 1) ÷ 2] * w)
end
function results!(y, b::HarmonicMeasurement, x, m)
    for (i, h) in enumerate(b.orders)
        c = phasor(x, m + 2i - 1)
        y[1][i] = h == 0 ? x[m + 2i - 1] : abs(c)
        y[2][i] = h == 0 ? 0.0 : angle(c)
    end
    return nothing
end

"Total harmonic distortion."
struct DistortionMeasurement <: PeriodMeasurement
    relative_to::String
    frequency::Float64
    frequency_input::Bool
    parts::Int
    initial::Float64
end
function settings(::Type{<:DistortionMeasurement})
    [Setting("relative_to", :choice, "fundamental"; options = ["fundamental", "total"],
         help = "RMS value of all harmonics divided by that of the fundamental, or by that of the whole signal without its mean value");
     WINDOW]
end
function about(::Type{<:DistortionMeasurement})
    About("Total harmonic distortion"; group = "Measurements",
        help = "RMS value of all harmonics from the second on, up to any order, relative to the fundamental. The mean value does not count. 0.05 means 5 %. Without a fundamental the ratio has no limit, and the output stays at 10⁹. $RENEWED",
        source = "A. Arranz-Gimon and others, A Review of Total Harmonic Distortion Factors for the Measurement of Harmonic and Interharmonic Pollution in Modern Power Systems, Energies 14 (2021) 6467, equation 1; the harmonics follow from the RMS value less mean value and fundamental",
        symbol = "distortion")
end
function inports(b::DistortionMeasurement)
    with_frequency(b, [Port("signal"; help = "What is measured")])
end
function outports(::DistortionMeasurement)
    [Port("distortion"; help = "Total harmonic distortion of the last period"),
        Port("fundamental"; help = "RMS value of the fundamental"),
        Port("harmonics"; help = "RMS value of all harmonics from the second on"), READY_PORT]
end
averages(::DistortionMeasurement) = 4
function momentary(::DistortionMeasurement, k, u, w)
    v = u[1][]
    return k == 1 ? v : k == 2 ? v^2 : turned(v, k - 2, w)
end
function results!(y, b::DistortionMeasurement, x, m)
    varying = max(x[m + 2] - x[m + 1]^2, 0.0)           # square of the RMS value without the mean
    first_ = min(abs2(phasor(x, m + 3)) / 2, varying)
    rest = varying - first_
    base = b.relative_to == "total" ? varying : first_
    y[1][] = rest == 0 ? 0.0 : sqrt(rest / max(base, 1e-18rest))
    y[2][] = sqrt(first_)
    y[3][] = sqrt(rest)
    return nothing
end

# ---------------------------------------------------------------- power and sequences

"Active, reactive and apparent power over one period, with one or more phases."
struct PowerMeasurement <: PeriodMeasurement
    phases::Int
    frequency::Float64
    frequency_input::Bool
    parts::Int
    initial::Float64
end
function settings(::Type{<:PowerMeasurement})
    [Setting("phases", :whole, 3; smallest = 1.0, largest = 6.0,
         help = "How many voltages and currents there are. The results are those of all together");
     WINDOW]
end
function about(::Type{<:PowerMeasurement})
    About("Power over a period"; group = "Measurements",
        help = "Active power with all harmonics, reactive power of the fundamental, positive if the current lags, and apparent power from the RMS values of all phases together. The current of a neutral wire is not counted. IEEE Std 1459 counts it, so its apparent power differs if that wire is loaded. $RENEWED",
        source = "N. Muñoz-Galeano, J. C. Alfonso-Gil, S. Orts-Grau, S. Seguí-Chilet, F. J. Gimeno-Sales, Instantaneous approach to IEEE Std. 1459 power terms and quality indices, Electric Power Systems Research 125 (2015), equations 6 to 8 for the apparent power",
        symbol = "power")
end
function inports(b::PowerMeasurement)
    with_frequency(b,
        [
            channel_port("voltage", b.phases,
                "Voltage of each phase. Three wires: against their mean value";
                unit = "V"),
            channel_port("current", b.phases, "Current of each phase"; unit = "A")])
end
function outports(::PowerMeasurement)
    [Port("active"; unit = "W", help = "Mean value of the power"),
        Port("reactive"; unit = "var", help = "Reactive power of the fundamental"),
        Port("apparent"; unit = "VA", help = "Product of the RMS values of all voltages and of all currents"),
        Port("power_factor"; help = "Active over apparent power, 0 without power"), READY_PORT]
end
averages(b::PowerMeasurement) = 3 + 4b.phases
function momentary(b::PowerMeasurement, k, u, w)
    if k > 3
        i, j = fldmod1(k - 3, 4)
        return turned(u[j <= 2 ? 1 : 2][i], mod1(j, 2), w)
    end
    s = 0.0
    for i in 1:(b.phases)
        v, c = u[1][i], u[2][i]
        s += k == 1 ? v * c : k == 2 ? v^2 : c^2
    end
    return s
end
function results!(y, b::PowerMeasurement, x, m)
    active, reactive = x[m + 1], 0.0
    for i in 1:(b.phases)
        v, c = phasor(x, m + 4i), phasor(x, m + 4i + 2)
        reactive += imag(v * conj(c)) / 2
    end
    apparent = sqrt(max(x[m + 2], 0.0) * max(x[m + 3], 0.0))
    y[1][], y[2][], y[3][] = active, reactive, apparent
    y[4][] = apparent == 0 ? 0.0 : active / apparent
    return nothing
end

"Power of three phases at every moment."
struct InstantaneousPower <: SignalBlock end
function about(::Type{<:InstantaneousPower})
    About("Power of the instant"; group = "Measurements",
        help = "Active and reactive power of three phases at every moment, without a window. With balanced sines both are constant. The reactive power is positive if the current lags.",
        source = "H. Akagi, Y. Kanazawa, A. Nabae, Instantaneous Reactive Power Compensators Comprising Switching Devices without Energy Storage Components, IEEE Transactions on Industry Applications IA-20 (1984) 3",
        symbol = "power")
end
function inports(::InstantaneousPower)
    [Port("voltage"; size = (3,), unit = "V", help = "Voltages of the phases a, b, c"),
        Port("current"; size = (3,), unit = "A", help = "Currents of the phases a, b, c")]
end
function outports(::InstantaneousPower)
    [
        Port("active"; unit = "W", help = "Sum of voltage times current, with the zero component"),
        Port("reactive"; unit = "var", help = "Power that only goes back and forth between the phases"),
        Port("zero"; unit = "W", help = "What the zero components add to the active power")]
end
function outputs!(y, ::InstantaneousPower, x, z, u, t)
    va, vb, v0 = clarke(u[1][1], u[1][2], u[1][3])
    ia, ib, i0 = clarke(u[2][1], u[2][2], u[2][3])
    y[3][] = 3v0 * i0
    y[1][] = 1.5 * (va * ia + vb * ib) + 3v0 * i0
    y[2][] = 1.5 * (vb * ia - va * ib)
    return nothing
end

"Positive, negative and zero sequence of three phases."
struct SequenceMeasurement <: PeriodMeasurement
    order::Int
    frequency::Float64
    frequency_input::Bool
    parts::Int
    initial::Float64
end
function settings(::Type{<:SequenceMeasurement})
    [Setting("order", :whole, 1; smallest = 1.0, largest = 1000.0,
         help = "Which harmonic is split, 1 for the fundamental"); WINDOW]
end
function about(::Type{<:SequenceMeasurement})
    About("Sequences of three phases"; group = "Measurements",
        help = "Splits the fundamental of three phases, or one harmonic, into positive, negative and zero sequence. Phases are those of phase a, counted as in the block for harmonics. $RENEWED",
        source = "$(about(SymmetricalComponents).source), with the phasors from the Fourier series",
        symbol = "sequence")
end
function inports(b::SequenceMeasurement)
    with_frequency(b, [Port("phases"; size = (3,), help = "The phases a, b, c")])
end
function outports(::SequenceMeasurement)
    [
        Port("amplitude"; size = (3,), help = "Peak values of positive, negative and zero sequence"),
        Port("phase"; size = (3,), unit = "rad", help = "Their phases, from -π to π"), READY_PORT]
end
averages(::SequenceMeasurement) = 6
function momentary(b::SequenceMeasurement, k, u, w)
    i, j = fldmod1(k, 2)
    return turned(u[1][i], j, b.order * w)
end
function results!(y, ::SequenceMeasurement, x, m)
    s = sequences(phasor(x, m + 1), phasor(x, m + 3), phasor(x, m + 5))
    y[1] .= abs.(s)
    y[2] .= angle.(s)
    return nothing
end
