# Supply rails and the busbar.

@testset "supply rails and busbar" begin
    # Two rails, a bar with a capacitor and a resistance at each of its four connections: one
    # equation for the voltage of the bar.
    r, C, t = 0.2, 1e-3, 2e-3
    c = circuit(
        ["plus" => SupplyRail(voltage = 24.0), "minus" => SupplyRail(voltage = -5.0),
            "bar" => DCBusbar(connections = 4, capacitance = C, resistance = r,
                start_voltage = 10.0),
            "wire" => Resistor(1.0), "load" => Resistor(4.0), "low" => Resistor(8.0),
            "end" => OpenEnd()],
        ["plus.v wire.p", "wire.n bar.bar1", "bar.bar2 load.p", "bar.bar3 low.p",
            "low.n minus.v", "bar.bar4 end.a"], "bar.n load.n")
    s = simulate(
        ["c" => CircuitBlock(c; outputs = ("bar.voltage", "bar.current", "plus.current"))],
        [], t)
    G = [1 / (1 + r), 1 / (4 + r), 1 / (8 + r), 0.0]
    E = [24.0, 0.0, -5.0, 0.0]
    v = sum(G .* E) / sum(G)
    v += (10 - v) * exp(-t * sum(G) / C)
    record("PE44", "busbar between two rails, voltage and currents",
        max(abs(last(s, "c.bar_voltage") / v - 1),
            maximum(abs, last(s, "c.bar_current") - G .* (E .- v)),
            abs(last(s, "c.plus_current") + G[1] * (24 - v))), 1e-9)
    record("PE44", "  energy balance", s.energy["c"], 1e-9)
    # without resistances, and a rail directly at a capacitor that begins at its voltage
    c = circuit(
        ["rail" => SupplyRail(voltage = 5.0), "bar" => DCBusbar(connections = 2),
            "store" => Capacitor(1e-6, 5.0)], ["rail.v bar.bar1", "bar.bar2 store.p"],
        "bar.n store.n")
    s = simulate(["c" => CircuitBlock(c; outputs = ("bar.voltage", "bar.current"))], [], 1e-3)
    @test last(s, "c.bar_voltage") ≈ 5 && all(abs.(last(s, "c.bar_current")) .< 1e-12)
    @test check(DCBusbar(capacitance = 1e-3, resistance = 0.1)) &&
          check(SupplyRail(voltage = -12))
end
