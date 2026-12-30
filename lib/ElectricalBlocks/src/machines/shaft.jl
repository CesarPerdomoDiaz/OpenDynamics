# The shaft that machines and loads share: one stiff body with friction.

"""
A turning mass. It adds the torques of its machines, takes off the load and friction, and gives
the angle and the speed to everyone.
"""
struct Shaft <: SignalBlock
    inertia::Float64
    viscous_friction::Float64
    dry_friction::Float64
    torques::Int
    initial_speed::Float64
    initial_angle::Float64
end
function settings(::Type{<:Shaft})
    [
        Setting("inertia", :number, 0.01; unit = "kg*m^2",
            help = "Inertia of everything that turns", POSITIVE...),
        Setting("viscous_friction", :number, 1e-3; unit = "N*m*s/rad",
            help = "Friction torque that grows with the speed, per speed", NONNEGATIVE...),
        Setting("dry_friction", :number, 0.0; unit = "N*m",
            help = "Friction torque that does not depend on the speed. At rest it holds the shaft until the other torques exceed it",
            NONNEGATIVE...),
        Setting("torques", :whole, 1; smallest = 1.0, largest = 8.0,
            help = "How many machines drive the shaft"),
        Setting("initial_speed", :number, 0.0; unit = "rad/s", help = "Speed at the start"),
        Setting("initial_angle", :number, 0.0; unit = "rad", help = "Angle at the start")]
end
function about(::Type{<:Shaft})
    About("Shaft"; group = "Shafts and loads",
        help = "A stiff turning mass with friction. It adds the torques of its machines and gives angle and speed. The angle counts on over many turns.",
        source = "Newton's second law for a turning body. Dry friction with a true standstill: D. Karnopp, Computer Simulation of Stick-Slip Friction in Mechanical Dynamic Systems, Journal of Dynamic Systems, Measurement, and Control 107 (1985), pages 100-103",
        symbol = "shaft")
end

function inports(b::Shaft)
    name(k) = b.torques == 1 ? "torque" : "torque$k"
    return [[Port(name(k); unit = "N*m", help = "Torque of a machine, positive drives forward")
             for k in 1:(b.torques)];
            Port("load"; unit = "N*m", help = "Torque of the load, positive holds back")]
end
function outports(::Shaft)
    [Port("angle"; unit = "rad", help = "Angle, not reduced to one turn"),
        Port("speed"; unit = "rad/s", help = "Speed")]
end
feedthrough(b::Shaft) = fill(false, b.torques + 1)

# States: angle, speed, and the direction in which dry friction lets the shaft slide: 1, -1, or 0
# while it holds. Only events change the direction. The discrete state is the time of the start.
initial_continuous(b::Shaft) = [b.initial_angle, b.initial_speed, sign(b.initial_speed)]
initial_discrete(::Shaft) = [0.0]
start!(x, z, ::Shaft, u, t) = (z[1] = t; nothing)
direction(x) = x[3] > 0.5 ? 1 : x[3] < -0.5 ? -1 : 0

"What drives the shaft, before friction."
function driving_torque(b::Shaft, u)
    total = -u[end][]
    for k in 1:(b.torques)
        total += u[k][]
    end
    return total
end
function friction_torque(b::Shaft, x)
    b.viscous_friction * x[2] + (b.dry_friction > 0 ? direction(x) * b.dry_friction : 0.0)
end
holds(b::Shaft, x) = b.dry_friction > 0 && direction(x) == 0

function outputs!(y, ::Shaft, x, z, u, t)
    y[1][] = x[1]
    y[2][] = x[2]
    return nothing
end
function derivatives!(dx, b::Shaft, x, z, u, t)
    dx[1] = x[2]
    dx[2] = holds(b, x) ? 0.0 :
            (driving_torque(b, u) - friction_torque(b, x)) / b.inertia
    dx[3] = 0
    return nothing
end
turns_back(x) = direction(x) * x[2] < 0
breaks_loose(b::Shaft, x, u) = holds(b, x) && abs(driving_torque(b, u)) > b.dry_friction
condition_count(b::Shaft) = b.dry_friction > 0 ? 2 : 0
function conditions!(on, b::Shaft, x, z, u, t)
    b.dry_friction > 0 || return nothing
    on[1] = turns_back(x)
    on[2] = breaks_loose(b, x, u) && t > z[1]
    return nothing
end
function event!(x, b::Shaft, k, on, z, u, t)
    if turns_back(x)
        x[2] = 0
        x[3] = 0
    end
    breaks_loose(b, x, u) && (x[3] = sign(driving_torque(b, u)))
    return nothing
end
function balance(b::Shaft, x, z, u, t)
    (; supplied = driving_torque(b, u) * x[2], lost = friction_torque(b, x) * x[2],
        stored = b.inertia * x[2]^2 / 2)
end
