# Things that turn and things that move in a line. The speed is a potential against what stands
# still, node 0, and torque or force goes through the parts like a current. An inertia or a mass is
# then a capacitor, a spring a coil, a damper a resistor, and a gear an ideal transformer.

const MECHANICS = "documentation of the Modelica Standard Library 4.0.0 (Modelica Association, BSD licence)"

"""
A body that turns.
"""
struct Inertia <: TerminalBlock
    inertia::Float64
    start_speed::Float64
end
function settings(::Type{<:Inertia})
    [
        Setting("inertia", :number, 0.01; unit = "kg·m²",
            help = "Torque per angular acceleration",
            POSITIVE...),
        Setting("start_speed", :number, 0.0; unit = "rad/s", help = "Speed at the start")]
end
function about(::Type{<:Inertia})
    About("Inertia"; group = "Motion",
        help = "A stiff body on a shaft. Its speed cannot jump.",
        source = "Newton's second law for a turning body, torque = J·dω/dt", symbol = "inertia")
end
terminals(::Inertia) = ["a"]
kinds(::Inertia) = [:rotation]
parts(b::Inertia) = [Circuits.capacitor("", 1, 0, b.inertia; x0 = b.start_speed)]
function measures(::Inertia)
    ["speed" => (1, :speed, "Speed"),
        "torque" => (1, :torque, "Torque that speeds it up")]
end

"""
A body that moves in a line.
"""
struct Mass <: TerminalBlock
    mass::Float64
    start_speed::Float64
end
function settings(::Type{<:Mass})
    [
        Setting("mass", :number, 1.0; unit = "kg",
            help = "Force per acceleration", POSITIVE...),
        Setting("start_speed", :number, 0.0; unit = "m/s", help = "Speed at the start")]
end
function about(::Type{<:Mass})
    About("Mass"; group = "Motion",
        help = "A stiff body that moves in a line. Its speed cannot jump. Its weight, if it counts, is a source of force beside it.",
        source = "Newton's second law, force = m·dv/dt", symbol = "mass")
end
terminals(::Mass) = ["a"]
kinds(::Mass) = [:translation]
parts(b::Mass) = [Circuits.capacitor("", 1, 0, b.mass; x0 = b.start_speed)]
function measures(::Mass)
    ["speed" => (1, :velocity, "Speed"), "force" => (1, :force, "Force that speeds it up")]
end

"""
What a shaft is held by: the ground of everything that turns.
"""
struct Housing <: TerminalBlock end
function about(::Type{<:Housing})
    About("Housing"; group = "Motion",
        help = "Does not turn, whatever torque acts on it. A brake, a bearing or a spring that is held at one end needs it.",
        source = "Definition: speed = 0", symbol = "housing")
end
terminals(::Housing) = ["a"]
kinds(::Housing) = [:rotation]
# an ideal transformer with a shorted second side: a joint whose flow can be measured
parts(::Housing) = [Circuits.transformer("", 1, 0, 0, 0, 1.0)]
measures(::Housing) = ["torque" => (1, :torque, "Torque on the housing")]

"""
What stands still beside things that move in a line.
"""
struct Frame <: TerminalBlock end
function about(::Type{<:Frame})
    About("Frame"; group = "Motion",
        help = "Does not move, whatever force acts on it: the floor, a wall or the frame of a machine.",
        source = "Definition: speed = 0", symbol = "frame")
end
terminals(::Frame) = ["a"]
kinds(::Frame) = [:translation]
parts(::Frame) = [Circuits.transformer("", 1, 0, 0, 0, 1.0)]
measures(::Frame) = ["force" => (1, :force, "Force on the frame")]

# ---------------------------------------------------------------- springs

function spring(b, stretch)
    q = Assembly(b)
    m = ammeter!(q, "load", 1)
    add!(q, Circuits.inductor("spring", m, 2, 1 / b.stiffness; x0 = b.stiffness * stretch))
    b.damping > 0 && add!(q, Circuits.resistor("damper", m, 2, 1 / b.damping))
    return q.list
end
const SPRING_SOURCE = "Hooke's law, and a damper whose resistance grows with the speed; both side by side"

"""
A shaft that twists, or a coupling: a spring with a damper beside it.
"""
struct TorsionSpring <: TerminalBlock
    stiffness::Float64
    damping::Float64
    start_twist::Float64
