# Controllers with a single quantity: the current of a brushless machine in six steps, the current
# of a DC machine or a coil, and the voltage of a capacitor.

"""
One sample of a regulator with a proportional part, an integral in the unit of the output and a
known disturbance `forward`. Returns the next integral and the output between the limits.
"""
function regulate_one(gain, share, integral, e, forward, low, high)
    raw = gain * e + integral + forward
    out = clamp(raw, low, high)
    return integral + share * (gain * e + out - raw), out
end
const WANTED_CURRENT = Port("current_reference"; unit = "A", help = "Wanted current")
const REGULATOR = "Regulator for the exact sampled model of a coil, derived here. $HANUS"

# ---------------------------------------------------------------- brushless machines

"""
Regulates the current of a brushless machine in six steps, through the duty cycle of its bridge.
"""
struct BrushlessCurrentController <: SampledBlock
    resistance::Float64
    inductance::Float64
    voltage_constant::Float64
    pole_pairs::Int
    advance::Float64
    chopping::String
    bandwidth::Float64
    sampling_frequency::Float64
    calculation_delay::Bool
end
function settings(::Type{<:BrushlessCurrentController})
    machine = settings(BrushlessMachine)
    steps = settings(SixStepCommutation)
    return [machine[1], machine[2], machine[4], steps..., BANDWIDTH, sampling(10e3), DELAY]
end
function about(::Type{<:BrushlessCurrentController})
    About("Brushless current controller"; group = "Control",
        help = "Regulates the current that flows through the two active phases of a brushless machine. Its outputs go to a pulse-width modulator and to the six-step commutation. To brake a turning machine with a controlled current, the pulses have to interrupt both valves.",
        source = "Average voltage of both kinds of chopping, and braking: Freescale Semiconductor, BLDC Motor Control with Hall Effect Sensors Using the 9S08MP, application note AN4058. $REGULATOR",
        symbol = "current_controller")
end
function inports(::BrushlessCurrentController)
    [
        Port("current_reference"; unit = "A",
            help = "Wanted current of the active phases. Positive drives forward. The torque is twice the voltage constant times this current"),
        TERMINAL_CURRENT, SHAFT_ANGLE, SHAFT_SPEED, SUPPLY]
end
function outports(::BrushlessCurrentController)
    [Port("duty"; help = "Duty cycle for a pulse-width modulator, 0 to 1"),
        Port("drive"; help = "For the commutation: 1 forward, -1 backward, 0 all valves open"),
        Port("current"; unit = "A",
            help = "Measured current of the active phases, positive if it drives forward")]
end
memory(::BrushlessCurrentController) = zeros(1)
function sample(b::BrushlessCurrentController, z, u)
    wanted, supply = u[1][], max(u[5][], 0.0)
    n = step_at(b, u[3][]) + 1
    i = (u[2][FED[n]] - u[2][DRAINED[n]]) / 2
    (wanted == 0 || supply == 0) && return (0.0,), (0.0, 0.0, i)
    # Two phases in series, seen in the direction that drives forward.
    gain, share = first_order(period(b), 2b.resistance, 2b.inductance, b.bandwidth)
    both, side = b.chopping == "both", sign(wanted)
    limits = minmax(side * supply, both ? -side * supply : 0.0)
    next, v = regulate_one(
        gain, share, z[1], wanted - i, 2b.voltage_constant * u[4][], limits...)
    part = side * v / supply
    return (next,), (both ? (1 + part) / 2 : part, side, i)
end

# ---------------------------------------------------------------- DC machines

"Regulates the current of a DC machine or of any coil with a resistance."
struct DCCurrentController <: SampledBlock
    resistance::Float64
    inductance::Float64
    voltage_constant::Float64
    bridge::String
    bandwidth::Float64
    sampling_frequency::Float64
    calculation_delay::Bool
