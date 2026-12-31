# Motion without friction that sticks: oscillators against matrix exponentials.

@testset "a motor, a gear and a shaft that twists" begin
    J1, J2, n, k, d, T, load = 2e-3, 0.5, 12.0, 300.0, 0.8, 1.5, 4.0
    twist, start = 0.01, 20.0
    c = circuit(
        ["drive" => TorqueSource(), "rotor" => Inertia(J1, start), "gear" => Gear(n),
            "shaft" => TorsionSpring(k, d, twist), "meter" => RotationMeter(0.3),
            "drum" => Inertia(J2, 0.0), "load" => TorqueSource()],
        ["drive.a rotor.a gear.a", "gear.b shaft.a", "shaft.b meter.a",
            "meter.b drum.a load.a"])
    stop = 0.3
    r = run(c,
        ("rotor.speed", "drum.speed", "shaft.torque", "gear.torque",
            "gear.output_torque", "meter.angle", "meter.work", "meter.torque"),
        stop;
        inputs = ["drive_torque" => t -> T, "load_torque" => t -> -load])
    # speeds of rotor and drum, twist, angle of the drum
    A = [-d/(n^2 * J1) d/(n * J1) -k/(n * J1) 0; d/(n * J2) -d/J2 k/J2 0
         1/n -1 0 0; 0 1 0 0]
    x(t) = exact(A, [T / J1, -load / J2, 0, 0], [start, 0, twist, 0.3], t)
    some = 1:7:length(r.t)
    record("HM07", "drive with gear and twisting shaft, both speeds",
        max(off(r["c.rotor_speed"][some], [x(r.t[i])[1] for i in some]),
            off(r["c.drum_speed"][some], [x(r.t[i])[2] for i in some])), 1e-8)
    record("HM07", "  angle of the drum",
        off(r["c.meter_angle"][some], [x(r.t[i])[4] for i in some]), 1e-8)
    torque(t) = (q = x(t); k * q[3] + d * (q[1] / n - q[2]))
    record("HM07", "  torque in the shaft",
        off(r["c.shaft_torque"][some], [torque(r.t[i]) for i in some]), 1e-8)
    @test r["c.gear_output_torque"] ≈ n .* r["c.gear_torque"]
    @test r["c.meter_torque"] ≈ r["c.shaft_torque"]
    # the work through the meter has moved the drum and its load
    w2, turned = last(r, "c.drum_speed"), last(r, "c.meter_angle") - 0.3
    record("HM07", "  work through the meter",
        abs(last(r, "c.meter_work") / (J2 * w2^2 / 2 + load * turned) - 1), 1e-8)
    record("HM07", "  balance", r.energy["c"], 1e-9)
end

@testset "a pinion moves a mass at a spring" begin
    J, m, k, d, radius, start = 1e-3, 2.0, 5e3, 6.0, 0.03, 0.4
    c = circuit(
        ["pinion" => Inertia(J, start / radius), "rack" => RackDrive(radius),
            "meter" => MotionMeter(-0.01), "mass" => Mass(m, start),
            "spring" => LinearSpring(k, d, 0.004)],
        ["pinion.a rack.shaft", "rack.rod meter.a", "meter.b mass.a spring.a"], "spring.b")
    r = run(c,
        ("mass.speed", "meter.position", "meter.force", "pinion.speed", "rack.force",
            "rack.torque", "spring.force"),
        0.4;
        reltol = 1e-11)
    all_ = m + J / radius^2
    A = [-d/all_ -k/all_ 0; 1 0 0; 1 0 0]
    x(t) = exact(A, zeros(3), [start, 0.004, -0.01], t)
    some = 1:7:length(r.t)
    record("HM08", "pinion, rack, mass and spring, speed",
        off(r["c.mass_speed"][some], [x(r.t[i])[1] for i in some]), 1e-8)
    record("HM08", "  position",
        off(r["c.meter_position"][some], [x(r.t[i])[3] for i in some]), 1e-8)
    @test r["c.pinion_speed"] ≈ r["c.mass_speed"] ./ radius
    @test r["c.rack_torque"] ≈ radius .* r["c.rack_force"]
    @test r["c.rack_force"] ≈ r["c.meter_force"]
    record("HM08", "  balance", r.energy["c"], 1e-9)
end

@testset "given speeds" begin
    # a shaft that turns like a sine drives an inertia through a spring
    k, J, w = 50.0, 0.1, 30.0
    c = circuit(
        ["hand" => SpeedSource(false), "shaft" => TorsionSpring(k, 0.0, 0.0),
            "wheel" => Inertia(J, 0.0)], ["hand.a shaft.a", "shaft.b wheel.a"])
    r = run(c, ("hand.torque", "wheel.speed"), 1.0;
        inputs = ["hand_speed" => t -> 10sin(w * t)])
    w0 = sqrt(k / J)
    speed(t) = 10 * (sin(w * t) - w / w0 * sin(w0 * t)) / (1 - (w / w0)^2)
    record("HM09", "wheel behind a spring at a shaft that swings",
        along(r, "c.wheel_speed", speed), 1e-7)
    slope(t) = 10w * (cos(w * t) - cos(w0 * t)) / (1 - (w / w0)^2)
    record("HM09", "  torque that the hand needs",
        along(r, "c.hand_torque", t -> J * slope(t)), 1e-7)
    # a steady speed may be joined to a mass at once
    c = circuit(
        ["belt" => VelocitySource(true), "box" => Mass(3.0, 0.5), "push" => ForceSource()],
        ["belt.a box.a push.a"])
    r = run(c, ("belt.force", "box.speed"), 1.0;
        inputs = ["belt_speed" => t -> 0.5, "push_force" => t -> 2.0])
    @test last(r, "c.belt_force") ≈ -2.0
    # The circuit says that the voltage of a capacitor never depends on a source at once. Beside a
    # steady source it does, and then the output is wrong as long as nothing else needs the source.
    @test_broken last(r, "c.box_speed") ≈ 0.5
end
