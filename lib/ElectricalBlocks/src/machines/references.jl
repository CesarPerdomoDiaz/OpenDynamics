# Which currents d and q give a wanted torque with the least current, when neither the current
# nor the voltage may exceed its limit.
#
# In d and q the torque is k (flux + (L_d - L_q) d) q. The current limit is a circle. The voltage
# limit is one for the flux linkage, |flux linkage| <= voltage / speed: an ellipse around the point
# d = -flux/L_d. All points with the same torque lie on a curve. Along it, both the square of the
# current and that of the flux linkage are convex functions of d. So the point with the least
# current is unique, and if the voltage does not suffice there, the best point is where the
# curve enters the ellipse. Everything here is exact, not taken from a table.

"What the search has to know of a machine. `most_d` limits d, `steady` keeps d there."
struct CurrentPlan
    flux::Float64
    L_d::Float64
    L_q::Float64
    k::Float64               # 3/2 times the pairs of poles
    current_limit::Float64
    most_d::Float64
    steady::Bool
end
excess(m::CurrentPlan) = m.L_d - m.L_q
strength(m::CurrentPlan, d) = m.k * (m.flux + excess(m) * d)          # torque per q
linkage2(m::CurrentPlan, d, q) = (m.flux + m.L_d * d)^2 + (m.L_q * q)^2
q_for(m::CurrentPlan, torque, d) = torque == 0 ? 0.0 : torque / strength(m, d)

"The x on a circle around zero with radius r for which (a + g x) y is largest."
corner(a, g, r) = g == 0 || r == 0 ? 0.0 : 2g * r^2 / (a + sqrt(a^2 + 8g^2 * r^2))
"The d between `good` and `bad` at which `holds` changes from true to false."
function border(holds, good, bad)
    for _ in 1:200
        middle = (good + bad) / 2
        (middle == good || middle == bad) && break
        holds(middle) ? (good = middle) : (bad = middle)
    end
    return good
end

"The point `(d, q)` with the largest torque, for flux linkages up to `reach`."
function strongest(m::CurrentPlan, reach)
    I, square = m.current_limit, reach^2
    onring(d) = sqrt(max(I^2 - d^2, 0.0))
    # the current alone sets the limit
    d1 = min(corner(m.flux, excess(m), I), m.most_d)
    linkage2(m, d1, onring(d1)) <= square && return (d1, onring(d1))
    # the voltage alone sets it: the same task, in flux linkages
    x = corner(m.flux * m.L_q, excess(m), reach)
    d3 = min((x - m.flux) / m.L_d, m.most_d)
    q3 = sqrt(max(square - (m.flux + m.L_d * d3)^2, 0.0)) / m.L_q
    d3^2 + q3^2 <= I^2 && return (d3, q3)
    # both: where the ring of the current enters the ellipse. If it never does, the point next to it.
    low = m.L_d < m.L_q ? -I : max(-I, -m.flux / m.L_d)
    linkage2(m, low, onring(low)) <= square || return (low, 0.0)
    d = border(d -> linkage2(m, d, onring(d)) <= square, low, d1)
    return (d, onring(d))
end
"The d with the least current for a torque that the current limit allows."
function thriftiest(m::CurrentPlan, torque)
    far, g = corner(m.flux, excess(m), m.current_limit), excess(m)
    (torque == 0 || far == 0) && return 0.0
    # d^2 + q^2 falls from zero up to the point sought, and rises beyond it
    rises(d) = (d - g * m.k * q_for(m, torque, d)^2 / strength(m, d)) * sign(far) > 0
    return border(rises, far, 0.0)
end
"""
The currents `(d, q)` for a torque, and the torque they give. `reach` is the largest flux
linkage that the voltage allows.
"""
function plan(m::CurrentPlan, torque, reach)
    d_top, q_top = strongest(m, reach)
    top = strength(m, d_top) * q_top
    T = abs(torque)
    T >= top && return (d_top, copysign(q_top, torque), copysign(top, torque))
    d = m.steady ? min(corner(m.flux, excess(m), m.current_limit), m.most_d) :
        min(thriftiest(m, T), m.most_d)
    fits(d) = linkage2(m, d, q_for(m, T, d)) <= reach^2
    fits(d) || (d = border(fits, d_top, d))
    return (d, copysign(q_for(m, T, d), torque), float(torque))
