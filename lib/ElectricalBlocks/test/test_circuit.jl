# Circuits put together by names, their settings, and circuits as text files.

"The step-down converter of test_known.jl, by names."
function namedbuck()
    c = Circuit()
    add!(c, "supply", VoltageSource())
    add!(c, "valve", IdealSwitch(0.01))
    add!(c, "freewheel", IdealDiode(0.7, 0.02))
    add!(c, "coil", Inductor(100e-6))
    add!(c, "output", Capacitor(100e-6))
    add!(c, "load", Resistor(4.0))
    join!(c, "supply.p", "valve.a")
    join!(c, "valve.b", "coil.a", "freewheel.cathode")
    join!(c, "coil.b", "output.p", "load.p")
    ground!(c, "supply.n", "freewheel.anode", "output.n", "load.n")
    return c
end

"Two switches in a row with a coil at the joint: a block of several parts with a node inside."
struct TestLeg <: EB.TerminalBlock
    inductance::Float64
    TestLeg(::EB.Checked, v...) = new(v...)
end
function EB.about(::Type{TestLeg})
    EB.About("Leg", "Test", "Two switches and a coil.", "none", "leg")
end
EB.settings(::Type{TestLeg}) = [EB.Setting("inductance", :number, 1e-3; EB.POSITIVE...)]
EB.terminals(::TestLeg) = ["p", "n", "out"]
EB.inports(::TestLeg) = [EB.Port("upper"), EB.Port("lower")]
function EB.parts(b::TestLeg)
    return [
        Circuits.switch("upper", 1, 4; gate = 1), Circuits.switch("lower", 4, 2; gate = 2),
        Circuits.diode("back1", 4, 1), Circuits.diode("back2", 2, 4),
        Circuits.inductor("coil", 4, 3, b.inductance)]
end
EB.measures(::TestLeg) = ["current" => (5, :i), "voltage" => (2, :v)]

@testset "a circuit by names gives the same network as by numbers" begin
    c = namedbuck()
    net, sources, gates = EB.network(c)
    direct = buck()[1]
    @test sources == [1] && gates == [2]
    @test [(p.kind, p.val, p.vf) for p in net.parts] ==
          [(p.kind, p.val, p.vf) for p in direct.parts[[1, 2, 3, 4, 5, 6]]]
    for closed in ([true, false], [false, true])
        a, b = Position(net, closed), Position(direct, closed)
        @test a.A == b.A && a.B == b.B
    end
    # joints may come in any order and in pieces
    d = Circuit()
    for (name, b) in zip(c.names, c.blocks)
        add!(d, name, b)
    end
    ground!(d, "load.n", "output.n")
    join!(d, "coil.b", "load.p")
    join!(d, "valve.a", "supply.p")
    join!(d, "freewheel.cathode", "valve.b")
    join!(d, "output.p", "load.p")
    join!(d, "coil.a", "valve.b")
    join!(d, "freewheel.anode", "supply.n", "output.n")
    @test EB.circuittext(d) != EB.circuittext(c)      # the same circuit, wired to the ground another way
    @test Position(EB.network(d)[1], [true, false]).A == Position(net, [true, false]).A
    @test [p.name for p in EB.inports(c)] == ["supply.voltage", "valve.gate"]
end

@testset "a block of several parts" begin
    c = Circuit()
    add!(c, "supply", VoltageSource())
    add!(c, "leg1", TestLeg(2e-3))
    add!(c, "leg2", TestLeg(3e-3))
    add!(c, "load", Resistor(5.0))
    join!(c, "supply.p", "leg1.p", "leg2.p")
    join!(c, "leg1.out", "load.p")
    join!(c, "leg2.out", "load.n")
    ground!(c, "supply.n", "leg1.n", "leg2.n")
    net, sources, gates = EB.network(c)
    @test length(net.parts) == 12 && net.nodes == 5 && gates == [2, 3, 4, 5]
    @test net.parts[3].name == "leg1.lower"
    b = CircuitBlock(c; outputs = ("leg1.current", "load.current"))
    s = simulate(b, (i, t, m) -> (100.0, 1.0, 0.0, 0.0, 1.0)[i], Float64[], 2e-3)
    i = 100 / 5 * (1 - exp(-5 * 2e-3 / 5e-3))           # both coils and the load in a row
    record("E19", "bridge made of blocks with several parts", abs(s.x[1] / i - 1), 1e-9)
    @test outputs(s, 2e-3) ≈ [i, i]
    @test EB.feedthrough(b) == [false, false, false, false, false]
    # the message names the part inside the block
    e = refusal(() -> simulate(b, (i, t, m) -> (100.0, m < 1e-3, 0.0, 0.0, m < 1e-3)[i],
        [1e-3], 2e-3))
    @test e === nothing                                  # the diodes take the current over
    # a type that no file reader knows
    e = refusal(() -> EB.readcircuit(EB.circuittext(c)))
    @test says(e, "Line 3", "TestLeg", "package")
    d = EB.readcircuit(EB.circuittext(c); types = [EB.TERMINALBLOCKS; TestLeg])
    @test EB.circuittext(d) == EB.circuittext(c)
