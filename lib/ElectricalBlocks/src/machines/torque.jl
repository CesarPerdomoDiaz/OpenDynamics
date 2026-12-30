# Direct torque control of an induction machine. Both blocks here find the flux of the stator from
# the currents and the speed, and move it with the voltage, because the voltage of a period moves
# the flux linkage by voltage times period.
#
# The current is (stator flux - ratio * rotor flux) / leakage, with the leakage seen from the
# stator and the ratio of mutual and rotor inductance. So the torque follows from the angle
# between both fluxes, and a limit on the current is a limit on their distance.

const TORQUE_MACHINE = [
    resistance(1.0), ROTOR_DATA[1],
    Setting("leakage_inductance", :number, 5e-3; unit = "H", POSITIVE...,
        help = "Leakage inductance of one phase of the stator"),
    ROTOR_DATA[2], ROTOR_DATA[3], pole_pairs(2),
    Setting("rated_flux", :number, 0.9; unit = "V*s", POSITIVE...,
        help = "Flux linkage of the stator that is kept, peak value of one phase"),
    LEAST_FLUX, CURRENT_LIMIT,
    Setting("torque_limit", :number, 50.0; unit = "N*m", POSITIVE...,
        help = "Largest torque in both directions")]
const TORQUE_OUTPUTS = [
    Port("torque"; unit = "N*m", help = "Torque, as the controller finds it"),
    Port("flux"; unit = "V*s", help = "Flux linkage of the stator, as the controller finds it")]
const DJAMILA = "C. Djamila, M. Yahia, Direct Torque Control Strategies of Induction Machine: Comparative Studies, in: Direct Torque Control Strategies of Electrical Machines, IntechOpen 2020, DOI 10.5772/intechopen.90199"
const CURRENT_MODEL = "The flux is found from currents and speed, as in the rotor flux observer"

"""
What both controllers find at a sample: the memory of the observer, the current, the flux linkage
of the stator, the part of it that comes from the rotor, the speed of the field and the torque.
"""
function observe_stator(b, z, i, speed)
    seen, size, angle, w, _ = observe(b, z, 1, i, speed)
    now = complex(clarke(i[1], i[2], i[3])[1:2]...)
    behind = b.magnetising_inductance / rotor_inductance(b) * size * cis(angle)
    flux = behind + seen_leakage(b) * now
    return seen, now, flux, behind, w, 1.5b.pole_pairs * imag(conj(flux) * now)
end
"The flux linkage that is wanted: the rated one, or as much as the voltage allows."
function wanted_flux(b, limit, supply, w, now)
    return min(b.rated_flux, reach_of(
        limit, supply, b.voltage_reserve, b.resistance * abs(now), w))
end
"""
Where the flux linkage of the stator should be, for a wanted torque. `behind` is the part of it
that comes from the rotor, and `size` the wanted length.

torque = 3/2 p / leakage * size * |behind| * sin(angle between both). In the steady state the
largest torque belongs to 45 degrees, so the angle never goes further. The distance between both
is the current, which has its limit. While the rotor has little flux, the torque is therefore
smaller than wanted, and the flux is built up first.
"""
function goal_flux(b, torque, size, behind)
    leakage, rotor = seen_leakage(b), max(abs(behind), b.least_flux)
    asked = clamp(torque, -b.torque_limit, b.torque_limit)
    s = size > 0 ? asked * leakage / (1.5b.pole_pairs * rotor * size) : 0.0
    s = clamp(s, -sqrt(0.5), sqrt(0.5))
    direction = abs(behind) > 0 ? behind / abs(behind) : complex(1.0)
    ahead = size * complex(sqrt(1 - s^2), s) * direction - behind
    distance, reach = abs(ahead), leakage * b.current_limit
    return behind + (distance > reach ? reach / distance : 1.0) * ahead
end

"""
Direct torque control with a table: at each sample it turns on that one of the eight positions of
the inverter which brings torque and flux back into their bands.
"""
struct DirectTorqueControl <: SampledBlock
    resistance::Float64
    rotor_resistance::Float64
    leakage_inductance::Float64
    rotor_leakage_inductance::Float64
    magnetising_inductance::Float64
    pole_pairs::Int
    rated_flux::Float64
    least_flux::Float64
    current_limit::Float64
    torque_limit::Float64
    torque_band::Float64
    flux_band::Float64
    voltage_reserve::Float64
    sampling_frequency::Float64
    calculation_delay::Bool
end
function settings(::Type{<:DirectTorqueControl})
    [TORQUE_MACHINE;
     Setting("torque_band", :number, 0.5; unit = "N*m", NONNEGATIVE...,
         help = "The valves act when the torque is this far from its reference. Decisions fall at samples only, so it goes beyond by what it changes in one period");
     Setting("flux_band", :number, 0.01; unit = "V*s", NONNEGATIVE...,
         help = "The same for the flux linkage of the stator");
     RESERVE; sampling(40e3); DELAY]
