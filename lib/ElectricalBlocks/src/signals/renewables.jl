# Wind turbines, the search for the best operating point, islands, and converters that form a grid.

# ---------------------------------------------------------------- wind

"The rotor of a wind turbine: its torque from the wind, its speed and the angle of its blades."
struct WindTurbine <: SignalBlock
    radius::Float64
    air_density::Float64
end
function settings(::Type{<:WindTurbine})
    [
        Setting("radius", :number, 40.0; unit = "m",
            help = "Length of a blade with half of the hub",
            POSITIVE...),
        Setting("air_density", :number, 1.225; unit = "kg/m³", help = "Density of the air",
            POSITIVE...)]
end
function about(::Type{<:WindTurbine})
    About("Wind turbine"; group = "Machines",
        help = "Torque and power of the rotor of a wind turbine. The power coefficient depends on the tip speed ratio and on the pitch of the blades; its best value is 0.438 at a ratio of 6.3 without pitch. A formula for turbines in general, not for a certain one. Below a ratio of 1 it does not hold, and the torque stays as it is there.",
        source = "A. Al Ameri, A. Ounissa, C. Nichita, A. Djamal, Power Loss Analysis for Wind Power Grid Integration Based on Weibull Distribution, Energies 10 (2017) 463, equations 1 to 4, with the pitch in degrees and the denominator 1 + pitch³",
        symbol = "wind_turbine")
end
function inports(::WindTurbine)
    [Port("wind_speed"; unit = "m/s", help = "Speed of the wind"),
        Port("speed"; unit = "rad/s", help = "Speed of the rotor"),
        Port("pitch"; unit = "rad", help = "Pitch of the blades. Larger values take less power")]
end
function outports(::WindTurbine)
    [Port("torque"; unit = "N*m", help = "Torque that drives the shaft"),
        Port("power"; unit = "W", help = "Power given to the shaft"),
        Port("power_coefficient"; help = "Part of the power of the wind that is taken"),
        Port("tip_speed_ratio"; help = "Speed of the tips over speed of the wind")]
end
"Power coefficient for a tip speed ratio and a pitch in degrees."
function power_coefficient(ratio, pitch)
    i = 1 / (ratio + 0.08pitch) - 0.035 / (1 + pitch^3)
    return 0.22 * (116i - 0.4pitch - 5) * exp(-12.5i)
end
function outputs!(y, b::WindTurbine, x, z, u, t)
    wind, speed, pitch = u[1][], u[2][], max(u[3][], 0.0) * (180 / pi)
    if wind <= 0
        foreach(v -> v[] = 0, y)
        return nothing
    end
    ratio = b.radius * speed / wind
    held = max(ratio, 1.0)
    torque = b.air_density * pi * b.radius^3 * wind^2 / 2 * power_coefficient(held, pitch) /
             held
    y[1][], y[2][], y[4][] = torque, torque * speed, ratio
    y[3][] = torque * speed / (b.air_density * pi * b.radius^2 * wind^3 / 2)
    return nothing
end

"Holds the speed of a wind turbine in strong wind by turning its blades."
struct PitchController <: SampledBlock
    rated_speed::Float64
    inertia::Float64
    sensitivity::Float64
    doubling_pitch::Float64
    natural_frequency::Float64
    damping::Float64
    smallest_pitch::Float64
    largest_pitch::Float64
    largest_rate::Float64
    sampling_frequency::Float64
    function PitchController(speed, J, S, doubling, w, d, low, high, rate, f)
        low < high ||
            refuse(PitchController, "\"largest_pitch\" has to be above \"smallest_pitch\".")
        return new(speed, J, S, doubling, w, d, low, high, rate, f)
    end
end
function settings(::Type{<:PitchController})
    [
        Setting("rated_speed", :number, 1.9; unit = "rad/s", POSITIVE...,
            help = "Speed of the rotor that is held"),
        Setting("inertia", :number, 6e6; unit = "kg*m^2", POSITIVE...,
            help = "Inertia of rotor and generator, seen from the rotor"),
        Setting("sensitivity", :number, 3.3e6; unit = "W", POSITIVE...,
            help = "By how much the power falls for each radian of pitch, at rated speed and power and at the smallest pitch"),
        Setting("doubling_pitch", :number, 0.2; unit = "rad", POSITIVE...,
            help = "Pitch at which this sensitivity has doubled. The controller gets weaker in the same measure"),
        Setting("natural_frequency", :number, 0.6; unit = "rad/s", POSITIVE...,
            help = "How fast the loop is"),
        Setting("damping", :number, 0.7; POSITIVE...,
            help = "Damping of the loop, 1 for no oscillation"),
        Setting("smallest_pitch", :number, 0.0; unit = "rad", NONNEGATIVE...,
            help = "Pitch in weak wind, where the turbine takes the most power"),
        Setting("largest_pitch", :number, 1.5; unit = "rad", POSITIVE...,
            help = "Pitch at which the blades stand in the wind"),
        Setting("largest_rate", :number, 0.14; unit = "rad/s", POSITIVE...,
            help = "How fast the blades can turn"),
        sampling(100.0)]
