# The induction motor for one phase, and its control when each of its two windings has a bridge.
#
# The stator has a main winding and an auxiliary one, a quarter of an electrical turn apart and
# with different numbers of turns. The auxiliary winding sits behind the main one, so that a
# current that comes earlier, as through a capacitor, turns the motor forward.
#
# With i_alpha = main current and i_beta = -ratio * auxiliary current, the rotor sees a machine
# with two equal phases: torque = p Lm/Lr (flux_alpha i_beta - flux_beta i_alpha).

const TWO_WINDINGS = [
    Setting("resistance", :number, 2.0; unit = "Ω", NONNEGATIVE...,
        help = "Resistance of the main winding"),
    Setting("auxiliary_resistance", :number, 8.0; unit = "Ω", NONNEGATIVE...,
        help = "Resistance of the auxiliary winding"),
    Setting("rotor_resistance", :number, 3.0; unit = "Ω", POSITIVE...,
        help = "Resistance of the rotor, referred to the main winding"),
    Setting("leakage_inductance", :number, 8e-3; unit = "H", POSITIVE...,
        help = "Leakage inductance of the main winding"),
    Setting("auxiliary_leakage_inductance", :number, 12e-3; unit = "H", POSITIVE...,
        help = "Leakage inductance of the auxiliary winding"),
    Setting("rotor_leakage_inductance", :number, 8e-3; unit = "H", POSITIVE...,
        help = "Leakage inductance of the rotor, referred to the main winding"),
    Setting("magnetising_inductance", :number, 0.2; unit = "H", POSITIVE...,
        help = "Main flux linkage of the main winding per magnetising current"),
    Setting("turns_ratio", :number, 1.3; POSITIVE...,
        help = "Effective turns of the auxiliary winding per turn of the main one")]
const DEHKORDI = "A. B. Dehkordi, A Single-Phase Induction Machine Model for Real-Time Digital Simulation, International Conference on Power Systems Transients 2015"

"Inductance of the main and of the auxiliary winding that remains beside the flux of the rotor."
function seen_leakages(b)
    shared = b.magnetising_inductance * b.rotor_leakage_inductance / rotor_inductance(b)
    return b.leakage_inductance + shared,
    b.auxiliary_leakage_inductance + b.turns_ratio^2 * shared
end

"The rotor of the motor for one phase, and the switch that opens at a certain speed."
struct TwoWindingRotor <: DueBlock
    rotor_resistance::Float64
    rotor_leakage_inductance::Float64
    magnetising_inductance::Float64
    turns_ratio::Float64
    pole_pairs::Int
    opening_speed::Float64
    closing_speed::Float64
    initial_speed::Float64
    initial_angle::Float64
end
const SWITCH_SPEEDS = [
    Setting("opening_speed", :number, 115.0; unit = "rad/s", POSITIVE...,
        help = "The centrifugal switch opens when the shaft turns faster, in either direction. The current then goes on to its next zero"),
    Setting("closing_speed", :number, 60.0; unit = "rad/s", NONNEGATIVE...,
        help = "It closes again when the shaft turns slower")]
function settings(::Type{TwoWindingRotor})
    [TWO_WINDINGS[[3, 6, 7, 8]]; pole_pairs(2); SWITCH_SPEEDS; ROTOR_SETTINGS[3:4]]
end
function about(::Type{TwoWindingRotor})
    About("Rotor of a motor for one phase"; group = "Machines",
        help = "Flux and torque of the rotor, and the centrifugal switch.", source = DEHKORDI,
        symbol = "induction")
end
function inports(::TwoWindingRotor)
    [SHAFT_SPEED, Port("main_current"; unit = "A", help = "Current of the main winding"),
        Port("auxiliary_current"; unit = "A", help = "Current of the auxiliary winding")]
end
function outports(::TwoWindingRotor)
    [
        Port("induced_voltage"; size = (2,), unit = "V",
            help = "Voltages that the flux of the rotor induces in the main and in the auxiliary winding"),
        ROTOR_TORQUE, Port("contact"; help = "1 while the centrifugal switch is closed"),
        ROTOR_ANGLE,
        Port("current"; unit = "A", help = "Current of both windings together")]
