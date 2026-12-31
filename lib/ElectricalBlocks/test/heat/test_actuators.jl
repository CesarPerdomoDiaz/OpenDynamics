# Actuators: solenoid, piezo, drives and the linear motor.

"Runge and Kutta of order 4, for separate equations x' = f(x, t)."
function classical(f, x, from, to, steps)
    h = (to - from) / steps
    for k in 1:steps
        t = from + (k - 1) * h
        k1 = f(x, t)
        k2 = f(x + h / 2 * k1, t + h / 2)
        k3 = f(x + h / 2 * k2, t + h / 2)
        k4 = f(x + h * k3, t + h)
        x += h / 6 * (k1 + 2k2 + 2k3 + k4)
    end
    return x
end

"A meter for current and charge, for these tests."
struct Integral <: TerminalBlock end
function EB.about(::Type{Integral})
    EB.About("Charge"; group = "Test", help = "Counts charge.", source = "None")
end
EB.terminals(::Integral) = ["a", "b"]
EB.parts(::Integral) = [EB.Circuits.transformer("", 1, 2, 1, 1, 1.0)]
EB.measures(::Integral) = ["current" => (1, :i)]
struct ChargeCount <: SignalBlock end
function EB.about(::Type{ChargeCount})
    EB.About("Count"; group = "Test", help = "Counts charge.", source = "None")
end
EB.inports(::ChargeCount) = [EB.Port("current"; unit = "A")]
EB.outports(::ChargeCount) = [EB.Port("charge"; unit = "C")]
EB.feedthrough(::ChargeCount) = [false]
EB.initial_continuous(::ChargeCount) = [0.0]
EB.outputs!(y, ::ChargeCount, x, z, u, t) = (y[1][] = x[1]; nothing)
EB.derivatives!(dx, ::ChargeCount, x, z, u, t) = (dx[1] = u[1][]; nothing)
EB.behaviour(::Integral) = ChargeCount()
EB.publish!(Integral)

@testset "a solenoid" begin
    N, A, g, r_, iron = 800.0, 2e-4, 5e-4, 6.0, 500.0
    coil = Solenoid(r_, iron, N, A, g, 4e-3)
    V = 24.0
    L(gap) = MU0 * A * N^2 / (g + gap)
    # held fast: a coil with a resistance beside it
    c = circuit(["supply" => VoltageSource(true), "coil" => coil, "wall" => Frame()],
        ["supply.p coil.p", "coil.rod wall.a"], "supply.n coil.n")
    r = run(c, ("coil.current", "coil.coil_current", "coil.force", "wall.force"), 0.05;
        inputs = ["supply_voltage" => t -> V])
    beside = r_ * iron / (r_ + iron)
    i(t) = V / r_ * (1 - exp(-beside / L(4e-3) * t))
    record("HM26", "solenoid that is held, current of its turns",
        along(r, "c.coil_coil_current", i), 1e-8)
    record(
        "HM26", "  force", along(r, "c.wall_force",
            t -> -MU0 * A * N^2 * i(t)^2 / (2 * (g + 4e-3)^2)), 1e-8)
    record("HM26", "  balance", r.energy["c"], 1e-9)
    # It pulls a mass against a spring, until just before the stop. Then the supply is taken away by
    # an open switch, and the spring pushes the plunger out again.
    m, k, d, start = 0.05, 400.0, 1.0, 2e-3
    c = circuit(
        ["supply" => VoltageSource(true), "switch" => IdealSwitch(0.0), "coil" => coil,
            "plunger" => Mass(m, 0.0), "spring" => LinearSpring(k, d, start), "wall" =>
                Frame()],
        ["supply.p switch.a", "switch.b coil.p", "coil.rod plunger.a spring.b",
            "spring.a wall.a"], "supply.n coil.n")
    opens, stop = 0.0035, 0.015
    r = run(c, ("coil.gap", "coil.flux", "plunger.speed"),
        stop; stops = [opens], reltol = 1e-11,
        abstol = 1e-14, inputs = ["supply_voltage" => t -> V,
            "switch_gate" => t -> t < opens ? 1.0 : 0.0])
    # states: flux linkage, gap, speed; the spring pushes outwards
    function slope(x, on)
        i, dR = x[1] / L(x[2]), x[1]^2 / (2MU0 * A * N^2)
        v = on ? (V - r_ * i) * iron / (r_ + iron) : -iron * i
        push = k * (start - (x[2] - 4e-3))
        return [v, x[3], (push - d * x[3] - dR) / m]
    end
    x = classical((x, t) -> slope(x, true), [0.0, 4e-3, 0.0], 0.0, opens, 20_000)
    @test 0 < x[2] < 4e-3
    x = classical((x, t) -> slope(x, false), x, opens, stop, 20_000)
    record("HM27", "solenoid with mass and spring: gap at the end, in mm",
        1e3 * abs(last(r, "c.coil_gap") - x[2]), 1e-7)
    record("HM27", "  speed", abs(last(r, "c.plunger_speed") / x[3] - 1), 1e-7)
    record("HM27", "  balance", r.energy["c"], 1e-9)
    # Pulled home against a stop, it stays there with the force of the closed gap. Without
    # saturation 24 V would pull with 5 kN there, so this one gets 6 V.
    c = circuit(
        ["supply" => VoltageSource(true), "coil" => coil, "plunger" => Mass(m, 0.0),
            "stop" => LinearStop(-4e-3, 1.0, 1e7, 500.0, 0.0), "wall" => Frame()],
        ["supply.p coil.p", "coil.rod plunger.a stop.a", "stop.b wall.a"], "supply.n coil.n")
    r = run(c, ("coil.gap", "stop.force"), 1.5; most = 100_000,
        inputs = ["supply_voltage" => t -> 6.0])
    home = last(r, "c.coil_gap")
    @test -1e-4 < home < 0
    record("HM27", "  force at home",
        abs(last(r, "c.stop_force") * 2 * (g + home)^2 /
            (MU0 * A * N^2 * (6.0 / r_)^2) + 1),
        1e-6)
    c = circuit(
        ["supply" => VoltageSource(true), "coil" => coil, "plunger" => Mass(m, 0.0)],
        ["supply.p coil.p", "coil.rod plunger.a"], "supply.n coil.n")
    @test_throws "Put a stop beside it" run(c, ("coil.gap",), 0.3;
        inputs = ["supply_voltage" => t -> V])
