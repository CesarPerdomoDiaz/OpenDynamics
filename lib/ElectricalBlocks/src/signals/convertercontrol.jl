# Controllers for converters. They work in steps and ask for a voltage; the pulses come from the
# blocks for pulses.
#
# All loops are designed in the same way: the equation of a coil or a capacitor is inverted, so
# that a setting is directly the bandwidth of the closed loop. At a limit the integral gets the
# error that would have asked for exactly the limited value, so nothing winds up.

"""
A loop for the current of a coil L with a resistance R, in steps of T: volt for each ampere of the
error, and the share of it that goes to the integral. The current then follows as
`1 - exp(-w t)` at the samples.
"""
function coil_loop(L, R, w, T)
    left = R > 0 ? -expm1(-R * T / L) : 0.0
    answer = R > 0 ? left / R : T / L
    return -expm1(-w * T) / answer, left
end
"A bandwidth in rad/s."
function speed_setting(name, default, help)
    Setting(name, :number, default; unit = "rad/s", help, POSITIVE...)
end
const IMC = "S. Lechat Sanjuan, Voltage Oriented Control of Three-Phase Boost PWM Converters, master thesis, Chalmers University of Technology, 2010"

# ---------------------------------------------------------------- direct voltage to direct voltage

"""
The duty cycle with which the coil of a converter gets the mean current `aim`, in the next period.
`supply` and `out` are the size of both voltages, `i` is the current now, `volts` as from
[`coil_loop`](@ref). Returns the duty cycle and the mean current that it leads to.

Without gaps in the current the mean voltage of the coil decides. With a diode there are gaps if
the current is small. It is then a triangle that rises with `up` and falls with `down`, and its
mean value gives a smaller duty cycle. Where the gaps begin both are the same, so the smaller one
is always right.
"""
function coil_duty(kind, diode, supply, out, i, aim, volts, L, T, largest)
    # the voltage of the coil is `share * duty - rest`
    share, rest = kind == "buck" ? (supply, out) :
                  kind == "boost" ? (out, out - supply) : (supply + out, out)
    share > 0 || return zero(share), aim
    asked = (volts * (aim - i) + rest) / share
    up, down = kind == "buck" ? supply - out : supply, kind == "boost" ? out - supply : out
    if diode && up > 0 && down > 0
        asked = min(asked, sqrt(2L * max(aim, 0.0) / (T * up * (1 + up / down))))
    end
    duty = clamp(asked, 0.0, largest)
    return duty, duty == asked ? aim : i + (share * duty - rest) / volts
end

"Keeps the output voltage of a buck, boost or buck-boost converter."
struct DCConverterController <: SampledBlock
    converter::String
    second::String
    inductance::Float64
    capacitance::Float64
    current_bandwidth::Float64
    voltage_bandwidth::Float64
    current_limit::Float64
    largest_duty::Float64
    sampling_frequency::Float64
    function DCConverterController(converter, second, L, C, wi, wv, limit, duty, f)
        wv < wi || refuse(DCConverterController,
            "\"voltage_bandwidth\" has to be below \"current_bandwidth\", because the voltage is controlled through the current.",
            "A tenth of it works well.")
        return new(converter, second, L, C, wi, wv, limit, duty, f)
    end
end
function settings(::Type{<:DCConverterController})
    [
        Setting("converter", :choice, "buck"; options = ["buck", "boost", "buck-boost"],
            help = "Kind of the converter"),
        Setting("second", :choice, "diode"; options = ["diode", "valve"],
            help = "What carries the current while the first valve is off, as in the converter. With a diode no current flows back, and a small load leaves gaps in it"),
        Setting("inductance", :number, 1e-4; unit = "H",
            help = "Inductance of its coil", POSITIVE...),
        Setting("capacitance", :number, 1e-4; unit = "F",
            help = "Capacitance at its output", POSITIVE...),
        speed_setting("current_bandwidth", 1e4,
            "How fast the current of the coil follows. At most about a third of the sampling frequency"),
        speed_setting("voltage_bandwidth", 1e3,
            "How fast the voltage follows, about a tenth of the bandwidth of the current. A boost or buck-boost converter needs less: when it has to give more, its output falls first"),
        Setting("current_limit", :number, 20.0; unit = "A", POSITIVE...,
            help = "Largest wanted current of the coil, with two valves in both directions. The ripple comes on top"),
        Setting("largest_duty", :number, 0.95; FRACTION..., help = "Largest duty cycle"),
        sampling(20e3)]
