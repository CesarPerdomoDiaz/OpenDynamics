# DC motor at constant voltage — exported from OpenDynamics Studio, model digest 9ab2b2817dd61bea
# Run with:  julia --project=<OpenDynamics folder> thisfile.jl [traces.csv]
using OpenDynamics

function build()
    m = Model("DC motor at constant voltage"; id="motor-open")
    add_block!(m, "motor", "control.dc_motor"; name="Motor")   # L·di/dt = v − R·i − k·ω; J·dω/dt = k·i − b·ω − τ_load; losses = R·i² + b·ω²
    add_block!(m, "scope", "control.scope"; name="Scope", n=2)   # 
    add_block!(m, "supply", "control.constant"; name="Supply", unit="V", value=12)   # y = value
    connect!(m, "motor.i" => "scope.u2"; id="motor-i--scope-u2")
    connect!(m, "motor.w" => "scope.u1"; id="motor-w--scope-u1")
    connect!(m, "supply.y" => "motor.v"; id="supply-y--motor-v")
    experiment!(m; abstol=1.0e-10, mode="dynamic", outputInterval=0.4, reltol=1.0e-8, seed=1, solver="tsit5", tStart=0, tStop=20)
    return m
end

model = build()
result = simulate(model)
println(result)
isempty(ARGS) || OpenDynamics.writecsv(ARGS[1], result)
