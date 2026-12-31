# Sensors, the Peltier element, and a motor that is put together from windings and a rotor.

@testset "a thermocouple" begin
    S, slope, r_, load = 4e-5, 3e-8, 8.0, 1000.0
    c = circuit(
        ["oven" => TemperatureSource(false), "room" => TemperatureSource(false),
            "wires" => Thermocouple(S, slope, r_), "load" => Resistor(load)],
        ["oven.a wires.hot", "room.a wires.cold", "wires.p load.p"], "wires.n load.n")
    hot(t) = 500 + 200sin(3t)
    r = run(c, ("load.voltage", "wires.seebeck_voltage"), 2.0;
        inputs = ["oven_temperature" => hot, "room_temperature" => t -> 295.0], maxstep = 0.05)
    # the integral of the sensitivity from the cold to the hot end
    E(T) = S * (T - 273.15) + slope * (T - 273.15)^2 / 2
    record("HM32", "thermocouple, voltage at a load",
        along(r, "c.load_voltage",
            t -> (E(hot(t)) - E(295.0)) * load / (load + r_)),
        1e-12)
end

@testset "a Peltier element" begin
    S, R, K, C, Th, I = 0.05, 1.5, 0.4, 20.0, 310.0, 3.0
    plate = PeltierElement(S, R, K, C, Th)
    c = circuit(
        ["supply" => CurrentSource(false), "plate" => plate,
            "sink" => TemperatureSource(true),
            "meter" => HeatMeter(), "zero" => Resistor(1e3)],
        ["supply.n plate.p zero.p", "plate.hot meter.a", "meter.b sink.a"],
        "supply.p plate.n zero.n")
    # The terminal for the cold face stays alone: it cools itself.
    join!(place!(c, "alone", OpenEnd()), "alone.a", "plate.cold")
    stop = 400.0
    r = run(c,
        ("plate.cold_temperature", "plate.heat_taken", "plate.heat_given",
            "plate.current", "supply.voltage", "meter.heat_flow"),
        stop;
        inputs = ["supply_current" => t -> I, "sink_temperature" => t -> Th])
    # part of the current goes through the resistor of 1 kΩ, so the plate gets a little less
    i = r["c.plate_current"]
    @test maximum(abs, i .- I) < 0.03
    # C T' = -(S i T - R i^2 / 2 - K (Th - T)) with i = (1000 I - S (Th - T)) / (1000 + R)
    current(T) = (1e3 * I - S * (Th - T)) / (1e3 + R)
    x = [Th]
    x = classical(
        (x, t) -> [-(S * current(x[1]) * x[1] - R * current(x[1])^2 / 2 -
                     K * (Th - x[1])) / C],
        x,
        0.0,
        stop,
        20_000)
    record("HM33", "Peltier element, temperature of the cold face",
        abs(last(r, "c.plate_cold_temperature") / x[1] - 1), 1e-9)
    # first law at any moment: electric power = heat given less heat taken
    P = i .* (S .* (Th .- r["c.plate_cold_temperature"]) .+ R .* i)
    record("HM33", "  electric power against the two heats",
        off(r["c.plate_heat_given"] .- r["c.plate_heat_taken"], P), 1e-12)
    # at the end the heat into the sink is all the power
    record("HM33", "  heat into the sink at the end",
        abs(last(r, "c.meter_heat_flow") / P[end] - 1), 1e-3)
    record("HM33", "  balance", r.energy["c"], 1e-9)
end

"How a mass on a spring with a damper answers a step, from 0 to 1."
function step_answer(t, w, zeta)
    d = w * sqrt(1 - zeta^2)
    return 1 - exp(-zeta * w * t) * (cos(d * t) + zeta * w / d * sin(d * t))
end

