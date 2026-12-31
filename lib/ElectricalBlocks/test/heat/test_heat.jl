# Heat: bodies, walls, ladders, heat sinks and a resistor.

@testset "a warm body behind a wall" begin
    wall = HeatResistance(given_by = "wall", area = 0.2, thickness = 0.02, conductivity = 0.5)
    skin = HeatResistance(given_by = "surface", area = 0.2, coefficient = 15.0)
    C, P, T0, Ta = 500.0, 50.0, 400.0, 300.0
    c = circuit(
        ["body" => HeatCapacity(C, T0), "heater" => HeatSource(), "wall" => wall,
            "skin" => skin, "meter" => HeatMeter(), "air" => TemperatureSource()],
        ["body.a heater.a wall.a", "wall.b skin.a", "skin.b meter.a", "meter.b air.a"])
    stop = 600.0
    r = run(c,
        ("body.temperature", "meter.heat_flow", "meter.heat", "air.heat_flow",
            "skin.difference"),
        stop;
        inputs = ["heater_heat_flow" => t -> P, "air_temperature" => t -> Ta])
    R = 0.02 / (0.5 * 0.2) + 1 / (15.0 * 0.2)
    T(t) = Ta + P * R + (T0 - Ta - P * R) * exp(-t / (R * C))
    record("HM01", "body behind a wall and a surface, temperature",
        along(r, "c.body_temperature", T), 1e-9)
    record("HM01", "  heat flow through the meter",
        along(r, "c.meter_heat_flow", t -> (T(t) - Ta) / R), 1e-8)
    record("HM01", "  difference at the surface",
        along(r, "c.skin_difference", t -> (T(t) - Ta) / R / (15.0 * 0.2)), 1e-8)
    @test r["c.air_heat_flow"] ≈ r["c.meter_heat_flow"]
    # first law: what comes in is stored or has passed the meter
    record("HM01", "  heat that came in, less what is stored and what has left",
        abs(P * stop - C * (T(stop) - T0) - last(r, "c.meter_heat")) / (P * stop), 1e-8)
    record("HM01", "  balance of the circuit", r.energy["c"], 1e-9)
end

"A Cauer ladder with the same impedance as the sum of R / (1 + s tau), by long division."
function layers(R, tau)
    N, D = zeros(BigFloat, 0), BigFloat[1]          # coefficients, the constant one first
    times(a, b) = [sum(
                       a[j] * b[k - j + 1]
                       for j in eachindex(a) if 1 <= k - j + 1 <= length(b);
                       init = big(0.0))
                   for k in 1:(length(a) + length(b) - 1)]
    longer(a, n) = [a; zeros(BigFloat, n - length(a))]
    for (r, t) in zip(big.(R), big.(tau))
        a, b = times(N, [1, t]), r .* D
        isempty(N) && (a = zeros(BigFloat, 1))
        n = max(length(a), length(b))
        N, D = longer(a, n) + longer(b, n), times(D, [1, t])
    end
    Rs, Cs = Float64[], Float64[]
    for k in length(R):-1:1
        C = D[k + 1] / N[k]                          # D has the degree k, N one less
        D = [D[j] - (j > 1 ? C * N[j - 1] : 0) for j in 1:k]
        r = N[k] / D[k]
        N = [N[j] - r * D[j] for j in 1:(k - 1)]
        push!(Cs, C)
        push!(Rs, r)
    end
    return Rs, Cs
end

@testset "ladders" begin
    P, T0, stop = 100.0, 300.0, 2.0
    function heated(ladder, power, stop; options...)
        c = circuit(
            ["chip" => ladder, "loss" => HeatSource(), "case" => TemperatureSource()],
            ["chip.junction loss.a", "chip.case case.a"])
        outputs = ["chip.temperature", "chip.heat_flow", "case.heat_flow"]
        ladder isa CauerLadder && push!(outputs, "chip.layers")
        return run(c, outputs, stop; options...,
            inputs = ["loss_heat_flow" => power, "case_temperature" => t -> T0])
    end
    b = CauerLadder()
    R, C, n = b.resistances, b.heat_capacities, 4
    A = zeros(n, n)
    for k in 1:n
        A[k, k] -= 1 / (R[k] * C[k])
        k < n && (A[k, k + 1] += 1 / (R[k] * C[k]))
        k > 1 && (A[k, k] -= 1 / (R[k - 1] * C[k]); A[k, k - 1] += 1 / (R[k - 1] * C[k]))
    end
    r = heated(b, t -> P, stop)
    rises(t) = exact(A, [P / C[1], 0, 0, 0], zeros(n), t)
    some = 1:10:length(r.t)
    record("HM02", "Cauer ladder, four layers, against a matrix exponential",
        maximum(off(r["c.chip_layers"][:, k] .- T0, rises(r.t[k]))
        for k in some if r.t[k] > 1e-3), 1e-7)
    record("HM02", "  heat into the case",
        off(r["c.chip_heat_flow"][some], [rises(r.t[k])[n] / R[n] for k in some]), 1e-8)
    record("HM02", "  balance", r.energy["c"], 1e-9)

    f = FosterLadder()
    r = heated(f, t -> P, stop)
    Z(t) = sum(R * (1 - exp(-t / tau)) for (R, tau) in zip(f.resistances, f.time_constants))
    record("HM03", "Foster ladder against the sum of exponentials",
        off(r["c.chip_temperature"] .- T0, P .* Z.(r.t)), 1e-8)
    @test all(≈(P), r["c.chip_heat_flow"]) && all(≈(P), r["c.case_heat_flow"])
    record("HM03", "  balance", r.energy["c"], 1e-9)

    # The same impedance as layers: the junction cannot tell them apart, whatever the power does.
    same = CauerLadder(layers(f.resistances, f.time_constants)..., T0)
    @test sum(same.resistances) ≈ sum(f.resistances)
    power(t) = 0.1 <= t < 0.4 || t >= 0.7 ? 250.0 : 20.0
    one, two = (heated(q, power, 1.0; stops = [0.1, 0.4, 0.7]) for q in (f, same))
    at(r) = [r["c.chip_temperature"][findlast(==(t), r.t)] - T0
             for t in (0.1, 0.4, 0.7, 1.0)]
    record("HM03", "Foster and Cauer ladder with one impedance, pulses of power",
        off(at(one), at(two)), 1e-8)
