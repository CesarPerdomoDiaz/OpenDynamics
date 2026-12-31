# The synchronous machine with a field winding, with one or two stars in the stator.
#
# All windings are seen in axes that turn with the rotor, with d along the field winding. The
# phases of a second star lie ahead of the first by a fixed angle, so its axes are found with an
# angle that is smaller by as much. The states are flux linkages: d, q and zero of each star, the
# field winding in its own quantities, and the damper windings in d and q, referred to the stator.
#
# All windings share one main flux. It follows from one function, the coenergy, of one current:
# sqrt(d^2 + m q^2), where d and q are the sums of all currents in both axes and m is the ratio of
# the inductances in q and d. So saturation in one axis weakens the other one too, and energy and
# torque always fit together.

"""
A synchronous machine with a field winding and, if wanted, damper windings in the rotor. The stator
has one winding with three phases, or two of them beside each other.
"""
struct SynchronousMachine <: SignalBlock
    stars::Int
    star_shift::Float64
    resistance::Float64
    leakage_inductance::Float64
    mutual_leakage_inductance::Float64
    zero_inductance::Float64
    magnetising_inductance_d::Float64
    magnetising_inductance_q::Float64
    saturation_current::Vector{Float64}
    saturation_flux::Vector{Float64}
    field_ratio::Float64
    field_resistance::Float64
    field_leakage_inductance::Float64
    initial_field_current::Float64
    dampers::Bool
    damper_resistance_d::Float64
    damper_leakage_inductance_d::Float64
    damper_resistance_q::Float64
    damper_leakage_inductance_q::Float64
    pole_pairs::Int
    connection::String
    iron_resistance::Float64
    iron_frequency::Float64
    hysteresis_share::Float64
    temperature_input::Bool
    temperature_coefficient::Float64
    reference_temperature::Float64
end
function settings(::Type{<:SynchronousMachine})
    henry(name, default, help) = Setting(
        name, :number, default; unit = "H", POSITIVE..., help)
    ohm(name, default, help) = Setting(
        name, :number, default; unit = "Ω", NONNEGATIVE..., help)
    [
        Setting("stars", :whole, 1; smallest = 1.0, largest = 2.0,
            help = "Number of windings with three phases in the stator: 1, or 2 for six phases"),
        Setting("star_shift", :number, pi / 6; unit = "rad",
            help = "Electrical angle by which the second winding lies ahead of the first"),
        resistance(0.3),
        henry("leakage_inductance", 3e-3, "Leakage inductance of one phase of the stator"),
        Setting("mutual_leakage_inductance", :number, 0.0; unit = "H", NONNEGATIVE...,
            help = "Leakage flux linkage d or q of one star per ampere d or q in either star, on top of the leakage inductance. It counts with two stars"),
        zero_inductance(2e-3),
        henry("magnetising_inductance_d", 0.08,
            "Main flux linkage per magnetising current in d, without saturation"),
        henry("magnetising_inductance_q", 0.04,
            "Main flux linkage per magnetising current in q, without saturation"),
        Setting("saturation_current", :numbers, Float64[]; unit = "A", POSITIVE...,
            help = "Magnetising currents in d of the saturation curve, peak values of one phase, rising. An empty list means no saturation"),
        Setting("saturation_flux", :numbers, Float64[]; unit = "V*s", POSITIVE...,
            help = "Main flux linkages that belong to them, peak values of one phase, rising. A curve without corners joins the points. It replaces the inductance in d, and that in q keeps its ratio to it"),
        Setting("field_ratio", :number, 5.0; POSITIVE...,
            help = "Current in d, as a peak value of the stator, that magnetises as much as one ampere in the field winding"),
        ohm("field_resistance", 2.0, "Resistance of the field winding"),
        henry("field_leakage_inductance", 0.4, "Leakage inductance of the field winding"),
        Setting("initial_field_current", :number, 0.0; unit = "A",
            help = "Current in the field winding at the start, with all other currents zero"),
        Setting("dampers", :flag, true; help = "Damper windings in the rotor"),
        ohm("damper_resistance_d", 1.0, "Resistance of the damper winding d, referred to the stator"),
        henry("damper_leakage_inductance_d", 4e-3,
            "Leakage inductance of the damper winding d, referred to the stator"),
        ohm("damper_resistance_q", 1.0, "Resistance of the damper winding q, referred to the stator"),
        henry("damper_leakage_inductance_q", 4e-3,
            "Leakage inductance of the damper winding q, referred to the stator"),
        pole_pairs(2), CONNECTION, LOSS_SETTINGS...]
