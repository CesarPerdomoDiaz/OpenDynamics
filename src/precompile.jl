# Compile the solver and the run loop once, at install time, so that a first run only has to build the
# small function generated for its own diagram.

function warmupmodel(ts=0.0)
    m = Model("Warm-up")
    add_block!(m, "ref", "control.step")
    add_block!(m, "err", "control.sum")
    add_block!(m, "gain", "control.gain"; K=2)
    add_block!(m, "sat", "control.saturation"; lower=-0.8, upper=0.8)
    add_block!(m, "plant", "control.first_order")
    add_block!(m, "scope", "control.scope")
    connect!(m, "ref.y" => "err.u1")
    connect!(m, "plant.y" => "err.u2")
    if ts > 0
        add_block!(m, "hold", "control.zoh"; Ts=ts)
        connect!(m, "err.y" => "hold.u")
        connect!(m, "hold.y" => "gain.u")
    else
        connect!(m, "err.y" => "gain.u")
    end
    connect!(m, "gain.y" => "sat.u")
    connect!(m, "sat.y" => "plant.u")
    connect!(m, "plant.y" => "scope.u1")
    experiment!(m; tStop=1)
    return m
end

@setup_workload begin
    @compile_workload begin
        for ts in (0.0, 0.1)
            m = parsemodel(canonical(todict(warmupmodel(ts))))
            simulate(m)
            simulate(m; solver="rk4", dt=0.01)
            check(m)
        end
        try
            m = warmupmodel()
            setparam!(m, "sat.upper", -2)
            simulate(m)
        catch e
            sprint(showerror, e)
        end
        linearize(warmupmodel(), "gain.y", "plant.y"; openloop=true)
        lqr([0.0 1.0; 0.0 0.0], [0.0; 1.0;;], Matrix(1.0I, 2, 2), fill(1.0, 1, 1))
        canonical(catalog())
        mktempdir() do dir                      # the command line; without this a small run spends seconds compiling
            withenv("OPENDYNAMICS_PLUGINS" => joinpath(dir, "none.json"), "OPENDYNAMICS_HOME" => dir) do
                Worker.warmup(todict(warmupmodel()))
                f = joinpath(dir, "warm.od.json")
                savemodel(f, warmupmodel())
                for a in (["run", f, "--csv", joinpath(dir, "out.csv"), "--set", "gain.K=3", "--stop", "2"], ["check", f], ["export", f, joinpath(dir, "out.jl")], ["equations", f], ["version"], ["help"])
                    main(a; out=IOBuffer(), err=IOBuffer())
                end
            end
        end
    end
    empty!(PROGRAMS)
    empty!(PROGRAM_ORDER)
    VERSIONS[] = nothing
end
