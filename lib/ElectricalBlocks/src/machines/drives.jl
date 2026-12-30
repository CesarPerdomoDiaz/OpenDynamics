# Complete controllers for a machine at an inverter. They are made of the same pieces as the
# single blocks: the plan for the currents, the flux observer and the current regulator.

# ---------------------------------------------------------------- machines with magnets

"""
Makes a permanent-magnet or reluctance machine follow a torque: current references, current
controller and voltage limit in one block.
"""
struct SynchronousControl <: SampledBlock
    resistance::Float64
    inductance_d::Float64
    inductance_q::Float64
    magnet_flux::Float64
    pole_pairs::Int
    current_limit::Float64
    voltage_limit::Float64
    voltage_reserve::Float64
    bandwidth::Float64
    priority::String
    feedforward::Bool
    sampling_frequency::Float64
    calculation_delay::Bool
end
function settings(::Type{<:SynchronousControl})
    [MACHINE_DQ; pole_pairs(4); CURRENT_LIMIT; VOLTAGE_LIMIT; RESERVE; BANDWIDTH; PRIORITY;
     FEEDFORWARD; sampling(10e3); DELAY]
end
function make(T::Type{<:SynchronousControl}, given...)
    b = T(given...)
    check_torque(T, b.magnet_flux, b.inductance_d, b.inductance_q)
    return b
end
function about(::Type{<:SynchronousControl})
    About("Control of a synchronous machine"; group = "Control",
        help = "Field-oriented control of a permanent-magnet or reluctance machine. It follows a torque with the least current and weakens the field where the voltage runs out.",
        source = "$MORIMOTO. $HARNEFORS. $HANUS", symbol = "field_oriented_control")
end
function inports(::SynchronousControl)
    [WANTED_TORQUE, TERMINAL_CURRENT, SHAFT_ANGLE, SHAFT_SPEED, SUPPLY]
end
outports(::SynchronousControl) = [REFERENCE, WANTED_CURRENTS]
memory(::SynchronousControl) = zeros(2)
function sample(b::SynchronousControl, z, u)
    angle, speed, supply = b.pole_pairs * u[3][], b.pole_pairs * u[4][], u[5][]
    d, q, _ = plan(currentplan(b), u[1][], reach_of(b, supply, speed))
    loop = CurrentLoop(b, b.inductance_d, b.inductance_q)
    next, _, m = regulate(loop, (z[1], z[2]), (d, q), turned(u[2], angle), angle, speed,
        b.magnet_flux, supply)
    return next, (m..., d, q)
end

# ---------------------------------------------------------------- the flux of an induction machine

"""
The rotor flux in standing axes one period later, for a current that changes evenly from `i0`
to `i1`: the exact solution of d(flux)/dt = (-1/time + j speed) flux + mutual/time * i.
"""
function rotor_flux_after(flux, i0, i1, mutual, time, speed, period)
    s = complex(-1 / time, speed) * period
    first_, second = averages(s)
    return exp(s) * flux + mutual * period / time * (first_ * i0 + second * (i1 - i0))
end
"(exp(s) - 1)/s and (exp(s) - 1 - s)/s^2. For a small s these are differences of nearly equal numbers."
function averages(s)
    abs(s) > 1 && return (exp(s) - 1) / s, (exp(s) - 1 - s) / s^2
    first_, second, term = complex(0.0), complex(0.0), complex(1.0)
    for n in 1:20
        first_ += term / n
        second += term / (n * (n + 1))
        term *= s / n
    end
    return first_, second
end
"What the observer finds at a sample: the flux, its size, angle and speed, and the torque."
function observe(b, z, k, i, speed)
    mutual, rotor = b.magnetising_inductance, rotor_inductance(b)
    now = complex(clarke(i[1], i[2], i[3])[1:2]...)
    w = b.pole_pairs * speed
    flux = complex(z[k], z[k + 1])
    # between two samples the current changes evenly, and the speed is the mean of both
    z[k + 5] > 0.5 &&
        (flux = rotor_flux_after(flux, complex(z[k + 2], z[k + 3]), now, mutual,
            rotor / b.rotor_resistance, (z[k + 4] + w) / 2, period(b)))
    size, direction = abs(flux), atan(imag(flux), real(flux))
    across = size == 0 ? 0.0 : imag(conj(flux) * now) / size           # the current q
    slip = b.rotor_resistance * mutual / rotor * across / max(size, b.least_flux)
    next = (real(flux), imag(flux), real(now), imag(now), w, 1.0)
    return next, size, direction, w + slip, 1.5b.pole_pairs * mutual / rotor * size * across
