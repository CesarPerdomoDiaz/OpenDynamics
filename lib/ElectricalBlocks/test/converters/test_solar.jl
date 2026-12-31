# Solar cells against published points, and against the same equation solved by halving.

@testset "solar cells" begin
    current(b, v, light = 1000.0, T = 298.15) = (y = (fill(0.0),);
        outputs!(y, inside(b), Float64[], Float64[], (fill(v), fill(light), fill(T)), 0.0); y[1][])
    lines = filter(l -> !startswith(l, '#'), readlines(joinpath(@__DIR__, "solar_points.csv")))[2:end]
    worst = maximum(lines) do l
        photo, sat, Rs, Rsh, n, cells, v, i = parse.(Float64, split(l, ','))
        b = SolarArray(
            photocurrent = photo, saturation_current = sat, series_resistance = Rs,
            shunt_resistance = Rsh, ideality = n, cells_in_series = Int(cells))
        abs(current(b, v) - i) / photo
    end
    record("PE31", "$(length(lines)) published points of 12 modules", worst, 1e-11)

    # Light and temperature after De Soto, with 256 bits and by halving, far beyond normal use too
    k, big_ = big"8.617333262145e-5", BigFloat
    worst = 0.0
    for light in (1.0, 200.0, 1300.0), T in (230.0, 298.15, 360.0),
        v in (-30.0, 0.0, 25.0, 37.0, 60.0, 400.0),
        Rs in (1e-6, 0.3, 5.0)
        b = SolarArray(series_resistance = Rs, modules_in_series = 3, strings = 2)
        S, warm, a = big_(light) / 1000, big_(T) - big_(298.15), big_(1.1) * 60 * k * T
        photo = S * (8 + big_(4e-3) * warm)
        sat = big_(1e-9) * (big_(T) / 298.15)^3 *
              exp(big_(1.121) / (k * 298.15) -
                  big_(1.121) * (1 - big_(0.0002677) * warm) / (k * T))
        # with the voltage over the diode as the unknown, which lies between v and v + R i
        miss(d) = photo - sat * expm1(d / a) - d * S / 300 - (d - v) / Rs
        d = root(miss, min(big_(v), 0) - 1, max(big_(v), 0) + (photo + 1) * Rs + 1)
        i = (d - v) / Rs
        worst = max(worst, Float64(abs(current(b, 3.0v, light, T) / 2 - i) /
                                   max(photo, abs(i))))
    end
    record("PE32", "light from 1 to 1300 W/m², 230 to 360 K, up to 400 V", worst, 1e-9)
    @test abs(current(SolarArray(), 0.0, -5.0)) +
          abs(current(SolarArray(), 0.0, 0.0, 0.0)) < 1e-15

    # A field charges a capacitor with a resistor beside it, by hand and as a circuit.
    b = SolarArray(modules_in_series = 2, strings = 3, capacitance = 0.05)
    C, R, a = 0.05, 8.0, 1.1 * 60 * 8.617333262145e-5 * 298.15
    function one(v)                  # current of a module, by halving
        f(i) = 8 - 1e-9 * expm1((v + 0.3i) / a) - (v + 0.3i) / 300 - i
        return root(f, -100.0, 9.0)
    end
    v = march((v, _) -> [(3one(v[1] / 2) - v[1] / R) / C], [0.0], 0.4, 1500)[1]
    s = alone(b, ["load" => Resistor(R)], ["cell.p load.p"], "load.n"; stop = 0.4,
        outputs = ["load.voltage", "cell.current", "cell.cell_current"],
        inputs = ["c.cell_light" => t -> 1000.0, "c.cell_temperature" => t -> 298.15])
    record("PE33", "solar field with its capacitor and a resistor in a circuit",
        max(abs(last(s, "c.load_voltage") / v - 1),
            abs(last(s, "c.cell_current") / (v / R) - 1)), 1e-8)
    record("PE33", "  light, electrical power and heat", s.energy["c"], 1e-9)
    @test last(s, "c.cell_cell_current") ≈ 3one(v / 2) rtol = 1e-7
end
