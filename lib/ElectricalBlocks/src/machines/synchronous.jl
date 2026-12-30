# Synchronous machines in axes that turn with the rotor: d along the flux of the magnets or, in a
# reluctance machine, along the path of least resistance for the flux, and q a quarter turn ahead.
#
# The states are flux linkages, in V*s: d, q, zero and, where there is one, the field winding.
# First comes the physics, in functions that know nothing of ports. Vectors keep the amplitude,
# so power is 3/2 (v_d i_d + v_q i_q) + 3 v_0 i_0.

"""
A synchronous machine with magnets in the rotor. Magnets on the surface have the same inductance
in d and q; buried ones have a larger one in q, which adds torque.
"""
struct PermanentMagnetMachine <: SignalBlock
    resistance::Float64
    inductance_d::Float64
    inductance_q::Float64
    zero_inductance::Float64
    magnet_flux::Float64
    pole_pairs::Int
    connection::String
end

"""
A synchronous machine without magnets and without a winding in the rotor. Its torque comes from
the difference between the inductances in d and q.
"""
struct SynchronousReluctanceMachine <: SignalBlock
    resistance::Float64
    inductance_d::Float64
    inductance_q::Float64
    zero_inductance::Float64
    pole_pairs::Int
    connection::String
end

"""
A synchronous machine with magnets and a field winding, whose current strengthens or weakens the
flux of the magnets.
"""
struct HybridExcitationMachine <: SignalBlock
    resistance::Float64
    inductance_d::Float64
    inductance_q::Float64
    zero_inductance::Float64
    magnet_flux::Float64
    mutual_inductance::Float64
    field_resistance::Float64
    field_inductance::Float64
    pole_pairs::Int
    connection::String
end
const Synchronous = Union{
    PermanentMagnetMachine, SynchronousReluctanceMachine, HybridExcitationMachine}

# ---------------------------------------------------------------- physics

"What the magnets contribute to the flux linkage d."
magnet_flux(b::Synchronous) = b.magnet_flux
magnet_flux(::SynchronousReluctanceMachine) = 0.0

"Currents `(d, q, zero, field)` that belong to the flux linkages."
function currents(b::Synchronous, flux)
    return ((flux[1] - magnet_flux(b)) / b.inductance_d, flux[2] / b.inductance_q,
        flux[3] / b.zero_inductance, 0.0)
end
function currents(b::HybridExcitationMachine, flux)
    # flux_d - magnets = L_d i_d + M i_f, and flux_f = 3/2 M i_d + L_f i_f
    d, M = flux[1] - b.magnet_flux, b.mutual_inductance
    D = b.inductance_d * b.field_inductance - 1.5M^2
    return ((b.field_inductance * d - M * flux[4]) / D, flux[2] / b.inductance_q,
        flux[3] / b.zero_inductance, (b.inductance_d * flux[4] - 1.5M * d) / D)
end

"Torque on the rotor."
airgap_torque(b::Synchronous, flux, i) = 1.5b.pole_pairs * (flux[1] * i[2] - flux[2] * i[1])

"Rates of the flux linkages d, q and zero, for the voltages `(d, q, zero)` of the windings."
function flux_rates(b::Synchronous, flux, i, v, speed)
    w = b.pole_pairs * speed
    return (v[1] - b.resistance * i[1] + w * flux[2],
        v[2] - b.resistance * i[2] - w * flux[1],
        carries_zero(b.connection) ? v[3] - b.resistance * i[3] : 0.0)
end
field_rate(b::HybridExcitationMachine, i, voltage) = voltage - b.field_resistance * i[4]

"Heat in the windings."
function copper_loss(b::Synchronous, i)
    b.resistance * (1.5 * (i[1]^2 + i[2]^2) + 3i[3]^2) + field_loss(b, i)
end
field_loss(::Synchronous, i) = 0.0
field_loss(b::HybridExcitationMachine, i) = b.field_resistance * i[4]^2

"Energy that the currents store."
function magnetic_energy(b::Synchronous, i)
    0.75 * (b.inductance_d * i[1]^2 + b.inductance_q * i[2]^2) +
    1.5b.zero_inductance * i[3]^2 + field_energy(b, i)
end
field_energy(::Synchronous, i) = 0.0
function field_energy(b::HybridExcitationMachine, i)
    1.5b.mutual_inductance * i[1] * i[4] + b.field_inductance * i[4]^2 / 2
end

# ---------------------------------------------------------------- the blocks

function inductance(name, axis, default)
    Setting(name, :number, default; unit = "H",
        help = "Inductance in the $axis axis", POSITIVE...)
end
function settings(::Type{<:PermanentMagnetMachine})
    [resistance(0.05), inductance("inductance_d", "d", 0.5e-3),
        inductance("inductance_q", "q", 1e-3), zero_inductance(0.2e-3),
        Setting("magnet_flux", :number, 0.1; unit = "V*s", NONNEGATIVE...,
            help = "Flux linkage of one phase with the magnets, largest value"),
        pole_pairs(4), CONNECTION]