end
function make(T::Type{<:SynchronousMachine}, given...)
    b = T(given...)
    check_curve(T, b)
    return b
end
function about(::Type{<:SynchronousMachine})
    About("Synchronous machine"; group = "Machines",
        help = "A synchronous machine with a field winding, for generators and large drives. It has one stator winding with three phases, or two of them for six phases. Damper windings, saturation of the main flux, iron loss and a temperature of the stator winding are options. The quantities of the field winding are its own, not referred to the stator.",
        source = "$KRAUSE, chapter on synchronous machines. Two stars: N. Amiri, S. Ebrahimi, J. Jatskevich, H. W. Dommel, Voltage-Behind-Reactance Model of Six-Phase Synchronous Machine Considering Stator Mutual Leakage Inductance, IPST 2015. Saturation from one coenergy function of both axes is derived here. $IRON_SOURCE",
        symbol = "synchronous")
end

# ---------------------------------------------------------------- physics

"""
Main inductance in d at the present saturation, and the energy of the main flux per 3/2. The
magnetising current of an axis is what its flux linkages would drive through all leakage
inductances, `d` or `q`, less `leak` times the main flux linkage of that axis.
"""
function main_field(b::SynchronousMachine, d, q, leak_d, leak_q)
    m = b.magnetising_inductance_q / b.magnetising_inductance_d
    if isempty(b.saturation_current)
        L = b.magnetising_inductance_d
        return L + zero(d),
        L / 2 * ((d / (1 + leak_d * L))^2 + m * (q / (1 + leak_q * m * L))^2)
    end
    currents, fluxes = b.saturation_current, b.saturation_flux
    highest = hypot(d, sqrt(m) * q)
    # without any flux the curve counts by its first slope
    highest == 0 &&
        return along_curve(currents, fluxes, 0.0)[2] + zero(highest), zero(highest)
    # The size of the magnetising current is where the sum of both squares below is one. With more
    # current the sum becomes smaller, so there is one solution, between zero and `highest`.
    size_ = rising_zero(highest, 0.0, highest) do x
        value, rise, _ = along_curve(currents, fluxes, x)
        below_d, below_q = x + leak_d * value, x + leak_q * m * value
        part_d, part_q = (d / below_d)^2, m * (q / below_q)^2
        both = part_d + part_q
        slope = (part_d * (1 + leak_d * rise) / below_d +
                 part_q * (1 + leak_q * m * rise) / below_q) / (both * sqrt(both))
        return 1 / sqrt(both) - 1, slope
    end
    flux, _, area = along_curve(currents, fluxes, size_)
    return flux / size_, flux * size_ - area
end

"The field winding seen from the stator: this times its flux linkage, and its leakage inductance."
function field_referred(b::SynchronousMachine)
    return 1 / 1.5b.field_ratio, b.field_leakage_inductance / 1.5b.field_ratio^2
end

