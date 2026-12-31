# Sensors that give a voltage or switch something, and the Peltier element, which belongs to the
# thermocouple. Where a sensor reads the circuit, it reads values that are states, such as the
# temperature of a face or the voltage of a capacitor. So nothing waits for itself.

# ---------------------------------------------------------------- temperature

const ICE_POINT = 273.15
const SEEBECK_SETTINGS = [
    Setting("sensitivity", :number, 4e-5; unit = "V/K",
        help = "Voltage per kelvin at 273.15 K, the difference of the two wires"),
    Setting("sensitivity_slope", :number, 0.0; unit = "V/K²",
        help = "How much the sensitivity grows per kelvin")]
"The voltage of two different wires between two temperatures."
struct SeebeckVoltage <: SignalBlock
    sensitivity::Float64
    sensitivity_slope::Float64
end
settings(::Type{<:SeebeckVoltage}) = SEEBECK_SETTINGS
const SEEBECK_SOURCE = "V = ∫ (S of the first wire − S of the second) dT from the cold to the hot end, printed under \"Thermocouple\" in Wikipedia. Here S is a straight line over the temperature"
function about(::Type{<:SeebeckVoltage})
    About("Voltage of a thermocouple"; group = "Sensors",
        help = "The voltage between two temperatures.", source = SEEBECK_SOURCE)
end
const HOT = Port("hot_temperature"; unit = "K", help = "Temperature of the hot end")
const COLD = Port("cold_temperature"; unit = "K", help = "Temperature of the cold end")
inports(::SeebeckVoltage) = [HOT, COLD]
function outports(::SeebeckVoltage)
    [Port("seebeck_voltage"; unit = "V", help = "Voltage of the wires without a current")]
end
function outputs!(y, b::SeebeckVoltage, x, z, u, t)
    hot, cold = u[1][] - ICE_POINT, u[2][] - ICE_POINT
    y[1][] = (hot - cold) * (b.sensitivity + b.sensitivity_slope * (hot + cold) / 2)
    return nothing
end

"""
Two wires of different metals that are joined at the hot end.
"""
struct Thermocouple <: TerminalBlock
    sensitivity::Float64
    sensitivity_slope::Float64
    resistance::Float64
end
function settings(::Type{<:Thermocouple})
    [SEEBECK_SETTINGS;
     Setting("resistance", :number, 5.0; unit = "Ω", help = "Resistance of the wires",
         POSITIVE...)]
end
function about(::Type{<:Thermocouple})
    About("Thermocouple"; group = "Sensors",
        help = "Gives a small voltage between its hot and its cold end. It takes no heat. How slowly it follows depends on its surroundings: join a heat capacity and a resistance to heat.",
        source = SEEBECK_SOURCE, symbol = "thermocouple")
end
terminals(::Thermocouple) = ["p", "n", "hot", "cold"]
kinds(::Thermocouple) = [:electric, :electric, :heat, :heat]
function parts(b::Thermocouple)
    q = Assembly(b)
    voltmeter!(q, "hot_meter", 3, 0)
    voltmeter!(q, "cold_meter", 4, 0)
    m = node!(q)
    add!(q, Circuits.resistor("wires", 1, m, b.resistance))
    add!(q, Circuits.source("seebeck", m, 2; input = 1))
    return q.list
end
function measures(::Thermocouple)
    ["hot_temperature" => (1, :temperature, "Temperature of the hot end"),
        "cold_temperature" => (2, :temperature, "Temperature of the cold end"),
        "current" => (3, :i, "Current into p")]
end
behaviour(b::Thermocouple) = SeebeckVoltage(b.sensitivity, b.sensitivity_slope)

const PELTIER_SOURCE = "D. Mitrani and others, Lumped and Distributed Parameter SPICE Models of TE Devices, arXiv:0801.1037, equations 1 to 4"
const PELTIER_SETTINGS = [
    Setting("seebeck", :number, 0.05; unit = "V/K", POSITIVE...,
        help = "Voltage per kelvin between the faces, of all pairs together"),
    Setting("resistance", :number, 2.0; unit = "Ω", POSITIVE...,
        help = "Electric resistance between p and n")]
"The heat that a current takes from the cold face and gives to the hot one."
struct PeltierHeat <: SignalBlock
    seebeck::Float64
    resistance::Float64
