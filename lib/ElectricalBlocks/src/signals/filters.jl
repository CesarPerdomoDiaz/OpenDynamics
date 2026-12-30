# Filters that are tuned by a signal, and integrators that start again at a limit.

"A sampled block whose outputs are its first states, so that nothing passes at once."
abstract type RecallingBlock <: SampledBlock end
feedthrough(b::RecallingBlock) = fill(false, length(inports(b)))
"The next states."
function recall end
function outputs!(y, ::RecallingBlock, x, z, u, t)
    y[1][] = z[1]
    return nothing
end
function update!(znext, b::RecallingBlock, x, z, u, t)
    foreach((k, v) -> znext[k] = v, eachindex(znext), recall(b, z, u))
    return nothing
end

const INITIAL = Setting("initial", :number, 0.0; help = "The output at the start")
const SMALLEST_TIME = Setting(
    "smallest_time_constant", :number, 1e-6; unit = "s", POSITIVE...,
    help = "A smaller time constant at the input counts as this one, because the filter would become endlessly fast")
const TIME_PORT = Port("time_constant"; unit = "s", help = "Time constant of the filter")
const FILTERED = Port("filtered"; help = "The smoothed signal")
const LAG_SOURCE = "Differential equation of the first order: time constant * dy/dt = signal - y"

"Low-pass filter of the first order whose time constant is a signal."
struct VariableLowPass <: SignalBlock
    smallest_time_constant::Float64
    initial::Float64
end
settings(::Type{<:VariableLowPass}) = [SMALLEST_TIME, INITIAL]
function about(::Type{<:VariableLowPass})
    About("Low-pass filter with variable time constant"; group = "Filters",
        help = "Smooths a signal. The time constant is an input and may change at any time; the output does not jump when it does.",
        source = LAG_SOURCE, symbol = "variable_low_pass")
end
inports(::VariableLowPass) = [Port("signal"; help = "What is smoothed"), TIME_PORT]
outports(::VariableLowPass) = [FILTERED]
feedthrough(::VariableLowPass) = [false, false]
initial_continuous(b::VariableLowPass) = [b.initial]
outputs!(y, ::VariableLowPass, x, z, u, t) = (y[1][] = x[1]; nothing)
function derivatives!(dx, b::VariableLowPass, x, z, u, t)
    dx[1] = (u[1][] - x[1]) / max(u[2][], b.smallest_time_constant)
    return nothing
end

"The same filter in steps."
struct SampledLowPass <: RecallingBlock
    smallest_time_constant::Float64
    initial::Float64
    sampling_frequency::Float64
end
settings(::Type{<:SampledLowPass}) = [SMALLEST_TIME, INITIAL, sampling(10e3)]
function about(::Type{<:SampledLowPass})
    About("Sampled low-pass filter with variable time constant"; group = "Filters",
        help = "Smooths a signal in steps. At every sample it has the value of the continuous filter whose inputs are held between the samples.",
        source = "$LAG_SOURCE. Its exact solution over one sample", symbol = "variable_low_pass")
end
inports(::SampledLowPass) = [Port("signal"; help = "What is smoothed"), TIME_PORT]
outports(::SampledLowPass) = [FILTERED]
memory(b::SampledLowPass) = [b.initial]
function recall(b::SampledLowPass, z, u)
    return (z[1] -
            expm1(-period(b) / max(u[2][], b.smallest_time_constant)) * (u[1][] - z[1]),)
end

"Filter of the second order whose frequency is a signal."
struct VariableSecondOrderFilter <: SignalBlock
    passes::String
    damping::Float64
end
function settings(::Type{<:VariableSecondOrderFilter})
    [
        Setting(
            "passes", :choice, "low"; options = ["low", "high", "band", "all but a band"],
            help = "What it lets through: frequencies below the one at the input, above it, around it, or all but those around it"),
        Setting("damping", :number, 0.7; POSITIVE...,
            help = "A small value gives a peak at the frequency, or a narrow band")]
end
function about(::Type{<:VariableSecondOrderFilter})
    About("Second-order filter with variable frequency"; group = "Filters",
        help = "Low-pass, high-pass, band-pass or notch filter whose frequency is an input, for example from a phase-locked loop. In the middle of its band, or far on the side it lets through, the gain is 1.",
        source = "Transfer functions of the second order, w²/(s² + 2 d w s + w²) and its relatives, as two integrators whose speed follows w",
        symbol = "second_order_filter")
end
function inports(::VariableSecondOrderFilter)
    [Port("signal"; help = "What is filtered"),
        Port("frequency";
            unit = "Hz",
            help = "Frequency of the filter. Below zero counts as zero, where everything stands still")]
end
outports(::VariableSecondOrderFilter) = [FILTERED]
feedthrough(b::VariableSecondOrderFilter) = [b.passes in ("high", "all but a band"), false]
initial_continuous(::VariableSecondOrderFilter) = [0.0, 0.0]
function outputs!(y, b::VariableSecondOrderFilter, x, z, u, t)
    band = 2b.damping * x[2]
    y[1][] = b.passes == "low" ? x[1] :
             b.passes == "band" ? band :
             b.passes == "high" ? u[1][] - x[1] - band : u[1][] - band
    return nothing
