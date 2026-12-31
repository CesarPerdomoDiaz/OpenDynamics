# Motors with electric terminals and a shaft, for circuits.
#
# Each winding is a resistor, a coil and a source in series. The source is the voltage that the
# rotor induces. The rotor itself is an inertia at the terminal `shaft`, so its speed is a state of
# the network, and a second source drives it with the torque. A signal block inside, the
# behaviour, calculates both from speed, currents and its own states, the angle first of all.
# docs/design/006-machines-in-circuits.md explains why nothing waits for itself here.
#
# The voltage of a source counts from its first to its second node. A current into the winding
# meets the induced voltage, which takes the power that the torque gives to the shaft.
using ..Assemblies: Assembly, node!, add!, at, until_zero!

"A motor with terminals. The last terminal is the shaft."
abstract type Motor <: TerminalBlock end
kinds(b::Motor) = [fill(:electric, length(terminals(b)) - 1); :rotation]

const ROTOR_SETTINGS = [
    Setting("inertia", :number, 0.01; unit = "kg*m^2", POSITIVE...,
        help = "Inertia of the rotor. That of a load comes from what is joined to the shaft"),
    Setting("viscous_friction", :number, 1e-3; unit = "N*m*s/rad", NONNEGATIVE...,
        help = "Friction torque that grows with the speed, per speed"),
    Setting("initial_speed", :number, 0.0; unit = "rad/s", help = "Speed at the start"),
    Setting("initial_angle", :number, 0.0; unit = "rad", help = "Angle at the start")]

"Inertia, friction and the source for the torque, which is number `input`."
function rotor!(q, b, input)
    shaft = length(terminals(b))
    add!(q, Circuits.capacitor("inertia", shaft, 0, b.inertia; x0 = b.initial_speed))
    b.viscous_friction > 0 &&
        add!(q, Circuits.resistor("friction", shaft, 0, 1 / b.viscous_friction))
    add!(q, Circuits.currentsource("drive", 0, shaft; input))
    return q
end
"A winding from node a to node `to`: resistor, coil and induced voltage, which is source `input`."
function winding!(q, name, a, to, R, L, input)
    if R > 0
        m = node!(q)
        add!(q, Circuits.resistor(name * "_resistance", a, m, R))
        a = m
    end
    m = input > 0 ? node!(q) : to
    add!(q, Circuits.inductor(name, a, m, L))
    input > 0 && add!(q, Circuits.source(name * "_induced", m, to; input))
    return nothing
end
speed_of(b) = "speed" => (at(b, "inertia"), :speed, "Speed of the shaft")
const ROTOR_ANGLE = Port("angle"; unit = "rad", help = "Angle of the shaft, not reduced to one turn")
parts(b::Motor) = assembly(b).list
couplings(b::Motor) = assembly(b).coupled

# ---------------------------------------------------------------- motors with a commutator

"What the commutator does: induced voltage and torque from the flux of field and magnets."
struct Commutator <: SignalBlock
    field::String
    magnet_constant::Float64
    field_constant::Float64
    series_constant::Float64
    initial_angle::Float64
end
const DC_FIELDS = ["magnets", "separate", "shunt", "series", "compound"]
# no lists here, because a list of texts would need memory at each evaluation
beside(b) = b.field == "shunt" || b.field == "compound"
has_field(b) = beside(b) || b.field == "separate"
has_series(b) = b.field == "series" || b.field == "compound"
const DC_CONSTANTS = [
    Setting("magnet_constant", :number, 0.5; unit = "V*s/rad", NONNEGATIVE...,
        help = "With magnets: induced voltage per speed, the same as torque per current"),
    Setting("field_constant", :number, 0.5; unit = "H", NONNEGATIVE...,
        help = "With a separate, shunt or compound field: induced voltage per speed and per ampere in the field winding"),
    Setting("series_constant", :number, 0.02; unit = "H",
        help = "With a series or compound field: induced voltage per speed and per ampere in the series winding. Negative in a compound motor whose two fields oppose each other")]
