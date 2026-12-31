# A solar plant: cells, boost converter and bridge as circuits, with their controller.

"The most power of the cells for this light, from the equation of the diode solved by halving."
function best_power(light)
    b = SolarArray(; CELLS...).inside
    a = b.ideality * b.cells_in_series * 1.380649e-23 * 298.15 / 1.602176634e-19
    function current(v)
        lo, hi = -10.0, 10.0
        for _ in 1:80
            i = (lo + hi) / 2
            j = v + i * b.series_resistance
            b.photocurrent * light / 1000 - b.saturation_current * expm1(j / a) -
            j / b.shunt_resistance * light / 1000 > i ? (lo = i) : (hi = i)
        end
        return lo
    end
    return maximum(v -> v * current(v), 20:0.001:36) * 12 * 2
end

"The mean power of the cells between two moments."
function mean_power(r, t0, t1)
    at(t) = r["power.integral"][findlast(q -> q <= t + 1e-12, r.t)]
    return (at(t1) - at(t0)) / (t1 - t0)
end
"Currents into the grid at the moment t: in phase with its voltage, and a quarter turn behind."
function grid_currents(r, t)
    k = findlast(q -> q <= t + 1e-12, r.t)
    i, w = r.signals["plant.grid_current"][k], GRID * r.t[k]
    v = 2 / 3 * sum(i[q] * cispi(2(q - 1) / 3) for q in 1:3) * cis(-w)
    return real(v), -imag(v)
end

@testset "a solar plant" begin
    r = fetch(LONG.solar)
    record("SC51", "solar plant: power missing from the best, full light, relative",
        1 - mean_power(r, 0.44, 0.6) / best_power(1000.0), 5e-3)
    record("SC51", "  after the light has fallen to 45 %",
        1 - mean_power(r, 0.94, 1.1) / best_power(450.0), 5e-3)
    d, q = grid_currents(r, 1.1)
    record(
        "SC51", "  reactive power that was asked for, relative", abs(1.5 * 325 * q /
                                                                     2000 - 1), 5e-3)
    record("SC51", "  power of the cells less that of the grid and the losses, relative",
        abs(1.5 * 325 * d + 1.5 * 0.1 * (d^2 + q^2) - mean_power(r, 1.06, 1.1)) /
        best_power(450.0), 2e-2)
    r = fetch(LONG.dip)
    samples = 0.06:0.0002:0.0998
    inside = [grid_currents(r, t) for t in samples]
    record("SC52", "in a dip to one half: reactive current against 2 (1 - V) I, relative",
        maximum(i -> abs(i[2] - 20) / 20, inside), 0.05)
    record("SC52", "  largest current at the samples, relative to its limit",
        maximum(t -> hypot(grid_currents(r, t)...), 0.02:0.0002:0.17) / 24, 1.1)
    direct = r["plant.boost_output_voltage"]
    record(
        "SC52", "  largest direct voltage, relative to its reference", maximum(direct) /
                                                                       700, 1.11)
    record("SC52", "  power missing 50 ms after the dip, relative to the best",
        1 - mean_power(r, 0.15, 0.17) / best_power(1000.0), 2e-2)
    dips = r["control.dip"]
    @test all(
        k -> (0.0401 < r.t[k] < 0.0999) ? dips[k] == 1 :
             (r.t[k] < 0.0399 || r.t[k] > 0.1003) ? dips[k] == 0 : true,
        eachindex(dips))
    @test_throws "at least four samples" SolarPlantController(search_interval = 1e-4)
end
