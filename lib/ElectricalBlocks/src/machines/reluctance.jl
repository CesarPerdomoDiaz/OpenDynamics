# Switched reluctance machines, their commutation and their current controllers.
#
# Each phase is a winding of its own. Its flux linkage depends on its current and on the position
# of the rotor, and it saturates. Everything follows from this one function: the current is its
# inverse, and the torque is the change of the coenergy, the integral of the flux linkage over
# the current, with the position.
#
# Positions of a phase are electrical angles: 0 where a pole of the rotor faces its poles, the
# aligned position, and -pi or pi where a gap does. A current between -pi and 0 pulls forward.

"The electrical angle of phase k, counted from its aligned position, from -pi to pi."
function phase_angle(rotor_poles, phases, k, angle)
    return wrap(rotor_poles * angle - 2pi * (k - 1) / phases)
end
const RELUCTANCE_PHASES = Setting("phases", :whole, 3; smallest = 1.0, largest = 8.0,
    help = "Number of phases")
const ROTOR_POLES = Setting("rotor_poles", :whole, 4; smallest = 2.0,
    help = "Poles of the rotor. Each phase pulls this many times in a turn")

"""
A machine whose rotor has only teeth: no magnets and no winding. Its phases are fed one after the
other.
"""
struct SwitchedReluctanceMachine <: SignalBlock
    phases::Int
    rotor_poles::Int
    resistance::Float64
    flux_from::String
    aligned_inductance::Float64
    unaligned_inductance::Float64
    saturation_flux::Float64
    table_current::Vector{Float64}
    table_angle::Vector{Float64}
    table_flux::Matrix{Float64}
    bends::Matrix{Float64}           # second derivatives of the table over the angle, by splines
end
# A synthetic table, from the formula with 60 mH, 8 mH and 0.5 V*s, rounded.
const TABLE_CURRENT = [2.0, 5.0, 10.0, 20.0]
const TABLE_ANGLE = [0.0, 0.7, 1.4, 2.1, 3.141592653589793]
const TABLE_FLUX = [round(0.5 * (1 - exp(-i * (0.034 + 0.026cos(q)) / 0.5)); digits = 4)
                    for i in TABLE_CURRENT, q in TABLE_ANGLE]
function settings(::Type{<:SwitchedReluctanceMachine})
    [RELUCTANCE_PHASES, ROTOR_POLES, resistance(0.5),
        Setting("flux_from", :choice, "formula"; options = ["formula", "table"],
            help = "Where the flux linkage comes from. The formula needs three numbers, the table measured or calculated points"),
        Setting("aligned_inductance", :number, 60e-3; unit = "H", POSITIVE...,
            help = "Formula: inductance for small currents where the poles face each other"),
        Setting("unaligned_inductance", :number, 8e-3; unit = "H", POSITIVE...,
            help = "Formula: inductance for small currents where a pole faces a gap"),
        Setting("saturation_flux", :number, 0.5; unit = "V*s", POSITIVE...,
            help = "Formula: flux linkage that a large current approaches"),
        Setting("table_current", :numbers, TABLE_CURRENT; unit = "A", POSITIVE...,
            help = "Table: currents of its rows, rising. Zero current means zero flux and has no row"),
        Setting("table_angle", :numbers, TABLE_ANGLE; unit = "rad", smallest = 0.0,
            largest = pi,
            help = "Table: electrical angles of its columns, rising, from 0 where the poles face each other to π. The other half is its mirror image"),
        Setting("table_flux", :table, TABLE_FLUX; unit = "V*s", NONNEGATIVE...,
            help = "Table: flux linkage for each current and angle. Straight lines between the currents, smooth curves over the angle. Beyond the last current it goes on straight")]
