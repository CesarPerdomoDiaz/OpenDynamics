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
    saturation_shape::String
    iron_resistance::Float64
    iron_frequency::Float64
    hysteresis_share::Float64
    temperature_input::Bool
    temperature_coefficient::Float64
    reference_temperature::Float64
end
const AnyInduction = Union{InductionMachine, InductionTableMachine}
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
        pole_pairs(2), CONNECTION,
        Setting("saturation_shape", :choice, "straight"; options = ["straight", "smooth"],
            help = "How the points of the saturation curve are joined: by straight lines, or by a curve without corners"),
        LOSS_SETTINGS...]
end
function make(T::Type{<:InductionMachine}, given...)
    b = T(given...)
    check_curve(T, b)
    return b
end
function about(::Type{<:InductionMachine})
    About("Induction machine"; group = "Machines",
        help = "An asynchronous machine with a cage or a wound rotor. Its main flux can saturate, along a curve that was measured or calculated. Iron loss, placed beside the flux linkage of the rotor, and a temperature of the stator winding are options. The crowding of the current in deep rotor bars is left out.",
        source = "$KRAUSE, chapter on symmetrical induction machines. Saturation: the main flux keeps the direction of the magnetising current and follows its no-load curve. $IRON_SOURCE",
        symbol = "induction")
end

# ---------------------------------------------------------------- physics

"""
Current, flux linkage and stored energy (per 3/2) at the main flux for which the current plus
`slope` times the flux linkage is `total`. With straight pieces this needs no search. For the
smooth curve there is one solution, between zero and `total`, and Newton's steps find it.
"""
function magnetising_point(b::InductionMachine, slope, total)
    n = length(b.saturation_current)
    if n == 0
        flux = total / (slope + 1 / b.magnetising_inductance)
        current = flux / b.magnetising_inductance
        return (current, flux, current * flux / 2)
    end
    if b.saturation_shape == "smooth"
        found = rising_zero(total, 0.0, total) do i
            value, rise, _ = along_curve(b.saturation_current, b.saturation_flux, i)
            return i + slope * value - total, 1 + slope * rise
        end
        main, _, area = along_curve(b.saturation_current, b.saturation_flux, found)
        return (found, main, found * main - area)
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
        b.saturation_shape == "smooth" ?
        along_curve(b.saturation_current, b.saturation_flux, 0.0)[2] :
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
"""
The rotor with its iron: the rates of its flux linkages, the currents into its winding, and the heat
in the iron. A resistance beside the rotor flux linkage takes its share of the current. It feels the
frequency of the field as the stator sees it, so slip does not count.
"""
function rotor_circuit(b::AnyInduction, flux, rotor, v_rotor, speed)
    w, R = b.pole_pairs * speed, b.rotor_resistance
    alpha = v_rotor[1] - R * rotor[1] - w * flux[5]
    beta = v_rotor[2] - R * rotor[2] + w * flux[4]
    has_iron(b) || return (alpha, beta), rotor, 0.0
    # How fast the flux would turn without iron. The second part of the divisor counts only far
    # above all frequencies of the machine, or without flux.
    w0 = 2pi * b.iron_frequency
    size_ = (alpha^2 + beta^2) / (1e4w0)^2 + 1e-30
    free = abs(flux[4] * beta - flux[5] * alpha) / (flux[4]^2 + flux[5]^2 + size_)
    # The iron slows it by 1 + R g, where g itself depends on the speed of the flux.
    part, share = R / b.iron_resistance, b.hysteresis_share
    turning = max((free - part * share * w0) / (1 + part * (1 - share)), 0.0)
    g = iron_conductance(b, turning)
    alpha, beta = alpha / (1 + R * g), beta / (1 + R * g)
    return (alpha, beta), (rotor[1] + g * alpha, rotor[2] + g * beta),
    1.5g * (alpha^2 + beta^2)
end
"Torque on the rotor, from the flux linkages of the rotor and the currents into its winding."
function airgap_torque(b::AnyInduction, flux, rotor)
    1.5b.pole_pairs * (flux[5] * rotor[1] - flux[4] * rotor[2])
end
"Rates of the flux linkages alpha, beta and zero of the stator, with a resistance R."
function stator_rates(b::AnyInduction, stator, v, R)
    return (v[1] - R * stator[1], v[2] - R * stator[2],
        carries_zero(b.connection) ? v[3] - R * stator[3] : 0.0)
end
function copper_loss(b::AnyInduction, stator, rotor, R)
    R * (1.5 * (stator[1]^2 + stator[2]^2) + 3stator[3]^2) +
    1.5b.rotor_resistance * (rotor[1]^2 + rotor[2]^2)
