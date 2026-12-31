# Runs that take several seconds: converters and grids as circuits, with their controllers. They are
# started together. The tests that belong to them fetch the results.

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
    i, v, load, list = 0.0, aim, 0.0, [(0.0, 0.0)][1:0]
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
        # with gaps, the mean value of a triangle
        up, down = kind == "buck" ? V - v : V, kind == "boost" ? v - V : v
        up > 0 && down > 0 &&
            (d = min(d, sqrt(2L * max(wish, 0) * down / (T * up * (up + down)))))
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

"Converters whose load changes, against the averaged equations."
function converter_runs()
    V, L, C, f, limit = 48.0, 3e-4, 4e-4, 20e3, 25.0
    N, change, T = 1200, 600, 1 / f
    cases = [("buck", 24.0, (4.0, 2.5), 1200.0), ("boost", 80.0, (16.0, 11.0), 1000.0),
        ("buck-boost", 36.0, (8.0, 6.0), 1000.0)]
    return worst_of(cases) do kind, aim, (R1, R2), wv
        way = kind == "buck-boost" ? -1 : 1
        b = DCConverter(; kind, inductance = L, capacitance = C, start_voltage = way * aim)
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
end
"Converters with a small load, which leaves gaps in the current. The voltage has to be right all the same."
function gap_runs()
    V, L, f, limit = 48.0, 3e-4, 20e3, 25.0
    T = 1 / f
    return worst_of([(kind, aim)
                     for (kind, aim) in (("buck", 24.0), ("boost", 80.0), (
        "buck-boost", 36.0))]) do kind, aim
        way, R = kind == "buck-boost" ? -1 : 1, 5aim
        b = DCConverter(; kind, inductance = L, capacitance = 2e-5, start_voltage = 0.97way *
                                                                                    aim)
        c = wired(["supply" => VoltageSource(), "converter" => b, "load" => Resistor(R)],
            ["supply.p converter.in", "converter.out load.p"], "supply.n converter.n load.n";
            outputs = ("converter.output_voltage", "converter.coil_current"))
        control = DCConverterController(;
            converter = kind, inductance = L, capacitance = 2e-5, current_bandwidth = 8e3,
            voltage_bandwidth = 1500.0, current_limit = limit, sampling_frequency = f)
        r = simulate(
            [
                "control" => control, "pulses" => PulseWidthModulator(frequency = f), "plant" =>
                    c],
            ["control.duty" => "pulses.duty", "pulses.gate" => "plant.converter_gate",
                "plant.converter_output_voltage" => "control.output_voltage", "plant.converter_coil_current" => "control.coil_current"],
            0.02; edges = true,
            inputs = ["control.voltage_reference" => t -> way * aim,
                "control.input_voltage" => t -> V, "plant.supply_voltage" => t -> V])
        gaps = count(==(0), at_samples(r, "plant.converter_coil_current", T, 200:400))
        v = way * at_samples(r, "plant.converter_output_voltage", T, 0:400)
        return abs(v[end] - aim) / aim, maximum(v) / aim, 201 - gaps
    end
end

const E50, W50 = 325.0, 2pi * 50

"Thyristor bridges, as rectifier and inverter: the errors of mean voltage and current for each case."
function thyristor_runs()
    Lg, R = 1e-3, 5.0
    plant = wired(
        ["bridge" => ThyristorBridge(), "grid" => ThreePhaseVoltageSource(0.0, Lg),
            "coil" => Inductor(0.08), "load" => Resistor(R), "source" => VoltageSource()],
        [["grid.$q bridge.$q" for q in "abc"]; "bridge.p coil.a"; "coil.b load.p";
         "load.n source.p"; "source.n bridge.n"],
        "grid.n"; outputs = ("bridge.voltage", "coil.current"), step = 5e-4)
    # rectifier, and inverter that takes power from a source in the load
    cases = [(300.0, 0.0, 0.0), (300.0, 0.0, 40.0),
        (-250.0, -400.0, 0.0), (-250.0, -400.0, 40.0)]
    return map(cases) do (wanted, source, integral_gain)
        Threads.@spawn begin
            blocks = Any[
                "control" => ThyristorVoltageController(; grid_inductance = Lg, integral_gain),
                "pulses" => ThyristorPulses(), "plant" => plant, "mean" => MovingAverage()]
            wires = [
                "control.firing" => "pulses.firing", "pulses.gates" => "plant.bridge_gates",
                "plant.coil_current" => "control.current", "plant.bridge_voltage" => "mean.signal"]
            if integral_gain > 0
                push!(blocks, "sixth" => MovingAverage(frequency = 300.0))
                append!(wires, ["plant.bridge_voltage" => "sixth.signal",
                    "sixth.mean" => "control.voltage"])
            end
            r = simulate(blocks, wires, 0.2; reltol = 1e-7, abstol = 1e-9, most = 100_000,
                inputs = ["control.voltage_reference" => t -> wanted,
                    "control.grid_amplitude" => t -> E50,
                    "control.grid_frequency" => t -> 50.0, "pulses.angle" => t -> W50 * t,
                    "plant.grid_voltage" => t -> three(W50 * t, E50), "plant.source_voltage" =>
                        t -> source])
            (abs(last(r, "mean.mean") - wanted) / E50,
                abs(last(r, "plant.coil_current") - (wanted - source) / R) * R / E50)
        end
    end