"""
Currents d, q and zero of both stars, those of the field winding (its own) and of the damper
windings, the torque on the rotor and the stored energy, without iron loss.
"""
function magnetics(b::SynchronousMachine, x)
    n, S, none = 3b.stars, b.stars, zero(x[1])
    at(star, k) = star <= S ? x[3star - 3 + k] : none
    refer, Lf = field_referred(b)
    field = refer * x[n + 1]
    damper_d, damper_q = b.dampers ? (x[n + 2], x[n + 3]) : (none, none)
    kd = b.dampers ? 1 / b.damper_leakage_inductance_d : 0.0
    kq = b.dampers ? 1 / b.damper_leakage_inductance_q : 0.0
    Ll, mutual = b.leakage_inductance, S == 2 ? b.mutual_leakage_inductance : 0.0
    all_ = Ll + S * mutual                        # leakage for the sum of both stars
    sum_d, sum_q = at(1, 1) + at(2, 1), at(1, 2) + at(2, 2)
    drive_d, drive_q = sum_d / all_ + field / Lf + damper_d * kd,
    sum_q / all_ + damper_q * kq
    leak_d, leak_q = S / all_ + 1 / Lf + kd, S / all_ + kq
    L, main = main_field(b, drive_d, drive_q, leak_d, leak_q)
    Lq = L * b.magnetising_inductance_q / b.magnetising_inductance_d
    main_d, main_q = L * drive_d / (1 + leak_d * L), Lq * drive_q / (1 + leak_q * Lq)
    total_d, total_q = (sum_d - S * main_d) / all_, (sum_q - S * main_q) / all_
    function star(k)
        k <= S || return none, none, none
        return (at(k, 1) - main_d - mutual * total_d) / Ll,
        (at(k, 2) - main_q - mutual * total_q) / Ll, at(k, 3) / b.zero_inductance
    end
    first_, second = star(1), star(2)
    from_field = (field - main_d) / Lf
    in_dampers = (kd * (damper_d - main_d), kq * (damper_q - main_q))
    # the leakage fluxes take no part in the torque
    torque = 1.5b.pole_pairs * (main_d * total_q - main_q * total_d)
    squares(i) = Ll * (i[1]^2 + i[2]^2) + 2b.zero_inductance * i[3]^2
    stored = 1.5main +
             0.75 * (squares(first_) + squares(second) +
              mutual * (total_d^2 + total_q^2) + Lf * from_field^2 +
              b.damper_leakage_inductance_d * in_dampers[1]^2 +
              b.damper_leakage_inductance_q * in_dampers[2]^2)
    return (; stars = (first_, second), field = from_field / b.field_ratio,
        dampers = in_dampers, torque, stored)
end
"Currents d and q in the iron resistance, of which each star has its share."
function iron_currents(b::SynchronousMachine, x, star, w)
    d, q = iron_currents(b, (x[3star - 2], x[3star - 1]), w)
    return d / b.stars, q / b.stars
end
"Heat in all windings, for a resistance R of the stator and what the iron takes at the speed w."
function copper_loss(b::SynchronousMachine, x, i, R, w)
    heat = b.field_resistance * i.field^2 +
           1.5 *
           (b.damper_resistance_d * i.dampers[1]^2 + b.damper_resistance_q * i.dampers[2]^2)
    for k in 1:(b.stars)
        d, q = iron_currents(b, x, k, w)
        heat += R *
                (1.5 * ((i.stars[k][1] + d)^2 + (i.stars[k][2] + q)^2) + 3i.stars[k][3]^2)
    end
    return heat
end

# ---------------------------------------------------------------- the block

function inports(b::SynchronousMachine)
    ports = [
        b.stars == 1 ? TERMINAL_VOLTAGE :
        Port("voltage"; size = (6,), unit = "V",
            help = "Voltages of the terminals a, b, c of the first star and then of the second against a common point"),
        SHAFT_ANGLE, SHAFT_SPEED, FIELD_VOLTAGE]
    b.temperature_input && push!(ports, TEMPERATURE)
    return ports
end
function outports(b::SynchronousMachine)
    ports = [
        b.stars == 1 ? TERMINAL_CURRENT :
        Port("current"; size = (6,), unit = "A",
            help = "Currents into the terminals a, b, c of the first star and then of the second"),
        ROTOR_TORQUE, Port("field_current"; unit = "A", help = "Current into the field winding")]
    b.temperature_input && append!(ports, LOSS_OUTPUTS)
    return ports
end
function feedthrough(b::SynchronousMachine)
    reads = [false, true, has_iron(b), false]
    b.temperature_input && push!(reads, true)
    return reads
