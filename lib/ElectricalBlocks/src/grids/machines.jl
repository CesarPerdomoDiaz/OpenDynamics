# Synchronous machines for grid studies.
#
# Voltages and currents are phasors in per unit on the rating of the machine, seen from axes that
# turn with the rated frequency. As usual in such studies, current and power count out of the
# machine. The rotor stands at the angle δ, which is where its q axis points; the d axis lies a
# quarter turn behind. So a phasor is (q - j d) exp(j δ).
#
# A machine shows the network a voltage behind its stator: a resistance and one reactance for each
# axis. That voltage depends on its states only. The network block finds all currents and gives
# them back, so there is no loop between the two. What needs both, such as the field current, is
# found by [`GridMachineMeter`](@ref).

const DYNAMICS = "Documentation of the open program PowerSimulationsDynamics.jl"
const GRIDKIT = "documentation of the open program GridKit"
const SATURATION_NOTE = "WECC, Key issues with the Kis term in generator models GENTPJ and GENQEJ, 2026"

abstract type GridMachine <: Diagram end
"Rotor to network: voltage behind the stator, angle, and three numbers for [`wholefield`](@ref)."
function rotor_port()
    Port("rotor"; size = (6,), unit = "pu",
        help = "For the network and the meter: voltage behind the stator (real, imaginary), angle of the rotor, three numbers for the field current")
end
function stator_port()
    Port("stator"; size = (5,), unit = "pu",
        help = "From the network: voltage at the terminals and current out of them, real and imaginary each, and the saturation of the stator")
end
function inports(::GridMachine)
    [stator_port(),
        Port("field_voltage"; unit = "pu", help = "From the exciter"),
        Port("mechanical"; unit = "pu", help = "Power or torque of the turbine")]
end
function outports(::GridMachine)
    [rotor_port(), Port("speed"; unit = "pu", help = "Speed less the rated speed")]
end
feedthrough(::GridMachine) = [false, false, false]
initial_discrete(::GridMachine) = Float64[]
start!(x, z, ::GridMachine, u, t) = nothing

# ---------------------------------------------------------------- stator and shaft

"A phasor in the axes of the rotor, as `(d, q)`, and back."
function rotoraxes(re, im, angle)
    s, c = sincos(angle)
    return re * s - im * c, re * c + im * s
end
function gridaxes(d, q, angle)
    s, c = sincos(angle)
    return d * s + q * c, q * s - d * c
end
"""
The field current for the current `id` and the saturation `s` of the stator, from the numbers `a` and
`b` of the rotor and its compensation `k`.
"""
wholefield(a, b, k, s, id) = ((1 + s) * a + b * id) / (1 - clamp(k * id, -0.4, 0.4))
"Compensation of the field current. Most machines have none."
compensation(::GridMachine) = 0.0
"Torque of the voltages `ed`, `eq` behind the reactances `xd`, `xq` for the currents of the stator."
airgap(ed, eq, id, iq, xd, xq) = ed * id + eq * iq + (xq - xd) * id * iq

function shaft_settings()
    [
        seconds("inertia", 4.0,
            "Inertia constant H: energy at rated speed for each unit of the rating";
            POSITIVE...),
        perunit("damping", 0.0, "Torque that brakes for a change of speed, D"; NONNEGATIVE...),
        number("frequency", 50.0, "Rated frequency"; unit = "Hz", POSITIVE...),
        Setting("mechanical_input", :choice, "power"; options = ["power", "torque"],
            help = "What the turbine gives. Power is divided by the speed"),
        Setting("voltage_with_speed", :flag, false;
            help = "The inner voltage grows with the speed. Descriptions differ in this; without it, the speed counts as rated in the stator")]
end
function terminal_settings()
    [perunit("start_voltage", 1.0, "Voltage at the terminals at the start"; POSITIVE...),
        number("start_angle", 0.0, "Angle of this voltage at the start"; unit = "deg"),
        perunit("start_active_power", 0.8, "Active power at the start"),
        perunit("start_reactive_power", 0.3, "Reactive power at the start")]