end

@testset "coupled inductors and the ideal transformer" begin
    # A step on the first winding, the second one loaded by R2. Both forms of the transformer
    # follow from the same two equations, L di/dt = v − R i.
    L1, L2, k, R1, R2, V, T = 2e-3, 0.5e-3, 0.9, 1.0, 3.0, 10.0, 1e-3
    M = k * sqrt(L1 * L2)
    i = after(-([L1 M; M L2] \ [R1 0; 0 R2]), [L1 M; M L2] \ [V, 0.0], [0.0, 0.0], T)
    c = Circuit()
    add!(c, "supply", VoltageSource())
    add!(c, "r1", Resistor(R1))
    add!(c, "windings", CoupledInductors(L1, L2, k))
    add!(c, "r2", Resistor(R2))
    join!(c, "supply.p", "r1.p")
    join!(c, "r1.n", "windings.a1")
    join!(c, "windings.b2", "r2.p")
    ground!(c, "supply.n", "windings.b1", "windings.a2", "r2.n")
    b = CircuitBlock(c; outputs = "windings.current1")
    s = simulate(b, (i, t, m) -> V, Float64[], T)
    record("E20", "coupled inductors with a load", maximum(abs, s.x[1:2] - i) / maximum(i), 1e-9)
    # perfect coupling: magnetizing inductance and ideal transformer
    c = Circuit()
    add!(c, "supply", VoltageSource())
    add!(c, "r1", Resistor(R1))
    add!(c, "magnetizing", Inductor(L1))
    add!(c, "windings", IdealTransformer(2.0))
    add!(c, "r2", Resistor(R2))
    join!(c, "supply.p", "r1.p")
    join!(c, "r1.n", "magnetizing.a", "windings.p1")
    join!(c, "windings.p2", "r2.p")
    ground!(c, "supply.n", "magnetizing.b", "windings.n1", "windings.n2", "r2.n")
    b = CircuitBlock(c; outputs = ("r2.voltage", "windings.voltage1"))
    s = simulate(b, (i, t, m) -> V, Float64[], T)
    Rp = 4R2                                            # the load, seen from the first side
    v = V * Rp / (R1 + Rp) * exp(-R1 * Rp / (R1 + Rp) / L1 * T)
    @test outputs(s, T) ≈ [v / 2, v] && EB.feedthrough(b) == [true]
end

