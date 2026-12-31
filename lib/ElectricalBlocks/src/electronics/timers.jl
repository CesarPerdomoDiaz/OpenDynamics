# What makes its own time: a timer with two thresholds, a crystal, and an oscillator whose
# frequency follows a voltage.

"What a timer decides from the voltages of its inputs."
struct TimerLogic <: Logic
    reset_level::Float64
    delay::Float64
end
function inports(::TimerLogic)
    [Port("trigger_voltage"; unit = "V", help = "Voltage from trigger to n"),
        Port("threshold_voltage"; unit = "V", help = "Voltage from threshold to n"),
        Port("control_voltage"; unit = "V", help = "Voltage from control to n"),
        Port("reset_voltage"; unit = "V", help = "Voltage from reset to n")]
end
levels_of(::TimerLogic) = 3
outputs_of(::TimerLogic) = 1
function level(b::TimerLogic, u, k, now)
    k == 1 && return u[1][] < u[3][] / 2
    k == 2 && return u[2][] > u[3][]
    return u[4][] >= b.reset_level
end
# The reset wins over the trigger, and the trigger over the threshold.
function decide(::TimerLogic, before, levels, target)
    bit(levels, 3) || return 0
    bit(levels, 1) && return 1 << 1
    return bit(levels, 2) ? 0 : target
end

"""
The usual timer: two thresholds set and reset a flip-flop, which drives an output and a switch
that discharges a capacitor.
"""
struct ThresholdTimer <: Enclosed
    divider_resistance::Float64
    output_resistance::Float64
    discharge_resistance::Float64
    inside::TimerLogic
end
function settings(::Type{<:ThresholdTimer})
    [
        Setting("divider_resistance", :number, 5e3; unit = "Ω", POSITIVE...,
            help = "Each of the three equal resistors in series between p and n that make the thresholds"),
        Setting("reset_level", :number, 0.7; unit = "V", POSITIVE...,
            help = "Below this voltage from n the terminal reset holds the output low"),
        Setting("delay", :number, 1e-7; unit = "s", NONNEGATIVE...,
            help = "From a change of the inputs to the output. A change that is taken back within this time does not reach the output"),
        Setting("output_resistance", :number, 10.0; unit = "Ω", POSITIVE...,
            help = "Resistance between the output and the rail to which it is joined"),
        Setting("discharge_resistance", :number, 10.0; unit = "Ω", POSITIVE...,
            help = "Resistance from the terminal discharge to n while the output is low")]
end
function about(::Type{<:ThresholdTimer})
    About("Timer"; group = "Logic",
        help = "The output goes high when the trigger falls below one third of the supply, and low when the threshold rises above two thirds. While it is low, the terminal discharge is joined to n. The terminal control has the upper threshold, and the lower one is half of it. Join reset to p if it is not used, and mark an unused control or discharge as an open end.",
        source = "Texas Instruments, xx555 Precision Timers, SLFS022: table 6-1 for the function, equations 1 to 4 for the oscillator",
        symbol = "timer")
end
function terminals(::ThresholdTimer)
    return ["trigger", "threshold", "control", "reset", "discharge", "out", "p", "n"]
end
function parts(b::ThresholdTimer)
    q, n = Assembly(b), 8
    for (k, name) in ((1, "trigger"), (2, "threshold"), (3, "control"), (4, "reset"))
        voltmeter!(q, name, k, n)
    end
    add!(q, Circuits.resistor("divider_up", 7, 3, b.divider_resistance))
    add!(q, Circuits.resistor("divider_down", 3, n, 2 * b.divider_resistance))
    output!(q, b, "", 6, 7, n, 1)
    x = ammeter!(q, "discharge", 5)
    add!(q, Circuits.switch("empty", x, n; gate = 2, r = b.discharge_resistance))
    return q.list