end
# States: rotor flux alpha and beta, angle, contact, and the sign of `DueBlock`.
function initial_continuous(b::TwoWindingRotor)
    [0.0, 0.0, b.initial_angle, abs(b.initial_speed) < b.opening_speed, 1.0]
end
"Rotor currents and rates of the rotor flux, for the currents of the stator seen by the rotor."
function induce(b::TwoWindingRotor, x, u)
    L, w = rotor_inductance(b), b.pole_pairs * u[1][]
    alpha, beta = u[2][], -b.turns_ratio * u[3][]
    rotor = (x[1] - b.magnetising_inductance * alpha) / L,
    (x[2] - b.magnetising_inductance * beta) / L
    rates = -b.rotor_resistance * rotor[1] - w * x[2],
    -b.rotor_resistance * rotor[2] + w * x[1]
    ratio = b.magnetising_inductance / L
    torque = b.pole_pairs * ratio * (x[1] * beta - x[2] * alpha)
    return rotor, rates, (ratio * rates[1], -b.turns_ratio * ratio * rates[2]), torque
end
function outputs!(y, b::TwoWindingRotor, x, z, u, t)
    _, _, induced, torque = induce(b, x, u)
    y[1] .= induced
    y[2][], y[3][], y[4][] = torque, tally(x[4]) == 1, x[3]
    y[5][] = u[2][] + u[3][]
    return nothing
end
function derivatives!(dx, b::TwoWindingRotor, x, z, u, t)
    _, rates, _, _ = induce(b, x, u)
    dx[1], dx[2], dx[3] = rates[1], rates[2], u[1][]
    dx[4] = dx[5] = 0
    return nothing
end
function is_due(b::TwoWindingRotor, x, z, u, t)
    speed = abs(u[1][])
    return tally(x[4]) == 1 ? speed > b.opening_speed : speed < b.closing_speed
end
handle!(x, ::TwoWindingRotor, z, u, t) = (x[4] = tally(x[4]) == 1 ? 0 : 1; nothing)
function balance(b::TwoWindingRotor, x, z, u, t)
    rotor, _, e, torque = induce(b, x, u)
    return (; supplied = e[1] * u[2][] + e[2] * u[3][] - torque * u[1][],
        lost = b.rotor_resistance * (rotor[1]^2 + rotor[2]^2),
        stored = (x[1]^2 + x[2]^2) / 2rotor_inductance(b))
end

"An induction motor for one phase, with a main and an auxiliary winding and what starts it."
struct SinglePhaseInductionMotor <: Motor
    start::String
    resistance::Float64
    auxiliary_resistance::Float64
    rotor_resistance::Float64
    leakage_inductance::Float64
    auxiliary_leakage_inductance::Float64
    rotor_leakage_inductance::Float64
    magnetising_inductance::Float64
    turns_ratio::Float64
    start_capacitance::Float64
    run_capacitance::Float64
    opening_speed::Float64
    closing_speed::Float64
    pole_pairs::Int
    inertia::Float64
    viscous_friction::Float64
    initial_speed::Float64
    initial_angle::Float64
end
function settings(::Type{<:SinglePhaseInductionMotor})
    [Setting("start", :choice, "start capacitor";
         options = ["start capacitor", "run capacitor", "both capacitors", "split phase",
             "separate windings"],
         help = "What feeds the auxiliary winding. Start capacitor: through a capacitor until the centrifugal switch opens. Run capacitor: always through another one. Both: the first one beside the second at the start. Split phase: directly, until the switch opens. Separate windings: each has terminals of its own, for a converter");
     TWO_WINDINGS;
     Setting("start_capacitance", :number, 100e-6; unit = "F", POSITIVE...,
         help = "Capacitor for the start");
     Setting("run_capacitance", :number, 20e-6; unit = "F", POSITIVE...,
         help = "Capacitor that stays connected");
     SWITCH_SPEEDS; pole_pairs(2); ROTOR_SETTINGS]