@testset "accelerometer and gyro" begin
    f, zeta, a = 800.0, 0.4, 30.0
    w = 2pi * f
    sensor = Accelerometer(natural_frequency = f, damping_ratio = zeta, sensitivity = 0.02,
        output_resistance = 50.0, inner_mass = 1e-3)
    c = circuit(
        ["table" => VelocitySource(false), "sensor" => sensor, "load" => Resistor(950.0)],
        ["table.a sensor.a", "sensor.p load.p"], "sensor.n load.n")
    r = run(c, ("load.voltage", "sensor.reading", "table.force"), 5e-3;
        inputs = ["table_speed" => t -> a * t])
    # The damper takes a part of the force while the inner mass still moves. The spring has the rest.
    record("HM34", "accelerometer at a sudden acceleration",
        along(r, "c.sensor_reading", t -> a * step_answer(t, w, zeta)), 1e-8)
    record("HM34", "  voltage at a load",
        along(r, "c.load_voltage",
            t -> 0.95 * (2.5 + 0.02a * step_answer(t, w, zeta))),
        1e-8)
    record("HM34", "  balance", r.energy["c"], 1e-9)
    r = run(c, ("load.voltage",), 5e-3; inputs = ["table_speed" => t -> 500t])
    @test maximum(r["c.load_voltage"]) ≈ 0.95 * 4.5 && r.events > 1

    gyro = RateGyro(natural_frequency = f, damping_ratio = zeta, sensitivity = 0.2,
        output_resistance = 50.0)
    c = circuit(
        ["table" => SpeedSource(true), "sensor" => gyro, "load" => Resistor(950.0)],
        ["table.a sensor.a", "sensor.p load.p"], "sensor.n load.n")
    r = run(c, ("load.voltage", "table.torque"), 5e-3; inputs = ["table_speed" => t -> 6.0])
    record("HM35", "gyro at a sudden rotation, voltage at a load",
        along(r, "c.load_voltage",
            t -> 0.95 * (2.5 + 0.2 * 6 * step_answer(t, w, zeta))),
        1e-8)
    @test maximum(abs, r["c.table_torque"]) < 1e-12
end

@testset "bridges" begin
    V, R, lead = 5.0, 350.0, 2.0
    "The open voltage of a bridge of four real resistors."
    function four(R1, R2, R3, R4)
        c = circuit(
            ["supply" => VoltageSource(false), "lead" => Resistor(lead),
                "r1" => Resistor(R1), "r2" => Resistor(R2), "r3" => Resistor(R3),
                "r4" => Resistor(R4), "meter" => Resistor(1e12)],
            ["supply.p lead.p", "lead.n r1.p r2.p",
                "r1.n r4.p meter.n", "r2.n r3.p meter.p"],
            "supply.n r3.n r4.n")
        r = run(c, ("meter.voltage",), 1.0; inputs = ["supply_voltage" => t -> V])
        return last(r, "c.meter_voltage")
    end
    function ours(b, signal)
        c = circuit(
            ["supply" => VoltageSource(false), "bridge" => b, "meter" => Resistor(1e12)],
            ["supply.p bridge.p", "bridge.out_p meter.p", "bridge.out_n meter.n"],
            "supply.n bridge.n")
        r = run(c, ("meter.voltage", "bridge.inner_voltage"), 1e-3;
            inputs = ["supply_voltage" => t -> V, "bridge_signal" => t -> signal])
        return last(r, "c.meter_voltage"), last(r, "c.bridge_inner_voltage")
    end
    x = 2.1 * 3e-3                                     # change of a gauge
    up, down = R * (1 + x), R * (1 - x)
    for (arrangement, arms) in (("quarter bridge", (R, R, up, R)),
        ("half bridge", (R, R, up, down)), ("full bridge", (up, down, up, down)))
        b = StrainBridge(; arrangement, gauge_factor = 2.1, resistance = R, lead_resistance = lead)
        # A real bridge with one gauge draws a little less current: its wires lose less by x/1000.
        record("HM36", "$arrangement of strain gauges against four resistors",
            abs(ours(b, 3e-3)[1] / four(arms...) - 1), arrangement == "full bridge" ? 1e-9 :
                                                       2e-5)
    end
    # the example of the lecture notes: 5 V, factor 2, 1.13 mV belong to a strain of 0.000452
    out, inner = ours(StrainBridge(), 0.000452)
    record("HM36", "  example of the lecture notes, in mV", abs(5e3 * out / inner - 1.13), 5e-3)
    b = PressureTransducer(rated_pressure = 2e5, rated_output = 0.03, offset = 0.001)
    out, inner = ours(b, 1.5e5)
    record("HM36", "pressure transducer", abs(out / (inner * (0.001 + 0.03 * 0.75)) - 1), 1e-9)
    @test inner ≈ V * 350 / 351
end