end
function about(::Type{<:PitchController})
    About("Pitch controller"; group = "Controllers",
        help = "Turns the blades of a wind turbine so that the rotor keeps its rated speed in strong wind. In weak wind the blades stay at the smallest pitch, and the generator has to control the speed. The gains follow from natural frequency and damping, for a generator with constant torque.",
        source = "D. S. Zalkind and others, Constrained Power Reference Control for Wind Turbines, arXiv 2107.10213, section 4.1: a controller with a proportional and an integral part whose gain falls with the pitch. The gains follow here from the balance of power at the shaft",
        symbol = "pitch_controller")
end
inports(::PitchController) = [Port("speed"; unit = "rad/s", help = "Speed of the rotor")]
function outports(::PitchController)
    [Port("pitch"; unit = "rad", help = "Wanted pitch of the blades")]
end
memory(b::PitchController) = [b.smallest_pitch, b.smallest_pitch]     # the integral, and the last pitch
function sample(b::PitchController, z, u)
    T, base = period(b), b.inertia * b.rated_speed / b.sensitivity
    # J speed d(speed)/dt = -sensitivity * pitch, so the loop is s^2 + 2 d w s + w^2
    error_ = (u[1][] - b.rated_speed) / (1 + z[2] / b.doubling_pitch)
    direct = 2b.damping * b.natural_frequency * base * error_
    raw = direct + z[1]
    step = b.largest_rate * T
    pitch = clamp(clamp(raw, b.smallest_pitch, b.largest_pitch), z[2] - step, z[2] + step)
    # The integral is a pitch itself. It stays between the limits and does not go on while the
    # blades cannot follow. In weak wind it so rests at the smallest pitch, and the blades begin to
    # turn only at the rated speed.
    push = T * b.natural_frequency^2 * base * error_
    (raw - pitch) * push > 0 && (push = zero(push))
    return (clamp(z[1] + push, b.smallest_pitch, b.largest_pitch), pitch), (pitch,)
end

# ---------------------------------------------------------------- the best operating point

"Finds the voltage at which a source gives the most power."
struct PowerTracker <: SampledBlock
    method::String
    start_voltage::Float64
    step::Float64
    interval::Float64
    tolerance::Float64
    lowest_voltage::Float64
    highest_voltage::Float64
    sampling_frequency::Float64
    function PowerTracker(method, start, step, interval, tolerance, low, high, f)
        low <= start <= high ||
            refuse(PowerTracker, "\"start_voltage\" lies outside the limits.")
        interval * f >= 4 ||
            refuse(PowerTracker, "\"interval\" has to last for at least four samples.")
        return new(method, start, step, interval, tolerance, low, high, f)
    end
end
function settings(::Type{<:PowerTracker})
    volts(name, default, help) = Setting(
        name, :number, default; unit = "V", help, NONNEGATIVE...)
    [
        Setting("method", :choice, "perturb and observe";
            options = ["perturb and observe", "incremental conductance"],
            help = "Perturb and observe: goes on as long as the power rises, and swings around the best point. Incremental conductance: compares the change of the current with the current itself, which tells the side of the best point, and rests when it has passed it"),
        volts("start_voltage", 300.0, "Voltage at which the search begins, a little below that without a load"),
        Setting(
            "step", :number, 4.0; unit = "V", POSITIVE..., help = "Step of the voltage"),
        Setting("interval", :number, 0.02; unit = "s", POSITIVE...,
            help = "Time between two steps. Voltage and current count in its second half"),
        Setting("tolerance", :number, 0.02; NONNEGATIVE...,
            help = "Incremental conductance: it rests until the current has changed by this part"),
        volts("lowest_voltage", 0.0, "The search does not go below"),
        volts("highest_voltage", 1000.0, "The search does not go above"), sampling(10e3)]
end
function about(::Type{<:PowerTracker})
    About("Power tracker"; group = "Controllers",
        help = "Finds the voltage at which solar cells give the most power and asks for it. A converter with a control of its input voltage has to follow within half an interval.",
        source = "Perturb and observe: S. Fahad and others, arXiv 2004.14106 (2020). Incremental conductance: E. Kim, M. Warner, I. Bhattacharya, Adaptive Step Size Incremental Conductance Based Maximum Power Point Tracking (MPPT), arXiv 2011.07649, here with a fixed step and a rest within one step of the best point",
        symbol = "power_tracker")