end
function SwitchedReluctanceMachine(phases, rotor_poles, resistance, flux_from, aligned,
        unaligned, saturation, current, angle, flux)
    T = SwitchedReluctanceMachine
    unaligned < aligned ||
        refuse(T, "the unaligned inductance is not smaller than the aligned one.")
    rising(v) = all(>(0), diff_of(v))
    size(flux) == (length(current), length(angle)) ||
        refuse(T,
            "the table has $(size(flux, 1)) rows and $(size(flux, 2)) columns, but there are $(length(current)) currents and $(length(angle)) angles.")
    length(angle) >= 2 && !isempty(current) && rising(current) && rising(angle) ||
        refuse(T, "currents and angles of the table have to rise from point to point.")
    angle[1] == 0 && angle[end] >= pi - 1e-6 ||
        refuse(T, "the angles of the table have to begin at 0 and end at π.")
    angle = [angle[1:(end - 1)]; Float64(pi)]
    bends = reduce(vcat, (spline(angle, flux[j, :])' for j in eachindex(current)))
    b = T(
        phases, rotor_poles, resistance, flux_from, aligned, unaligned, saturation, current,
        angle, flux, bends)
    for q in range(0, pi; length = 181)
        rows = [spline_value(b, j, q)[1] for j in eachindex(current)]
        rising([0.0; rows]) ||
            refuse(T,
                "at the angle $(round(q; digits = 2)) the flux linkage of the table does not rise with the current.")
    end
    return b
end
diff_of(v) = [v[k + 1] - v[k] for k in 1:(length(v) - 1)]
function about(::Type{<:SwitchedReluctanceMachine})
    About("Switched reluctance machine"; group = "Machines",
        help = "A machine with teeth on stator and rotor, whose phases are fed one after the other. Its flux saturates and comes from a formula or a table. The phases do not influence each other; iron loss is left out.",
        source = "Formula for the flux linkage: L. Wang, K. T. Lionel, P. Chen, L. Yang, Parameter Identification of Nonlinear Flux-Linkage Model for Switched Reluctance Motor, Journal of Engineering Science and Technology Review 17 (2024) 2. Tables, coenergy and torque: Š. Mašić, J. Žorda, S. Smaka, Computation of Static, Steady-state and Dynamic Characteristics of the Switched Reluctance Motor, Automatika 43 (2002) 3-4",
        symbol = "switched_reluctance")
end

# ---------------------------------------------------------------- the flux linkage of one phase

"Second derivatives of the smooth curve through the points, which is level at both ends."
function spline(x, y)
    n = length(x)
    h, slopes = diff_of(x), diff_of(y) ./ diff_of(x)
    main, side = zeros(n), copy(h)
    right = zeros(n)
    main[1], right[1] = 2h[1], 6slopes[1]
    main[n], right[n] = 2h[end], -6slopes[end]
    for k in 2:(n - 1)
        main[k], right[k] = 2(h[k - 1] + h[k]), 6(slopes[k] - slopes[k - 1])
    end
    for k in 2:n                                 # a system with three diagonals
        f = side[k - 1] / main[k - 1]
        main[k] -= f * side[k - 1]
        right[k] -= f * right[k - 1]
    end
    m = right
    m[n] /= main[n]
    for k in (n - 1):-1:1
        m[k] = (right[k] - side[k] * m[k + 1]) / main[k]
    end
    return m
end
"Row j of the table at the angle q from 0 to pi: flux linkage and its slope over the angle."
function spline_value(b, j, q)
    x = b.table_angle
    k = 1
    while k < length(x) - 1 && q > x[k + 1]
        k += 1
    end
    h = x[k + 1] - x[k]
    l, r = (x[k + 1] - q) / h, (q - x[k]) / h
    f0, f1, m0, m1 = b.table_flux[j, k], b.table_flux[j, k + 1], b.bends[j, k],
    b.bends[j, k + 1]
    value = l * f0 + r * f1 + ((l^3 - l) * m0 + (r^3 - r) * m1) * h^2 / 6
    slope = (f1 - f0) / h + ((1 - 3l^2) * m0 + (3r^2 - 1) * m1) * h / 6
    return value, slope
end

"Inductance for small currents by the formula, divided by the saturation flux, and its slope."
function formula_shape(b, q)
    mean_, swing = (b.aligned_inductance + b.unaligned_inductance) / 2,
    (b.aligned_inductance - b.unaligned_inductance) / 2
    return (mean_ + swing * cos(q)) / b.saturation_flux, -swing * sin(q) / b.saturation_flux
end
"""
From the flux linkage of a phase at the electrical angle q: its current, the coenergy, and the
slope of the coenergy over the angle, for a constant current.
"""
function phase_state(b::SwitchedReluctanceMachine, flux, q)
    side = flux < 0 ? -1.0 : 1.0
    # `side * flux` and not `abs(flux)`, which would have no slope at zero
    b.flux_from == "table" || return formula_state(b, side, side * flux, q)
    return table_state(b, side, side * flux, q)
end
function formula_state(b, side, flux, q)
    f, slope = formula_shape(b, q)
    # flux = S (1 - exp(-i f)). What would need an endless current is cut off just before.
    rest = 1 - min(flux / b.saturation_flux, 1 - 1e-12)
    i = -log(rest) / f
    coenergy = b.saturation_flux * (i - (1 - rest) / f)
    turn = b.saturation_flux * slope * ((1 - rest) / f - i * rest) / f
    return side * i, coenergy, turn
end
function table_state(b, side, flux, q)
    mirror = q < 0 ? -1.0 : 1.0
    x = min(abs(q), Float64(pi))
    n = length(b.table_current)
    i0, f0, s0 = 0.0, zero(flux), zero(flux)
    coenergy, turn = zero(flux), zero(flux)
    for j in 1:n
        i1 = b.table_current[j]
        f1, s1 = spline_value(b, j, x)
        if j == n || flux <= f1
            part = (flux - f0) / (f1 - f0)
            i = i0 + part * (i1 - i0)
            s = s0 + part * (s1 - s0)
            return side * i, coenergy + (f0 + flux) / 2 * (i - i0),
            mirror * (turn + (s0 + s) / 2 * (i - i0))
        end
        coenergy += (f0 + f1) / 2 * (i1 - i0)
        turn += (s0 + s1) / 2 * (i1 - i0)
        i0, f0, s0 = i1, f1, s1
    end
    return zero(flux), zero(flux), zero(flux)
end

# ---------------------------------------------------------------- the block

function inports(b::SwitchedReluctanceMachine)
    [Port("voltage"; size = (b.phases,), unit = "V", help = "Voltage of each phase"),
        SHAFT_ANGLE,
        SHAFT_SPEED]
end
function outports(b::SwitchedReluctanceMachine)
    [Port("current"; size = (b.phases,), unit = "A", help = "Current of each phase"),
        ROTOR_TORQUE,
        Port("flux"; size = (b.phases,), unit = "V*s", help = "Flux linkage of each phase")]
end
feedthrough(::SwitchedReluctanceMachine) = [false, true, false]
initial_continuous(b::SwitchedReluctanceMachine) = zeros(b.phases)
function outputs!(y, b::SwitchedReluctanceMachine, x, z, u, t)
    torque = zero(x[1])
    for k in 1:(b.phases)
        i, _, turn = phase_state(b, x[k], phase_angle(b.rotor_poles, b.phases, k, u[2][]))
        y[1][k], y[3][k] = i, x[k]
        torque += b.rotor_poles * turn
    end
    y[2][] = torque
    return nothing
end
function derivatives!(dx, b::SwitchedReluctanceMachine, x, z, u, t)
    for k in 1:(b.phases)
        i, _, _ = phase_state(b, x[k], phase_angle(b.rotor_poles, b.phases, k, u[2][]))
        dx[k] = u[1][k] - b.resistance * i
    end
    return nothing
end
function balance(b::SwitchedReluctanceMachine, x, z, u, t)
    supplied = lost = stored = 0.0
    for k in 1:(b.phases)
        i, coenergy, turn = phase_state(b, x[k], phase_angle(b.rotor_poles, b.phases, k, u[2][]))
        supplied += u[1][k] * i - b.rotor_poles * turn * u[3][]
        lost += b.resistance * i^2
        stored += x[k] * i - coenergy
    end
    return (; supplied, lost, stored)
end

# ---------------------------------------------------------------- commutation

"""
Says which phases of a switched reluctance machine should be fed at the present position.
"""
struct ReluctanceCommutation <: DueBlock
    phases::Int
    rotor_poles::Int
    turn_on::Float64
    turn_off::Float64
    largest_step::Float64
end
function settings(::Type{<:ReluctanceCommutation})
    [RELUCTANCE_PHASES, ROTOR_POLES,
        Setting("turn_on", :number, -2.8; unit = "rad", smallest = -2pi, largest = 0.0,
            help = "Electrical angle at which a phase is turned on, 0 for the aligned position and -π for the unaligned one. Early, where the inductance is small, the current rises quickly"),
        Setting("turn_off", :number, -0.8; unit = "rad", smallest = -pi, largest = pi,
            help = "Electrical angle at which it is turned off, so early that the current has ended before it brakes"),
        LONGEST_STEP]
end
function make(T::Type{<:ReluctanceCommutation}, given...)
    b = T(given...)
    0 < b.turn_off - b.turn_on < 2pi ||
        refuse(T, "a phase has to be turned off after it is turned on, and within one period.")
    return b
end
const MASIC = "Š. Mašić, J. Žorda, S. Smaka, Computation of Static, Steady-state and Dynamic Characteristics of the Switched Reluctance Motor, Automatika 43 (2002) 3-4"
function about(::Type{<:ReluctanceCommutation})
    About("Reluctance commutation"; group = "Control",
        help = "Turns the phases of a switched reluctance machine on and off at given angles. To brake, it uses the mirrored angles behind the aligned position.",
        source = "$MASIC, on the angles; the mirrored ones for braking follow from the symmetry of the machine",
        symbol = "reluctance_commutation")
end
function inports(::ReluctanceCommutation)
    [
        SHAFT_ANGLE, Port("drive"; help = "1 pulls forward, -1 backward, 0 turns all phases off")]
end
const ACTIVE = "1 for each phase that should be fed"
outports(b::ReluctanceCommutation) = [Port("active"; size = (b.phases,), help = ACTIVE)]
feedthrough(::ReluctanceCommutation) = [false, false]
# The first state holds the phases as the digits of a binary number.
initial_continuous(::ReluctanceCommutation) = [0.0, 1.0]
initial_discrete(::ReluctanceCommutation) = [0.0]
start!(x, z, ::ReluctanceCommutation, u, t) = (z[1] = t; nothing)
digit(number, k) = isodd(tally(number) >> (k - 1))
function wanted_phases(b::ReluctanceCommutation, u)
    drive, n = u[2][], 0
    abs(drive) > 0.5 || return 0
    for k in 1:(b.phases)
        q = phase_angle(b.rotor_poles, b.phases, k, u[1][])
        drive < 0 && (q = -q)
        mod(q - b.turn_on, 2pi) < b.turn_off - b.turn_on && (n += 1 << (k - 1))
    end
    return n
end
function outputs!(y, b::ReluctanceCommutation, x, z, u, t)
    foreach(k -> y[1][k] = digit(x[1], k), 1:(b.phases))
    return nothing
end
function is_due(b::ReluctanceCommutation, x, z, u, t)
    return t > z[1] && wanted_phases(b, u) != tally(x[1])
end
handle!(x, b::ReluctanceCommutation, z, u, t) = (x[1] = wanted_phases(b, u); nothing)
largest_step(b::ReluctanceCommutation) = limit_of(b)

# ---------------------------------------------------------------- current controllers

const RELUCTANCE_CHOPPING = Setting("chopping", :choice, "one valve";
    options = ["one valve", "both valves"],
    help = "What happens while the current is large enough. One valve: the current goes on through the other one and a diode, with little ripple. Both valves: it goes back to the supply")
function active_port(b)
    Port("active"; size = (b.phases,), help = "Phases that should be fed, from the commutation")
end
function phase_currents(b)
    Port("current"; size = (b.phases,), unit = "A", help = "Measured current of each phase")
end
function bridge_gates(b)
    Port("gates"; size = (2b.phases,),
        help = "Phase by phase: the valve from p to a, the valve from b to n of an asymmetric half bridge")
end

"Keeps the current of each active phase within a band, by switching its half bridge."
struct ReluctanceHysteresisControl <: DueBlock
    phases::Int
    band::Float64
    chopping::String
end
function settings(::Type{<:ReluctanceHysteresisControl})
    [RELUCTANCE_PHASES,
        Setting("band", :number, 0.5; unit = "A", POSITIVE...,
            help = "The valves switch when the current is this far from its reference"),
        RELUCTANCE_CHOPPING]
end
function about(::Type{<:ReluctanceHysteresisControl})
    About("Reluctance hysteresis control"; group = "Control",
        help = "Switches the asymmetric half bridge of each active phase of a switched reluctance machine so that its current stays near the reference. A phase that is no longer active is switched off with both valves, and its current ends quickly.",
        source = "$MASIC, on the current limited by chopping", symbol = "hysteresis")
end
function inports(b::ReluctanceHysteresisControl)
    [WANTED_CURRENT, phase_currents(b), active_port(b)]
end
outports(b::ReluctanceHysteresisControl) = [bridge_gates(b)]
feedthrough(::ReluctanceHysteresisControl) = [false, false, true]
# The first state holds, as digits, which phases get the full voltage while they are active.
initial_continuous(b::ReluctanceHysteresisControl) = [2.0^b.phases - 1, 1.0]
initial_discrete(::ReluctanceHysteresisControl) = [0.0]
start!(x, z, ::ReluctanceHysteresisControl, u, t) = (z[1] = t; nothing)
function raising(b::ReluctanceHysteresisControl, x, u)
    n = 0
    for k in 1:(b.phases)
        e = u[1][] - u[2][k]
        up = e > b.band || !(e < -b.band) && digit(x[1], k)
        up && (n += 1 << (k - 1))
    end
    return n
end
function outputs!(y, b::ReluctanceHysteresisControl, x, z, u, t)
    for k in 1:(b.phases)
        active, up = u[3][k] > 0.5, digit(x[1], k)
        y[1][2k - 1] = active && up
        y[1][2k] = active && (up || b.chopping == "one valve")
    end
    return nothing
end
function is_due(b::ReluctanceHysteresisControl, x, z, u, t)
    t > z[1] && raising(b, x, u) != tally(x[1])
end
handle!(x, b::ReluctanceHysteresisControl, z, u, t) = (x[1] = raising(b, x, u); nothing)

"Regulates the current of each active phase through the duty cycle of its half bridge."
struct ReluctanceCurrentController <: SampledBlock
    phases::Int
    resistance::Float64
    inductance::Float64
    bandwidth::Float64
    chopping::String
    sampling_frequency::Float64
    calculation_delay::Bool
end
function settings(::Type{<:ReluctanceCurrentController})
    [RELUCTANCE_PHASES, resistance(0.5),
        Setting("inductance", :number, 8e-3; unit = "H", POSITIVE...,
            help = "Smallest inductance of a phase, the unaligned one. Where the real one is larger, the current follows more slowly, and never too fast"),
        BANDWIDTH, RELUCTANCE_CHOPPING, sampling(10e3), DELAY]
end
function about(::Type{<:ReluctanceCurrentController})
    About("Reluctance current controller"; group = "Control",
        help = "A sampled regulator for each phase of a switched reluctance machine. It gives duty cycles for the pulses of the asymmetric half bridges. The regulator of a phase that is not active starts anew.",
        source = REGULATOR, symbol = "current_controller")
end
function inports(b::ReluctanceCurrentController)
    [WANTED_CURRENT, phase_currents(b), active_port(b), SUPPLY]
end
function outports(b::ReluctanceCurrentController)
    [Port("duty"; size = (b.phases,), help = "Duty cycle of each phase, 0 to 1")]
end
# The number of phases is a setting, so this block works in place and not with tuples. Its states
# are the integrals and, with a period to calculate, the duty cycles that wait.
initial_discrete(b::ReluctanceCurrentController) = zeros(b.phases * (late(b) ? 2 : 1))
"The next integral and the duty cycle of phase k."
function regulate_phase(b::ReluctanceCurrentController, z, u, k)
    top = max(u[4][], 0.0)
    u[3][k] > 0.5 && top > 0 || return (0.0, 0.0)
    gain, share = first_order(period(b), b.resistance, b.inductance, b.bandwidth)
    both = b.chopping == "both valves"
    next, v = regulate_one(
        gain, share, z[k], u[1][] - u[2][k], 0.0, both ? -top : 0.0, top)
    return next, both ? (1 + v / top) / 2 : v / top
end
function outputs!(y, b::ReluctanceCurrentController, x, z, u, t)
    for k in 1:(b.phases)
        y[1][k] = late(b) ? z[b.phases + k] : regulate_phase(b, z, u, k)[2]
    end
    return nothing
end
function update!(znext, b::ReluctanceCurrentController, x, z, u, t)
    for k in 1:(b.phases)
        next, duty = regulate_phase(b, z, u, k)
        znext[k] = next
        late(b) && (znext[b.phases + k] = duty)
    end
    return nothing
end

"The pulses for the asymmetric half bridges of all phases, with edges that are known in advance."
struct ReluctancePulses <: SignalBlock
    phases::Int
    frequency::Float64
    chopping::String
end
function settings(::Type{<:ReluctancePulses})
    [RELUCTANCE_PHASES,
        Setting("frequency", :number, 10e3; unit = "Hz",
            POSITIVE..., help = "Pulses per second"),
        RELUCTANCE_CHOPPING]
end
function about(::Type{<:ReluctancePulses})
    About("Reluctance pulses"; group = "Pulses",
        help = "Turns the duty cycles of all phases of a switched reluctance machine into the gates of its asymmetric half bridges. A duty cycle is read once in each period, but a phase that is no longer active is switched off at once.",
        source = "The pulses are those of the pulse-width modulator. Both kinds of chopping: $MASIC, on asymmetric half bridges",
        symbol = "pulses")
end
function inports(b::ReluctancePulses)
    [
        Port("duty"; size = (b.phases,), help = "Duty cycle of each phase, 0 to 1"), active_port(b)]
end
outports(b::ReluctancePulses) = [bridge_gates(b)]
feedthrough(::ReluctancePulses) = [false, true]
# Four states for each phase, those of the pulse-width modulator, which does the work.
single(b::ReluctancePulses) = PulseWidthModulator(b.frequency, 0.0, "centre")
own(x, k) = view(x, (4k - 3):(4k))
"One element of an array as the value of a port."
struct Element{V}
    values::V
    k::Int
end
Base.getindex(e::Element) = e.values[e.k]
initial_continuous(b::ReluctancePulses) = repeat(initial_continuous(single(b)), b.phases)
initial_discrete(::ReluctancePulses) = [0.0]
function start!(x, z, b::ReluctancePulses, u, t)
    foreach(k -> start!(own(x, k), z, single(b), u, t), 1:(b.phases))
    return nothing
end
function outputs!(y, b::ReluctancePulses, x, z, u, t)
    for k in 1:(b.phases)
        active, pulse = u[2][k] > 0.5, tally(x[4k]) == 1
        y[1][2k - 1] = active && pulse
        y[1][2k] = active && (pulse || b.chopping == "one valve")
    end
    return nothing
end
condition_count(b::ReluctancePulses) = b.phases
function conditions!(on, b::ReluctancePulses, x, z, u, t)
    for k in 1:(b.phases)
        conditions!(view(on, k:k), single(b), own(x, k), z, (Element(u[1], k),), t)
    end
    return nothing
end
function next_edge(b::ReluctancePulses, x, z, u, t)
    e = Inf
    for k in 1:(b.phases)
        e = min(e, next_edge(single(b), own(x, k), z, (Element(u[1], k),), t))
    end
    return e
end
function event!(x, b::ReluctancePulses, k, on, z, u, t)
    event!(own(x, k), single(b), 1, on, z, (Element(u[1], k),), t)
    return nothing
end