end
rotor_inductance(b) = b.magnetising_inductance + b.rotor_leakage_inductance
const ROTOR_DATA = [
    Setting("rotor_resistance", :number, 0.8; unit = "Ω", POSITIVE...,
        help = "Resistance of one phase of the rotor, referred to the stator"),
    Setting("rotor_leakage_inductance", :number, 5e-3; unit = "H", POSITIVE...,
        help = "Leakage inductance of one phase of the rotor, referred to the stator"),
    Setting("magnetising_inductance", :number, 0.15; unit = "H", POSITIVE...,
        help = "Main flux linkage per magnetising current")]
const LEAST_FLUX = Setting("least_flux", :number, 0.05; unit = "V*s", POSITIVE...,
    help = "Without a flux the slip has no meaning. Below this value it is calculated as if there were this much")

"The rotor flux of an induction machine from its currents and its speed."
struct RotorFluxObserver <: SampledBlock
    rotor_resistance::Float64
    rotor_leakage_inductance::Float64
    magnetising_inductance::Float64
    pole_pairs::Int
    least_flux::Float64
    sampling_frequency::Float64
end
function settings(::Type{<:RotorFluxObserver})
    [ROTOR_DATA; pole_pairs(2); LEAST_FLUX; sampling(10e3)]
end
const NOVOTNY = "D. W. Novotny, T. A. Lipo, Vector Control and Dynamics of AC Drives, chapters on field orientation"
function about(::Type{<:RotorFluxObserver})
    About("Rotor flux observer"; group = "Control",
        help = "Size, angle and speed of the rotor flux of an induction machine, and its torque, from the measured currents and speed. It needs no voltage and works from standstill on. A wrong rotor resistance, as in a warm rotor, turns the angle.",
        source = "$NOVOTNY. The rotor equation is solved exactly for a current that changes evenly between two samples",
        symbol = "flux_observer")
end
inports(::RotorFluxObserver) = [TERMINAL_CURRENT, SHAFT_SPEED]
function outports(::RotorFluxObserver)
    [Port("flux"; unit = "V*s", help = "Size of the rotor flux, referred to the stator"),
        Port("angle"; unit = "rad", help = "Electrical angle of the flux against phase a, from -π to π"),
        Port("field_speed"; unit = "rad/s", help = "Electrical speed of the flux"),
        Port("torque"; unit = "N*m", help = "Torque on the rotor")]
end
# flux, current and speed at the last sample, and whether there was one
memory(::RotorFluxObserver) = zeros(6)
function sample(b::RotorFluxObserver, z, u)
    next, size, angle, speed, torque = observe(b, z, 1, u[1], u[2][])
    return next, (size, angle, speed, torque)
end

# ---------------------------------------------------------------- control of an induction machine

"""
Makes an induction machine follow a torque: flux observer, current references, current controller
and voltage limit in one block.
"""
struct InductionControl <: SampledBlock
    resistance::Float64
    rotor_resistance::Float64
    leakage_inductance::Float64
    rotor_leakage_inductance::Float64
    magnetising_inductance::Float64
    pole_pairs::Int
    rated_flux::Float64
    flux_choice::String
    flux_gain::Float64
    least_flux::Float64
    current_limit::Float64
    voltage_limit::Float64
    voltage_reserve::Float64
    bandwidth::Float64
    priority::String
    feedforward::Bool
    sampling_frequency::Float64
    calculation_delay::Bool
end
function settings(::Type{<:InductionControl})
    [resistance(1.0), ROTOR_DATA[1],
        Setting("leakage_inductance", :number, 5e-3; unit = "H", POSITIVE...,
            help = "Leakage inductance of one phase of the stator"),
        ROTOR_DATA[2], ROTOR_DATA[3], pole_pairs(2),
        Setting("rated_flux", :number, 0.9; unit = "V*s", POSITIVE...,
            help = "Largest rotor flux, peak value of one phase"),
        Setting(
            "flux_choice", :choice, "constant"; options = ["constant", "least current"],
            help = "Constant: the rated flux, for a quick torque. Least current: only as much flux as the torque needs. Both weaken the field where the voltage runs out"),
        Setting("flux_gain", :number, 4.0; NONNEGATIVE...,
            help = "Additional current d for a flux that is not yet as wanted, as a multiple of the missing magnetising current. It makes the flux faster by this factor plus one"),
        LEAST_FLUX, CURRENT_LIMIT, VOLTAGE_LIMIT, RESERVE, BANDWIDTH, PRIORITY, FEEDFORWARD,
        sampling(10e3), DELAY]
end
function about(::Type{<:InductionControl})
    About("Control of an induction machine"; group = "Control",
        help = "Field-oriented control along the rotor flux. It follows a torque and weakens the field where the voltage runs out. It relies on the data of the machine and leaves saturation out.",
        source = "$NOVOTNY. $HARNEFORS. $HANUS", symbol = "field_oriented_control")
end
inports(::InductionControl) = [WANTED_TORQUE, TERMINAL_CURRENT, SHAFT_SPEED, SUPPLY]
function outports(::InductionControl)
    [REFERENCE, WANTED_CURRENTS,
        Port("flux"; unit = "V*s", help = "Size of the rotor flux that the observer finds")]
