# Controllers for converters, each at work with its converter as a circuit.

"Takes a list of signals apart into pieces of `width` values."
struct Pieces <: SignalBlock
    count::Int
    width::Int
end
about(::Type{<:Pieces}) = TEXTS
inports(b::Pieces) = [Port("all"; size = (b.count * b.width,))]
function outports(b::Pieces)
    [Port("out$k"; size = b.width == 1 ? () : (b.width,)) for k in 1:(b.count)]
end
function outputs!(y, b::Pieces, x, z, u, t)
    for k in 1:(b.count), i in 1:(b.width)

        y[k][i] = u[1][b.width * (k - 1) + i]
    end
    return nothing
end
"Three signals as one."
struct Together <: SignalBlock end
about(::Type{<:Together}) = TEXTS
inports(::Together) = [Port("in$k") for k in 1:3]
outports(::Together) = [Port("out"; size = (3,))]
outputs!(y, ::Together, x, z, u, t) = (y[1] .= (u[1][], u[2][], u[3][]); nothing)
"The sum of several signals."
struct Added <: SignalBlock
    count::Int
end
about(::Type{<:Added}) = TEXTS
inports(b::Added) = [Port("in$k") for k in 1:(b.count)]
outports(::Added) = [Port("out")]
outputs!(y, ::Added, x, z, u, t) = (y[1][] = sum(v -> v[], u); nothing)
"The same signals with the other sign."
struct Minus <: SignalBlock end
about(::Type{<:Minus}) = TEXTS
inports(::Minus) = [Port("in"; size = (3,))]
outports(::Minus) = [Port("out"; size = (3,))]
outputs!(y, ::Minus, x, z, u, t) = (y[1] .= .-u[1]; nothing)
"A circuit from blocks by name, joints `\"a.p b.n\"`, and what is at the reference."
function wired(blocks, joints, ground; outputs, step = Inf)
    c = Circuit()
    foreach(q -> place!(c, q[1], q[2]), blocks)
    foreach(q -> join!(c, split(q)...), joints)
    ground!(c, split(ground)...)
    return CircuitBlock(c; outputs, largest_step = step)
end
"The values of a signal at the times k T, just as a sampled block reads them."
function at_samples(r, name, T, ks)
    s = r[name]
    return [s[findlast(t -> abs(t - k * T) < 1e-10, r.t)] for k in ks]
end

# ---------------------------------------------------------------- direct voltage

"""
The averaged converter and its controller by hand: voltage and current at the beginning of each
period. The load changes from R1 to R2 after `change` periods.
"""
function averaged(kind, V, L, C, (R1, R2), aim, wi, wv, T, N, change; most)
    i, v, load, list = 0.0, kind == "boost" ? V : 0.0, 0.0, [(0.0, 0.0)][1:0]
    for k in 0:(N - 1)
        push!(list, (v, i))
        R = k < change ? R1 : R2
        m = kind == "buck" ? 1.0 : kind == "boost" ? max(v / V, 1.0) : 1 + v / V
        e = C * wv * (aim - v)
        wish = clamp(m * (e + load), 0, most)
        K = L * (1 - exp(-wi * T)) / T
        u = K * (wish - i)                    # wanted voltage of the coil
        d = kind == "buck" ? (v + u) / V :
            kind == "boost" ? 1 - (V - u) / v : (u + v) / (V + v)
        c = clamp(d, 0, 0.95)
        got = kind == "buck" ? c * V - v :
              kind == "boost" ? V - (1 - c) * v : c * (V + v) - v
        load += T * wv / 4 * (e + ((c == d ? wish : i + got / K) / m - e - load))
        # small steps of the mean values; the diode lets no current back
        for _ in 1:50
            h = T / 50
            drive = kind == "buck" ? c * V - v :
                    kind == "boost" ? V - (1 - c) * v : c * V - (1 - c) * v
            to_output = kind == "buck" ? i : (1 - c) * i
            i, v = max(i + h * drive / L, 0.0), v + h * (to_output - v / R) / C
        end
    end
    return list
end

