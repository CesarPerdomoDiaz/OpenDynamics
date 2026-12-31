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
        source = "Documentation of the open programs GridKit and PowerSimulationsDynamics.jl",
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
marks(::SpeedStabiliser) = 2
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

"""
Put the lags of a chain to rest at the value that enters them. This is for diagrams without a
loop, in which every lag is driven before it is read.
"""
struct Settle{V} <: Task
    x::V
end
lag!(w::Settle, x, i, time, input) = (w.x[i] = input; nothing)

"Stabiliser with two inputs, usually speed and power."
struct DualStabiliser <: Diagram
    lower_1::Float64
    upper_1::Float64
    washouts_1::Vector{Float64}
    transducer_1::Float64
    lower_2::Float64
    upper_2::Float64
    washouts_2::Vector{Float64}
    transducer_2::Float64
    gain_2::Float64
    gain_3::Float64
    ramp_lead::Float64
    ramp_lag::Float64
    ramp_lags::Int
    ramp_stages::Int
    gain::Float64
    compensation::String
    leads::Vector{Float64}
    lags::Vector{Float64}
    direct_gain::Float64
    integrator_times::Vector{Float64}
    integrator_gains::Vector{Float64}
    lower::Float64
    upper::Float64
    switched::Bool
    power_on::Float64
    power_off::Float64
end
function settings(::Type{<:DualStabiliser})
    [
        perunit("lower_1", -1.0, "Lowest value of the first input that counts"),
        perunit("upper_1", 1.0, "Highest value of the first input that counts"),
        Setting("washouts_1", :numbers, [10.0, 10.0]; unit = "s",
            help = "Two washouts of the first input. Zero leaves one out", NONNEGATIVE...),
        seconds("transducer_1", 0.0, "Lag of the first input"; NONNEGATIVE...),
        perunit("lower_2", -2.0, "Lowest value of the second input that counts"),
        perunit("upper_2", 2.0, "Highest value of the second input that counts"),
        Setting("washouts_2", :numbers, [10.0, 0.0]; unit = "s",
            help = "Two washouts of the second input. Zero leaves one out", NONNEGATIVE...),
        seconds("transducer_2", 10.0, "Lag of the second input, which makes an integral of it"; NONNEGATIVE...),
        perunit("gain_2",
            1.0,
            "Gain of the second input, K_S2. For power it is the lag divided by twice the inertia constant"),
        perunit("gain_3", 1.0, "How much of the second signal is added before the filter, K_S3"),
        seconds("ramp_lead", 0.5, "Lead of the filter that follows a ramp, T_8"; NONNEGATIVE...),
        seconds("ramp_lag", 0.1, "Lag of this filter, T_9"; POSITIVE...),
        Setting("ramp_lags", :whole, 5; help = "Lags in each stage of this filter, M",
            smallest = 1.0, largest = 5.0),
        Setting(
            "ramp_stages", :whole, 1; help = "Stages of this filter, N. Zero leaves it out",
            smallest = 0.0, largest = 4.0),
        perunit("gain", 10.0, "Gain of the stabiliser, K_S1"),
        Setting("compensation", :choice, "lead and lag";
            options = ["lead and lag", "integrators"],
            help = "How the phase is corrected: by four stages of lead and lag, or by a chain of integrators whose sum is fed back"),
        Setting("leads", :numbers, [0.2, 0.2, 0.0, 0.0]; unit = "s",
            help = "Leads of the four stages", NONNEGATIVE...),
        Setting("lags", :numbers, [0.02, 0.02, 0.0, 0.0]; unit = "s",
            help = "Lags of the four stages. A stage without times does nothing", NONNEGATIVE...),
        perunit("direct_gain", 25.0, "What passes the integrators at once, K_0"),
        Setting("integrator_times", :numbers, [0.05, 0.05, 0.0, 0.0]; unit = "s",
            help = "Times of the four integrators. Zero at the third or the fourth ends the chain before it",
            NONNEGATIVE...),
        Setting("integrator_gains", :numbers, [10.0, 1.0, 1.0, 1.0]; unit = "pu",
            help = "Part of each integrator in the output, K_1 to K_4"),
        perunit("lower", -0.1, "Lowest output"), perunit("upper", 0.1, "Highest output"),
        Setting("switched", :flag, false;
            help = "The stabiliser works only while the machine gives enough power, an input of its own"),
        perunit("power_on", 0.3, "Power above which it is switched on"),
        perunit("power_off", 0.2, "Power below which it is switched off")]
end
function about(::Type{<:DualStabiliser})
    About("Stabiliser with two inputs"; group = "Stabilisers",
        help = "Finds the change of speed from speed and electrical power together. So it neither sees the twisting of the shaft nor reacts to a change of the turbine power. A stabiliser of type PSS2C, after the description in its source; with three stages and without the switch it is one of type PSS2B, and with integrators one of type PSS7C.",
        source = "$STEPSS, after one description only", symbol = "stabiliser")
