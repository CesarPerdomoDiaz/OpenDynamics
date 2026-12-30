# RC circuit — exported from OpenDynamics Studio, model digest 2d7fb8c7d2762897
# A physical network: pins carry voltage and current together, unlike signal wires.
# Run with:  julia --project=<OpenDynamics folder> thisfile.jl [traces.csv]
using OpenDynamics

function build()
    m = Model("RC circuit"; id="rc-circuit")
    add_block!(m, "c", "electrical.capacitor"; name="C", C=Dict{String,Any}("unit" => "mF", "value" => 1))
    add_block!(m, "gnd", "electrical.ground"; name="Ground")
    add_block!(m, "r", "electrical.resistor"; name="R", R=Dict{String,Any}("unit" => "kΩ", "value" => 1))
    add_block!(m, "scope", "control.scope"; name="Scope")   # 
    add_block!(m, "src", "electrical.voltage_source"; name="Source")
    add_block!(m, "step", "control.step"; name="1 V step", unit="V")   # y(t) = initial for t < t₀, final for t ≥ t₀
    add_block!(m, "vm", "electrical.voltmeter"; name="Capacitor voltage")
    connect!(m, "c.n" => "gnd.p"; id="c-n--gnd-p")
    connect!(m, "c.p" => "vm.p"; id="c-p--vm-p")
    connect!(m, "r.n" => "c.p"; id="r-n--c-p")
    connect!(m, "src.n" => "gnd.p"; id="src-n--gnd-p")
    connect!(m, "src.p" => "r.p"; id="src-p--r-p")
    connect!(m, "step.y" => "src.u"; id="step-y--src-u")
    connect!(m, "vm.n" => "gnd.p"; id="vm-n--gnd-p")
    connect!(m, "vm.v" => "scope.u1"; id="vm-v--scope-u1")
    experiment!(m; abstol=1.0e-10, mode="dynamic", outputInterval=0.02, reltol=1.0e-8, seed=1, solver="tsit5", tStart=0, tStop=1)
    return m
end

model = build()
result = simulate(model)
println(result)
isempty(ARGS) || OpenDynamics.writecsv(ARGS[1], result)
