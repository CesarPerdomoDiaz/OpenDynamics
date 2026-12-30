# Circuits put together by names, their settings, and circuits as text files.

"The step-down converter of test_known.jl, by names."
function namedbuck()
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "valve", IdealSwitch(0.01))
    place!(c, "freewheel", IdealDiode(0.7, 0.02))
    place!(c, "coil", Inductor(100e-6))
    place!(c, "output", Capacitor(100e-6))
    place!(c, "load", Resistor(4.0))
    join!(c, "supply.p", "valve.a")
    join!(c, "valve.b", "coil.a", "freewheel.cathode")
    join!(c, "coil.b", "output.p", "load.p")
    ground!(c, "supply.n", "freewheel.anode", "output.n", "load.n")
    return c
end

"""
Two switches with diodes and a coil at their joint: a block of several parts, with a node inside
and with both gates in one input.
"""
struct TestLeg <: TerminalBlock
    inductance::Float64
end
function EB.about(::Type{TestLeg})
    EB.About("Leg"; group = "Test", help = "Two switches and a coil.", source = "None")
end
function EB.settings(::Type{TestLeg})
    [EB.Setting("inductance", :number, 1e-3; help = "In henry", EB.POSITIVE...)]
end
EB.terminals(::TestLeg) = ["p", "n", "out"]
EB.inports(::TestLeg) = [EB.Port("gates"; size = (2,))]
function EB.parts(b::TestLeg)
    return [
        Circuits.switch("upper", 1, 4; gate = 1), Circuits.switch("lower", 4, 2; gate = 2),
        Circuits.diode("back1", 4, 1), Circuits.diode("back2", 2, 4),
        Circuits.inductor("coil", 4, 3, b.inductance)]
end
function EB.measures(::TestLeg)
    return ["current" => (5, :i), "voltage" => (2, :v), "gated" => ([1, 2], :i),
        "square" => ([1 2; 3 4], :v)]
end

"Blocks with terminals that have a mistake each."
struct Wrong{N} <: TerminalBlock end
EB.about(::Type{<:Wrong}) = EB.about(TestLeg)
EB.make(::Type{Wrong{N}}) where {N} = Wrong{N}()
EB.make(::Type{Wrong}) = Wrong{1}()
EB.terminals(::Wrong{N}) where {N} = [N == 3 ? "p-1" : "p", "n"]
EB.inports(::Wrong) = [EB.Port("gate")]
function EB.parts(::Wrong{N}) where {N}
    N == 1 && return [Circuits.resistor("a", 1, 2, 1.0), Circuits.resistor("", 1, 2, 1.0)]
    return [Circuits.switch("", 1, 2; gate = N == 2 ? 3 : 1)]
end
EB.measures(::Wrong{N}) where {N} = ["current" => (N == 4 ? 2 : 1, :i)]
function explained(f)
    try
        f()
        return ""
    catch e
        return sprint(showerror, e)
    end
end

@testset "a circuit by names gives the same network as by numbers" begin
    c = namedbuck()
    net, sources, gates = EB.network(c)
    direct = buck()[1]
    @test sources == [(1, 1)] && gates == [(2, 1)]
    @test [(p.kind, p.val, p.vf) for p in net.parts] ==
          [(p.kind, p.val, p.vf) for p in direct.parts[[1, 2, 3, 4, 5, 6]]]
    for closed in ([true, false], [false, true])
        a, b = Position(net, closed), Position(direct, closed)
        @test a.A == b.A && a.B == b.B
    end
    # joints may come in any order and in pieces
    d = Circuit()
    for (name, b) in zip(c.names, c.blocks)
        place!(d, name, b)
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
    @test [p.name for p in EB.inports(c)] == ["supply_voltage", "valve_gate"]
end

