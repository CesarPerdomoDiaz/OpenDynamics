# Dry friction, made of ideal diodes, so that sliding begins and ends at the exact moment.
#
# Two pieces stand in a row. In each, a source pushes with the largest friction F, and a diode beside
# it takes back what is not needed. The first gives way only forwards and carries at most F, the
# second only backwards and at least -F. Together they hold two shafts to each other with any torque
# between -F and F, and slide with F against the motion. Whatever the rest of the circuit does, the
# diodes find the answer, also with several frictions at once.
#
# A behaviour gives the sources their F. Where friction at rest is stronger, it has to know whether
# the surfaces slide.
#
# Discs that are not pressed at all carry nothing. Without any friction the two sources would say
# nothing about the diodes, so an open clutch is taken off by a switch, and its sources go on with the
# full friction, which then runs in a circle through the diodes.
#
# What counts as rest? The network judges zero against the largest speed it has met at an event. Something
# that starts from rest and comes to rest again may never have had an event while it was fast. So the
# setting "usual_speed" is given to the network as a source whose end is open: it moves nothing.

"""
The largest friction of the moment. While both diodes conduct, the surfaces are at rest, and the
currents of the diodes say how much more they could hold in each direction.
"""
struct FrictionLevel <: SignalBlock
    friction::Float64
    rest_ratio::Float64
    usual_speed::Float64
    controlled::Bool
    turning::Bool
end
const REST_RATIO = Setting("rest_ratio", :number, 1.0; smallest = 1.0,
    help = "Friction at rest per friction while sliding. Above 1 it takes a jerk to begin")
function usual_speed(value, unit)
    Setting("usual_speed", :number, value; unit, POSITIVE...,
        help = "A speed as it occurs here, roughly. Less than a billionth of it counts as rest")
end
function settings(::Type{<:FrictionLevel})
    [
        Setting(
            "friction", :number, 1.0; help = "Dry friction while sliding", NONNEGATIVE...),
        REST_RATIO, usual_speed(1.0, ""),
        Setting("controlled", :flag, false; help = "Is the pressure an input?"),
        Setting("turning", :flag, true; help = "Rotation, or motion in a line?")]
end
const FRICTION_SOURCE = "Sliding, the friction has a fixed size and acts against the motion. At rest it holds whatever is needed, up to its size times a ratio of at least 1: $MECHANICS, Mechanics.Rotational.Components, BearingFriction and Clutch"
function about(::Type{<:FrictionLevel})
    About("Level of a friction"; group = "Motion",
        help = "How much a dry friction can hold at this moment.", source = FRICTION_SOURCE)
end
const PRESSURE = Port("pressure";
    help = "How hard the surfaces are pressed together, 0 for open and 1 for \"torque\". Below 0 counts as 0")
effort_unit(b) = b.turning ? "N*m" : "N"
function inports(b::FrictionLevel)
    ports = [
        Port("difference"; unit = b.turning ? "rad/s" : "m/s", help = "Speed of a less that of b"),
        Port("reserve"; size = (2,), unit = effort_unit(b),
            help = "What is missing until it slides forwards, and until it slides backwards")]
    return b.controlled ? [PRESSURE; ports] : ports
end
function outports(b::FrictionLevel)
    largest = Port("largest"; unit = effort_unit(b),
        help = "Most that the dry friction can hold now, or could if it is open")
    scale = Port("scale"; unit = b.turning ? "rad/s" : "m/s", help = "The usual speed")
    return b.controlled ?
           [largest, scale, Port("pressed"; help = "1 while the surfaces touch, else 0")] :
           [largest, scale]
end
feedthrough(b::FrictionLevel) = b.controlled ? [true, false, false] : [false, false]

# States: what the surfaces do, and a number that goes with it. 0: at rest. 1 or -1: a slides forwards
# or backwards on b, since the time in the second state. 2 or -2: that motion has just come to its end.
# From now on the full friction of rest counts, and the diodes decide. Either both conduct, then it
# rests; or it goes on in one direction, then the speed grows beyond what it was at this moment, which
# is a rounding error and the second state. The discrete state is the time of the start.
# For a pressure from outside, the last state is 1 while the surfaces touch. They come together once
# both diodes conduct, which they do in an open clutch, so that the diodes are never without an answer.
grips(b) = b.rest_ratio > 1 && b.friction > 0
function initial_continuous(b::FrictionLevel)
    return [grips(b) ? [0.0, 0.0] : Float64[]; b.controlled ? [0.0] : Float64[]]
