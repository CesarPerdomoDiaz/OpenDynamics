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
    iron_resistance::Float64
    iron_frequency::Float64
    hysteresis_share::Float64
    temperature_input::Bool
    temperature_coefficient::Float64
    reference_temperature::Float64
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
    iron_resistance::Float64
    iron_frequency::Float64
    hysteresis_share::Float64
    temperature_input::Bool
    temperature_coefficient::Float64
    reference_temperature::Float64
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
    iron_resistance::Float64
    iron_frequency::Float64
    hysteresis_share::Float64
    temperature_input::Bool
    temperature_coefficient::Float64
    reference_temperature::Float64
end
const Synchronous = Union{
    PermanentMagnetMachine, SynchronousReluctanceMachine, HybridExcitationMachine}
const AnySynchronous = Union{
    Synchronous, PermanentMagnetTableMachine, SynchronousTableMachine}
const WithField = Union{HybridExcitationMachine, SynchronousTableMachine}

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

"""
Currents `(d, q, zero, field)`, torque on the rotor and stored energy, for flux linkages at an
electrical angle, without iron loss.
"""
function magnetics(b::Synchronous, flux, turn)
    i = currents(b, flux)
    return i, airgap_torque(b, flux, i), magnetic_energy(b, i)
end
function magnetics(b::PermanentMagnetTableMachine, flux, turn)
    m = from_flux(b.table, flux[1], flux[2], turn)
    zero_ = flux[3] / b.zero_inductance
    torque = 1.5b.pole_pairs * (flux[1] * m.q - flux[2] * m.d + m.pull) +
             own_torque(b, m.d, m.q, turn)
    return (m.d, m.q, zero_, 0.0), torque, 1.5 * (m.energy + b.zero_inductance * zero_^2)
end
function magnetics(b::SynchronousTableMachine, flux, turn)
    i, energy = from_flux(b.table, (flux[1], flux[2], flux[4] / 1.5))
    zero_ = flux[3] / b.zero_inductance
    return (i[1], i[2], zero_, i[3]), 1.5b.pole_pairs * (flux[1] * i[2] - flux[2] * i[1]),
    1.5 * (energy + b.zero_inductance * zero_^2)
end
"""
The currents in the resistance that stands for the iron loss. The turning flux induces
`speed * (-flux_q, flux_d)` there. What a change of the flux adds is left out, so that no current
depends on a voltage at once.
"""
function iron_currents(b, flux, w)
    has_iron(b) || return zero(flux[1]), zero(flux[2])
    g = iron_conductance(b, w) * w
    return -g * flux[2], g * flux[1]
end
"The currents of the terminals: what magnetises, and what the iron takes."
function with_iron(b, flux, i, w)
    d, q = iron_currents(b, flux, w)
    return (i[1] + d, i[2] + q, i[3], i[4])
end
"Rates of the flux linkages d, q and zero, for the voltages `(d, q, zero)` of the windings."
function flux_rates(b::AnySynchronous, flux, i, v, w, R)
    return (v[1] - R * i[1] + w * flux[2], v[2] - R * i[2] - w * flux[1],
        carries_zero(b.connection) ? v[3] - R * i[3] : 0.0)
end
field_rate(b::WithField, i, voltage) = voltage - b.field_resistance * i[4]

"Heat in the windings, for a resistance R of the stator."
function copper_loss(b::AnySynchronous, i, R)
    R * (1.5 * (i[1]^2 + i[2]^2) + 3i[3]^2) + field_loss(b, i)
end
field_loss(::AnySynchronous, i) = 0.0
field_loss(b::WithField, i) = b.field_resistance * i[4]^2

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
        pole_pairs(4), CONNECTION, LOSS_SETTINGS...]
end
function settings(::Type{<:SynchronousReluctanceMachine})
    [resistance(0.5), inductance("inductance_d", "d", 0.1),
        inductance("inductance_q", "q", 0.02), zero_inductance(5e-3), pole_pairs(2), CONNECTION,
        LOSS_SETTINGS...]
end
function settings(::Type{<:HybridExcitationMachine})
    [resistance(0.05), inductance("inductance_d", "d", 0.6e-3),
        inductance("inductance_q", "q", 0.8e-3), zero_inductance(0.2e-3),
        Setting("magnet_flux", :number, 0.06; unit = "V*s", NONNEGATIVE...,
            help = "Flux linkage of one phase with the magnets, largest value"),
        Setting("mutual_inductance", :number, 5e-3; unit = "H", NONNEGATIVE...,
            help = "Flux linkage of one phase per ampere in the field winding, largest value"),
        Setting("field_resistance", :number, 5.0; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of the field winding"),
        Setting("field_inductance", :number, 0.2; unit = "H", POSITIVE...,
            help = "Inductance of the field winding"),
        pole_pairs(4), CONNECTION, LOSS_SETTINGS...]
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
        help = "A synchronous machine with magnets in the rotor and sinusoidal flux. Different inductances in d and q describe buried magnets. Iron loss and a temperature of the copper are options. Saturation is left out; the machine from tables has it.",
        source = "$KRAUSE, chapter on permanent-magnet AC machines. $IRON_SOURCE", symbol = "pmsm")
