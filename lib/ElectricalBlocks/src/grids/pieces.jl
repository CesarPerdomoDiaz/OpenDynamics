# The pieces that exciters, stabilisers and governors are made of.
#
# A controller is written once, as a walk through its diagram: `walk(w, b, x, u)`. What the walk
# does depends on `w`: it finds the rates, or looks which conditions hold, or changes the states
# at an event. So the equations, the limits and their events cannot disagree.

abstract type Task end
"Write the rates."
struct Rates{V} <: Task
    dx::V
end
"Look which conditions hold. Before the run has begun no limit is due."
struct Watch{V} <: Task
    on::V
    begun::Bool
end
"Change the states because of condition `k`."
struct Change{V} <: Task
    x::V
    k::Int
end

"Only find the outputs."
struct Look <: Task end

"""
A controller that is given by its walk. The field `start` holds its states in the operating
point, and the discrete state is the time of the start.
"""
abstract type Diagram <: SignalBlock end
initial_continuous(b::Diagram) = copy(b.start)
initial_discrete(::Diagram) = [0.0]
start!(x, z, ::Diagram, u, t) = (z[1] = t; nothing)
derivatives!(dx, b::Diagram, x, z, u, t) = (walk(Rates(dx), b, x, u); nothing)
conditions!(on, b::Diagram, x, z, u, t) = (walk(Watch(on, t > z[1]), b, x, u); nothing)
event!(x, b::Diagram, k, on, z, u, t) = (walk(Change(x, k), b, x, u); nothing)

"The rate of state `i`."
drive!(w::Rates, i, rate) = (w.dx[i] = rate; nothing)
drive!(::Task, i, rate) = nothing
"A bend in a curve. Nothing happens there, but no step of the solver goes across it."
bend!(w::Watch, k, on) = (w.on[k] = on; nothing)
bend!(::Task, k, on) = nothing

# ---------------------------------------------------------------- without limits

"`gain / (1 + s time)`: the output. Without a time it is the input times the gain."
lag(x, i, time, input) = time > 0 ? x[i] : input
lag!(w, x, i, time, input) = drive!(w, i, time > 0 ? (input - x[i]) / time : 0.0)
"`(1 + s lead) / (1 + s time)`: the output. The state is that of [`lag!`](@ref)."
leadlag(x, i, lead, time, input) = time > 0 ? x[i] + lead / time * (input - x[i]) : input
"`s gain / (1 + s time)`: the output. The state is that of [`lag!`](@ref)."
washout(x, i, gain, time, input) = gain == 0 ? 0.0 : gain / time * (input - x[i])

# ---------------------------------------------------------------- a limit on the output

"The value between the limits. It uses the conditions `k` and `k + 1`."
function cut!(w, k, value, low, high)
    bend!(w, k, value > high)
    bend!(w, k + 1, value < low)
    return clamp(value, low, high)
end

# ---------------------------------------------------------------- a limit on the state itself
#
# State `i` is limited, and state `i + 1` says where it is: 0 between the limits, 1 held at the
# upper one, -1 at the lower one. It is held for as long as it is pushed against the limit, and
# leaves at the instant at which its rate turns back. A limit that moves, because it follows a
# voltage, takes a held state with it: a rectifier at its ceiling gives what its supply allows.
# If such a limit falls onto a state that is already on its way back, the output follows the limit,
# but the state is not moved: it goes on at its own rate until it is inside again.

held(x, i) = x[i + 1] > 0.5 ? 1 : x[i + 1] < -0.5 ? -1 : 0
function limited(x, i, low, high)
    h = held(x, i)
    return h == 1 ? high : h == -1 ? low : clamp(x[i], low, high)
end
"Has the state reached a limit, or is it time to leave it?"
function due(x, i, rate, low, high)
    h = held(x, i)
    h == 0 && return x[i] > high && rate > 0 || x[i] < low && rate < 0
    return h * rate < 0
end
"The rate of a limited state, found with the value from [`limited`](@ref). Condition `k` is its own."
limit!(::Task, k, x, i, rate, low, high) = nothing
function limit!(w::Rates, k, x, i, rate, low, high)
    w.dx[i] = held(x, i) == 0 ? rate : 0.0
    w.dx[i + 1] = 0
    return nothing