end
"""
The largest flux linkage at this electrical speed. The voltage at the resistance is taken off as
if the whole current flowed, and `reserve` is kept for the current controller.
"""
function reach_of(limit, supply, reserve, drop, speed)
    speed == 0 && return Inf
    return max((1 - reserve) * longest(limit, supply) - drop, 0.0) / abs(speed)
end

const RESERVE = Setting("voltage_reserve", :number, 0.05; smallest = 0.0, largest = 0.5,
    help = "Part of the voltage that is kept for the current controller. The field is weakened when the rest is used up")
const MACHINE_DQ = [resistance(0.05), inductance("inductance_d", "d", 0.5e-3),
    inductance("inductance_q", "q", 1e-3),
    Setting("magnet_flux", :number, 0.1; unit = "V*s", NONNEGATIVE...,
        help = "Flux linkage of one phase with the magnets, 0 for a reluctance machine")]
const MORIMOTO = "S. Morimoto, Y. Takeda, T. Hirasa, K. Taniguchi, Expansion of Operating Limits for Permanent Magnet Motor by Current Vector Control Considering Inverter Capacity, IEEE Transactions on Industry Applications 26 (1990), pages 866-871. Only a summary of its abstract was read; the limits are cited from memory"

"""
The currents d and q that give a wanted torque with the least current, within the limits of
current and voltage.
"""
struct CurrentReference <: SampledBlock
    resistance::Float64
    inductance_d::Float64
    inductance_q::Float64
    magnet_flux::Float64
    pole_pairs::Int
    current_limit::Float64
    voltage_limit::Float64
    voltage_reserve::Float64
    sampling_frequency::Float64
end
function settings(::Type{<:CurrentReference})
    [MACHINE_DQ; pole_pairs(4); CURRENT_LIMIT; VOLTAGE_LIMIT; RESERVE; sampling(10e3)]
end
function check_torque(T, flux, L_d, L_q)
    flux == 0 && L_d == L_q &&
        refuse(T, "without magnets and with the same inductance in d and q there is no torque.")
end
function make(T::Type{<:CurrentReference}, given...)
    b = T(given...)
    check_torque(T, b.magnet_flux, b.inductance_d, b.inductance_q)
    return b
end
function about(::Type{<:CurrentReference})
    About("Current references"; group = "Control",
        help = "Currents d and q for a wanted torque: most torque per ampere at low speed, a weaker field where the voltage runs out, and most torque per volt beyond. It relies on the data of the machine and does not correct them.",
        source = "$MORIMOTO. The points are calculated exactly at each sample", symbol = "current_reference")
end
inports(::CurrentReference) = [WANTED_TORQUE, SHAFT_SPEED, SUPPLY]
function outports(::CurrentReference)
    [WANTED_CURRENTS,
        Port("torque"; unit = "N*m", help = "Torque that these currents give. Less than wanted at a limit")]
end
function currentplan(b)
    CurrentPlan(b.magnet_flux, b.inductance_d, b.inductance_q, 1.5b.pole_pairs,
        b.current_limit, Inf, false)
end
function reach_of(b, supply, speed)
    reach_of(
        b.voltage_limit, supply, b.voltage_reserve, b.resistance * b.current_limit, speed)
end
function sample(b::CurrentReference, z, u)
    return (), plan(currentplan(b), u[1][], reach_of(b, u[3][], b.pole_pairs * u[2][]))
end

"The torque of a machine from its currents and its data."
struct TorqueEstimator <: SignalBlock
    inductance_d::Float64
    inductance_q::Float64
    magnet_flux::Float64
    pole_pairs::Int
end
settings(::Type{<:TorqueEstimator}) = [MACHINE_DQ[2:4]; pole_pairs(4)]
function about(::Type{<:TorqueEstimator})
    About("Torque estimator"; group = "Control",
        help = "The torque of a permanent-magnet or reluctance machine from its measured currents.",
        source = "$KRAUSE, chapter on permanent-magnet AC machines", symbol = "torque_estimator")
end
inports(::TorqueEstimator) = [TERMINAL_CURRENT, SHAFT_ANGLE]
outports(::TorqueEstimator) = [Port("torque"; unit = "N*m", help = "Torque on the rotor")]
function outputs!(y, b::TorqueEstimator, x, z, u, t)
    d, q = turned(u[1], b.pole_pairs * u[2][])
    y[1][] = 1.5b.pole_pairs * (b.magnet_flux + (b.inductance_d - b.inductance_q) * d) * q
    return nothing
end