end
function about(::Type{<:SynchronousReluctanceMachine})
    About("Synchronous reluctance machine"; group = "Machines",
        help = "A synchronous machine without magnets or a winding in the rotor. Its torque comes from the difference between the inductances in d and q. Iron loss and a temperature of the copper are options. Saturation, which matters in real ones, is left out; the machine from tables has it.",
        source = "$KRAUSE, chapter on synchronous machines, without the windings of the rotor. $IRON_SOURCE",
        symbol = "reluctance")
end
function about(::Type{<:HybridExcitationMachine})
    About("Machine with magnets and field winding"; group = "Machines",
        help = "A synchronous machine whose field winding strengthens or weakens the flux of its magnets. All quantities of the field winding are its own, not referred to the stator. Iron loss and a temperature of the copper are options, saturation is left out.",
        source = "$KRAUSE, chapter on synchronous machines, with a field winding and a constant flux of the magnets added in d. $IRON_SOURCE",
        symbol = "hybrid_excitation")
end

has_field_winding(b) = b isa WithField
function inports(b::AnySynchronous)
    ports = [TERMINAL_VOLTAGE, SHAFT_ANGLE, SHAFT_SPEED]
    has_field_winding(b) && push!(ports, FIELD_VOLTAGE)
    b.temperature_input && push!(ports, TEMPERATURE)
    return ports
end
function outports(b::AnySynchronous)
    ports = [TERMINAL_CURRENT, ROTOR_TORQUE]
    has_field_winding(b) && push!(ports,
        Port("field_current"; unit = "A", help = "Current into the field winding"))
    b.temperature_input && append!(ports, LOSS_OUTPUTS)
    return ports
end
# The currents turn with the rotor, and those of the iron grow with the speed.
function feedthrough(b::AnySynchronous)
    reads = [false, true, has_iron(b)]
    has_field_winding(b) && push!(reads, false)
    b.temperature_input && push!(reads, true)
    return reads
end

initial_continuous(b::Synchronous) = [magnet_flux(b), 0.0, 0.0]
initial_continuous(b::HybridExcitationMachine) = [b.magnet_flux, 0.0, 0.0, 0.0]
function initial_continuous(b::PermanentMagnetTableMachine)
    t = b.table
    k, j = findfirst(==(0), t.d), findfirst(==(0), t.q)
    return [t.flux_d[k, j, 1], t.flux_q[k, j, 1], 0.0]
end
function initial_continuous(b::SynchronousTableMachine)
    _, g, _ = coenergy(b.table, (0.0, 0.0, b.initial_field_current))
    return [g[1], g[2], 0.0, 1.5g[3]]
end
"At the start no current flows, at whatever angle the rotor stands."
function start!(x, z, b::PermanentMagnetTableMachine, u, t)
    m = coenergy(b.table, 0.0, 0.0, b.pole_pairs * u[2][])
    x[1], x[2] = m.d, m.q
    return nothing
end

function terminal_currents(b::AnySynchronous, i, angle)
    alpha, beta = unpark(i[1], i[2], b.pole_pairs * angle)
    return terminal_currents(b.connection, alpha, beta, i[3])
end
function outputs!(y, b::AnySynchronous, x, z, u, t)
    i, torque, _ = magnetics(b, x, b.pole_pairs * u[2][])
    w = has_iron(b) ? b.pole_pairs * u[3][] : 0.0
    whole = with_iron(b, x, i, w)
    y[1] .= terminal_currents(b, whole, u[2][])
    y[2][] = torque
    has_field_winding(b) && (y[3][] = i[4])
    if b.temperature_input
        d, q = iron_currents(b, x, w)
        y[end - 1][] = copper_loss(b, whole, b.resistance * warmth(b, u))
        y[end][] = 1.5w * (x[1] * q - x[2] * d)
    end
    return nothing
end
function derivatives!(dx, b::AnySynchronous, x, z, u, t)
    i, _, _ = magnetics(b, x, b.pole_pairs * u[2][])
    w = b.pole_pairs * u[3][]
    alpha, beta, zero = winding_voltages(b.connection, u[1])
    d, q = park(alpha, beta, b.pole_pairs * u[2][])
    dx[1], dx[2], dx[3] = flux_rates(
        b, x, with_iron(b, x, i, w), (d, q, zero), w, b.resistance * warmth(b, u))
    has_field_winding(b) && (dx[4] = field_rate(b, i, u[4][]))
    return nothing
end
function balance(b::AnySynchronous, x, z, u, t)
    i, torque, stored = magnetics(b, x, b.pole_pairs * u[2][])
    w, R = b.pole_pairs * u[3][], b.resistance * warmth(b, u)
    whole = with_iron(b, x, i, w)
    supplied = terminal_power(u[1], terminal_currents(b, whole, u[2][])) - torque * u[3][]
    has_field_winding(b) && (supplied += u[4][] * i[4])
    # the whole voltage behind the resistance drives the current of the iron
    alpha, beta, _ = winding_voltages(b.connection, u[1])
    d, q = park(alpha, beta, b.pole_pairs * u[2][])
    iron = iron_currents(b, x, w)
    lost = copper_loss(b, whole, R) +
           1.5 * ((d - R * whole[1]) * iron[1] + (q - R * whole[2]) * iron[2])
    # a torque from a table of its own may take or give what does not fit to the flux
    b isa PermanentMagnetTableMachine && !isempty(b.ripple) &&
        (lost -= own_torque(b, i[1], i[2], b.pole_pairs * u[2][]) * u[3][])
    return (; supplied, lost, stored)
end