const DC_FIELD = Setting("field", :choice, "magnets"; options = DC_FIELDS,
    help = "Where the flux comes from. Separate: a winding with terminals of its own. Shunt: that winding beside the armature. Series: a winding in series with the armature, also for alternating current as in a universal motor. Compound: shunt and series, with the shunt winding directly at the terminals")
settings(::Type{Commutator}) = [DC_FIELD; DC_CONSTANTS; ROTOR_SETTINGS[4]]
const SUBHAS = "K. Subhas, Electrical Drives, lecture notes, Malla Reddy College of Engineering and Technology, 2021"
function about(::Type{Commutator})
    About("Commutator"; group = "Machines",
        help = "Induced voltage and torque of a DC motor.",
        source = SUBHAS, symbol = "dc_motor")
end
function inports(b::Commutator)
    ports = [
        SHAFT_SPEED, Port("armature_current"; unit = "A", help = "Current of the armature")]
    has_field(b) && push!(ports,
        Port("field_current"; unit = "A", help = "Current of the field winding"))
    return ports
end
function outports(::Commutator)
    [Port("induced_voltage"; unit = "V", help = "Voltage that the armature induces"),
        ROTOR_TORQUE, ROTOR_ANGLE,
        Port("current"; unit = "A", help = "Current into the terminal p")]
end
initial_continuous(b::Commutator) = [b.initial_angle]
"Induced voltage per speed, and torque per current of the armature."
function dc_flux(b::Commutator, armature, field)
    b.field == "magnets" && return b.magnet_constant + zero(armature)
    return (has_field(b) ? b.field_constant * field : zero(armature)) +
           (has_series(b) ? b.series_constant * armature : zero(armature))
end
function outputs!(y, b::Commutator, x, z, u, t)
    i, field = u[2][], has_field(b) ? u[3][] : zero(u[2][])
    k = dc_flux(b, i, field)
    y[1][], y[2][], y[3][] = k * u[1][], k * i, x[1]
    y[4][] = beside(b) ? i + field : i
    return nothing
end
derivatives!(dx, ::Commutator, x, z, u, t) = (dx[1] = u[1][]; nothing)

"""
A motor with a commutator, for direct current. With a series field it is also the universal motor,
which runs on alternating current.
"""
struct DCMotor <: Motor
    field::String
    armature_resistance::Float64
    armature_inductance::Float64
    magnet_constant::Float64
    field_constant::Float64
    field_resistance::Float64
    field_inductance::Float64
    series_constant::Float64
    series_resistance::Float64
    series_inductance::Float64
    coupling::Float64
    inertia::Float64
    viscous_friction::Float64
    initial_speed::Float64
    initial_angle::Float64