end

@testset "piezo actuators" begin
    V, m, d, wire = 80.0, 0.02, 40.0, 5.0
    stack = PiezoStack(lead_resistance = wire, damping = d)
    sheet = (stroke = 2e-5, force = 1000.0, volts = 100.0, C = 5e-6)
    k, a = sheet.force / sheet.stroke, sheet.force / sheet.volts
    C = sheet.C - a^2 / k
    # free to move, with a mass: voltage, speed and stroke
    A = [-1/(wire * C) -a/C 0; a/m -d/m -k/m; 0 1 0]
    x(t) = exact(A, [V / (wire * C), 0, 0], zeros(3), t)
    c = circuit(
        ["supply" => VoltageSource(true), "stack" => stack, "wall" => Frame(),
            "tip" => Mass(m, 0.0), "meter" => MotionMeter(0.0)],
        ["supply.p stack.p", "stack.a wall.a", "stack.b meter.a", "meter.b tip.a"],
        "supply.n stack.n")
    r = run(
        c, ("meter.position", "stack.inner_voltage", "stack.current"), 2e-3; reltol = 1e-11,
        abstol = 1e-15, inputs = ["supply_voltage" => t -> V])
    some = 1:11:length(r.t)
    record("HM28", "piezo stack moves a mass, stroke",
        off(r["c.meter_position"][some], [x(r.t[i])[3] for i in some]), 1e-8)
    record("HM28", "  voltage inside",
        off(r["c.stack_inner_voltage"][some], [x(r.t[i])[1] for i in some]), 1e-8)
    record("HM28", "  balance", r.energy["c"], 1e-9)
    r = run(c, ("meter.position",), 0.05; inputs = ["supply_voltage" => t -> V])
    record("HM28", "  stroke at rest, as in the data sheet",
        abs(last(r, "c.meter_position") / (sheet.stroke * V / sheet.volts) - 1), 1e-7)
    # held fast it pushes, and the charge is that of the clamped capacitance
    c = circuit(["supply" => VoltageSource(true), "stack" => stack, "wall" => Frame()],
        ["supply.p stack.p", "stack.a stack.b wall.a"], "supply.n stack.n")
    r = run(c, ("stack.force",), 1e-3; inputs = ["supply_voltage" => t -> V])
    @test last(r, "c.stack_force") ≈ sheet.force * V / sheet.volts

    # From the material: a force without voltage gives the charge that the catalogue names, and the
    # stroke per volt is the same number as the charge per newton.
    F = 0.02
    L_, T, d31 = 0.03, 5e-4, 2e-10
    for (name, b, coefficient, force, mass) in (
        ("bender in parallel", PiezoBender(given_by = "material", damping = 1.0),
        3L_^2 * d31 / T^2, F, 1e-3),
        ("bender in series",
        PiezoBender(given_by = "material", connection = "series", damping = 1.0),
        3L_^2 * d31 / 2T^2, F, 1e-3),
        ("stack", PiezoStack(given_by = "material", damping = 1e4), 200 * 5e-10, 100.0,
        1.0))
        c = circuit(
            ["wire" => Resistor(1000.0), "piezo" => b, "wall" => Frame(),
                "press" => ForceSource(), "meter" => MotionMeter(0.0), "tip" =>
                    Mass(mass, 0.0),
                "count" => Integral()],
            ["piezo.p count.a", "count.b wire.p", "piezo.a wall.a",
                "press.a meter.a", "meter.b tip.a piezo.b"], "wire.n piezo.n")
        r = run(c, ("count.charge", "meter.position"), 0.08;
            inputs = ["press_force" => t -> force])
        record("HM29", "piezo $name, charge per force",
            abs(abs(last(r, "c.count_charge")) / force / coefficient - 1), 1e-7)
        record("HM29", "  balance", r.energy["c"], 1e-9)
    end
    c = circuit(
        ["supply" => VoltageSource(true),
            "table" => PiezoRotor(damping = 0.02, lead_resistance = 100.0),
            "wall" => Housing(), "mirror" => Inertia(1e-6, 0.0), "meter" =>
                RotationMeter(0.0)],
        ["supply.p table.p", "table.a wall.a", "table.b meter.a", "meter.b mirror.a"],
        "supply.n table.n")
    r = run(c, ("meter.angle",), 0.02; inputs = ["supply_voltage" => t -> 50.0])
    record("HM29", "piezo table, angle at rest",
        abs(last(r, "c.meter_angle") / 1e-3 - 1), 1e-7)
    @test_throws "capacitance is too small" PiezoStack(capacitance = 1e-6)
