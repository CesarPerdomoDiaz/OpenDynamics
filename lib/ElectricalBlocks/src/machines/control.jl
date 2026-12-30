# Sampled controllers: what they share, the current controller, the speed controller and the
# limiter for a voltage vector.
#
# A controller says what one sample does: `sample(b, z, u)` gives its next states and its
# outputs, both as plain tuples. The interface functions follow from that. If the controller needs
# a period to calculate, its outputs wait in the discrete state until the next sample. This
# delay is a setting that everyone can see, and it is off unless asked for.

"A controller that reads its inputs at exact, regular instants and holds its outputs in between."
abstract type Controller <: SignalBlock end
function sample end
"The states at the start, without the outputs that wait."
memory(::Controller) = Float64[]
"Does the controller need a period to calculate?"
late(::Controller) = false

period(b) = 1 / b.sampling_frequency
sample_time(b::Controller) = inv(rationalize(Int, b.sampling_frequency))
function initial_discrete(b::Controller)
    late(b) ?
    [memory(b); zeros(sum(p -> prod(p.size), outports(b)))] :
    memory(b)
end
feedthrough(b::Controller) = fill(!late(b), length(inports(b)))
spread!(::Tuple{}, values, k) = nothing
function spread!(y::Tuple, values, k)
    for i in eachindex(y[1])
        y[1][i] = values[k + i]
    end
    return spread!(Base.tail(y), values, k + length(y[1]))
end
function outputs!(y, b::Controller, x, z, u, t)
    late(b) ? spread!(y, z, length(z) - sum(length, y)) : spread!(y, sample(b, z, u)[2], 0)
    return nothing
end
function update!(znext, b::Controller, x, z, u, t)
    states, values = sample(b, z, u)
    for i in eachindex(states)
        znext[i] = states[i]
    end
    if late(b)
        for i in eachindex(values)
            znext[length(states) + i] = values[i]
        end
    end
    return nothing
end

function sampling(default)
    Setting("sampling_frequency", :number, default; unit = "Hz", smallest = 1e-3,
        largest = 1e9, help = "How often per second the controller reads its inputs")
end
const DELAY = Setting("calculation_delay", :flag, false;
    help = "The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate")
const BANDWIDTH = Setting("bandwidth", :number, 1000.0; unit = "rad/s", POSITIVE...,
    help = "How fast the currents follow: the error falls by the factor e in the time 1/bandwidth. With calculation delay, more than a quarter of the sampling frequency makes them overshoot")
const VOLTAGE_LIMIT = Setting("voltage_limit", :number, 1.0; smallest = 0.0,
    largest = 2 / ROOT3,
    help = "Longest voltage vector, 1 for half the supply. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547")
const FEEDFORWARD = Setting("feedforward", :flag, true;
    help = "Add the voltages that the turning field induces, so that d and q do not disturb each other")
const PRIORITY = Setting("priority", :choice, "none"; options = ["none", "d", "q"],
    help = "What is kept if the voltage vector is too long. None: its direction. d or q: that part, as far as possible")
const CURRENT_LIMIT = Setting("current_limit", :number, 50.0; unit = "A", POSITIVE...,
    help = "Longest current vector: the peak value of one phase")
function control_pole_pairs(default)
    Setting("pole_pairs", :whole, default; smallest = 1.0,
        help = "Pairs of poles, if angle and speed are those of the shaft. 1 if they are electrical")
end

const SUPPLY = Port("supply_voltage"; unit = "V",
    help = "Voltage between the two rails of the inverter")
const WANTED_CURRENTS = Port("current_reference"; size = (2,), unit = "A",
    help = "Wanted currents d and q")
const WANTED_TORQUE = Port("torque_reference"; unit = "N*m", help = "Wanted torque")
const REFERENCE = Port("reference"; size = (3,),
    help = "Wanted voltage of each phase for a modulator, 1 for half the supply")
const VOLTAGE_DQ = Port("voltage"; size = (2,), unit = "V", help = "Wanted voltages d and q, limited")

# ---------------------------------------------------------------- the voltage limit

"The vector `(d, q)`, no longer than `most`."
function shorten(d, q, most, priority)
    size = hypot(d, q)
    size <= most && return (d, q)
    if priority == "d"
        d = clamp(d, -most, most)
        return (d, copysign(sqrt(max(most^2 - d^2, 0.0)), q))
    elseif priority == "q"
        q = clamp(q, -most, most)
        return (copysign(sqrt(max(most^2 - q^2, 0.0)), d), q)
    end
    return (d * most / size, q * most / size)
