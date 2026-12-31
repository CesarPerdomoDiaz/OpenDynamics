# Dry friction: the moment at which something stops, sticks and breaks loose.

@testset "a box that slides to rest" begin
    m, v0, c_, F, stop = 2.0, 3.0, 1.5, 4.0, 2.0
    c = circuit(
        [
            "box" => Mass(m, v0), "meter" => MotionMeter(), "floor" =>
                LinearFriction(c_, F, 1.0, 1.0),
            "ground" => Frame()], ["box.a meter.a", "meter.b floor.a", "floor.b ground.a"])
    r = run(
        c, ("box.speed", "meter.position", "meter.work", "floor.force", "ground.force"),
        stop)
    @test r["c.ground_force"] ≈ r["c.floor_force"]
    ends = m / c_ * log(1 + c_ * v0 / F)
    way = (m * v0 - F * ends) / c_
    record("HM10", "box on the floor, moment at which it rests, in seconds",
        abs(when(r, "c.box_speed", v -> abs(v) < 1e-12) - ends), 1e-8)
    record("HM10", "  its way", abs(last(r, "c.meter_position") / way - 1), 1e-8)
    record("HM10", "  its energy is all lost",
        abs(last(r, "c.meter_work") / (m * v0^2 / 2) - 1), 1e-8)
    @test abs(last(r, "c.box_speed")) < 1e-12 && abs(last(r, "c.floor_force")) < 1e-9
    record("HM10", "  balance", r.energy["c"], 1e-9)
end

@testset "the same as the shaft of the machine library" begin
    J, d, F = 0.02, 0.01, 0.6
    torque(t) = 1.4sin(6t) + 0.5sin(17t)
    c = circuit(
        ["drive" => TorqueSource(), "wheel" => Inertia(J, 5.0),
            "bearing" => RotaryFriction(d, F, 1.0, 1.0)], ["drive.a wheel.a bearing.a"],
        "bearing.b")
    shaft = Shaft(inertia = J, viscous_friction = d, dry_friction = F, initial_speed = 5.0)
    b = CircuitBlock(c; outputs = ("wheel.speed", "bearing.torque"))
    r = simulate(["c" => b, "s" => shaft], [], 4.0; maxstep = 0.01,
        inputs = ["c.drive_torque" => torque, "s.torque" => torque, "s.load" => t -> 0.0])
    record("HM11", "wheel with dry friction against the shaft of the machine library",
        off(r["c.wheel_speed"], r["s.speed"]), 1e-7)
    rests = count(==(0), r["s.speed"])
    @test 5 < rests < length(r.t) - 10
    record("HM11", "  balance", r.energy["c"], 1e-9)
end

@testset "stick and slip" begin
    # A box is pulled by a spring whose end moves with the speed V. It sticks until the spring pulls
    # with the friction of rest, jumps ahead against the smaller friction, and sticks again.
    for turning in (false, true)
        V, k, m, F, ratio, stop = 0.1, 200.0, 1.5, 3.0, 1.6, 2.6
        parts = turning ?
                (SpeedSource(true), TorsionSpring(k, 0.0, 0.0), Inertia(m, 0.0),
            RotaryFriction(0.0, F, ratio, 1.0)) :
                (VelocitySource(true), LinearSpring(k, 0.0, 0.0), Mass(m, 0.0),
            LinearFriction(0.0, F, ratio, 1.0))
        c = circuit(
            ["hand" => parts[1], "spring" => parts[2], "box" => parts[3],
                "floor" => parts[4]],
            ["hand.a spring.a", "spring.b box.a floor.a"], "floor.b")
        force = turning ? "spring.torque" : "spring.force"
        r = run(c, ("box.speed", force, "floor.largest"),
            stop; inputs = ["hand_speed" => t -> V],
            maxstep = 0.005)
        w = sqrt(k / m)
        A = (ratio - 1) * F / k                       # how far the spring is stretched too much
        slip = (2pi - 2atan(A * w / V)) / w
        left = F / k + A * cos(w * slip) + V / w * sin(w * slip)
        first_, wait = ratio * F / k / V, (ratio * F / k - left) / V
        moving(v) = abs(v) > 1e-9
        t, worst, begins = 0.0, 0.0, first_
        slips = 0
        while begins + slip < stop
            k0 = findfirst(i -> r.t[i] > t && moving(r["c.box_speed"][i]), eachindex(r.t))
            k1 = findfirst(i -> i > k0 && !moving(r["c.box_speed"][i]), eachindex(r.t))
            worst = max(worst, abs(r.t[k0 - 1] - begins), abs(r.t[k1] - begins - slip))
            t, begins, slips = r.t[k1], begins + slip + wait, slips + 1
        end
        @test slips >= 3
        what = turning ? "wheel" : "box"
        record(
            "HM12", "$what that sticks and slips, all moments in $slips jumps, in seconds",
            worst, 1e-7)
        spent = begins - slip - wait                  # begin of the last jump that has ended
        speed(s) = V + A * w * sin(w * s) - V * cos(w * s)
        at = [i for i in eachindex(r.t) if spent <= r.t[i] <= spent + slip]
        record("HM12", "  speed in the last of them",
            off(r["c.box_speed"][at], speed.(r.t[at] .- spent)), 1e-6)
        record("HM12", "  balance", r.energy["c"], 1e-9)
    end
