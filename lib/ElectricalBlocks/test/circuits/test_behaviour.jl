# Blocks with terminals that have a behaviour of their own: a fuse, a battery, and what happens
# when several of them depend on each other.

inside(title, help) = EB.About(title; group = "Test", help, source = "None")
number(name, default) = EB.Setting(name, :number, default; help = "For a test")

# ---------------------------------------------------------------- a fuse

"The heat in a fuse, as the integral of the squared current, and whether it is still whole."
struct TestHeat <: EB.SignalBlock
    limit::Float64
end
EB.about(::Type{TestHeat}) = inside("Heat", "Melts at a limit.")
EB.settings(::Type{TestHeat}) = [number("limit", 1.0)]
EB.inports(::TestHeat) = [EB.Port("current"; unit = "A")]
EB.outports(::TestHeat) = [EB.Port("whole"), EB.Port("heat"; unit = "A^2*s")]
EB.feedthrough(::TestHeat) = [false]
EB.initial_continuous(::TestHeat) = [0.0, 1.0]
EB.outputs!(y, ::TestHeat, x, z, u, t) = (y[1][] = x[2]; y[2][] = x[1]; nothing)
function EB.derivatives!(dx, ::TestHeat, x, z, u, t)
    dx[1] = x[2] > 0.5 ? u[1][]^2 : 0 * u[1][]
    dx[2] = 0
    return nothing
end
EB.condition_count(::TestHeat) = 1
EB.conditions!(on, b::TestHeat, x, z, u, t) = (on[1] = x[1] >= b.limit; nothing)
EB.event!(x, b::TestHeat, k, on, z, u, t) = (x[1] >= b.limit && (x[2] = 0); nothing)

struct TestFuse <: TerminalBlock
    limit::Float64
    resistance::Float64
end
EB.about(::Type{TestFuse}) = inside("Fuse", "A switch that opens when it has melted.")
EB.settings(::Type{TestFuse}) = [number("limit", 1.0), number("resistance", 0.1)]
EB.terminals(::TestFuse) = ["a", "b"]
EB.parts(b::TestFuse) = [Circuits.switch("", 1, 2; gate = 1, r = b.resistance)]
EB.behaviour(b::TestFuse) = TestHeat(b.limit)

"The first time at which the growing function f reaches v."
function reached(f, v, hi)
    lo = 0.0
    for _ in 1:80
        m = (lo + hi) / 2
        f(m) < v ? (lo = m) : (hi = m)
    end
    return hi
end

@testset "a fuse melts at the right moment" begin
    # A sine at a resistor: the integral of i² is known.
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "fuse", TestFuse(1.3, 0.5))
    place!(c, "load", Resistor(4.5))
    join!(c, "supply.p", "fuse.a")
    join!(c, "fuse.b", "load.p")
    ground!(c, "supply.n", "load.n")
    b = CircuitBlock(c; outputs = ("load.current", "fuse.heat", "fuse.whole"))
    @test [p.name for p in EB.inports(b)] == ["supply_voltage"]
    w, I = 2pi * 50, 100 / 5
    melts = reached(t -> I^2 * (t / 2 - sin(2w * t) / 4w), 1.3, 0.1)
    r = simulate(["b" => b], [], 0.03; inputs = ["b.supply_voltage" => t -> 100sin(w * t)],
        maxstep = 1e-3)
    k = findfirst(<(0.5), r["b.fuse_whole"])
    record("E26", "fuse at a sine, error of the moment in seconds", abs(r.t[k] - melts), 1e-9)
    @test last(r, "b.load_current") == 0
    @test last(r, "b.fuse_heat") ≈ 1.3 rtol = 1e-8
    record("E26", "  energy balance", r.energy["b"], 1e-9)

    # With a coil behind it a diode has to take over the current at the same instant.
    V, R, L, limit = 24.0, 2.0, 5e-3, 0.05
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "fuse", TestFuse(limit, 0.0))
    place!(c, "coil", Inductor(L))
    place!(c, "load", Resistor(R))
    place!(c, "freewheel", IdealDiode())
    join!(c, "supply.p", "fuse.a")
    join!(c, "fuse.b", "coil.a", "freewheel.cathode")
    join!(c, "coil.b", "load.p")
    ground!(c, "supply.n", "freewheel.anode", "load.n")
    q = R / L
    melts = reached(
        t -> (V / R)^2 * (t - 2(1 - exp(-q * t)) / q + (1 - exp(-2q * t)) / 2q), limit, 1.0)
    peak, tend = V / R * (1 - exp(-q * melts)), 0.01
    r = simulate(
        ["b" => CircuitBlock(c; outputs = ("coil.current", "freewheel.current"))],
        [], tend; inputs = ["b.supply_voltage" => t -> V])
    record("E26", "  coil current after it has melted",
        abs(last(r, "b.coil_current") / (peak * exp(-q * (tend - melts))) - 1), 1e-8)
    @test last(r, "b.freewheel_current") ≈ last(r, "b.coil_current")
    record("E26", "  its energy balance", r.energy["b"], 1e-9)
