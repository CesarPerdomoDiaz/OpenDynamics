# The optional implicit solver. Run with --project=editor/server.
using OpenDynamics, Test
@testset "stiff solver against an exact response" begin
    # x1' = -x1 + u, x2' = -1e5 (x2 - x1): the second state follows the first; an explicit solver crawls.
    m = Model("stiff")
    add_block!(m, "u", "control.constant"; value = 1.0)
    add_block!(m, "ss", "control.state_space"; A = [-1.0 0.0; 1e5 -1e5],
        B = [1.0; 0.0;;], C = [0.0 1.0], D = [0.0;;], x0 = [0.0, 0.0])
    connect!(m, "u.y" => "ss.u")
    r = simulate(m; solver = "rodas5p", tStop = 5.0,
        outputInterval = 0.05, reltol = 1e-8, abstol = 1e-10)
    a = 1e5
    exact(t) = 1 - a / (a - 1) * exp(-t) + exp(-a * t) / (a - 1)
    record("P02", "stiff response, largest error", maximum(abs, r["ss.y"] .- exact.(r.t)), 1e-6)
    e = simulate(m; solver = "tsit5", tStop = 0.05, outputInterval = 0.01)
    println("      steps per simulated second: Rodas5P ", r.meta["accepted"] / 5,
        ", Tsit5 ", round(Int, e.meta["accepted"] / 0.05))
    @test r.meta["accepted"] / 5 < 0.05 * e.meta["accepted"] / 0.05
    names = [q.name for q in keys(Base.loaded_modules)]
    @test "OrdinaryDiffEqRosenbrock" in names && !("MKL_jll" in names)
end