end
settings(::Type{<:PeltierHeat}) = PELTIER_SETTINGS
function about(::Type{<:PeltierHeat})
    About("Heat of a Peltier element"; group = "Sensors",
        help = "Heat that a current pumps, and its loss.", source = PELTIER_SOURCE)
end
function inports(::PeltierHeat)
    [Port("current"; unit = "A", help = "Current from p to n"), HOT, COLD]
end
function outports(::PeltierHeat)
    [
        Port("heat_taken"; unit = "W",
            help = "Heat flow that the current takes from the cold face, less half of its loss"),
        Port("heat_given"; unit = "W",
            help = "Heat flow that the current gives to the hot face, with half of its loss")]
end
function outputs!(y, b::PeltierHeat, x, z, u, t)
    i = u[1][]
    half = b.resistance * i^2 / 2
    y[1][] = b.seebeck * i * u[3][] - half
    y[2][] = b.seebeck * i * u[2][] + half
    return nothing
end

"""
A plate that pumps heat with a current, or makes a current from heat.
"""
struct PeltierElement <: TerminalBlock
    seebeck::Float64
    resistance::Float64
    conductance::Float64
    face_capacity::Float64
    start_temperature::Float64
end
function settings(::Type{<:PeltierElement})
    [PELTIER_SETTINGS;
     Setting("conductance", :number, 0.5; unit = "W/K", POSITIVE...,
         help = "Heat flow from face to face per kelvin, without a current");
     Setting("face_capacity", :number, 10.0; unit = "J/K", POSITIVE...,
         help = "Heat capacity of each of the two faces");
     START_TEMPERATURE]
end
function about(::Type{<:PeltierElement})
    About("Peltier element"; group = "Sensors",
        help = "A current from p to n takes heat from the face \"cold\" and gives it to the face \"hot\", together with its loss. Backwards it pumps the other way. With two temperatures and a load it is a generator. Its values do not change with the temperature.",
        source = PELTIER_SOURCE, symbol = "peltier_element")
end
terminals(::PeltierElement) = ["p", "n", "hot", "cold"]
kinds(::PeltierElement) = [:electric, :electric, :heat, :heat]
behaviour(b::PeltierElement) = PeltierHeat(b.seebeck, b.resistance)
function parts(b::PeltierElement)
    # The voltage follows the temperatures inside the network; both are states.
    return [
        Circuits.capacitor("hot_face", 3, 0, b.face_capacity; x0 = b.start_temperature),
        Circuits.capacitor("cold_face", 4, 0, b.face_capacity; x0 = b.start_temperature),
        Circuits.resistor("resistance", 1, 5, b.resistance),
        Circuits.voltage_to_voltage("seebeck", 5, 2, 3, 4, b.seebeck),
        Circuits.resistor("conduction", 3, 4, 1 / b.conductance),
        Circuits.currentsource("taken", 4, 0; input = 1),
        Circuits.currentsource("given", 0, 3; input = 2)]
end
function measures(::PeltierElement)
    ["current" => (3, :i, "Current from p to n"),
        "hot_temperature" => (1, :temperature, "Temperature of the hot face"),
        "cold_temperature" => (2, :temperature, "Temperature of the cold face")]
end

# ---------------------------------------------------------------- motion

function sensor_output(unit, sensitivity)
    [
        Setting(
            "sensitivity", :number, sensitivity; unit, help = "Output voltage per reading"),
        Setting("offset", :number, 2.5; unit = "V", help = "Output voltage at rest"),
        Setting("largest_swing", :number, 2.0; unit = "V", POSITIVE...,
            help = "The output stays within this distance from its value at rest"),
        Setting("output_resistance", :number, 100.0; unit = "Ω", POSITIVE...,
            help = "Resistance in the output")]
end
const INNER_DYNAMICS = [
    Setting("natural_frequency", :number, 1000.0; unit = "Hz", POSITIVE...,
        help = "Frequency at which its inner mass would swing"),
    Setting("damping_ratio", :number, 0.7; POSITIVE...,
        help = "Damping of this swing. From 1 on it does not swing any more")]
"The voltage of a sensor from its reading, within its limits."
function swing(b, reading)
    b.offset + clamp(b.sensitivity * reading, -b.largest_swing, b.largest_swing)
end
at_limit(b, reading) = abs(b.sensitivity * reading) > b.largest_swing