end
function settings(::Type{<:TorsionSpring})
    [
        Setting("stiffness", :number, 100.0; unit = "N·m/rad", help = "Torque per angle",
            POSITIVE...),
        Setting("damping", :number, 0.0; unit = "N·m·s/rad",
            help = "Torque of the damper beside it, per difference of the speeds",
            NONNEGATIVE...),
        Setting("start_twist", :number, 0.0; unit = "rad",
            help = "Angle of a ahead of b at the start. At 0 there is no torque")]
end
function about(::Type{<:TorsionSpring})
    About("Spring of a shaft"; group = "Motion",
        help = "A shaft or coupling that twists under its torque, with a damper beside it if wanted.",
        source = SPRING_SOURCE, symbol = "torsion_spring")
end
terminals(::TorsionSpring) = ["a", "b"]
kinds(::TorsionSpring) = [:rotation, :rotation]
parts(b::TorsionSpring) = spring(b, b.start_twist)
function measures(::TorsionSpring)
    ["torque" => (1, :torque, "Torque from a to b, with that of the damper"),
        "difference" => (2, :speed, "Speed of a less that of b")]
end

"""
A spring in a line with a damper beside it.
"""
struct LinearSpring <: TerminalBlock
    stiffness::Float64
    damping::Float64
    start_shift::Float64
end
function settings(::Type{<:LinearSpring})
    [
        Setting("stiffness", :number, 1000.0; unit = "N/m", help = "Force per length",
            POSITIVE...),
        Setting("damping", :number, 0.0; unit = "N·s/m",
            help = "Force of the damper beside it, per difference of the speeds",
            NONNEGATIVE...),
        Setting("start_shift", :number, 0.0; unit = "m",
            help = "How far a has moved towards b at the start. At 0 there is no force")]
end
function about(::Type{<:LinearSpring})
    About("Spring"; group = "Motion",
        help = "A spring between two things that move in a line, with a damper beside it if wanted.",
        source = SPRING_SOURCE, symbol = "linear_spring")
end
terminals(::LinearSpring) = ["a", "b"]
kinds(::LinearSpring) = [:translation, :translation]
parts(b::LinearSpring) = spring(b, b.start_shift)
function measures(::LinearSpring)
    ["force" => (1, :force, "Force from a to b, with that of the damper"),
        "difference" => (2, :velocity, "Speed of a less that of b")]
end

# ---------------------------------------------------------------- gears

"""
A gear between two shafts, without losses, play or inertia.
"""
struct Gear <: TerminalBlock
    ratio::Float64
    function Gear(ratio)
        ratio == 0 && refuse(Gear, "\"ratio\" cannot be 0.")
        return new(ratio)
    end
end
function settings(::Type{<:Gear})
    [Setting("ratio", :number, 10.0;
        help = "Speed of a per speed of b. Below 0, they turn in opposite directions")]
end
function about(::Type{<:Gear})
    About("Gear"; group = "Motion",
        help = "Two shafts with a fixed ratio of their speeds. Its housing stands still. Inertia, friction and springs are blocks beside it.",
        source = "ω_a = ratio·ω_b, and no power is lost: torque_b = ratio·torque_a",
        symbol = "gear")
end
terminals(::Gear) = ["a", "b"]
kinds(::Gear) = [:rotation, :rotation]
function parts(b::Gear)
    q = Assembly(b)
    add!(q, Circuits.transformer("gear", 1, 0, ammeter_to!(q, "output", 2), 0, b.ratio))
    return q.list
end
function measures(::Gear)
    ["speed" => (2, :speed, "Speed of a"), "torque" => (2, :torque, "Torque into a"),
        "output_torque" => (1, :torque, "Torque out of b")]
end

"""
A wheel, a pinion with its rack, or a screw: what turns moves something in a line.
"""
struct RackDrive <: TerminalBlock
    radius::Float64
end
function settings(::Type{<:RackDrive})
    [Setting("radius", :number, 0.02; unit = "m",
        help = "Way in a line per radian: the radius of the wheel, or the lead of a screw divided by 2π",
        POSITIVE...)]