end

"A cycloconverter with six bridges, for a little more than two periods of its output."
function cycloconverter_run(A)
    f, Lg = 10.0, 5e-4
    plant = wired(
        ["up" => ThyristorBridge(), "down" => ThyristorBridge(),
            "grid" => ThreePhaseVoltageSource(0.0, Lg),
            "coil" => Inductor(0.02), "load" => Resistor(5.0)],
        [["grid.$q up.$q down.$q" for q in "abc"]; "up.p down.n coil.a"; "coil.b load.p";
         "up.n down.p load.n"],
        "grid.n"; outputs = ("up.voltage", "coil.current", "grid.current"), step = 5e-4)
    blocks = Any["control" => CycloconverterController(grid_inductance = Lg),
        "firing" => Pieces(6, 1),
        "enable" => Pieces(6, 1), "currents" => Together()]
    wires = ["control.firing" => "firing.all", "control.enable" => "enable.all",
        "currents.out" => "control.current"]
    inputs = Any[
        "control.voltage_reference" => t -> three(2pi * f * t, A), "control.grid_amplitude" => t -> E50,
        "control.grid_frequency" => t -> 50.0]
    for (k, q) in enumerate("abc")
        append!(blocks, [
            "plant$q" => plant, "h$q" => HarmonicMeasurement(frequency = f, parts = 1)])
        append!(wires, ["plant$q.up_voltage" => "h$q.signal",
            "plant$q.coil_current" => "currents.in$k"])
        push!(inputs, "plant$q.grid_voltage" => t -> three(W50 * t, E50))
        for (j, way) in enumerate(("up", "down"))
            i = 2(k - 1) + j
            push!(blocks, "$way$q" => ThyristorPulses(enable_input = true))
            append!(wires,
                ["firing.out$i" => "$way$q.firing", "enable.out$i" => "$way$q.enable",
                    "$way$q.gates" => "plant$q.$(way)_gates"])
            push!(inputs, "$way$q.angle" => t -> W50 * t)
        end
    end
    return simulate(
        blocks, wires, 0.21; inputs, reltol = 1e-7, abstol = 1e-9, most = 100_000)
end

"The rectifier, whose load doubles after half of the time."
function rectifier_run((; L, R, C, f, aim, Rload, N, step_at))
    T = 1 / f
    plant = wired(
        ["bridge" => ThreePhaseBridge(),
            "grid" => ThreePhaseVoltageSource(R, L), "star" => OpenEnd(),
            "store" => Capacitor(C, aim), "load" => Resistor(Rload), "switch" =>
                IdealSwitch(),
            "more" => Resistor(Rload)],
        [["grid.$q bridge.$q" for q in "abc"]; "bridge.p store.p load.p switch.a";
         "switch.b more.p"; "grid.n star.a"],
        "bridge.n store.n load.n more.n"; outputs = ("store.voltage", "grid.current"))
    control = RectifierController(;
        inductance = L, resistance = R, capacitance = C, current_bandwidth = 1500.0,
        voltage_bandwidth = 200.0, sampling_frequency = f)
    grid(t) = three(W50 * t, E50)
    return simulate(
        ["control" => control,
            "pulses" => BridgeModulator(common_mode = "space vector", frequency = f),
            "plant" => plant, "in" => Minus(), "power" => PowerMeasurement()],
        ["control.reference" => "pulses.reference",
            "pulses.gates" => "plant.bridge_gates",
            "plant.store_voltage" => "control.direct_voltage",
            "plant.grid_current" => "in.in", "in.out" => "control.current",
            "in.out" => "power.current"],
        N * T; stops = [step_at * T], edges = true, reltol = 1e-7, abstol = 1e-9, most = 100_000,
        inputs = ["control.voltage_reference" => t -> aim,
            "control.grid_voltage" => grid, "control.angle" => t -> W50 * t,
            "control.grid_frequency" => t -> 50.0, "plant.grid_voltage" => grid, "power.voltage" =>
                grid,
            "plant.switch_gate" => t -> Float64(t >= step_at * T)])