end
memory(::InductionControl) = zeros(8)
"Leakage inductance of an induction machine seen from the stator."
function seen_leakage(b)
    b.leakage_inductance +
    b.magnetising_inductance * b.rotor_leakage_inductance / rotor_inductance(b)
end
"""
In the steady state the stator of an induction machine sees the whole inductance along the flux
and the leakage across it, as in a reluctance machine. So the same search finds its currents.
"""
function currentplan(b::InductionControl)
    CurrentPlan(0.0, b.leakage_inductance + b.magnetising_inductance, seen_leakage(b),
        1.5b.pole_pairs, b.current_limit, b.rated_flux / b.magnetising_inductance,
        b.flux_choice == "constant")
end
function sample(b::InductionControl, z, u)
    i, supply = u[2], u[4][]
    seen, size, angle, speed, _ = observe(b, z, 3, i, u[3][])
    steady_d, _, torque = plan(currentplan(b), u[1][], reach_of(b, supply, speed))
    # the flux lags behind the current d, so d leads and q follows the flux there is
    d = clamp(steady_d + b.flux_gain * (steady_d - size / b.magnetising_inductance), 0.0,
        b.current_limit)
    ratio = b.magnetising_inductance / rotor_inductance(b)
    most = sqrt(max(b.current_limit^2 - d^2, 0.0))
    q = clamp(torque / (1.5b.pole_pairs * ratio * max(size, b.least_flux)), -most, most)
    loop = CurrentLoop(b, seen_leakage(b), seen_leakage(b))
    next, _, m = regulate(
        loop, (z[1], z[2]), (d, q), turned(i, angle), angle, speed, ratio * size, supply)
    return (next..., seen...), (m..., d, q, size)
end

# ---------------------------------------------------------------- voltage and frequency

"""
Feeds a machine with a voltage that grows with its frequency, so that the flux stays about the
same. It measures nothing at the machine.
"""
struct ScalarControl <: SampledBlock
    rated_voltage::Float64
    rated_frequency::Float64
    boost_voltage::Float64
    ramp::Float64
    pole_pairs::Int
    voltage_limit::Float64
    sampling_frequency::Float64
end
function settings(::Type{<:ScalarControl})
    [
        Setting("rated_voltage", :number, 325.0; unit = "V", POSITIVE...,
            help = "Voltage at the rated frequency and above, peak value of one phase"),
        Setting("rated_frequency", :number, 50.0; unit = "Hz", POSITIVE...,
            help = "Up to here the voltage grows in proportion. Above, the field gets weaker"),
        Setting("boost_voltage", :number, 10.0; unit = "V", NONNEGATIVE...,
            help = "Voltage at standstill, for the resistance of the stator, peak value of one phase"),
        Setting("ramp", :number, 50.0; unit = "Hz/s", POSITIVE...,
            help = "Fastest change of the frequency"),
        pole_pairs(2), VOLTAGE_LIMIT, sampling(10e3)]
end
function make(T::Type{<:ScalarControl}, given...)
    b = T(given...)
    b.boost_voltage <= b.rated_voltage ||
        refuse(T, "the boost voltage is higher than the rated voltage.")
    return b
end
function about(::Type{<:ScalarControl})
    About("Voltage and frequency control"; group = "Control",
        help = "Feeds a machine with a voltage in proportion to its frequency. The shaft of an induction machine stays behind the wanted speed by the slip. A negative speed turns the field backwards.",
        source = "D. W. Novotny, T. A. Lipo, Vector Control and Dynamics of AC Drives, introduction to AC drives",
        symbol = "scalar_control")
end
function inports(::ScalarControl)
    [
        Port("speed_reference"; unit = "rad/s", help = "Wanted speed of the shaft, without slip"),
        SUPPLY]
end
function outports(::ScalarControl)
    [REFERENCE,
        Port("frequency"; unit = "Hz", help = "Frequency of the voltage, negative if it turns backwards")]
end
memory(::ScalarControl) = zeros(2)                # angle and frequency
function sample(b::ScalarControl, z, u)
    T, supply = period(b), u[2][]
    f = z[2] + clamp(b.pole_pairs * u[1][] / 2pi - z[2], -b.ramp * T, b.ramp * T)
    v = b.boost_voltage +
        (b.rated_voltage - b.boost_voltage) * min(abs(f) / b.rated_frequency, 1.0)
    v = min(v, longest(b.voltage_limit, supply))
    m = supply > 0 ? 2v / supply : 0.0
    # the direction that the vector has in the middle of the period in which it acts
    middle = z[1] + pi * f * T
    return (wrap(z[1] + 2pi * f * T), f),
    (unclarke(m * cos(middle), m * sin(middle))..., f)
end
