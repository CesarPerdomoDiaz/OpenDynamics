# Machines whose saturation also changes the reactances that the network sees.
#
# In the types GENQEC and GENTPJ the iron makes all inductances smaller but that of the leakage. How
# much, follows from the flux in the air gap, which depends on the current, and this one on the
# reactances again. So the network block finds saturation, current and voltage of such a machine
# together. The machine gives the voltage it would have without current, from its states alone, and
# gets back the saturation with the current.

const GENQEC_SPEC = "Q. Wang, GENQEC Generator Dynamic Model Specification, revision 3, BC Hydro, published by WECC, 2020"
const GENTPJ_PAPER = "M. S. Islam, G. Laera, M. de Castro Fernandes, L. Vanfretti, C. Mishra, K. D. Jones, Modeling Specialized Electric Power Generators, Excitation Systems and Prime Movers used by North American Utilities, 2023, appendix"

"""
What the network has to know of a machine with a saturated stator: the reactances of a machine
without saturation, its curve, how much the current adds to the flux in it, and the part of the
saturation that acts in the q axis.
"""
struct SaturatedStator
    resistance::Float64
    leakage::Float64
    d::Float64                         # subtransient reactances less the leakage
    q::Float64
    curve::Saturation
    by_current::Float64
    share::Float64
end
"The slope of [`factor`](@ref)."
function factorslope(s::Saturation, flux)
    s.form == 0 && return zero(flux)
    s.form == 4 && return flux > 0 ? s.b * s.a * flux^(s.a - 1) : zero(flux)
    more = max(flux - s.a, zero(flux))
    s.form == 2 && return 2s.b * more
    return flux > 0 ? s.b * more * (2flux - more) / flux^2 : zero(flux)
end
"""
Saturation S and stator current of a machine, from the voltages `ed`, `eq` behind its stator and those
at its terminals, all in the axes of the rotor. Newton's method for S alone, because the currents
follow from it at once. With them come their slopes for both voltages:
`(S, id, iq, (did_dvd, did_dvq, diq_dvd, diq_dvq))`.
"""
function saturate(m::SaturatedStator, ed, eq, vd, vq)
    r, l = m.resistance, m.leakage
    s = zero(ed) + zero(vd)
    for turn_ in 1:60
        kd, kq = 1 / (1 + s), 1 / (1 + m.share * s)
        xd, xq = l + m.d * kd, l + m.q * kq
        det = r^2 + xd * xq
        id, iq = (r * (ed - vd) + xq * (eq - vq)) / det,
        (r * (eq - vq) - xd * (ed - vd)) / det
        gd, gq = vd + r * id - l * iq, vq + r * iq + l * id          # voltage of the air gap
        # how all of this moves with S
        a, b = -m.share * m.q * kq^2 * iq, m.d * kd^2 * id
        did, diq = (r * a + xq * b) / det, (r * b - xd * a) / det
        size_, current = hypot(gd, gq), hypot(id, iq)
        along(x, y) = (size_ > 0 ? (gd * (r * x - l * y) + gq * (r * y + l * x)) / size_ :
                       zero(size_)) +
                      (current > 0 ? m.by_current * (id * x + iq * y) / current :
                       zero(size_))
        flux = size_ + m.by_current * current
        rise = factorslope(m.curve, flux)
        gap = s - factor(m.curve, flux)
        step = gap / max(1 - rise * along(did, diq), 0.1)
        if abs(gap) <= 1e-13 * (1 + abs(s)) || turn_ == 60
            # slopes for the voltages: first with S as it is, then with what S does
            d1, d2, q1, q2 = -r / det, -xq / det, xd / det, -r / det
            by(x, y, ownd, ownq) = (size_ > 0 ? (gd * ownd + gq * ownq) / size_ :
                                    zero(size_)) + along(x, y)
            down = 1 - rise * along(did, diq)
            sd, sq = rise * by(d1, q1, 1, 0) / down, rise * by(d2, q2, 0, 1) / down
            abs(gap) <= 1e-9 * (1 + abs(s)) || (s = oftype(s, NaN))
            return s, id, iq, (d1 + did * sd, d2 + did * sq, q1 + diq * sd, q2 + diq * sq)
        end
        s = max(s - step, zero(s))
    end
end

