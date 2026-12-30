# Control of synchronous machines with a field winding, with or without magnets beside it.
#
# Three currents are controlled: d, q and that of the field. The windings in d and of the field
# share a flux, so a change of one current induces a voltage in the other. The regulator knows
# this and takes both together.

# ---------------------------------------------------------------- two windings that share a flux
#
# A matrix of two rows is a tuple (a, b, c, d) here, row after row, because it needs no memory.

times(A, x::NTuple{2}) = (A[1] * x[1] + A[2] * x[2], A[3] * x[1] + A[4] * x[2])
function times(A, B::NTuple{4})
    (A[1] * B[1] + A[2] * B[3], A[1] * B[2] + A[2] * B[4],
        A[3] * B[1] + A[4] * B[3], A[3] * B[2] + A[4] * B[4])
end
inverse(A) = (A[4], -A[2], -A[3], A[1]) ./ (A[1] * A[4] - A[2] * A[3])
"`exp(-A T)` and its integral from zero to T, by a series for a short time that is then doubled."
function decay(A, T)
    doublings = max(0, ceil(Int, log2(max(sum(abs, A) * T, 1e-300))) + 2)
    h = T / 2.0^doublings
    one_ = (1.0, 0.0, 0.0, 1.0)
    left, sum_, term = one_, one_, one_
    for n in 1:14
        term = times(A, term) .* (-h / n)
        left = left .+ term
        sum_ = sum_ .+ term ./ (n + 1)
    end
    sum_ = sum_ .* h
    for _ in 1:doublings
        sum_ = sum_ .+ times(left, sum_)
        left = times(left, left)
    end
    return left, sum_
end

const FIELD_DATA = [
    Setting("mutual_inductance", :number, 5e-3; unit = "H", POSITIVE...,
        help = "Flux linkage of one phase per ampere in the field winding, largest value"),
    Setting("field_resistance", :number, 5.0; unit = "Ω", POSITIVE...,
        help = "Resistance of the field winding"),
    Setting("field_inductance", :number, 0.2; unit = "H", POSITIVE...,
        help = "Inductance of the field winding")]
const STATOR_DATA = [
    Setting("resistance", :number, 0.05; unit = "Ω", POSITIVE...,
        help = "Resistance of one phase of the stator"),
    inductance("inductance_d", "d", 0.6e-3), inductance("inductance_q", "q", 0.8e-3),
    Setting("magnet_flux", :number, 0.06; unit = "V*s", NONNEGATIVE...,
        help = "Flux linkage of one phase with the magnets, 0 for a machine with a field winding only")]
const FIELD_BANDWIDTH = Setting(
    "field_bandwidth", :number, 200.0; unit = "rad/s", POSITIVE...,
    help = "The same for the field current. Its winding is slow, so a high value asks for a high voltage")
const FIELD_BRIDGE = Setting("field_bridge", :choice, "both directions";
    options = ["one direction", "both directions"],
    help = "Whether the converter of the field winding can also give a negative voltage, which removes the field current quickly")
const FIELD_SUPPLY = Port("field_supply_voltage"; unit = "V",
    help = "Voltage that feeds the converter of the field winding")
const FIELD_CURRENT = Port("field_current"; unit = "A", help = "Current into the field winding")
const WANTED_FIELD = Port("field_current_reference"; unit = "A", help = "Wanted field current")
const FIELD_OUTPUTS = [
    Port("field_voltage"; unit = "V", help = "Wanted voltage of the field winding"),
    Port("field_reference";
        help = "The same as a part of its supply: a duty cycle, or the reference of a full bridge")]