end

# ---------------------------------------------------------------- a grid that is scanned

const SCANNED_GRID = (; R = 0.4, L = 2e-3, C = 3e-5, G = 1 / 30)
const SCANNED = [10.0, 40.0, 130.0]
"A grid behind a coil, with a cable and a load, and two scans at the same point."
function impedance_run((; R, L, C, G), frequencies)
    w = GRID
    plant = wired(
        ["grid" => ThreePhaseVoltageSource(R, L),
            "cable" =>
                ThreePhaseRLC(resistance = [0.0], inductance = [0.0], capacitance = [C]),
            "load" =>
                ThreePhaseRLC(resistance = [1 / G], inductance = [0.0], capacitance = [0.0]), "added" =>
                ThreePhaseCurrentSource()],
        ["grid.abc cable.abc1", "cable.abc1 load.abc1", "load.abc1 added.abc"], "grid.n cable.a2 cable.b2 cable.c2 load.a2 load.b2 load.c2 added.n";
        outputs = ("added.voltage", "added.current"))
    kw = (; frequencies, settling = 0.06, amplitude = 2.0, begins = 0.05)
    scans = [
        "dq" => ImpedanceScan(; kw...), "pn" => ImpedanceScan(; axes = "sequences", kw...)]
    # Both scans see the same grid at the same time; only the first one disturbs it.
    return simulate([scans; "plant" => plant; "in" => Minus()],
        ["dq.disturbance" => "plant.added_current", "plant.added_current" => "in.in",
            "in.out" => "dq.current", "in.out" => "pn.current",
            "plant.added_voltage" => "dq.voltage", "plant.added_voltage" => "pn.voltage"], 1.02; edges = true, reltol = 1e-7, abstol = 1e-9,
        inputs = ["plant.grid_voltage" => t -> three(w * t, 325.0)])
end

# ---------------------------------------------------------------- a solar plant

const CELLS = (; modules_in_series = 12, strings = 2)
"""
The plant with its controller. `averaged`: without pulses. `light` is a function of time, and
`factors` at `times` change the voltage of the grid.
"""
function solar_plant(stop; averaged, light, times = Float64[], factors = Float64[],
        start, f, stops = [], reactive = 0.0, settings...)
    R, L, C = 0.1, 5e-3, 1e-3
    half = averaged ? 0.5 : 1.0
    cells = SolarArray(; CELLS..., capacitance = 1e-4 * half, start_voltage = start)
    boost = averaged ?
            AverageDCConverter(;
        kind = "boost", inductance = 2e-3, capacitance = C / 2, supply_capacitance = 5e-5,
        frequency = f, start_supply_voltage = start, start_voltage = 700.0) :
            DCConverter(; kind = "boost", inductance = 2e-3, capacitance = C, start_voltage = 700.0)
    bridge = averaged ?
             AverageBridge(; phases = 3, inductance = 0.0, supply_capacitance = C / 2,
        start_supply_voltage = 700.0) : ThreePhaseBridge()
    plant = wired(
        ["cells" => cells, "boost" => boost, "bridge" => bridge,
            "grid" => ThreePhaseVoltageSource(R, L), "star" => OpenEnd()],
        ["cells.p boost.in"; "boost.out bridge.p"; ["bridge.$q grid.$q" for q in "abc"];
         "grid.n star.a"], "cells.n boost.n bridge.n";
        outputs = (
            "cells.voltage", "boost.coil_current", "boost.output_voltage", "grid.current"))
    control = SolarPlantController(; boost_inductance = 2e-3, array_capacitance = 1e-4,
        inductance = L, resistance = R, capacitance = C,
        start_voltage = start, sampling_frequency = f, settings...)
    blocks = Any["control" => control, "plant" => plant, "power" => Product2(),
        "grid" => ProgrammedThreePhase(; amplitude = 325.0, times, amplitude_factors = factors)]
    wires = ["plant.cells_voltage" => "control.array_voltage",
        "plant.boost_coil_current" => "control.array_current",
        "plant.boost_output_voltage" => "control.direct_voltage", "plant.grid_current" => "control.grid_current",
        "grid.phases" => "control.grid_voltage", "grid.phases" => "plant.grid_voltage", "grid.angle" => "control.angle",
        "plant.cells_voltage" => "power.in1", "plant.boost_coil_current" => "power.in2"]
    if averaged
        append!(wires, ["control.duty" => "plant.boost_duty",
            "control.reference" => "plant.bridge_reference"])
    else
        append!(blocks,
            ["chop" => PulseWidthModulator(frequency = f),
                "pulses" => BridgeModulator(common_mode = "space vector", frequency = f)])
        append!(wires,
            ["control.duty" => "chop.duty", "chop.gate" => "plant.boost_gate",
                "control.reference" => "pulses.reference",
                "pulses.gates" => "plant.bridge_gates"])
    end
    return simulate(blocks, wires, stop; edges = true, stops, reltol = 1e-6, abstol = 1e-8,
        inputs = ["plant.cells_light" => light, "plant.cells_temperature" => t -> 298.15,
            "control.direct_reference" => t -> 700.0,
            "control.grid_frequency" => t -> 50.0, "control.reactive_power" =>
                t -> reactive])