end
function about(::Type{<:DCConverterController})
    About("Voltage controller for a DC converter"; group = "Controllers",
        help = "Finds the duty cycle for a wanted output voltage, through a loop for the current of the coil. It should read once in each period of the pulses, at their beginning, with pulses in the centre: there the current has its mean value. For a buck-boost converter the output voltage and its reference are negative.",
        source = "Averaged equations: L. Corradini, D. Maksimović, P. Mattavelli, R. Zane, Digital Control of High-Frequency Switched-Mode Power Converters, chapter 1. Gaps in the current: mean value of a triangle. Bandwidth as a setting: $IMC, section 3.4",
        symbol = "dc_converter_controller")
end
function inports(::DCConverterController)
    [Port("voltage_reference"; unit = "V", help = "Wanted output voltage"),
        Port("output_voltage"; unit = "V", help = "Output voltage of the converter"),
        Port("coil_current"; unit = "A", help = "Current of the coil"),
        Port("input_voltage"; unit = "V", help = "Voltage of the supply")]
end
function outports(::DCConverterController)
    [Port("duty"; help = "Part of a period in which the first valve is on"),
        Port("current_reference"; unit = "A", help = "Wanted current of the coil")]
end
memory(::DCConverterController) = [0.0]          # what the load takes, in ampere
function sample(b::DCConverterController, z, u)
    T, way = period(b), b.converter == "buck-boost" ? -1 : 1
    wanted, out, i, supply = way * u[1][], way * u[2][], u[3][], u[4][]
    # Coil current for each ampere at the output, from the balance of power without losses
    ratio = b.converter == "buck" || supply <= 0 ? one(out) :
            b.converter == "boost" ? max(out / supply, 1.0) : max(1 + out / supply, 1.0)
    gain = b.capacitance * b.voltage_bandwidth
    raw = (gain * (wanted - out) + z[1]) * ratio
    aim = clamp(raw, b.second == "valve" ? -b.current_limit : 0.0, b.current_limit)
    volts, _ = coil_loop(b.inductance, 0.0, b.current_bandwidth, T)
    duty, reached = coil_duty(b.converter, b.second == "diode", supply, out, i, aim, volts,
        b.inductance, T, b.largest_duty)
    next = z[1] +
           T * b.voltage_bandwidth / 4 *
           (gain * (wanted - out) + (reached - raw) / ratio)
    return (next,), (duty, aim)
end

# ---------------------------------------------------------------- thyristor bridges

"Mean voltage of a bridge with six pulses that is fired at once, for the peak value of a phase."
largest_mean(amplitude) = 3ROOT3 / pi * amplitude
"Volt that the overlap takes for each ampere: 6 f L."
overlap(frequency, L) = 6frequency * L
const THYRISTOR_SOURCE = "Mean voltage with overlap: Wikipedia, HVDC converter, section on the line-commutated six-pulse bridge"
const FIRING_LIMITS = [
    Setting(
        "smallest_firing", :number, 0.1; unit = "rad", smallest = 0.0, largest = pi / 2,
        help = "Smallest firing angle, so that the voltage across a valve is positive when it is fired"),
    Setting("largest_firing", :number, 2.6; unit = "rad",
        smallest = pi / 2, largest = Float64(pi),
        help = "Largest firing angle. Below π by enough for a current to change its valve and for the valve to recover, or the bridge fails as an inverter")]
const COMMUTATING = Setting("grid_inductance", :number, 1e-3; unit = "H", NONNEGATIVE...,
    help = "Inductance of each phase of the grid. While a current changes from valve to valve it costs voltage")
const GRID_AMPLITUDE = Port("grid_amplitude"; unit = "V",
    help = "Peak value of a phase of the grid, for example from a phase-locked loop")
const GRID_FREQUENCY = Port("grid_frequency"; unit = "Hz", help = "Frequency of the grid")