end
function leakage_energy(b::InductionMachine, stator, rotor)
    b.leakage_inductance * (0.75 * (stator[1]^2 + stator[2]^2) + 1.5stator[3]^2) +
    0.75b.rotor_leakage_inductance * (rotor[1]^2 + rotor[2]^2)
end

# A wound rotor seen from outside: its own phases a, b, c turn with it, and phase a lies on
# phase a of the stator at the angle zero. It is a star without neutral.
function rotor_voltages(b::AnyInduction, v, angle)
    alpha, beta, _ = clarke(v[1], v[2], v[3])
    return unpark(b.turns_ratio * alpha, b.turns_ratio * beta, b.pole_pairs * angle)
end
function rotor_terminal_currents(b::AnyInduction, rotor, angle)
    alpha, beta = park(rotor[1], rotor[2], b.pole_pairs * angle)
    return unclarke(b.turns_ratio * alpha, b.turns_ratio * beta)
end

# ---------------------------------------------------------------- the block

wound(b::AnyInduction) = b.rotor == "wound"
function inports(b::AnyInduction)
    ports = [TERMINAL_VOLTAGE, SHAFT_ANGLE, SHAFT_SPEED]
    wound(b) && push!(ports,
        Port("rotor_voltage"; size = (3,), unit = "V",
            help = "Voltages of the slip rings a, b, c against a common point. Zero if they are joined"))
    b.temperature_input && push!(ports, TEMPERATURE)
    return ports
end
function outports(b::AnyInduction)
    ports = [TERMINAL_CURRENT, ROTOR_TORQUE,
        Port("stator_flux"; size = (2,), unit = "V*s",
            help = "Flux linkage of the stator, alpha and beta, with alpha on phase a"),
        Port("rotor_flux"; size = (2,), unit = "V*s",
            help = "Flux linkage of the rotor in the same axes, referred to the stator")]
    wound(b) && push!(ports,
        Port("rotor_current"; size = (3,), unit = "A",
            help = "Currents into the slip rings a, b, c"))
    b.temperature_input && append!(ports, LOSS_OUTPUTS)
    return ports
end
# The angle counts only for the terminals of a wound rotor. The current of the iron follows the
# voltage at the flux linkage of the rotor at once, and with it the speed.
function feedthrough(b::AnyInduction)
    reads = [false, wound(b), has_iron(b)]
    wound(b) && push!(reads, has_iron(b))
    b.temperature_input && push!(reads, true)
    return reads
end
initial_continuous(::AnyInduction) = zeros(5)

"The rotor at the present inputs: see `rotor_circuit`."
function rotor_now(b::AnyInduction, x, rotor, u)
    v = wound(b) ? rotor_voltages(b, u[4], u[2][]) : (0.0, 0.0)
    return rotor_circuit(b, x, rotor, v, u[3][])
end
function outputs!(y, b::AnyInduction, x, z, u, t)
    stator, rotor, _ = currents(b, x)
    iron = 0.0
    has_iron(b) && ((_, rotor, iron) = rotor_now(b, x, rotor, u))
    y[1] .= terminal_currents(b.connection, stator...)
    y[2][] = airgap_torque(b, x, rotor)
    y[3] .= (x[1], x[2])
    y[4] .= (x[4], x[5])
    wound(b) && (y[5] .= rotor_terminal_currents(b, rotor, u[2][]))
    if b.temperature_input
        y[end - 1][] = copper_loss(b, stator, rotor, b.resistance * warmth(b, u))
        y[end][] = iron
    end
    return nothing
end
function derivatives!(dx, b::AnyInduction, x, z, u, t)
    stator, rotor, _ = currents(b, x)
    v = winding_voltages(b.connection, u[1])
    dx[1], dx[2], dx[3] = stator_rates(b, stator, v, b.resistance * warmth(b, u))
    (dx[4], dx[5]), _, _ = rotor_now(b, x, rotor, u)
    return nothing
end
function balance(b::AnyInduction, x, z, u, t)
    stator, linked, main = currents(b, x)
    _, rotor, iron = rotor_now(b, x, linked, u)
    supplied = terminal_power(u[1], terminal_currents(b.connection, stator...)) -
               airgap_torque(b, x, rotor) * u[3][]
    wound(b) && (supplied += terminal_power(
        u[4], rotor_terminal_currents(b, rotor, u[2][])))
    return (; supplied,
        lost = copper_loss(b, stator, rotor, b.resistance * warmth(b, u)) + iron,
        stored = leakage_energy(b, stator, linked) + main)
end