end

# ---------------------------------------------------------------- a battery

"The charge of a battery. The voltage inside rises with it in a straight line."
struct TestCharge <: EB.SignalBlock
    empty::Float64
    slope::Float64
    charge::Float64
end
EB.about(::Type{TestCharge}) = inside("Charge", "Counts the charge.")
function EB.settings(::Type{TestCharge})
    [number("empty", 10.0), number("slope", 0.1), number("charge", 20.0)]
end
EB.inports(::TestCharge) = [EB.Port("current"; unit = "A")]
function EB.outports(::TestCharge)
    [EB.Port("inner_voltage"; unit = "V"), EB.Port("charge"; unit = "A*s")]
end
EB.feedthrough(::TestCharge) = [false]
EB.initial_continuous(b::TestCharge) = [b.charge]
function EB.outputs!(y, b::TestCharge, x, z, u, t)
    y[1][] = b.empty + b.slope * x[1]
    y[2][] = x[1]
    return nothing
end
EB.derivatives!(dx, ::TestCharge, x, z, u, t) = (dx[1] = u[1][]; nothing)
function EB.balance(b::TestCharge, x, z, u, t)
    return (; supplied = (b.empty + b.slope * x[1]) * u[1][], lost = 0.0,
        stored = b.empty * x[1] + b.slope * x[1]^2 / 2)
end

struct TestBattery <: TerminalBlock
    empty::Float64
    slope::Float64
    charge::Float64
    resistance::Float64
    slow_resistance::Float64
    slow_capacitance::Float64
end
EB.about(::Type{TestBattery}) = inside("Battery", "Its voltage falls with its charge.")
function EB.settings(::Type{TestBattery})
    return [number("empty", 10.0), number("slope", 0.1), number("charge", 20.0),
        number("resistance", 0.05), number("slow_resistance", 0.1),
        number("slow_capacitance", 5.0)]
end
EB.terminals(::TestBattery) = ["p", "n"]
function EB.parts(b::TestBattery)
    return [Circuits.source("cell", 3, 2; input = 1),
        Circuits.resistor("inside", 3, 4, b.resistance),
        Circuits.resistor("slow", 4, 1, b.slow_resistance),
        Circuits.capacitor("store", 4, 1, b.slow_capacitance)]
end
EB.behaviour(b::TestBattery) = TestCharge(b.empty, b.slope, b.charge)
EB.measures(::TestBattery) = ["current" => (1, :i, "Current that charges it")]

@testset "a battery loses its voltage with its charge" begin
    E, k, Q, R0, R1, C1, RL = 10.0, 0.1, 20.0, 0.05, 0.1, 5.0, 2.0
    c = Circuit()
    place!(c, "battery", TestBattery(E, k, Q, R0, R1, C1))
    place!(c, "load", Resistor(RL))
    join!(c, "battery.p", "load.p")
    ground!(c, "battery.n", "load.n")
    b = CircuitBlock(c; outputs = (
        "load.voltage", "battery.charge", "battery.inner_voltage"))
    @test isempty(EB.inports(b)) && length(EB.initial_continuous(b)) == 5
    # charge q and voltage v of the slow pair: i = (E + k q − v) / (R0 + RL)
    R, tend = R0 + RL, 3.0
    q, v = after([-k/R 1/R; k/(R * C1) -1/(R * C1)-1/(R1 * C1)], [-E / R, E / (R * C1)],
        [Q, 0.0], tend)
    i = (E + k * q - v) / R
    r = simulate(["b" => b], [], tend)
    record("E27", "battery at a resistor, charge", abs(last(r, "b.battery_charge") / q - 1), 1e-9)
    record("E27", "  voltage of the load", abs(last(r, "b.load_voltage") / (RL * i) - 1), 1e-9)
    record("E27", "  energy balance", r.energy["b"], 1e-9)
    @test last(r, "b.battery_inner_voltage") ≈ E + k * q
    # The file needs nothing new, and the block comes back with its behaviour.
    text = EB.circuittext(c)
    d = CircuitBlock(EB.readcircuit(text; types = [TestBattery, Resistor]);
        outputs = "battery.charge")
    @test last(simulate(["b" => d], [], tend), "b.battery_charge") ==
          last(r, "b.battery_charge")