end
function measures(b::ThresholdTimer)
    ["trigger_voltage" => (1, :v, "Voltage from trigger to n"),
        "threshold_voltage" => (2, :v, "Voltage from threshold to n"),
        "control_voltage" => (3, :v, "Voltage from control to n"),
        "reset_voltage" => (4, :v, "Voltage from reset to n"),
        "current" => (at(b, "current"), :i, "Current out of the terminal out"),
        "discharge_current" => (
            at(b, "discharge"), :i, "Current into the terminal discharge")]
end

"""
A quartz crystal near one of its resonances.
"""
struct Crystal <: TerminalBlock
    series_frequency::Float64
    resistance::Float64
    series_capacitance::Float64
    parallel_capacitance::Float64
end
function settings(::Type{<:Crystal})
    [
        Setting("series_frequency", :number, 1e6; unit = "Hz", POSITIVE...,
            help = "Frequency of the series resonance. It gives the inductance, L = 1 / ((2π f)² C)"),
        Setting("resistance", :number, 100.0; unit = "Ω", POSITIVE...,
            help = "Resistance at the series resonance, for the losses of the motion"),
        Setting("series_capacitance", :number, 1e-14; unit = "F", POSITIVE...,
            help = "Capacitance in series with the inductance, often some thousandths of a picofarad"),
        Setting("parallel_capacitance", :number, 5e-12; unit = "F", NONNEGATIVE...,
            help = "Capacitance of the electrodes and the case, across the terminals")]
end
function about(::Type{<:Crystal})
    About("Crystal"; group = "Passive parts",
        help = "A quartz crystal as a resistor, a coil and a capacitor in series, with a capacitor beside them. It swings for as many periods as its quality says, so a run needs many steps. Other resonances and the influence of temperature are left out.",
        source = "Texas Instruments, SZZA043: Use of the CMOS Unbuffered Inverter in Oscillator Circuits, figure 2",
        symbol = "crystal")
end
terminals(::Crystal) = ["a", "b"]
crystal_inductance(b) = 1 / ((2pi * b.series_frequency)^2 * b.series_capacitance)
function parts(b::Crystal)
    q = Assembly(b)
    voltmeter!(q, "voltage", 1, 2)
    m = ammeter!(q, "current", 1)
    x, y = node!(q), node!(q)
    add!(q, Circuits.inductor("motion", m, x, crystal_inductance(b)))
    add!(q, Circuits.capacitor("spring", x, y, b.series_capacitance))
    add!(q, Circuits.resistor("losses", y, 2, b.resistance))
    b.parallel_capacitance > 0 &&
        add!(q, Circuits.capacitor("beside", m, 2, b.parallel_capacitance))
    return q.list
end
function measures(b::Crystal)
    ["voltage" => (1, :v, "Voltage from a to b"),
        "current" => (2, :i, "Current from a to b, also that of the parallel capacitance"),
        "motion_current" =>
            (at(b, "motion"), :i, "Current of the coil, the motion of the quartz")]
end

"The wave of an oscillator. Its phase is the integral of a frequency that follows a voltage."
struct PhaseWave <: DueBlock
    shape::String
    center_frequency::Float64
    sensitivity::Float64
    lowest_frequency::Float64
    highest_frequency::Float64
    amplitude::Float64
    offset::Float64
    function PhaseWave(shape, center, sensitivity, low, high, amplitude, offset)
        low <= center <= high || refuse(VoltageControlledOscillator,
            "\"center_frequency\" has to lie between \"lowest_frequency\" and \"highest_frequency\".")
        return new(shape, center, sensitivity, low, high, amplitude, offset)
    end
end
function inports(::PhaseWave)
    [Port("control_voltage"; unit = "V", help = "Voltage from in to n, which sets the frequency")]
end
function outports(::PhaseWave)
    [Port("wave"; unit = "V", help = "Voltage of the oscillator without load")]