"The electronics of an accelerometer: a voltage from the force on its inner mass."
struct AccelerationOutput <: SignalBlock
    inner_mass::Float64
    sensitivity::Float64
    offset::Float64
    largest_swing::Float64
end
const INNER_MASS = Setting("inner_mass", :number, 1e-6; unit = "kg", POSITIVE...,
    help = "Mass inside that swings. The sensor takes this force from what it sits on")
const ACCELERATION_OUTPUT = sensor_output("V/(m/s²)", 0.02)
settings(::Type{<:AccelerationOutput}) = [INNER_MASS; ACCELERATION_OUTPUT[1:3]]
const ACCELEROMETER_SOURCE = "Newton's second law for a mass on a spring with a damper: at rest against the housing, the force of the spring is mass · acceleration. The principle is described under \"Accelerometer\" in Wikipedia"
function about(::Type{<:AccelerationOutput})
    About("Output of an accelerometer"; group = "Sensors", help = "Voltage from a force.",
        source = ACCELEROMETER_SOURCE)
end
function inports(::AccelerationOutput)
    [Port("spring_force"; unit = "N", help = "Force of the spring on the inner mass")]
end
const SENSOR_VOLTAGE = Port("sensor_voltage"; unit = "V",
    help = "Voltage of the output without a load")
function outports(::AccelerationOutput)
    [SENSOR_VOLTAGE, Port("reading"; unit = "m/s²", help = "Acceleration that it reads")]
end
function outputs!(y, b::AccelerationOutput, x, z, u, t)
    reading = u[1][] / b.inner_mass
    y[1][], y[2][] = swing(b, reading), reading
    return nothing
end
# Nothing happens at the limit, but the solver should not step over the corner.
condition_count(::AccelerationOutput) = 1
function conditions!(on, b::AccelerationOutput, x, z, u, t)
    on[1] = at_limit(b, u[1][] / b.inner_mass)
    return nothing
end

"""
A sensor for acceleration in a line: a small mass on a spring.
"""
struct Accelerometer <: TerminalBlock
    inner_mass::Float64
    sensitivity::Float64
    offset::Float64
    largest_swing::Float64
    output_resistance::Float64
    natural_frequency::Float64
    damping_ratio::Float64
    start_speed::Float64
end
function settings(::Type{<:Accelerometer})
    [INNER_MASS; ACCELERATION_OUTPUT; INNER_DYNAMICS;
     Setting("start_speed", :number, 0.0; unit = "m/s",
         help = "Speed of the inner mass at the start, the same as that of what it sits on")]
end
function about(::Type{<:Accelerometer})
    About("Accelerometer"; group = "Sensors",
        help = "Gives a voltage in proportion to the acceleration of what it sits on. Gravity is not part of it. The supply of its electronics is left out.",
        source = ACCELEROMETER_SOURCE, symbol = "accelerometer")
end
const SENSOR_ENDS = ["a", "p", "n"]
terminals(::Accelerometer) = SENSOR_ENDS
kinds(::Accelerometer) = [:translation, :electric, :electric]
function parts(b::Accelerometer)
    w = 2pi * b.natural_frequency
    return [Circuits.capacitor("mass", 4, 0, b.inner_mass; x0 = b.start_speed),
        Circuits.inductor("spring", 1, 4, 1 / (b.inner_mass * w^2)),
        Circuits.resistor("damper", 1, 4, 1 / (2 * b.damping_ratio * w * b.inner_mass)),
        Circuits.source("output", 5, 3; input = 1),
        Circuits.resistor("output_resistance", 5, 2, b.output_resistance)]
end
function measures(::Accelerometer)
    ["spring_force" => (2, :force, "Force of the spring on the inner mass"),
        "current" => (5, :i, "Current out of p")]
end
function behaviour(b::Accelerometer)
    AccelerationOutput(b.inner_mass, b.sensitivity, b.offset, b.largest_swing)
end

"The inner structure and the electronics of a gyro: a voltage from the speed of rotation."
struct RateOutput <: SignalBlock
    sensitivity::Float64
    offset::Float64
    largest_swing::Float64
    natural_frequency::Float64
    damping_ratio::Float64