@testset "a block of several parts" begin
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "leg1", TestLeg(2e-3))
    place!(c, "leg2", TestLeg(3e-3))
    place!(c, "load", Resistor(5.0))
    join!(c, "supply.p", "leg1.p", "leg2.p")
    join!(c, "leg1.out", "load.p")
    join!(c, "leg2.out", "load.n")
    ground!(c, "supply.n", "leg1.n", "leg2.n")
    net, sources, gates = EB.network(c)
    @test length(net.parts) == 12 && net.nodes == 5
    @test sources == [(1, 1)] && gates == [(2, 1), (2, 2), (3, 1), (3, 2)]
    @test net.parts[3].name == "leg1.lower"
    b = CircuitBlock(c; outputs = (
        "leg1.current", "load.current", "leg2.gated", "leg1.square"))
    @test [p.size for p in EB.inports(b)] == [(), (2,), (2,)] &&
          EB.feedthrough(b) == [true, false, false]       # voltages follow the supply at once, but no gate
    r = simulate(["b" => b], [], 2e-3;
        inputs = ["b.supply_voltage" => t -> 100.0, "b.leg1_gates" => t -> [1.0, 0.0],
            "b.leg2_gates" => t -> [0.0, 1.0]])
    i = 100 / 5 * (1 - exp(-5 * 2e-3 / 5e-3))           # both coils and the load in a row
    record("E19", "bridge made of blocks with several parts",
        max(abs(last(r, "b.leg1_current") / i - 1), abs(last(r, "b.load_current") / i - 1)), 1e-8)
    # several values at one output, in the shape in which the parts are listed
    @test [p.size for p in EB.outports(b)] == [(), (), (2,), (2, 2)]
    @test last(r, "b.leg2_gated") ≈ [0, i] rtol = 1e-7      # out of the load, through the lower valve
    @test last(r, "b.leg1_square") ≈ [0 100; 0 -100]
    @test size(r["b.leg2_gated"]) == (2, length(r.t))
    record("E19", "  its energy balance", r.energy["b"], 1e-9)
    # vectors and single numbers side by side cost no memory either
    @test occursin("publish!(TestLeg)", explained(() -> check(TestLeg(1e-3))))
    EB.publish!(TestLeg, Wrong)
    @test check(TestLeg(1e-3)) && check(b; inputs = [(fill(100.0), [1.0, 0.0], [0.0, 1.0])])
    # what is wrong with a description is explained
    for (T, words) in ((Wrong{1}, "part 2 needs a name"), (
        Wrong{2}, "input 3, and there are 1"),
        (Wrong{3}, "not a plain word"), (Wrong{4}, "a part that does not exist"))
        @test occursin(words, explained(() -> check(T())))
    end
    filter!(T -> !(T in (TestLeg, Wrong)), EB.CATALOGUE)
    # a type that no file reader knows
    e = refusal(() -> EB.readcircuit(EB.circuittext(c)))
    @test says(e, "Line 3", "TestLeg", "package")
    d = EB.readcircuit(EB.circuittext(c); types = [TestLeg;
                                                   filter(T -> T <: TerminalBlock, blocks())])
    @test EB.circuittext(d) == EB.circuittext(c)
end

@testset "coupled inductors and the ideal transformer" begin
    # A step on the first winding, the second one loaded by R2. Both forms of the transformer
    # follow from the same two equations, L di/dt = v − R i.
    L1, L2, k, R1, R2, V, T = 2e-3, 0.5e-3, 0.9, 1.0, 3.0, 10.0, 1e-3
    M = k * sqrt(L1 * L2)
    i = after(-([L1 M; M L2] \ [R1 0; 0 R2]), [L1 M; M L2] \ [V, 0.0], [0.0, 0.0], T)
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "r1", Resistor(R1))
    place!(c, "windings", CoupledInductors(L1, L2, k))
    place!(c, "r2", Resistor(R2))
    join!(c, "supply.p", "r1.p")
    join!(c, "r1.n", "windings.a1")
    join!(c, "windings.b2", "r2.p")
    ground!(c, "supply.n", "windings.b1", "windings.a2", "r2.n")
    b = CircuitBlock(c; outputs = "windings.current1")
    r = simulate(["b" => b], [], T; inputs = ["b.supply_voltage" => t -> V])
    record("E20", "coupled inductors with a load",
        maximum(abs, r.x["b"][1:2] - i) / maximum(i), 1e-8)
    # perfect coupling: magnetising inductance and ideal transformer
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "r1", Resistor(R1))
    place!(c, "magnetising", Inductor(L1))
    place!(c, "windings", IdealTransformer(2.0))
    place!(c, "r2", Resistor(R2))
    join!(c, "supply.p", "r1.p")
    join!(c, "r1.n", "magnetising.a", "windings.p1")
    join!(c, "windings.p2", "r2.p")
    ground!(c, "supply.n", "magnetising.b", "windings.n1", "windings.n2", "r2.n")
    b = CircuitBlock(c; outputs = ("r2.voltage", "windings.voltage1"))
    r = simulate(["b" => b], [], T; inputs = ["b.supply_voltage" => t -> V])
    Rp = 4R2                                            # the load, seen from the first side
    v = V * Rp / (R1 + Rp) * exp(-R1 * Rp / (R1 + Rp) / L1 * T)
    @test last(r, "b.r2_voltage") ≈ v / 2 && last(r, "b.windings_voltage1") ≈ v
    @test EB.feedthrough(b) == [true]
end

