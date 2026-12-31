# A clutch closes, holds, gives way and opens.

@testset "a clutch joins two wheels" begin
    J1, J2, w1, cap, ratio = 0.02, 0.03, 100.0, 5.0, 1.4
    c = circuit(
        ["motor" => TorqueSource(), "one" => Inertia(J1, w1),
            "clutch" => Clutch(cap, ratio, 1.0),
            "two" => Inertia(J2, 0.0)], ["motor.a one.a clutch.a", "clutch.b two.a"])
    closes, pulls, opens, stop, slope = 0.1, 0.6, 1.0, 1.2, 60.0
    r = run(c, ("one.speed", "two.speed", "clutch.torque", "clutch.difference"), stop;
        stops = [closes, pulls, opens], maxstep = 0.01,
        inputs = ["motor_torque" => t -> pulls <= t < opens ? slope * (t - pulls) : 0.0,
            "clutch_pressure" => t -> closes <= t < opens ? 1.0 : 0.0])
    # slip until both turn alike
    locks = closes + w1 / (cap * (1 / J1 + 1 / J2))
    together = J1 * w1 / (J1 + J2)
    record("HM14", "clutch, moment at which both wheels turn alike, in seconds",
        abs(when(r, "c.clutch_difference", v -> abs(v) < 1e-9; from = closes + 1e-6) -
            locks),
        1e-8)
    at(name, t) = r[name][findlast(<=(t), r.t)]
    record("HM14", "  their speed then",
        abs(at("c.one_speed", pulls) / together - 1), 1e-9)
    # the motor pulls harder and harder until the clutch gives way
    share = J2 / (J1 + J2)
    slips = pulls + ratio * cap / (share * slope)
    @test slips < opens
    record("HM14", "  moment at which it gives way, in seconds",
        abs(r.t[findfirst(i -> r.t[i] > pulls && abs(r["c.clutch_difference"][i]) > 1e-7,
            eachindex(r.t)) - 1] - slips), 1e-7)
    # both speeds until it opens, then without any torque
    before = together + slope * (slips - pulls)^2 / 2 / (J1 + J2)
    one = before +
          (slope * ((opens - pulls)^2 - (slips - pulls)^2) / 2 -
           cap * (opens - slips)) / J1
    two = before + cap * (opens - slips) / J2
    record("HM14", "  both speeds at the end",
        max(abs(last(r, "c.one_speed") / one - 1), abs(last(r, "c.two_speed") / two - 1)), 1e-7)
    @test maximum(abs, r["c.clutch_torque"][r.t .< closes]) < 1e-12
    record("HM14", "  balance", r.energy["c"], 1e-9)
end

@testset "a brake that is pressed slowly" begin
    # The torque grows from zero, once on a wheel that turns and once on one at rest.
    J, T, w0, rise = 0.05, 8.0, 40.0, 2.0
    for (speed, load) in ((w0, 0.0), (0.0, 0.0), (0.0, -1.0), (-w0, 0.0))
        c = circuit(
            ["wheel" => Inertia(J, speed), "load" => TorqueSource(),
                "brake" => Clutch(T, 1.0, 1.0), "housing" => Housing()],
            ["wheel.a load.a brake.a", "brake.b housing.a"])
        r = run(c, ("wheel.speed", "brake.torque", "housing.torque"), 1.0; maxstep = 0.01,
            inputs = ["brake_pressure" => t -> rise * t, "load_torque" => t -> load])
        # J w' = load - sign(w) T rise t, until it rests; at rest from 1/16 s on it could hold 1 N m
        ends = load == 0 ? sqrt(2J * abs(speed) / (T * rise)) : 2 * abs(load) / (T * rise)
        name = "brake, start at $speed rad/s, load $load N*m"
        record("HM15", name * ", moment of rest in seconds",
            speed == load == 0 ? maximum(abs, r["c.wheel_speed"]) :
            abs(when(r, "c.wheel_speed", v -> abs(v) < 1e-9; from = 1e-3) - ends), 1e-7)
        @test abs(last(r, "c.wheel_speed")) < 1e-12
        @test last(r, "c.brake_torque")≈load atol=1e-9
        @test r["c.housing_torque"] ≈ r["c.brake_torque"]
        speed == load == 0 || record("HM15", "  balance", r.energy["c"], 1e-9)
    end
end
