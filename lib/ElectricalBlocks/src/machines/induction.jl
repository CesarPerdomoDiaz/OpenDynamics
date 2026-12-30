# The induction machine, with a cage or with a wound rotor.
#
# Its rotor is round, so any pair of axes will do. These stand still, with alpha on phase a of
# the stator: then a cage needs the speed but not the angle. The states are the flux linkages of
# the stator, alpha, beta and zero, and of the rotor, alpha and beta, all referred to the stator.
#
# The main flux has the direction of the magnetising current, the sum of the currents of stator
# and rotor. Its size follows from that current by a constant or by a curve.

"""
A machine whose rotor currents are induced by the slip between the turning field and the rotor.
The rotor has a cage or, with slip rings, a winding whose terminals are ports.
"""
struct InductionMachine <: SignalBlock
    rotor::String
    resistance::Float64
    rotor_resistance::Float64
    leakage_inductance::Float64
    rotor_leakage_inductance::Float64
    magnetising_inductance::Float64
    saturation_current::Vector{Float64}
    saturation_flux::Vector{Float64}
    turns_ratio::Float64
    pole_pairs::Int
    connection::String
end
function settings(::Type{<:InductionMachine})
    [
        Setting("rotor", :choice, "cage"; options = ["cage", "wound"],
            help = "A cage, or a winding with slip rings and ports of its own"),
        resistance(1.0),
        Setting("rotor_resistance", :number, 0.8; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of one phase of the rotor, referred to the stator"),
        Setting("leakage_inductance", :number, 5e-3; unit = "H", POSITIVE...,
            help = "Leakage inductance of one phase of the stator"),
        Setting("rotor_leakage_inductance", :number, 5e-3; unit = "H", POSITIVE...,
            help = "Leakage inductance of one phase of the rotor, referred to the stator"),
        Setting("magnetising_inductance", :number, 0.15; unit = "H", POSITIVE...,
            help = "Main flux linkage per magnetising current, without saturation"),
        Setting("saturation_current", :numbers, Float64[]; unit = "A", POSITIVE...,
            help = "Magnetising currents of the saturation curve, peak values of one phase, rising. An empty list means no saturation"),
        Setting("saturation_flux", :numbers, Float64[]; unit = "V*s", POSITIVE...,
            help = "Main flux linkages that belong to them, peak values of one phase, rising. The curve replaces the magnetising inductance. It begins at zero and goes on straight after its last point"),
        Setting("turns_ratio", :number, 1.0; POSITIVE...,
            help = "Effective turns of the stator per turn of a wound rotor"),
        pole_pairs(2), CONNECTION]
end
function make(T::Type{<:InductionMachine}, given...)
    b = T(given...)
    length(b.saturation_current) == length(b.saturation_flux) ||
        refuse(T,
            "the saturation curve has $(length(b.saturation_current)) currents, but $(length(b.saturation_flux)) flux linkages.")
    allunique(b.saturation_current) && issorted(b.saturation_current) &&
    allunique(b.saturation_flux) && issorted(b.saturation_flux) ||
        refuse(T, "the values of the saturation curve have to rise from point to point.")
    return b
end
function about(::Type{<:InductionMachine})
    About("Induction machine"; group = "Machines",
        help = "An asynchronous machine with a cage or a wound rotor. Its main flux can saturate. Iron loss and the crowding of the current in deep rotor bars are left out.",
        source = "$KRAUSE, chapter on symmetrical induction machines. Saturation: the main flux keeps the direction of the magnetising current and follows its no-load curve",
        symbol = "induction")
end

# ---------------------------------------------------------------- physics

"""
Current, flux linkage and stored energy (per 3/2) at the main flux for which the current plus
`slope` times the flux linkage is `total`. The curve is made of straight pieces, so this needs
no search by trial.
"""
function magnetising_point(b::InductionMachine, slope, total)
    n = length(b.saturation_current)
    if n == 0
        flux = total / (slope + 1 / b.magnetising_inductance)
        current = flux / b.magnetising_inductance
        return (current, flux, current * flux / 2)
    end
    i0 = f0 = energy = 0.0
    for k in 1:n
        i1, f1 = b.saturation_current[k], b.saturation_flux[k]
        if k == n || i1 + slope * f1 >= total
            part = (total - i0 - slope * f0) / (i1 - i0 + slope * (f1 - f0))
            current, flux = i0 + part * (i1 - i0), f0 + part * (f1 - f0)
            return (current, flux, energy + (i0 + current) / 2 * (flux - f0))
        end
        energy += (i0 + i1) / 2 * (f1 - f0)
        i0, f0 = i1, f1
    end
    return (0.0, 0.0, 0.0)
end

"Main flux by `total` where both are zero. Implicit solvers need this slope at the start."
function ratio_at_rest(b::InductionMachine, slope)
    L = isempty(b.saturation_current) ? b.magnetising_inductance :
        b.saturation_flux[1] / b.saturation_current[1]
    return L / (1 + slope * L)
end

"""
Currents that belong to the flux linkages: `(alpha, beta, zero)` of the stator, `(alpha, beta)`
of the rotor, and the energy in the main field.
"""
function currents(b::InductionMachine, flux)
    # Flux linkage = leakage inductance * current + main flux. The two currents add up to the
    # magnetising current, which has the direction of the main flux.
    s, r = 1 / b.leakage_inductance, 1 / b.rotor_leakage_inductance
    alpha, beta = s * flux[1] + r * flux[4], s * flux[2] + r * flux[5]
    total = hypot(alpha, beta)
    _, main, energy = magnetising_point(b, s + r, total)
    part = total > 0 ? main / total : ratio_at_rest(b, s + r)
    main_alpha, main_beta = part * alpha, part * beta
    return ((s * (flux[1] - main_alpha), s * (flux[2] - main_beta), s * flux[3]),
        (r * (flux[4] - main_alpha), r * (flux[5] - main_beta)), 1.5energy)
end
function airgap_torque(b::InductionMachine, flux, stator)
    1.5b.pole_pairs * (flux[1] * stator[2] - flux[2] * stator[1])
end
"Rates of the flux linkages, for the voltages of the windings, all in axes that stand still."
function flux_rates(b::InductionMachine, flux, stator, rotor, v, v_rotor, speed)
    w = b.pole_pairs * speed
    return (v[1] - b.resistance * stator[1], v[2] - b.resistance * stator[2],
        carries_zero(b.connection) ? v[3] - b.resistance * stator[3] : 0.0,
        v_rotor[1] - b.rotor_resistance * rotor[1] - w * flux[5],
        v_rotor[2] - b.rotor_resistance * rotor[2] + w * flux[4])
end
function copper_loss(b::InductionMachine, stator, rotor)
    b.resistance * (1.5 * (stator[1]^2 + stator[2]^2) + 3stator[3]^2) +
    1.5b.rotor_resistance * (rotor[1]^2 + rotor[2]^2)
end
function leakage_energy(b::InductionMachine, stator, rotor)
    b.leakage_inductance * (0.75 * (stator[1]^2 + stator[2]^2) + 1.5stator[3]^2) +
    0.75b.rotor_leakage_inductance * (rotor[1]^2 + rotor[2]^2)
end

# A wound rotor seen from outside: its own phases a, b, c turn with it, and phase a lies on
# phase a of the stator at the angle zero. It is a star without neutral.
function rotor_voltages(b::InductionMachine, v, angle)
    alpha, beta, _ = clarke(v[1], v[2], v[3])
    return unpark(b.turns_ratio * alpha, b.turns_ratio * beta, b.pole_pairs * angle)
end
function rotor_terminal_currents(b::InductionMachine, rotor, angle)
    alpha, beta = park(rotor[1], rotor[2], b.pole_pairs * angle)
    return unclarke(b.turns_ratio * alpha, b.turns_ratio * beta)
end

# ---------------------------------------------------------------- the block

wound(b::InductionMachine) = b.rotor == "wound"
function inports(b::InductionMachine)
    ports = [TERMINAL_VOLTAGE, SHAFT_ANGLE, SHAFT_SPEED]
    wound(b) && push!(ports,
        Port("rotor_voltage"; size = (3,), unit = "V",
            help = "Voltages of the slip rings a, b, c against a common point. Zero if they are joined"))
    return ports
end
function outports(b::InductionMachine)
    ports = [TERMINAL_CURRENT, ROTOR_TORQUE,
        Port("stator_flux"; size = (2,), unit = "V*s",
            help = "Flux linkage of the stator, alpha and beta, with alpha on phase a"),
        Port("rotor_flux"; size = (2,), unit = "V*s",
            help = "Flux linkage of the rotor in the same axes, referred to the stator")]
    wound(b) && push!(ports,
        Port("rotor_current"; size = (3,), unit = "A",
            help = "Currents into the slip rings a, b, c"))
    return ports
end
# the angle counts only for the terminals of a wound rotor
feedthrough(b::InductionMachine) = wound(b) ? [false, true, false, false] : fill(false, 3)
initial_continuous(::InductionMachine) = zeros(5)

function outputs!(y, b::InductionMachine, x, z, u, t)
    stator, rotor, _ = currents(b, x)
    y[1] .= terminal_currents(b.connection, stator...)
    y[2][] = airgap_torque(b, x, stator)
    y[3] .= (x[1], x[2])
    y[4] .= (x[4], x[5])
    wound(b) && (y[5] .= rotor_terminal_currents(b, rotor, u[2][]))
    return nothing
end
function derivatives!(dx, b::InductionMachine, x, z, u, t)
    stator, rotor, _ = currents(b, x)
    v = winding_voltages(b.connection, u[1])
    v_rotor = wound(b) ? rotor_voltages(b, u[4], u[2][]) : (0.0, 0.0)
    dx .= flux_rates(b, x, stator, rotor, v, v_rotor, u[3][])
    return nothing
end
function balance(b::InductionMachine, x, z, u, t)
    stator, rotor, main = currents(b, x)
    supplied = terminal_power(u[1], terminal_currents(b.connection, stator...)) -
               airgap_torque(b, x, stator) * u[3][]
    wound(b) && (supplied += terminal_power(
        u[4], rotor_terminal_currents(b, rotor, u[2][])))
    return (; supplied, lost = copper_loss(b, stator, rotor),
        stored = leakage_energy(b, stator, rotor) + main)
end