"Machine with saturation in all inductances but the leakage."
struct SaturableMachine <: GridMachine
    form::String
    d_reactance::Float64
    q_reactance::Float64
    d_transient_reactance::Float64
    q_transient_reactance::Float64
    d_subtransient_reactance::Float64
    q_subtransient_reactance::Float64
    leakage_reactance::Float64
    d_transient_time::Float64
    q_transient_time::Float64
    d_subtransient_time::Float64
    q_subtransient_time::Float64
    saturation::String
    factor_10::Float64
    factor_12::Float64
    current_saturation::Float64
    field_compensation::Float64
    stator_resistance::Float64
    inertia::Float64
    damping::Float64
    frequency::Float64
    mechanical_input::String
    start_voltage::Float64
    start_angle::Float64
    start_active_power::Float64
    start_reactive_power::Float64
    start::Vector{Float64}
    stator::SaturatedStator
    coupled::Bool                      # GENQEC, else GENTPJ
    voltage_with_speed::Bool
end
function settings(::Type{<:SaturableMachine})
    [Setting("form", :choice, "GENQEC"; options = ["GENQEC", "GENTPJ"],
         help = "Whose description is followed. Without current in the saturation, GENTPJ is GENTPF");
     perunit("d_reactance", 1.8, "Synchronous reactance of the d axis, xd"; POSITIVE...);
     perunit("q_reactance", 1.7, "Synchronous reactance of the q axis, xq"; POSITIVE...);
     perunit("d_transient_reactance", 0.3, "Transient reactance of the d axis, x'd"; POSITIVE...);
     perunit("q_transient_reactance", 0.5,
         "Transient reactance of the q axis, x'q. For salient poles it is equal to xq, and T'q0 is long";
         POSITIVE...);
     perunit("d_subtransient_reactance", 0.25, "Subtransient reactance of the d axis, x''d"; POSITIVE...);
     perunit("q_subtransient_reactance", 0.25, "Subtransient reactance of the q axis, x''q"; POSITIVE...);
     perunit("leakage_reactance", 0.2,
         "Leakage reactance of the stator, xl. It does not saturate"; POSITIVE...);
     seconds("d_transient_time", 8.0, "Transient time of the d axis with an open stator, T'd0"; POSITIVE...);
     seconds("q_transient_time", 0.8, "Transient time of the q axis with an open stator, T'q0"; POSITIVE...);
     seconds("d_subtransient_time", 0.03, "Subtransient time of the d axis, T''d0"; POSITIVE...);
     seconds("q_subtransient_time", 0.05, "Subtransient time of the q axis, T''q0"; POSITIVE...);
     iron_settings();
     perunit("current_saturation", 0.0,
         "How much the stator current adds to the flux that saturates the iron, K_is. Only for GENTPJ";
         NONNEGATIVE...);
     perunit("field_compensation", 0.0,
         "How much more field current is needed for each unit of the current in the d axis, K_w. Only for GENQEC. Its effect is limited to 0.4";
         NONNEGATIVE...);
     perunit("stator_resistance", 0.0, "Resistance of the stator"; NONNEGATIVE...);
     shaft_settings()[1:4]; terminal_settings()]
end
function about(::Type{<:SaturableMachine})
    About("Machine with saturated reactances"; group = "Machines for grids",
        help = "A synchronous machine with a round rotor or salient poles, in which the iron makes all reactances smaller but the leakage. A machine of type GENQEC, GENTPJ or GENTPF, after the descriptions in its sources. In the network it needs a row in the table of the saturated machines. In its stator, the speed counts as rated.",
        source = "For GENQEC $GENQEC_SPEC. For GENTPJ $GENTPJ_PAPER; compared with $SATURATION_NOTE",
        symbol = "synchronous_machine")