end
function inports(::PowerTracker)
    [Port("voltage"; unit = "V", help = "Voltage of the source"),
        Port("current"; unit = "A", help = "Current out of the source")]
end
function outports(::PowerTracker)
    [Port("voltage_reference"; unit = "V", help = "Voltage that the converter should set"),
        Port("power"; unit = "W", help = "Mean power of the last interval, 0 before the first")]
end
# The wanted voltage; the direction of the last step, 0 at rest; samples in this interval; sums of
# voltage and current; the mean values with which the next ones are compared, below zero before
# there are any; and the last mean power.
memory(b::PowerTracker) = [b.start_voltage, -1.0, 0.0, 0.0, 0.0, -1.0, 0.0, 0.0]
function sample(b::PowerTracker, z, u)
    v, way, n, sum_v, sum_i, old_v, old_i, power = z[1],
    z[2], z[3] + 1, z[4], z[5], z[6], z[7], z[8]
    whole = round(b.interval * b.sampling_frequency)
    counted_ = whole - floor(whole / 2)
    if n > whole / 2
        sum_v += u[1][] / counted_
        sum_i += u[2][] / counted_
    end
    n < whole - 0.5 && return (v, way, n, sum_v, sum_i, old_v, old_i, power), (v, power)
    now, keeps, back = sum_v * sum_i, false, zero(v)
    if old_v < 0
        way = -one(way)
    elseif b.method == "perturb and observe"
        now < old_v * old_i && (way = -way)
    else
        dv, di = sum_v - old_v, sum_i - old_i
        if way == 0
            # it rests: only another current says that the best point has moved
            keeps = abs(di) <= b.tolerance * abs(old_i)
            keeps || (way = sign(di))
        else
            # The power rises with the voltage if di/dv + i/v is above zero.
            side = dv == 0 ? sign(di) : sign(di / dv * sum_v + sum_i)
            if side != way
                # The best point has been passed. It rests at the better one of the last two.
                keeps = now < old_v * old_i
                keeps && (back = -way * b.step)
                way = zero(way)
            end
        end
    end
    next = clamp(v + way * b.step + back, b.lowest_voltage, b.highest_voltage)
    # While it rests, the comparison stays with the values at which it came to rest.
    kept = keeps ? (old_v, old_i) : (sum_v, sum_i)
    return (next, way, zero(n), zero(sum_v), zero(sum_i), kept..., now), (v, power)
end

# ---------------------------------------------------------------- islands

"Notices that the grid is gone, and can help the frequency to leave its limits."
struct IslandingDetection <: SampledBlock
    rated_amplitude::Float64
    rated_frequency::Float64
    lowest_voltage::Float64
    highest_voltage::Float64
    lowest_frequency::Float64
    highest_frequency::Float64
    largest_rate::Float64
    rate_window::Float64
    delay::Float64
    chopping::Float64
    shift_gain::Float64
    sampling_frequency::Float64
    function IslandingDetection(given::Vararg{Any, 12})
        b = new(given...)
        b.lowest_voltage < 1 < b.highest_voltage ||
            refuse(IslandingDetection, "the limits of the voltage have to include 1.")
        b.lowest_frequency < b.rated_frequency < b.highest_frequency ||
            refuse(IslandingDetection, "the limits of the frequency have to include the rated one.")
        return b
    end
end
function settings(::Type{<:IslandingDetection})
    hertz(name, default, help) = Setting(
        name, :number, default; unit = "Hz", help, POSITIVE...)
    [
        Setting("rated_amplitude", :number, 325.0; unit = "V",
            POSITIVE..., help = "Rated peak value of a phase"),
        hertz("rated_frequency", 50.0, "Rated frequency"),
        Setting("lowest_voltage", :number, 0.88; NONNEGATIVE...,
            help = "Lower limit of the voltage, as a part of the rated one"),
        Setting("highest_voltage", :number, 1.1; NONNEGATIVE..., help = "Upper limit"),
        hertz("lowest_frequency", 49.0, "Lower limit of the frequency"),
        hertz("highest_frequency", 51.0, "Upper limit"),
        Setting("largest_rate", :number, 0.0; unit = "Hz/s", NONNEGATIVE...,
            help = "Largest rate of change of the frequency in both directions, 0 for no limit"),
        Setting("rate_window", :number, 0.1; unit = "s", POSITIVE...,
            help = "Time constant over which this rate is measured"),
        Setting("delay", :number, 0.1; unit = "s", NONNEGATIVE...,
            help = "How long a limit has to be passed without a break before it counts"),
        Setting("chopping", :number, 0.0; smallest = -0.2, largest = 0.2,
            help = "How far the current is ahead of the voltage at the rated frequency, as a part of a quarter of a turn. It moves the frequency of an island away"),
        Setting("shift_gain", :number, 0.0; unit = "s", NONNEGATIVE...,
            help = "By how much this part grows for each hertz above the rated frequency. Then an island drives its own frequency away. A load with the quality Q needs more than 4 Q / (π rated frequency)"),
        sampling(5e3)]
