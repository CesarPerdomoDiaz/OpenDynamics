# Lab 2 solution: hybrid storage — exported from OpenDynamics Studio, model digest d205c6cf31482b46
# The supercapacitor takes the fast part of the step and the battery follows slowly. Compare the final stored energies before calling it better.
# Run with:  julia --project=<OpenDynamics folder> thisfile.jl [traces.csv]
using OpenDynamics

function build()
    m = Model("Lab 2 solution: hybrid storage"; id="lab2-solution")
    m.basedir = @__DIR__        # data files are read relative to this script
    add_block!(m, "bat", "microgrid.battery"; name="Battery")
    add_block!(m, "bus", "microgrid.bus"; name="DC bus")
    add_block!(m, "ems", "microgrid.ems"; name="Energy management", policy="hybrid")
    add_block!(m, "load", "microgrid.load"; name="Load step", profile=Dict{String,Any}("t" => [0, 20, 40], "v" => [1000, 4500, 1000]))
    add_block!(m, "power", "control.scope"; name="Branch power", n=3)   # 
    add_block!(m, "sc", "microgrid.supercapacitor"; name="Supercapacitor")
    add_block!(m, "volt", "control.scope"; name="Bus voltage", n=1)   # 
    connect!(m, "bat.bus" => "bus.bus"; id="bat-bus--bus-bus")
    connect!(m, "bat.p" => "power.u2"; id="bat-p--power-u2")
    connect!(m, "bus.v" => "volt.u1"; id="bus-v--volt-u1")
    connect!(m, "ems.bus" => "bus.bus"; id="ems-bus--bus-bus")
    connect!(m, "load.bus" => "bus.bus"; id="load-bus--bus-bus")
    connect!(m, "load.p" => "power.u1"; id="load-p--power-u1")
    connect!(m, "sc.bus" => "bus.bus"; id="sc-bus--bus-bus")
    connect!(m, "sc.p" => "power.u3"; id="sc-p--power-u3")
    experiment!(m; abstol=1.0e-9, mode="dynamic", outputInterval=2, reltol=1.0e-7, seed=1, solver="tsit5", tStart=0, tStop=100)
    return m
end

model = build()
result = simulate(model)
println(result)
isempty(ARGS) || OpenDynamics.writecsv(ARGS[1], result)
