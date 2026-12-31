# Compile the solver and the run loop once, at install time, so that a first run only has to build the
# small function generated for its own diagram.

function warmupmodel(ts = 0.0)
    m = Model("Warm-up")
    add_block!(m, "ref", "control.step")
    add_block!(m, "err", "control.sum")
    add_block!(m, "gain", "control.gain"; K = 2)
    add_block!(m, "sat", "control.saturation"; lower = -0.8, upper = 0.8)
    add_block!(m, "plant", "control.first_order")
    add_block!(m, "scope", "control.scope")
    connect!(m, "ref.y" => "err.u1")
    connect!(m, "plant.y" => "err.u2")
    if ts > 0
        add_block!(m, "hold", "control.zoh"; Ts = ts)
        connect!(m, "err.y" => "hold.u")
        connect!(m, "hold.y" => "gain.u")
    else
        connect!(m, "err.y" => "gain.u")
    end
    connect!(m, "gain.y" => "sat.u")
    connect!(m, "sat.y" => "plant.u")
    connect!(m, "plant.y" => "scope.u1")
    experiment!(m; tStop = 1)
    return m
end

"""
Every block of the electrical library once, without a model around it: its texts, its ports and the calls that generated
code makes. A diagram then compiles only its own connections.
"""
function warmlibrary()
    for dd in values(REGISTRY)
        islibrary(dd) && dd.role in (:block, :gridmachine) || continue
        b = Inst("b", dd.title, dd, defaultparams(dd))
        dd.validate(b.prm)
        dd.clock(b.prm)
        b.nx, b.nd = dd.nx(b), dd.nd(b)
        dd.maxstep(b), dd.meters(b), dd.stores(b)
        w = LibraryUnit(b)
        x, z, dx = [w.x0; 0.0], [w.z0; zeros(length(w.on)); 0.0], zeros(b.nx + 1)
        knowsedges(w.block)
        EB.feedthrough(w.block)
        try
            warmunit(w, x, z, dx, length(w.z0))
        catch            # these inputs need not make sense for every block
        end
    end
end
function warmunit(w, x, z, dx, wo)
    foreach(v -> fill!(v, 0.5), w.u)
    unitstart!(w, x, z, 0, 0, 0.0)
    unitoutputs!(w, x, z, 0, 0, 0.0)
    unitrates!(w, dx, x, z, 0, 0, 0.0)
    on = zeros(length(w.on))
    unitconditions!(w, on, x, z, 0, 0, 0, 0.0)
    unitevents!(w, [0.0], 1, x, z, 0, 0, wo, 0.0)
    knowsedges(w.block) && unitedge(w, x, z, 0, 0, 0.0)
    EB.sample_time(w.block) === nothing ||
        (unitnext!(w, x, z, 0, 0, 0.0); unitcommit!(w, z, 0))
    handlespower(w.block) && unitflows!(w, x, z, 0, 0, 0.0)
    return nothing
end