end
function derivatives!(dx, b::VariableSecondOrderFilter, x, z, u, t)
    w = 2pi * max(u[2][], 0.0)
    dx[1] = w * x[2]
    dx[2] = w * (u[1][] - x[1] - 2b.damping * x[2])
    return nothing
end

# ---------------------------------------------------------------- integrators for angles

const RANGE = [
    Setting("lower", :number, 0.0; help = "Lower end of the range, which belongs to it"),
    Setting("upper", :number, 2pi;
        help = "Upper end of the range. From here the value goes on at the lower end"),
    INITIAL]
function checkrange(T, lower, upper, initial)
    lower < upper || refuse(T, "\"upper\" has to be above \"lower\".")
    lower <= initial < upper || refuse(T, "\"initial\" lies outside the range.")
end
const RATE_PORT = Port("rate"; help = "What is integrated, for example a speed")
const WRAPPED = Port("value"; help = "The integral, within the range")

"Integral of a signal that starts again at the other end when it leaves its range."
struct WrappedIntegrator <: SignalBlock
    lower::Float64
    upper::Float64
    initial::Float64
    function WrappedIntegrator(lower, upper, initial)
        checkrange(WrappedIntegrator, lower, upper, initial)
        return new(lower, upper, initial)
    end
end
settings(::Type{<:WrappedIntegrator}) = RANGE
function about(::Type{<:WrappedIntegrator})
    About("Wrapped integrator"; group = "Filters",
        help = "Integrates a signal, for example a speed to an angle. At one end of its range it goes on at the other, so that it never grows without limit and stays exact in long runs.",
        source = "Definition of the integral, less whole ranges", symbol = "wrapped_integrator")
end
inports(::WrappedIntegrator) = [RATE_PORT]
outports(::WrappedIntegrator) = [WRAPPED]
feedthrough(::WrappedIntegrator) = [false]
initial_continuous(b::WrappedIntegrator) = [b.initial]
outputs!(y, ::WrappedIntegrator, x, z, u, t) = (y[1][] = x[1]; nothing)
derivatives!(dx, ::WrappedIntegrator, x, z, u, t) = (dx[1] = u[1][]; nothing)
condition_count(::WrappedIntegrator) = 1
function conditions!(on, b::WrappedIntegrator, x, z, u, t)
    on[1] = !(b.lower <= x[1] < b.upper)
    return nothing
end
"The value moved into the range by whole ranges."
function into_range(b, v)
    b.lower <= v < b.upper && return v
    size = b.upper - b.lower
    v -= size * floor((v - b.lower) / size)
    return b.lower <= v < b.upper ? v : oftype(v, b.lower)      # rounding at the upper end
end
event!(x, b::WrappedIntegrator, k, on, z, u, t) = (x[1] = into_range(b, x[1]); nothing)

"The same integral in steps."
struct SampledWrappedIntegrator <: SampledBlock
    lower::Float64
    upper::Float64
    initial::Float64
    method::String
    sampling_frequency::Float64
    function SampledWrappedIntegrator(lower, upper, initial, method, sampling_frequency)
        checkrange(SampledWrappedIntegrator, lower, upper, initial)
        return new(lower, upper, initial, method, sampling_frequency)
    end
end
function settings(::Type{<:SampledWrappedIntegrator})
    [RANGE;
     Setting("method", :choice, "forward"; options = ["forward", "backward", "trapezoid"],
         help = "Forward: the signal is taken as constant until the next sample, and the output does not depend on it at once. Backward: as constant since the last sample. Trapezoid: as a straight line since the last sample");
     sampling(10e3)]
end
function about(::Type{<:SampledWrappedIntegrator})
    About("Sampled wrapped integrator"; group = "Filters",
        help = "Integrates a signal in steps, for example a speed to an angle in a controller. At one end of its range it goes on at the other. The first sample shows the initial value.",
        source = "Rectangle and trapezoid rule, less whole ranges", symbol = "wrapped_integrator")
end
inports(::SampledWrappedIntegrator) = [RATE_PORT]
outports(::SampledWrappedIntegrator) = [WRAPPED]
feedthrough(b::SampledWrappedIntegrator) = [b.method != "forward"]
# the value, the last input, and whether there was one
memory(b::SampledWrappedIntegrator) = [b.initial, 0.0, 0.0]
"The value at this sample, for the methods that use the present input."
function reached(b::SampledWrappedIntegrator, z, v)
    (b.method == "forward" || z[3] < 0.5) && return z[1]
    mean = b.method == "backward" ? v : (v + z[2]) / 2
    return into_range(b, z[1] + period(b) * mean)
end
function outputs!(y, b::SampledWrappedIntegrator, x, z, u, t)
    y[1][] = b.method == "forward" ? z[1] : reached(b, z, u[1][])
    return nothing
end
function update!(znext, b::SampledWrappedIntegrator, x, z, u, t)
    v = u[1][]
    znext[1] = b.method == "forward" ? into_range(b, z[1] + period(b) * v) :
               reached(b, z, v)
    znext[2], znext[3] = v, 1
    return nothing
end