end
function make(T::Type{<:SinglePhaseInductionMotor}, given...)
    b = T(given...)
    b.closing_speed < b.opening_speed ||
        refuse(T, "the switch has to close at a lower speed than it opens.")
    return b
end
function about(::Type{<:SinglePhaseInductionMotor})
    About("Induction motor for one phase"; group = "Motors",
        help = "An asynchronous motor with a main and an auxiliary winding, a cage, capacitors and a centrifugal switch. Without the auxiliary winding it has no torque at rest. Saturation and iron loss are left out.",
        source = "$DEHKORDI. Here with the flux of the rotor as a voltage behind the leakage inductances",
        symbol = "single_phase_induction")
end
separate(b::SinglePhaseInductionMotor) = b.start == "separate windings"
function terminals(b::SinglePhaseInductionMotor)
    separate(b) ? ["main_p", "main_n", "auxiliary_p", "auxiliary_n", "shaft"] :
    ["a", "n", "shaft"]
end
function assembly(b::SinglePhaseInductionMotor)
    q = Assembly(b)
    main, auxiliary = seen_leakages(b)
    from, to = 1, 2
    if separate(b)
        from, to = 3, 4
    else
        from = node!(q)
        if b.start in ("run capacitor", "both capacitors")
            add!(q, Circuits.capacitor("run_capacitor", 1, from, b.run_capacitance))
        end
        if b.start != "run capacitor"
            m = from
            if b.start != "split phase"
                m = node!(q)
                add!(q, Circuits.capacitor("start_capacitor", m, from, b.start_capacitance))
            end
            until_zero!(q, 1, m, 0.0; gate = 4, name = "contact_")
        end
    end
    winding!(q, "main", 1, 2, b.resistance, main, 1)
    winding!(q, "auxiliary", from, to, b.auxiliary_resistance, auxiliary, 2)
    return rotor!(q, b, 3)
end
function measures(b::SinglePhaseInductionMotor)
    ["main_current" => (at(b, "main"), :i, "Current of the main winding"),
        "auxiliary_current" => (at(b, "auxiliary"), :i, "Current of the auxiliary winding"),
        speed_of(b)]
end
function behaviour(b::SinglePhaseInductionMotor)
    TwoWindingRotor(
        b.rotor_resistance, b.rotor_leakage_inductance, b.magnetising_inductance,
        b.turns_ratio, b.pole_pairs, b.opening_speed, b.closing_speed, b.initial_speed,
        b.initial_angle)
end

# ---------------------------------------------------------------- control

const TWO_CURRENTS = Port("current"; size = (2,), unit = "A",
    help = "Currents of the main and of the auxiliary winding")
const TWO_REFERENCES = Port("reference"; size = (2,),
    help = "Wanted voltages of the main and of the auxiliary winding, 1 for the whole supply, for a full bridge at each")
const ONE_PHASE_FLUX = [
    Setting("rated_flux", :number, 0.8; unit = "V*s", POSITIVE...,
        help = "Flux linkage that is kept, largest value, referred to the main winding"),
    LEAST_FLUX, CURRENT_LIMIT]
"The currents as the rotor sees them, as one complex number."
seen_by_rotor(b, i) = complex(i[1], -b.turns_ratio * i[2])

"""
What the controllers find at a sample from currents and speed: the memory of the observer, the
rotor flux and the speed of the field.
"""
function observe_two(b, z, i, speed)
    mutual, rotor = b.magnetising_inductance, rotor_inductance(b)
    now, w = seen_by_rotor(b, i), b.pole_pairs * speed
    flux = complex(z[1], z[2])
    z[6] > 0.5 && (flux = rotor_flux_after(flux, complex(z[3], z[4]), now, mutual,
        rotor / b.rotor_resistance, (z[5] + w) / 2, period(b)))
    size = abs(flux)
    across = size == 0 ? 0.0 : imag(conj(flux) * now) / size
    field = w + b.rotor_resistance * mutual / rotor * across / max(size, b.least_flux)
    return (real(flux), imag(flux), real(now), imag(now), w, 1.0), now, flux, field
