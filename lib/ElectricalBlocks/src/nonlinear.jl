# Parts with a law of their own, and resistors that a signal or a temperature sets.

"The largest resistance that a signal can set. Beyond it nothing measurable flows."
const OPEN = 1e15
"A resistance that comes as a number. The law gives the voltage, so it may be zero."
ohm(R, i) = (R = min(R, oftype(R, OPEN)); (R * i, R + zero(i)))

struct VariableResistor <: TerminalBlock
    usual_resistance::Float64
end
function about(::Type{VariableResistor})
    About("Variable resistor", "Passive parts",
        "A resistor whose resistance is a signal. It may be zero, and it may change at any time.",
        "Ohm's law, v = R·i", "variable_resistor")
end
function usual_resistance(default, what = "")
    Setting("usual_resistance", :number, default; unit = "Ω",
        help = "A resistance of about the right size$what. It decides only how fast the solution is found",
        POSITIVE...)
end
settings(::Type{VariableResistor}) = [usual_resistance(10.0)]
terminals(::VariableResistor) = ["p", "n"]
function inports(::VariableResistor)
    [Port("resistance"; unit = "Ω", help = "Resistance, zero or more")]
end
function parts(b::VariableResistor)
    [Circuits.law("", 1, 2; usual = b.usual_resistance, over = :current, signals = [1])]
end
law(::VariableResistor, k, i, s) = ohm(s[1], i)

struct Potentiometer <: TerminalBlock
    resistance::Float64
    least_resistance::Float64
end
function about(::Type{Potentiometer})
    About("Potentiometer", "Passive parts",
        "A resistor with a contact, the wiper, that slides from a to b. Its place is a signal.",
        "Ohm's law for the two parts of the track", "potentiometer")
end
function settings(::Type{Potentiometer})
    return [
        Setting("resistance", :number, 10e3; unit = "Ω", help = "From a to b", POSITIVE...),
        Setting("least_resistance", :number, 0.0; unit = "Ω",
            help = "Resistance between the contact and an end when it stands there", NONNEGATIVE...)]
end
terminals(::Potentiometer) = ["a", "b", "wiper"]
function inports(::Potentiometer)
    [Port("place"; help = "Place of the contact, from 0 at a to 1 at b")]
end
function parts(b::Potentiometer)
    usual = b.resistance / 2
    return [Circuits.law("to_a", 1, 3; usual, over = :current, signals = [1]),
        Circuits.law("to_b", 3, 2; usual, over = :current, signals = [1])]
end
function law(b::Potentiometer, k, i, s)
    place = clamp(s[1], zero(s[1]), one(s[1]))
    return ohm(b.least_resistance + b.resistance * (k == 1 ? place : 1 - place), i)
end
function measures(::Potentiometer)
    return [
        "voltage" => ([1, 2], :v, "Voltages from a to the contact and from there to b"),
        "current" => ([1, 2], :i, "Currents from a to the contact and from there to b")]
end

struct Varistor <: TerminalBlock
    voltage::Float64
    current::Float64
    exponent::Float64
end
function about(::Type{Varistor})
    About("Varistor", "Nonlinear parts",
        "Conducts little below its voltage and very much above it, in both directions alike. It limits overvoltages.",
        "i = I·(|v|/V)^α with the sign of v: M. Matsuoka, Nonohmic Properties of Zinc Oxide Ceramics, Japanese Journal of Applied Physics 10 (1971), pages 736-746",
        "varistor")
end
function settings(::Type{Varistor})
    return [
        Setting("voltage", :number, 390.0; unit = "V",
            help = "Voltage at the rated current", POSITIVE...),
        Setting("current", :number, 1e-3; unit = "A",
            help = "Rated current, mostly 1 mA", POSITIVE...),
        Setting("exponent", :number, 30.0;
            help = "How steep the current rises, 25 to 50 for zinc oxide", smallest = 1.0, largest = 200.0)]