end
feedthrough(::PhaseWave) = [false]
# States: the phase within a half period, from 0 to 1/2, whether it is the first half, and the
# sign of a `DueBlock`.
initial_continuous(::PhaseWave) = [0.0, 1.0, 1.0]
free_frequency(b::PhaseWave, u) = b.center_frequency + b.sensitivity * u[1][]
function outputs!(y, b::PhaseWave, x, z, u, t)
    way = x[2] > 0.5 ? 1 : -1
    w = b.shape == "sine" ? sinpi(2x[1]) : b.shape == "triangle" ? 4x[1] - 1 : one(x[1])
    y[1][] = b.offset + b.amplitude * way * w
    return nothing
end
function derivatives!(dx, b::PhaseWave, x, z, u, t)
    dx[1] = clamp(free_frequency(b, u), b.lowest_frequency, b.highest_frequency)
    dx[2] = dx[3] = 0
    return nothing
end
is_due(::PhaseWave, x, z, u, t) = x[1] >= 0.5
function handle!(x, ::PhaseWave, z, u, t)
    n = floor(2x[1])
    x[1] -= n / 2
    isodd(Int(n)) && (x[2] = 1 - x[2])
    return nothing
end
# The solver also stops where the frequency meets one of its limits.
condition_count(::PhaseWave) = 4
function conditions!(on, b::PhaseWave, x, z, u, t)
    due, side, f = is_due(b, x, z, u, t), x[end] > 0, free_frequency(b, u)
    on[1], on[2] = due && side, due && !side
    on[3], on[4] = f > b.highest_frequency, f < b.lowest_frequency
    return nothing
end

"""
An oscillator whose frequency follows a voltage.
"""
struct VoltageControlledOscillator <: Enclosed
    input_resistance::Float64
    output_resistance::Float64
    inside::PhaseWave
end
function settings(::Type{<:VoltageControlledOscillator})
    [
        Setting("shape", :choice, "sine"; options = ["sine", "square", "triangle"],
            help = "Shape of the wave"),
        Setting("center_frequency", :number, 1e4; unit = "Hz", POSITIVE...,
            help = "Frequency while the voltage at the input is 0"),
        Setting("sensitivity", :number, 1e3; unit = "Hz/V",
            help = "Change of the frequency per volt at the input"),
        Setting("lowest_frequency", :number, 0.0; unit = "Hz", NONNEGATIVE...,
            help = "The frequency does not fall below this"),
        Setting("highest_frequency", :number, 1e5; unit = "Hz", POSITIVE...,
            help = "The frequency does not rise above this"),
        Setting("amplitude", :number, 1.0; unit = "V", NONNEGATIVE...,
            help = "Height of the wave above its middle"),
        Setting("offset", :number, 0.0; unit = "V", help = "Middle of the wave"),
        Setting("input_resistance", :number, 1e6; unit = "Ω", POSITIVE...,
            help = "Resistance from in to n"),
        Setting("output_resistance", :number, 50.0; unit = "Ω", POSITIVE...,
            help = "Resistance in series with the output")]
end
function about(::Type{<:VoltageControlledOscillator})
    About("Voltage-controlled oscillator"; group = "Sources",
        help = "Its frequency is a straight line of the voltage at its input, between two limits. The phase never jumps, so a change of the voltage only changes how fast the wave goes on. The supply is left out.",
        source = "M. Perrott, 6.976 High Speed Communication Circuits and Systems, lecture 11, MIT OpenCourseWare: frequency in proportion to the voltage, phase as its integral",
        symbol = "voltage_controlled_oscillator")
end
terminals(::VoltageControlledOscillator) = ["in", "out", "n"]
function parts(b::VoltageControlledOscillator)
    q = Assembly(b)
    add!(q, Circuits.resistor("input", 1, 3, b.input_resistance))
    m, x = ammeter_to!(q, "current", 2), node!(q)
    add!(q, Circuits.source("wave", x, 3; input = 1))
    add!(q, Circuits.resistor("behind", x, m, b.output_resistance))
    return q.list
end
function measures(::VoltageControlledOscillator)
    ["control_voltage" => (1, :v, "Voltage from in to n"),
        "current" => (2, :i, "Current out of the terminal out")]
end