end
function settings(::Type{<:DCCurrentController})
    [
        Setting("resistance", :number, 0.5; unit = "Ω", NONNEGATIVE...,
            help = "Resistance of the winding"),
        Setting("inductance", :number, 5e-3; unit = "H", POSITIVE...,
            help = "Inductance of the winding"),
        Setting("voltage_constant", :number, 0.5; unit = "V*s/rad", NONNEGATIVE...,
            help = "Induced voltage per speed of the shaft, 0 for a coil"),
        Setting(
            "bridge", :choice, "both directions"; options = [
                "one direction", "both directions"],
            help = "Whether the converter can give a negative voltage as well"),
        BANDWIDTH, sampling(10e3), DELAY]
end
function about(::Type{<:DCCurrentController})
    About("DC current controller"; group = "Control",
        help = "Regulates the current of a DC machine through a chopper or a full bridge. The voltage that the speed induces is known in advance and added.",
        source = REGULATOR, symbol = "current_controller")
end
function inports(::DCCurrentController)
    [WANTED_CURRENT,
        Port("current"; unit = "A", help = "Current of the winding"), SHAFT_SPEED,
        Port("supply_voltage"; unit = "V", help = "Voltage that feeds the converter")]
end
function outports(::DCCurrentController)
    [
        Port("reference";
            help = "Wanted voltage as a part of the supply: the duty cycle of a chopper, or the reference of a full bridge from -1 to 1"),
        Port("voltage"; unit = "V", help = "Wanted voltage of the winding, limited")]
end
memory(::DCCurrentController) = zeros(1)
function sample(b::DCCurrentController, z, u)
    top = max(u[4][], 0.0)
    gain, share = first_order(period(b), b.resistance, b.inductance, b.bandwidth)
    next, v = regulate_one(gain, share, z[1], u[1][] - u[2][], b.voltage_constant * u[3][],
        b.bridge == "both directions" ? -top : 0.0, top)
    return (next,), (top > 0 ? v / top : 0.0, v)
end

"Keeps the voltage of a capacitor, by the current that is sent into it."
struct DCVoltageController <: SampledBlock
    capacitance::Float64
    bandwidth::Float64
    integral_time::Float64
    lowest_current::Float64
    highest_current::Float64
    sampling_frequency::Float64
end
function settings(::Type{<:DCVoltageController})
    [
        Setting("capacitance", :number, 1e-3; unit = "F", POSITIVE...,
            help = "Capacitance whose voltage is kept"),
        Setting("bandwidth", :number, 100.0; unit = "rad/s", POSITIVE...,
            help = "How fast the voltage follows. It has to be well below the bandwidth of the current"),
        Setting("integral_time", :number, 0.05; unit = "s", POSITIVE...,
            help = "In this time the integral adds as much current as the proportional part gives for a steady error"),
        Setting("lowest_current", :number, -50.0; unit = "A",
            help = "Smallest current. 0 if it cannot flow back"),
        Setting("highest_current", :number, 50.0; unit = "A", help = "Largest current"),
        sampling(1e3)]
end
function make(T::Type{<:DCVoltageController}, given...)
    b = T(given...)
    b.lowest_current < b.highest_current ||
        refuse(T, "the lowest current is not below the highest one.")
    return b
end
function about(::Type{<:DCVoltageController})
    About("DC voltage controller"; group = "Control",
        help = "Asks for the current that keeps the voltage of a capacitor, such as the one between two converters. A current controller has to provide it. The current of the load is added at once, if it is measured.",
        source = "Charge of a capacitor in one period, derived here. $HANUS",
        symbol = "voltage_controller")
end
function inports(::DCVoltageController)
    [Port("voltage_reference"; unit = "V", help = "Wanted voltage"),
        Port("voltage"; unit = "V", help = "Voltage of the capacitor"),
        Port("load_current"; unit = "A", help = "Current that the load takes, 0 if it is not measured")]
end
outports(::DCVoltageController) = [WANTED_CURRENT]
memory(::DCVoltageController) = zeros(1)
function sample(b::DCVoltageController, z, u)
    T = period(b)
    gain = -expm1(-b.bandwidth * T) * b.capacitance / T
    next, i = regulate_one(gain, T / b.integral_time, z[1], u[1][] - u[2][], u[3][],
        b.lowest_current, b.highest_current)
    return (next,), (i,)
end