end
function make(T::Type{<:DualStabiliser}, given...)
    p = named(T, given)
    length(p.washouts_1) == length(p.washouts_2) == 2 ||
        refuse(T, "each input has a list of two washouts.")
    length(p.leads) == length(p.lags) == 4 ||
        refuse(T, "the leads and the lags of the stages are lists of four numbers.")
    foreach((lead, lag) -> proper(T, lead, lag), p.leads, p.lags)
    length(p.integrator_times) == length(p.integrator_gains) == 4 ||
        refuse(T, "the times and the gains of the integrators are lists of four numbers.")
    p.compensation == "lead and lag" || all(>(0), p.integrator_times[1:2]) ||
        refuse(T, "the first two integrators need times above zero.")
    ordered(T, p.lower_1, p.upper_1, "first input")
    ordered(T, p.lower_2, p.upper_2, "second input")
    ordered(T, p.lower, p.upper, "output")
    p.power_off < p.power_on || !p.switched ||
        refuse(T, "it has to switch off at a lower power than it switches on.")
    return T(given...)
end
function inports(b::DualStabiliser)
    ports = [
        Port("first"; unit = "pu", help = "Speed or frequency, as a whole or its change"),
        Port("second"; unit = "pu", help = "Electrical power")]
    b.switched && push!(ports,
        Port("power"; unit = "pu", help = "Power that switches the stabiliser on and off"))
    return ports
end
function outports(::DualStabiliser)
    [Port("signal"; unit = "pu", help = "Added to the voltage error")]
end
feedthrough(b::DualStabiliser) = [k < 3 for k in eachindex(inports(b))]
marks(::DualStabiliser) = 7
# States: two washouts and the lag of each input, four stages, the switch, and the filter. The
# switch begins on. The power is no input for the output, so it is looked at just after the start.
initial_continuous(b::DualStabiliser) = [zeros(10); 1.0; zeros(b.ramp_lags * b.ramp_stages)]
start!(x, z, b::DualStabiliser, u, t) = (z[1] = t; walk(Settle(x), b, x, u, false); nothing)
"One input: its limits in the conditions `k` and `k + 1`, two washouts and a lag."
function channel!(w, k, x, i, value, low, high, washouts, time)
    a = cut!(w, k, value, low, high)
    for j in 1:2
        lag!(w, x, i + j - 1, washouts[j], a)
        washouts[j] > 0 && (a -= x[i + j - 1])
    end
    lag!(w, x, i + 2, time, a)
    return lag(x, i + 2, time, a)
end
"How many integrators are left in the chain."
function links(b::DualStabiliser)
    return b.integrator_times[3] == 0 ? 2 : b.integrator_times[4] == 0 ? 3 : 4
end
"""
Integrators in a row, whose sum is taken from the input. Each value along the way has its part in
the output.
"""
function chain!(w, b::DualStabiliser, x, input)
    n, rest = links(b), input
    for k in 1:n
        rest -= x[6 + k]
    end
    a = b.direct_gain * rest
    for k in 1:4
        drive!(w, 6 + k, k > n ? 0.0 : (k == 1 ? rest : x[5 + k]) / b.integrator_times[k])
        k > n || (a += b.integrator_gains[k] * x[6 + k])
    end
    return a
end
"At rest nothing enters the first integrator, so the last one holds the whole input."
function chain!(w::Settle, b::DualStabiliser, x, input)
    for k in 1:4
        w.x[6 + k] = k == links(b) ? input : 0.0
    end
    return b.integrator_gains[links(b)] * input
end
switch!(::Task, x, on) = nothing
switch!(w::Rates, x, on) = (w.dx[11] = 0; nothing)
switch!(w::Watch, x, on) = report!(w, 7, on != (x[11] > 0.5), x[11] > 0.5)
switch!(w::Change, x, on) = (w.k == 7 && (w.x[11] = on); nothing)
function walk(w, b::DualStabiliser, x, u, looks = true)
    one = channel!(w, 1, x, 1, u[1][], b.lower_1, b.upper_1, b.washouts_1, b.transducer_1)
    two = b.gain_2 *
          channel!(w, 3, x, 4, u[2][], b.lower_2, b.upper_2, b.washouts_2, b.transducer_2)
    a = one + b.gain_3 * two
    i = 12
    for _ in 1:(b.ramp_stages), k in 1:(b.ramp_lags)

        lag!(w, x, i, b.ramp_lag, a)
        a = k == 1 ? leadlag(x, i, b.ramp_lead, b.ramp_lag, a) : x[i]
        i += 1
    end
    a = b.gain * (a - two)
    if b.compensation == "integrators"
        a = chain!(w, b, x, a)
    else
        for k in 1:4
            lag!(w, x, 6 + k, b.lags[k], a)
            a = leadlag(x, 6 + k, b.leads[k], b.lags[k], a)
        end
    end
    was = x[11] > 0.5
    looks && switch!(w, x, !b.switched || u[3][] > (was ? b.power_off : b.power_on))
    a = cut!(w, 5, a, b.lower, b.upper)
    return was ? a : 0.0
end
function outputs!(y, b::DualStabiliser, x, z, u, t)
    y[1][] = walk(Look(), b, x, u, false)
    return nothing
end