end
function settings(::Type{<:SynchronousReluctanceMachine})
    [resistance(0.5), inductance("inductance_d", "d", 0.1),
        inductance("inductance_q", "q", 0.02), zero_inductance(5e-3), pole_pairs(2), CONNECTION]
end
function settings(::Type{<:HybridExcitationMachine})
    [resistance(0.05), inductance("inductance_d", "d", 0.6e-3),
        inductance("inductance_q", "q", 0.8e-3), zero_inductance(0.2e-3),
        Setting("magnet_flux", :number, 0.06; unit = "V*s", NONNEGATIVE...,
            help = "Flux linkage of one phase with the magnets, largest value"),
        Setting("mutual_inductance", :number, 5e-3; unit = "H", NONNEGATIVE...,
            help = "Flux linkage of one phase per ampere in the field winding, largest value"),
        Setting("field_resistance", :number, 5.0; unit = "Ohm", NONNEGATIVE...,
            help = "Resistance of the field winding"),
        Setting("field_inductance", :number, 0.2; unit = "H", POSITIVE...,
            help = "Inductance of the field winding"),
        pole_pairs(4), CONNECTION]
end
function make(T::Type{<:HybridExcitationMachine}, given...)
    b = T(given...)
    1.5b.mutual_inductance^2 < b.inductance_d * b.field_inductance ||
        refuse(T, "the mutual inductance is too large for the other two inductances.",
            "3/2 mutual_inductance^2 has to be less than inductance_d * field_inductance.")
    return b
end

const KRAUSE = "P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems"
function about(::Type{<:PermanentMagnetMachine})
    About("Permanent-magnet machine"; group = "Machines",
        help = "A synchronous machine with magnets in the rotor and sinusoidal flux. Different inductances in d and q describe buried magnets. Saturation and iron loss are left out.",
        source = "$KRAUSE, chapter on permanent-magnet AC machines", symbol = "pmsm")
end
function about(::Type{<:SynchronousReluctanceMachine})
    About("Synchronous reluctance machine"; group = "Machines",
        help = "A synchronous machine without magnets or a winding in the rotor. Its torque comes from the difference between the inductances in d and q. Saturation, which matters in real ones, is left out.",
        source = "$KRAUSE, chapter on synchronous machines, without the windings of the rotor",
        symbol = "reluctance")
end
function about(::Type{<:HybridExcitationMachine})
    About("Machine with magnets and field winding"; group = "Machines",
        help = "A synchronous machine whose field winding strengthens or weakens the flux of its magnets. All quantities of the field winding are its own, not referred to the stator. Saturation and iron loss are left out.",
        source = "$KRAUSE, chapter on synchronous machines, with a field winding and a constant flux of the magnets added in d",
        symbol = "hybridexcitation")
end

inports(::Synchronous) = [TERMINAL_VOLTAGE, SHAFT_ANGLE, SHAFT_SPEED]
function inports(::HybridExcitationMachine)
    [TERMINAL_VOLTAGE, SHAFT_ANGLE, SHAFT_SPEED, FIELD_VOLTAGE]
end
outports(::Synchronous) = [TERMINAL_CURRENT, ROTOR_TORQUE]
function outports(::HybridExcitationMachine)
    [TERMINAL_CURRENT, ROTOR_TORQUE,
        Port("field_current"; unit = "A", help = "Current into the field winding")]
end
# only the angle: the currents turn with the rotor
feedthrough(::Synchronous) = [false, true, false]
feedthrough(::HybridExcitationMachine) = [false, true, false, false]

initial_continuous(b::Synchronous) = [magnet_flux(b), 0.0, 0.0]
initial_continuous(b::HybridExcitationMachine) = [b.magnet_flux, 0.0, 0.0, 0.0]

function terminal_currents(b::Synchronous, i, angle)
    alpha, beta = unpark(i[1], i[2], b.pole_pairs * angle)
    return terminal_currents(b.connection, alpha, beta, i[3])
end
function outputs!(y, b::Synchronous, x, z, u, t)
    i = currents(b, x)
    y[1] .= terminal_currents(b, i, u[2][])
    y[2][] = airgap_torque(b, x, i)
    b isa HybridExcitationMachine && (y[3][] = i[4])
    return nothing
end
function derivatives!(dx, b::Synchronous, x, z, u, t)
    i = currents(b, x)
    alpha, beta, zero = winding_voltages(b.connection, u[1])
    d, q = park(alpha, beta, b.pole_pairs * u[2][])
    dx[1], dx[2], dx[3] = flux_rates(b, x, i, (d, q, zero), u[3][])
    b isa HybridExcitationMachine && (dx[4] = field_rate(b, i, u[4][]))
    return nothing
end
function balance(b::Synchronous, x, z, u, t)
    i = currents(b, x)
    supplied = terminal_power(u[1], terminal_currents(b, i, u[2][])) -
               airgap_torque(b, x, i) * u[3][]
    b isa HybridExcitationMachine && (supplied += u[4][] * i[4])
    return (; supplied, lost = copper_loss(b, i), stored = magnetic_energy(b, i))
end
