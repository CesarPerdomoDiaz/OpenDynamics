# What the rest of the program does with blocks of the electrical library: names, units, messages, generated code, linear
# models, stability, searching, scripts and the operations for agents.
using OpenDynamics, LinearAlgebra
isdefined(Main, :LibraryRuns) || include("library.jl")
using .LibraryRuns: difference, studio, someinputs, signalblocks, plant, Wave, EB
const LB = OpenDynamics

"A block of the library behind a source, for a run of `T`."
function behind(type, input; source = ("control.sine", (;)), T = 1.0, prm...)
    m = Model("t")
    add_block!(m, "src", source[1]; source[2]...)
    add_block!(m, "b", type; prm...)
    connect!(m, "src.y" => "b.$input")
    experiment!(m; tStop = T, outputInterval = T / 100, reltol = 1e-10, abstol = 1e-12)
    return m
end

@testset "names, settings and texts" begin
    for T in signalblocks()
        dd = LB.blockdef(LB.librarytype(T))
        @test dd !== nothing && dd.origin == "OpenDynamics"
        # a unit that the program does not know could neither be converted nor checked on a wire
        ports = LB.defaultparams(dd) |> dd.ports
        for q in (ports[1]..., ports[2]..., dd.params...)
            @test isempty(q.unit) || LB.knownunit(q.unit) ||
                  error("$(dd.type) uses the unit \"$(q.unit)\"")
        end
        # what the catalogue says can be typed in again
        for q in dd.params
            @test isequal(LB.convertparam(q, LB.jsonable(q.default), q.unit, ""), q.default)
        end
    end
    @test LB.librarytype(EB.DCExciterPID) == "library.dc_exciter_pid"
    @test LB.librarytype(EB.PulseWidthModulator) == "library.pulse_width_modulator"
    problems(m) = [d.message for d in check(m) if d.severity === :error]
    m = behind("library.lead_lag", "in"; lag_time = 0.0)
    @test occursin("must be above 0", only(problems(m)))
    m = behind("library.lead_lag", "in"; limit = "state", lead_time = 1.0)
    @test occursin("a limit on the state is for a lag", only(problems(m)))
    m = behind("library.lead_lag", "in"; lag_time = (20, "ms"))
    @test isempty(problems(m)) &&
          simulate(m)["b.out"][end] ≈
          simulate(behind("library.lead_lag", "in"; lag_time = 0.02))["b.out"][end]
    m = behind("library.park_transform", "angle"; source = (
        "control.constant", (; unit = "V")))
    @test any(occursin("uses rad but is connected", q) for q in problems(m))
    q = LB.describeblock("library.park_transform")
    @test q["inputs"][1]["values"] == 3 && occursin("Krause", only(q["equations"]))
end

@testset "direct loops are found through library blocks" begin
    function loop(type; prm...)
        m = behind("control.sum", "u1")
        add_block!(m, "piece", type; prm...)
        connect!(m, "b.y" => "piece.in")
        connect!(m, "piece.out" => "b.u2")
        return m
    end
    d = check(loop("library.lead_lag"; lead_time = 1.0))
    @test any(q -> q.code == "algebraic-loop" && "piece" in q.related, d)
    @test isempty(check(loop("library.lead_lag")))          # a lag does not answer at once
end

@testset "generated code" begin
    m = behind("library.lead_lag", "in"; lag_time = 0.1)
    simulate(m)
    setparam!(m, "b.lag_time", 0.2)
    setparam!(m, "b.gain", 3.0)
    @test simulate(m).meta["structuralCacheHit"]
    @test any(q -> occursin("rates", q["code"]), LB.readablecode(compile(m))["lines"])
    # between events nothing is allocated, whatever the block
    spent(f, a, x, R) = @allocated for _ in 1:100
        f(a, x, R, 0.0)
    end
    settled(f, a, x, R) = (spent(f, a, x, R); spent(f, a, x, R))          # the first call compiles
    for T in (EB.PulseWidthModulator, EB.BridgeModulator,
        EB.PhaseLockedLoop, EB.DCExciter, EB.PowerMeasurement,
        EB.InductionMachine, EB.CircuitBlock)
        cm = compile(studio(["b" => T()], [], someinputs(T())))
        R, x = LB.rundata(cm, LB.runoptions(cm.model.experiment), LB.EventRecord[]),
        copy(cm.x0)
        LB.firstvalues!(cm, R, x, 0.0)
        y = zeros(max(length(cm.signals) + length(cm.stores), cm.nwatch, length(x), 1))
        @test all(f -> settled(f, y, x, R) == 0, (cm.prog.sig, cm.prog.con, cm.prog.edg)) &&
              settled(cm.prog.rhs, similar(x), x, R) == 0
    end
end