@setup_workload begin
    @compile_workload begin
        warmlibrary()
        for ts in (0.0, 0.1)
            m = parsemodel(canonical(todict(warmupmodel(ts))))
            simulate(m)
            simulate(m; solver = "rk4", dt = 0.01)
            check(m)
        end
        try
            m = warmupmodel()
            setparam!(m, "sat.upper", -2)
            simulate(m)
        catch e
            sprint(showerror, e)
        end
        # a circuit, a microgrid with two stores, a motor with a sampled controller, one with pulses, two circuits
        # with switches, the second with three phases, a motor with terminals, and a grid with phasors
        for (f, stop) in ("control/rc-circuit" => 0.2, "labs/lab2-solution" => 0.2,
            "control/motor-speed" => 0.2,
            "electrical/pulsed-drive" => 1e-3, "electrical/buck-converter" => 5e-5,
            "electrical/inverter-with-valves" => 5e-4,
            "electrical/motor-on-the-grid" => 5e-3, "electrical/nine-bus-grid" => 0.05)
            m = loadmodel(joinpath(@__DIR__, "..", "examples", f * ".od.json"))
            m.experiment["tStop"] = stop
            Worker.summary("w", 1, simulate(m))
            comparemodels(m, arrange!(deepcopy(m)))
            microgridreport(simulate(m))
        end
        linearize(warmupmodel(), "gain.y", "plant.y"; openloop = true)
        lqr([0.0 1.0; 0.0 0.0], [0.0; 1.0;;], Matrix(1.0I, 2, 2), fill(1.0, 1, 1))
        canonical(catalog())
        mktempdir() do dir                      # the command line; without this a small run spends seconds compiling
            withenv("OPENDYNAMICS_PLUGINS" => joinpath(dir, "none.json"), "OPENDYNAMICS_HOME" =>
                dir) do
                Worker.warmup(todict(warmupmodel()))
                f, sv = joinpath(dir, "warm.od.json"), Service(dir)
                savemodel(f, warmupmodel())
                savemodel(joinpath(dir, "w.od.json"), warmupmodel())
                ask(k, name, args) = JSON.json(Dict(
                    "jsonrpc" => "2.0", "id" => k, "method" => "tools/call",
                    "params" => Dict("name" => name, "arguments" => args)))
                exp_ = Dict("checks" => [
                    Dict("kind" => "final", "signal" => "plant.y", "target" => 0.6, "tolerance" =>
                        0.5),
                    Dict("kind" => "overshoot", "signal" => "plant.y", "target" => 0.6, "limit" =>
                        90),
                    Dict("kind" => "stable")])
                lines = [
                    JSON.json(Dict("jsonrpc" => "2.0", "id" => 0, "method" => "initialize",
                        "params" => Dict("protocolVersion" => "2025-11-25"))),
                    JSON.json(Dict("jsonrpc" => "2.0", "id" => 1, "method" => "tools/list")),
                    ask(2, "guide", Dict()),
                    ask(3, "find_blocks", Dict("query" => "pid")),
                    ask(4, "find_blocks", Dict("type" => "control.pid")),
                    ask(5,
                        "edit_model",
                        Dict("model" => "w",
                            "edits" =>
                                [Dict("op" => "set", "param" => "gain.K", "value" => 3),
                                    Dict("op" => "add_block", "id" => "g", "type" => "control.gain"),
                                    Dict("op" => "connect", "from" => "plant.y", "to" => "g.u")])),
                    ask(6, "read_model", Dict("model" => "w")), ask(7, "simulate", Dict("model" => "w")),
                    ask(8, "verify", Dict("model" => "w", "experiment" => exp_)),
                    ask(9, "check_strength", Dict("model" => "w", "experiment" => exp_)),
                    ask(10, "read_model", Dict("model" => "nope")),
                    ask(11, "read_signal", Dict("run" => "run-1", "signals" =>
                        ["plant.y"])),
                    ask(12, "explain_check", Dict("model" => "w", "experiment" => exp_, "check" => "final_1"))]
                g = guidetext("start")          # what an agent does first: the worked example, then verify and check_strength
                append!(lines,
                    [
                        ask(20,
                            "edit_model",
                            parsejson(g[findfirst("{\"model\"", g)[1]:findfirst("}]}}]}", g)[end]])),
                        ask(21, "verify", Dict("model" => "loop")),
                        ask(22, "check_strength", Dict("model" => "loop")),
                        ask(23,
                            "edit_model",
                            Dict("model" => "loop",
                                "edits" => [Dict("op" => "disconnect", "to" => "err.u2"),
                                    Dict("op" => "remove_block", "id" => "err"),
                                    Dict("op" => "set",
                                        "param" => "plant.tau",
                                        "value" => Dict("value" => 20, "unit" => "ms"))])),
                        ask(24,
                            "sweep",
                            Dict("model" => "w", "experiment" => exp_, "over" =>
                                Dict("gain.K" => [1, 2]))), ask(25,
                            "tune",
                            Dict("model" => "w", "experiment" => exp_,
                                "tunable" => Dict("gain.K" => [1, 5]),
                                "evaluations" => 20)),
                        ask(27,
                            "find_limits",
                            Dict("model" => "w",
                                "experiment" => Dict("checks" => [
                                    Dict("kind" => "maximum", "signal" => "plant.y", "limit" =>
                                        0.5),
                                    Dict("kind" => "variation",
                                        "signal" => "plant.y / 2", "limit" => 1)]),
                                "over" => Dict("gain.K" => [0, 3]))),
                        ask(28,
                            "fit",
                            Dict("model" => "w",
                                "data" => Dict("t" => collect(0:0.1:1),
                                    "columns" => Dict("y" =>
                                        [0.6 * (1 - exp(-3t)) for t in 0:0.1:1])),
                                "signals" => Dict("y" => "plant.y"),
                                "parameters" => ["gain.K", "plant.tau"])),
                        ask(29,
                            "fit",
                            Dict("model" => "w",
                                "data" => Dict("t" => collect(0:0.1:1),
                                    "columns" => Dict("y" =>
                                        [0.6 * (1 - exp(-3t)) for t in 0:0.1:1])),
                                "signals" => Dict("y" => "plant.y"),
                                "parameters" => ["gain.K", "plant.tau"],
                                "noise" => Dict("y" => 0.1),
                                "each" => true)), ask(26, "compare", Dict("models" =>
                            ["w", "loop"]))])
                for l in lines
                    mcpserve(sv; input = IOBuffer(l * "\n"), output = IOBuffer())
                end
                for a in (
                    ["run", f, "--csv", joinpath(dir, "out.csv"),
                    "--set", "gain.K=3", "--stop", "2"],
                    ["check", f],
                    ["export", f, joinpath(dir, "out.jl")],
                    ["equations", f],
                    ["version"],
                    ["help"])
                    main(a; out = IOBuffer(), err = IOBuffer())
                end
            end
        end
    end
    empty!(PROGRAMS)
    empty!(PROGRAM_ORDER)
    VERSIONS[] = nothing
end