end
terminals(::Varistor) = ["p", "n"]
# The voltage changes little while the current does by many powers of ten, so the resistance at
# some amperes is the usual one.
parts(b::Varistor) = [Circuits.law("", 1, 2; usual = b.voltage)]
function law(b::Varistor, k, v, s)
    q = abs(v) / b.voltage
    g = b.current / b.voltage * q^(b.exponent - 1)
    return g * v, b.exponent * g
end

const VOLT_PER_KELVIN = 1.380649e-23 / 1.602176634e-19          # Boltzmann's constant by the elementary charge

struct ExponentialDiode <: TerminalBlock
    saturation_current::Float64
    emission_coefficient::Float64
    resistance::Float64
    temperature::Float64
end
function about(::Type{ExponentialDiode})
    About("Exponential diode", "Nonlinear parts",
        "A diode with the exponential law of a junction, and the resistance of its material in series. It stores no charge.",
        "i = Is·(exp(v/(N·Vt)) − 1): W. Shockley, The Theory of p-n Junctions in Semiconductors and p-n Junction Transistors, Bell System Technical Journal 28 (1949), pages 435-489",
        "exponential_diode")
end
function settings(::Type{ExponentialDiode})
    return [
        Setting("saturation_current", :number, 1e-14; unit = "A",
            help = "Current that flows backwards", POSITIVE...),
        Setting("emission_coefficient", :number, 1.0;
            help = "1 for an ideal junction, up to 2 for others", smallest = 0.1, largest = 100.0),
        Setting("resistance", :number, 0.0; unit = "Ω",
            help = "Resistance of the material in series, may be 0", NONNEGATIVE...),
        Setting("temperature", :number, 300.15; unit = "K",
            help = "Temperature of the junction. The saturation current is the one at this temperature",
            POSITIVE...)]
end
terminals(::ExponentialDiode) = ["anode", "cathode"]
function parts(b::ExponentialDiode)
    usual = b.emission_coefficient * VOLT_PER_KELVIN * b.temperature / 0.01
    b.resistance == 0 && return [Circuits.law("", 1, 2; usual)]
    return [
        Circuits.law("junction", 1, 3; usual), Circuits.resistor("material", 3, 2, b.resistance)]
end
function law(b::ExponentialDiode, k, v, s)
    V = b.emission_coefficient * VOLT_PER_KELVIN * b.temperature
    e = expm1(v / V)                              # exact also for a few nanovolts
    return b.saturation_current * e, b.saturation_current / V * (e + 1)
end
function measures(b::ExponentialDiode)
    return [
        "current" => (1, :i), "junction_voltage" =>
            (1, :v, "Voltage of the junction alone")]
end

struct CurveResistor <: TerminalBlock
    voltages::Vector{Float64}
    currents::Vector{Float64}
    curve::Curve
    function CurveResistor(voltages, currents)
        length(voltages) == length(currents) >= 2 ||
            refuse(CurveResistor, "it needs as many currents as voltages, two or more.")
        all(>(0), diff(voltages)) ||
            refuse(CurveResistor, "each voltage has to be larger than the one before.")
        all(>=(0), diff(currents)) ||
            refuse(CurveResistor, "the current falls between two points.",
                "Then more than one answer would be possible. Describe such a part by a state.")
        return new(voltages, currents, Curve(voltages, currents))
    end
end
function about(::Type{CurveResistor})
    About("Resistor from a curve", "Nonlinear parts",
        "Its current is a smooth curve through points that were measured. Beyond the last points it goes on straight.",
        "F. N. Fritsch, R. E. Carlson, Monotone Piecewise Cubic Interpolation, SIAM Journal on Numerical Analysis 17 (1980), pages 238-246",
        "curve_resistor")
end
function settings(::Type{CurveResistor})
    return [
        Setting("voltages", :numbers, [-10.0, -1.0, 0.0, 1.0, 10.0]; unit = "V",
            help = "Voltages of the points, each larger than the one before"),
        Setting("currents", :numbers, [-1.0, -0.5, 0.0, 0.5, 1.0]; unit = "A",
            help = "Current at each voltage. It may never fall")]