end
"The integral of a product, for mean values of a power."
struct Product2 <: SignalBlock end
about(::Type{<:Product2}) = TEXTS
inports(::Product2) = [Port("in1"), Port("in2")]
outports(::Product2) = [Port("integral")]
feedthrough(::Product2) = [false, false]
initial_continuous(::Product2) = [0.0]
outputs!(y, ::Product2, x, z, u, t) = (y[1][] = x[1]; nothing)
derivatives!(dx, ::Product2, x, z, u, t) = (dx[1] = u[1][] * u[2][]; nothing)

# ---------------------------------------------------------------- converters that form a grid

const MEAN_BRIDGE = (;
    phases = 3, resistance = 0.05, inductance = 2e-3, supply_capacitance = 0.0)
"Two converters side by side at one load, which doubles after half of the time."
function sharing_run(stop, f)
    plant = wired(
        ["dc" => VoltageSource(steady = true), "one" => AverageBridge(; MEAN_BRIDGE...),
            "two" => AverageBridge(; MEAN_BRIDGE...),
            "load" =>
                ThreePhaseRLC(resistance = [30.0], inductance = [0.0], capacitance = [0.0]), "switch" =>
                ThreePhaseSwitch(),
            "more" =>
                ThreePhaseRLC(resistance = [30.0], inductance = [0.0], capacitance = [0.0])],
        [["one.$q two.$q load.$(q)1 switch.$(q)1" for q in "abc"];
         ["switch.$(q)2 more.$(q)1" for q in "abc"];
         "dc.p one.p two.p"; "load.a2 load.b2 load.c2"; "more.a2 more.b2 more.c2"],
        "dc.n one.n two.n"; outputs = ("one.current", "two.current"))
    blocks, wires, inputs = Any["plant" => plant], Pair{String, String}[],
    Any["plant.dc_voltage" => t -> 700.0, "plant.switch_gate" => t -> Float64(t >= stop / 2)]
    for (name, droop) in (("one", 0.02), ("two", 0.04))
        push!(blocks,
            "c$name" => GridFormingController(; frequency_droop = droop,
                inertia_constant = 0.5, sampling_frequency = f))
        append!(wires,
            ["plant.$(name)_current" => "c$name.current",
                "c$name.reference" => "plant.$(name)_reference"])
        append!(inputs,
            ["c$name.direct_voltage" => t -> 700.0, "c$name.power_reference" => t -> 0.0,
                "c$name.reactive_reference" => t -> 0.0])
    end
    return simulate(blocks, wires, stop; inputs, stops = [stop / 2],
        edges = true, reltol = 1e-7, abstol = 1e-9)
end
"One converter at a strong grid. The power that is asked for jumps at 0.5 s."
function swing_run(P, stop, f; settings...)
    plant = wired(
        ["dc" => VoltageSource(steady = true), "one" => AverageBridge(; MEAN_BRIDGE...),
            "grid" => ThreePhaseVoltageSource(0.1, 3e-3), "star" => OpenEnd()],
        [["one.$q grid.$q" for q in "abc"]; "dc.p one.p"; "grid.n star.a"], "dc.n one.n"; outputs = "one.current")
    return simulate(
        [
            "plant" => plant, "c" =>
                GridFormingController(; sampling_frequency = f, settings...)],
        ["plant.one_current" => "c.current", "c.reference" => "plant.one_reference"], stop; stops = [0.5], edges = true, reltol = 1e-7, abstol = 1e-9,
        inputs = ["plant.dc_voltage" => t -> 700.0,
            "plant.grid_voltage" => t -> three(GRID * t, 325.0),
            "c.direct_voltage" => t -> 700.0,
            "c.power_reference" => t -> t < 0.5 ? 0.0 : P, "c.reactive_reference" =>
                t -> 0.0])