end

# ---------------------------------------------------------------- behaviours that depend on each other

"Its output is `gain` times what it reads at once, plus the input `add` from outside."
struct TestFollower <: EB.SignalBlock
    gain::Float64
end
EB.about(::Type{TestFollower}) = inside("Follower", "Answers at once.")
EB.settings(::Type{TestFollower}) = [number("gain", 0.5)]
EB.inports(::TestFollower) = [EB.Port("voltage"), EB.Port("add")]
EB.outports(::TestFollower) = [EB.Port("answer")]
EB.outputs!(y, b::TestFollower, x, z, u, t) = (y[1][] = b.gain * u[1][] + u[2][]; nothing)

"""
A meter between a and b whose voltage sets a source between c and d, behind a resistor. With
`own`, it measures its own output instead.
"""
struct TestAmplifier <: TerminalBlock
    gain::Float64
    own::Bool
end
EB.about(::Type{TestAmplifier}) = inside("Amplifier", "A source set by a voltage.")
function EB.settings(::Type{TestAmplifier})
    [number("gain", 0.5), EB.Setting("own", :flag, false; help = "For a test")]
end
EB.terminals(::TestAmplifier) = ["a", "b", "c", "d"]
function EB.parts(::TestAmplifier)
    return [
        Circuits.resistor("meter", 1, 2, 1e3), Circuits.source("source", 5, 4; input = 2),
        Circuits.resistor("inside", 5, 3, 1.0)]
end
EB.measures(b::TestAmplifier) = ["voltage" => (b.own ? 3 : 1, :v)]
EB.behaviour(b::TestAmplifier) = TestFollower(b.gain)

@testset "what depends on each other at once is calculated in the right order" begin
    EB.publish!(TestAmplifier)
    # Three amplifiers in a row, placed in the wrong order. Each loses 1/1001 at its resistor.
    c = Circuit()
    place!(c, "third", TestAmplifier(2.0, false))
    place!(c, "first", TestAmplifier(3.0, false))
    place!(c, "supply", VoltageSource())
    place!(c, "second", TestAmplifier(-0.5, false))
    place!(c, "load", Resistor(1e3))
    join!(c, "supply.p", "first.a")
    join!(c, "first.c", "second.a")
    join!(c, "second.c", "third.a")
    join!(c, "third.c", "load.p")
    ground!(
        c, "supply.n", "first.b", "first.d", "second.b", "second.d", "third.b", "third.d",
        "load.n")
    b = CircuitBlock(c; outputs = ("load.voltage", "second.answer"))
    @test [p.name for p in EB.inports(b)] ==
          ["third_add", "first_add", "supply_voltage", "second_add"]
    @test all(EB.feedthrough(b)) &&
          [w.name for w in b.units] == ["first", "second", "third"]
    y, x = (fill(0.0), fill(0.0)), EB.initial_continuous(b)
    u = (fill(0.1), fill(0.2), fill(4.0), fill(0.3))
    outputs!(b, u) = (EB.outputs!(y, b, x, [0.0], u, 0.0); (y[1][], y[2][]))
    f = 1000 / 1001
    second = -0.5 * (3 * 4 + 0.2) * f + 0.3
    @test all(outputs!(b, u) .≈ ((2second * f + 0.1) * f, second))
    # Asked for the first one only, nobody reads what the others need, and no input waits.
    b = CircuitBlock(c; outputs = "first.answer")
    @test EB.feedthrough(b) == [false, true, true, false]
    @test check(b)
    filter!(!=(TestAmplifier), EB.CATALOGUE)

    # one that needs its own output, and two that need each other
    d = Circuit()
    place!(d, "echo", TestAmplifier(0.5, true))
    place!(d, "load", Resistor())
    join!(d, "echo.c", "load.p", "echo.a")
    ground!(d, "echo.d", "echo.b", "load.n")
    e = refusal(() -> CircuitBlock(d))
    @test e.code === :circle &&
          says(e, "echo", "voltage of echo.inside", "echo.source", "it sets")
    d = Circuit()
    place!(d, "left", TestAmplifier(0.5, false))
    place!(d, "right", TestAmplifier(0.5, false))
    join!(d, "left.c", "right.a")
    join!(d, "right.c", "left.a")
    ground!(d, "left.b", "left.d", "right.b", "right.d")
    e = refusal(() -> CircuitBlock(d))
    @test e.code === :circle && says(e, "left", "right", "capacitor")
    # a capacitor at one of the meters ends the circle
    place!(d, "store", Capacitor(1e-6))
    join!(d, "store.p", "left.a")
    ground!(d, "store.n")
    @test CircuitBlock(d) isa CircuitBlock