end
const RATE_OUTPUT = sensor_output("V/(rad/s)", 0.2)
settings(::Type{<:RateOutput}) = [RATE_OUTPUT[1:3]; INNER_DYNAMICS]
const GYRO_SOURCE = "The Coriolis force on a mass that vibrates, and so its deflection, is proportional to the speed of rotation: \"Vibrating structure gyroscope\" in Wikipedia, Theory of operation. Here the deflection follows like a mass on a spring with a damper"
function about(::Type{<:RateOutput})
    About(
        "Output of a gyro"; group = "Sensors", help = "Voltage from a speed of rotation.",
        source = GYRO_SOURCE)
end
inports(::RateOutput) = [Port("speed"; unit = "rad/s", help = "Speed of rotation")]
function outports(::RateOutput)
    [SENSOR_VOLTAGE, Port("reading"; unit = "rad/s", help = "Speed that it reads")]
end
feedthrough(::RateOutput) = [false]
# States: the reading and its rate.
initial_continuous(::RateOutput) = [0.0, 0.0]
function outputs!(y, b::RateOutput, x, z, u, t)
    y[1][], y[2][] = swing(b, x[1]), x[1]
    return nothing
end
function derivatives!(dx, b::RateOutput, x, z, u, t)
    w = 2pi * b.natural_frequency
    dx[1], dx[2] = x[2], w^2 * (u[1][] - x[1]) - 2 * b.damping_ratio * w * x[2]
    return nothing
end
condition_count(::RateOutput) = 1
conditions!(on, b::RateOutput, x, z, u, t) = (on[1] = at_limit(b, x[1]); nothing)

"""
A sensor for the speed of rotation.
"""
struct RateGyro <: TerminalBlock
    sensitivity::Float64
    offset::Float64
    largest_swing::Float64
    output_resistance::Float64
    natural_frequency::Float64
    damping_ratio::Float64
end
settings(::Type{<:RateGyro}) = [RATE_OUTPUT; INNER_DYNAMICS]
function about(::Type{<:RateGyro})
    About("Gyro"; group = "Sensors",
        help = "Gives a voltage in proportion to the speed with which it turns. It takes no torque. The supply of its electronics is left out.",
        source = GYRO_SOURCE, symbol = "rate_gyro")
end
terminals(::RateGyro) = SENSOR_ENDS
kinds(::RateGyro) = [:rotation, :electric, :electric]
function parts(b::RateGyro)
    q = Assembly(b)
    voltmeter!(q, "speed", 1, 0)
    m = node!(q)
    add!(q, Circuits.source("output", m, 3; input = 1))
    add!(q, Circuits.resistor("output_resistance", m, 2, b.output_resistance))
    return q.list
end
function measures(::RateGyro)
    ["speed" => (1, :speed, "Speed of rotation"), "current" => (3, :i, "Current out of p")]
end
function behaviour(b::RateGyro)
    RateOutput(
        b.sensitivity, b.offset, b.largest_swing, b.natural_frequency, b.damping_ratio)
end

"Is something near? With a range in which the answer stays as it was."
struct NearSwitch <: DueBlock
    switching_distance::Float64
    hysteresis::Float64
    contact::String
    start_distance::Float64
end
const NEAR_SETTINGS = [
    Setting("switching_distance", :number, 5e-3; unit = "m", POSITIVE...,
        help = "Distance at which it notices something that comes nearer. For metals other than steel it is shorter"),
    Setting("hysteresis", :number, 0.1; NONNEGATIVE...,
        help = "How much further something has to go away again, as a part of the switching distance"),
    Setting("contact", :choice, "closes"; options = ["closes", "opens"],
        help = "What the output does when something is near"),
    Setting("start_distance", :number, 0.02; unit = "m",
        help = "Distance of a from b at the start")]
settings(::Type{<:NearSwitch}) = NEAR_SETTINGS
const NEAR_SOURCE = "Switching distance and hysteresis, the distance between the two switch points, usually 5 to 10 %: Pepperl+Fuchs, knowledge base for inductive sensors, key technical data"
function about(::Type{<:NearSwitch})
    About("Switch of a proximity sensor"; group = "Sensors",
        help = "Tells whether something is near.", source = NEAR_SOURCE)
end
function inports(::NearSwitch)
    [Port("difference"; unit = "m/s", help = "Speed of a less that of b")]
end
function outports(::NearSwitch)
    [Port("closed"; help = "1 while the output is closed, else 0"),
        Port("distance"; unit = "m", help = "Distance of a from b")]