end

@testset "an actuator with its electronics" begin
    T, tau, J, wire, V = 2.0, 0.01, 0.05, 0.1, 48.0
    drive = RotaryActuator(
        largest_torque = 5.0, largest_power = 100.0, time_constant = tau,
        standby_power = 4.0, loss = 0.5, inertia = J, input_resistance = wire,
        start_voltage = V, lowest_voltage = 20.0, restart_voltage = 24.0)
    c = circuit(
        ["supply" => VoltageSource(false),
            "motor" => drive, "meter" => RotationMeter(0.0),
            "end" => OpenEnd()],
        ["supply.p motor.p", "motor.shaft meter.a", "meter.b end.a"],
        "supply.n motor.n")
    outputs = (
        "motor.speed", "motor.drive", "motor.current", "motor.inner_voltage", "motor.on")
    r = run(c, outputs, 0.5; inputs = [
        "supply_voltage" => t -> V, "motor_reference" => t -> T])
    record("HM30", "actuator, speed with a torque that follows",
        along(r, "c.motor_speed", t -> T / J * (t - tau * (1 - exp(-t / tau)))), 1e-8)
    record("HM30", "  balance", r.energy["c"], 1e-9)
    # With a large reference first the torque is the limit, then the power. At the end of a long run
    # the current follows from the balance of power: P = v i, and v = V - R i.
    r = run(c, outputs, 5.0; most = 100_000,
        inputs = ["supply_voltage" => t -> V, "motor_reference" => t -> 50.0])
    torque, speed = last(r, "c.motor_drive"), last(r, "c.motor_speed")
    x = classical((x, t) -> [(min(5.0, 100.0 / max(x[2], 1e-9)) - x[1]) / tau, x[1] / J],
        [0.0, 0.0], 0.0, 5.0, 100_000)
    record("HM30", "  torque and speed at the largest power, against separate equations",
        max(abs(torque / x[1] - 1), abs(speed / x[2] - 1)), 1e-7)
    @test torque * speed < 1.01 * 100
    P = torque * speed + 4.0 + 0.5torque^2
    record("HM30", "  current for it",
        abs(last(r, "c.motor_current") /
            ((V - sqrt(V^2 - 4wire * P)) / 2wire) - 1), 1e-6)
    # the supply fails and comes back
    r = run(c, outputs, 0.4; stops = [0.1, 0.3], maxstep = 1e-3,
        inputs = [
            "supply_voltage" => t -> 0.1 <= t < 0.3 ? 10.0 : V, "motor_reference" => t -> T])
    on = r["c.motor_on"]
    at(t) = on[findlast(<=(t), r.t)]
    @test at(0.05) == 1 && at(0.2) == 0 && at(0.39) == 1
    fails, back = when(r, "c.motor_on", ==(0); from = 0.05),
    when(r, "c.motor_on", ==(1); from = 0.2)
    C = 1e-3
    record("HM30", "  moment at which it is on again, in seconds",
        abs(back - 0.3 - wire * C * log((V - 10) / (V - 24))), 1e-9)
    @test 0.1 < fails < 0.101
    # the same in a line
    line = LinearActuator(largest_force = 5.0, largest_power = 100.0, time_constant = tau,
        standby_power = 4.0, loss = 0.5, mass = J, input_resistance = wire, start_voltage = V,
        lowest_voltage = 20.0, restart_voltage = 24.0)
    c = circuit(["supply" => VoltageSource(false), "motor" => line, "end" => OpenEnd()],
        ["supply.p motor.p", "motor.rod end.a"], "supply.n motor.n")
    q = run(c, outputs, 0.5; inputs = [
        "supply_voltage" => t -> V, "motor_reference" => t -> T])
    record("HM30", "  the actuator in a line gives the same",
        along(q, "c.motor_speed", t -> T / J * (t - tau * (1 - exp(-t / tau)))), 1e-8)
    @test_throws "has to be above" RotaryActuator(lowest_voltage = 20.0, restart_voltage = 15.0)