end
"Terminal voltage and current of the operating point."
function terminal(p)
    v = p.start_voltage * cis(deg2rad(p.start_angle))
    return v, conj(complex(p.start_active_power, p.start_reactive_power) / v)
end
"Rates of angle and speed, and the outputs. `ed`, `eq` are the voltages behind the stator."
function turn!(dx, b, x, u, torque)
    w = 1 + x[2]
    m = b.mechanical_input == "power" ? u[3][] / w : u[3][]
    dx[1] = 2pi * b.frequency * x[2]
    dx[2] = (m - torque - b.damping * x[2]) / 2b.inertia
    return nothing
end
function show_rotor!(y, b, x, ed, eq, current, slope)
    e = b.voltage_with_speed ? 1 + x[2] : one(x[2])
    y[1][1], y[1][2] = gridaxes(e * ed, e * eq, x[1])
    y[1][3], y[1][4], y[1][5], y[1][6] = x[1], current, slope, compensation(b)
    y[2][] = x[2]
    return nothing
end
function outputs!(y, b::GridMachine, x, z, u, t)
    return show_rotor!(y, b, x, behind(b, x)..., fieldcurrent(b, x)...)
end
function derivatives!(dx, b::GridMachine, x, z, u, t)
    id, iq = rotoraxes(u[1][3], u[1][4], x[1])
    ed, eq = behind(b, x)
    _, xd, xq = impedance(b)
    turn!(dx, b, x, u, airgap(ed, eq, id, iq, xd, xq))
    return windings!(dx, b, x, id, iq, u[2][])
end
conditions!(on, ::GridMachine, x, z, u, t) = nothing
event!(x, ::GridMachine, k, on, z, u, t) = nothing

"""
    impedance(machine)

Resistance of the stator and the reactances of its d and q axes, as the network sees them.
"""
function impedance end
"""
    operating_point(machine)

What holds the machine in its operating point: field voltage and current, mechanical power, and
its terminal values, under the names that exciters and governors use in their settings.
"""
function operating_point(b::GridMachine)
    x = b.start
    v, i = terminal(b)
    id, iq = rotoraxes(real(i), imag(i), x[1])
    r, xd, xq = impedance(b)
    m, saturation_ = saturated_stator(b), 0.0
    if m !== nothing
        vd, vq = rotoraxes(real(v), imag(v), x[1])
        saturation_ = saturate(m, behind(b, x)..., vd, vq)[1]
        xd, xq = m.d / (1 + saturation_), m.q / (1 + m.share * saturation_)
    end
    a, slope = fieldcurrent(b, x)
    field = wholefield(a, slope, compensation(b), saturation_, id)
    s = complex(b.start_active_power, b.start_reactive_power) / abs(v)
    return (; start_field_voltage = field, start_field_current = field,
        start_terminal_voltage = abs(v), start_active_current = real(s),
        start_reactive_current = imag(s),
        start_power = airgap(behind(b, x)..., id, iq, xd, xq))
end
"""
    at_rest(T, point; settings...)

A block of type `T`, an exciter or a governor, that rests in an [`operating_point`](@ref).
"""
function at_rest(T::Type{<:SignalBlock}, point::NamedTuple; given...)
    known = Set(Symbol(s.name) for s in settings(T))
    return T(; (k => v for (k, v) in pairs(point) if k in known)..., given...)
end

# ---------------------------------------------------------------- the classical model

"Machine with a constant voltage behind its transient reactance."
struct ClassicalMachine <: GridMachine
    transient_reactance::Float64
    stator_resistance::Float64
    inertia::Float64
    damping::Float64
    frequency::Float64
    mechanical_input::String
    voltage_with_speed::Bool
    start_voltage::Float64
    start_angle::Float64
    start_active_power::Float64
    start_reactive_power::Float64
    start::Vector{Float64}
    voltage::Float64
end
function settings(::Type{<:ClassicalMachine})
    [perunit("transient_reactance", 0.3, "Reactance behind which the voltage stays, x'd"; POSITIVE...);
     perunit("stator_resistance", 0.0, "Resistance of the stator"; NONNEGATIVE...);
     shaft_settings(); terminal_settings()]
