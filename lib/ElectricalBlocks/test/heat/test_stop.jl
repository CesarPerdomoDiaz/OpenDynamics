# A mass between two stops.

@testset "bounces without and with a damper" begin
    m, v0, a, k = 0.5, 2.0, 0.05, 2e5
    function bounce(damping, stop)
        c = circuit(["ball" => Mass(m, v0), "stop" => LinearStop(-a, a, k, damping, 0.0)],
            ["ball.a stop.a"], "stop.b")
        return run(c, ("ball.speed", "stop.position", "stop.force", "stop.touches"), stop;
            reltol = 1e-12, abstol = 1e-14)
    end
    # Without a damper it goes on for ever: free from one stop to the other, half a swing in each.
    touch = pi * sqrt(m / k)
    period = 2 * (2a / v0 + touch)
    r = bounce(0.0, 5period + 0.3a / v0)
    record("HM16", "ball between two stops, position after ten bounces",
        abs(last(r, "c.stop_position") - 0.3a) / a, 1e-7)
    @test last(r, "c.ball_speed") ≈ v0 rtol = 1e-7
    record("HM16", "  deepest point in a stop",
        abs(maximum(r["c.stop_position"]) / (a + v0 * sqrt(m / k)) - 1), 1e-3)
    record("HM16", "  balance", r.energy["c"], 1e-9)
    # With one, each bounce ends when the force has fallen to zero, and leaves a fixed part of the
    # speed.
    c_ = 60.0
    s, w = c_ / 2m, sqrt(k / m - (c_ / 2m)^2)
    ends = atan(2s * w, s^2 - w^2) / w
    part = -exp(-s * ends) * (cos(w * ends) - s / w * sin(w * ends))
    @test 0 < part < 1
    r = bounce(c_, 0.4)
    speeds = unique(round.(abs.(r["c.ball_speed"][r["c.stop_force"] .== 0]); sigdigits = 7))
    hits = count(i -> r["c.stop_touches"][i] > r["c.stop_touches"][i - 1], 2:length(r.t))
    @test hits >= 3
    record("HM17", "ball between two stops with a damper, speed after $hits bounces",
        abs(abs(last(r, "c.ball_speed")) / (v0 * part^hits) - 1), 1e-7)
    @test minimum(r["c.stop_force"][r["c.stop_position"] .> 0]) >= -1e-6      # it never pulls
    record("HM17", "  balance", r.energy["c"], 1e-9)
end

@testset "something that is pressed against a stop" begin
    k, F, m = 1e5, 20.0, 1.0
    c = circuit(
        ["push" => ForceSource(), "block" => Mass(m, 0.0),
            "stop" => LinearStop(-0.02, 0.01, k, 400.0, 0.0)],
        ["push.a block.a stop.a"],
        "stop.b")
    r = run(c, ("stop.position", "stop.force"), 2.0; stops = [1.0],
        inputs = ["push_force" => t -> t < 1 ? F : -F])
    at = findlast(<(1.0), r.t)
    record("HM18", "pressed against the upper stop, then the lower one: positions",
        max(abs(r["c.stop_position"][at] - 0.01 - F / k),
            abs(last(r, "c.stop_position") + 0.02 + F / k)) / 0.01, 1e-7)
    @test r["c.stop_force"][at] ≈ F rtol = 1e-6
    record("HM18", "  balance", r.energy["c"], 1e-9)
end
