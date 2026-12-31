# Settings that contradict each other are refused in words, and every variant passes the check.

@testset "refusals" begin
    @test_throws "same number of values" CauerLadder(resistances = [1.0], heat_capacities = [
        1.0, 2.0])
    @test_throws "same number of values" FosterLadder(resistances = Float64[], time_constants = Float64[])
    @test_throws "larger than the one before" HeatSink(air_speeds = [0.0, 2.0, 1.0, 3.0])
    @test_throws "one number for each" HeatSink(fan_resistances = [1.0, 2.0])
    @test_throws "cannot be 0" Gear(ratio = 0)
    @test_throws "cannot both be 0" RotaryFriction(damping = 0, friction = 0)
    @test_throws "cannot both be 0" LinearFriction(damping = 0, friction = 0)
    @test_throws "from 1.0" Clutch(rest_ratio = 0.9)
    @test_throws "below \"highest\"" LinearStop(lowest = 1.0, highest = -1.0)
    @test_throws "has to lie between" LinearStop(start_position = 1.0)
    @test_throws "one for heat" circuit(["body" => HeatCapacity(), "wheel" => Inertia()],
        ["body.a wheel.a"])
    @test_throws "one that moves in a line" circuit(
        ["mass" => Mass(), "wheel" => Inertia()],
        ["mass.a wheel.a"])
end

@testset "variants" begin
    for b in (HeatResistance(given_by = "wall"), HeatResistance(given_by = "surface"),
        HeatSink(cooling = "fan"), HeatSink(exponent = 0.0),
        CauerLadder(resistances = [0.1], heat_capacities = [2.0]),
        FosterLadder(resistances = [0.1], time_constants = [0.2]),
        TorsionSpring(damping = 0.1), LinearSpring(damping = 1.0), Gear(ratio = -3.0),
        RotaryFriction(rest_ratio = 1.5), RotaryFriction(friction = 0),
        LinearFriction(damping = 0, rest_ratio = 2.0), Clutch(rest_ratio = 1.3),
        LinearStop(damping = 0), SpeedSource(steady = true))
        @test check(b)
    end
end