end
function make(T::Type{<:SaturableMachine}, given...)
    p = named(T, given)
    coupled, l = p.form == "GENQEC", p.leakage_reactance
    rising(T, "d", l, p.d_subtransient_reactance, p.d_transient_reactance, p.d_reactance)
    l < p.q_subtransient_reactance < p.q_transient_reactance <= p.q_reactance ||
        refuse(T,
            "in the q axis, the reactances have to grow from the leakage over the subtransient and the transient to the synchronous one. They are $l, $(p.q_subtransient_reactance), $(p.q_transient_reactance), $(p.q_reactance).")
    coupled && p.current_saturation > 0 &&
        refuse(T, "\"current_saturation\" is only for GENTPJ.")
    !coupled && p.field_compensation > 0 &&
        refuse(T, "\"field_compensation\" is only for GENQEC.")
    stator = SaturatedStator(p.stator_resistance, l, p.d_subtransient_reactance - l,
        p.q_subtransient_reactance - l, iron(T, p), p.current_saturation,
        coupled ? 1.0 : p.q_reactance / p.d_reactance)
    v, i = terminal(p)
    # the voltage of the air gap follows from the terminals alone, and with it the saturation
    gap = v + complex(p.stator_resistance, l) * i
    s = factor(stator.curve, abs(gap) + p.current_saturation * abs(i))
    kd, kq = 1 / (1 + s), 1 / (1 + stator.share * s)
    δ = angle(gap + im * (p.q_reactance - l) * kq * i)
    (gd, gq), (id, iq) = rotoraxes(reim(gap)..., δ), rotoraxes(reim(i)..., δ)
    id, iq = kd * id, kq * iq
    eq, ed = gq + stator.d * id, gd - stator.q * iq
    q1 = eq + (p.d_transient_reactance - p.d_subtransient_reactance) * id
    d1 = ed - (p.q_transient_reactance - p.q_subtransient_reactance) * iq
    # angle, speed, transient voltages (q, d); then fluxes of the dampers, or subtransient voltages
    more = coupled ?
           [
        q1 - (p.d_transient_reactance - l) * id, d1 + (p.q_transient_reactance - l) * iq] :
           [eq, ed]
    return T(given..., [δ, 0.0, q1, d1, more...], stator, coupled, false)
end
function impedance(b::SaturableMachine)
    return b.stator_resistance, b.d_subtransient_reactance, b.q_subtransient_reactance
end
saturated_stator(::GridMachine) = nothing
saturated_stator(b::SaturableMachine) = b.stator
function behind(b::SaturableMachine, x)
    b.coupled || return x[6], x[5]
    l = b.leakage_reactance
    d, q = b.stator.d / (b.d_transient_reactance - l),
    b.stator.q / (b.q_transient_reactance - l)
    return q * x[4] + (1 - q) * x[6], d * x[3] + (1 - d) * x[5]
end
"Field current without saturation as a + b i, and the same for the winding in the q axis."
function windingcurrents(b::SaturableMachine, x)
    if b.coupled
        l = b.leakage_reactance
        return demand(b.d_reactance, b.d_transient_reactance,
            b.d_subtransient_reactance, l, x[3], x[5]),
        demand(b.q_reactance, b.q_transient_reactance,
            b.q_subtransient_reactance, l, x[4], x[6])
    end
    along(x0, x1, x2, slow, fast) = slow + (slow - fast) * (x0 - x1) / (x1 - x2)
    return (
        along(
            b.d_reactance, b.d_transient_reactance, b.d_subtransient_reactance, x[3], x[5]),
        0.0),
    (along(b.q_reactance, b.q_transient_reactance, b.q_subtransient_reactance, x[4], x[6]),
        0.0)
end
fieldcurrent(b::SaturableMachine, x) = windingcurrents(b, x)[1]
compensation(b::SaturableMachine) = b.field_compensation
function derivatives!(dx, b::SaturableMachine, x, z, u, t)
    id, iq = rotoraxes(u[1][3], u[1][4], x[1])
    s, m = u[1][5], b.stator
    ed, eq = behind(b, x)
    # the leakage does no torque
    turn!(dx, b, x, u, airgap(ed, eq, id, iq, m.d / (1 + s), m.q / (1 + m.share * s)))
    (a, slope), (aq, slope_q) = windingcurrents(b, x)
    sd, sq = 1 + s, 1 + m.share * s
    dx[3] = (u[2][] - wholefield(a, slope, b.field_compensation, s, id)) /
            b.d_transient_time
    dx[4] = (slope_q * iq - sq * aq) / b.q_transient_time
    behind_ = b.coupled ? (b.leakage_reactance, b.leakage_reactance) :
              (b.d_subtransient_reactance, b.q_subtransient_reactance)
    dx[5] = (sd * (x[3] - x[5]) - (b.d_transient_reactance - behind_[1]) * id) /
            b.d_subtransient_time
    dx[6] = (sq * (x[4] - x[6]) + (b.q_transient_reactance - behind_[2]) * iq) /
            b.q_subtransient_time
    return nothing
end
condition_count(::SaturableMachine) = 0
