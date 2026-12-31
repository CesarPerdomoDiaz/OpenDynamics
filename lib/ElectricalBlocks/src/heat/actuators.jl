# Actuators of which only the outside is known: a motor with its own electronics that gives the torque
# or force it is asked for, as far as it can. And the linear motor with magnets.

"""
A motor with its electronics: torque or force on demand, and the current that it takes for that.
"""
struct ServoDrive <: DueBlock
    largest::Float64
    largest_power::Float64
    time_constant::Float64
    standby_power::Float64
    loss::Float64
    lowest_voltage::Float64
    restart_voltage::Float64
    turning::Bool
end
function servo_settings(name, what, unit, value, loss_unit, loss)
    [
        Setting(name, :number, value; unit, help = "Largest $what in both directions",
            POSITIVE...),
        Setting("largest_power", :number, 500.0; unit = "W", POSITIVE...,
            help = "Largest mechanical power in both directions. It limits the $what at high speed"),
        Setting("time_constant", :number, 2e-3; unit = "s", POSITIVE...,
            help = "Time constant with which the $what follows"),
        Setting("standby_power", :number, 5.0; unit = "W", NONNEGATIVE...,
            help = "Power that it takes while it gives no $what"),
        Setting("loss", :number, loss; unit = loss_unit, NONNEGATIVE...,
            help = "Loss divided by the square of the $what"),
        Setting("lowest_voltage", :number, 12.0; unit = "V", POSITIVE...,
            help = "Below this voltage inside it turns itself off"),
        Setting("restart_voltage", :number, 16.0; unit = "V", POSITIVE...,
            help = "Above this voltage it turns itself on again")]
end
function settings(::Type{<:ServoDrive})
    [servo_settings("largest", "torque or force", "", 5.0, "", 1.0);
     Setting("turning", :flag, true; help = "Rotation, or motion in a line?")]
end
const SERVO_SOURCE = "Balance of power: voltage · current = torque · speed + standby power + loss · torque². The torque follows with one time constant, within its limits"
function about(::Type{<:ServoDrive})
    About("Drive of an actuator"; group = "Actuators",
        help = "Torque or force on demand, and the current for it.", source = SERVO_SOURCE)
end
function inports(b::ServoDrive)
    [Port("reference"; unit = effort_unit(b), help = "Torque or force that is wanted"),
        Port("speed"; unit = b.turning ? "rad/s" : "m/s", help = "Speed"),
        Port("inner_voltage"; unit = "V", help = "Voltage of the capacitor inside")]
end
function outports(b::ServoDrive)
    [Port("drive"; unit = effort_unit(b), help = "Torque or force that it gives"),
        Port("inner_current"; unit = "A", help = "Current out of the capacitor inside"),
        Port("on"; help = "1 while it works, 0 while the voltage is too low")]
end
feedthrough(::ServoDrive) = [false, true, true]
# States: the torque or force, whether it is on, and the side of the event. It begins switched off
# and turns itself on just after the start, if there is enough voltage.
initial_continuous(::ServoDrive) = [0.0, 0.0, 1.0]
initial_discrete(::ServoDrive) = [0.0]
start!(x, z, ::ServoDrive, u, t) = (z[1] = t; nothing)
is_on(x) = x[2] > 0.5
servo_loss(b::ServoDrive, x) = b.standby_power + b.loss * x[1]^2
function outputs!(y, b::ServoDrive, x, z, u, t)
    y[1][] = x[1]
    y[2][] = is_on(x) ? (x[1] * u[2][] + servo_loss(b, x)) / u[3][] : zero(x[1] * u[3][])
    y[3][] = is_on(x)
    return nothing
end
function derivatives!(dx, b::ServoDrive, x, z, u, t)
    v = abs(u[2][])
    most = b.largest * v > b.largest_power ? b.largest_power / v : b.largest + zero(v)
    dx[1] = is_on(x) ? (clamp(u[1][], -most, most) - x[1]) / b.time_constant : zero(x[1])
    dx[2] = dx[3] = 0
    return nothing
