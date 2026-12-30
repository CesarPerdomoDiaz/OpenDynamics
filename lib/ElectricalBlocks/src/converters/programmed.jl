# A signal that is given in advance by points. Every corner and every jump is known.

"""
A signal given by points in time: straight lines between them or steps, once or again and again.
"""
struct ProgrammedSignal <: SignalBlock
    times::Vector{Float64}
    values::Vector{Float64}
    shape::String
    period::Float64
    delay::Float64
    function ProgrammedSignal(times, values, shape, period, delay)
        no(text) = refuse(ProgrammedSignal, text)
        isempty(times) && no("it needs at least one point.")
        length(times) == length(values) ||
            no("\"times\" and \"values\" need the same number of points.")
        issorted(times) || no("\"times\" cannot go back.")
        period == 0 || period >= times[end] ||
            no("the period of $period s ends before the last point at $(times[end]) s.")
        return new(times, values, shape, period, delay)
    end
end
function settings(::Type{<:ProgrammedSignal})
    [
        Setting("times", :numbers, [0.0, 1e-3]; unit = "s",
            help = "When the points are reached, in rising order. The same time twice makes a jump",
            NONNEGATIVE...),
        Setting("values", :numbers, [0.0, 1.0]; help = "The value at each point"),
        Setting("shape", :choice, "lines"; options = ["lines", "steps"],
            help = "Straight lines from point to point, or each value until the next point"),
        Setting("period", :number, 0.0; unit = "s",
            help = "Time after which everything begins again, 0 for once only",
            NONNEGATIVE...),
        Setting("delay", :number, 0.0; unit = "s",
            help = "Time at which it begins. The first value holds before", NONNEGATIVE...)]
end
function about(::Type{<:ProgrammedSignal})
    About("Programmed signal"; group = "Sources",
        help = "Steps, ramps, pulses, or any line through points. A pulse with slopes needs four points and a period. Before the first point the first value holds, after the last point the last one. In front of a voltage or current source it makes a programmable source.",
        source = "Straight line through two points", symbol = "programmed_signal")
end
outports(::ProgrammedSignal) = [Port("value"; help = "The present value")]

# States: the number of the period and of the last point that was passed, 0 before the first.
initial_continuous(::ProgrammedSignal) = [0.0, 0.0]
moment(b::ProgrammedSignal, n, k) = b.delay + n * b.period + b.times[k]
passed(x) = Int(round(x[2]))
function nextpoint(b::ProgrammedSignal, x)
    n, k = round(x[1]), passed(x)
    k < length(b.times) && return moment(b, n, k + 1)
    return b.period > 0 ? b.delay + (n + 1) * b.period : oftype(n, Inf)
end
function advance!(x, b::ProgrammedSignal, t)
    while t >= nextpoint(b, x)
        if passed(x) < length(b.times)
            x[2] = passed(x) + 1
        else
            x[1], x[2] = round(x[1]) + 1, 0
        end
    end
    return nothing
end
function start!(x, z, b::ProgrammedSignal, u, t)
    x[1] = b.period > 0 ? max(0.0, floor((t - b.delay) / b.period) - 1) : 0.0
    x[2] = 0
    return advance!(x, b, t)
end
function outputs!(y, b::ProgrammedSignal, x, z, u, t)
    n, k = round(x[1]), passed(x)
    if b.shape == "steps" || k == 0 || k == length(b.times)
        y[1][] = b.values[max(k, 1)]
    else
        slope = (b.values[k + 1] - b.values[k]) / (b.times[k + 1] - b.times[k])
        y[1][] = b.values[k] + slope * (t - moment(b, n, k))
    end
    return nothing
end
condition_count(::ProgrammedSignal) = 1
function conditions!(on, b::ProgrammedSignal, x, z, u, t)
    on[1] = t >= nextpoint(b, x)
    return nothing
end
next_edge(b::ProgrammedSignal, x, z, u, t) = nextpoint(b, x)
event!(x, b::ProgrammedSignal, k, on, z, u, t) = advance!(x, b, t)