end
"The longest voltage vector that the inverter can give."
longest(limit, supply) = limit * max(supply, 0.0) / 2

"Shortens a voltage vector that is too long for the inverter."
struct VoltageLimiter <: SignalBlock
    voltage_limit::Float64
    priority::String
end
settings(::Type{<:VoltageLimiter}) = [VOLTAGE_LIMIT, PRIORITY]
function about(::Type{<:VoltageLimiter})
    About("Voltage limiter"; group = "Control",
        help = "Shortens a voltage vector d, q that is longer than the inverter can give. Either its direction is kept, or one of its two parts.",
        source = "Geometry of a circle. Its radius for each kind of modulation: D. G. Holmes, T. A. Lipo, Pulse Width Modulation for Power Converters, 2003, chapters 5 and 6",
        symbol = "voltagelimiter")
end
function inports(::VoltageLimiter)
    [Port("voltage"; size = (2,), unit = "V", help = "Voltages d and q"), SUPPLY]
end
function outports(::VoltageLimiter)
    [VOLTAGE_DQ, Port("limited"; help = "1 while the vector is too long, else 0")]
end
function outputs!(y, b::VoltageLimiter, x, z, u, t)
    d, q = u[1][1], u[1][2]
    most = longest(b.voltage_limit, u[2][])
    y[1] .= shorten(d, q, most, b.priority)
    y[2][] = hypot(d, q) > most
    return nothing
end

# ---------------------------------------------------------------- currents d and q

"""
The regulator of two currents. Without a turning field and without delay, a winding with a
resistance and an inductance then follows a step exactly as `1 - exp(-bandwidth * k * period)`.
"""
struct CurrentLoop
    period::Float64
    late::Bool
    L_d::Float64
    L_q::Float64
    gain_d::Float64          # volt per ampere
    gain_q::Float64
    share_d::Float64         # what the integral takes over in one period
    share_q::Float64
    voltage_limit::Float64
    priority::String
    feedforward::Bool
end
function CurrentLoop(b, L_d, L_q)
    T, R = period(b), b.resistance
    # A voltage v held for the time T changes the current of a coil to a i + (1 - a)/R v, with
    # a = exp(-R T/L). The integral cancels a, the gain sets what is left of an error.
    left(L) = R > 0 ? -expm1(-R * T / L) : 0.0
    response(L) = R > 0 ? left(L) / R : T / L
    follow = -expm1(-b.bandwidth * T)
    return CurrentLoop(
        T, late(b), L_d, L_q, follow / response(L_d), follow / response(L_q),
        left(L_d), left(L_q), b.voltage_limit, b.priority, b.feedforward)
end
"""
One sample. `integral` are the two integrals in volt, `angle` and `speed` belong to the axes and
are electrical, `flux` is the flux linkage in d that does not come from the current. Returns the
next integrals, the voltages d and q, and the three references.
"""
function regulate(c::CurrentLoop, integral, wanted, i, angle, speed, flux, supply)
    e_d, e_q = wanted[1] - i[1], wanted[2] - i[2]
    f_d = c.feedforward ? -speed * c.L_q * i[2] : 0.0
    f_q = c.feedforward ? speed * (c.L_d * i[1] + flux) : 0.0
    raw_d = c.gain_d * e_d + integral[1] + f_d
    raw_q = c.gain_q * e_q + integral[2] + f_q
    d, q = shorten(raw_d, raw_q, longest(c.voltage_limit, supply), c.priority)
    # The integral gets the error that would have asked for exactly this voltage. While the
    # voltage is limited it so settles at a value that fits, and the limit is left at once.
    next = (integral[1] + c.share_d * (c.gain_d * e_d + d - raw_d),
        integral[2] + c.share_q * (c.gain_q * e_q + q - raw_q))
    # The inverter holds the voltage for one period, while the axes go on turning. It has the
    # right direction in the middle of the period in which it acts.
    ahead = angle + speed * c.period * (c.late ? 1.5 : 0.5)
    half = supply > 0 ? 2 / supply : 0.0
    return next, (d, q), unclarke(unpark(half * d, half * q, ahead)...)
end
"Currents d and q from those of the phases."
turned(i, angle) = park(clarke(i[1], i[2], i[3])[1:2]..., angle)

