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
"""
Look which conditions hold. Before the run has begun no limit is due.

Each limit has two conditions, `k` while its state is free and `half + k` while it is held. If a
state reaches a limit and is freed again at the same instant, because another block has an event
too, the first condition ends and the second one begins. With a single condition nothing would
have changed for the simulator, and the state would be held for ever.
"""
struct Watch{V} <: Task
    on::V
    begun::Bool
    half::Int
end
Watch(on, begun) = Watch(on, begun, length(on) ÷ 2)
"Something is due that moves a state to another place. `first_` says in which of two it is."
function report!(w::Watch, k, due, first_)
    w.on[k] = w.begun && due && first_
    w.on[w.half + k] = w.begun && due && !first_
    return nothing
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
point, and the discrete state is the time of the start. `marks(b)` counts what its walk watches.
"""
abstract type Diagram <: SignalBlock end
function marks end
initial_continuous(b::Diagram) = copy(b.start)
initial_discrete(::Diagram) = [0.0]
start!(x, z, ::Diagram, u, t) = (z[1] = t; nothing)
derivatives!(dx, b::Diagram, x, z, u, t) = (walk(Rates(dx), b, x, u); nothing)
condition_count(b::Diagram) = 2marks(b)
conditions!(on, b::Diagram, x, z, u, t) = (walk(Watch(on, t > z[1]), b, x, u); nothing)
function event!(x, b::Diagram, k, on, z, u, t)
    walk(Change(x, mod1(k, marks(b))), b, x, u)
    return nothing
end

"The rate of state `i`."
drive!(w::Rates, i, rate) = (w.dx[i] = rate; nothing)
drive!(::Task, i, rate) = nothing
"A bend in a curve. Nothing happens there, but no step of the solver goes across it."
bend!(w::Watch, k, on) = (w.on[k] = on; w.on[w.half + k] = false; nothing)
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
    return report!(w, k, due(x, i, rate, low, high), held(x, i) == 0)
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

"""
Where the signals of the two limiters enter: the numbers of their inputs, 0 without one, and
their places, counted as in `PLACES`.
"""
struct Limiters
    under::Int
    over::Int
    under_place::Int
    over_place::Int
end
const PLACES = ["none", "sum", "gate", "output gate", "last gate", "late sum"]
const SUM, GATE, OUTPUT, LAST, LATE = 1, 2, 3, 4, 5
const PLACE_HELP = Dict("sum" => "added to the voltage error",
    "gate" => "a gate at the regulator", "output gate" => "a gate behind the regulator",
    "last gate" => "a gate behind the inner regulator",
    "late sum" => "added behind the first gates")
function Limiters(under::String, over::String, inputs)
    a = under == "none" ? 0 : inputs + 1
    b = over == "none" ? 0 : max(inputs, a) + 1
    return Limiters(a, b, findfirst(==(under), PLACES) - 1, findfirst(==(over), PLACES) - 1)
end
function limiter_ports(l::Limiters)
    ports = Port[]
    l.under > 0 && push!(ports,
        Port("underexcitation"; unit = "pu", help = "Signal of the underexcitation limiter"))
    l.over > 0 && push!(ports,
        Port("overexcitation"; unit = "pu", help = "Signal of the overexcitation limiter"))
    return ports
end
"What the limiters add at one place."
function added(l::Limiters, u, place = SUM)
    return (l.under_place == place ? u[l.under][] : 0.0) +
           (l.over_place == place ? u[l.over][] : 0.0)
end
"The underexcitation limiter at a gate: the higher value goes on."
function higher!(w, k, l::Limiters, u, value, place)
    acts = l.under_place == place && u[l.under][] > value
    bend!(w, k, acts)
    return acts ? u[l.under][] : value
end
"The overexcitation limiter at a gate: the lower value goes on."
function lower!(w, k, l::Limiters, u, value, place)
    acts = l.over_place == place && u[l.over][] < value
    bend!(w, k, acts)
    return acts ? u[l.over][] : value
end
"Both gates. The overexcitation limiter has the last word. Conditions `k` and `k + 1`."
function gates!(w, k, l::Limiters, u, value, place)
    return lower!(w, k + 1, l, u, higher!(w, k, l, u, value, place), place)
end
function place_help(places)
    return join((PLACE_HELP[q] for q in places if q != "none"), ", or ")
end
function under_setting(places = PLACES[1:3])
    Setting("underexcitation", :choice, "none"; options = places,
        help = "Input for an underexcitation limiter: $(place_help(places)). At a gate the higher value goes on")
end
function over_setting(places = PLACES[1:3])
    Setting("overexcitation", :choice, "none"; options = places,
        help = "Input for an overexcitation limiter: $(place_help(places)). In a sum it is negative to lower the voltage, at a gate the lower value goes on")
end
limiter_settings(places...) = [under_setting(places...), over_setting(places...)]

# ---------------------------------------------------------------- source and rectifier

"""
What feeds a controlled rectifier: a voltage made of terminal voltage and stator current, or a
constant one, less what the rectifier loses with its current, up to a highest value.
"""
struct Source
    constant::Bool
    voltage::ComplexF64                # K_P with its angle
    current::ComplexF64                # j (K_I + K_P X_L)
    commutation::Float64
    highest::Float64
    at::Int                            # the first of the two inputs for the current, or 0
end
function Source(p, commutation, inputs; more = false)
    v = p.voltage_gain * cis(deg2rad(p.voltage_angle))
    constant = p.source == "independent"
    needed = more || !constant && (p.current_gain > 0 || p.source_reactance > 0)
    return Source(constant, v, im * (p.current_gain + v * p.source_reactance), commutation,
        p.highest_supply, needed ? inputs + 1 : 0)
end
"The stator current. The voltage lies on the real axis, and an inductive load lags."
function stator(s::Source, u)
    return s.at > 0 ? complex(u[s.at][], -u[s.at + 1][]) : complex(0.0, 0.0)
end
"The voltage behind the rectifier for the current `load`. Conditions `k` to `k + 2`."
function supply!(w, k, s::Source, voltage, current, load)
    e = s.constant ? abs(s.voltage) : abs(s.voltage * voltage + s.current * current)
    v = rectified!(w, k, e, s.commutation * load)
    bend!(w, k + 2, v > s.highest)
    return min(v, s.highest)
end
function source_settings(gain; commutation = "source_commutation", loss = 0.0, highest = 8.0)
    [
        Setting("source", :choice, "terminals"; options = ["terminals", "independent"],
            help = "The rectifier is fed from the terminals of the machine, or from a constant voltage"),
        perunit("voltage_gain", gain,
            "Source voltage from the terminal voltage, or the constant one, K_P"; POSITIVE...),
        number("voltage_angle", 0.0, "Angle of this part"; unit = "deg", smallest = -180.0,
            largest = 180.0),
        perunit("current_gain", 0.0, "Source voltage from the stator current, K_I"; NONNEGATIVE...),
        perunit("source_reactance", 0.0, "Reactance of the source, X_L"; NONNEGATIVE...),
        perunit(commutation, loss, "Voltage the rectifier loses with its current"; NONNEGATIVE...),
        perunit("highest_supply", highest, "Highest voltage behind the rectifier"; POSITIVE...)]
end
function source_ports(s::Source)
    s.at == 0 && return Port[]
    return [
        Port("active_current"; unit = "pu",
            help = "Part of the stator current in phase with the voltage, given by the machine"),
        Port("reactive_current"; unit = "pu",
            help = "Part of the stator current that lags by a quarter period, given by the machine")]
end
function start_stator()
    [
        perunit("start_active_current", 0.8, "Active stator current at the start"),
        perunit("start_reactive_current", 0.3, "Reactive stator current at the start")]
end
"The supply at the start. Without one nothing can work."
function supply_at_start(T, s::Source, p, load)
    v = supply!(Look(), 1, s, p.start_terminal_voltage,
        complex(p.start_active_current, -p.start_reactive_current), load)
    v > 0 || refuse(T, "at the start there is no voltage behind the rectifier.")
    return v
end

"""
A loop that acts at once: a value v = P(ahead - back v), where P holds it between limits and lets
it through gates. All of them together only cut the value at some height, below and above. So
the solution without them, cut in the same way, is the solution with them.
"""
closed(ahead, back) = ahead / (1 + back)

# ---------------------------------------------------------------- regulators

"""
A regulator with a limit on its output: `gain` times the error, its integral, and `more`, which
is added to both. The integral is state `i` with its place. Conditions `k` to `k + 2`.
"""
function regulate!(w, k, x, i, gain, integral_gain, error, low, high, more = 0.0,
        alone = gain == 0)
    sum = gain * error + integral(x, i, low, high, alone) + more
    integral!(w, k, x, i, integral_gain * error, sum, low, high, alone)
    return cut!(w, k + 1, sum, low, high)
end
"The error and the integral with which such a regulator rests at `output`."
function atrest(gain, integral_gain, output)
    return integral_gain > 0 ? (0.0, output) : (output / gain, 0.0)
end
function working(T, gain, integral_gain, what)
    gain + integral_gain > 0 || refuse(T, "the $what needs a gain above zero.")
end
"The same with a derivative, for a block with the settings of [`pid_settings`](@ref)."
function regulate!(w, k, b, x, i, error, low, high)
    more = washout(x, i + 2, b.derivative_gain, b.derivative_time, error)
    lag!(w, x, i + 2, b.derivative_time, error)
    return regulate!(
        w, k, x, i, b.proportional_gain, b.integral_gain, error, low, high, more,
        b.proportional_gain == b.derivative_gain == 0)
end
function pid_settings(proportional, integral, derivative, time)
    [
        perunit("proportional_gain", proportional, "Proportional gain, K_P"; NONNEGATIVE...),
        number(
            "integral_gain", integral, "Integral gain, K_I"; unit = "1/s", NONNEGATIVE...),
        seconds("derivative_gain", derivative, "Derivative gain, K_D"; NONNEGATIVE...),
        seconds("derivative_time", time, "Lag of the derivative, T_D"; POSITIVE...)]
end
"What lies within the dead band is ignored. Conditions `k` and `k + 1`."
function deadband!(w, k, value, width, offset)
    bend!(w, k, value > width)
    bend!(w, k + 1, value < -width)
    abs(value) <= width && return 0.0
    return offset ? value - (value > 0 ? width : -width) : value
end

"""
The voltage error of most exciters: measurement in state 1, reference, limiters and stabiliser.
The stabiliser enters before or after the gate of the underexcitation limiter. Conditions `k` and
`k + 1`.
"""
function front!(w, k, b, x, u, feedback)
    lag!(w, x, 1, b.filter_time, u[1][])
    error = b.reference + u[2][] - lag(x, 1, b.filter_time, u[1][]) - feedback +
            added(b.limiters, u)
    b.late || (error += u[3][])
    error = higher!(w, k, b.limiters, u, error, GATE)
    b.late && (error += u[3][])
    return lower!(w, k + 1, b.limiters, u, error, GATE)
end
function stabiliser_setting(second = "after the gate of the underexcitation limiter")
    Setting("stabiliser_place", :choice, "error"; options = ["error", "late"],
        help = "The stabiliser is added to the voltage error, or late: $second")
end

# ---------------------------------------------------------------- alternator with diodes

"""
An alternator with its own field, and diodes behind it. One state is its voltage. The field
current it needs has an upper limit, which ends the voltage where the iron and the load ask for
that much.
"""
struct Alternator
    constant::Float64
    time::Float64
    lowest::Float64
    highest_current::Float64
    commutation::Float64
    demagnetisation::Float64
    curve::Saturation
end
"The field current for a voltage and a load."
function field(a::Alternator, voltage, load)
    return a.constant * voltage + added(a.curve, voltage) + a.demagnetisation * load
end
"""
The voltage at which the field current is at its limit. What the iron adds only bends the curve
upwards, so Newton's method comes down from the voltage without it and never goes too far.
"""
function highest(a::Alternator, load)
    a.highest_current == Inf && return Inf
    left = a.highest_current - a.demagnetisation * load
    left <= 0 && return a.lowest
    v = left / a.constant
    for _ in 1:60
        over = a.constant * v + added(a.curve, v) - left
        next = v - over / (a.constant + slope(a.curve, v))
        next < v || break
        v = next
    end
    return max(v, a.lowest)
end
"The derivative of [`added`](@ref) for a voltage above zero."
function slope(s::Saturation, e)
    s.form == 0 && return 0.0
    s.form == 1 && return s.a * exp(s.b * e) * (1 + s.b * e)
    more = max(e - s.a, 0.0)
    return s.form == 2 ? s.b * more * (more + 2e) : 2 * s.b * more
end
voltage(a::Alternator, x, i, load) = limited(x, i, a.lowest, highest(a, load))
"Voltage behind the diodes. Conditions `k` and `k + 1`."
output!(w, k, a::Alternator, v, load) = rectified!(w, k, v, a.commutation * load)
function excite!(w, k, a::Alternator, x, i, v, load, drive)
    return limit!(
        w, k, x, i, (drive - field(a, v, load)) / a.time, a.lowest, highest(a, load))
end
function Alternator(T::Type, p, limited)
    curve = Saturation(T, p.saturation, p.voltage_1, p.factor_1, p.voltage_2, p.factor_2)
    a = Alternator(p.exciter_constant, p.exciter_time, limited ? p.lowest_voltage : 0.0,
        limited ? p.highest_field_current : Inf, p.commutation, p.demagnetisation, curve)
    limited && a.constant <= 0 &&
        refuse(T, "the limit of the exciter field current needs a field circuit with a resistance above zero.")
    return a
end
"Voltage and field current of the exciter at the start."
function alternator_at_start(T, a::Alternator, p)
    v = unrectified(p.start_field_voltage, a.commutation * p.start_field_current)
    reachable(
        T, v, a.lowest, highest(a, p.start_field_current), "the voltage of the exciter")
    return v, field(a, v, p.start_field_current)
end
function alternator_settings()
    [perunit("exciter_constant", 1.0, "Resistance of the field circuit, K_E");
     seconds("exciter_time", 1.0, "Time of the exciter, T_E"; POSITIVE...);
     perunit("lowest_voltage", 0.0, "Lowest voltage of the exciter");
     perunit("highest_field_current", 20.0, "Highest field current of the exciter"; POSITIVE...);
     perunit("commutation", 0.2,
         "Voltage the diodes lose with the field current, K_C"; NONNEGATIVE...);
     perunit("demagnetisation", 0.4,
         "How strongly the field current weakens the alternator, K_D"; NONNEGATIVE...);
     saturation_settings(4.0, 0.1, 5.0, 0.3)]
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
