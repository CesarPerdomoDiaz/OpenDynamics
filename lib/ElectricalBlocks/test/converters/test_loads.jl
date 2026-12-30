# Loads with constant power and constant current on a capacitor, whose voltage is known exactly.

@testset "loads with constant power and current" begin
    C, v0, low = 2e-3, 100.0, 40.0
    c = circuit(
        ["store" => Capacitor(C, v0), "load" => CurrentSource()], ["store.p load.p"],
        "store.n load.n")
    joined = ["c.store_voltage" => "b.voltage", "b.current" => "c.load_current"]
    worst = energy = 0.0
    for (kind, demand) in (("constant power", 500.0), ("constant current", 6.0), (
        "constant power", -300.0))
        power = kind == "constant power"
        # until the lowest voltage, then a resistor
        t1 = power ? C * (v0^2 - low^2) / 2demand : C * (v0 - low) / demand
        R = power ? low^2 / demand : low / demand
        t2 = demand > 0 ? t1 + 1.5R * C : 0.01
        v = demand > 0 ? low * exp(-1.5) : sqrt(v0^2 - 2demand * t2 / C)
        s = simulate(
            ["b" => ControlledLoad(kind, low, 0.0),
                "c" => CircuitBlock(c; outputs = "store.voltage")],
            joined, t2; reltol = 1e-11, inputs = ["b.demand" => t -> demand])
        worst = max(worst, abs(last(s, "c.store_voltage") / v - 1))
        energy = max(energy, s.energy["b"], s.energy["c"])
    end
    record("PE36", "loads that discharge a capacitor", worst, 1e-9)
    record("PE36", "  energy balance", energy, 1e-9)
    # the other polarity is the same load turned round
    ask(b, v, d) = (y = (fill(0.0),);
        outputs!(y, b, Float64[], Float64[], (fill(v), fill(d)), 0.0); y[1][])
    for kind in ("constant power", "constant current"), v in (3.0, 10.0, 25.0),
        d in (-7.0, 7.0)
        b = ControlledLoad(kind = kind)
        @test ask(b, -v, d) == -ask(b, v, d) && sign(ask(b, v, d)) == sign(d)
    end
    # With a time constant the load needs no capacitor: behind a resistor its current approaches
    # the smaller root of V − R i = P / i.
    V, R, P, tau = 100.0, 2.0, 800.0, 1e-3
    c = circuit(
        ["supply" => VoltageSource(), "wire" => Resistor(R), "load" => CurrentSource()],
        ["supply.p wire.p", "wire.n load.p"], "supply.n load.n")
    s = simulate(
        ["b" => ControlledLoad("constant power", 10.0, tau),
            "c" => CircuitBlock(c; outputs = "load.voltage")],
        ["c.load_voltage" => "b.voltage", "b.current" => "c.load_current"], 4e-3;
        inputs = ["c.supply_voltage" => t -> V, "b.demand" => t -> P])
    i = march((i, _) -> [(P / (V - R * i[1]) - i[1]) / tau], [0.0], 4e-3, 4000)[1]
    record("PE37", "load with a time constant behind a resistor",
        abs(last(s, "b.current") / i - 1), 1e-8)
    record("PE37", "  energy balance", s.energy["b"], 1e-9)
end