end
function about(::Type{<:ClassicalMachine})
    About("Classical machine"; group = "Machines for grids",
        help = "The simplest synchronous machine: a constant voltage behind a reactance, and the inertia of the shaft. Good for the first swing. It does not read the field voltage.",
        source = DYNAMICS,
        symbol = "synchronous_machine")
end
function make(T::Type{<:ClassicalMachine}, given...)
    p = named(T, given)
    v, i = terminal(p)
    e = v + complex(p.stator_resistance, p.transient_reactance) * i
    return T(given..., [angle(e), 0.0], abs(e))
end
function impedance(b::ClassicalMachine)
    (b.stator_resistance, b.transient_reactance, b.transient_reactance)
end
behind(b::ClassicalMachine, x) = (zero(x[1]), b.voltage * one(x[1]))
fieldcurrent(b::ClassicalMachine, x) = (b.voltage, 0.0)
windings!(dx, ::ClassicalMachine, x, id, iq, field) = nothing
condition_count(::ClassicalMachine) = 0

# ---------------------------------------------------------------- transient windings

"Machine with a field winding and, if wanted, one winding in the q axis."
struct TransientMachine <: GridMachine
    windings::String
    d_reactance::Float64
    q_reactance::Float64
    d_transient_reactance::Float64
    q_transient_reactance::Float64
    d_transient_time::Float64
    q_transient_time::Float64
    saturation::String
    factor_10::Float64
    factor_12::Float64
    stator_resistance::Float64
    inertia::Float64
    damping::Float64
    frequency::Float64
    mechanical_input::String
    voltage_with_speed::Bool
    start_voltage::Float64
    start_angle::Float64
    start_active_power::Float64
    start_reactive_power::Float64
    start::Vector{Float64}
    damped::Bool
    curve::Saturation
end
function settings(::Type{<:TransientMachine})
    [Setting(
         "windings", :choice, "field and q axis"; options = ["field", "field and q axis"],
         help = "The windings of the rotor. With the field alone, the transient values of the q axis do not count");
     perunit("d_reactance", 1.6, "Synchronous reactance of the d axis, xd"; POSITIVE...);
     perunit("q_reactance", 1.5, "Synchronous reactance of the q axis, xq"; POSITIVE...);
     perunit("d_transient_reactance", 0.3, "Transient reactance of the d axis, x'd"; POSITIVE...);
     perunit("q_transient_reactance", 0.5, "Transient reactance of the q axis, x'q"; POSITIVE...);
     seconds("d_transient_time", 6.0, "Transient time of the d axis with an open stator, T'd0"; POSITIVE...);
     seconds("q_transient_time", 0.8, "Transient time of the q axis with an open stator, T'q0"; POSITIVE...);
     iron_settings(0.0, 0.0);
     perunit("stator_resistance", 0.0, "Resistance of the stator"; NONNEGATIVE...);
     shaft_settings(); terminal_settings()]
end
function about(::Type{<:TransientMachine})
    About("Machine with transient windings"; group = "Machines for grids",
        help = "A synchronous machine whose rotor has a field winding and one winding in the q axis, or the field winding alone, which is also called model 1.0. Both axes may have different transient reactances. The iron raises the field current by a factor that follows the transient voltage of the q axis.",
        source = "$DYNAMICS, machine with one winding in each axis. For the saturation $SATURATION_NOTE, field current of the type GENSAL",
        symbol = "synchronous_machine")
end
function make(T::Type{<:TransientMachine}, given...)
    p = named(T, given)
    damped = p.windings == "field and q axis"
    p.d_reactance >= p.d_transient_reactance ||
        refuse(T, "in the d axis, the transient reactance is above the synchronous one.")
    !damped || p.q_reactance >= p.q_transient_reactance ||
        refuse(T, "in the q axis, the transient reactance is above the synchronous one.")
    v, i = terminal(p)
    δ = angle(v + complex(p.stator_resistance, p.q_reactance) * i)
    (vd, vq), (id, iq) = rotoraxes(reim(v)..., δ), rotoraxes(reim(i)..., δ)
    eq = vq + p.stator_resistance * iq + p.d_transient_reactance * id
    ed = damped ? vd + p.stator_resistance * id - p.q_transient_reactance * iq : 0.0
    # angle, speed, transient voltages of the q and the d axis
    return T(given..., [δ, 0.0, eq, ed], damped, iron(T, p))