end
function limit!(w::Watch, k, x, i, rate, low, high)
    w.on[k] = w.begun && due(x, i, rate, low, high)
    return nothing
end
function limit!(w::Change, k, x, i, rate, low, high)
    w.k == k && due(x, i, rate, low, high) || return nothing
    value, h = limited(x, i, low, high), held(x, i)
    w.x[i] = value
    w.x[i + 1] = h == 0 ? sign(rate) : 0.0
    return nothing
end

# ---------------------------------------------------------------- a regulator with a limit
#
# A regulator with a proportional and an integral part and a limit on its output. The rule that
# the paper below quotes from IEEE Std 421.5 lets the integral wait while the sum of the parts
# lies outside the limits. Where the error shrinks slowly, this rule contradicts itself: the
# integral starts, that takes the sum outside, it stops, and so on without end. H. Cui, Y. Zhang,
# F. Milano, F. Li, "On the Modeling and Simulation of Anti-Windup Proportional-Integral
# Controller", arXiv 2005.05430, describe it. The meaning is clear: the sum glides along the
# limit, and the integral moves as fast as that needs. Here it slows down within a thin layer
# outside the limit and waits beyond. The layer is as thick as the way of the integral in one
# millisecond.

const LAYER = 1e-3
function waiting(rate, sum, low, high)
    outside = sum > high ? sum - high : sum < low ? sum - low : 0.0
    rate * outside > 0 || return rate
    return copysign(max(0.0, abs(rate) - abs(outside) / LAYER), rate)
end
"""
The integral of such a regulator, state `i` with its place in `i + 1`. If it is `alone` in the sum,
the integral itself is limited, at the exact instant.
"""
function integral!(w, k, x, i, rate, sum, low, high, alone)
    low1, high1 = alone ? (low, high) : (-Inf, Inf)
    return limit!(w, k, x, i, waiting(rate, sum, low, high), low1, high1)
end
integral(x, i, low, high, alone) = alone ? limited(x, i, low, high) : x[i]

# ---------------------------------------------------------------- saturation of an exciter

"""
The saturation of an exciter, from its factor at two voltages. The factor S says how much more
field current the iron needs, as a part of the current without saturation.
"""
struct Saturation
    form::Int              # 0 none, 1 S = a exp(b E), 2 S = b (E - a)², 3 E S = b (E - a)²
    a::Float64
    b::Float64
end
const FORMS = ["quadratic", "scaled quadratic", "exponential"]
function Saturation(T::Type, form, e1, s1, e2, s2)
    s1 == s2 == 0 && return Saturation(0, 0.0, 0.0)
    e1 < e2 && s1 < s2 ||
        refuse(T,
            "the second point of the saturation needs a higher voltage and a higher factor than the first.",
            "Without saturation, both factors are zero.")
    if form == "exponential"
        s1 > 0 ||
            refuse(T, "an exponential saturation is nowhere zero, so its first factor is above zero.")
        b = log(s2 / s1) / (e2 - e1)
        return Saturation(1, s1 * exp(-b * e1), b)
    end
    scaled = form == "scaled quadratic"
    q1, q2 = scaled ? (e1 * s1, e2 * s2) : (s1, s2)
    c = sqrt(q1 / q2)
    a = (e1 - c * e2) / (1 - c)
    return Saturation(scaled ? 3 : 2, a, q2 / (e2 - a)^2)
end
"What saturation adds to the field current: `E S(E)`."
function added(s::Saturation, e)
    s.form == 0 && return 0.0
    s.form == 1 && return e * s.a * exp(s.b * abs(e))
    more = s.b * max(e - s.a, 0.0)^2
    return s.form == 2 ? e * more : more
end
function saturation_settings(e1, s1, e2, s2)
    [
        Setting("saturation", :choice, "quadratic"; options = FORMS,
            help = "Curve through the two points: S = B (E - A)², E S = B (E - A)², or S = A exp(B E)"),
        Setting("voltage_1", :number, e1; unit = "pu",
            help = "Voltage of the first point", POSITIVE...),
        Setting("factor_1", :number, s1;
            help = "Saturation factor at the first point", NONNEGATIVE...),
        Setting("voltage_2", :number, e2; unit = "pu",
            help = "Voltage of the second point", POSITIVE...),
        Setting("factor_2", :number, s2;
            help = "Saturation factor at the second point", NONNEGATIVE...)]