@testset "a mistake in a circuit is explained" begin
    c = namedbuck()
    @test says(refusal(() -> Resistor(-1)), "Resistor", "resistance", "above 0")
    @test says(refusal(() -> Resistor(1, 2)), "1 settings, not 2")
    @test says(refusal(() -> IdealDiode(volt = 3)), "no setting \"volt\"", "forward_voltage")
    @test says(refusal(() -> VoltageSource(1.0)), "true or false")
    @test says(refusal(() -> CoupledInductors(coupling = 1)), "from 0.0 up to")
    for name in ("a b", "a.b", "", "a=b", "a#b", "a\nb", "a\"b")
        @test says(refusal(() -> add!(copy(c), name, Resistor())), "cannot be the name")
    end
    @test add!(copy(c), "Spule-3/Süd", Resistor()) isa Circuit
    @test says(refusal(() -> add!(c, "load", Resistor())), "already has")
    @test says(refusal(() -> join!(c, "load.x", "coil.a")), "no terminal \"x\"", "p, n")
    @test says(refusal(() -> join!(c, "lode.p", "coil.a")), "no block called \"lode\"")
    @test says(refusal(() -> join!(c, "load.p")), "at least two")
    e = refusal(() -> CircuitBlock(add!(copy(c), "spare", Resistor())))
    @test says(e, "spare.p is not connected", "OpenEnd") && e.code === :open
    d = add!(add!(copy(c), "spare", Resistor()), "end", OpenEnd())
    join!(d, "spare.p", "end.a")
    ground!(d, "spare.n")
    @test CircuitBlock(d; outputs = "spare.voltage") isa CircuitBlock
    @test says(refusal(() -> CircuitBlock(c; outputs = "load.power")), "load.power", "coil.current")
    @test says(refusal(() -> CircuitBlock(c; outputs = ("load.voltage", "load.voltage"))), "twice")
    @test says(refusal(() -> CircuitBlock(c; largest_step = 0)), "largest_step", "above 0")
    @test says(refusal(() -> CircuitBlock(Circuit())), "empty")
    # not joined to the reference at all
    d = Circuit()
    add!(d, "a", Resistor())
    add!(d, "b", Resistor())
    join!(d, "a.p", "b.p")
    join!(d, "a.n", "b.n")
    @test says(refusal(() -> CircuitBlock(d)), "a and b", "reference")
end

@testset "circuits as text" begin
    c = namedbuck()
    path = joinpath(mktempdir(), "buck.circuit")
    savecircuit(path, c)
    d = loadcircuit(path)
    @test d.names == c.names && d.blocks == c.blocks &&
          EB.circuittext(d) == EB.circuittext(c)
    # every number comes back exactly, also awkward ones
    rng = Xoshiro(1)
    for _ in 1:200
        r = reinterpret(Float64, rand(rng, UInt64))
        (isfinite(r) && r >= floatmin()) || continue
        e = add!(Circuit(), "r", Resistor(r))
        @test EB.readcircuit(EB.circuittext(e)).blocks[1].resistance == r
    end
    # written by hand, with remarks and without the settings that keep their defaults
    text = """
    circuit 1          # a divider

    supply = VoltageSource
    upper = Resistor resistance=1e3
    lower = Resistor
    join supply.p upper.p
    join upper.n lower.p
    ground supply.n lower.n
    """
    b = CircuitBlock(EB.readcircuit(text); outputs = "lower.voltage")
    y = [fill(0.0)]
    outputs!(y, b, initial_continuous(b), initial_discrete(b), [fill(101.0)], 0.0)
    @test y[1][] ≈ 1
    for (bad, words) in ("resistor" => ("Line 1", "not a circuit file"), "" =>
        ("not a circuit",),
        "circuit 2" => ("version 2", "newer"), "circuit 1\nx = Foo" =>
        ("Line 2", "\"Foo\""),
        "circuit 1\nx = Resistor resistance=NaN" => ("Line 2", "NaN"),
        "circuit 1\nx = Resistor resistance=exit()" => ("exit()", "neither a number"),
        "circuit 1\nx = Resistor resistance" => ("setting=value",),
        "circuit 1\nx = Resistor\njoin x.p y.n" => ("Line 3", "\"y\""),
        "circuit 1\nsolder x.p y.n" => ("Line 2", "not understood"))
        e = refusal(() -> EB.readcircuit(bad))
        @test says(e, words...)
    end
end

@testset "every block with terminals describes itself" begin
    for T in EB.TERMINALBLOCKS
        b, a = T(), about(T)
        @test !isempty(a.title) && !isempty(a.group) && !isempty(a.help) &&
              !isempty(a.source) && !isempty(a.symbol)
        @test all(s -> !isempty(s.help) && EB.accepts(s, s.default), settings(b))
        @test build(T, settingvalues(b)) == b
        @test allunique(EB.terminals(b)) &&
              all(q -> 1 <= q[2][1] <= length(EB.parts(b)), EB.measures(b))
    end
    # names that block-diagram simulators use for blocks of their own
    @test isempty(intersect(String.(nameof.(EB.TERMINALBLOCKS)),
        ["Switch", "Relay", "PID", "Compare", "Gain",
            "Sum", "Constant", "Step", "Integrator"]))
end