end

@testset "heat sinks" begin
    C, R, rated, n, Ta = 200.0, 1.5, 40.0, 0.25, 300.0
    sink = HeatSink(heat_capacity = C, start_temperature = Ta + 80, resistance = R,
        rated_difference = rated, exponent = n)
    c = circuit(["sink" => sink, "loss" => HeatSource()], ["sink.a loss.a"])
    air = "sink_air_temperature" => t -> Ta
    outputs = ("sink.temperature", "sink.heat_flow")
    r = run(c, outputs, 1000.0; inputs = ["loss_heat_flow" => t -> 0.0, air])
    rise(t) = (80.0^-n + n * t / (C * R * rated^n))^(-1 / n)
    record("HM04", "heat sink cools in still air",
        along(r, "c.sink_temperature", t -> Ta + rise(t)), 1e-9)
    record("HM04", "  its heat flow",
        along(r, "c.sink_heat_flow", t -> rise(t)^(1 + n) / (R * rated^n)), 1e-7)
    r = run(c, outputs, 8000.0; inputs = ["loss_heat_flow" => t -> 30.0, air])
    record("HM04", "  difference at a constant loss",
        abs((last(r, "c.sink_temperature") - Ta) / (30.0 * R * rated^n)^(1 / (1 + n)) - 1), 1e-8)

    blown = HeatSink(heat_capacity = C, start_temperature = Ta, cooling = "fan",
        air_speeds = [0.0, 1.0, 2.0, 5.0], fan_resistances = [1.0, 0.6, 0.4, 0.25])
    c = circuit(["sink" => blown, "loss" => HeatSource()], ["sink.a loss.a"])
    P, first_, second = 60.0, 0.8, 0.35              # resistances at 0.5 m/s and 3 m/s
    r = run(c, outputs, 200.0; stops = [100.0],
        inputs = [
            "loss_heat_flow" => t -> P, air, "sink_air_speed" => t -> t < 100 ? 0.5 : 3.0])
    warm = P * first_ * (1 - exp(-100 / (C * first_)))
    late(t) = P * second + (warm - P * second) * exp(-(t - 100) / (C * second))
    record("HM05", "heat sink with a fan that goes faster",
        along(r, "c.sink_temperature",
            t -> Ta + (t < 100 ? P * first_ * (1 - exp(-t / (C * first_))) : late(t))), 1e-9)
    # a speed that passes the corners of the table, and beyond its end
    r = run(c, outputs, 100.0; reltol = 1e-11,
        inputs = ["loss_heat_flow" => t -> P, air, "sink_air_speed" => t -> 0.08t])
    @test r.events >= 3
    record("HM05", "  its balance while the speed of the air rises", r.energy["c"], 1e-9)
end

@testset "a resistor that warms something" begin
    V, R, C, w, T0 = 325.0, 40.0, 25.0, 2pi * 50, 300.0
    c = circuit(
        ["supply" => VoltageSource(), "wire" => HeatingResistor(R),
            "body" => HeatCapacity(C, T0), "meter" => HeatMeter()],
        ["supply.p wire.p", "wire.heat meter.a", "meter.b body.a"], "supply.n wire.n")
    stop = 0.055
    r = run(c, ("wire.current", "wire.heat_flow", "body.temperature", "meter.heat"), stop;
        inputs = ["supply_voltage" => t -> V * sin(w * t)])
    energy(t) = V^2 / R * (t / 2 - sin(2w * t) / 4w)
    record("HM06", "resistor at a sine warms a body, rise of the temperature",
        abs((last(r, "c.body_temperature") - T0) * C / energy(stop) - 1), 1e-7)
    record("HM06", "  heat that has passed the meter",
        along(r, "c.meter_heat", energy), 1e-8)
    record("HM06", "  balance", r.energy["c"], 1e-9)
end
