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

@testset "blocks of the electrical library with the implicit solver" begin
    isdefined(Main, :LibraryRuns) || include("library.jl")
    EB = LibraryRuns.EB
    # an exciter that reaches its limits, and a converter whose switch is driven by pulses
    parts, wires = LibraryRuns.plant(; exciter = (; lower = -3.0, upper = 3.0))
    exciter = LibraryRuns.studio(parts, wires,
        ["exciter.reference" => LibraryRuns.Wave(jump = 0.08, at = 0.5),
            "governor.load_reference" => LibraryRuns.Wave()])
    experiment!(exciter; tStop = 3.0, outputInterval = 0.05, reltol = 1e-9, abstol = 1e-11)
    converter = LibraryRuns.studio(
        ["pulses" => EB.PulseWidthModulator(; frequency = 20e3),
            "converter" => EB.CircuitBlock(; outputs = ["load.voltage"],
                circuit = """
                circuit 1
                supply = VoltageSource
                valve = IdealSwitch
                freewheel = IdealDiode
                coil = Inductor inductance=0.0005
                output = Capacitor capacitance=0.0001
                load = Resistor resistance=4.0
                join supply.p valve.a
                join valve.b coil.a freewheel.cathode
                join coil.b output.p load.p
                ground supply.n freewheel.anode output.n load.n
                """)],
        ["pulses.gate" => "converter.valve_gate"],
        ["pulses.duty" => LibraryRuns.Wave(bias = 0.5),
            "converter.supply_voltage" => LibraryRuns.Wave(bias = 24.0)])
    experiment!(converter; tStop = 2e-3, outputInterval = 1e-4,
        reltol = 1e-9, abstol = 1e-11, limits = "none")
    for (what, m, signal) in (("exciter at its limit", exciter, "exciter.field_voltage"),
        ("converter with pulses", converter, "converter.load_voltage"))
        a, b = simulate(m), simulate(m; solver = "rodas5p")
        @test a.status === b.status === :success
        record("LB11", "$what: Rodas5P against Tsit5",
            maximum(abs, a[signal] .- b[signal]) / maximum(abs, a[signal]), 1e-6)
    end
end