@testset "edges known in advance" begin
    # a pulse of a thousandth of the period, between output instants and steps of the solver
    m = behind("library.pulse_width_modulator", "duty";
        source = ("control.constant", (; value = 1e-3)),
        T = 0.01, frequency = 1000.0, alignment = "start")
    add_block!(m, "sum", "control.integrator")
    connect!(m, "b.gate" => "sum.u")
    r = simulate(m)
    jumps = [r.t[k] for k in 2:length(r.t) if r["b.gate"][k] != r["b.gate"][k - 1]]
    wanted = sort([[k / 1000 for k in 1:10]; [k / 1000 + 1e-6 for k in 0:9]])
    record("LB05", "edges of short pulses [s]",
        length(jumps) == length(wanted) ? maximum(abs, jumps .- wanted) : 1.0, 1e-12)
    record("LB05", "integral of the pulses", abs(r["sum.y"][end] - 1e-5), 1e-15)
    @test r.meta["steps"] < 200
end

@testset "a circuit as a block" begin
    text = """
    circuit 1
    supply = VoltageSource
    valve = IdealSwitch
    freewheel = IdealDiode forward_voltage=0.7
    coil = Inductor inductance=0.0001
    output = Capacitor capacitance=0.0001
    load = Resistor resistance=4.0
    join supply.p valve.a
    join valve.b coil.a freewheel.cathode
    join coil.b output.p load.p
    ground supply.n freewheel.anode output.n load.n
    """
    b = EB.CircuitBlock(; circuit = text, outputs = ["load.voltage", "coil.current"])
    parts = ["pulses" => EB.PulseWidthModulator(; frequency = 100e3), "converter" => b]
    worst, place, r, _ = difference(parts, ["pulses.gate" => "converter.valve_gate"],
        [
            "pulses.duty" => Wave(bias = 0.4), "converter.supply_voltage" =>
                Wave(bias = 24.0)], 1e-3)
    worst > 1e-6 && println(place)
    record("LB06", "buck converter as a block against the package", worst, 1e-6)
    record("LB06", "energy balance of the converter", r.ledger["relativeResidual"], 1e-8)
    m = studio(["b" => b], [], [
        "b.supply_voltage" => Wave(bias = 24.0), "b.valve_gate" => Wave(bias = 1.0)])
    setparam!(m, "b.circuit", "circuit 1\nload = Resistor resistance=\"a\"")
    @test any(d -> d.code == "bad-parameter", check(m))
end

@testset "linear models, stability and pulses" begin
    m = behind("library.lead_lag", "in"; gain = 2.0, lead_time = 0.3, lag_time = 0.1)
    l = linearize(m, "src.y", "b.out")
    A, B, C, D, _ = LB.reduced(l)
    record("LB07", "lead-lag: linear model against 2(1 + 0.3s)/(1 + 0.1s)",
        maximum(abs((C * ((s * I - A) \ B))[1] + D[1] - 2(1 + 0.3s) / (1 + 0.1s))
        for s in (0.0im, 1.0im, 10im, 100im)), 1e-6)
    limited = behind(
        "library.lead_lag", "in"; source = ("control.constant", (; value = 5.0)),
        limit = "state", lag_time = 0.1)
    w = linearize(limited, "src.y", "b.out"; at = 1.0).warnings
    @test any(occursin("at a limit", q) for q in w)
    pulsed = behind("library.pulse_width_modulator", "duty")
    e = try
        linearize(pulsed, "src.y", "b.gate")
        nothing
    catch e
        e
    end
    @test e isa ModelError && occursin("times of its own", first(e.diagnostics).message)
    verdict(m) = verify(m, Dict("checks" => [Dict("kind" => "stable")]))["checks"][1]
    @test verdict(pulsed)["status"] == "inconclusive"
    parts, wires = plant()
    model = studio(parts, wires, [
        "exciter.reference" => Wave(), "governor.load_reference" => Wave()])
    experiment!(model; tStop = 1.0)
    # the slowest mode of the whole plant is the washout of the stabiliser, which forgets within 10 s
    v = verdict(model)
    v["status"] == "passed" || println(v["message"])
    @test v["status"] == "passed" && -0.12 < v["measured"] < -0.08
    drive = behind("library.speed_controller", "speed_reference";
        source = ("control.constant", (; value = 5.0)))
    add_block!(drive, "plant", "control.first_order"; tau = 0.5)
    connect!(drive, "b.torque_reference" => "plant.u")
    connect!(drive, "plant.y" => "b.speed")
    experiment!(drive; tStop = 2.0)
    @test verdict(drive)["status"] == "passed"               # a sampled loop, over one cycle of its clock
end