end
function about(::Type{<:DirectTorqueControl})
    About("Direct torque control"; group = "Control",
        help = "Switches the valves of an inverter directly so that torque and stator flux of an induction machine stay within bands. The torque reacts at once, but it has a ripple that depends on the sampling frequency.",
        source = "$DJAMILA, with the table of Takahashi and Noguchi. The zero vector is the one that switches fewer valves. Added here: the limits of current and angle, and a vector along the flux, which the table lacks, to build up a flux that is too small by twice its band while the torque is right. $CURRENT_MODEL",
        symbol = "direct_torque_control")
end
inports(::DirectTorqueControl) = [WANTED_TORQUE, TERMINAL_CURRENT, SHAFT_SPEED, SUPPLY]
outports(::DirectTorqueControl) = [SIX_GATES; TORQUE_OUTPUTS]

# After the observer: is more flux wanted, more (1), less (-1) or the present torque (0), and the
# number of the last vector. Vector n points to (n - 1) * 60 degrees, 0 and 7 are the zero ones.
memory(::DirectTorqueControl) = zeros(9)
const UPPER_VALVES = ((0.0, 0.0, 0.0), (1.0, 0.0, 0.0), (1.0, 1.0, 0.0), (0.0, 1.0, 0.0),
    (0.0, 1.0, 1.0), (0.0, 0.0, 1.0), (1.0, 0.0, 1.0), (1.0, 1.0, 1.0))
function sample(b::DirectTorqueControl, z, u)
    supply = u[4][]
    seen, now, flux, behind, w, torque = observe_stator(b, z, u[2], u[3][])
    goal = goal_flux(b, u[1][], wanted_flux(b, 2 / ROOT3, supply, w, now), behind)
    missing = abs(goal) - abs(flux)
    more = missing > b.flux_band ? 1.0 : missing < -b.flux_band ? 0.0 : z[7]
    e = 1.5b.pole_pairs / seen_leakage(b) * imag(conj(behind) * goal) - torque
    push = e > b.torque_band ? 1.0 : e < -b.torque_band ? -1.0 : e * z[8] > 0 ? z[8] : 0.0
    sector = mod(round(Int, atan(imag(flux), real(flux)) / (pi / 3)), 6)
    if push == 0 && missing > 2b.flux_band
        vector = sector + 1
    elseif push == 0
        vector = sum(UPPER_VALVES[Int(z[9]) + 1]) > 1.5 ? 7 : 0
    else
        vector = mod(sector + Int(push) * (more > 0.5 ? 1 : 2), 6) + 1
    end
    a, b_, c = UPPER_VALVES[vector + 1]
    return (seen..., more, push, Float64(vector)),
    (a, 1 - a, b_, 1 - b_, c, 1 - c, torque, abs(flux))
end

"""
Direct torque control with space vectors: it calculates the voltage that moves the flux of the
stator to where the torque is right, and leaves the pulses to a modulator.
"""
struct DirectTorqueVectorControl <: SampledBlock
    resistance::Float64
    rotor_resistance::Float64
    leakage_inductance::Float64
    rotor_leakage_inductance::Float64
    magnetising_inductance::Float64
    pole_pairs::Int
    rated_flux::Float64
    least_flux::Float64
    current_limit::Float64
    torque_limit::Float64
    bandwidth::Float64
    voltage_limit::Float64
    voltage_reserve::Float64
    sampling_frequency::Float64
    calculation_delay::Bool
end
function settings(::Type{<:DirectTorqueVectorControl})
    [TORQUE_MACHINE;
     Setting("bandwidth", :number, 1500.0; unit = "rad/s", POSITIVE...,
         help = "How fast the flux moves to where it should be. With calculation delay, more than a quarter of the sampling frequency makes it overshoot");
     VOLTAGE_LIMIT; RESERVE; sampling(10e3); DELAY]
end
function about(::Type{<:DirectTorqueVectorControl})
    About("Direct torque control with space vectors"; group = "Control",
        help = "Controls torque and stator flux of an induction machine through a modulator, with pulses of a constant frequency and little ripple. It has no regulators to tune and relies on the data of the machine.",
        source = "Torque from the angle between both fluxes: $DJAMILA. The voltage for one period is derived here. $CURRENT_MODEL",
        symbol = "direct_torque_control")
end
function inports(::DirectTorqueVectorControl)
    [WANTED_TORQUE, TERMINAL_CURRENT, SHAFT_SPEED, SUPPLY]
end
outports(::DirectTorqueVectorControl) = [REFERENCE; TORQUE_OUTPUTS]
memory(::DirectTorqueVectorControl) = zeros(6)
function sample(b::DirectTorqueVectorControl, z, u)
    T, supply = period(b), u[4][]
    seen, now, flux, behind, w, torque = observe_stator(b, z, u[2], u[3][])
    wanted = wanted_flux(b, b.voltage_limit, supply, w, now)
    goal = goal_flux(b, u[1][], wanted, behind)
    # In axes that turn with the field, a part of the distance is covered in each period.
    turn = cis(w * T)
    next = turn * (flux - expm1(-b.bandwidth * T) * (goal - flux))
    v = (next - flux) / T + b.resistance * now * cis(w * T / 2)
    late(b) && (v *= turn)
    x, y = shorten(real(v), imag(v), longest(b.voltage_limit, supply), "none")
    half = supply > 0 ? 2 / supply : 0.0
    return seen, (unclarke(half * x, half * y)..., torque, abs(flux))
end
