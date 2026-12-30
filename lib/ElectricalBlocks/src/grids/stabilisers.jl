# Stabilisers of the oscillations between machines.

"Stabiliser with one input."
struct SpeedStabiliser <: Diagram
    gain::Float64
    transducer_time::Float64
    washout_time::Float64
    filter_a1::Float64
    filter_a2::Float64
    filter_a3::Float64
    filter_a4::Float64
    filter_a5::Float64
    filter_a6::Float64
    lead_1::Float64
    lag_1::Float64
    lead_2::Float64
    lag_2::Float64
    lower::Float64
    upper::Float64
end
function settings(::Type{<:SpeedStabiliser})
    [perunit("gain", 10.0, "Gain, K_S"),
        seconds("transducer_time", 0.02, "Lag of the measurement"; NONNEGATIVE...),
        seconds("washout_time", 10.0, "Time after which a lasting change is forgotten"; POSITIVE...),
        seconds("filter_a1", 0.0, "Filter: factor of s in the first denominator"; NONNEGATIVE...),
        number("filter_a2", 0.0, "Filter: factor of s² in the first denominator";
            unit = "s^2", NONNEGATIVE...),
        seconds("filter_a3", 0.0, "Filter: factor of s in the second denominator"; NONNEGATIVE...),
        number("filter_a4", 0.0, "Filter: factor of s² in the second denominator";
            unit = "s^2", NONNEGATIVE...),
        seconds("filter_a5", 0.0, "Filter: factor of s in the numerator"),
        number("filter_a6", 0.0, "Filter: factor of s² in the numerator"; unit = "s^2"),
        seconds("lead_1", 0.2, "Lead of the first stage"; NONNEGATIVE...),
        seconds("lag_1", 0.02, "Lag of the first stage"; NONNEGATIVE...),
        seconds("lead_2", 0.2, "Lead of the second stage"; NONNEGATIVE...),
        seconds("lag_2", 0.02, "Lag of the second stage"; NONNEGATIVE...),
        perunit("lower", -0.1, "Lowest output"), perunit("upper", 0.1, "Highest output")]
end
function about(::Type{<:SpeedStabiliser})
    About("Stabiliser with one input"; group = "Stabilisers",
        help = "Damps the swings of a machine through its exciter: a washout, a filter against twisting of the shaft, two stages of lead and lag, and limits. Its input is speed, frequency or power, as its change or as a whole. A stabiliser of type PSS1A, after the descriptions in its sources.",
        source = "P. Kundur, Power System Stability and Control, chapter 12, and the documentation of the open programs GridKit and PowerSimulationsDynamics.jl",
        symbol = "stabiliser")
end
function make(T::Type{<:SpeedStabiliser}, given...)
    p = named(T, given)
    proper(T, p.lead_1, p.lag_1)
    proper(T, p.lead_2, p.lag_2)
    ordered(T, p.lower, p.upper, "output")
    reachable(T, 0.0, p.lower, p.upper, "the output")
    for (one, two) in ((p.filter_a1, p.filter_a2), (p.filter_a3, p.filter_a4))
        two > 0 && one == 0 &&
            refuse(T, "a filter with a factor of s² needs one of s as well, or it would ring for ever.")
    end
    p.filter_a2 > 0 || p.filter_a6 == 0 ||
        refuse(T, "the factor of s² in the numerator needs one in the first denominator.")
    p.filter_a1 > 0 || p.filter_a5 == 0 ||
        refuse(T, "the numerator of the filter needs the first denominator.")
    return T(given...)
end
inports(::SpeedStabiliser) = [Port("in"; unit = "pu", help = "Speed, frequency or power")]
function outports(::SpeedStabiliser)
    [Port("signal"; unit = "pu", help = "Added to the voltage error")]
end
condition_count(::SpeedStabiliser) = 2
# States: measurement, washout, both filters with value and rate, both stages. All but the first
# two are zero at rest.
initial_continuous(::SpeedStabiliser) = zeros(8)
start!(x, z, ::SpeedStabiliser, u, t) = (x[1] =  x[2] = u[1][] ; nothing)
"One filter of second order, or of first, or none: value, rate and second rate."
function second!(w, x, i, one, two, input)
    if two > 0
        more = (input - x[i] - one * x[i + 1]) / two
        drive!(w, i, x[i + 1])
        drive!(w, i + 1, more)
        return x[i], x[i + 1], more
    end
    rate = one > 0 ? (input - x[i]) / one : 0.0
    drive!(w, i, rate)
    drive!(w, i + 1, 0.0)
    return one > 0 ? x[i] : input, rate, 0.0
end
function walk(w, b::SpeedStabiliser, x, u)
    lag!(w, x, 1, b.transducer_time, u[1][])
    a = lag(x, 1, b.transducer_time, u[1][])
    lag!(w, x, 2, b.washout_time, a)
    a, rate, more = second!(w, x, 3, b.filter_a1, b.filter_a2, b.gain * (a - x[2]))
    a, _, _ = second!(w, x, 5, b.filter_a3, b.filter_a4,
        a + b.filter_a5 * rate + b.filter_a6 * more)
    lag!(w, x, 7, b.lag_1, a)
    a = leadlag(x, 7, b.lead_1, b.lag_1, a)
    lag!(w, x, 8, b.lag_2, a)
    a = leadlag(x, 8, b.lead_2, b.lag_2, a)
    return cut!(w, 1, a, b.lower, b.upper)
end
function outputs!(y, b::SpeedStabiliser, x, z, u, t)
    y[1][] = walk(Look(), b, x, u)
    return nothing
end