end

"""
Field-oriented control of an induction motor for one phase whose two windings have a full bridge
each.
"""
struct SinglePhaseInductionControl <: SampledBlock
    resistance::Float64
    auxiliary_resistance::Float64
    rotor_resistance::Float64
    leakage_inductance::Float64
    auxiliary_leakage_inductance::Float64
    rotor_leakage_inductance::Float64
    magnetising_inductance::Float64
    turns_ratio::Float64
    pole_pairs::Int
    rated_flux::Float64
    least_flux::Float64
    current_limit::Float64
    bandwidth::Float64
    sampling_frequency::Float64
    calculation_delay::Bool
end
function settings(::Type{<:SinglePhaseInductionControl})
    [TWO_WINDINGS; pole_pairs(2); ONE_PHASE_FLUX; BANDWIDTH; sampling(10e3); DELAY]
end
function about(::Type{<:SinglePhaseInductionControl})
    About("Control of an induction motor for one phase"; group = "Control",
        help = "Field-oriented control of a motor with a main and an auxiliary winding, each at a full bridge. The torque is steady although the windings differ, because the currents are controlled so that the rotor sees a machine with two equal phases.",
        source = "Machine: $DEHKORDI. $NOVOTNY, cited from memory. The voltages for one period are derived here from the exact sampled model of each winding",
        symbol = "field_oriented_control")
end
inports(::SinglePhaseInductionControl) = [WANTED_TORQUE, TWO_CURRENTS, SHAFT_SPEED, SUPPLY]
function outports(::SinglePhaseInductionControl)
    [TWO_REFERENCES, WANTED_CURRENTS,
        Port("flux"; unit = "V*s", help = "Size of the rotor flux that the observer finds")]
end
memory(::SinglePhaseInductionControl) = zeros(6)
function sample(b::SinglePhaseInductionControl, z, u)
    T, supply = period(b), max(u[4][], 0.0)
    seen, now, flux, w = observe_two(b, z, u[2], u[3][])
    size, ratio = abs(flux), b.magnetising_inductance / rotor_inductance(b)
    d = min(b.rated_flux / b.magnetising_inductance, b.current_limit)
    most = sqrt(b.current_limit^2 - d^2)
    q = clamp(u[1][] / (b.pole_pairs * ratio * max(size, b.least_flux)), -most, most)
    axis = size > 0 ? flux / size : complex(1.0)
    # in axes that turn with the field, a part of the error is taken away in each period
    turn = cis(w * T)
    next = turn * (now - expm1(-b.bandwidth * T) * (complex(d, q) * axis - now))
    # the voltage that the flux of the rotor induces, in the middle of the period
    v = u[3][] * b.pole_pairs
    rate = complex(-b.rotor_resistance / rotor_inductance(b), v) * flux +
           b.rotor_resistance * ratio * now
    e = ratio * rate * cis(w * T / 2)
    if late(b)
        # one period later, everything has turned by the same angle
        next, now, e = next * turn, now * turn, e * turn
    end
    main, auxiliary = seen_leakages(b)
    v_main = held_voltage(T, b.resistance, main, real(now), real(next)) + real(e)
    k = -b.turns_ratio
    v_auxiliary = held_voltage(
        T, b.auxiliary_resistance, auxiliary, imag(now) / k, imag(next) / k) +
                  k * imag(e)
    part(v) = supply > 0 ? clamp(v / supply, -1.0, 1.0) : 0.0
    return seen, (part(v_main), part(v_auxiliary), d, q, size)
end
"The voltage that changes the current of a coil from i0 to i1 in the time T."
function held_voltage(T, R, L, i0, i1)
    left = -expm1(-R * T / L)
    return R > 0 ? R * i0 + R / left * (i1 - i0) : L / T * (i1 - i0)
end