"""
Makes the currents d and q of a machine follow their references, with voltages that an inverter
can give.
"""
struct CurrentController <: Controller
    resistance::Float64
    inductance_d::Float64
    inductance_q::Float64
    magnet_flux::Float64
    flux_input::Bool
    pole_pairs::Int
    bandwidth::Float64
    voltage_limit::Float64
    priority::String
    feedforward::Bool
    sampling_frequency::Float64
    calculation_delay::Bool
end
late(b::CurrentController) = b.calculation_delay
function settings(::Type{<:CurrentController})
    [resistance(0.05), inductance("inductance_d", "d", 0.5e-3),
        inductance("inductance_q", "q", 1e-3),
        Setting("magnet_flux", :number, 0.1; unit = "V*s", NONNEGATIVE...,
            help = "Flux linkage in d that does not come from the current d"),
        Setting("flux_input", :flag, false;
            help = "Read this flux linkage from an input instead, for machines in which it changes"),
        control_pole_pairs(4), BANDWIDTH, VOLTAGE_LIMIT, PRIORITY, FEEDFORWARD,
        sampling(10e3), DELAY]
end
const HARNEFORS = "L. Harnefors, H.-P. Nee, Model-Based Current Control of AC Machines Using the Internal Model Control Method, IEEE Transactions on Industry Applications 34 (1998), pages 133-141, here with the exact sampled model of a winding"
const HANUS = "Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739"
function about(::Type{<:CurrentController})
    About("Current controller"; group = "Control",
        help = "Two regulators for the currents d and q of a machine, with the voltages that couple them. For an induction machine use the leakage inductance seen from the stator, a flux input of rotor flux times mutual by rotor inductance, and the angle and speed of the flux.",
        source = "$HARNEFORS. $HANUS", symbol = "currentcontroller")
end
function inports(b::CurrentController)
    ports = [WANTED_CURRENTS, TERMINAL_CURRENT, SHAFT_ANGLE, SHAFT_SPEED, SUPPLY]
    b.flux_input && push!(ports,
        Port("flux"; unit = "V*s",
            help = "Flux linkage in d that does not come from the current d"))
    return ports
end
outports(::CurrentController) = [REFERENCE, VOLTAGE_DQ]
memory(::CurrentController) = zeros(2)
function sample(b::CurrentController, z, u)
    angle, speed = b.pole_pairs * u[3][], b.pole_pairs * u[4][]
    flux = b.flux_input ? u[end][] : b.magnet_flux
    loop = CurrentLoop(b, b.inductance_d, b.inductance_q)
    next, v, m = regulate(loop, (z[1], z[2]), (u[1][1], u[1][2]), turned(u[2], angle),
        angle, speed, flux, u[5][])
    return next, (m..., v...)
end

# ---------------------------------------------------------------- speed

"Asks for the torque that brings a shaft to a wanted speed and keeps it there."
struct SpeedController <: Controller
    proportional_gain::Float64
    integral_time::Float64
    torque_limit::Float64
    sampling_frequency::Float64
end
function settings(::Type{<:SpeedController})
    [
        Setting("proportional_gain", :number, 0.5; unit = "N*m*s/rad", POSITIVE...,
            help = "Torque per error of the speed. The inertia times this many radians per second is the bandwidth"),
        Setting("integral_time", :number, 0.1; unit = "s", POSITIVE...,
            help = "In this time the integral adds as much torque as the proportional part gives for a steady error"),
        Setting("torque_limit", :number, 50.0; unit = "N*m", POSITIVE...,
            help = "Largest torque in both directions"),
        sampling(1e3)]
end
function about(::Type{<:SpeedController})
    About("Speed controller"; group = "Control",
        help = "A sampled regulator with a proportional and an integral part and a limit on the torque.",
        source = "K. J. Åström, B. Wittenmark, Computer-Controlled Systems, on digital PID controllers. $HANUS",
        symbol = "speedcontroller")
end
function inports(::SpeedController)
    [Port("speed_reference"; unit = "rad/s", help = "Wanted speed"), SHAFT_SPEED]
end
outports(::SpeedController) = [WANTED_TORQUE]
memory(::SpeedController) = zeros(1)
function sample(b::SpeedController, z, u)
    e = u[1][] - u[2][]
    raw = b.proportional_gain * e + z[1]
    torque = clamp(raw, -b.torque_limit, b.torque_limit)
    next = z[1] + period(b) / b.integral_time * (b.proportional_gain * e + torque - raw)
    return (next,), (torque,)
end
