# Loads with constant power and constant current on a capacitor, whose voltage is known exactly.

@testset "loads with constant power and current" begin
    C, v0, low = 2e-3, 100.0, 40.0
    worst = energy = 0.0
    for (kind, demand) in (("constant power", 500.0), ("constant current", 6.0), (
        "constant power", -300.0))
        power = kind == "constant power"
        # until the lowest voltage, then a resistor
        t1 = power ? C * (v0^2 - low^2) / 2demand : C * (v0 - low) / demand
        R = power ? low^2 / demand : low / demand
        t2 = demand > 0 ? t1 + 1.5R * C : 0.01
        v = demand > 0 ? low * exp(-1.5) : sqrt(v0^2 - 2demand * t2 / C)
        b = ControlledLoad(kind = kind, lowest_voltage = low, capacitance = C, start_voltage = v0)
        s = alone(b, ["end" => OpenEnd()], ["cell.p end.a"], ""; stop = t2, reltol = 1e-11,
            outputs = ["cell.voltage"], inputs = ["c.cell_demand" => t -> demand])
        worst = max(worst, abs(last(s, "c.cell_voltage") / v - 1))
        energy = max(energy, s.energy["c"])
    end
    record("PE36", "loads that discharge a capacitor", worst, 1e-9)
    record("PE36", "  energy balance", energy, 1e-9)
    # the other polarity is the same load turned round
    ask(b, v, d) = (y = (fill(0.0),);
        outputs!(y, inside(b), Float64[], Float64[], (fill(v), fill(d)), 0.0); y[1][])
    for kind in ("constant power", "constant current"), v in (3.0, 10.0, 25.0),
        d in (-7.0, 7.0)
        b = ControlledLoad(kind = kind)
        @test ask(b, -v, d) == -ask(b, v, d) && sign(ask(b, v, d)) == sign(d)
    end
    # With a time constant the load needs no capacitor: behind a resistor its current approaches
    # the smaller root of V − R i = P / i.
    V, R, P, tau = 100.0, 2.0, 800.0, 1e-3
    wire = ["supply" => VoltageSource(), "wire" => Resistor(R)]
    joints = ["supply.p wire.p", "wire.n cell.p"]
    s = alone(
        ControlledLoad(response_time = tau, capacitance = 0.0), wire, joints, "supply.n";
        stop = 4e-3, outputs = ["cell.current", "cell.voltage"],
        inputs = ["c.supply_voltage" => t -> V, "c.cell_demand" => t -> P])
    i = march((i, _) -> [(P / (V - R * i[1]) - i[1]) / tau], [0.0], 4e-3, 4000)[1]
    record("PE37", "load with a time constant behind a resistor",
        abs(last(s, "c.cell_current") / i - 1), 1e-8)
    record("PE37", "  energy balance", s.energy["c"], 1e-9)
    # Without both, the load and the resistor wait for each other, and the message says what helps.
    e = try
        alone(ControlledLoad(capacitance = 0.0), wire, joints, "supply.n"; stop = 1e-3)
    catch e
        e
    end
    @test e isa Refusal && e.code === :circle && occursin("capacitor", e.hint)
end