end
function initial_continuous(b::SynchronousMachine)
    current = b.field_ratio * b.initial_field_current
    main = isempty(b.saturation_current) ? b.magnetising_inductance_d * current :
           copysign(along_curve(b.saturation_current, b.saturation_flux, abs(current))[1], current)
    refer, leakage = field_referred(b)
    star = [main, 0.0, 0.0]
    return [repeat(star, b.stars); (main + leakage * current) / refer;
            b.dampers ? [main, 0.0] : Float64[]]
end

"The electrical angle of the rotor as a star sees it."
function star_angle(b::SynchronousMachine, star, angle)
    b.pole_pairs * angle - (star - 1) * b.star_shift
end
"Voltages d, q and zero of the windings of a star."
function star_voltages(b::SynchronousMachine, v, star, angle)
    n = 3star - 3
    alpha, beta, zero_ = winding_voltages(b.connection, (v[n + 1], v[n + 2], v[n + 3]))
    return (park(alpha, beta, star_angle(b, star, angle))..., zero_)
end
"Currents into the terminals of a star, with those of the iron."
function star_currents(b::SynchronousMachine, x, i, star, angle, w)
    d, q = iron_currents(b, x, star, w)
    alpha, beta = unpark(i.stars[star][1] + d, i.stars[star][2] + q, star_angle(b, star, angle))
    return terminal_currents(b.connection, alpha, beta, i.stars[star][3])
end
function outputs!(y, b::SynchronousMachine, x, z, u, t)
    i = magnetics(b, x)
    w = has_iron(b) ? b.pole_pairs * u[3][] : 0.0
    for k in 1:(b.stars)
        y[1][3k - 2], y[1][3k - 1], y[1][3k] = star_currents(b, x, i, k, u[2][], w)
    end
    y[2][], y[3][] = i.torque, i.field
    if b.temperature_input
        y[4][] = copper_loss(b, x, i, b.resistance * warmth(b, u), w)
        heat = zero(i.torque)
        for k in 1:(b.stars)
            d, q = iron_currents(b, x, k, w)
            heat += 1.5w * (x[3k - 2] * q - x[3k - 1] * d)
        end
        y[5][] = heat
    end
    return nothing
end
function derivatives!(dx, b::SynchronousMachine, x, z, u, t)
    i, n = magnetics(b, x), 3b.stars
    w, R = b.pole_pairs * u[3][], b.resistance * warmth(b, u)
    for k in 1:(b.stars)
        v, iron, own = star_voltages(b, u[1], k, u[2][]), iron_currents(b, x, k, w),
        i.stars[k]
        dx[3k - 2] = v[1] - R * (own[1] + iron[1]) + w * x[3k - 1]
        dx[3k - 1] = v[2] - R * (own[2] + iron[2]) - w * x[3k - 2]
        dx[3k] = carries_zero(b.connection) ? v[3] - R * own[3] : 0.0
    end
    dx[n + 1] = u[4][] - b.field_resistance * i.field
    if b.dampers
        dx[n + 2] = -b.damper_resistance_d * i.dampers[1]
        dx[n + 3] = -b.damper_resistance_q * i.dampers[2]
    end
    return nothing
end
function balance(b::SynchronousMachine, x, z, u, t)
    i = magnetics(b, x)
    w, R = b.pole_pairs * u[3][], b.resistance * warmth(b, u)
    supplied = u[4][] * i.field - i.torque * u[3][]
    lost = copper_loss(b, x, i, R, w)
    for k in 1:(b.stars)
        n = 3k - 3
        supplied += terminal_power((u[1][n + 1], u[1][n + 2], u[1][n + 3]),
            star_currents(b, x, i, k, u[2][], w))
        v, iron, own = star_voltages(b, u[1], k, u[2][]), iron_currents(b, x, k, w),
        i.stars[k]
        lost += 1.5 * ((v[1] - R * (own[1] + iron[1])) * iron[1] +
                 (v[2] - R * (own[2] + iron[2])) * iron[2])
    end
    return (; supplied, lost, stored = i.stored)
end