end
terminals(::CurveResistor) = ["p", "n"]
function parts(b::CurveResistor)
    v, i = maximum(b.voltages) - minimum(b.voltages),
    maximum(b.currents) - minimum(b.currents)
    return [Circuits.law("", 1, 2; usual = i > 0 ? v / i : v / 1e-3)]
end
law(b::CurveResistor, k, v, s) = b.curve(v)

struct IncandescentLamp <: TerminalBlock
    voltage::Float64
    power::Float64
    temperature::Float64
    surroundings::Float64
    heat_capacity::Float64
    exponent::Float64
    function IncandescentLamp(voltage, power, temperature, surroundings, more...)
        temperature > surroundings ||
            refuse(IncandescentLamp, "it has to be hotter than its surroundings.")
        return new(voltage, power, temperature, surroundings, more...)
    end
end
function about(::Type{IncandescentLamp})
    About("Incandescent lamp", "Nonlinear parts",
        "A filament whose resistance grows with its temperature. Cold, it takes many times the current that it takes when it glows.",
        "Heat balance of a filament that loses its heat by radiation. Resistance over temperature: D. C. Agrawal, Heating-times of tungsten filament incandescent lamps, World Journal of Engineering 8 (2011)",
        "incandescent_lamp")
end
function settings(::Type{IncandescentLamp})
    return [
        Setting("voltage", :number, 230.0; unit = "V", help = "Rated voltage", POSITIVE...),
        Setting("power", :number, 60.0; unit = "W",
            help = "Power at the rated voltage", POSITIVE...),
        Setting("temperature", :number, 2700.0; unit = "K",
            help = "Temperature of the filament at the rated voltage", POSITIVE...),
        Setting("surroundings", :number, 293.15; unit = "K",
            help = "Temperature around it, also that of the filament at the start", POSITIVE...),
        Setting("heat_capacity", :number, 5e-3; unit = "J/K",
            help = "Heat capacity of the filament", POSITIVE...),
        Setting("exponent", :number, 1.2; smallest = 0.0, largest = 5.0,
            help = "The resistance grows with the temperature to this power, 1.2 for tungsten")]
end
terminals(::IncandescentLamp) = ["p", "n"]
function parts(b::IncandescentLamp)
    return [Circuits.law(
        "", 1, 2; usual = b.voltage^2 / b.power, over = :current, signals = [1])]
end
law(::IncandescentLamp, k, i, s) = ohm(s[1], i)
behaviour(b::IncandescentLamp) = Filament(b)

"The temperature of a filament. The heat of its resistance comes in, radiation goes out."
struct Filament <: SignalBlock
    lamp::IncandescentLamp
end
function about(::Type{Filament})
    About("Filament", "Nonlinear parts", "The temperature of the filament of a lamp.",
        "The same as of the lamp", "filament")
end
settings(::Type{Filament}) = Setting[]
make(::Type{Filament}) = Filament(IncandescentLamp())
inports(::Filament) = [Port("current"; unit = "A", help = "Current of the filament")]
function outports(::Filament)
    return [Port("resistance"; unit = "Ω", help = "Resistance of the filament"),
        Port("temperature"; unit = "K", help = "Temperature of the filament")]
end
feedthrough(::Filament) = [false]
initial_continuous(b::Filament) = [b.lamp.surroundings]
"Resistance at the temperature T, and the heat that is radiated."
function glow(b::IncandescentLamp, T)
    R = b.voltage^2 / b.power * (max(T, zero(T)) / b.temperature)^b.exponent
    away = b.power * (T^4 - b.surroundings^4) / (b.temperature^4 - b.surroundings^4)
    return R, away
end
function outputs!(y, b::Filament, x, z, u, t)
    y[1][], _ = glow(b.lamp, x[1])
    y[2][] = x[1]
    return nothing