end

# ---------------------------------------------------------------- a rectifier that is loaded
#
# While one valve takes over the current from another, a bridge with inductance before it loses
# voltage. `drop` is the current times the commutating reactance, both in per unit. The three
# ranges of the current join without a step and without a bend.

function rectified(voltage, drop)
    drop <= 0 && return voltage
    drop <= ROOT3 / 4 * voltage && return voltage - drop / ROOT3
    drop <= 0.75 * voltage && return sqrt(0.75 * voltage^2 - drop^2)
    return ROOT3 * max(voltage - drop, 0.0)
end
"The voltage before the bridge that gives `output` after it."
function unrectified(output, drop)
    drop <= 0 && return output
    v = output + drop / ROOT3
    drop <= ROOT3 / 4 * v && return v
    v = sqrt((output^2 + drop^2) / 0.75)
    drop <= 0.75 * v && return v
    return output / ROOT3 + drop
end
function rectified!(w, k, voltage, drop)
    bend!(w, k, drop > 0)
    bend!(w, k + 1, drop > voltage)
    return rectified(voltage, drop)
end

# ---------------------------------------------------------------- limiters of the excitation

"Where the signals of the two limiters enter: their inputs, 0 without one, and whether at a gate."
struct Limiters
    under::Int
    over::Int
    under_gate::Bool
    over_gate::Bool
end
function Limiters(under, over, inputs)
    a = under == "none" ? 0 : inputs + 1
    b = over == "none" ? 0 : max(inputs, a) + 1
    return Limiters(a, b, under == "gate", over == "gate")
end
function limiter_ports(l::Limiters)
    ports = Port[]
    l.under > 0 && push!(ports,
        Port("underexcitation"; unit = "pu", help = "Signal of the underexcitation limiter"))
    l.over > 0 && push!(ports,
        Port("overexcitation"; unit = "pu", help = "Signal of the overexcitation limiter"))
    return ports
end
"What is added to the voltage error."
function added(l::Limiters, u)
    return (l.under > 0 && !l.under_gate ? u[l.under][] : 0.0) +
           (l.over > 0 && !l.over_gate ? u[l.over][] : 0.0)
end
"The higher of the value and one signal, then the lower of that and the other."
function gates!(w, k, l::Limiters, u, value)
    if l.under_gate
        bend!(w, k, u[l.under][] > value)
        value = max(value, u[l.under][])
    else
        bend!(w, k, false)
    end
    if l.over_gate
        bend!(w, k + 1, u[l.over][] < value)
        value = min(value, u[l.over][])
    else
        bend!(w, k + 1, false)
    end
    return value
end
const PLACES = ["none", "sum", "gate"]
function under_setting()
    Setting("underexcitation", :choice, "none"; options = PLACES,
        help = "Input for an underexcitation limiter: added to the voltage error, or the higher value wins at a gate")
end
function over_setting()
    Setting("overexcitation", :choice, "none"; options = PLACES,
        help = "Input for an overexcitation limiter: added to the voltage error (negative to lower it), or the lower value wins at a gate")
end

# ---------------------------------------------------------------- settings

"The values of the settings by their names."
function named(T::Type, given)
    NamedTuple{Tuple(Symbol(s.name) for s in settings(T))}(given)
end
number(name, default, help; limits...) = Setting(name, :number, default; help, limits...)
function perunit(name, default, help; limits...)
    number(name, default, help; unit = "pu", limits...)
end
seconds(name, default, help; limits...) = number(name, default, help; unit = "s", limits...)
"The highest value is not below the lowest."
function ordered(T, low, high, what)
    low <= high || refuse(T, "$what: the lower limit $low is above the upper one, $high.")
end
"What the start needs lies between the limits."
function reachable(T, value, low, high, what)
    low <= value <= high ||
        refuse(T,
            "at the start, $what would be $(round(value; sigdigits = 4)), outside its limits from $(round(low; sigdigits = 4)) to $(round(high; sigdigits = 4)).",
            "Change the limits or the operating point.")
end
"A lead needs a lag."
function proper(T, lead, lag)
    lag > 0 || lead == 0 || refuse(T, "a lead time needs a lag time above zero.")
end