end
function impedance(b::TransientMachine)
    return b.stator_resistance, b.d_transient_reactance,
    b.damped ? b.q_transient_reactance : b.q_reactance
end
behind(::TransientMachine, x) = (x[4], x[3])
function fieldcurrent(b::TransientMachine, x)
    return x[3] + factor(b.curve, x[3]) * x[3], b.d_reactance - b.d_transient_reactance
end
function windings!(dx, b::TransientMachine, x, id, iq, field)
    a, slope = fieldcurrent(b, x)
    dx[3] = (field - a - slope * id) / b.d_transient_time
    dx[4] = b.damped ?
            ((b.q_reactance - b.q_transient_reactance) * iq - x[4]) / b.q_transient_time :
            zero(x[4])
    return nothing
end
condition_count(::TransientMachine) = 0

# ---------------------------------------------------------------- saturation of a machine

"""
The factor S by which the iron raises the field current, from its values at the flux 1.0 and 1.2.
"""
function iron(T::Type, p)
    p.factor_10 == p.factor_12 == 0 && return Saturation(0, 0.0, 0.0)
    if p.saturation == "power"
        p.factor_10 > 0 && p.factor_12 > p.factor_10 ||
            refuse(T, "a power law needs a first factor above zero and a higher second one.")
        return Saturation(4, log(p.factor_12 / p.factor_10) / log(1.2), p.factor_10)
    end
    return Saturation(T, p.saturation, 1.0, p.factor_10, 1.2, p.factor_12)
end
"The factor itself. Beyond the forms of an exciter, 4 is S = b ψ^a."
function factor(s::Saturation, flux)
    s.form == 0 && return zero(flux)
    s.form == 4 && return flux > 0 ? s.b * flux^s.a : zero(flux)
    more = s.b * max(flux - s.a, zero(flux))^2
    return s.form == 2 || flux <= 0 ? more : more / flux
end
function iron_settings(one = 0.1, two = 0.4)
    [
        Setting("saturation", :choice, "scaled quadratic";
            options = ["quadratic", "scaled quadratic", "power"],
            help = "Curve through the two factors: S = B (ψ - A)², ψ S = B (ψ - A)², or S = B ψ^A"),
        number("factor_10", one, "Saturation factor at the flux 1.0"; NONNEGATIVE...),
        number("factor_12", two, "Saturation factor at the flux 1.2"; NONNEGATIVE...)]
end
"Leakage, subtransient, transient and synchronous reactance have to grow in this order."
function rising(T, axis, list...)
    all(list[k] < list[k + 1] for k in 1:(length(list) - 1)) ||
        refuse(T,
            "in the $axis axis, the reactances have to grow from the leakage over the subtransient and the transient to the synchronous one. They are $(join(list, ", ")).")
end

# ---------------------------------------------------------------- round rotor

"Machine with a round rotor and two windings in each axis."
struct RoundRotorMachine <: GridMachine
    d_reactance::Float64
    q_reactance::Float64
    d_transient_reactance::Float64
    q_transient_reactance::Float64
    subtransient_reactance::Float64
    leakage_reactance::Float64
    d_transient_time::Float64
    q_transient_time::Float64
    d_subtransient_time::Float64
    q_subtransient_time::Float64
    saturation::String
    factor_10::Float64
    factor_12::Float64
    stator_resistance::Float64
    inertia::Float64
    damping::Float64
    frequency::Float64
    mechanical_input::String
    voltage_with_speed::Bool
    start_voltage::Float64
    start_angle::Float64
    start_active_power::Float64
    start_reactive_power::Float64
    start::Vector{Float64}
    curve::Saturation