"The firing angle for the wanted cosine, within the limits."
function fire(b, cosine)
    return acos(clamp(cosine, cos(b.largest_firing), cos(b.smallest_firing)))
end

"Finds the firing angle with which a thyristor bridge gives a wanted voltage."
struct ThyristorVoltageController <: SampledBlock
    grid_inductance::Float64
    integral_gain::Float64
    smallest_firing::Float64
    largest_firing::Float64
    sampling_frequency::Float64
end
function settings(::Type{<:ThyristorVoltageController})
    [COMMUTATING;
     Setting("integral_gain", :number, 20.0; unit = "1/s", NONNEGATIVE...,
         help = "How fast the measured voltage corrects what the formula does not know. 0: the formula alone, and the voltage is not read");
     FIRING_LIMITS; sampling(5e3)]
end
function about(::Type{<:ThyristorVoltageController})
    About("Voltage controller for a thyristor bridge"; group = "Controllers",
        help = "Turns the wanted mean voltage of a bridge with six pulses into the firing angle for the thyristor pulses. The drop by overlap is added in advance, and an integral part removes the rest. A negative voltage makes the bridge an inverter.",
        source = THYRISTOR_SOURCE, symbol = "thyristor_voltage_controller")
end
function inports(b::ThyristorVoltageController)
    ports = [
        Port("voltage_reference"; unit = "V", help = "Wanted mean voltage of the bridge"),
        Port("current"; unit = "A", help = "Direct current of the bridge"),
        GRID_AMPLITUDE, GRID_FREQUENCY]
    b.integral_gain > 0 &&
        push!(ports,
            Port("voltage";
                unit = "V",
                help = "Mean voltage of the bridge. Take a moving average over a sixth of a period of the grid: single samples of a voltage with steep edges do not have the right mean value"))
    return ports
end
function outports(::ThyristorVoltageController)
    [Port("firing"; unit = "rad", help = "Firing angle")]
end
memory(::ThyristorVoltageController) = [0.0]
function sample(b::ThyristorVoltageController, z, u)
    most = largest_mean(u[3][])
    most > 0 || return (z[1],), (oftype(most, b.largest_firing),)
    wanted = u[1][] + z[1] + overlap(u[4][], b.grid_inductance) * u[2][]
    firing = fire(b, wanted / most)
    b.integral_gain > 0 || return (z[1],), (firing,)
    # At a limit the integral only goes back.
    step = period(b) * b.integral_gain * (u[1][] - u[5][])
    beyond = wanted - most * cos(firing)
    abs(beyond) > 1e-9most && step * beyond > 0 && (step = zero(step))
    return (z[1] + step,), (firing,)
end

"Firing angles for a cycloconverter with two bridges for each phase of its output."
struct CycloconverterController <: SampledBlock
    grid_inductance::Float64
    zero_current::Float64
    pause::Float64
    smallest_firing::Float64
    largest_firing::Float64
    sampling_frequency::Float64
end
function settings(::Type{<:CycloconverterController})
    [COMMUTATING;
     Setting("zero_current", :number, 0.1; unit = "A", POSITIVE...,
         help = "A smaller current counts as none");
     Setting("pause", :number, 1e-3; unit = "s", NONNEGATIVE...,
         help = "Time without pulses before the other bridge takes over. It has to be longer than the valves need to recover, or both bridges short the grid");
     FIRING_LIMITS; sampling(5e3)]
end
function about(::Type{<:CycloconverterController})
    About("Voltage controller for a cycloconverter"; group = "Controllers",
        help = "Makes three voltages of low frequency from a grid, with a bridge for each direction of each current. Only one bridge of a phase has pulses, so no current circulates between them. When its current has ended, the other one takes over after a pause: at once if the wanted voltage has the other sign, otherwise after a sixth of a period without a current. The wanted frequency should stay below about a third of that of the grid.",
        source = "Firing angles from the comparison with cosine waves, with opposite commands for both bridges: E. M. Langham, S. Hrynkiewicz, Cycloconverters and methods of operating them, EP 0030468 A1 (1981). $THYRISTOR_SOURCE. The rule for the change of the bridge is our own",
        symbol = "cycloconverter_controller")
