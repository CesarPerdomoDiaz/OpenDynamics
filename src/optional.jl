# Heavier packages are loaded the first time a model needs them, so that small teaching models never
# pay for, or even require, the optimiser, the stiff solver or the frequency-response tools.

const OPTIONAL = Dict(
    "stiff solver" => ["OrdinaryDiffEqRosenbrock"], "optimiser" => ["JuMP", "HiGHS"],
    "linear analysis tools" => ["ControlSystemsBase"])
const WARM = Ref(false)
const OPTIONAL_LOCK = ReentrantLock()

function needpackages(what)
    lock(OPTIONAL_LOCK) do
        for name in OPTIONAL[what]
            id = Base.identify_package(name)
            id === nothing && fail("package-missing",
                "This needs the $what ($(join(OPTIONAL[what], " and "))), which is not installed here.";
                hint = "Run from the bundled application environment (julia --project=editor/server), or add the package to yours.")
            Base.require(id)
        end
    end
    return nothing
end
needcontrol() = needpackages("linear analysis tools")
function analysis end

loaded(what) = all(n -> any(q -> q.name == n, keys(Base.loaded_modules)), OPTIONAL[what])

# Load whatever this model asks for before it is compiled. `notify` is told what is being loaded, since the
# first time takes seconds.
function prepare(m::Model, notify = identity)
    need(what) = (loaded(what) || notify("loading the " * what); needpackages(what))
    get(m.experiment, "solver", "") == "rodas5p" && need("stiff solver")
    wants(g) = any(
        b -> (get(b.params, "policy", "") == "predictive") ||
             (b.graph !== nothing && wants(b.graph)),
        values(g.blocks))
    if wants(m.graph)
        need("optimiser")
        lock(() -> WARM[] || (Base.invokelatest(warmplanner); WARM[] = true), OPTIONAL_LOCK)
    end
    return nothing
end