end
function is_due(b::ServoDrive, x, z, u, t)
    t > z[1] || return false
    return is_on(x) ? u[3][] < b.lowest_voltage : u[3][] > b.restart_voltage
end
function handle!(x, b::ServoDrive, z, u, t)
    x[1], x[2] = 0, !is_on(x)
    return nothing
end
function balance(b::ServoDrive, x, z, u, t)
    lost = is_on(x) ? servo_loss(b, x) : zero(x[1])
    return (; supplied = lost, lost, stored = zero(lost))
end

const SERVO_INPUT = [
    Setting("input_resistance", :number, 0.05; unit = "Ω", NONNEGATIVE...,
        help = "Resistance of the wires to the capacitor inside. Without it, only a source that changes in steps may be joined directly"),
    Setting("input_capacitance", :number, 1e-3; unit = "F", POSITIVE...,
        help = "Capacitor inside, at the supply"),
    Setting("start_voltage", :number, 0.0; unit = "V",
        help = "Voltage of this capacitor at the start")]
function check_servo(T, lowest, restart)
    restart > lowest ||
        refuse(T, "\"restart_voltage\" has to be above \"lowest_voltage\".")
end
"Supply, capacitor and moving body. The references are input 1, the outputs of the drive follow."
function servo(b, body)
    q = Assembly(b)
    from = ammeter!(q, "input", 1)
    if b.input_resistance > 0
        m = node!(q)
        add!(q, Circuits.resistor("wires", from, m, b.input_resistance))
        from = m
    end
    add!(q, Circuits.capacitor("link", from, 2, b.input_capacitance; x0 = b.start_voltage))
    add!(q, Circuits.currentsource("supply", from, 2; input = 3))
    add!(q, Circuits.capacitor("body", 3, 0, body))
    add!(q, Circuits.currentsource("drive", 0, 3; input = 2))
    return q.list
end
function servo_measures(b, quantity)
    k = b.input_resistance > 0 ? 3 : 2
    return ["current" => (1, :i, "Current into p"),
        "inner_voltage" => (k, :v, "Voltage of the capacitor inside"),
        "speed" => (k + 2, quantity, "Speed")]
end
const SERVO_HELP = "with its electronics, seen from outside. It gives what the input asks for, within its largest torque or force and its largest power, and takes the power for that from the supply. While it brakes, it gives power back. If the voltage is too low, it turns itself off."

"""
A motor with its electronics that gives the torque it is asked for.
"""
struct RotaryActuator <: TerminalBlock
    largest_torque::Float64
    largest_power::Float64
    time_constant::Float64
    standby_power::Float64
    loss::Float64
    lowest_voltage::Float64
    restart_voltage::Float64
    input_resistance::Float64
    input_capacitance::Float64
    start_voltage::Float64
    inertia::Float64
    function RotaryActuator(T, P, tau, standby, loss, lowest, restart, more...)
        check_servo(RotaryActuator, lowest, restart)
        return new(T, P, tau, standby, loss, lowest, restart, more...)
    end
end
function settings(::Type{<:RotaryActuator})
    [servo_settings("largest_torque", "torque", "N·m", 5.0, "W/(N·m)²", 1.0); SERVO_INPUT;
     Setting("inertia", :number, 1e-3; unit = "kg·m²", help = "Inertia of its own",
         POSITIVE...)]
end
function about(::Type{<:RotaryActuator})
    About("Actuator that turns"; group = "Actuators", help = "A motor " * SERVO_HELP,
        source = SERVO_SOURCE, symbol = "rotary_actuator")
end
terminals(::RotaryActuator) = ["p", "n", "shaft"]
kinds(::RotaryActuator) = [:electric, :electric, :rotation]
function inports(::RotaryActuator)
    [Port("reference"; unit = "N*m", help = "Torque that is wanted")]
end
parts(b::RotaryActuator) = servo(b, b.inertia)
measures(b::RotaryActuator) = servo_measures(b, :speed)
function behaviour(b::RotaryActuator)
    ServoDrive(b.largest_torque, b.largest_power, b.time_constant, b.standby_power, b.loss,
        b.lowest_voltage, b.restart_voltage, true)