end

"Switches a load off above a voltage and on again below another, by its own behaviour."
struct TestGuard <: EB.SignalBlock
    high::Float64
    low::Float64
end
EB.about(::Type{TestGuard}) = inside("Guard", "On and off with a difference.")
EB.settings(::Type{TestGuard}) = [number("high", 6.0), number("low", 4.0)]
EB.inports(::TestGuard) = [EB.Port("voltage")]
EB.outports(::TestGuard) = [EB.Port("drain")]
EB.feedthrough(::TestGuard) = [false]
EB.initial_continuous(::TestGuard) = [0.0]
EB.outputs!(y, ::TestGuard, x, z, u, t) = (y[1][] = x[1]; nothing)
EB.condition_count(::TestGuard) = 2
function EB.conditions!(on, b::TestGuard, x, z, u, t)
    on[1], on[2] = u[1][] >= b.high, u[1][] <= b.low
    return nothing
end
function EB.event!(x, b::TestGuard, k, on, z, u, t)
    u[1][] >= b.high && (x[1] = 1)
    u[1][] <= b.low && (x[1] = 0)
    return nothing
end
struct TestDrain <: TerminalBlock
    high::Float64
    low::Float64
end
EB.about(::Type{TestDrain}) = inside("Drain", "Empties a capacitor when it is too full.")
EB.settings(::Type{TestDrain}) = [number("high", 6.0), number("low", 4.0)]
EB.terminals(::TestDrain) = ["p", "n"]
function EB.parts(::TestDrain)
    return [
        Circuits.capacitor("store", 1, 2, 1e-3), Circuits.switch("valve", 1, 3; gate = 1),
        Circuits.resistor("drain", 3, 2, 10.0)]
end
EB.measures(::TestDrain) = ["voltage" => (1, :v)]
EB.behaviour(b::TestDrain) = TestGuard(b.high, b.low)

@testset "a behaviour that switches" begin
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "wire", Resistor(20.0))
    place!(c, "tank", TestDrain(6.0, 4.0))
    join!(c, "supply.p", "wire.p")
    join!(c, "wire.n", "tank.p")
    ground!(c, "supply.n", "tank.n")
    b = CircuitBlock(c; outputs = ("tank.voltage", "tank.drain"))
    r = simulate(["b" => b], [], 0.2; inputs = ["b.supply_voltage" => t -> 10.0])
    # up towards 10 V with 20 ms, down towards 10/3 V with 20/3 ms
    up(v, w) = 0.02log((10 - v) / (10 - w))
    down = 0.02 / 3 * log((6 - 10 / 3) / (4 - 10 / 3))
    edges = [up(0, 6)]
    while edges[end] < 0.2
        push!(edges, edges[end] + (isodd(length(edges)) ? down : up(4, 6)))
    end
    g = r["b.tank_drain"]
    found = [r.t[k] for k in 2:length(g) if g[k] != g[k - 1]]
    @test length(found) == count(<(0.2), edges) > 8
    record("E28", "a behaviour that switches, error of its edges in seconds",
        maximum(abs, found - edges[1:length(found)]), 1e-9)
    record("E28", "  energy balance", r.energy["b"], 1e-9)
end

@testset "blocks with a behaviour pass the check" begin
    own = [TestFuse, TestBattery, TestAmplifier, TestDrain]
    EB.publish!(own...)
    for T in own
        @test check(T())
    end
    filter!(T -> !(T in own), EB.CATALOGUE)
    # numbers that carry a derivative go through the behaviour as well
    c = place!(Circuit(), "battery", TestBattery())
    place!(c, "load", Resistor(2.0))
    join!(c, "battery.p", "load.p")
    ground!(c, "battery.n", "load.n")
    b = CircuitBlock(c; outputs = "battery.charge")
    x, dx = EB.initial_continuous(b), zeros(5)
    EB.event!(x, b, 1, true, [0.0], (), 1e-9)
    d = Vector{Dual}(undef, 5)
    EB.derivatives!(
        d, b, [Dual(q, Float64(j == 5)) for (j, q) in enumerate(x)], [0.0], (), 1.0)
    @test d[5].d ≈ -0.1 / 2.05 && d[1].d ≈ 0.1 / 2.05 / 5       # more charge, more current
    # one block in several threads
    r = simulate(["b" => b], [], 1.0)
    same = fetch.([Threads.@spawn last(simulate(["b" => b], [], 1.0), "b.battery_charge")
                   for _ in 1:8])
    @test all(==(last(r, "b.battery_charge")), same)
end