end
function inports(::CycloconverterController)
    [
        Port("voltage_reference"; size = (3,), unit = "V", help = "Wanted voltages of the output"),
        Port("current"; size = (3,), unit = "A", help = "Currents out of the converter"),
        GRID_AMPLITUDE, GRID_FREQUENCY]
end
function outports(::CycloconverterController)
    order = "Phase by phase, the bridge for positive current before the one for negative current"
    return [Port("firing"; size = (6,), unit = "rad", help = "Firing angles. $order"),
        Port("enable"; size = (6,), help = "1 for the bridge that may have pulses. $order")]
end
# For each phase: which bridge is in use, 1 or -1; how long there has been no current; and how
# much of a pause is left.
memory(::CycloconverterController) = [1.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
"The next state of one phase, for its wanted voltage v and its current i."
function change_over(b::CycloconverterController, bridge, idle, left, v, i, f)
    T = period(b)
    left > 0 && return (bridge, zero(idle), max(left - T, 0.0))
    abs(i) > b.zero_current && return (bridge, zero(idle), zero(left))
    idle += T
    patience = v * bridge < 0 ? T : 1 / (6max(f, 1.0))
    idle < patience * (1 - 1e-9) && return (bridge, idle, zero(left))
    return (-bridge, zero(idle), oftype(left, b.pause))
end
function sample(b::CycloconverterController, z, u)
    most, drop = largest_mean(u[3][]), overlap(u[4][], b.grid_inductance)
    next = ntuple(Val(3)) do k
        change_over(b, z[k], z[3 + k], z[6 + k], u[1][k], u[2][k], u[4][])
    end
    firing = ntuple(Val(6)) do j
        k, way = (j + 1) ÷ 2, isodd(j) ? 1 : -1
        most > 0 ? fire(b, way * (u[1][k] + drop * u[2][k]) / most) :
        oftype(most, b.largest_firing)
    end
    enable = ntuple(Val(6)) do j
        k, way = (j + 1) ÷ 2, isodd(j) ? 1 : -1
        Float64(next[k][1] == way && next[k][3] == 0)
    end
    return (next[1][1], next[2][1], next[3][1], next[1][2], next[2][2], next[3][2],
        next[1][3], next[2][3], next[3][3]),
    (firing..., enable...)
end

# ---------------------------------------------------------------- rectifier with a power factor of one

"Keeps the direct voltage of a rectifier with valves, with currents in phase with the grid."
struct RectifierController <: SampledBlock
    inductance::Float64
    resistance::Float64
    capacitance::Float64
    current_bandwidth::Float64
    voltage_bandwidth::Float64
    current_limit::Float64
    reactive_current::Float64
    voltage_limit::Float64
    sampling_frequency::Float64
    calculation_delay::Bool
    function RectifierController(L, R, C, wi, wv, limit, reactive, longest, f, delay)
        wv < wi || refuse(RectifierController,
            "\"voltage_bandwidth\" has to be below \"current_bandwidth\", because the voltage is controlled through the currents.",
            "A tenth of it works well.")
        abs(reactive) < limit || refuse(RectifierController,
            "\"reactive_current\" leaves nothing of \"current_limit\".")
        return new(L, R, C, wi, wv, limit, reactive, longest, f, delay)
    end
end
function settings(::Type{<:RectifierController})
    [
        Setting("inductance", :number, 5e-3; unit = "H", POSITIVE...,
            help = "Inductance between grid and rectifier in each phase"),
        Setting("resistance", :number, 0.1; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of each phase"),
        Setting("capacitance", :number, 1e-3; unit = "F", POSITIVE...,
            help = "Capacitance at the direct voltage"),
        speed_setting("current_bandwidth", 1000.0,
            "How fast the currents follow, at most about a tenth of 2π times the sampling frequency"),
        speed_setting("voltage_bandwidth", 100.0,
            "How fast the direct voltage follows, about a tenth of the bandwidth of the currents"),
        Setting("current_limit", :number, 50.0; unit = "A", POSITIVE...,
            help = "Largest current vector: the peak value of one phase"),
        Setting("reactive_current", :number, 0.0; unit = "A",
            help = "Peak value of a current a quarter turn ahead of the voltage. 0 for a power factor of one"),
        Setting("voltage_limit", :number, 2 / ROOT3; smallest = 0.0, largest = 2 / ROOT3,
            help = "Longest voltage vector, 1 for half the direct voltage. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547"),
        sampling(10e3), DELAY]
end
function about(::Type{<:RectifierController})
    About("Controller for a rectifier with a power factor of one"; group = "Controllers",
        help = "Keeps the direct voltage of a bridge with six valves and takes sines in phase with the voltage from the grid. Power can flow back. The bridge can only raise the voltage: the direct voltage has to be above the peak value between two phases, also at the start.",
        source = "$IMC, sections 3.4 and 3.5, with the exact sampled model of a coil",
        symbol = "rectifier_controller")
end
function inports(::RectifierController)
    [Port("voltage_reference"; unit = "V", help = "Wanted direct voltage"),
        Port("direct_voltage"; unit = "V", help = "The present direct voltage"),
        Port("current"; size = (3,), unit = "A", help = "Currents from the grid into the rectifier"),
        Port("grid_voltage"; size = (3,), unit = "V", help = "Voltages of the grid against its star point"),
        Port("angle";
            unit = "rad",
            help = "Angle of the grid: phase a is largest at zero. From a phase-locked loop"),
        GRID_FREQUENCY]
end
function outports(::RectifierController)
    [
        Port("reference";
            size = (3,),
            help = "Wanted voltage of each phase for a modulator, 1 for half the direct voltage"),
        Port("current_dq"; size = (2,), unit = "A",
            help = "Currents in phase with the voltage and a quarter turn ahead"),
        Port("current_reference"; size = (2,), unit = "A", help = "What they should be")]
end
memory(::RectifierController) = zeros(3)       # power in watt, and two voltages
"""
One sample of a bridge at the grid: its direct voltage through the currents d and q, which count
from the grid into the bridge. `b` has the settings with the names of the rectifier, and `z` are a
power in watt and two voltages. `lowest` and `highest` limit the current d. Returns the next `z`,
the three references, both currents and what they should be.
"""
function grid_side(b, z, wanted, direct, current, grid, angle, w, lowest, highest, a_q)
    T = period(b)
    turned_(v) = park(clarke(v[1], v[2], v[3])[1:2]..., angle)
    (i_d, i_q), (g_d, g_q) = turned_(current), turned_(grid)
    # Half the capacitance times the square of the voltage is energy, and its rate is power.
    amplitude = hypot(g_d, g_q)
    gain = b.capacitance / 2 * b.voltage_bandwidth * (wanted^2 - direct^2)
    raw = gain + z[1]
    a_d = amplitude > 0 ? clamp(raw / (1.5amplitude), lowest, highest) : zero(raw)
    power = z[1] + T * b.voltage_bandwidth / 4 * (gain + 1.5amplitude * a_d - raw)
    volts, share = coil_loop(b.inductance, b.resistance, b.current_bandwidth, T)
    e_d, e_q = volts * (a_d - i_d), volts * (a_q - i_q)
    # The coils see the grid less the bridge. In turning axes they also see w L times the other
    # current.
    raw_d = g_d - e_d - z[2] + w * b.inductance * i_q
    raw_q = g_q - e_q - z[3] - w * b.inductance * i_d
    size, longest = hypot(raw_d, raw_q), b.voltage_limit * max(direct, 0.0) / 2
    shorter = size > longest ? longest / size : one(size)
    v_d, v_q = shorter * raw_d, shorter * raw_q
    next = (power, z[2] + share * (e_d + raw_d - v_d), z[3] + share * (e_q + raw_q - v_q))
    # The bridge holds the voltage for one period, while the axes turn on.
    ahead = angle + w * T * (late(b) ? 1.5 : 0.5)
    half = direct > 0 ? 2 / direct : zero(direct)
    return next, unclarke(unpark(half * v_d, half * v_q, ahead)...), (i_d, i_q), (a_d, a_q)
end
function sample(b::RectifierController, z, u)
    most = sqrt(b.current_limit^2 - b.reactive_current^2)
    next, m, i, a = grid_side(b, (z[1], z[2], z[3]), u[1][], u[2][], u[3], u[4], u[5][],
        2pi * u[6][], -most, most, b.reactive_current)
    return next, (m..., i..., a...)
end
