# Borderline cases that other libraries have met.

@testset "a diode bridge at sources without any impedance" begin
    # When two phases are equal, one diode takes over from the other. Both conducting would join
    # two sources, so the smallest difference decides, and at a start with equal phases any will do.
    V, R, w = 325.0, 20.0, 2pi * 50
    phases_(t, a) = [V * cos(w * t + a - (k - 1) * 2pi / 3) for k in 1:3]
    c = Circuit()
    for k in 1:3
        place!(c, "phase$k", VoltageSource())
        place!(c, "high$k", IdealDiode())
        place!(c, "low$k", IdealDiode())
        join!(c, "phase$k.p", "high$k.anode", "low$k.cathode")
        k > 1 && join!(c, "phase$k.n", "phase1.n")
        k > 1 && join!(c, "high$k.cathode", "high1.cathode")
        k > 1 && join!(c, "low$k.anode", "low1.anode")
    end
    place!(c, "load", Resistor(R))
    join!(c, "high1.cathode", "load.p")
    ground!(c, "low1.anode", "load.n")
    b = CircuitBlock(c; outputs = ("load.voltage", "phase1.current"), largest_step = 1e-4)
    for a in (0.0, 0.2, pi / 3)                          # at 0 two phases are equal at the start
        r = simulate(["b" => b], [], 0.021;
            inputs = ["b.phase$(k)_voltage" => t -> phases_(t, a)[k] for k in 1:3])
        exact = [maximum(phases_(t, a)) - minimum(phases_(t, a)) for t in r.t]
        # at the instant of a change both values are right
        record("E37", "bridge at ideal sources, start at $(round(a; digits = 2)), voltage",
            maximum(abs, r["b.load_voltage"][2:end] - exact[2:end]) / V, 1e-8)
        @test 6 <= r.events <= 10
    end
end

@testset "a steady source that fixes a capacitor" begin
    # The capacitor shows its state, whether or not anybody has asked for the source.
    for outputs in (("store.voltage",), ("store.voltage", "supply.voltage")),
        meter in (false, true)

        c = Circuit()
        place!(c, "supply", VoltageSource(true))
        place!(c, "store", Capacitor(3.0, 0.5))
        if meter
            place!(c, "meter", IdealTransformer(1.0))
            join!(c, "supply.p", "meter.p1")
            join!(c, "meter.n1", "store.p", "meter.p2", "meter.n2")
        else
            join!(c, "supply.p", "store.p")
        end
        ground!(c, "supply.n", "store.n")
        r = simulate(["b" => CircuitBlock(c; outputs)], [], 1.0;
            inputs = ["b.supply_voltage" => t -> 0.5])
        @test last(r, "b.store_voltage") ≈ 0.5 rtol = 1e-14
    end
end

@testset "a circuit that starts from rest and comes back to it" begin
    # A current charges the capacitor to 100 V and takes the charge out again. Nothing happens in
    # between, so without a look at how much the voltage has grown, the diode at the end would be
    # judged against the zero of the start.
    c = Circuit()
    place!(c, "pump", CurrentSource())
    place!(c, "store", Capacitor(1e-5))
    place!(c, "stop", IdealDiode())
    join!(c, "pump.n", "store.p", "stop.cathode")
    ground!(c, "pump.p", "store.n", "stop.anode")
    b = CircuitBlock(c; outputs = ("store.voltage", "stop.current"))
    T, w = 1e-3, 2pi * 1e3
    # The current is a sine, and a bit more the other way at the end.
    pump(t) = t < T ? sin(w * t) : -0.3
    r = simulate(["b" => b], [], 2T; inputs = ["b.pump_current" => pump], stops = [T])
    record("E37", "voltage after coming back to rest, of the largest",
        abs(last(r, "b.store_voltage")) / maximum(r["b.store_voltage"]), 1e-8)
    @test last(r, "b.stop_current") ≈ 0.3 && r.events < 12
end

@testset "very strong amplifiers in a loop" begin
    # The product of the gains is 7e8. A pivot near a billionth is no zero then.
    A, B = 2e4, 3.667e4
    ps = [source("V", 1, 0; input = 1), resistor("R", 1, 2, 1.0),
        voltage_to_voltage("E1", 3, 0, 2, 0, A), resistor("R3", 3, 0, 5.0),
        voltage_to_voltage("E2", 4, 0, 3, 0, -B), resistor("back", 4, 2, 2.0)]
    # by hand: v2 (1 + 1/2) = V + v4/2 with v4 = -A B v2
    v2 = 3.0 / (1.5 + A * B / 2)
    record("E37", "voltage between two strong amplifiers",
        abs(still(ps, 3.0; part = "R3")[1] / (A * v2) - 1), 1e-9)
    # A source whose current has to be zero, because its node has no other part that conducts
    c = Network([ps; voltage_to_current("G", 5, 0, 3, 4, 1e-4); resistor("R5", 5, 0, 1e4);
                 voltage_to_voltage("idle", 6, 0, 5, 0, 3e4)])
    q = Position(c, Bool[])
    @test abs(q.D[2at(c, "idle"), 1]) < 1e-12 * maximum(abs, q.D)
end
