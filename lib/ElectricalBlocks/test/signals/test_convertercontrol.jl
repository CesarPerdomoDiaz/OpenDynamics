# Controllers for converters, each at work with its converter as a circuit.

@testset "voltage controller for DC converters" begin
    held, model, largest = fetch(LONG.converters)
    record("SC43", "buck, boost, buck-boost: voltage at the end, relative", held, 1e-3)
    record("SC43", "  start and change of the load against averaged equations", model, 0.03)
    record("SC43", "  largest current with its ripple, relative to the limit", largest, 1.15)
    @test_throws "has to be below" DCConverterController(voltage_bandwidth = 2e4)
    small, highest, without = fetch(LONG.gaps)
    record("SC43", "  with gaps in the current at a small load: voltage at the end, relative", small, 5e-3)
    record("SC43", "  highest voltage, relative", highest, 1.05)
    record("SC43", "  samples without a gap, of 201", without, 0)
end

# ---------------------------------------------------------------- thyristors

@testset "voltage controller for a thyristor bridge" begin
    found, Lg, R = fetch.(fetch(LONG.thyristors)), 1e-3, 5.0
    record("SC44", "thyristor bridge, formula alone: mean voltage, relative",
        max(found[1][1], found[3][1]), 5e-3)
    record("SC44", "  with the integral part", max(found[2][1], found[4][1]), 5e-4)
    # without a grid, and beyond what the bridge can give
    c = ThyristorVoltageController(integral_gain = 0.0)
    @test stepped!(c, [0.0], 100.0, 0.0, 0.0, 50.0)[1] == 2.6
    @test stepped!(c, [0.0], 1e4, 0.0, E50, 50.0)[1] ≈ 0.1
    z = [0.0]
    foreach(_ -> stepped!(ThyristorVoltageController(), z, 1e4, 0.0, E50, 50.0, 500.0), 1:100)
    @test z == [0.0]
end

@testset "voltage controller for a cycloconverter" begin
    A, r = 250.0, fetch(LONG.cycloconverter)
    worst = maximum(enumerate("abc")) do (k, q)
        found = last(r, "h$q.amplitude") * cis(last(r, "h$q.phase"))
        abs(found / (A * cispi(-2(k - 1) / 3)) - 1)
    end
    record("SC45", "cycloconverter: first harmonic of three voltages of 10 Hz, relative", worst, 0.03)
    on = r["control.enable"]
    record("SC45", "  moments at which both bridges of a phase had pulses",
        count(>(1), on[1:2:5, :] + on[2:2:6, :]), 0)
    # Nothing circulates: the grid gives no more than the load takes.
    record("SC45", "  largest current of the grid less that of the load, relative",
        maximum("abc") do q
            maximum(
                k -> maximum(abs, r.signals["plant$q.grid_current"][k]) -
                     abs(r.signals["plant$q.coil_current"][k]),
                eachindex(r.t))
        end / 50, 1e-3)
end

# ---------------------------------------------------------------- rectifier

@testset "rectifier with a power factor of one" begin
    (; L, R, C, f, aim, Rload, N, step_at), r = RECTIFIER, fetch(LONG.rectifier)
    T = 1 / f
    v = at_samples(r, "plant.store_voltage", T, 0:(N - 1))
    record(
        "SC46", "rectifier: direct voltage before and after a step of the load, relative",
        max(abs(v[step_at] - aim), abs(v[N] - aim)) / aim, 1e-3)
    P = 2aim^2 / Rload
    # what the grid gives is what the load takes and the resistances lose
    i = (E50 - sqrt(E50^2 - 4R * P / 1.5)) / 2R
    record("SC46", "  power from the grid against the balance, relative",
        abs(last(r, "power.active") / (1.5 * E50 * i) - 1), 5e-3)
    record("SC46", "  reactive power, relative to the active one",
        abs(last(r, "power.reactive") / last(r, "power.active")), 5e-3)
    record("SC46", "  one less the power factor", 1 - last(r, "power.power_factor"), 5e-3)
    # The loop for the voltage: after the step it falls as the linear model for its square says.
    # s = v^2 less the wanted one: s'' + a s' + a^2/4 s = -(2/C) dP/dt
    a, dP = 200.0, aim^2 / Rload
    t = (0:(N - step_at - 1)) .* T
    model = @. sqrt(aim^2 - 2 / C * dP * t * exp(-a / 2 * t))
    record("SC46", "  dip of the voltage against the linear model, relative to the dip",
        maximum(abs, v[(step_at + 1):N] - model) / (aim - minimum(model)), 0.2)
    @test_throws "leaves nothing" RectifierController(reactive_current = 60.0)
end