"Direct torque control of an induction motor for one phase whose windings have a full bridge each."
struct SinglePhaseTorqueControl <: SampledBlock
    resistance::Float64
    auxiliary_resistance::Float64
    rotor_resistance::Float64
    leakage_inductance::Float64
    auxiliary_leakage_inductance::Float64
    rotor_leakage_inductance::Float64
    magnetising_inductance::Float64
    turns_ratio::Float64
    pole_pairs::Int
    rated_flux::Float64
    least_flux::Float64
    current_limit::Float64
    torque_band::Float64
    flux_band::Float64
    sampling_frequency::Float64
    calculation_delay::Bool
end
function settings(::Type{<:SinglePhaseTorqueControl})
    [TWO_WINDINGS; pole_pairs(2); ONE_PHASE_FLUX;
     Setting("torque_band", :number, 0.2; unit = "N*m", NONNEGATIVE...,
         help = "The valves act when the torque is this far from its reference");
     Setting("flux_band", :number, 0.01; unit = "V*s", NONNEGATIVE...,
         help = "The same for the flux linkage of the stator, referred to the main winding");
     sampling(40e3); DELAY]
end
function about(::Type{<:SinglePhaseTorqueControl})
    About("Direct torque control for one phase"; group = "Control",
        help = "Switches two full bridges directly so that torque and stator flux of a motor with a main and an auxiliary winding stay within bands. The ripple depends on the sampling frequency.",
        source = "Machine: $DEHKORDI. Principle: $DJAMILA. The table for four voltage directions and the limits of current and angle are derived here",
        symbol = "direct_torque_control")
end
inports(::SinglePhaseTorqueControl) = [WANTED_TORQUE, TWO_CURRENTS, SHAFT_SPEED]
function outports(::SinglePhaseTorqueControl)
    [Port("gates"; size = (8,),
         help = "Full bridge of the main winding, then that of the auxiliary one: upper and lower valve of a, upper and lower valve of b");
     TORQUE_OUTPUTS]
end
# After the observer: more flux (1) or less, more torque (1), less (-1) or the present one (0).
memory(::SinglePhaseTorqueControl) = zeros(8)
function sample(b::SinglePhaseTorqueControl, z, u)
    seen, now, rotor, _ = observe_two(b, z, u[2], u[3][])
    behind = b.magnetising_inductance / rotor_inductance(b) * rotor
    # flux linkages of the stator as the rotor sees them; each winding has a leakage of its own
    main, auxiliary = seen_leakages(b)
    beside = auxiliary / b.turns_ratio^2
    flux = behind + complex(main * real(now), beside * imag(now))
    torque = b.pole_pairs * imag(conj(behind) * now)
    # Half of the current limit squared is for the flux and half for the torque. The angle between
    # both fluxes stays below 45 degrees, where the torque of the steady state is largest.
    half = b.current_limit / sqrt(2)
    goal = min(b.rated_flux, abs(behind) + min(main, beside) * half)
    possible = b.pole_pairs * abs(behind) *
               min(half, b.rated_flux / sqrt(2) / max(main, beside))
    missing = goal - abs(flux)
    more = missing > b.flux_band ? 1.0 : missing < -b.flux_band ? 0.0 : z[7]
    e = clamp(u[1][], -possible, possible) - torque
    push = e > b.torque_band ? 1.0 : e < -b.torque_band ? -1.0 : e * z[8] > 0 ? z[8] : 0.0
    # The flux lies in one of four quarters, the first one around zero. Both bridges together give
    # voltages at 45, 135, 225 and 315 degrees, one alone those in between.
    quarter = pi / 2 * round(atan(imag(flux), real(flux)) / (pi / 2))
    if push == 0
        reach = missing > 2b.flux_band ? 1.0 : 0.0         # along the flux, to build it up
        v_main, v_beta = reach * round(cos(quarter)), reach * round(sin(quarter))
    else
        direction_ = quarter + push * (more > 0.5 ? pi / 4 : 3pi / 4)
        v_main, v_beta = sign(cos(direction_)), sign(sin(direction_))
    end
    # the auxiliary winding is wound the other way round for the rotor
    legs(v) = map(Float64, (v > 0, v <= 0, v < 0, v >= 0))
    return (seen..., more, push), (legs(v_main)..., legs(-v_beta)..., torque, abs(flux))
end