@testset "a mistake in a circuit is explained" begin
    c = namedbuck()
    @test says(refusal(() -> Resistor(-1)), "Resistor", "resistance", "above 0")
    @test says(refusal(() -> Resistor(1, 2)), "1 settings, not 2")
    @test says(refusal(() -> IdealDiode(volt = 3)), "no setting \"volt\"", "forward_voltage")
    @test says(refusal(() -> VoltageSource(1.0)), "true or false")
    @test says(refusal(() -> CoupledInductors(coupling = 1)), "from 0.0 up to")
    for name in ("a b", "a.b", "", "a=b", "2a", "a\nb", "_a", "a-b")
        @test says(refusal(() -> place!(copy(c), name, Resistor())), "cannot be the name")
    end
    @test place!(copy(c), "Rück_3", Resistor()) isa Circuit
    @test says(refusal(() -> place!(c, "load", Resistor())), "already has")
    @test says(refusal(() -> join!(c, "load.x", "coil.a")), "no terminal \"x\"", "p, n")
    @test says(refusal(() -> join!(c, "lode.p", "coil.a")), "no block called \"lode\"")
    @test says(refusal(() -> join!(c, "load.p")), "at least two")
    e = refusal(() -> CircuitBlock(place!(copy(c), "spare", Resistor())))
    @test says(e, "spare.p is not connected", "OpenEnd") && e.code === :open
    d = place!(place!(copy(c), "spare", Resistor()), "end", OpenEnd())
    join!(d, "spare.p", "end.a")
    ground!(d, "spare.n")
    @test CircuitBlock(d; outputs = "spare.voltage") isa CircuitBlock
    @test says(refusal(() -> CircuitBlock(c; outputs = "load.power")), "load.power", "coil.current")
    @test says(refusal(() -> CircuitBlock(c; outputs = ("load.voltage", "load.voltage"))), "twice")
    @test says(refusal(() -> CircuitBlock(c; largest_step = 0)), "largest_step", "above 0")
    @test says(refusal(() -> CircuitBlock(Circuit())), "empty")
    # not joined to the reference at all
    d = Circuit()
    place!(d, "a", Resistor())
    place!(d, "b", Resistor())
    join!(d, "a.p", "b.p")
    join!(d, "a.n", "b.n")
    @test says(refusal(() -> CircuitBlock(d)), "a and b", "reference")
end

struct TestList <: TerminalBlock
    kind::String
    label::String
    names::Vector{String}
    list::Vector{Float64}
    table::Matrix{Float64}
    count::Int
end
EB.about(::Type{TestList}) = EB.about(TestLeg)
function EB.settings(::Type{TestList})
    return [EB.Setting("kind", :choice, "one"; options = ["one", "the other"]),
        EB.Setting("label", :text, ""), EB.Setting("names", :names, String[]),
        EB.Setting("list", :numbers, Float64[]), EB.Setting("table", :table, zeros(1, 1)),
        EB.Setting("count", :whole, 0)]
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
        e = place!(Circuit(), "r", Resistor(r))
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
    @test last(simulate(["b" => b], [], 1.0; inputs = ["b.supply_voltage" => t -> 1010.0]),
        "b.lower_voltage") ≈ 10
    # words, lists and tables, which blocks of other libraries need
    d = place!(Circuit(),
        "x",
        TestList("the other", "Motor 1", ["a", "b c"],
            [1.5, -2e-9], [1.0 2.0 3.0; 4.0 5.0 6.0], 3))
    @test occursin(
        "kind=\"the other\" label=\"Motor 1\" names=[\"a\",\"b c\"] " *
        "list=[1.5,-2.0e-9] table=[1.0,2.0,3.0;4.0,5.0,6.0] count=3",
        EB.circuittext(d))
    e = EB.readcircuit(EB.circuittext(d); types = [TestList]).blocks[1]
    @test isequal(EB.setting_values(e), EB.setting_values(d.blocks[1]))
    # Any text comes back, whatever is in it.
    for label in ("", "true", "12", "a # b", "say \"no\"", "back\\", "\\\"", "two\nlines", "ß Ω \$x",
        "a=b", "[\"x\",\"y\"]", " ")
        d = place!(Circuit(), "x", TestList(
            "one", label, [label, "z"], Float64[], zeros(1, 1), 0))
        e = EB.readcircuit(EB.circuittext(d) * "# a remark"; types = [TestList]).blocks[1]
        @test e.label == label && e.names == [label, "z"]
    end
    for (bad, words) in ("resistor" => ("Line 1", "not a circuit file"), "" =>
        ("not a circuit",),
        "circuit 2" => ("version 2", "newer"), "circuit 1\nx = Foo" =>
        ("Line 2", "\"Foo\""),
        "circuit 1\nx = Resistor resistance=NaN" => ("Line 2", "NaN"),
        "circuit 1\nx = Resistor resistance=exit()" => ("exit()", "neither a number"),
        "circuit 1\nx = Resistor resistance" => ("setting=value",),
        "circuit 1\nx = Resistor\njoin x.p y.n" => ("Line 3", "\"y\""),
        "circuit 1\nx = Resistor name=\"a" => ("Line 2", "quote is not closed"),
        "circuit 1\nsolder x.p y.n" => ("Line 2", "not understood"))
        e = refusal(() -> EB.readcircuit(bad))
        @test says(e, words...)
    end
end