end
feedthrough(::NearSwitch) = [false]
# States: the distance, whether something is near, and the side of the event.
function initial_continuous(b::NearSwitch)
    [b.start_distance, b.start_distance < b.switching_distance, 1.0]
end
near(x) = x[2] > 0.5
function outputs!(y, b::NearSwitch, x, z, u, t)
    y[1][] = near(x) == (b.contact == "closes")
    y[2][] = x[1]
    return nothing
end
derivatives!(dx, ::NearSwitch, x, z, u, t) = (dx[1] = u[1][]; dx[2] =  dx[3] = 0 ; nothing)
function is_due(b::NearSwitch, x, z, u, t)
    near(x) ? x[1] > b.switching_distance * (1 + b.hysteresis) : x[1] < b.switching_distance
end
handle!(x, ::NearSwitch, z, u, t) = (x[2] = !near(x); nothing)

"""
A sensor that closes or opens a contact when something comes near.
"""
struct ProximitySensor <: TerminalBlock
    switching_distance::Float64
    hysteresis::Float64
    contact::String
    start_distance::Float64
    resistance::Float64
end
function settings(::Type{<:ProximitySensor})
    [NEAR_SETTINGS;
     Setting("resistance", :number, 1.0; unit = "Ω", NONNEGATIVE...,
         help = "Resistance of the output while it is closed")]
end
function about(::Type{<:ProximitySensor})
    About("Proximity sensor"; group = "Sensors",
        help = "Switches between p and n when the target a comes near the sensor b, without touching it. It answers at once. The distance is counted from the speeds, beginning with the one at the start.",
        source = NEAR_SOURCE, symbol = "proximity_sensor")
end
terminals(::ProximitySensor) = ["a", "b", "p", "n"]
kinds(::ProximitySensor) = [:translation, :translation, :electric, :electric]
function parts(b::ProximitySensor)
    q = Assembly(b)
    voltmeter!(q, "difference", 1, 2)
    add!(q, Circuits.switch("output", 3, 4; gate = 1, r = b.resistance))
    return q.list
end
function measures(::ProximitySensor)
    ["difference" => (1, :velocity, "Speed of a less that of b"),
        "current" => (2, :i, "Current from p to n")]
end
function behaviour(b::ProximitySensor)
    NearSwitch(b.switching_distance, b.hysteresis, b.contact, b.start_distance)
end

# ---------------------------------------------------------------- bridges of strain gauges

const BRIDGE_SOURCE = "J. M. Cimbala, Stress, Strain, and Strain Gages, lecture notes, Penn State University, 2013: the exact output of a bridge, Vs·(R3·R1 − R4·R2)/((R2 + R3)·(R1 + R4)), with one, two or four gauges"
const BRIDGE_NOTE = "The bridge itself keeps its four equal resistors, and what the gauges change is a voltage in its output. That is right up to the square of the change."
const BRIDGE_ENDS = [
    Setting("resistance", :number, 350.0; unit = "Ω", POSITIVE...,
        help = "Resistance of each of the four resistors, and so of the bridge from both sides"),
    Setting("lead_resistance", :number, 1.0; unit = "Ω", POSITIVE...,
        help = "Resistance of the wires of the supply"),
    Setting("input_capacitance", :number, 1e-5; unit = "F", POSITIVE...,
        help = "Capacitor beside the bridge, at its supply")]
"How much of its supply a bridge puts out."
struct BridgeOutput <: SignalBlock
    arrangement::String
    factor::Float64
    offset::Float64
end
function settings(::Type{<:BridgeOutput})
    [
        Setting("arrangement", :choice, "full bridge";
            options = ["quarter bridge", "half bridge", "full bridge"],
            help = "How many of the four resistors are gauges"),
        Setting("factor", :number, 2.0; help = "Relative change of a gauge per input"),
        Setting("offset", :number, 0.0; help = "Output per supply without any input")]
end
function about(::Type{<:BridgeOutput})
    About("Output of a bridge"; group = "Sensors", help = "Voltage of a bridge.",
        source = BRIDGE_SOURCE)
end
function inports(::BridgeOutput)
    [Port("signal"; help = "What the gauges feel"),
        Port("inner_voltage"; unit = "V", help = "Voltage of the bridge")]
