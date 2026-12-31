# The pieces as blocks of their own, for controllers that nobody has defined yet.

const PIECES_SOURCE = "Documentation of the open programs PowerSimulationsDynamics.jl and GridKit, whose controllers are made of these pieces"

function limit_settings()
    [
        Setting("limit", :choice, "none"; options = ["none", "output", "state"],
            help = "Without a limit, on the output only, or on the state itself"),
        number("lower", -1.0, "Lower limit, if there is one"),
        number("upper", 1.0, "Upper limit, if there is one")]
end

"The first order: a lag, or a lead and a lag."
struct LeadLag <: Diagram
    gain::Float64
    lead_time::Float64
    lag_time::Float64
    limit::String
    lower::Float64
    upper::Float64
    initial::Float64
    start::Vector{Float64}
    kind::Int                          # 0 no limit, 1 on the output, 2 on the state
end
function settings(::Type{<:LeadLag})
    [number("gain", 1.0, "Output for a constant input of one");
     seconds("lead_time", 0.0, "Time in the numerator, zero for a lag"; NONNEGATIVE...);
     seconds("lag_time", 0.1, "Time in the denominator"; POSITIVE...);
     limit_settings();
     number("initial", 0.0, "Output at the start")]
end
function about(::Type{<:LeadLag})
    About("Lead-lag"; group = "Control pieces",
        help = "Gain times (1 + s lead) / (1 + s lag). A limit on the state is left as soon as the input allows it, a limit on the output only when the state has come back.",
        source = PIECES_SOURCE, symbol = "lead_lag")
end
function make(T::Type{<:LeadLag}, given...)
    p = named(T, given)
    kind = findfirst(==(p.limit), ["none", "output", "state"]) - 1
    if kind > 0
        ordered(T, p.lower, p.upper, "output")
        reachable(T, p.initial, p.lower, p.upper, "the output")
    end
    kind == 2 && p.lead_time > 0 &&
        refuse(T,
            "a limit on the state is for a lag. With a lead, the output can still leave the limits.",
            "Limit the output, or set the lead time to zero.")
    return T(given..., [p.initial, 0.0], kind)
end
inports(::LeadLag) = [Port("in")]
outports(::LeadLag) = [Port("out")]
feedthrough(b::LeadLag) = [b.lead_time > 0]
condition_count(::LeadLag) = 3
function result(w, b::LeadLag, x, u)
    b.kind == 2 && return limited(x, 1, b.lower, b.upper)
    y = b.lead_time > 0 ? leadlag(x, 1, b.lead_time, b.lag_time, b.gain * u[1][]) : x[1]
    return b.kind == 1 ? cut!(w, 2, y, b.lower, b.upper) : y
end
function walk(w, b::LeadLag, x, u)
    bend!(w, 2, false)
    bend!(w, 3, false)
    low, high = b.kind == 2 ? (b.lower, b.upper) : (-Inf, Inf)
    result(w, b, x, u)
    rate = (b.gain * u[1][] - limited(x, 1, low, high)) / b.lag_time
    return limit!(w, 1, x, 1, rate, low, high)
end
outputs!(y, b::LeadLag, x, z, u, t) = (y[1][] = result(Look(), b, x, u); nothing)

"Passes changes and forgets what stays."
struct Washout <: Diagram
    gain::Float64
    time::Float64
    limited::Bool
    lower::Float64
    upper::Float64
end
function settings(::Type{<:Washout})
    [number("gain", 1.0, "Output just after the input has jumped by one"),
        seconds("time", 10.0, "Time after which a jump has faded to 37 percent"; POSITIVE...),
        Setting("limited", :flag, false; help = "Limits on the output"),
        number("lower", -0.1, "Lower limit, if there is one"),
        number("upper", 0.1, "Upper limit, if there is one")]
end
function about(::Type{<:Washout})
    About("Washout"; group = "Control pieces",
        help = "Gain times s T / (1 + s T): passes changes and forgets what stays. It starts at rest, with the output zero.",
        source = PIECES_SOURCE, symbol = "washout")
end
function make(T::Type{<:Washout}, given...)
    p = named(T, given)
    p.limited && ordered(T, p.lower, p.upper, "output")
    return T(given...)
end
inports(::Washout) = [Port("in")]
outports(::Washout) = [Port("out")]
initial_continuous(::Washout) = [0.0]
initial_discrete(::Washout) = Float64[]
start!(x, z, ::Washout, u, t) = (x[1] = u[1][]; nothing)
condition_count(b::Washout) = 2
function walk(w, b::Washout, x, u)
    y = b.gain * (u[1][] - x[1])
    low, high = b.limited ? (b.lower, b.upper) : (-Inf, Inf)
    drive!(w, 1, (u[1][] - x[1]) / b.time)
    return cut!(w, 1, y, low, high)
end
outputs!(y, b::Washout, x, z, u, t) = (y[1][] = walk(Look(), b, x, u); nothing)
derivatives!(dx, b::Washout, x, z, u, t) = (walk(Rates(dx), b, x, u); nothing)
conditions!(on, b::Washout, x, z, u, t) = (walk(Watch(on, true), b, x, u); nothing)
event!(x, ::Washout, k, on, z, u, t) = nothing

"An integrator that stops at its limits."
struct LimitedIntegrator <: Diagram
    gain::Float64
    limit::String
    lower::Float64
    upper::Float64
    initial::Float64
    start::Vector{Float64}
    kind::Int