"""
One sample of the regulator for three currents. `integral` are three voltages, `wanted` and `i`
the currents d, q and field. Returns the next integrals, the voltages d and q, the three
references of the stator, and the voltage and the reference of the field.
"""
function regulate_field(b, integral, wanted, i, angle, speed, supply, field_supply)
    T, M = period(b), b.mutual_inductance
    follow = -expm1(-b.bandwidth * T)
    # q stands alone
    gain_q, share_q = first_order(T, b.resistance, b.inductance_q, b.bandwidth)
    # d and field: L di/dt = v - R i. Held voltages change the currents to `left` i + `act` v.
    turns_back = inverse((b.inductance_d, M, 1.5M, b.field_inductance))
    left, held = decay(times(turns_back, (b.resistance, 0.0, 0.0, b.field_resistance)), T)
    act = times(held, turns_back)
    ask = inverse(act)
    taken = times(ask, (1 - left[1], -left[2], -left[3], 1 - left[4]))
    # the steps that the currents should make, and the voltages for them
    step = (
        follow * (wanted[1] - i[1]), -expm1(-b.field_bandwidth * T) * (wanted[3] - i[3]))
    flux = b.inductance_d * i[1] + M * i[3] + b.magnet_flux
    f_d = b.feedforward ? -speed * b.inductance_q * i[2] : 0.0
    f_q = b.feedforward ? speed * flux : 0.0
    v = times(ask, step)
    raw_d, raw_f = v[1] + integral[1] + f_d, v[2] + integral[3]
    raw_q = gain_q * (wanted[2] - i[2]) + integral[2] + f_q
    d, q = shorten(raw_d, raw_q, longest(b.voltage_limit, supply), b.priority)
    top = max(field_supply, 0.0)
    f = clamp(raw_f, b.field_bridge == "both directions" ? -top : 0.0, top)
    # As for two currents, the integrals get the step that these voltages will really make.
    made = step .+ times(act, (d - raw_d, f - raw_f))
    more = times(taken, made)
    next = (integral[1] + more[1],
        integral[2] + share_q * (gain_q * (wanted[2] - i[2]) + q - raw_q), integral[3] +
                                                                           more[2])
    ahead = angle + speed * T * (late(b) ? 1.5 : 0.5)
    half = supply > 0 ? 2 / supply : 0.0
    return next, (d, q), unclarke(unpark(half * d, half * q, ahead)...),
    (f, top > 0 ? f / top : 0.0)
end

"""
Makes the currents d, q and that of the field winding of a synchronous machine follow their
references.
"""
struct FieldCurrentController <: SampledBlock
    resistance::Float64
    inductance_d::Float64
    inductance_q::Float64
    magnet_flux::Float64
    mutual_inductance::Float64
    field_resistance::Float64
    field_inductance::Float64
    pole_pairs::Int
    bandwidth::Float64
    field_bandwidth::Float64
    voltage_limit::Float64
    priority::String
    feedforward::Bool
    field_bridge::String
    sampling_frequency::Float64
    calculation_delay::Bool
end
function settings(::Type{<:FieldCurrentController})
    [STATOR_DATA; FIELD_DATA; control_pole_pairs(4); BANDWIDTH; FIELD_BANDWIDTH;
     VOLTAGE_LIMIT;
     PRIORITY; FEEDFORWARD; FIELD_BRIDGE; sampling(10e3); DELAY]
end
function check_coupling(T, b)
    1.5b.mutual_inductance^2 < b.inductance_d * b.field_inductance ||
        refuse(T, "the mutual inductance is too large for the other two inductances.",
            "3/2 mutual_inductance^2 has to be less than inductance_d * field_inductance.")
    return b
end
make(T::Type{<:FieldCurrentController}, given...) = check_coupling(T, T(given...))
const FIELD_SOURCE = "Derived here from the equations of the machine, solved exactly for one period: $KRAUSE, chapter on synchronous machines, cited from memory"
function about(::Type{<:FieldCurrentController})
    About("Current controller with field winding"; group = "Control",
        help = "Regulators for the currents d and q and the field current of a synchronous machine. The field and the d axis share a flux, so both are regulated together: a step of one current does not disturb the other.",
        source = "$FIELD_SOURCE. $HANUS", symbol = "current_controller")
end
function inports(::FieldCurrentController)
    [WANTED_CURRENTS, WANTED_FIELD, TERMINAL_CURRENT,
        FIELD_CURRENT, SHAFT_ANGLE, SHAFT_SPEED,
        SUPPLY, FIELD_SUPPLY]
end
outports(::FieldCurrentController) = [REFERENCE; VOLTAGE_DQ; FIELD_OUTPUTS]
memory(::FieldCurrentController) = zeros(3)
function sample(b::FieldCurrentController, z, u)
    angle, speed = b.pole_pairs * u[5][], b.pole_pairs * u[6][]
    d, q = turned(u[3], angle)
    next, v, m, field = regulate_field(b, (z[1], z[2], z[3]), (u[1][1], u[1][2], u[2][]),
        (d, q, u[4][]), angle, speed, u[7][], u[8][])
    return next, (m..., v..., field...)
end