end
initial_discrete(::FrictionLevel) = [0.0]
start!(x, z, b::FrictionLevel, u, t) = (z[1] = t; grips(b) && (x[2] = t); nothing)
touching(b, x) = !b.controlled || x[end] > 0.5
"The largest friction. Only for a pressure from outside, an input is read."
function level(b::FrictionLevel, x, u)
    F = grips(b) && abs(tally(x[1])) != 1 ? b.rest_ratio * b.friction : b.friction
    return b.controlled && touching(b, x) ? F * max(u[1][], 0) : F
end
function outputs!(y, b::FrictionLevel, x, z, u, t)
    y[1][] = level(b, x, u)
    y[2][] = b.usual_speed
    b.controlled && (y[3][] = touching(b, x))
    return nothing
end
"What the surfaces do next; the same as now if nothing is due."
function next_mode(b::FrictionLevel, x, z, u, t)
    mode, k = tally(x[1]), length(u) - 1
    v, forwards, backwards = u[k][], u[k + 1][1], u[k + 1][2]
    if mode == 0
        # Both are zero before the diodes have found their first position. Then nothing slides yet.
        t > z[1] || return 0
        return forwards <= 0 < backwards ? 1 : backwards <= 0 < forwards ? -1 : 0
    elseif abs(mode) == 1
        return t > x[2] && mode * v < 0 ? 2mode : mode
    end
    forwards > 0 && backwards > 0 && return 0
    abs(v) > 2x[2] || return mode
    return v > 0 && forwards <= 0 ? 1 : v < 0 && backwards <= 0 ? -1 : mode
end
"Do the surfaces have to come together (1) or apart (-1) now?"
function closing(b::FrictionLevel, x, z, u, t)
    b.controlled && t > z[1] || return 0
    touching(b, x) && return u[1][] <= 0 ? -1 : 0
    return u[1][] > 0 && u[3][1] > 0 && u[3][2] > 0 ? 1 : 0
end
# One condition for each of the five modes. After a change another one counts, so a simulator sees a
# second change at the same instant too. Two more are for the surfaces that come together and apart.
condition_count(b::FrictionLevel) = (grips(b) ? 5 : 0) + (b.controlled ? 2 : 0)
function conditions!(on, b::FrictionLevel, x, z, u, t)
    if b.controlled
        on[end - 1], on[end] = closing(b, x, z, u, t) == 1, closing(b, x, z, u, t) == -1
    end
    grips(b) || return nothing
    mode = tally(x[1])
    due = next_mode(b, x, z, u, t) != mode
    for k in 1:5
        on[k] = due && k == mode + 3
    end
    return nothing
end
function event!(x, b::FrictionLevel, k, on, z, u, t)
    change = closing(b, x, z, u, t)
    change == 0 || (x[end] = change == 1)
    grips(b) || return nothing
    mode = next_mode(b, x, z, u, t)
    mode == tally(x[1]) && return nothing
    x[1], x[2] = mode, abs(mode) == 2 ? abs(u[length(u) - 1][]) : t
    return nothing
end
function balance(b::FrictionLevel, x, z, u, t)
    P = level(b, x, u) * abs(u[length(u) - 1][]) * touching(b, x)
    return (; supplied = P, lost = P, stored = zero(P))
end

"""
The parts of a dry friction between the nodes a and b. The input `input` is its level, and the next
one the usual speed.
"""
function friction!(q, a, b; input)
    m = node!(q)
    add!(q, Circuits.source("scale", node!(q), m; input = input + 1))
    add!(q, Circuits.currentsource("forwards", a, m; input))
    add!(q, Circuits.currentsource("backwards", b, m; input))
    add!(q, Circuits.diode("hold_forwards", m, a))
    add!(q, Circuits.diode("hold_backwards", m, b))
    return nothing
end
function rubbing(b)
    q = Assembly(b)
    m = ammeter!(q, "load", 1)
    voltmeter!(q, "difference", 1, 2)
    b.damping > 0 && add!(q, Circuits.resistor("damper", m, 2, 1 / b.damping))
    b.friction > 0 && friction!(q, m, 2; input = 1)
    return q.list
end
function rubbing_measures(b, effort)
    list = Pair{String, Tuple}[
        (effort === :torque ? "torque" : "force") => (1, effort, "Friction, from a to b"),
        "difference" => (
            2, effort === :torque ? :speed : :velocity, "Speed of a less that of b")]
    k = b.damping > 0 ? 7 : 6
    b.friction > 0 && push!(list,
        "reserve" => ([k, k + 1], effort,
            "What is missing until it slides forwards, and until it slides backwards"))
    return list
end
function check_friction(T, damping, friction)
    damping > 0 || friction > 0 ||
        refuse(T, "\"damping\" and \"friction\" cannot both be 0.",
            "Without any friction the block is not needed.")
end
const FRICTION_HELP = "Friction between two things, or between one and a housing or frame: a part that grows with the speed, and a dry part that does not. Dry friction holds at rest until the load exceeds it. With \"friction\" 0 it is a damper."

