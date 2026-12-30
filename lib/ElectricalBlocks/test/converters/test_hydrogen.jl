# Fuel cell and electrolyser against their static curves and a step worked out by hand.

@testset "fuel cell and electrolyser" begin
    E, B, j0, R, C, N = 1.21, 0.045, 0.02, 3e-3, 1.5, 40
    jl, c = 60.0, 0.025
    fuel = FuelCell(
        cells = N, ideal_voltage = E, activation_voltage = B, exchange_current = j0,
        resistance = R, layer_capacitance = C, limiting_current = jl, concentration_voltage = c)
    split_ = Electrolyser(cells = N, ideal_voltage = E, activation_voltage = B,
        exchange_current = j0, resistance = R, layer_capacitance = C)
    # Fuel Cell Handbook, equations 2-20 and 2-29, with the law that holds for small currents too
    lost(b, j) = B * asinh(j / 2j0) - (b isa FuelCell ? c * log(1 - j / jl) : 0.0)
    worst = energy = step = gas = 0.0
    for (b, sign_) in ((fuel, -1), (split_, 1))
        for j in (0.01, 1.0, 20.0, 59.0)
            tau = C * (B / j + (b isa FuelCell ? c / (jl - j) : 0.0))
            s = simulate(["b" => inside(b)], [], 40tau; inputs = ["b.current" =>
                t -> sign_ * j])
            worst = max(worst, abs(last(s, "b.inner_voltage") /
                                   (N * (E + sign_ * lost(b, j))) -
                                   1))
            energy = max(energy, s.energy["b"])
            gas = max(gas, abs(last(s, "b.hydrogen") * 2 * 96485.33212 / (N * j) - 1))
        end
        # A step from 5 A to 30 A: the overvoltage as the state, and j from it by halving
        over = lost(b, 5.0)
        find(v) = root(j -> lost(b, j) - v, 0.0, b isa FuelCell ? prevfloat(jl) : 1e3)
        t = 0.012
        over = march((v, _) -> [(30 - find(v[1])) / C], [over], t, 1500)[1]
        s = simulate(["b" => inside(b)], [], 1.0 + t; stops = [1.0],
            inputs = ["b.current" => t -> sign_ * (t < 1 ? 5.0 : 30.0)])
        step = max(step, abs(last(s, "b.inner_voltage") / (N * (E + sign_ * over)) - 1))
        @test abs(over / lost(b, 30.0) - 1) > 0.002                  # still on its way
    end
    record("PE29", "lasting voltage of fuel cell and electrolyser", worst, 1e-9)
    record("PE29", "  hydrogen against the law of Faraday", gas, 1e-6)
    record("PE29", "  voltage during a step of the current", step, 1e-8)
    record("PE29", "  chemical and electrical energy and heat", energy, 1e-9)
    # large currents: the straight line of Tafel over the logarithm
    @test lost(split_, 100.0) ≈ B * log(100 / j0) rtol = 1e-6

    # Both in a circuit. By hand: the current where the voltages balance.
    s = alone(fuel, ["load" => Resistor(1.5)], ["cell.p load.p"], "load.n"; stop = 5.0,
        outputs = ["load.current", "cell.current", "cell.hydrogen"])
    i = root(i -> N * (E - lost(fuel, i) - R * i) - 1.5i, 0.0, 59.9)
    a = max(abs(last(s, "c.load_current") / i - 1), abs(last(s, "c.cell_current") / -i - 1))
    @test last(s, "c.cell_hydrogen") ≈ N * i / 2 / 96485.33212 rtol = 1e-7
    energy = s.energy["c"]
    wire = ["wire" => Resistor(0.2), "supply" => VoltageSource()]
    joints = ["cell.p wire.n", "wire.p supply.p"]
    s = alone(split_, wire, joints, "supply.n"; stop = 5.0, outputs = ["cell.current"],
        inputs = ["c.supply_voltage" => t -> 70.0])
    i = root(i -> 70 - 0.2i - N * (E + lost(split_, i) + R * i), 0.0, 100.0)
    record("PE30", "both cells in a circuit",
        max(a, abs(last(s, "c.cell_current") / i - 1)), 1e-8)
    record("PE30", "  energy balance", max(energy, s.energy["c"]), 1e-9)
    # with too little voltage nothing flows, and nothing flows back
    s = alone(split_, wire, joints, "supply.n"; stop = 1.0,
        outputs = ["cell.current", "cell.inner_voltage"],
        inputs = ["c.supply_voltage" => t -> 40.0])
    @test last(s, "c.cell_current") == 0 && last(s, "c.cell_inner_voltage") ≈ N * E
    # without the diode it does, and the cell runs the other way round
    b = Electrolyser(cells = N, ideal_voltage = E, activation_voltage = B,
        exchange_current = j0, resistance = R, layer_capacitance = C, one_way = false)
    s = alone(b, wire, joints, "supply.n"; stop = 5.0, outputs = ["cell.current"],
        inputs = ["c.supply_voltage" => t -> 40.0])
    i = root(i -> 40 - 0.2i - N * (E + B * asinh(i / 2j0) + R * i), -100.0, 0.0)
    @test last(s, "c.cell_current") ≈ i rtol = 1e-7
end