@testset "voltage controller for DC converters" begin
    V, L, C, f, limit = 48.0, 3e-4, 4e-4, 20e3, 25.0
    N, change, T = 1200, 600, 1 / f
    cases = [("buck", 24.0, (4.0, 2.5), 1200.0), ("boost", 80.0, (16.0, 11.0), 1000.0),
        ("buck-boost", 36.0, (8.0, 6.0), 1000.0)]
    held, model, largest = worst_of(cases) do kind, aim, (R1, R2), wv
        way = kind == "buck-boost" ? -1 : 1
        b = DCConverter(; kind, inductance = L, capacitance = C, start_voltage = kind ==
                                                                                 "boost" ?
                                                                                 V : 0.0)
        c = wired(
            ["supply" => VoltageSource(), "converter" => b,
                "load" => Resistor(R1), "more" => Resistor(1 / (1 / R2 - 1 / R1)),
                "switch" => IdealSwitch()],
            ["supply.p converter.in", "converter.out load.p switch.a", "switch.b more.p"], "supply.n converter.n load.n more.n";
            outputs = ("converter.output_voltage", "converter.coil_current"))
        control = DCConverterController(;
            converter = kind, inductance = L, capacitance = C, current_bandwidth = 8e3,
            voltage_bandwidth = wv, current_limit = limit, sampling_frequency = f)
        r = simulate(
            [
                "control" => control, "pulses" => PulseWidthModulator(frequency = f), "plant" =>
                    c],
            ["control.duty" => "pulses.duty", "pulses.gate" => "plant.converter_gate",
                "plant.converter_output_voltage" => "control.output_voltage", "plant.converter_coil_current" => "control.coil_current"],
            N * T; stops = [change * T], edges = true,
            inputs = ["control.voltage_reference" => t -> way * aim,
                "control.input_voltage" => t -> V,
                "plant.supply_voltage" => t -> V, "plant.switch_gate" =>
                    t -> Float64(t >= change * T)])
        v = way * at_samples(r, "plant.converter_output_voltage", T, 0:(N - 1))
        byhand = averaged(kind, V, L, C, (R1, R2), aim, 8e3, wv, T, N, change; most = limit)
        return (max(abs(v[change] - aim), abs(v[N] - aim)) / aim,
            maximum(abs, v - first.(byhand)) / aim,
            maximum(r["plant.converter_coil_current"]) / limit)
    end
    record("SC43", "buck, boost, buck-boost: voltage at the end, relative", held, 1e-3)
    record("SC43", "  start and change of the load against averaged equations", model, 0.03)
    record("SC43", "  largest current with its ripple, relative to the limit", largest, 1.15)
    @test_throws "has to be below" DCConverterController(voltage_bandwidth = 2e4)
    for converter in ("buck", "boost", "buck-boost"), both_directions in (false, true)

        @test check(DCConverterController(; converter, both_directions))
    end
end

# ---------------------------------------------------------------- thyristors

"Valves of a bridge from the phases to p and n, with names that begin with `name`."
function thyristor_bridge(name)
    blocks = ["$name$k" => IdealThyristor() for k in 1:6]
    joints = [isodd(k) ? "grid.$("abc"[(k + 1) ÷ 2]) $name$k.anode" :
              "grid.$("abc"[k ÷ 2]) $name$k.cathode" for k in 1:6]
    up = ["$name$k.cathode" for k in (1, 3, 5)]
    down = ["$name$k.anode" for k in (2, 4, 6)]
    return blocks, joints, up, down
end
const E50, W50 = 325.0, 2pi * 50