end
function about(::Type{<:IslandingDetection})
    About("Islanding detection"; group = "Controllers",
        help = "Tells a converter that the grid has been switched off and that it feeds an island: voltage, frequency or its rate of change pass a limit. If load and power match, that never happens by itself. An angle for the current that grows with the error of the frequency makes it happen, while a strong grid does not notice.",
        source = "W. Bower, M. Ropp, Evaluation of Islanding Detection Methods for Photovoltaic Utility-interactive Power Systems, report IEA PVPS T5-09 (2002): limits in section 4.1.1, frequency shift in 4.2.5, equations 5 and 6, here with the angle of the fundamental instead of gaps in the current",
        symbol = "islanding_detection")
end
function inports(::IslandingDetection)
    [
        Port("amplitude"; unit = "V", help = "Peak value of the voltage, from a phase-locked loop"),
        Port("frequency"; unit = "Hz", help = "Its frequency"),
        Port("reset"; help = "Above one half it takes the message back")]
end
function outports(::IslandingDetection)
    [Port("island"; help = "1 from the detection until the reset, else 0"),
        Port("angle_shift"; unit = "rad", help = "By this much the current should be ahead of the voltage"),
        Port("rate"; unit = "Hz/s", help = "Rate of change of the frequency")]
end
# The message; how long each of voltage, frequency and rate has been beyond its limits; the slow
# frequency, zero before the first sample
memory(::IslandingDetection) = [0.0, 0.0, 0.0, 0.0, 0.0]
function sample(b::IslandingDetection, z, u)
    T, share, f = period(b), u[1][] / b.rated_amplitude, u[2][]
    slow = z[5] == 0 ? f : z[5]
    rate = (f - slow) / b.rate_window
    beyond = (!(b.lowest_voltage <= share <= b.highest_voltage),
        !(b.lowest_frequency <= f <= b.highest_frequency),
        b.largest_rate > 0 && abs(rate) > b.largest_rate)
    since = ntuple(k -> beyond[k] ? z[1 + k] + T : zero(z[1]), Val(3))
    # a time that was reached by adding up many samples may be off by rounding
    found = any(k -> beyond[k] && since[k] > b.delay - 1e-6T, 1:3)
    island = u[3][] > 0.5 ? 0.0 : z[1] > 0.5 || found ? 1.0 : 0.0
    part = clamp(b.chopping + b.shift_gain * (f - b.rated_frequency), -1.0, 1.0)
    return (island, since..., slow - expm1(-T / b.rate_window) * (f - slow)),
    (island, pi / 2 * part, rate)
end

# ---------------------------------------------------------------- forming a grid

"Makes a converter behave like a generator: it sets voltage and frequency, and shares the load."
struct GridFormingController <: SampledBlock
    rated_frequency::Float64
    rated_amplitude::Float64
    rated_power::Float64
    frequency_droop::Float64
    voltage_droop::Float64
    inertia_constant::Float64
    voltage_time::Float64
    virtual_resistance::Float64
    virtual_inductance::Float64
    voltage_limit::Float64
    start_angle::Float64
    sampling_frequency::Float64
    calculation_delay::Bool