end
function settings(::Type{<:LimitedIntegrator})
    [number("gain", 1.0, "Rate of the output for an input of one"; unit = "1/s"),
        Setting("limit", :choice, "state"; options = ["none", "output", "state"],
            help = "Without a limit, on the output only, or on the state itself"),
        number("lower", -1.0, "Lower limit, if there is one"),
        number("upper", 1.0, "Upper limit, if there is one"),
        number("initial", 0.0, "Output at the start")]
end
function about(::Type{<:LimitedIntegrator})
    About("Limited integrator"; group = "Control pieces",
        help = "Gain divided by s. With a limit on the state it leaves the limit at the instant at which the input changes its sign.",
        source = PIECES_SOURCE, symbol = "integrator")
end
function make(T::Type{<:LimitedIntegrator}, given...)
    p = named(T, given)
    kind = findfirst(==(p.limit), ["none", "output", "state"]) - 1
    if kind > 0
        ordered(T, p.lower, p.upper, "output")
        reachable(T, p.initial, p.lower, p.upper, "the output")
    end
    return T(given..., [p.initial, 0.0], kind)
end
inports(::LimitedIntegrator) = [Port("in")]
outports(::LimitedIntegrator) = [Port("out")]
feedthrough(::LimitedIntegrator) = [false]
condition_count(::LimitedIntegrator) = 3
function walk(w, b::LimitedIntegrator, x, u)
    low, high = b.kind > 0 ? (b.lower, b.upper) : (-Inf, Inf)
    bend!(w, 2, b.kind == 1 && x[1] > high)
    bend!(w, 3, b.kind == 1 && x[1] < low)
    b.kind == 2 || return limit!(w, 1, x, 1, b.gain * u[1][], -Inf, Inf)
    return limit!(w, 1, x, 1, b.gain * u[1][], low, high)
end
function outputs!(y, b::LimitedIntegrator, x, z, u, t)
    y[1][] = b.kind == 2 ? limited(x, 1, b.lower, b.upper) :
             b.kind == 1 ? clamp(x[1], b.lower, b.upper) : x[1]
    return nothing
end

"The highest or the lowest of several values."
struct ValueGate <: SignalBlock
    inputs::Int
    takes::String
    sign::Float64
end
function settings(::Type{<:ValueGate})
    [
        Setting(
            "inputs", :whole, 2; help = "Number of inputs", smallest = 2.0, largest = 16.0),
        Setting("takes", :choice, "highest"; options = ["highest", "lowest"],
            help = "Which value goes on")]
end
function about(::Type{<:ValueGate})
    About("Value gate"; group = "Control pieces",
        help = "Passes the highest or the lowest of several values. Limiters use it to take over from a regulator.",
        source = PIECES_SOURCE, symbol = "gate")
end
function make(T::Type{<:ValueGate}, inputs, takes)
    T(inputs, takes, takes == "highest" ? 1.0 : -1.0)
end
inports(b::ValueGate) = [Port("in$k") for k in 1:(b.inputs)]
outports(::ValueGate) = [Port("out")]
function winner(b::ValueGate, u)
    best = 1
    for k in 2:length(u)
        b.sign * u[k][] > b.sign * u[best][] && (best = k)
    end
    return best
end
outputs!(y, b::ValueGate, x, z, u, t) = (y[1][] = u[winner(b, u)][]; nothing)
condition_count(b::ValueGate) = b.inputs
function conditions!(on, b::ValueGate, x, z, u, t)
    best = winner(b, u)
    for k in eachindex(on)
        on[k] = k == best
    end
    return nothing
end

"The saturation of an exciter as a block."
struct ExciterSaturation <: SignalBlock
    saturation::String
    voltage_1::Float64
    factor_1::Float64
    voltage_2::Float64
    factor_2::Float64
    curve::Saturation
end
settings(::Type{<:ExciterSaturation}) = saturation_settings(3.0, 0.1, 4.0, 0.3)
function about(::Type{<:ExciterSaturation})
    About("Exciter saturation"; group = "Control pieces",
        help = "How much more field current an exciter needs because its iron saturates, from the factor at two voltages.",
        source = "Documentation of the open programs PowerSimulationsDynamics.jl and GridKit; T. J. Overbye, open lectures of ECEN 667, Texas A&M University, 2021, lecture 11",
        symbol = "saturation")
end
function make(T::Type{<:ExciterSaturation}, given...)
    return T(given..., Saturation(T, given...))
end
function inports(::ExciterSaturation)
    [Port("voltage"; unit = "pu", help = "Voltage of the exciter")]
end
function outports(::ExciterSaturation)
    [Port("added"; unit = "pu", help = "Additional field current, voltage times factor"),
        Port("factor"; help = "Saturation factor")]
end
function outputs!(y, b::ExciterSaturation, x, z, u, t)
    e = u[1][]
    y[1][] = added(b.curve, e)
    y[2][] = e == 0 ? (b.curve.form == 1 ? b.curve.a : 0.0) : y[1][] / e
    return nothing
end
condition_count(::ExciterSaturation) = 1
function conditions!(on, b::ExciterSaturation, x, z, u, t)
    on[1] = b.curve.form >= 2 && u[1][] > b.curve.a
    return nothing
end