end
function derivatives!(dx, b::Filament, x, z, u, t)
    R, away = glow(b.lamp, x[1])
    dx[1] = (R * u[1][]^2 - away) / b.lamp.heat_capacity
    return nothing
end
# The circuit counts the heat of the resistance as lost. It is lost only when it is radiated.
function balance(b::Filament, x, z, u, t)
    R, away = glow(b.lamp, x[1])
    return (; supplied = zero(away), lost = away - R * u[1][]^2,
        stored = b.lamp.heat_capacity * x[1])
end

# ---------------------------------------------------------------- sources that are a polynomial

"What the sources and switches of this file listen to: a voltage or a current, one or two."
function control(help)
    Setting("control", :choice, "voltage"; options = ["voltage", "current"], help)
end
function listening(n)
    n == 1 ? ["control_p", "control_n"] :
    ["control_p", "control_n", "control2_p", "control2_n"]
end
"Meters at the control terminals, and what to read of them. A current flows through as through a wire."
function meters!(q, control, n)
    reads = Tuple{Int, Symbol}[]
    for k in 1:n
        a, b, name = 2k + 1, 2k + 2, n == 1 ? "control" : "control$k"
        if control == "voltage"
            push!(reads, (Assemblies.voltmeter!(q, name, a, b), :v))
        else
            push!(reads, (
                Assemblies.add!(q, Circuits.transformer(name, a, b, a, a, 1.0)), :i))
        end
    end
    return reads
end

abstract type PolynomialSource <: TerminalBlock end
struct PolynomialVoltageSource <: PolynomialSource
    control::String
    controls::Int
    coefficients::Vector{Float64}
end
struct PolynomialCurrentSource <: PolynomialSource
    control::String
    controls::Int
    coefficients::Vector{Float64}
end
const POLYNOMIAL = "ngspice manual, dependent sources with POLY: the order of the coefficients"
function about(::Type{PolynomialVoltageSource})
    About("Polynomial voltage source", "Controlled sources",
        "Its voltage is a polynomial of one or two voltages or currents elsewhere in the circuit. It may stand in a loop.",
        POLYNOMIAL, "polynomial_voltage")
end
function about(::Type{PolynomialCurrentSource})
    About("Polynomial current source", "Controlled sources",
        "Its current is a polynomial of one or two voltages or currents elsewhere in the circuit. It may stand in a loop.",
        POLYNOMIAL, "polynomial_current")
end
function settings(::Type{<:PolynomialSource})
    return [
        control("What it follows. Control terminals for a current are joined like by a wire"),
        Setting("controls", :whole, 1; smallest = 1.0, largest = 2.0,
            help = "How many quantities it follows"),
        Setting("coefficients", :numbers, [0.0, 1.0];
            help = "For x: 1, x, x², x³ and so on. For x and y: 1, x, y, x², x·y, y², x³, x²·y, x·y², y³ and so on. Those that are left out are 0")]
end
function make(T::Type{<:PolynomialSource}, control, controls, coefficients)
    isempty(coefficients) && refuse(T, "it needs at least one coefficient.")
    return T(control, controls, coefficients)
end
terminals(b::PolynomialSource) = ["p"; "n"; listening(b.controls)]
function assembly(b::PolynomialSource)
    q = Assemblies.Assembly(b)
    reads = meters!(q, b.control, b.controls)
    make_ = b isa PolynomialVoltageSource ? Circuits.voltage_function :
            Circuits.current_function
    Assemblies.add!(q, make_("source", 1, 2; reads))
    return q
end
parts(b::PolynomialSource) = assembly(b).list
law(b::PolynomialSource, k, q, s) = polynomial(b.coefficients, q)
function measures(b::PolynomialSource)
    n = length(parts(b))
    return [
        "voltage" => (n, :v), "current" =>
            (n, :i, "Current from p through the source to n")]
end
"Value and slopes of a polynomial of one or two quantities."
function polynomial(c, (x,)::Tuple{Any})
    v = d = zero(x)
    for k in length(c):-1:1
        d = d * x + v
        v = v * x + c[k]
    end
    return v, (d,)