end
function settings(::Type{<:RoundRotorMachine})
    [perunit("d_reactance", 1.8, "Synchronous reactance of the d axis, xd"; POSITIVE...);
     perunit("q_reactance", 1.7, "Synchronous reactance of the q axis, xq"; POSITIVE...);
     perunit("d_transient_reactance", 0.3, "Transient reactance of the d axis, x'd"; POSITIVE...);
     perunit("q_transient_reactance", 0.5, "Transient reactance of the q axis, x'q"; POSITIVE...);
     perunit("subtransient_reactance", 0.25, "Subtransient reactance of both axes, x''"; POSITIVE...);
     perunit("leakage_reactance", 0.2, "Leakage reactance of the stator, xl"; POSITIVE...);
     seconds("d_transient_time", 8.0, "Transient time of the d axis with an open stator, T'd0"; POSITIVE...);
     seconds("q_transient_time", 0.8, "Transient time of the q axis with an open stator, T'q0"; POSITIVE...);
     seconds("d_subtransient_time", 0.03, "Subtransient time of the d axis, T''d0"; POSITIVE...);
     seconds("q_subtransient_time", 0.05, "Subtransient time of the q axis, T''q0"; POSITIVE...);
     iron_settings();
     perunit("stator_resistance", 0.0, "Resistance of the stator"; NONNEGATIVE...);
     shaft_settings(); terminal_settings()]
end
function about(::Type{<:RoundRotorMachine})
    About("Machine with round rotor"; group = "Machines for grids",
        help = "A synchronous machine for steam and gas turbines: field and damper in the d axis, two windings in the q axis, and saturation of both axes. A machine of type GENROU, or GENROE with the power law, after the descriptions in its sources.",
        source = "$DYNAMICS; $GRIDKIT", symbol = "synchronous_machine")
end
function make(T::Type{<:RoundRotorMachine}, given...)
    p = named(T, given)
    s, l = p.subtransient_reactance, p.leakage_reactance
    rising(T, "d", l, s, p.d_transient_reactance, p.d_reactance)
    rising(T, "q", l, s, p.q_transient_reactance, p.q_reactance)
    curve = iron(T, p)
    v, i = terminal(p)
    inner = v + p.stator_resistance * i
    # The size of the flux does not depend on the angle of the rotor, so its saturation is known
    # before the angle.
    k = 1 +
        (p.q_reactance - l) / (p.d_reactance - l) * factor(curve, abs(inner + im * s * i))
    δ = angle(k * inner + im * (k * s + p.q_reactance - s) * i)
    (ed, eq), (id, iq) = rotoraxes(reim(inner + im * s * i)..., δ), rotoraxes(reim(i)..., δ)
    q1 = eq + (p.d_transient_reactance - s) * id
    d1 = ed - (p.q_transient_reactance - s) * iq
    # angle, speed, transient voltages (q, d), fluxes of the dampers (d, q)
    return T(given...,
        [δ, 0.0, q1, d1, q1 - (p.d_transient_reactance - l) * id,
            d1 + (p.q_transient_reactance - l) * iq], curve)
end
function impedance(b::RoundRotorMachine)
    return b.stator_resistance, b.subtransient_reactance, b.subtransient_reactance
end
"Share of the transient voltage in the subtransient one."
function share(b, transient)
    (b.subtransient_reactance - b.leakage_reactance) /
    (transient - b.leakage_reactance)
end
function behind(b::RoundRotorMachine, x)
    d, q = share(b, b.d_transient_reactance), share(b, b.q_transient_reactance)
    return q * x[4] + (1 - q) * x[6], d * x[3] + (1 - d) * x[5]
end
"What a winding of the rotor needs without the iron: a + b i, from transient voltage and damper flux."
function demand(x, x1, x2, l, voltage, flux)
    pull = (x - x1) * (x1 - x2) / (x1 - l)^2
    return voltage + pull * (voltage - flux), x - x1 - pull * (x1 - l)