end
function settings(::Type{<:GridFormingController})
    [
        Setting("rated_frequency", :number, 50.0; unit = "Hz",
            POSITIVE..., help = "Frequency at the wanted power"),
        Setting("rated_amplitude", :number, 325.0; unit = "V", POSITIVE...,
            help = "Peak value of a phase at the wanted reactive power"),
        Setting("rated_power", :number, 1e4; unit = "W", POSITIVE...,
            help = "Power to which the droops refer"),
        Setting("frequency_droop", :number, 0.02; POSITIVE...,
            help = "Part of the rated frequency by which it falls when the rated power is given beyond the wanted one. Converters side by side share a load in inverse proportion to it"),
        Setting("voltage_droop", :number, 0.05; NONNEGATIVE...,
            help = "The same for the voltage and the reactive power"),
        Setting("inertia_constant", :number, 2.0; unit = "s", NONNEGATIVE...,
            help = "Energy that a rotor would hold, divided by the rated power. With 0 the frequency follows the power at once"),
        Setting("voltage_time", :number, 0.05; unit = "s", POSITIVE...,
            help = "Time constant with which the voltage follows the reactive power"),
        Setting("virtual_resistance", :number, 0.2; unit = "Ω", NONNEGATIVE...,
            help = "The voltage falls with the current as if this resistance were there, without losses. It damps: with 0, converters at a short line can swing against each other more and more"),
        Setting("virtual_inductance", :number, 0.0; unit = "H", NONNEGATIVE...,
            help = "The same with an inductance, at the present frequency. It helps converters at a short line to share"),
        Setting("voltage_limit", :number, 2 / ROOT3; smallest = 0.0, largest = 2 / ROOT3,
            help = "Longest voltage vector, 1 for half the direct voltage. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547"),
        Setting("start_angle", :number, 0.0; unit = "rad",
            help = "Angle of the voltage at the start"),
        sampling(10e3), DELAY]
end
function about(::Type{<:GridFormingController})
    About("Grid-forming controller"; group = "Controllers",
        help = "Sets the voltage of a converter like a generator does: its frequency falls with the active power, with the inertia of a rotor that is not there, and its voltage falls with the reactive power. It needs no other source and no phase-locked loop. The voltage is set directly, so a coil has to follow the converter. The current is not limited: a short circuit needs a protection.",
        source = "B. K. Poolla, D. Groß, F. Dörfler, Placement and Implementation of Grid-Forming and Grid-Following Virtual Inertia and Fast Frequency Response, arXiv 1807.01942, equation 4. Droop with a low-pass filter is the same: Y. Li, Y. Gu, T. C. Green, arXiv 2105.13094, section II",
        symbol = "grid_forming_controller")
end
function inports(::GridFormingController)
    [Port("current"; size = (3,), unit = "A", help = "Currents out of the converter"),
        Port("direct_voltage"; unit = "V", help = "Direct voltage of the converter"),
        Port("power_reference"; unit = "W", help = "Power at the rated frequency"),
        Port("reactive_reference"; unit = "var", help = "Reactive power at the rated voltage")]
end
function outports(::GridFormingController)
    [
        Port("reference";
            size = (3,),
            help = "Wanted voltage of each phase for a modulator, 1 for half the direct voltage"),
        Port("angle"; unit = "rad", help = "Angle of the voltage before the virtual impedance, from -π to π"),
        Port("frequency"; unit = "Hz", help = "Its frequency"),
        Port("active"; unit = "W", help = "Power out of the converter"),
        Port("reactive"; unit = "var",
            help = "Reactive power out of the converter, positive if the current lags")]
end
# angle, deviation of the speed, deviation of the amplitude
memory(b::GridFormingController) = [wrap(b.start_angle), 0.0, 0.0]
function sample(b::GridFormingController, z, u)
    T, rated = period(b), 2pi * b.rated_frequency
    i, direct = u[1], u[2][]
    w = rated + z[2]
    i_d, i_q = park(clarke(i[1], i[2], i[3])[1:2]..., z[1])
    R, X = b.virtual_resistance, w * b.virtual_inductance
    raw_d, raw_q = b.rated_amplitude + z[3] - R * i_d + X * i_q, -R * i_q - X * i_d
    size, longest = hypot(raw_d, raw_q), b.voltage_limit * max(direct, 0.0) / 2
    shorter = size > longest ? longest / size : one(size)
    v_d, v_q = shorter * raw_d, shorter * raw_q
    active, reactive = 1.5 * (v_d * i_d + v_q * i_q), 1.5 * (v_q * i_d - v_d * i_q)
    # 2 H d(speed)/dt + deviation / droop = missing power, all relative to the rated values
    aim = b.frequency_droop * rated * (u[3][] - active) / b.rated_power
    lag = 2b.inertia_constant * b.frequency_droop
    deviation = lag > 0 ? z[2] - expm1(-T / lag) * (aim - z[2]) : aim
    lower = b.voltage_droop * b.rated_amplitude * (u[4][] - reactive) / b.rated_power
    change = z[3] - expm1(-T / b.voltage_time) * (lower - z[3])
    ahead = z[1] + w * T * (late(b) ? 1.5 : 0.5)
    half = direct > 0 ? 2 / direct : zero(direct)
    m = unclarke(unpark(half * v_d, half * v_q, ahead)...)
    return (wrap(z[1] + T * (rated + deviation)), deviation, change),
    (m..., z[1], w / 2pi, active, reactive)
end