end

"""
An actuator with its electronics that gives the force it is asked for.
"""
struct LinearActuator <: TerminalBlock
    largest_force::Float64
    largest_power::Float64
    time_constant::Float64
    standby_power::Float64
    loss::Float64
    lowest_voltage::Float64
    restart_voltage::Float64
    input_resistance::Float64
    input_capacitance::Float64
    start_voltage::Float64
    mass::Float64
    function LinearActuator(F, P, tau, standby, loss, lowest, restart, more...)
        check_servo(LinearActuator, lowest, restart)
        return new(F, P, tau, standby, loss, lowest, restart, more...)
    end
end
function settings(::Type{<:LinearActuator})
    [servo_settings("largest_force", "force", "N", 500.0, "W/N²", 1e-4); SERVO_INPUT;
     Setting("mass", :number, 0.5; unit = "kg", help = "Mass of its own that moves",
         POSITIVE...)]
end
function about(::Type{<:LinearActuator})
    About("Actuator in a line"; group = "Actuators",
        help = "An actuator that pushes and pulls, " * SERVO_HELP, source = SERVO_SOURCE,
        symbol = "linear_actuator")
end
terminals(::LinearActuator) = ["p", "n", "rod"]
kinds(::LinearActuator) = [:electric, :electric, :translation]
function inports(::LinearActuator)
    [Port("reference"; unit = "N", help = "Force that is wanted")]
end
parts(b::LinearActuator) = servo(b, b.mass)
measures(b::LinearActuator) = servo_measures(b, :velocity)
function behaviour(b::LinearActuator)
    ServoDrive(b.largest_force, b.largest_power, b.time_constant, b.standby_power, b.loss,
        b.lowest_voltage, b.restart_voltage, false)
end

# ---------------------------------------------------------------- linear motor

const MOTOR_POSITION = [
    Setting("magnet_flux", :number, 0.05; unit = "V*s", NONNEGATIVE...,
        help = "Flux linkage of one winding with the magnets, largest value"),
    Setting("pole_pitch", :number, 0.02; unit = "m", POSITIVE...,
        help = "Distance from a north pole to the next south pole"),
    Setting("start_position", :number, 0.0; unit = "m",
        help = "Position at the start. At 0 a north pole stands on winding a")]
"What magnets that move in a line do to three windings: induced voltages and force."
struct MovingMagnets <: SignalBlock
    magnet_flux::Float64
    pole_pitch::Float64
    start_position::Float64
end
settings(::Type{<:MovingMagnets}) = MOTOR_POSITION
const THRUST = "Thrust 3π/(2·pole pitch)·(flux d·current q − flux q·current d): Y. Zhou and others, End Effect Analysis of a Slot-Less Long-Stator Permanent Magnet Linear Synchronous Motor, Symmetry 13 (2021) 1939, equation 14. Here it is written for the three windings, with a sinusoidal flux"
function about(::Type{<:MovingMagnets})
    About("Moving magnets"; group = "Actuators",
        help = "Induced voltages and force of magnets that move along three windings.",
        source = THRUST)
end
function inports(::MovingMagnets)
    [Port("speed"; unit = "m/s", help = "Speed of the rod"),
        Port("winding_current"; size = (3,), unit = "A", help = "Currents of the windings")]
end
function outports(::MovingMagnets)
    [
        Port("induced_voltage"; size = (3,), unit = "V", help = "Voltages that the magnets induce"),
        Port("force"; unit = "N", help = "Force of the windings on the rod"),
        Port("position"; unit = "m", help = "Position of the rod")]
end
initial_continuous(b::MovingMagnets) = [b.start_position]
"How the flux linkage of winding k changes with the position."
function flux_slope(b::MovingMagnets, x, k)
    -b.magnet_flux * pi / b.pole_pitch * sin(pi * x[1] / b.pole_pitch - 2pi * (k - 1) / 3)
