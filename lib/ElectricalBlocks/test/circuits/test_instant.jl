# Several events at the same instant. A simulator calls `event!` only for a condition that has
# changed since it last looked. What becomes due again before that must not be lost.

"Its output changes from `before` to `after` at the time `at`, by an event of its own."
struct TestStep <: EB.SignalBlock
    at::Float64
    before::Float64
    after::Float64
end
EB.about(::Type{TestStep}) = inside("Step", "Jumps by an event.")
EB.outports(::TestStep) = [EB.Port("out")]
EB.initial_continuous(::TestStep) = [0.0]
function EB.outputs!(y, b::TestStep, x, z, u, t)
    (y[1][] = x[1] > 0.5 ? b.after : b.before; nothing)
end
EB.derivatives!(dx, ::TestStep, x, z, u, t) = (dx[1] = 0; nothing)
EB.condition_count(::TestStep) = 1
EB.conditions!(on, b::TestStep, x, z, u, t) = (on[1] = t >= b.at; nothing)
EB.event!(x, b::TestStep, k, on, z, u, t) = (t >= b.at && (x[1] = 1); nothing)

@testset "a gate and a source that change at the same instant" begin
    # The switch closes and the diode opens. At the same instant another block turns the supply
    # round, and the diode has to conduct again. For the simulator "should conduct" was true
    # before and is true now.
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "valve", IdealSwitch(1.0))
    place!(c, "freewheel", IdealDiode(0.0, 0.5))
    place!(c, "coil", Inductor(1.0, 2.0))
    place!(c, "load", Resistor(1.0))
    join!(c, "supply.p", "valve.a")
    join!(c, "valve.b", "coil.a", "freewheel.cathode")
    join!(c, "coil.b", "load.p")
    ground!(c, "supply.n", "freewheel.anode", "load.n")
    b = CircuitBlock(c; outputs = "freewheel.current")
    at = 1e-4
    for order in (1, -1)
        blocks = ["circuit" => b, "step" => TestStep(at, 50.0, -50.0)]
        order == -1 && reverse!(blocks)
        r = simulate(blocks, ["step.out" => "circuit.supply_voltage"], 2at;
            inputs = ["circuit.valve_gate" => t -> Float64(t >= at)], stops = [at])
        # by hand, with the coil current i: 1 Ω to -50 V, 0.5 Ω to the reference
        i = r.x["circuit"][1]
        record("E36", "gate and supply change together, current of the diode",
            abs(last(r, "circuit.freewheel_current") / ((50 + i) / 1.5) - 1), 1e-9)
    end
end

"Copies its input, by an event with a condition that only says that something is due."
struct TestCopy <: EB.SignalBlock
    from::String
    limit::Float64
end
EB.about(::Type{TestCopy}) = inside("Copy", "On or off above a limit.")
function EB.settings(::Type{TestCopy})
    return [EB.Setting("from", :text, "voltage"; help = "For a test"), number("limit", 0.5)]
end
EB.inports(b::TestCopy) = [EB.Port(b.from)]
EB.outports(::TestCopy) = [EB.Port("level"; unit = "V")]
EB.feedthrough(::TestCopy) = [false]
EB.initial_continuous(::TestCopy) = [0.0]
EB.outputs!(y, ::TestCopy, x, z, u, t) = (y[1][] = x[1] > 0.5 ? 1.0 : 0.0; nothing)
EB.derivatives!(dx, ::TestCopy, x, z, u, t) = (dx[1] = 0; nothing)
EB.condition_count(::TestCopy) = 1
function EB.conditions!(on, b::TestCopy, x, z, u, t)
    (on[1] = (u[1][] > b.limit) != (x[1] > 0.5); nothing)
end
EB.event!(x, b::TestCopy, k, on, z, u, t) = (x[1] = u[1][] > b.limit; nothing)

"A source that copies the voltage between a and b, and sets it between c and d."
struct TestRelay <: TerminalBlock
    limit::Float64
end
EB.about(::Type{TestRelay}) = inside("Relay", "Copies a voltage.")
EB.settings(::Type{TestRelay}) = [number("limit", 0.5)]
EB.terminals(::TestRelay) = ["a", "b", "c", "d"]
function EB.parts(::TestRelay)
    return [
        Circuits.resistor("meter", 1, 2, 1e3), Circuits.source("source", 5, 4; input = 1),
        Circuits.resistor("inside", 5, 3, 1.0)]
end
EB.measures(::TestRelay) = ["voltage" => (1, :v)]
EB.behaviour(b::TestRelay) = TestCopy("voltage", b.limit)

@testset "behaviours that change each other at the same instant" begin
    # Each copies the voltage of the one before. The first change runs through the whole chain at
    # one instant, in whatever order the blocks were placed.
    for names in (["one", "two", "three"], ["three", "one", "two"], ["three", "two", "one"])
        c = Circuit()
        place!(c, "supply", VoltageSource())
        foreach(q -> place!(c, q, TestRelay(0.5)), names)
        place!(c, "load", Resistor(1e3))
        join!(c, "supply.p", "one.a")
        join!(c, "one.c", "two.a")
        join!(c, "two.c", "three.a")
        join!(c, "three.c", "load.p")
        ground!(c, "supply.n", "load.n", ("$q.$t" for q in names for t in ("b", "d"))...)
        b = CircuitBlock(c; outputs = ("one.level", "two.level", "three.level"))
        # by hand: what is reported at one instant, in one call and in one look
        x, z, u = EB.initial_continuous(b), EB.initial_discrete(b), (fill(1.0),)
        EB.start!(x, z, b, u, 0.0)
        on = fill(false, EB.condition_count(b))
        levels(x) = (y = ntuple(_ -> fill(0.0), 3);
            EB.outputs!(y, b, x, z, u, 1e-3); [q[] for q in y])
        for v in (1.0, 0.0, 1.0)
            u[1][] = v
            EB.conditions!(on, b, x, z, u, 1e-3)
            k = findlast(on)
            EB.event!(x, b, k, true, z, u, 1e-3)
            @test levels(x) == fill(v, 3)
        end
    end
end
