# First loop — exported from OpenDynamics Studio, model digest d0686bfe83231ea6
# A proportional controller around a first-order plant. The exact response is K/(1+K)·(1 − exp(−(1+K)t)).
# Run with:  julia --project=<OpenDynamics folder> thisfile.jl [traces.csv]
using OpenDynamics

function build()
    m = Model("First loop"; id="first-loop")
    add_block!(m, "err", "control.sum"; name="Error", signs="+-")   # y = u₁ − u₂
    add_block!(m, "gain", "control.gain"; name="Controller", K=4)   # y(t) = K · u(t)
    add_block!(m, "plant", "control.first_order"; name="Plant", K=1, tau=1, x0=0)   # τ·dy/dt = −y + K·u; y(0) = y₀
    add_block!(m, "ref", "control.step"; name="Reference")   # y(t) = initial for t < t₀, final for t ≥ t₀
    add_block!(m, "scope", "control.scope"; name="Scope")   # 
    connect!(m, "err.y" => "gain.u"; id="err-y--gain-u")
    connect!(m, "gain.y" => "plant.u"; id="gain-y--plant-u")
    connect!(m, "plant.y" => "err.u2"; id="plant-y--err-u2")
    connect!(m, "plant.y" => "scope.u1"; id="plant-y--scope-u1")
    connect!(m, "ref.y" => "err.u1"; id="ref-y--err-u1")
    experiment!(m; abstol=1.0e-10, mode="dynamic", outputInterval=0.1, reltol=1.0e-8, seed=1, solver="tsit5", tStart=0, tStop=5)
    return m
end

model = build()
result = simulate(model)
println(result)
isempty(ARGS) || OpenDynamics.writecsv(ARGS[1], result)
