# Sampled integrator — exported from OpenDynamics Studio, model digest 11ca6246e2ba8bc6
# Run with:  julia --project=<OpenDynamics folder> thisfile.jl [traces.csv]
using OpenDynamics

function build()
    m = Model("Sampled integrator"; id="sampled-integrator")
    add_block!(m, "err", "control.sum"; name="Error", signs="+-")   # y = u₁ − u₂
    add_block!(m, "hold", "control.zoh"; name="Sample and hold", Ts=0.1)   # y(t) = u(t_k) for t_k ≤ t < t_{k+1}
    add_block!(m, "int", "control.integrator"; name="Integrator", x0=0)   # dx/dt = u; y = x,  x(0) = x₀
    add_block!(m, "one", "control.constant"; name="Reference", value=1)   # y = value
    add_block!(m, "scope", "control.scope"; name="Scope", n=2)   # 
    connect!(m, "err.y" => "hold.u"; id="err-y--hold-u")
    connect!(m, "hold.y" => "int.u"; id="hold-y--int-u")
    connect!(m, "hold.y" => "scope.u2"; id="hold-y--scope-u2")
    connect!(m, "int.y" => "err.u2"; id="int-y--err-u2")
    connect!(m, "int.y" => "scope.u1"; id="int-y--scope-u1")
    connect!(m, "one.y" => "err.u1"; id="one-y--err-u1")
    experiment!(m; abstol=1.0e-10, mode="dynamic", outputInterval=0.02, reltol=1.0e-8, seed=1, solver="tsit5", tStart=0, tStop=1)
    return m
end

model = build()
result = simulate(model)
println(result)
isempty(ARGS) || OpenDynamics.writecsv(ARGS[1], result)