@testset "voltage controller for a thyristor bridge" begin
    Lg, R = 1e-3, 5.0
    blocks, joints, up, down = thyristor_bridge("t")
    plant = wired(
        [blocks; "grid" => ThreePhaseVoltageSource(0.0, Lg); "coil" => Inductor(0.08);
         "load" => Resistor(R);
         "source" => VoltageSource()],
        [joints; join([up; "coil.a"], " "); "coil.b load.p"; "load.n source.p";
         join([down; "source.n"], " ")],
        "grid.n"; outputs = (
            "coil.voltage", "load.voltage", "source.voltage", "coil.current"),
        step = 5e-4)
    # rectifier, and inverter that takes power from a source in the load
    cases = [(300.0, 0.0, 0.0), (300.0, 0.0, 40.0),
        (-250.0, -400.0, 0.0), (-250.0, -400.0, 40.0)]
    runs = map(cases) do (wanted, source, integral_gain)
        Threads.@spawn begin
            local blocks = Any[
                "control" => ThyristorVoltageController(; grid_inductance = Lg, integral_gain),
                "pulses" => ThyristorPulses(),
                "gates" => Pieces(6, 1), "plant" => plant, "bridge" => Added(3), "mean" => MovingAverage()]
            local wires = [
                "control.firing" => "pulses.firing", "pulses.gates" => "gates.all",
                "plant.coil_current" => "control.current",
                "plant.coil_voltage" => "bridge.in1", "plant.load_voltage" => "bridge.in2",
                "plant.source_voltage" => "bridge.in3",
                "bridge.out" => "mean.signal"]
            append!(wires, ["gates.out$k" => "plant.t$(k)_gate" for k in 1:6])
            integral_gain > 0 && begin
                push!(blocks, "sixth" => MovingAverage(frequency = 300.0))
                append!(wires, [
                    "bridge.out" => "sixth.signal", "sixth.mean" => "control.voltage"])
            end
            r = simulate(blocks, wires, 0.3; reltol = 1e-7, abstol = 1e-9, most = 100_000,
                inputs = ["control.voltage_reference" => t -> wanted,
                    "control.grid_amplitude" => t -> E50,
                    "control.grid_frequency" => t -> 50.0, "pulses.angle" => t -> W50 * t,
                    "plant.grid_voltage" => t -> three(W50 * t, E50), "plant.source_voltage" =>
                        t -> source])
            (abs(last(r, "mean.mean") - wanted) / E50,
                abs(last(r, "plant.coil_current") - (wanted - source) / R) * R / E50)
        end
    end
    found = fetch.(runs)
    record("SC44", "thyristor bridge, formula alone: mean voltage, relative",
        max(found[1][1], found[3][1]), 5e-3)
    record("SC44", "  with the integral part", max(found[2][1], found[4][1]), 5e-4)
    # without a grid, and beyond what the bridge can give
    c = ThyristorVoltageController(integral_gain = 0.0)
    @test stepped!(c, [0.0], 100.0, 0.0, 0.0, 50.0)[1] == 2.6
    @test stepped!(c, [0.0], 1e4, 0.0, E50, 50.0)[1] ≈ 0.1
    z = [0.0]
    foreach(_ -> stepped!(ThyristorVoltageController(), z, 1e4, 0.0, E50, 50.0, 500.0), 1:100)
    @test z == [0.0] && check(ThyristorVoltageController()) && check(c) &&
          check(ThyristorPulses(enable_input = true))
end