end

# ---------------------------------------------------------------- an island

"A converter that feeds a current into the voltage it sees, ahead of it by an angle."
struct Follower <: SignalBlock
    amplitude::Float64
end
about(::Type{<:Follower}) = TEXTS
inports(::Follower) = [Port("angle"), Port("ahead")]
outports(::Follower) = [Port("current"; size = (3,))]
function outputs!(y, b::Follower, x, z, u, t)
    (y[1] .= .-three(u[1][] + u[2][], b.amplitude); nothing)
end

"A load that resonates at 50 Hz and takes just what the converter gives. The grid goes at `opens`."
const ISLAND = (;
    R = 325 / 20, C = 2.5 / (325 / 20) / GRID, L = 325 / 20 / 2.5 / GRID, opens = 0.3)
function island_run(stop; settings...)
    (; R, C, L, opens) = ISLAND
    plant = wired(
        ["grid" => ThreePhaseVoltageSource(0.5, 0.0), "switch" => ThreePhaseSwitch(),
            "load" => ThreePhaseRLC(arrangement = "side by side", resistance = [R],
                inductance = [L], capacitance = [C]), "converter" =>
                ThreePhaseCurrentSource()],
        [["grid.$q switch.$(q)1" for q in "abc"];
         ["switch.$(q)2 load.$(q)1 converter.$q" for q in "abc"]],
        "grid.n load.a2 load.b2 load.c2 converter.n"; outputs = "load.voltage")
    return simulate(
        ["plant" => plant,
            "pll" => PhaseLockedLoop(filter = false, natural_frequency = 60.0),
            "watch" => IslandingDetection(; settings...),
            "converter" => Follower(20.0)],
        ["plant.load_voltage" => "pll.voltage", "pll.angle" => "converter.angle",
            "pll.amplitude" => "watch.amplitude", "pll.frequency" => "watch.frequency",
            "watch.angle_shift" => "converter.ahead", "converter.current" => "plant.converter_current"], stop; stops = [opens], reltol = 1e-7, abstol = 1e-9,
        inputs = ["plant.grid_voltage" => t -> three(GRID * t, 325.0),
            "plant.switch_gate" => t -> Float64(t < opens),
            "watch.reset" => t -> Float64(t < 0.2)])
end

# ---------------------------------------------------------------- all together

const RECTIFIER = (; L = 5e-3, R = 0.1, C = 1e-3, f = 5e3,
    aim = 700.0, Rload = 80.0, N = 900, step_at = 450)
const LONG = (;
    converters = Threads.@spawn(converter_runs()),
    solar = Threads.@spawn(solar_plant(
        1.1; averaged = true, light = t -> t < 0.6 ? 1000.0 : 450.0,
        stops = [0.6], start = 430.0, f = 4e3, reactive = 2000.0)),
    cycloconverter = Threads.@spawn(cycloconverter_run(250.0)),
    rectifier = Threads.@spawn(rectifier_run(RECTIFIER)),
    thyristors = Threads.@spawn(thyristor_runs()),
    dip = Threads.@spawn(solar_plant(0.17; averaged = false, light = t -> 1000.0,
        times = [0.04, 0.04, 0.1, 0.1], factors = [1.0, 0.5, 0.5, 1.0],
        start = 372.0, f = 5e3)),
    impedance = Threads.@spawn(impedance_run(SCANNED_GRID, SCANNED)),
    gaps = Threads.@spawn(gap_runs()),
    sharing = Threads.@spawn(sharing_run(2.0, 2e3)),
    swing = Threads.@spawn(swing_run(
        5e3, 1.5, 4e3; voltage_droop = 0.0, virtual_resistance = 0.2)),
    islands = Threads.@spawn([
        island_run(1.3), island_run(1.3; chopping = 0.01, shift_gain = 0.12),
        island_run(1.3; chopping = 0.06, lowest_frequency = 40.0, highest_frequency = 60.0)]))
