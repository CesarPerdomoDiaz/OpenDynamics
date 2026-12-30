# Which output needs which input, and terminals that carry something else than a current.

"offset - gain * input"
struct Law <: SignalBlock
    offset::Float64
    gain::Float64
end
about(::Type{<:Law}) = TEXTS
function settings(::Type{<:Law})
    [Setting("offset", :number, 0.0; help = "h"), Setting("gain", :number, 1.0; help = "h")]
end
inports(::Law) = [Port("in")]
outports(::Law) = [Port("out")]
outputs!(y, b::Law, x, z, u, t) = (y[1][] = b.offset - b.gain * u[1][]; nothing)

@testset "an output that waits for another" begin
    # A controller reads the current of the coil and sets the supply. The voltage of the coil
    # depends at once on the supply. For each input alone that looks like a loop, but there is
    # none: L di/dt = 24 - 3 i - 2 i.
    c = Circuit()
    foreach(((name, b),) -> place!(c, name, b),
        ("supply" => VoltageSource(), "coil" => Inductor(1e-2), "load" => Resistor(2.0)))
    join!(c, "supply.p", "coil.a")
    join!(c, "coil.b", "load.p")
    ground!(c, "supply.n", "load.n")
    b = CircuitBlock(c; outputs = ("coil.voltage", "coil.current", "load.voltage"))
    @test dependence(b) == [true; false; false;;] && feedthrough(b) == [true]
    @test dependence(Scale(1.0)) == [true;;] && dependence(Coil(1.0, 1.0)) == [false;;]
    control = Sampled(1 // 1000, 0.0, 0.0)
    @test dependence(control) == [true;;]
    law = Law(24.0, 3.0)
    r = simulate(["c" => b, "law" => law, "shown" => Scale(10.0)],
        ["c.coil_current" => "law.in", "law.out" => "c.supply_voltage",
            "c.coil_voltage" => "shown.in"], 3e-3)
    i = 24 / 5 * (1 - exp(-500 * 3e-3))
    record("BA07", "controller around a coil whose voltage is shown as well",
        max(abs(last(r, "c.coil_current") / i - 1),
            abs(last(r, "shown.out") / (10 * (24 - 5i)) - 1)), 1e-8)
    # a real loop is still one
    @test_throws "depend on each other at once" simulate(["c" => b, "law" => law],
        ["c.coil_voltage" => "law.in", "law.out" => "c.supply_voltage"], 1e-3)
end
"A DC machine: a resistance and a coil, and an ideal machine between them and a shaft with inertia."
struct TestMotor <: ElectricalBlocks.TerminalBlock end
about(::Type{<:TestMotor}) = TEXTS
ElectricalBlocks.terminals(::TestMotor) = ["p", "n", "shaft"]
ElectricalBlocks.kinds(::TestMotor) = [:electric, :electric, :rotation]
function ElectricalBlocks.parts(::TestMotor)
    C = ElectricalBlocks.Circuits
    return [C.resistor("winding", 1, 4, 0.5), C.inductor("coil", 4, 5, 2e-3),
        C.transformer("machine", 5, 2, 3, 0, 0.1), C.capacitor("inertia", 3, 0, 1e-3),
        C.resistor("friction", 3, 0, 1 / 2e-3)]
end
function ElectricalBlocks.measures(::TestMotor)
    return ["current" => (1, :i), "speed" => (4, :speed),
        "drag" => (5, :torque, "Torque of the friction")]
end

@testset "a shaft is no wire" begin
    ElectricalBlocks.publish!(TestMotor)
    c = Circuit()
    foreach(((name, b),) -> place!(c, name, b),
        ("supply" => VoltageSource(),
            "motor" => TestMotor(), "second" => TestMotor(), "end" => OpenEnd()))
    @test_throws "motor.shaft and supply.p cannot be joined" join!(c, "motor.shaft", "supply.p")
    @test_throws "a shaft" join!(c, "motor.p", "second.shaft")
    join!(c, "supply.p", "motor.p", "second.p")
    join!(c, "motor.shaft", "second.shaft", "end.a")          # an open end fits to everything
    ground!(c, "supply.n", "motor.n", "second.n")
    b = CircuitBlock(c; outputs = ("motor.current", "motor.speed", "motor.drag"))
    @test [(p.unit, p.help) for p in outports(b)] ==
          [("A", "Current of motor, from the first node to the second"),
        ("rad/s", "Speed of motor, from the first node to the second"),
        ("N*m", "motor: Torque of the friction")]
    # two equal machines on one shaft move like one alone
    A = [-0.5/2e-3 -0.1/2e-3; 0.1/1e-3 -2e-3/1e-3]
    x = A \ (exp(A * 0.02) - [1 0; 0 1]) * [12 / 2e-3, 0.0]
    r = simulate(["b" => b], [], 0.02; inputs = ["b.supply_voltage" => t -> 12.0])
    record("BA08", "two DC machines on one shaft, current and speed",
        max(abs(last(r, "b.motor_current") / x[1] - 1), abs(last(r, "b.motor_speed") /
                                                            x[2] - 1)), 1e-8)
    record("BA08", "  energy balance", r.energy["b"], 1e-9)
    @test check(TestMotor())
end