@testset "voltage controller for a cycloconverter" begin
    Lg, R, L, f, A = 5e-4, 5.0, 0.02, 10.0, 250.0
    p, joints_p, up_p, down_p = thyristor_bridge("p")
    n, joints_n, up_n, down_n = thyristor_bridge("n")
    plant = wired(
        [p; n; "grid" => ThreePhaseVoltageSource(0.0, Lg); "coil" => Inductor(L);
         "load" => Resistor(R)],
        [joints_p; joints_n; join([up_p; down_n; "coil.a"], " "); "coil.b load.p";
         join([down_p; up_n; "load.n"], " ")],
        "grid.n"; outputs = (
            "coil.voltage", "load.voltage", "coil.current", "grid.current"),
        step = 5e-4)
    blocks = Any[
        "control" => CycloconverterController(grid_inductance = Lg), "firing" => Pieces(6, 1), "enable" => Pieces(
            6, 1)]
    wires = ["control.firing" => "firing.all", "control.enable" => "enable.all"]
    inputs = Any[
        "control.voltage_reference" => t -> three(2pi * f * t, A), "control.grid_amplitude" => t -> E50, "control.grid_frequency" => t -> 50.0]
    for (k, q) in enumerate("abc")
        append!(blocks,
            ["plant$q" => plant, "v$q" => Added(2),
                "h$q" => HarmonicMeasurement(frequency = f, parts = 1)])
        append!(wires,
            ["plant$q.coil_voltage" => "v$q.in1",
                "plant$q.load_voltage" => "v$q.in2", "v$q.out" => "h$q.signal"])
        push!(inputs, "plant$q.grid_voltage" => t -> three(W50 * t, E50))
        for (j, bank) in enumerate("pn")
            i = 2(k - 1) + j
            append!(blocks,
                ["pulses$bank$q" => ThyristorPulses(enable_input = true),
                    "gates$bank$q" => Pieces(6, 1)])
            append!(wires,
                ["firing.out$i" => "pulses$bank$q.firing",
                    "enable.out$i" => "pulses$bank$q.enable",
                    "pulses$bank$q.gates" => "gates$bank$q.all"])
            append!(wires, ["gates$bank$q.out$m" => "plant$q.$bank$(m)_gate" for m in 1:6])
            push!(inputs, "pulses$bank$q.angle" => t -> W50 * t)
        end
    end
    push!(blocks, "currents" => Together())
    append!(wires, ["plant$q.coil_current" => "currents.in$k"
                    for (k, q) in enumerate("abc")])
    push!(wires, "currents.out" => "control.current")
    r = simulate(blocks, wires, 0.21; inputs, reltol = 1e-7, abstol = 1e-9, most = 100_000)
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
    @test check(CycloconverterController())
end

# ---------------------------------------------------------------- rectifier

@testset "rectifier with a power factor of one" begin
    L, R, C, f, aim, Rload = 5e-3, 0.1, 1e-3, 5e3, 700.0, 80.0
    T, N, step_at = 1 / f, 900, 450
    legs = ["leg$q" => HalfBridge() for q in "abc"]
    plant = wired(
        [legs; "grid" => ThreePhaseVoltageSource(R, L); "star" => OpenEnd();
         "store" => Capacitor(C, aim); "load" => Resistor(Rload);
         "switch" => IdealSwitch(); "more" => Resistor(Rload)],
        [["grid.$q leg$q.out" for q in "abc"];
         "lega.p legb.p legc.p store.p load.p switch.a"; "switch.b more.p";
         "grid.n star.a"],
        "lega.n legb.n legc.n store.n load.n more.n"; outputs = (
            "store.voltage", "grid.current"))
    control = RectifierController(;
        inductance = L, resistance = R, capacitance = C, current_bandwidth = 1500.0,
        voltage_bandwidth = 200.0, sampling_frequency = f)
    grid(t) = three(W50 * t, E50)
    r = simulate(
        ["control" => control,
            "pulses" => BridgeModulator(common_mode = "space vector", frequency = f),
            "gates" => Pieces(3, 2),
            "plant" => plant, "in" => Minus(), "power" => PowerMeasurement(),
            "thd" => DistortionMeasurement(), "one" => Pieces(3, 1)],
        [["control.reference" => "pulses.reference", "pulses.gates" => "gates.all",
             "plant.store_voltage" => "control.direct_voltage",
             "plant.grid_current" => "in.in", "in.out" => "control.current",
             "in.out" => "power.current", "in.out" => "one.all",
             "one.out1" => "thd.signal"];
         ["gates.out$k" => "plant.leg$(q)_gates" for (k, q) in enumerate("abc")]],
        N * T; stops = [step_at * T], edges = true, reltol = 1e-7, abstol = 1e-9, most = 100_000,
        inputs = ["control.voltage_reference" => t -> aim,
            "control.grid_voltage" => grid, "control.angle" => t -> W50 * t,
            "control.grid_frequency" => t -> 50.0, "plant.grid_voltage" => grid, "power.voltage" =>
                grid,
            "plant.switch_gate" => t -> Float64(t >= step_at * T)])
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
    @test check(control) && check(RectifierController(calculation_delay = true))
    @test_throws "leaves nothing" RectifierController(reactive_current = 60.0)
end