end
function polynomial(c, (x, y)::Tuple{Any, Any})
    v = zero(x) + zero(y)
    dx, dy, order, j = v, v, 0, 0                # the term x^(order-j) y^j
    for a in c
        n = order - j
        v += a * x^n * y^j
        n > 0 && (dx += a * n * x^(n - 1) * y^j)
        j > 0 && (dy += a * j * x^n * y^(j - 1))
        j == order ? ((order, j) = (order + 1, 0)) : (j += 1)
    end
    return v, (dx, dy)
end

# ---------------------------------------------------------------- a switch that a voltage or a current turns

struct ControlledSwitch <: TerminalBlock
    control::String
    on_level::Float64
    off_level::Float64
    resistance::Float64
    function ControlledSwitch(control, on, off, resistance)
        on > off || refuse(ControlledSwitch, "on_level has to be above off_level.",
            "With a single level it could turn on and off without end.")
        return new(control, on, off, resistance)
    end
end
function about(::Type{ControlledSwitch})
    About("Controlled switch", "Valves",
        "An ideal switch that closes when a voltage or a current elsewhere in the circuit rises above one level, and opens when it falls below another.",
        "ngspice manual, switches with a threshold and a hysteresis: the levels are their sum and difference",
        "controlled_switch")
end
function settings(::Type{ControlledSwitch})
    return [
        control("What turns it. Control terminals for a current are joined like by a wire"),
        Setting("on_level", :number, 1.0; help = "It closes above this level, in V or A"),
        Setting("off_level", :number, 0.0; help = "It opens below this level, in V or A"), ON_RESISTANCE]
end
terminals(::ControlledSwitch) = ["a"; "b"; listening(1)]
function assembly(b::ControlledSwitch)
    q = Assemblies.Assembly(b)
    meters!(q, b.control, 1)
    Assemblies.add!(q, Circuits.switch("contact", 1, 2; gate = 1, r = b.resistance))
    return q
end
parts(b::ControlledSwitch) = assembly(b).list
function measures(b::ControlledSwitch)
    return ["level" => (1, b.control == "voltage" ? :v : :i, "What turns it"),
        "voltage" => (2, :v), "current" => (2, :i)]
end
behaviour(b::ControlledSwitch) = Threshold(b.on_level, b.off_level)

"On above one level, off below another, and in between as before."
struct Threshold <: DueBlock
    on_level::Float64
    off_level::Float64
end
function about(::Type{Threshold})
    About("Threshold", "Valves", "On above one level, off below another.",
        "The same as of the switch", "threshold")
end
function settings(::Type{Threshold})
    return [Setting("on_level", :number, 1.0; help = "On above this level"),
        Setting("off_level", :number, 0.0; help = "Off below this level")]
end
inports(::Threshold) = [Port("level"; help = "What turns it")]
outports(::Threshold) = [Port("closed"; help = "1 while it is on, else 0")]
feedthrough(::Threshold) = [false]
initial_continuous(::Threshold) = [0.0, 1.0]
initial_discrete(::Threshold) = [0.0]
start!(x, z, ::Threshold, u, t) = (z[1] = t; nothing)
outputs!(y, ::Threshold, x, z, u, t) = (y[1][] = x[1] > 0.5 ? 1.0 : 0.0; nothing)
derivatives!(dx, ::Threshold, x, z, u, t) = (dx .= 0; nothing)
function is_due(b::Threshold, x, z, u, t)
    return t > z[1] && (x[1] > 0.5 ? u[1][] < b.off_level : u[1][] > b.on_level)
end
handle!(x, ::Threshold, z, u, t) = (x[1] = x[1] > 0.5 ? 0 : 1; nothing)

publish!(VariableResistor, Potentiometer, Varistor, ExponentialDiode, CurveResistor,
    IncandescentLamp, PolynomialVoltageSource, PolynomialCurrentSource, ControlledSwitch)