end
function fieldcurrent(b::RoundRotorMachine, x)
    ed, eq = behind(b, x)
    a, slope = demand(b.d_reactance, b.d_transient_reactance, b.subtransient_reactance,
        b.leakage_reactance, x[3], x[5])
    return a + factor(b.curve, hypot(ed, eq)) * eq, slope
end
function windings!(dx, b::RoundRotorMachine, x, id, iq, field)
    l = b.leakage_reactance
    ed, eq = behind(b, x)
    a, slope = fieldcurrent(b, x)
    dx[3] = (field - a - slope * id) / b.d_transient_time
    a, slope = demand(b.q_reactance, b.q_transient_reactance, b.subtransient_reactance, l,
        x[4], x[6])
    more = (b.q_reactance - l) / (b.d_reactance - l) * factor(b.curve, hypot(ed, eq)) * ed
    dx[4] = (slope * iq - a - more) / b.q_transient_time
    dx[5] = (x[3] - x[5] - (b.d_transient_reactance - l) * id) / b.d_subtransient_time
    dx[6] = (x[4] - x[6] + (b.q_transient_reactance - l) * iq) / b.q_subtransient_time
    return nothing
end
condition_count(::RoundRotorMachine) = 0

# ---------------------------------------------------------------- salient poles

"Machine with salient poles: field and damper in the d axis, a damper in the q axis."
struct SalientPoleMachine <: GridMachine
    d_reactance::Float64
    q_reactance::Float64
    d_transient_reactance::Float64
    subtransient_reactance::Float64
    q_subtransient_reactance::Float64
    leakage_reactance::Float64
    d_transient_time::Float64
    d_subtransient_time::Float64
    q_subtransient_time::Float64
    saturation::String
    factor_10::Float64
    factor_12::Float64
    stator_resistance::Float64
    inertia::Float64
    damping::Float64
    frequency::Float64
    mechanical_input::String
    voltage_with_speed::Bool
    start_voltage::Float64
    start_angle::Float64
    start_active_power::Float64
    start_reactive_power::Float64
    start::Vector{Float64}
    curve::Saturation
end
function settings(::Type{<:SalientPoleMachine})
    [perunit("d_reactance", 1.1, "Synchronous reactance of the d axis, xd"; POSITIVE...);
     perunit("q_reactance", 0.7, "Synchronous reactance of the q axis, xq"; POSITIVE...);
     perunit("d_transient_reactance", 0.3, "Transient reactance of the d axis, x'd"; POSITIVE...);
     perunit("subtransient_reactance", 0.2, "Subtransient reactance of the d axis, x''d"; POSITIVE...);
     perunit("q_subtransient_reactance", 0.2, "Subtransient reactance of the q axis, x''q"; POSITIVE...);
     perunit("leakage_reactance", 0.12, "Leakage reactance of the stator, xl"; POSITIVE...);
     seconds("d_transient_time", 6.0, "Transient time of the d axis with an open stator, T'd0"; POSITIVE...);
     seconds("d_subtransient_time", 0.04, "Subtransient time of the d axis, T''d0"; POSITIVE...);
     seconds("q_subtransient_time", 0.06, "Subtransient time of the q axis, T''q0"; POSITIVE...);
     iron_settings();
     perunit("stator_resistance", 0.0, "Resistance of the stator"; NONNEGATIVE...);
     shaft_settings(); terminal_settings()]
end
function about(::Type{<:SalientPoleMachine})
    About("Machine with salient poles"; group = "Machines for grids",
        help = "A synchronous machine for water turbines: field and damper in the d axis, a damper in the q axis, and saturation of the d axis. A machine of type GENSAL, or GENSAE with the power law, after the descriptions in its sources.",
        source = "$DYNAMICS; $GRIDKIT, where both subtransient reactances are equal",
        symbol = "synchronous_machine")