@testset "runs that are continued, repeated or side by side" begin
    parts = ["pwm" => EB.PulseWidthModulator(; frequency = 200.0),
        "lag" => EB.LeadLag(; lag_time = 0.01, limit = "state", upper = 0.45),
        "speed" => EB.SpeedController(; sampling_frequency = 100.0)]
    m = studio(parts, ["pwm.gate" => "lag.in"],
        ["pwm.duty" => Wave(bias = 0.5, amplitude = 0.3, omega = 20.0),
            "speed.speed_reference" => Wave(bias = 1.0),
            "speed.speed" => Wave(amplitude = 0.5, omega = 30.0)])
    experiment!(m; tStop = 0.4, outputInterval = 0.01, reltol = 1e-10, abstol = 1e-12)
    cm = compile(m)
    whole = LB.finalstate(cm, m.experiment)
    half = LB.finalstate(cm, merge(m.experiment, Dict{String, Any}("tStop" => 0.2)))
    rest = LB.finalstate(cm, merge(m.experiment, Dict{String, Any}("tStart" => 0.2)), half)
    record("LB08", "a run in two parts against one",
        max(maximum(abs, rest[1] .- whole[1]), maximum(abs, rest[2] .- whole[2])), 1e-9)
    once = simulate(cm)
    runs = Vector{Any}(undef, 8)
    Threads.@threads for k in eachindex(runs)
        runs[k] = simulate(cm)
    end
    @test all(q -> q.data == once.data, runs)
    # the exported script gives the same numbers
    file = tempname() * ".jl"
    write(file, LB.exportjulia(m))
    script = Module(:Script)
    Core.eval(script, :(ARGS = String[]))
    redirect_stdout(devnull) do
        Base.include(script, file)
    end
    @test Base.invokelatest(getglobal, script, :result).data == simulate(m).data
end

@testset "operations for searching, subsystems and agents" begin
    truth = behind(
        "library.lead_lag", "in"; source = ("control.step", (;)), T = 1.0, lag_time = 0.2)
    r = simulate(truth)
    m = behind(
        "library.lead_lag", "in"; source = ("control.step", (;)), T = 1.0, lag_time = 0.1)
    f = LB.fitdata(
        m, Dict("t" => r.t[1:5:end], "columns" => Dict("y" => r["b.out"][1:5:end])),
        Dict("b.lag_time" => [0.01, 1.0]); signals = Dict("y" => "b.out"))
    record(
        "LB09", "a time constant found from a recording", abs(f["set"]["b.lag_time"] -
                                                              0.2), 1e-6)
    e = Dict("checks" =>
        [Dict("kind" => "final", "signal" => "b.out", "target" => 1.0, "tolerance" =>
            0.02)])
    @test verify(truth, e)["status"] == "passed" && strength(truth, e)["score"] > 0.5
    @test sweep(truth, e, Dict("b.lag_time" => [0.1, 2.0]))["passing"] == 1
    inner = Model("inside")
    add_block!(inner, "src", "control.step")
    add_block!(inner, "s", "core.subsystem")
    add_block!(inner, "s/in", "core.inport")
    add_block!(inner, "s/piece", "library.lead_lag"; lag_time = 0.2)
    add_block!(inner, "s/out", "core.outport")
    connect!(inner, "src.y" => "s.in")
    connect!(inner, "in.y" => "piece.in"; within = "s")
    connect!(inner, "piece.out" => "out.u"; within = "s")
    experiment!(inner; tStop = 1, outputInterval = 0.01, reltol = 1e-10, abstol = 1e-12)
    @test simulate(inner)["s.out"][end] ≈ r["b.out"][end]
    # energy dispatch leaves the block out and says so
    # the examples in the guide for agents, exactly as printed
    inguide(topic) = [LB.parsejson(q.match)["edits"]
                      for q in eachmatch(r"\{\"model\".*?\}\}\]\}"s, LB.guidetext(topic))]
    house = LB.applyedits(Model("house"), only(inguide("energy")))
    add_block!(house, "src", "control.constant")
    add_block!(house, "piece", "library.lead_lag"; name = "Piece")
    connect!(house, "src.y" => "piece.in")
    @test any(startswith("Piece: not part of the energy balance"), simulate(house).meta["discarded"])
    # the example in the guide for agents, exactly as printed
    buck, m = [LB.applyedits(Model("guide"), q) for q in inguide("library")]
    record("LB10", "example in the guide: voltage of the converter against 0.4 · 24 V",
        abs(simulate(buck)["load.voltage"][end] - 9.6), 0.5)
    r = simulate(m)
    record(
        "LB10", "example in the guide: d against 325 V", abs(r["park.vector[1]"][end] -
                                                             325), 0.1)
end

@testset "a refusal in the middle of a run names the block" begin
    m = behind("library.gate_driver", "command";
        source = ("control.sine", (; frequency = 1e5)), T = 0.01,
        turn_on_delay = 5e-3, turn_off_delay = 5e-3)
    r = simulate(m)
    @test r.status === :failed &&
          occursin("b: The command of the gate driver", r.message) && r.t[end] > 0
end