@testset "a proximity sensor" begin
    # A target swings before the sensor and back.
    near_, h, start, A, w = 4e-3, 0.08, 10e-3, 8e-3, 20.0
    # distance = start - A (1 - cos w t) / 2
    for contact in ("closes", "opens")
        sensor = ProximitySensor(; switching_distance = near_, hysteresis = h, contact,
            start_distance = start, resistance = 10.0)
        c = circuit(
            ["target" => VelocitySource(false), "sensor" => sensor, "wall" => Frame(),
                "supply" => VoltageSource(false), "load" => Resistor(990.0)],
            ["target.a sensor.a", "sensor.b wall.a", "supply.p load.p", "load.n sensor.p"],
            "supply.n sensor.n")
        r = run(c, ("sensor.distance", "load.current"), 0.3; maxstep = 0.01,
            inputs = [
                "target_speed" => t -> -A * w * sin(w * t) / 2, "supply_voltage" =>
                    t -> 24.0])
        on, off_ = acos(1 - 2 * (start - near_) / A) / w,
        (2pi - acos(1 - 2 * (start - near_ * (1 + h)) / A)) / w
        i = r["c.load_current"]
        flips = [r.t[k]
                 for k in 2:length(i) if r.t[k] > 1e-3 && abs(i[k] - i[k - 1]) > 1e-3]
        record("HM37", "proximity sensor that $contact, both moments, in seconds",
            max(abs(flips[1] - on), abs(flips[2] - off_)), 1e-8)
        @test i[end] ≈ (contact == "closes" ? 0 : 0.024) atol = 1e-12
    end
end

@testset "a motor of windings and a rotor with magnets" begin
    N, F, Rg, R, J, d = 120.0, 400.0, 2e6, 0.8, 2e-3, 1e-3
    c = Circuit()
    foreach(((name, b),) -> place!(c, name, b),
        ["rotor" => MagnetRotor(3, 1, F, Rg, 0.4), "wheel" => Inertia(J, 0.0),
            "bearing" => RotaryFriction(d, 0.0, 1.0, 1.0), "housing" => Housing(),
            "yoke" => MagneticGround(), "star" => Resistor(1e6)])
    join!(c, "rotor.shaft", "wheel.a", "bearing.a")
    join!(c, "bearing.b", "housing.a")
    for (k, p) in enumerate("abc")
        place!(c, "v$p", VoltageSource(false))
        place!(c, "coil$p", Winding(N, R))
        join!(c, "v$p.p", "coil$p.p")
        ground!(c, "v$p.n")
        join!(c, "coil$p.n", "star.p")
        join!(c, "coil$p.north", "rotor.pole$k")
        join!(c, "coil$p.south", "yoke.a")
    end
    ground!(c, "star.n")
    machine = PermanentMagnetMachine(; resistance = R, inductance_d = N^2 / Rg,
        inductance_q = N^2 / Rg, zero_inductance = N^2 / Rg, magnet_flux = N * F / Rg,
        pole_pairs = 1, connection = "star")
    shaft = Shaft(inertia = J, viscous_friction = d, initial_angle = 0.4)
    wave(t) = [15cos(30t + 20t^2 - 2pi * (k - 1) / 3) for k in 1:3]
    r = simulate(
        [
            "c" =>
                CircuitBlock(c; outputs = ("rotor.speed", "rotor.torque", "rotor.angle",
                    "coila.current")),
            "machine" => machine,
            "shaft" => shaft],
        ["machine.torque" => "shaft.torque", "shaft.angle" => "machine.angle",
            "shaft.speed" => "machine.speed"], 0.3; most = 50_000, reltol = 1e-10,
        inputs = ["c.va_voltage" => t -> wave(t)[1], "c.vb_voltage" => t -> wave(t)[2],
            "c.vc_voltage" => t -> wave(t)[3], "machine.voltage" => wave,
            "shaft.load" => t -> 0.0])
    record(
        "HM38", "motor put together from windings and a rotor, against the machine: speed",
        off(r["c.rotor_speed"], r["shaft.speed"]), 1e-7)
    record("HM38", "  torque", off(r["c.rotor_torque"], r["machine.torque"]), 1e-7)
    record("HM38", "  current", off(r["c.coila_current"], r["machine.current"][1, :]), 1e-7)
    record("HM38", "  balance", r.energy["c"], 1e-9)
end