end

@testset "friction at rest decides at the turning point" begin
    # The box comes to rest at a stretched spring. It stays where the spring pulls less than the
    # friction of rest, although it pulls more than the friction while sliding.
    m, k, F, ratio = 1.0, 100.0, 1.0, 3.0
    for start in (0.025, 0.035, 0.045)
        c = circuit(
            ["spring" => LinearSpring(k, 0.0, start), "box" => Mass(m, 0.0),
                "floor" => LinearFriction(0.0, F, ratio, 1.0), "meter" => MotionMeter(0.0)],
            ["spring.b meter.a", "meter.b box.a floor.a"], "spring.a floor.b")
        r = run(c, ("box.speed", "meter.position", "spring.force"), 2.0)
        # it moves only if k * start > ratio * F, and then half a swing about F / k
        far = k * start > ratio * F ? 2 * (start - F / k) : 0.0
        pull = abs(k * (start - far))                 # at the turning point
        @test pull < ratio * F
        record("HM13", "box at a spring stays after half a swing, start $start m",
            abs(last(r, "c.meter_position") - far) / start, 1e-7)
        @test abs(last(r, "c.box_speed")) < 1e-12
    end
end

@testset "a box on a cart: two frictions, from rest to rest" begin
    # A push moves the cart, and the box on it slips. After the push both come to one speed, then
    # they roll out together and stop.
    m1, m2, F1, F2, P, ends, ratio = 2.0, 1.0, 4.0, 3.0, 30.0, 0.5, 1.3
    c = circuit(
        ["push" => ForceSource(), "cart" => Mass(m1, 0.0), "box" => Mass(m2, 0.0),
            "floor" => LinearFriction(friction = F1, damping = 0, rest_ratio = ratio),
            "top" => LinearFriction(friction = F2, damping = 0, rest_ratio = ratio)],
        ["push.a cart.a floor.a top.a", "top.b box.a"], "floor.b")
    r = run(c, ("cart.speed", "box.speed"), 5.0; stops = [ends],
        inputs = ["push_force" => t -> t < ends ? P : 0.0])
    v1, v2 = (P - F1 - F2) / m1 * ends, F2 / m2 * ends
    meet = ends + (v1 - v2) / ((F1 + F2) / m1 + F2 / m2)
    v = v2 + F2 / m2 * (meet - ends)
    rest = meet + v * (m1 + m2) / F1
    cart, box = r["c.cart_speed"], r["c.box_speed"]
    apart = findlast(i -> abs(cart[i] - box[i]) > 1e-7, eachindex(r.t))
    record("HM20", "box on a cart, moment at which it no longer slips, in seconds",
        abs(r.t[apart + 1] - meet), 1e-7)
    record("HM20", "  moment at which both stop, in seconds",
        abs(when(r, "c.cart_speed", s -> abs(s) < 1e-9; from = ends) - rest), 1e-7)
    @test abs(last(r, "c.cart_speed")) < 1e-9 && abs(last(r, "c.box_speed")) < 1e-9
    record("HM20", "  balance", r.energy["c"], 1e-9)
end
