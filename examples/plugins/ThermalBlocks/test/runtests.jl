# julia --project=<OpenDynamics folder> examples/plugins/ThermalBlocks/test/runtests.jl
push!(LOAD_PATH, joinpath(@__DIR__, ".."))
using OpenDynamics, ThermalBlocks, Test
ThermalBlocks.register()
@testset "room" begin
    m = Model("room")
    add_block!(m, "heat", "control.constant"; value = [1000.0], unit = "W")
    add_block!(m, "room", "thermal.room"; T0 = 5.0)
    connect!(m, "heat.y" => "room.q")
    r = simulate(m; tStop = 5000.0)
    exact = 15 .- 10 .* exp.(-r.t .* 100 / 5e5)          # settles at 5 + q/UA = 15 °C
    @test maximum(abs, r["room.T"] .- exact) < 1e-5
    @test r.ledger["relativeResidual"] < 1e-9
end