end
function outports(::BridgeOutput)
    [Port("bridge_voltage"; unit = "V", help = "Voltage of the bridge output without a load")]
end
function outputs!(y, b::BridgeOutput, x, z, u, t)
    d = b.factor * u[1][]
    part = b.arrangement == "full bridge" ? d :
           b.arrangement == "half bridge" ? 2d / (4 - d^2) : d / (2 * (2 + d))
    y[1][] = u[2][] * (b.offset + part)
    return nothing
end
const BRIDGE_TERMINALS = ["p", "n", "out_p", "out_n"]
function bridge_parts(b)
    R = b.resistance
    return [Circuits.resistor("leads", 1, 5, b.lead_resistance),
        Circuits.capacitor("beside", 5, 2, b.input_capacitance),
        Circuits.resistor("arm1", 5, 4, R), Circuits.resistor("arm4", 4, 2, R),
        Circuits.resistor("arm2", 5, 6, R), Circuits.resistor("arm3", 6, 2, R),
        Circuits.source("change", 3, 6; input = 2)]
end
function bridge_measures()
    ["inner_voltage" => (2, :v, "Voltage of the bridge"),
        "current" => (1, :i, "Current of the supply")]
end

"""
Strain gauges in a bridge.
"""
struct StrainBridge <: TerminalBlock
    arrangement::String
    gauge_factor::Float64
    offset::Float64
    resistance::Float64
    lead_resistance::Float64
    input_capacitance::Float64
end
function settings(::Type{<:StrainBridge})
    [Setting("arrangement", :choice, "quarter bridge";
         options = ["quarter bridge", "half bridge", "full bridge"],
         help = "Quarter: one gauge. Half: two, one is stretched and the other pressed. Full: four, two of each");
     Setting("gauge_factor", :number, 2.0;
         help = "Relative change of the resistance of a gauge per strain", POSITIVE...);
     Setting("offset", :number, 0.0; unit = "V/V",
         help = "Output per supply without any strain, because the resistors are not quite equal");
     BRIDGE_ENDS]
end
function about(::Type{<:StrainBridge})
    About("Strain gauges in a bridge"; group = "Sensors",
        help = "Gives a small voltage between out_p and out_n in proportion to its supply and to the strain, which is the input. " *
               BRIDGE_NOTE,
        source = BRIDGE_SOURCE, symbol = "strain_bridge")
end
terminals(::StrainBridge) = BRIDGE_TERMINALS
function inports(::StrainBridge)
    [Port("signal"; help = "Strain: change of the length per length, positive when stretched")]
end
parts(b::StrainBridge) = bridge_parts(b)
measures(::StrainBridge) = bridge_measures()
behaviour(b::StrainBridge) = BridgeOutput(b.arrangement, b.gauge_factor, b.offset)

"""
A sensor for pressure: a membrane with four strain gauges.
"""
struct PressureTransducer <: TerminalBlock
    rated_pressure::Float64
    rated_output::Float64
    offset::Float64
    resistance::Float64
    lead_resistance::Float64
    input_capacitance::Float64
end
function settings(::Type{<:PressureTransducer})
    [Setting("rated_pressure", :number, 1e6; unit = "Pa", POSITIVE...,
         help = "Pressure at which it gives the rated output");
     Setting("rated_output", :number, 0.02; unit = "V/V",
         help = "Output per supply at this pressure");
     Setting(
         "offset", :number, 0.0; unit = "V/V", help = "Output per supply without pressure");
     BRIDGE_ENDS]
end
function about(::Type{<:PressureTransducer})
    About("Pressure transducer"; group = "Sensors",
        help = "A membrane with four strain gauges in a full bridge. It gives a small voltage between out_p and out_n in proportion to its supply and to the pressure, which is the input. " *
               BRIDGE_NOTE,
        source = BRIDGE_SOURCE, symbol = "pressure_transducer")
end
terminals(::PressureTransducer) = BRIDGE_TERMINALS
function inports(::PressureTransducer)
    [Port("signal"; unit = "Pa", help = "Pressure on the membrane")]
end
parts(b::PressureTransducer) = bridge_parts(b)
measures(::PressureTransducer) = bridge_measures()
function behaviour(b::PressureTransducer)
    BridgeOutput("full bridge", b.rated_output / b.rated_pressure, b.offset)
end
