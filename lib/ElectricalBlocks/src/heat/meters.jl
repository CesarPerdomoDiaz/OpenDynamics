# Meters between two terminals. They change nothing and also count what has passed.

"What has passed through a meter since the start: a flow or a power, summed up over time."
struct PassedBy <: SignalBlock
    what::String
    start::Float64
end
const PASSING = ["heat", "rotation", "motion in a line", "flux"]
function settings(::Type{<:PassedBy})
    [Setting("what", :choice, "heat"; options = PASSING, help = "What is measured"),
        Setting("start", :number, 0.0; help = "Angle, position or flux at the start")]
end
function about(::Type{<:PassedBy})
    About("Counter of a meter"; group = "Motion",
        help = "Sums up over time what goes through a meter.",
        source = "Definitions: heat = ∫ heat flow dt, angle = ∫ speed dt, flux = ∫ rate dt, work = ∫ torque·speed dt")
end
turning(b::PassedBy) = b.what == "rotation"
function inports(b::PassedBy)
    b.what == "heat" &&
        return [Port("heat_flow"; unit = "W", help = "Heat flow from a to b")]
    b.what == "flux" &&
        return [Port("flux_rate"; unit = "V", help = "Rate of the flux")]
    turning(b) && return [Port("speed"; unit = "rad/s", help = "Speed"),
        Port("torque"; unit = "N*m", help = "Torque from a to b")]
    return [Port("speed"; unit = "m/s", help = "Speed"),
        Port("force"; unit = "N", help = "Force from a to b")]
end
function outports(b::PassedBy)
    b.what == "heat" &&
        return [Port("heat"; unit = "J", help = "Heat that has passed from a to b")]
    b.what == "flux" && return [Port("flux"; unit = "V*s", help = "Flux from a to b")]
    work = Port("work"; unit = "J", help = "Work that has passed from a to b")
    return [
        turning(b) ? Port("angle"; unit = "rad", help = "Angle, not reduced to one turn") :
        Port("position"; unit = "m", help = "Position"),
        work]
end
feedthrough(b::PassedBy) = fill(false, length(inports(b)))
function initial_continuous(b::PassedBy)
    return b.what == "heat" ? [0.0] : b.what == "flux" ? [b.start] : [b.start, 0.0]
end
function outputs!(y, ::PassedBy, x, z, u, t)
    for k in eachindex(x)
        y[k][] = x[k]
    end
    return nothing
end
function derivatives!(dx, ::PassedBy, x, z, u, t)
    dx[1] = u[1][]
    length(x) == 2 && (dx[2] = u[1][] * u[2][])
    return nothing
end

"The potential of the first terminal, and what flows from it to the second."
function meter(b)
    q = Assembly(b)
    voltmeter!(q, "potential", 1, 0)
    add!(q, Circuits.transformer("flow", 1, 2, 1, 1, 1.0))
    return q.list
end

"""
A meter for temperature, heat flow and the heat that has passed.
"""
struct HeatMeter <: TerminalBlock end
function about(::Type{<:HeatMeter})
    About("Meter for heat"; group = "Heat",
        help = "Measures the temperature, the heat flow from a to b, and the heat that has passed since the start. For the temperature alone, leave b at an open end.",
        source = "Definition: heat = ∫ heat flow dt", symbol = "heat_meter")
end
terminals(::HeatMeter) = ["a", "b"]
kinds(::HeatMeter) = [:heat, :heat]
parts(b::HeatMeter) = meter(b)
behaviour(::HeatMeter) = PassedBy("heat", 0.0)
function measures(::HeatMeter)
    ["temperature" => (1, :temperature, "Temperature, from the absolute zero"),
        "heat_flow" => (2, :heat, "Heat flow from a to b")]
end

"""
A meter for speed, torque, angle and work of a shaft.
"""
struct RotationMeter <: TerminalBlock
    start_angle::Float64
end
function settings(::Type{<:RotationMeter})
    [Setting("start_angle", :number, 0.0; unit = "rad", help = "Angle at the start")]
end
function about(::Type{<:RotationMeter})
    About("Meter of a shaft"; group = "Motion",
        help = "Measures speed and torque, and sums up the angle and the work that has passed from a to b. For speed and angle alone, leave b at an open end.",
        source = "Definitions: angle = ∫ speed dt, work = ∫ torque·speed dt",
        symbol = "rotation_meter")
end
terminals(::RotationMeter) = ["a", "b"]
kinds(::RotationMeter) = [:rotation, :rotation]
parts(b::RotationMeter) = meter(b)
behaviour(b::RotationMeter) = PassedBy("rotation", b.start_angle)
function measures(::RotationMeter)
    ["speed" => (1, :speed, "Speed"), "torque" => (2, :torque, "Torque from a to b")]
end

"""
A meter for speed, force, position and work in a line.
"""
struct MotionMeter <: TerminalBlock
    start_position::Float64
end
function settings(::Type{<:MotionMeter})
    [Setting("start_position", :number, 0.0; unit = "m", help = "Position at the start")]
end
function about(::Type{<:MotionMeter})
    About("Meter of motion in a line"; group = "Motion",
        help = "Measures speed and force, and sums up the position and the work that has passed from a to b. For speed and position alone, leave b at an open end.",
        source = "Definitions: position = ∫ speed dt, work = ∫ force·speed dt",
        symbol = "motion_meter")
end
terminals(::MotionMeter) = ["a", "b"]
kinds(::MotionMeter) = [:translation, :translation]
parts(b::MotionMeter) = meter(b)
behaviour(b::MotionMeter) = PassedBy("motion in a line", b.start_position)
function measures(::MotionMeter)
    ["speed" => (1, :velocity, "Speed"), "force" => (2, :force, "Force from a to b")]
end