end
function outputs!(y, b::MovingMagnets, x, z, u, t)
    force = zero(x[1] * u[2][1])
    for k in 1:3
        s = flux_slope(b, x, k)
        y[1][k] = s * u[1][]
        force += s * u[2][k]
    end
    y[2][], y[3][] = force, x[1]
    return nothing
end
derivatives!(dx, ::MovingMagnets, x, z, u, t) = (dx[1] = u[1][]; nothing)

const WINDING_CONNECTIONS = ["star", "star with neutral", "delta"]
"""
A synchronous motor with magnets, rolled out into a line.
"""
struct LinearMotor <: TerminalBlock
    connection::String
    resistance::Float64
    inductance::Float64
    zero_inductance::Float64
    magnet_flux::Float64
    pole_pitch::Float64
    start_position::Float64
    mass::Float64
    damping::Float64
    start_speed::Float64
end
function settings(::Type{<:LinearMotor})
    [Setting("connection", :choice, "star"; options = WINDING_CONNECTIONS,
         help = "Connection of the windings. In delta, winding a lies between the terminals a and b");
     Setting("resistance", :number, 1.0; unit = "Ω", help = "Resistance of one winding",
         NONNEGATIVE...);
     Setting("inductance", :number, 5e-3; unit = "H", POSITIVE...,
         help = "Inductance that three currents with the sum zero see, the same in all positions");
     Setting("zero_inductance", :number, 1e-3; unit = "H", POSITIVE...,
         help = "Inductance for a current that is the same in all windings. It counts with a neutral or in delta");
     MOTOR_POSITION;
     Setting("mass", :number, 1.0; unit = "kg", help = "Mass of what moves", POSITIVE...);
     Setting("damping", :number, 0.0; unit = "N·s/m", NONNEGATIVE...,
         help = "Friction force that grows with the speed, per speed");
     Setting("start_speed", :number, 0.0; unit = "m/s", help = "Speed at the start")]
end
function about(::Type{<:LinearMotor})
    About("Linear motor with magnets"; group = "Actuators",
        help = "A synchronous motor with magnets that moves in a line. Its magnets lie on the surface, so its inductance does not depend on the position. Saturation, cogging and the ends of the motor are left out.",
        source = THRUST, symbol = "linear_motor")
end
function terminals(b::LinearMotor)
    b.connection == "star with neutral" ? ["a", "b", "c", "n", "rod"] :
    ["a", "b", "c", "rod"]
end
kinds(b::LinearMotor) = [fill(:electric, length(terminals(b)) - 1); :translation]
function behaviour(b::LinearMotor)
    MovingMagnets(b.magnet_flux, b.pole_pitch, b.start_position)
end
function motor_assembly(b::LinearMotor)
    q, rod = Assembly(b), length(terminals(b))
    star = b.connection == "star" ? node!(q) : 4
    coils = map(1:3) do k
        from, to = k, b.connection == "delta" ? mod1(k + 1, 3) : star
        if b.resistance > 0
            m = node!(q)
            add!(q, Circuits.resistor("resistance$k", from, m, b.resistance))
            from = m
        end
        m = node!(q)
        add!(q, Circuits.source("induced$k", m, to; input = k))
        add!(q, Circuits.inductor("winding$k", from, m,
            (2b.inductance + b.zero_inductance) / 3))
    end
    M = (b.zero_inductance - b.inductance) / 3
    M == 0 || append!(q.coupled, [(coils[i], coils[j]) => M
                        for (i, j) in ((1, 2), (1, 3), (2, 3))])
    add!(q, Circuits.capacitor("mass", rod, 0, b.mass; x0 = b.start_speed))
    b.damping > 0 && add!(q, Circuits.resistor("friction", rod, 0, 1 / b.damping))
    add!(q, Circuits.currentsource("thrust", 0, rod; input = 4))
    return q
end
parts(b::LinearMotor) = motor_assembly(b).list
couplings(b::LinearMotor) = motor_assembly(b).coupled
function measures(b::LinearMotor)
    [
        "winding_current" =>
            ([at(b, "winding$k") for k in 1:3], :i, "Currents of the windings"),
        "speed" => (at(b, "mass"), :velocity, "Speed of the rod")]
end