end
function settings(::Type{<:DCMotor})
    [DC_FIELD,
        Setting("armature_resistance", :number, 0.5; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of the armature with its brushes"),
        Setting("armature_inductance", :number, 5e-3; unit = "H", POSITIVE...,
            help = "Inductance of the armature"),
        DC_CONSTANTS[1], DC_CONSTANTS[2],
        Setting("field_resistance", :number, 100.0; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of the separate or shunt field winding"),
        Setting("field_inductance", :number, 10.0; unit = "H", POSITIVE...,
            help = "Inductance of the separate or shunt field winding"),
        DC_CONSTANTS[3],
        Setting("series_resistance", :number, 0.1; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of the series field winding"),
        Setting("series_inductance", :number, 2e-3; unit = "H", POSITIVE...,
            help = "Inductance of the series field winding"),
        Setting("coupling", :number, 0.0; smallest = 0.0, largest = 1 - 1e-9,
            help = "With a compound field: share of the flux that both field windings have in common, below 1"),
        ROTOR_SETTINGS...]
end
function about(::Type{<:DCMotor})
    About("DC motor"; group = "Motors",
        help = "A motor with a commutator, with magnets or a separate, shunt, series or compound field. With a series field it also runs on alternating current, as a universal motor. A series motor without a load runs away. Saturation, iron loss and the voltage of the brushes are left out.",
        source = "Separate, shunt and series field: $SUBHAS. Compound field: the fluxes of both windings add up on their common poles, derived here",
        symbol = "dc_motor")
end
function terminals(b::DCMotor)
    b.field == "separate" ? ["p", "n", "field_p", "field_n", "shaft"] : ["p", "n", "shaft"]
end
function assembly(b::DCMotor)
    q = Assembly(b)
    from = 1
    if has_series(b)
        from = node!(q)
        winding!(q, "series", 1, from, b.series_resistance, b.series_inductance, 0)
    end
    winding!(q, "armature", from, 2, b.armature_resistance, b.armature_inductance, 1)
    ends = b.field == "separate" ? (3, 4) : (1, 2)
    has_field(b) &&
        winding!(q, "field", ends..., b.field_resistance, b.field_inductance, 0)
    if b.field == "compound" && b.coupling > 0
        # the sign of the constant says how the series winding is wound
        M = copysign(b.coupling * sqrt(b.field_inductance * b.series_inductance), b.series_constant)
        of(name) = findfirst(p -> p.name == name, q.list)
        push!(q.coupled, (of("series"), of("field")) => M)
    end
    return rotor!(q, b, 2)
end
function measures(b::DCMotor)
    list = [
        "armature_current" => (at(b, "armature"), :i, "Current of the armature"), speed_of(b)]
    has_field(b) &&
        push!(list, "field_current" => (at(b, "field"), :i, "Current of the field winding"))
    return list
end
function behaviour(b::DCMotor)
    Commutator(
        b.field, b.magnet_constant, b.field_constant, b.series_constant, b.initial_angle)
end

# ---------------------------------------------------------------- windings of machines with a turning field

"""
The windings of a stator: `n` terminals, the neutral points if wanted, coils that are coupled by a
constant matrix, and induced voltages from source `input` on.
"""
function stator!(q, connection, star, resistance, own, shared, input)
    n = length(star)
    inside = Dict(s => connection == "star with neutral" ? n + s : node!(q)
    for s in unique(star) if connection != "delta")
    coils = Int[]
    for k in 1:n
        to = connection == "delta" ? mod1(k + 1, n) : inside[star[k]]
        winding!(q, "winding$k", k, to, resistance, own(k), input + k - 1)
        push!(coils, findfirst(p -> p.name == "winding$k", q.list))
    end
    for j in 1:n, k in (j + 1):n

        M = shared(j, k)
        abs(M) > 1e-12 * own(j) && push!(q.coupled, (coils[j], coils[k]) => M)
    end
    return q
end
function winding_currents(b, n)
    "winding_current" => (
        [at(b, "winding$k") for k in 1:n], :i, "Currents of the windings")
end
"The current into terminal k, from those of the windings."
function terminal_current(connection, i, k, n)
    connection == "delta" ? i[k] - i[mod1(k - 1, n)] : i[k]
end

# ---------------------------------------------------------------- induction motor

"The rotor of an induction machine: its flux, the voltage that it induces, and the torque."
struct InducedRotor <: SignalBlock
    rotor::String
    rotor_resistance::Float64
    rotor_leakage_inductance::Float64
    magnetising_inductance::Float64
    turns_ratio::Float64
    pole_pairs::Int
    connection::String
    initial_angle::Float64
end
const INDUCTION_SETTINGS = without_losses(settings(InductionMachine))
function induction_setting(name)
    INDUCTION_SETTINGS[findfirst(s -> s.name == name, INDUCTION_SETTINGS)]
end
function settings(::Type{InducedRotor})
    [map(induction_setting,
         ("rotor", "rotor_resistance", "rotor_leakage_inductance",
             "magnetising_inductance", "turns_ratio", "pole_pairs", "connection"))...;
     ROTOR_SETTINGS[4]]
end
function about(::Type{InducedRotor})
    About("Rotor of an induction machine"; group = "Machines",
        help = "Flux and torque of the rotor.", source = about(InductionMachine).source,
        symbol = "induction")
end
wound(b::InducedRotor) = b.rotor == "wound"
const WINDING_CURRENT = Port("winding_current"; size = (3,), unit = "A",
    help = "Currents of the windings of the stator")
const ROTOR_VOLTAGE = Port("rotor_voltage"; size = (3,), unit = "V",
    help = "Voltages of the slip rings a, b, c against a common point. Zero if they are joined")
function inports(b::InducedRotor)
    ports = [SHAFT_SPEED, WINDING_CURRENT]
    wound(b) && push!(ports, ROTOR_VOLTAGE)
    return ports
end
function outports(b::InducedRotor)
    ports = [
        Port("induced_voltage"; size = (3,), unit = "V",
            help = "Voltages that the flux of the rotor induces in the windings"),
        ROTOR_TORQUE, ROTOR_ANGLE, TERMINAL_CURRENT,
        Port("rotor_flux"; size = (2,), unit = "V*s",
            help = "Flux linkage of the rotor, alpha and beta, referred to the stator, with alpha on winding a")]
    wound(b) && push!(ports,
        Port("rotor_current"; size = (3,), unit = "A", help = "Currents into the slip rings a, b, c"))
    return ports
end
"""
What follows from flux, speed and currents: the stator current and the rotor current as
`(alpha, beta)`, the rates of the rotor flux, and the voltage that they make in the stator.
"""
function induce(b::InducedRotor, x, u)
    i = u[2]
    alpha, beta, _ = clarke(i[1], i[2], i[3])
    L = b.magnetising_inductance + b.rotor_leakage_inductance
    rotor = (x[1] - b.magnetising_inductance * alpha) / L,
    (x[2] - b.magnetising_inductance * beta) / L
    w, R = b.pole_pairs * u[1][], b.rotor_resistance
    v = wound(b) ? slip_voltages(b, u[3], x[3]) : (zero(alpha), zero(alpha))
    rates = v[1] - R * rotor[1] - w * x[2], v[2] - R * rotor[2] + w * x[1]
    ratio = b.magnetising_inductance / L
    return (alpha, beta), rotor, rates, ratio, v
end
function slip_voltages(b, v, angle)
    alpha, beta, _ = clarke(v[1], v[2], v[3])
    return unpark(b.turns_ratio * alpha, b.turns_ratio * beta, b.pole_pairs * angle)
end
# States: rotor flux alpha and beta, and the angle of the shaft.
initial_continuous(b::InducedRotor) = [0.0, 0.0, b.initial_angle]
rotor_torque(b, x, i, ratio) = 1.5b.pole_pairs * ratio * (x[1] * i[2] - x[2] * i[1])
function outputs!(y, b::InducedRotor, x, z, u, t)
    i, rotor, rates, ratio, _ = induce(b, x, u)
    y[1] .= unclarke(ratio * rates[1], ratio * rates[2])
    y[2][] = rotor_torque(b, x, i, ratio)
    y[3][] = x[3]
    for k in 1:3
        y[4][k] = terminal_current(b.connection, u[2], k, 3)
    end
    y[5] .= (x[1], x[2])
    if wound(b)
        d, q = park(rotor[1], rotor[2], b.pole_pairs * x[3])
        y[6] .= unclarke(b.turns_ratio * d, b.turns_ratio * q)
    end
    return nothing
end
function derivatives!(dx, b::InducedRotor, x, z, u, t)
    _, _, rates, _, _ = induce(b, x, u)
    dx[1], dx[2], dx[3] = rates[1], rates[2], u[1][]
    return nothing
end
function balance(b::InducedRotor, x, z, u, t)
    i, rotor, rates, ratio, v = induce(b, x, u)
    L = b.magnetising_inductance + b.rotor_leakage_inductance
    # The coils of the circuit hold what the leakage stores, the rest is in the flux of the rotor.
    return (;
        supplied = 1.5 * (ratio * (rates[1] * i[1] + rates[2] * i[2]) +
                    v[1] * rotor[1] + v[2] * rotor[2]) -
                   rotor_torque(b, x, i, ratio) * u[1][],
        lost = 1.5b.rotor_resistance * (rotor[1]^2 + rotor[2]^2),
        stored = 0.75 * (x[1]^2 + x[2]^2) / L)
end

"An induction machine with terminals and a shaft, with a cage or a wound rotor."
struct InductionMotor <: Motor
    rotor::String
    resistance::Float64
    rotor_resistance::Float64
    leakage_inductance::Float64
    rotor_leakage_inductance::Float64
    magnetising_inductance::Float64
    turns_ratio::Float64
    pole_pairs::Int
    connection::String
    inertia::Float64
    viscous_friction::Float64
    initial_speed::Float64
    initial_angle::Float64
end
function settings(::Type{<:InductionMotor})
    [filter(s -> !startswith(s.name, "saturation"), INDUCTION_SETTINGS); ROTOR_SETTINGS]
end
function about(::Type{<:InductionMotor})
    About("Induction motor"; group = "Motors",
        help = "An asynchronous machine for circuits, with a cage or a wound rotor. The slip rings of a wound rotor are signals, not terminals. Saturation, iron loss and deep rotor bars are left out; the induction machine with signals has a saturation curve.",
        source = about(InductionMachine).source *
                 ". Here with the flux of the rotor as a voltage behind the leakage inductance",
        symbol = "induction")
end
function terminals(b::InductionMotor)
    b.connection == "star with neutral" ? ["a", "b", "c", "n", "shaft"] :
    ["a", "b", "c", "shaft"]
end
function assembly(b::InductionMotor)
    L, zero_ = seen_leakage(b), b.leakage_inductance
    first_ = b.rotor == "wound" ? 4 : 1             # the voltages of the slip rings come first
    q = stator!(Assembly(b), b.connection, fill(1, 3), b.resistance, _ -> (2L + zero_) / 3,
        (_, _) -> (zero_ - L) / 3, first_)
    return rotor!(q, b, first_ + 3)
end
measures(b::InductionMotor) = [winding_currents(b, 3), speed_of(b)]
function behaviour(b::InductionMotor)
    InducedRotor(
        b.rotor, b.rotor_resistance, b.rotor_leakage_inductance, b.magnetising_inductance,
        b.turns_ratio, b.pole_pairs, b.connection, b.initial_angle)
end

# ---------------------------------------------------------------- motors with magnets

"""
Magnets that turn in front of windings: induced voltages and torque. The voltage follows a sine,
or, with a flat part from 0 on, a trapezoid.
"""
struct TurningMagnets <: SignalBlock
    phases::Int
    stars::Int
    star_shift::Float64
    voltage_constant::Float64
    flat_part::Float64
    pole_pairs::Int
    connection::String
    initial_angle::Float64
end
const PHASES = Setting("phases", :whole, 3; smallest = 1.0, largest = 6.0,
    help = "Number of windings. They are spread evenly over an electrical turn; two windings are a quarter turn apart")
const STARS = Setting("stars", :whole, 1; smallest = 1.0, largest = 2.0,
    help = "Two for six phases in two stars of three, each with a neutral point of its own")
const STAR_SHIFT = Setting("star_shift", :number, pi / 6; unit = "rad",
    help = "With two stars: electrical angle by which the second one sits ahead of the first, so that its voltages come later")
const VOLTAGE_CONSTANT = Setting(
    "voltage_constant", :number, 0.05; unit = "V*s/rad", NONNEGATIVE...,
    help = "Largest voltage induced in one phase, per speed of the shaft")
function settings(::Type{TurningMagnets})
    [PHASES, STARS, STAR_SHIFT, VOLTAGE_CONSTANT,
        Setting("flat_part", :number, -1.0; smallest = -1.0, largest = 0.95,
            help = "Flat part of each half wave, below 0 for a sine"),
        pole_pairs(4), CONNECTION, ROTOR_SETTINGS[4]]
end
function about(::Type{TurningMagnets})
    About("Turning magnets"; group = "Machines",
        help = "Induced voltages and torque of magnets.",
        source = "Faraday's law of induction", symbol = "pmsm")
end
function inports(b::TurningMagnets)
    [SHAFT_SPEED,
        Port("winding_current"; size = (b.phases,), unit = "A",
            help = "Currents of the windings")]
end
function outports(b::TurningMagnets)
    [
        Port("induced_voltage"; size = (b.phases,), unit = "V",
            help = "Voltages that the magnets induce in the windings"),
        ROTOR_TORQUE, ROTOR_ANGLE,
        Port("current"; size = (b.phases,), unit = "A", help = "Currents into the terminals")]
end
initial_continuous(b::TurningMagnets) = [b.initial_angle]
"The electrical angle of winding k."
function place(phases, stars, shift, k)
    stars == 2 && return (k > 3 ? shift : 0.0) + 2pi / 3 * mod(k - 1, 3)
    return phases == 2 ? (k - 1) * pi / 2 : 2pi * (k - 1) / phases
end
"Induced voltage of winding k per speed, which is also its torque per current."
function pull(b::TurningMagnets, angle, k)
    q = b.pole_pairs * angle - place(b.phases, b.stars, b.star_shift, k)
    return -b.voltage_constant * (b.flat_part < 0 ? sin(q) : trapezoid(q, b.flat_part))
end
function outputs!(y, b::TurningMagnets, x, z, u, t)
    torque = zero(x[1])
    for k in 1:(b.phases)
        p = pull(b, x[1], k)
        y[1][k] = p * u[1][]
        torque += p * u[2][k]
        y[4][k] = terminal_current(b.connection, u[2], k, b.phases)
    end
    y[2][], y[3][] = torque, x[1]
    return nothing
end
derivatives!(dx, ::TurningMagnets, x, z, u, t) = (dx[1] = u[1][]; nothing)

"A motor whose magnets see the same inductance in every direction."
abstract type MagnetMotor <: Motor end
function terminals(b::MagnetMotor)
    n = phases_of(b)
    n == 1 && return ["a", "n", "shaft"]
    two = stars_of(b) == 2
    names = two ? ["a1", "b1", "c1", "a2", "b2", "c2"] : string.(collect("abcdef")[1:n])
    b.connection == "star with neutral" && append!(names, two ? ["n1", "n2"] : ["n"])
    return [names; "shaft"]
end
stars_of(::MagnetMotor) = 1
phases_of(::MagnetMotor) = 3
shift_of(::MagnetMotor) = 0.0
"One winding always has both of its ends as terminals."
connection_of(b::MagnetMotor) = phases_of(b) == 1 ? "star with neutral" : b.connection
function assembly(b::MagnetMotor)
    n, stars = phases_of(b), stars_of(b)
    L, rest = inductance_of(b), b.zero_inductance
    # In the plane of the turning field the inductance is L, for all other currents it is `rest`.
    turning(j, k) = n == 1 ? L - rest :
                    2 / n * (L - rest) *
                    cos(place(n, stars, shift_of(b), j) - place(n, stars, shift_of(b), k))
    star = [stars == 2 && k > 3 ? 2 : 1 for k in 1:n]
    q = stator!(
        Assembly(b), connection_of(b), star, b.resistance, k -> turning(k, k) + rest,
        turning, 1)
    return rotor!(q, b, n + 1)
end
measures(b::MagnetMotor) = [winding_currents(b, phases_of(b)), speed_of(b)]

"A permanent-magnet machine with terminals and a shaft, with one to six phases."
struct PermanentMagnetMotor <: MagnetMotor
    phases::Int
    stars::Int
    star_shift::Float64
    resistance::Float64
    inductance_d::Float64
    inductance_q::Float64
    zero_inductance::Float64
    magnet_flux::Float64
    pole_pairs::Int
    connection::String
    inertia::Float64
    viscous_friction::Float64
    initial_speed::Float64
    initial_angle::Float64
end
function settings(::Type{<:PermanentMagnetMotor})
    list = without_losses(settings(PermanentMagnetMachine))
    q = findfirst(s -> s.name == "inductance_q", list)
    list[q] = inductance("inductance_q", "q", 0.5e-3)
    z = findfirst(s -> s.name == "zero_inductance", list)
    list[z] = Setting("zero_inductance", :number, 0.2e-3; unit = "H", POSITIVE...,
        help = "Inductance for currents that make no turning field: the same in all phases or, with more than three, those that cancel in the air gap. Without effect for one or two phases")
    return [PHASES; STARS; STAR_SHIFT; list; ROTOR_SETTINGS]
end
function make(T::Type{<:PermanentMagnetMotor}, given...)
    b = T(given...)
    b.inductance_d == b.inductance_q ||
        refuse(T, "different inductances in d and q are not possible yet in a circuit.",
            "The permanent-magnet machine with signals has them.")
    b.stars == 1 || b.phases == 6 || refuse(T, "two stars need 6 phases, not $(b.phases).")
    b.stars == 2 && b.connection == "delta" &&
        refuse(T, "two stars cannot be connected in delta.")
    b.phases < 3 && b.connection == "delta" &&
        refuse(T, "a delta needs at least 3 phases.")
    return b
end
function about(::Type{<:PermanentMagnetMotor})
    About("Permanent-magnet motor"; group = "Motors",
        help = "A synchronous machine for circuits, with magnets on the surface of the rotor and sinusoidal flux. One to six phases, or two stars of three. A single phase has no torque in some positions and does not start by itself. Saturation and iron loss are left out.",
        source = "$KRAUSE, chapter on permanent-magnet AC machines, cited from memory. More than three phases: M. Zabaleta, Permanent Magnet Multiphase Machine Modeling and Control for MV Wind Energy Applications, thesis, Liverpool John Moores University 2018",
        symbol = "pmsm")
end
phases_of(b::PermanentMagnetMotor) = b.phases
stars_of(b::PermanentMagnetMotor) = b.stars
shift_of(b::PermanentMagnetMotor) = b.star_shift
inductance_of(b::PermanentMagnetMotor) = b.inductance_d
function behaviour(b::PermanentMagnetMotor)
    TurningMagnets(b.phases, b.stars, b.star_shift, b.pole_pairs * b.magnet_flux, -1.0,
        b.pole_pairs, connection_of(b), b.initial_angle)
end

"A brushless DC machine with terminals and a shaft."
struct BrushlessMotor <: MagnetMotor
    resistance::Float64
    inductance::Float64
    zero_inductance::Float64
    voltage_constant::Float64
    flat_part::Float64
    pole_pairs::Int
    connection::String
    inertia::Float64
    viscous_friction::Float64
    initial_speed::Float64
    initial_angle::Float64
end
settings(::Type{<:BrushlessMotor}) = [settings(BrushlessMachine); ROTOR_SETTINGS]
function about(::Type{<:BrushlessMotor})
    About("Brushless DC motor"; group = "Motors",
        help = "A machine for circuits with magnets and a trapezoidal induced voltage, fed in six steps. While a phase is off, its terminal shows the induced voltage. Saturation and iron loss are left out.",
        source = about(BrushlessMachine).source, symbol = "brushless")
end
inductance_of(b::BrushlessMotor) = b.inductance
function behaviour(b::BrushlessMotor)
    TurningMagnets(3, 1, 0.0, b.voltage_constant, b.flat_part, b.pole_pairs, b.connection,
        b.initial_angle)
end