end
function about(::Type{<:RackDrive})
    About("Rack, wheel or screw"; group = "Motion",
        help = "Turns the motion of a shaft into motion in a line, and back, without losses or play.",
        source = "v = radius·ω and torque = radius·force: $MECHANICS, Mechanics.Rotational.Components.IdealGearR2T",
        symbol = "rack_drive")
end
terminals(::RackDrive) = ["shaft", "rod"]
kinds(::RackDrive) = [:rotation, :translation]
function parts(b::RackDrive)
    q = Assembly(b)
    add!(q, Circuits.transformer("drive", 1, 0, ammeter_to!(q, "output", 2), 0,
        1 / b.radius))
    return q.list
end
function measures(::RackDrive)
    ["speed" => (2, :speed, "Speed of the shaft"),
        "torque" => (2, :torque, "Torque into the shaft"),
        "force" => (1, :force, "Force out of the rod")]
end

# ---------------------------------------------------------------- sources

"""
A torque that is given by a signal.
"""
struct TorqueSource <: TerminalBlock end
function about(::Type{<:TorqueSource})
    About("Source of torque"; group = "Motion",
        help = "The input is the torque on the shaft, whatever its speed. Below 0 it is a load on a shaft that turns forward.",
        source = "Definition: torque = input", symbol = "torque_source")
end
terminals(::TorqueSource) = ["a"]
kinds(::TorqueSource) = [:rotation]
inports(::TorqueSource) = [Port("torque"; unit = "N*m", help = "Torque on the shaft")]
parts(::TorqueSource) = [Circuits.currentsource("", 0, 1; input = 1)]
measures(::TorqueSource) = ["torque" => (1, :torque, "Torque on the shaft")]

"""
A force that is given by a signal.
"""
struct ForceSource <: TerminalBlock end
function about(::Type{<:ForceSource})
    About("Source of force"; group = "Motion",
        help = "The input is the force on what is joined to it, whatever its speed.",
        source = "Definition: force = input", symbol = "force_source")
end
terminals(::ForceSource) = ["a"]
kinds(::ForceSource) = [:translation]
inports(::ForceSource) = [Port("force"; unit = "N", help = "Force on the terminal")]
parts(::ForceSource) = [Circuits.currentsource("", 0, 1; input = 1)]
measures(::ForceSource) = ["force" => (1, :force, "Force on the terminal")]

function mover(b)
    q = Assembly(b)
    add!(q, Circuits.source("speed", ammeter_to!(q, "output", 1), 0; input = 1))
    return q.list
end

"""
A shaft that turns with the speed given by a signal, whatever torque it takes.
"""
struct SpeedSource <: TerminalBlock
    steady::Bool
end
settings(::Type{<:SpeedSource}) = [STEADY]
function about(::Type{<:SpeedSource})
    About("Shaft with a given speed"; group = "Motion",
        help = "The input is the speed, whatever torque it takes. Join it to an inertia through a spring.",
        source = "Definition: speed = input", symbol = "speed_source")
end
terminals(::SpeedSource) = ["a"]
kinds(::SpeedSource) = [:rotation]
inports(::SpeedSource) = [Port("speed"; unit = "rad/s", help = "Speed of the shaft")]
parts(b::SpeedSource) = mover(b)
steady(b::SpeedSource) = b.steady ? [1] : Int[]
function measures(::SpeedSource)
    ["torque" => (1, :torque, "Torque that it needs, out of the terminal")]
end

"""
Something that moves in a line with the speed given by a signal, whatever force it takes.
"""
struct VelocitySource <: TerminalBlock
    steady::Bool
end
settings(::Type{<:VelocitySource}) = [STEADY]
function about(::Type{<:VelocitySource})
    About("Motion with a given speed"; group = "Motion",
        help = "The input is the speed in a line, whatever force it takes. Join it to a mass through a spring.",
        source = "Definition: speed = input", symbol = "velocity_source")
end
terminals(::VelocitySource) = ["a"]
kinds(::VelocitySource) = [:translation]
inports(::VelocitySource) = [Port("speed"; unit = "m/s", help = "Speed in the line")]
parts(b::VelocitySource) = mover(b)
steady(b::VelocitySource) = b.steady ? [1] : Int[]
function measures(::VelocitySource)
    ["force" => (1, :force, "Force that it needs, out of the terminal")]
end
