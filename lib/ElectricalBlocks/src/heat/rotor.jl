# A rotor with magnets and the air gap around it, as a part of a magnetic circuit. With windings and
# a yoke it becomes a motor that is put together piece by piece.
#
# Seen from a pole of the stator, a round rotor is a constant reluctance, the gap, in a row with a
# magnetomotive force that turns with the rotor. The force on the rotor follows from the energy.

const ROTOR_GAP = [
    Setting("poles", :whole, 3; smallest = 2.0, largest = 12.0,
        help = "Poles of the stator, evenly around the rotor"),
    Setting("pole_pairs", :whole, 1; smallest = 1.0, help = "Pairs of poles of the rotor"),
    Setting("magnet_mmf", :number, 500.0; unit = "A", NONNEGATIVE...,
        help = "Largest magnetomotive force of the magnets"),
    Setting("gap_reluctance", :number, 1e6; unit = "1/H", POSITIVE...,
        help = "Reluctance of the gap under one pole of the stator, with that of the magnets"),
    Setting("start_angle", :number, 0.0; unit = "rad",
        help = "Angle at the start. At 0 a north pole of the rotor stands under pole 1")]
const ROTOR_SOURCE = "Derived here from the energy of a magnetic field with several windings, torque = −∂W/∂θ at constant flux: J. L. Kirtley Jr., class notes 1 of 6.685: Electromagnetic Forces, section 3.1, MIT OpenCourseWare. The field of the magnets is a cosine around the rotor"

"The magnetomotive forces of a turning rotor, and its torque."
struct RotorField <: SignalBlock
    poles::Int
    pole_pairs::Int
    magnet_mmf::Float64
    gap_reluctance::Float64
    start_angle::Float64
end
settings(::Type{<:RotorField}) = ROTOR_GAP
function about(::Type{<:RotorField})
    About("Field of a rotor"; group = "Magnetism", help = "Magnets that turn.",
        source = ROTOR_SOURCE)
end
function inports(b::RotorField)
    [Port("speed"; unit = "rad/s", help = "Speed of the shaft"),
        Port("gap_mmf"; size = (b.poles,), unit = "A",
            help = "Magnetomotive force of the gap under each pole"),
        Port("flux_rate"; size = (b.poles,), unit = "V",
            help = "Rate of the flux from each pole into the rotor")]
end
function outports(b::RotorField)
    [
        Port("rotor_mmf"; size = (b.poles,), unit = "A",
            help = "Magnetomotive force of the magnets under each pole"),
        Port("torque"; unit = "N*m", help = "Torque on the rotor"),
        Port("angle"; unit = "rad", help = "Angle of the shaft, not reduced to one turn"),
        Port("flux"; size = (b.poles,), unit = "V*s",
            help = "Flux from each pole into the rotor")]
end
feedthrough(::RotorField) = [false, true, false]
initial_continuous(b::RotorField) = [b.start_angle]
"The electric angle of the rotor, seen from pole k."
seen_from(b, angle, k) = b.pole_pairs * (angle - 2pi * (k - 1) / b.poles)
function outputs!(y, b::RotorField, x, z, u, t)
    torque = zero(x[1] * u[2][1])
    for k in 1:(b.poles)
        s, c = sincos(seen_from(b, x[1], k))
        flux = u[2][k] / b.gap_reluctance
        y[1][k] = b.magnet_mmf * c
        y[4][k] = flux
        torque -= b.pole_pairs * b.magnet_mmf * s * flux
    end
    y[2][], y[3][] = torque, x[1]
    return nothing
end
derivatives!(dx, ::RotorField, x, z, u, t) = (dx[1] = u[1][]; nothing)
"The energy of the magnets in the field: it belongs to neither the gap nor the shaft."
function balance(b::RotorField, x, z, u, t)
    stored = supplied = zero(x[1] * u[1][] * u[2][1])
    for k in 1:(b.poles)
        s, c = sincos(seen_from(b, x[1], k))
        flux = u[2][k] / b.gap_reluctance
        stored -= b.magnet_mmf * c * flux
        supplied += b.magnet_mmf * (b.pole_pairs * s * flux * u[1][] - c * u[3][k])
    end
    return (; supplied, lost = zero(supplied), stored)
end

"""
A round rotor with magnets, and the air gap around it.
"""
struct MagnetRotor <: TerminalBlock
    poles::Int
    pole_pairs::Int
    magnet_mmf::Float64
    gap_reluctance::Float64
    start_angle::Float64
end
settings(::Type{<:MagnetRotor}) = ROTOR_GAP
function about(::Type{<:MagnetRotor})
    About("Rotor with magnets"; group = "Magnetism",
        help = "A round rotor with magnets and the air gap around it. Join a winding to each pole of the stator, the other ends of the windings to each other, and the result is a motor. The rotor has no inertia of its own. At the start the flux is the one that the magnets drive through iron without reluctance.",
        source = ROTOR_SOURCE, symbol = "magnet_rotor")
end
terminals(b::MagnetRotor) = [["pole$k" for k in 1:(b.poles)]; "shaft"]
kinds(b::MagnetRotor) = [fill(:magnetic, b.poles); :rotation]
function behaviour(b::MagnetRotor)
    RotorField(b.poles, b.pole_pairs, b.magnet_mmf, b.gap_reluctance, b.start_angle)
end
function parts(b::MagnetRotor)
    q, n = Assembly(b), b.poles
    iron = node!(q)
    under = [b.magnet_mmf * cos(seen_from(b, b.start_angle, k)) for k in 1:n]
    inner = [node!(q) for _ in 1:n]
    for k in 1:n
        # the fluxes of all poles add up to zero in the rotor
        add!(q, Circuits.capacitor("gap$k", k, inner[k], 1 / b.gap_reluctance;
            x0 = under[k] - sum(under) / n))
    end
    foreach(k -> add!(q, Circuits.source("magnet$k", iron, inner[k]; input = k)), 1:n)
    voltmeter!(q, "speed", n + 1, 0)
    add!(q, Circuits.currentsource("drive", 0, n + 1; input = n + 1))
    return q.list
end
function measures(b::MagnetRotor)
    n = b.poles
    return ["speed" => (2n + 1, :speed, "Speed of the shaft"),
        "gap_mmf" => (collect(1:n), :mmf, "Magnetomotive force of the gap under each pole"),
        "flux_rate" => (collect(1:n), :flux_rate,
            "Rate of the flux from each pole into the rotor")]
end
