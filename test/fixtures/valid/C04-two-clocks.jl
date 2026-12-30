# Two clocks — exported from OpenDynamics Studio, model digest abfca38d483e740d
# Run with:  julia --project=<OpenDynamics folder> thisfile.jl [traces.csv]
using OpenDynamics

function build()
    m = Model("Two clocks"; id="two-clocks")
    add_block!(m, "fast", "control.unit_delay"; name="fast", Ts=Dict{String,Any}("unit" => "ms", "value" => 20), x0=0)   # y[k] = u[k−1],  y[0] = x₀
    add_block!(m, "scope", "control.scope"; name="scope", n=2)   # 
    add_block!(m, "slow", "control.unit_delay"; name="slow", Ts=Dict{String,Any}("unit" => "ms", "value" => 50), x0=0)   # y[k] = u[k−1],  y[0] = x₀
    add_block!(m, "src", "control.step"; name="src", time=0.1)   # y(t) = initial for t < t₀, final for t ≥ t₀
    connect!(m, "fast.y" => "scope.u1"; id="fast-y--scope-u1")
    connect!(m, "slow.y" => "scope.u2"; id="slow-y--scope-u2")
    connect!(m, "src.y" => "fast.u"; id="src-y--fast-u")
    connect!(m, "src.y" => "slow.u"; id="src-y--slow-u")
    experiment!(m; abstol=1.0e-10, mode="dynamic", outputInterval=0.02, reltol=1.0e-8, seed=1, solver="tsit5", tStart=0, tStop=1)
    return m
end

model = build()
result = simulate(model)
println(result)
isempty(ARGS) || OpenDynamics.writecsv(ARGS[1], result)