"""
Friction of a bearing, or between two shafts.
"""
struct RotaryFriction <: TerminalBlock
    damping::Float64
    friction::Float64
    rest_ratio::Float64
    usual_speed::Float64
    function RotaryFriction(damping, friction, more...)
        check_friction(RotaryFriction, damping, friction)
        return new(damping, friction, more...)
    end
end
function settings(::Type{<:RotaryFriction})
    [
        Setting("damping", :number, 1e-3; unit = "N·m·s/rad",
            help = "Friction that grows with the speed, per speed", NONNEGATIVE...),
        Setting("friction", :number, 0.1; unit = "N·m",
            help = "Dry friction while sliding, the same at every speed", NONNEGATIVE...),
        REST_RATIO, usual_speed(1.0, "rad/s")]
end
function about(::Type{<:RotaryFriction})
    About("Friction or damper of a shaft"; group = "Motion", help = FRICTION_HELP,
        source = FRICTION_SOURCE, symbol = "rotary_friction")
end
terminals(::RotaryFriction) = ["a", "b"]
kinds(::RotaryFriction) = [:rotation, :rotation]
parts(b::RotaryFriction) = rubbing(b)
steady(b::RotaryFriction) = b.friction > 0 ? [1, 2] : Int[]
measures(b::RotaryFriction) = rubbing_measures(b, :torque)
function behaviour(b::RotaryFriction)
    b.friction > 0 ? FrictionLevel(b.friction, b.rest_ratio, b.usual_speed, false, true) :
    nothing
end

"""
Friction of a slide, or between two things that move in a line.
"""
struct LinearFriction <: TerminalBlock
    damping::Float64
    friction::Float64
    rest_ratio::Float64
    usual_speed::Float64
    function LinearFriction(damping, friction, more...)
        check_friction(LinearFriction, damping, friction)
        return new(damping, friction, more...)
    end
end
function settings(::Type{<:LinearFriction})
    [
        Setting("damping", :number, 1.0; unit = "N·s/m",
            help = "Friction that grows with the speed, per speed", NONNEGATIVE...),
        Setting("friction", :number, 1.0; unit = "N",
            help = "Dry friction while sliding, the same at every speed", NONNEGATIVE...),
        REST_RATIO, usual_speed(0.1, "m/s")]
end
function about(::Type{<:LinearFriction})
    About("Friction or damper"; group = "Motion", help = FRICTION_HELP,
        source = FRICTION_SOURCE, symbol = "linear_friction")
end
terminals(::LinearFriction) = ["a", "b"]
kinds(::LinearFriction) = [:translation, :translation]
parts(b::LinearFriction) = rubbing(b)
steady(b::LinearFriction) = b.friction > 0 ? [1, 2] : Int[]
measures(b::LinearFriction) = rubbing_measures(b, :force)
function behaviour(b::LinearFriction)
    b.friction > 0 ? FrictionLevel(b.friction, b.rest_ratio, b.usual_speed, false, false) :
    nothing
end

"""
Two discs that are pressed together: a clutch, or a brake if one side stands still.
"""
struct Clutch <: TerminalBlock
    torque::Float64
    rest_ratio::Float64
    usual_speed::Float64
end
function settings(::Type{<:Clutch})
    [
        Setting("torque", :number, 10.0; unit = "N·m",
            help = "Torque that it carries while it slips, at the pressure 1. For discs: coefficient of friction · force · mean radius · number of surfaces",
            POSITIVE...),
        REST_RATIO, usual_speed(1.0, "rad/s")]
end
function about(::Type{<:Clutch})
    About("Clutch or brake"; group = "Motion",
        help = "Carries a torque by dry friction, as strong as the input presses. It slips until both sides turn alike, then it holds them together until the load exceeds what it can carry. With b at a housing it is a brake.",
        source = FRICTION_SOURCE, symbol = "clutch")
end
terminals(::Clutch) = ["a", "b"]
kinds(::Clutch) = [:rotation, :rotation]
inports(::Clutch) = [PRESSURE]
behaviour(b::Clutch) = FrictionLevel(b.torque, b.rest_ratio, b.usual_speed, true, true)
function parts(b::Clutch)
    q = Assembly(b)
    m = ammeter!(q, "load", 1)
    voltmeter!(q, "difference", 1, 2)
    s = node!(q)
    add!(q, Circuits.switch("discs", m, s; gate = 4))
    friction!(q, s, 2; input = 2)
    return q.list
end
function measures(::Clutch)
    ["torque" => (1, :torque, "Torque from a to b"),
        "difference" => (2, :speed, "Speed of a less that of b"),
        "reserve" => ([7, 8], :torque,
            "What is missing until it slips forwards, and until it slips backwards")]
end