end

@testset "a linear motor is a machine that is rolled out" begin
    pitch, flux, R, L, L0, m, d = 0.03, 0.08, 0.7, 4e-3, 1e-3, 1.2, 0.5
    radius = pitch / pi
    for connection in ("star", "delta")
        motor = LinearMotor(;
            connection, resistance = R, inductance = L, zero_inductance = L0,
            magnet_flux = flux, pole_pitch = pitch, mass = m, damping = d, start_speed = 1.0)
        c = Circuit()
        place!(c, "motor", motor)
        for (k, p) in enumerate("abc")
            place!(c, "v$p", VoltageSource())
            join!(c, "v$p.p", "motor.$p")
            ground!(c, "v$p.n")
        end
        place!(c, "load", LinearFriction(1.0, 0.0, 1.0, 0.1))
        join!(c, "motor.rod", "load.a")
        ground!(c, "load.b")
        machine = PermanentMagnetMachine(;
            resistance = R, inductance_d = L, inductance_q = L,
            zero_inductance = L0, magnet_flux = flux, pole_pairs = 1, connection)
        shaft = Shaft(inertia = m * radius^2, viscous_friction = (d + 1.0) * radius^2,
            initial_speed = 1.0 / radius)
        wave(t) = [20cos(100t + 5t^2 - 2pi * (k - 1) / 3) for k in 1:3]
        r = simulate(
            [
                "c" => CircuitBlock(c; outputs = ("motor.speed", "motor.position",
                    "motor.force")),
                "machine" => machine,
                "shaft" => shaft],
            ["machine.torque" => "shaft.torque", "shaft.angle" => "machine.angle",
                "shaft.speed" => "machine.speed"], 0.2; most = 50_000, reltol = 1e-10,
            inputs = ["c.va_voltage" => t -> wave(t)[1], "c.vb_voltage" => t -> wave(t)[2],
                "c.vc_voltage" => t -> wave(t)[3], "machine.voltage" => wave, "shaft.load" =>
                    t -> 0.0])
        record("HM31", "linear motor in $connection against the turning machine, speed",
            off(r["c.motor_speed"], radius .* r["shaft.speed"]), 1e-7)
        record("HM31", "  force", off(r["c.motor_force"], r["machine.torque"] ./ radius), 1e-7)
        record("HM31", "  balance", r.energy["c"], 1e-9)
    end
end