# ---------------------------------------------------------------- the best three currents
#
# With the field current f there are three currents for one torque k N q, where
# N = flux + (L_d - L_q) d + M f. The best ones make the least heat, 3/2 R (d^2 + q^2) + R_f f^2.
#
# Without limits, both derivatives of the heat are zero for d = (L_d - L_q) s and
# f = 3/2 R M / R_f s with s = q^2 / N. This leaves one equation for s, s N^3 = (torque/k)^2, whose
# left side rises with s.
#
# At a limit, f is searched. For each f, `plan` finds the best d and q. The heat, and what is
# missing at a torque that cannot be reached, are convex in f, or at least fall and then rise, so
# the search by the golden section finds the one best point.

struct FieldPlan
    resistance::Float64
    field_resistance::Float64
    flux::Float64
    L_d::Float64
    L_q::Float64
    mutual::Float64
    k::Float64
    current_limit::Float64
    lowest_field::Float64
    highest_field::Float64
end
function with_field(m::FieldPlan, f)
    CurrentPlan(
        max(m.flux + m.mutual * f, 0.0), m.L_d, m.L_q, m.k, m.current_limit, Inf, false)
end
"The currents `(d, q, field)` with the least heat, without any limit."
function without_limits(m::FieldPlan, torque)
    g, h = m.L_d - m.L_q, 1.5m.resistance * m.mutual / m.field_resistance
    c, square = g^2 + h * m.mutual, (torque / m.k)^2
    square == 0 && return (0.0, 0.0, 0.0)
    s = border(s -> s * (m.flux + c * s)^3 <= square, 0.0, (square / c^3)^0.25)
    return (g * s, torque / (m.k * (m.flux + c * s)), h * s)
end
"What speaks against a field current: first the torque that is missing, then the heat."
function against(m::FieldPlan, torque, reach, f)
    p = with_field(m, f)
    d, q = strongest(p, reach)
    beyond = sqrt(linkage2(p, d, q)) - reach * (1 + 1e-12)
    beyond > 0 && return (torque + m.k * m.current_limit * beyond, 0.0)
    top = strength(p, d) * q
    top < torque && return (torque - top, 0.0)
    d, q, _ = plan(p, torque, reach)
    return (0.0, 1.5m.resistance * (d^2 + q^2) + m.field_resistance * f^2)
end
"The field current for a torque, within the limits."
function best_field(m::FieldPlan, torque, reach)
    T = abs(torque)
    d, q, f = without_limits(m, T)
    m.lowest_field <= f <= m.highest_field && hypot(d, q) <= m.current_limit &&
        linkage2(with_field(m, f), d, q) <= reach^2 && return f
    a, b = max(m.lowest_field, -m.flux / m.mutual), m.highest_field
    a < b || return b
    golden, fine = (sqrt(5) - 1) / 2, 1e-13 * (b - a)
    x, y = b - golden * (b - a), a + golden * (b - a)
    at_x, at_y = against(m, T, reach, x), against(m, T, reach, y)
    while b - a > fine
        if at_x <= at_y
            b, y, at_y = y, x, at_x
            x = b - golden * (b - a)
            at_x = against(m, T, reach, x)
        else
            a, x, at_x = x, y, at_y
            y = a + golden * (b - a)
            at_y = against(m, T, reach, y)
        end
        a < x < y < b || break
    end
    return at_x <= at_y ? x : y
end

const LOWEST_FIELD = Setting("lowest_field_current", :number, 0.0; unit = "A",
    help = "Smallest field current. A positive value keeps a flux without torque, so that a torque comes quickly. A negative one lets the field winding weaken the magnets")
const HIGHEST_FIELD = Setting(
    "highest_field_current", :number, 10.0; unit = "A", POSITIVE...,
    help = "Largest field current")
function check_field(T, b)
    b.lowest_field_current < b.highest_field_current ||
        refuse(T, "the lowest field current is not below the highest one.")
    return b
end
function fieldplan(b)
    FieldPlan(
        b.resistance, b.field_resistance, b.magnet_flux, b.inductance_d, b.inductance_q,
        b.mutual_inductance, 1.5b.pole_pairs, b.current_limit, b.lowest_field_current,
        b.highest_field_current)
end
"The field current that is best in the end, and the best d, q and torque for the one there is."
function field_references(b, torque, speed, supply, field)
    m, reach = fieldplan(b), reach_of(b, supply, speed)
    return best_field(m, torque, reach), plan(with_field(m, field), torque, reach)...
end