end
function make(T::Type{<:SalientPoleMachine}, given...)
    p = named(T, given)
    rising(T, "d", p.leakage_reactance, p.subtransient_reactance, p.d_transient_reactance,
        p.d_reactance)
    p.leakage_reactance < p.q_subtransient_reactance <= p.q_reactance ||
        refuse(T,
            "in the q axis, the subtransient reactance has to lie between the leakage and the synchronous one.")
    v, i = terminal(p)
    δ = angle(v + complex(p.stator_resistance, p.q_reactance) * i)
    (vd, vq), (id, iq) = rotoraxes(reim(v)..., δ), rotoraxes(reim(i)..., δ)
    eq = vq + p.stator_resistance * iq + p.d_transient_reactance * id
    # angle, speed, transient voltage, flux of the damper in d, subtransient voltage of the d axis
    return T(given...,
        [δ, 0.0, eq, eq - (p.d_transient_reactance - p.leakage_reactance) * id,
            (p.q_reactance - p.q_subtransient_reactance) * iq], iron(T, p))
end
function impedance(b::SalientPoleMachine)
    return b.stator_resistance, b.subtransient_reactance, b.q_subtransient_reactance
end
function behind(b::SalientPoleMachine, x)
    d = share(b, b.d_transient_reactance)
    return x[5], d * x[3] + (1 - d) * x[4]
end
function fieldcurrent(b::SalientPoleMachine, x)
    a, slope = demand(b.d_reactance, b.d_transient_reactance, b.subtransient_reactance,
        b.leakage_reactance, x[3], x[4])
    return a + factor(b.curve, x[3]) * x[3], slope
end
function windings!(dx, b::SalientPoleMachine, x, id, iq, field)
    a, slope = fieldcurrent(b, x)
    dx[3] = (field - a - slope * id) / b.d_transient_time
    dx[4] = (x[3] - x[4] - (b.d_transient_reactance - b.leakage_reactance) * id) /
            b.d_subtransient_time
    dx[5] = ((b.q_reactance - b.q_subtransient_reactance) * iq - x[5]) /
            b.q_subtransient_time
    return nothing
end
condition_count(::SalientPoleMachine) = 0

# ---------------------------------------------------------------- measurements

"What can be measured at a machine for grid studies."
struct GridMachineMeter <: SignalBlock end
function about(::Type{<:GridMachineMeter})
    About("Meter of a grid machine"; group = "Machines for grids",
        help = "Finds the values that need both the machine and the network, such as power, terminal voltage and field current. Exciters read them. It fits every machine for grid studies.",
        source = "$DYNAMICS; $GRIDKIT", symbol = "meter")
end
inports(::GridMachineMeter) = [rotor_port(), stator_port()]
function outports(::GridMachineMeter)
    [
        Port("field_current"; unit = "pu",
            help = "Field current. One gives the rated voltage without load and saturation"),
        Port("terminal_voltage"; unit = "pu", help = "Voltage at the terminals"),
        Port("current"; unit = "pu", help = "Stator current"),
        Port("active_power"; unit = "pu", help = "Active power out of the machine"),
        Port("reactive_power"; unit = "pu", help = "Reactive power out of the machine"),
        Port("active_current"; unit = "pu", help = "Part of the current in phase with the voltage"),
        Port("reactive_current"; unit = "pu",
            help = "Part of the current that lags by a quarter period"),
        Port("load_angle"; unit = "rad", help = "From the terminal voltage to the q axis of the rotor")]
end
function outputs!(y, ::GridMachineMeter, x, z, u, t)
    rotor, (vr, vi, ir, ii, s) = u[1], (u[2][1], u[2][2], u[2][3], u[2][4], u[2][5])
    id, _ = rotoraxes(ir, ii, rotor[3])
    v = hypot(vr, vi)
    p, q = vr * ir + vi * ii, vi * ir - vr * ii
    y[1][] = wholefield(rotor[4], rotor[5], rotor[6], s, id)
    y[2][], y[3][], y[4][], y[5][] = v, hypot(ir, ii), p, q
    # without voltage there is no phase to compare with
    y[6][], y[7][] = v > 0 ? (p / v, q / v) : (zero(v), zero(v))
    y[8][] = v > 0 ? wrap(rotor[3] - atan(vi, vr)) : zero(v)
    return nothing
end