"""
The currents d, q and the field current that give a wanted torque with the least heat in the
windings, within the limits of currents and voltage.
"""
struct FieldCurrentReference <: SampledBlock
    resistance::Float64
    inductance_d::Float64
    inductance_q::Float64
    magnet_flux::Float64
    mutual_inductance::Float64
    field_resistance::Float64
    pole_pairs::Int
    current_limit::Float64
    lowest_field_current::Float64
    highest_field_current::Float64
    voltage_limit::Float64
    voltage_reserve::Float64
    sampling_frequency::Float64
end
function settings(::Type{<:FieldCurrentReference})
    [STATOR_DATA; FIELD_DATA[1:2]; pole_pairs(4); CURRENT_LIMIT; LOWEST_FIELD;
     HIGHEST_FIELD;
     VOLTAGE_LIMIT; RESERVE; sampling(10e3)]
end
make(T::Type{<:FieldCurrentReference}, given...) = check_field(T, T(given...))
const FIELD_OPTIMUM = "The point with the least heat is derived here and calculated exactly at each sample. Limits of current and voltage: $MORIMOTO"
function about(::Type{<:FieldCurrentReference})
    About("Current references with field winding"; group = "Control",
        help = "Currents d and q and the field current for a wanted torque, with the least heat in the windings. The field current changes slowly, so d and q are chosen for the field current that there is, and the torque is right meanwhile, too.",
        source = FIELD_OPTIMUM, symbol = "current_reference")
end
inports(::FieldCurrentReference) = [WANTED_TORQUE, FIELD_CURRENT, SHAFT_SPEED, SUPPLY]
function outports(::FieldCurrentReference)
    [WANTED_CURRENTS, WANTED_FIELD,
        Port("torque";
            unit = "N*m",
            help = "Torque that the present field current allows. Less than wanted at a limit")]
end
function sample(b::FieldCurrentReference, z, u)
    f, d, q, torque = field_references(b, u[1][], b.pole_pairs * u[3][], u[4][], u[2][])
    return (), (d, q, f, torque)
end

"""
Makes a synchronous machine with a field winding follow a torque: current references, current
controller and limits in one block.
"""
struct FieldWindingControl <: SampledBlock
    resistance::Float64
    inductance_d::Float64
    inductance_q::Float64
    magnet_flux::Float64
    mutual_inductance::Float64
    field_resistance::Float64
    field_inductance::Float64
    pole_pairs::Int
    current_limit::Float64
    lowest_field_current::Float64
    highest_field_current::Float64
    voltage_limit::Float64
    voltage_reserve::Float64
    bandwidth::Float64
    field_bandwidth::Float64
    priority::String
    feedforward::Bool
    field_bridge::String
    sampling_frequency::Float64
    calculation_delay::Bool
end
function settings(::Type{<:FieldWindingControl})
    [STATOR_DATA; FIELD_DATA; pole_pairs(4); CURRENT_LIMIT; LOWEST_FIELD; HIGHEST_FIELD;
     VOLTAGE_LIMIT; RESERVE; BANDWIDTH; FIELD_BANDWIDTH; PRIORITY; FEEDFORWARD;
     FIELD_BRIDGE;
     sampling(10e3); DELAY]
end
function make(T::Type{<:FieldWindingControl}, given...)
    check_coupling(T, check_field(T, T(given...)))
end
function about(::Type{<:FieldWindingControl})
    About("Control of a machine with field winding"; group = "Control",
        help = "Field-oriented control of a synchronous machine with a field winding, with or without magnets. It follows a torque with the least heat in the windings and weakens the field where the voltage runs out.",
        source = "$FIELD_OPTIMUM. $FIELD_SOURCE. $HANUS", symbol = "field_oriented_control")
end
function inports(::FieldWindingControl)
    [WANTED_TORQUE, TERMINAL_CURRENT, FIELD_CURRENT, SHAFT_ANGLE, SHAFT_SPEED, SUPPLY,
        FIELD_SUPPLY]
end
function outports(::FieldWindingControl)
    [REFERENCE; FIELD_OUTPUTS; WANTED_CURRENTS; WANTED_FIELD]
end
memory(::FieldWindingControl) = zeros(3)
function sample(b::FieldWindingControl, z, u)
    angle, speed, field, supply = b.pole_pairs * u[4][], b.pole_pairs * u[5][], u[3][],
    u[6][]
    f, d, q, _ = field_references(b, u[1][], speed, supply, field)
    next, _, m, v = regulate_field(b, (z[1], z[2], z[3]), (d, q, f),
        (turned(u[2], angle)..., field), angle, speed, supply, u[7][])
    return next, (m..., v..., d, q, f)
end
