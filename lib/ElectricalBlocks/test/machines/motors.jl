# Motors with terminals and a shaft. They are compared with the machines with signals, or with
# equations that are written in another form, at an inverter with a dead time whose valves are all
# open at the start.
using ElectricalBlocks: TerminalBlock, Circuits

"What holds back or drives a shaft: a torque from outside."
struct ShaftLoad <: TerminalBlock end
function about(::Type{<:ShaftLoad})
    About("Load"; group = "Tests", help = "A torque.", source = "None")
end
ElectricalBlocks.terminals(::ShaftLoad) = ["shaft"]
ElectricalBlocks.kinds(::ShaftLoad) = [:rotation]
inports(::ShaftLoad) = [Port("torque"; unit = "N*m")]
ElectricalBlocks.parts(::ShaftLoad) = [Circuits.currentsource("", 1, 0; input = 1)]
ElectricalBlocks.publish!(ShaftLoad)

"The largest difference of several pairs of signals, each by its largest value."
function worst_of(r, pairs)
    return maximum(apart(r[a], r[b]) for (a, b) in pairs)
end

"""
A motor with three terminals at a battery and three half bridges, and beside it the machine with
signals on a shaft of its own. It gets the voltages that the legs show. `wave` gives the references
from angle and time. Until `start` all valves are open.
"""
function at_inverter(
        motor, machine; V, wave, load, start = 0.002, stop = 0.02, slip_rings = nothing)
    c = Circuit()
    place!(c, "battery", VoltageSource())
    place!(c, "motor", motor)
    place!(c, "load", ShaftLoad())
    ground!(c, "battery.n")
    join!(c, "motor.shaft", "load.shaft")
    for (k, a) in enumerate("abc")
        place!(c, "leg$k", ElectricalBlocks.HalfBridge())
        join!(c, "leg$k.p", "battery.p")
        join!(c, "leg$k.n", "battery.n")
        join!(c, "leg$k.out", "motor.$a")
    end
    measured = ("current", "torque", "speed", "angle")
    names = [["leg$k.voltage" for k in 1:3]; ["motor.$q" for q in measured]]
    blocks = Pair{String, Any}["p" => CircuitBlock(c; outputs = names), "m" => machine,
        "s" => Shaft(inertia = motor.inertia, viscous_friction = motor.viscous_friction,
            initial_speed = motor.initial_speed, initial_angle = motor.initial_angle),
        "w" => Map(wave, (), (); out = (3,)),
        "mod" => BridgeModulator(frequency = 10e3, dead_time = 2e-6),
        "v" => Map((a, b, c) -> (a, b, c), (), (), (); out = (3,)),
        ["g$k" => Map((g, e) -> (g[2k - 1] * e, g[2k] * e), (6,), (); out = (2,))
         for k in 1:3]...]
    wires = [
        "p.motor_angle" => "w.in1", "w.out" => "mod.reference", "v.out" => "m.voltage",
        "m.torque" => "s.torque", "s.angle" => "m.angle", "s.speed" => "m.speed"]
    for k in 1:3
        append!(wires,
            ["mod.gates" => "g$k.in1", "g$k.out" => "p.leg$(k)_gates",
                "p.leg$(k)_voltage" => "v.in$k"])
    end
    inputs = Pair{String, Any}["p.battery_voltage" => t -> V, "p.load_torque" => t -> load,
        "s.load" => t -> load, "w.in2" => t -> t,
        ["g$k.in2" => t -> t < start ? 0.0 : 1.0 for k in 1:3]...]
    slip_rings === nothing ||
        append!(inputs, [
            "p.motor_rotor_voltage" => slip_rings, "m.rotor_voltage" => slip_rings])
    r = simulate(blocks, wires, stop; inputs, stops = [start], edges = true, reltol = 1e-9,
        abstol = 1e-11, maxstep = 2e-5)
    before = maximum(abs, r["p.motor_current"][:, r.t .< start])
    return (;
        error = worst_of(r,
            ("p.motor_current" => "m.current", "p.motor_torque" => "m.torque",
                "p.motor_speed" => "s.speed")),
        energy = r.energy["p"],
        before,
        most = maximum(abs, r["p.motor_current"]))
end
function turning_wave(p, size, lead)
    (angle, t) -> size .* unclarke(unpark(0.0, 1.0, p * angle + lead)...)
end
function standing_wave(size, frequency)
    (_, t) -> size .* unclarke(unpark(1.0, 0.0, 2pi * frequency * t)...)
end

function induction_at_inverter(connection; rotor = "cage", kw...)
    data = (; rotor, connection, turns_ratio = 1.5)
    rings = rotor == "wound" ? (t -> [8cos(40t), 8cos(40t - 2), 3.0]) : nothing
    return at_inverter(InductionMotor(; data..., inertia = 0.005, initial_speed = 30.0),
        InductionMachine(; data...); V = 540.0, wave = standing_wave(0.6, 50.0), load = 4.0,
        slip_rings = rings, kw...)
end
function magnets_at_inverter(connection; speed = 60.0, size = 0.5)
    data = (; connection, inductance_q = 0.5e-3, resistance = 0.1)
    return at_inverter(
        PermanentMagnetMotor(; data..., inertia = 0.004, initial_speed = speed,
            initial_angle = 0.4),
        PermanentMagnetMachine(; data...);
        V = 100.0,
        wave = turning_wave(4, size, 0.2), load = 5.0)
end
function brushless_at_inverter(connection)
    return at_inverter(BrushlessMotor(; connection, inertia = 0.002, initial_speed = 60.0),
        BrushlessMachine(; connection); V = 48.0, wave = turning_wave(4, 0.4, 0.1), load = 1.0)
end

# ---------------------------------------------------------------- DC motors

"""
A DC motor written as one matrix equation: L di/dt = v - R i - speed G i for all windings together,
with the torque i' G i.
"""
struct MatrixMotor <: SignalBlock
    L::Matrix{Float64}
    R::Matrix{Float64}
    G::Matrix{Float64}
    magnets::Vector{Float64}
    ports::Matrix{Float64}              # which loop sees which of the two voltages
    inertia::Float64
    friction::Float64
    initial_speed::Float64
end
function about(::Type{<:MatrixMotor})
    About("Test"; group = "Tests", help = "Test.", source = "None")
end
inports(::MatrixMotor) = [Port("v"), Port("field"), Port("load")]
outports(::MatrixMotor) = [Port("current"), Port("torque"), Port("speed")]
feedthrough(::MatrixMotor) = fill(false, 3)
initial_continuous(b::MatrixMotor) = [zeros(size(b.L, 1)); b.initial_speed]
function loop_torque(b, i)
    return i' * b.G * i + b.magnets' * i
end
function outputs!(y, b::MatrixMotor, x, z, u, t)
    i = x[1:(end - 1)]
    y[1][] = sum(b.ports[:, 1] .* i)
    y[2][], y[3][] = loop_torque(b, i), x[end]
    return nothing
end
function derivatives!(dx, b::MatrixMotor, x, z, u, t)
    i, w = x[1:(end - 1)], x[end]
    v = b.ports * [u[1][], u[2][]]
    dx[1:(end - 1)] = b.L \ (v - b.R * i - w * (b.G * i + b.magnets))
    dx[end] = (loop_torque(b, i) - b.friction * w - u[3][]) / b.inertia
    return nothing
end
"The same motor in loops: the armature with what is in series, then the field."
function in_loops(b::DCMotor)
    series, field = b.field in ("series", "compound"),
    b.field in ("separate", "shunt", "compound")
    La, Ra = b.armature_inductance + series * b.series_inductance,
    b.armature_resistance + series * b.series_resistance
    M = b.field == "compound" ?
        sign(b.series_constant) * b.coupling *
        sqrt(b.series_inductance * b.field_inductance) : 0.0
    n = field ? 2 : 1
    L, R, G = [La M; M b.field_inductance], [Ra 0; 0 b.field_resistance],
    [series*b.series_constant field*b.field_constant; 0 0]
    ports = [1.0 0; (b.field == "separate" ? [0 1.0] : [1.0 0])]
    return MatrixMotor(L[1:n, 1:n], R[1:n, 1:n], G[1:n, 1:n],
        [b.field == "magnets" ? b.magnet_constant : 0.0, 0.0][1:n], ports[1:n, :], b.inertia,
        b.viscous_friction, b.initial_speed)
end
const DC_MOTORS = [
    DCMotor(field = "magnets"), DCMotor(field = "separate"), DCMotor(field = "shunt", field_inductance = 4.0),
    DCMotor(field = "series"),
    DCMotor(field = "compound", coupling = 0.7, field_inductance = 4.0),
    DCMotor(field = "compound", series_constant = -0.01, coupling = 0.5, field_inductance = 4.0)]
"""
A DC motor at a source whose voltage changes in steps and then alternates, with a load that comes
later. Beside it the same motor in loops.
"""
function dc_against_loops(b)
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "motor", b)
    place!(c, "load", ShaftLoad())
    ground!(c, "supply.n", "motor.n")
    join!(c, "supply.p", "motor.p")
    join!(c, "load.shaft", "motor.shaft")
    inputs = Pair{String, Any}[]
    if b.field == "separate"
        place!(c, "field", VoltageSource())
        ground!(c, "field.n", "motor.field_n")
        join!(c, "field.p", "motor.field_p")
        push!(inputs, "p.field_voltage" => t -> 100.0)
    end
    voltage(t) = t < 0.2 ? 200.0 : t < 0.3 ? 120.0 : 200cos(2pi * 50 * (t - 0.3))
    load(t) = t < 0.1 ? 0.0 : 5.0
    append!(inputs,
        ["p.supply_voltage" => voltage, "m.v" => voltage, "m.field" => t -> 100.0,
            "p.load_torque" => load, "m.load" => load])
    r = simulate(
        [
            "p" =>
                CircuitBlock(c; outputs = ("motor.current", "motor.torque", "motor.speed")),
            "m" => in_loops(b)],
        [],
        0.4;
        inputs,
        stops = [0.1, 0.2, 0.3],
        reltol = 1e-10)
    return worst_of(r,
        ("p.motor_current" => "m.current", "p.motor_torque" => "m.torque",
            "p.motor_speed" => "m.speed")),
    r.energy["p"]
end
"A DC motor with magnets at a full bridge with a dead time. All valves are open at first."
function dc_at_bridge()
    b, start = DCMotor(inertia = 0.002, initial_speed = 50.0), 0.002
    c = Circuit()
    for (name, q) in ("battery" => VoltageSource(), "motor" => b,
        "bridge" => ElectricalBlocks.FullBridge(), "load" => ShaftLoad())
        place!(c, name, q)
    end
    ground!(c, "battery.n")
    join!(c, "battery.p", "bridge.p")
    join!(c, "battery.n", "bridge.n")
    join!(c, "bridge.a", "motor.p")
    join!(c, "bridge.b", "motor.n")
    join!(c, "motor.shaft", "load.shaft")
    r = simulate(
        [
            "p" => CircuitBlock(c; outputs = (
                "bridge.voltage", "motor.current", "motor.torque",
                "motor.speed")),
            "m" => in_loops(b), "g" =>
                Map((g, e) -> (g[1] * e, g[2] * e, g[3] * e, g[4] * e),
                    (4,), (); out = (4,)),
            "mod" =>
                ModuleModulator(phases = 1, modules = 1, frequency = 10e3, dead_time = 2e-6)],
        ["mod.gates" => "g.in1", "g.out" => "p.bridge_gates", "p.bridge_voltage" => "m.v"], 0.02;
        inputs = ["p.battery_voltage" => t -> 100.0, "mod.reference" => t -> [-0.4],
            "g.in2" => t -> t < start ? 0.0 : 1.0, "m.field" => t -> 0.0,
            "p.load_torque" => t -> 2.0, "m.load" => t -> 2.0],
        stops = [start], edges = true, maxstep = 2e-5)
    before = maximum(abs, r["p.motor_current"][r.t .< start])
    return worst_of(r,
        ("p.motor_current" => "m.current", "p.motor_torque" => "m.torque",
            "p.motor_speed" => "m.speed")), r.energy["p"], before
end

"A universal motor at 50 Hz whose heavy rotor keeps its speed, against phasors."
function universal()
    b = DCMotor(field = "series", inertia = 1e6, viscous_friction = 0.0, initial_speed = 300.0)
    c = Circuit()
    place!(c, "supply", VoltageSource())
    place!(c, "motor", b)
    place!(c, "end", OpenEnd())
    ground!(c, "supply.n", "motor.n")
    join!(c, "supply.p", "motor.p")
    join!(c, "motor.shaft", "end.a")
    r = simulate(
        ["p" => CircuitBlock(c; outputs = ("motor.current", "motor.torque"))], [], 0.1;
        maxstep = 2e-5, stops = [0.1 - 0.02], inputs = ["p.supply_voltage" =>
            t -> 325cos(100pi * t)])
    R = b.armature_resistance + b.series_resistance + b.series_constant * 300
    I = 325 / (R + 100pi * im * (b.armature_inductance + b.series_inductance))
    k = findfirst(>=(0.1 - 0.02), r.t):length(r.t)
    current = maximum(abs(r["p.motor_current"][n] - real(I * cis(100pi * r.t[n])))
    for n in k) / abs(I)
    torque = mean_of(r, "p.motor_torque", 0.02) / (b.series_constant * abs2(I) / 2) - 1
    return max(current, abs(torque))
end

# ---------------------------------------------------------------- one to six phases

"""
The windings of a magnet motor in phase quantities. The inductances come from orthogonal
directions: two for the turning field, and everything that is perpendicular to them.
"""
function phases(b::PermanentMagnetMotor)
    n, p = b.phases, b.pole_pairs
    at = b.stars == 2 ? [0, 120, 240, 30, 150, 270] :
         n == 2 ? [0, 90] : 360 / n * (0:(n - 1))
    turning = n == 1 ? ones(1, 1) : [cosd.(at) sind.(at)] / sqrt(n / 2)
    plane = turning * turning'
    L = b.inductance_d * plane + b.zero_inductance * (I - plane)
    model = LinearModel(w -> L, w -> [b.magnet_flux * cos(p * w - deg2rad(q)) for q in at])
    star(m) = [Matrix(1.0I, m - 1, m - 1); -ones(1, m - 1)]
    whole = Matrix(1.0I, n, n)
    loops = b.connection != "star" || n == 1 ? whole :
            b.stars == 2 ? blocks_of(star(3), star(3)) : star(n)
    taps = b.connection == "delta" ?
           whole - [Float64(k == mod1(j + 1, n)) for j in 1:n, k in 1:n] : whole
    return PhaseMachine(model, fill(b.resistance, n), loops, taps, 0)
end
function many_phases(b::PermanentMagnetMotor)
    n = b.phases
    c = Circuit()
    place!(c, "motor", b)
    place!(c, "load", ShaftLoad())
    join!(c, "motor.shaft", "load.shaft")
    ends = filter(q -> q != "shaft" && !startswith(q, "n"), ElectricalBlocks.terminals(b))
    for (k, q) in enumerate(ends)
        place!(c, "v$k", VoltageSource())
        join!(c, "v$k.p", "motor.$q")
        ground!(c, "v$k.n")
    end
    foreach(q -> ground!(c, "motor.$q"), filter(q -> startswith(q, "n"), ElectricalBlocks.terminals(b)))
    # voltages without a pattern, so that every plane has a part
    voltage(k) = t -> 20cos(300t - 2pi * k / n) + 5sin(700t + k^2) + 3k
    r = simulate(
        [
            "p" =>
                CircuitBlock(c; outputs = ("motor.current", "motor.torque", "motor.speed")),
            "m" => ManyPhases(phases(b), n), "s" =>
                Shaft(inertia = b.inertia, viscous_friction = b.viscous_friction)],
        ["m.torque" => "s.torque", "s.angle" => "m.angle", "s.speed" => "m.speed"], 0.03;
        inputs = [["p.v$(k)_voltage" => voltage(k) for k in 1:n];
                  "m.voltage" => t -> [voltage(k)(t) for k in 1:n];
                  "p.load_torque" => t -> 1.0;
                  "s.load" => t -> 1.0])
    return worst_of(r,
        ("p.motor_current" => "m.current", "p.motor_torque" => "m.torque",
            "p.motor_speed" => "s.speed")),
    r.energy["p"]
end
"A machine from phase.jl with any number of phases."
struct ManyPhases{M} <: SignalBlock
    machine::M
    phases::Int
end
function about(::Type{<:ManyPhases})
    About("Test"; group = "Tests", help = "Test.", source = "None")
end
inports(b::ManyPhases) = [Port("voltage"; size = (b.phases,)), Port("angle"), Port("speed")]
outports(b::ManyPhases) = [Port("current"; size = (b.phases,)), Port("torque")]
feedthrough(::ManyPhases) = [false, true, false]
initial_continuous(b::ManyPhases) = initial_continuous(b.machine)
function outputs!(y, b::ManyPhases, x, z, u, t)
    i = winding_currents(b.machine, x, u[2][])
    y[1] .= b.machine.taps' * i
    y[2][] = torque_of(b.machine.model, i, u[2][])
    return nothing
end
derivatives!(dx, b::ManyPhases, x, z, u, t) = derivatives!(dx, b.machine, x, z, u, t)

const MANY = ["one phase" => (; phases = 1),
    "two phases" => (; phases = 2, connection = "star with neutral"),
    "four phases" => (; phases = 4), "five phases" => (; phases = 5),
    "five phases in delta" => (; phases = 5, connection = "delta"), "six phases" =>
        (; phases = 6),
    "two stars" => (; phases = 6, stars = 2),
    "two stars with neutral" => (; phases = 6, stars = 2, connection = "star with neutral")]

const MOTORS = at_start(
    dc = () -> dc_against_loops.(DC_MOTORS), bridge = dc_at_bridge, universal = universal,
    cage = () -> induction_at_inverter("star"), delta = () -> induction_at_inverter("delta"),
    wound = () -> induction_at_inverter("star"; rotor = "wound"),
    star = () -> magnets_at_inverter("star"), triangle = () -> magnets_at_inverter("delta"; size = 0.3),
    fast = () -> magnets_at_inverter("star"; speed = 700.0, size = 0.9),
    steps = () -> brushless_at_inverter("star"), round_ = () -> brushless_at_inverter("delta"),
    many = () -> [many_phases(PermanentMagnetMotor(; q..., inductance_q = 0.5e-3, inertia = 0.002))
                  for (_, q) in MANY])
moved(name) = fetch(MOTORS[name])

@testset "DC motors" begin
    for (b, (worst, energy)) in zip(DC_MOTORS, moved(:dc))
        name = b.field * (b.series_constant < 0 ? ", fields against each other" : "")
        record("MD32", "DC motor, field: $name, against one matrix equation", worst, 1e-7)
        record("MD32", "  energy balance with the shaft", energy, 1e-9)
    end
    worst, energy, before = moved(:bridge)
    record("MD32", "DC motor at a bridge with a dead time, against the matrix equation", worst, 1e-6)
    record("MD32", "  energy balance with bridge and shaft", energy, 1e-7)
    @test before < 1e-6
    record("MD32", "universal motor at 50 Hz against phasors", moved(:universal), 1e-5)
end
@testset "motors at an inverter" begin
    for (id, name, what) in (("MD33", :cage, "induction motor, star"),
        ("MD33", :delta, "induction motor, delta"),
        ("MD33", :wound, "induction motor with slip rings"), (
        "MD34", :star, "permanent-magnet motor, star"),
        ("MD34", :triangle, "permanent-magnet motor, delta"),
        ("MD34", :fast, "permanent-magnet motor, faster than its supply"),
        ("MD35", :steps, "brushless motor, star"), (
        "MD35", :round_, "brushless motor, delta"))
        q = moved(name)
        record(id, "$what, against the machine with signals", q.error, 1e-6)
        record(id, "  energy balance with inverter and shaft", q.energy, 1e-7)
        # with all valves open only a machine that is too fast has a current
        @test (q.before > 1) == (name == :fast) && q.most > 5
    end
end
@testset "one to six phases" begin
    for ((name, _), (worst, energy)) in zip(MANY, moved(:many))
        record("MD36", "motor with $name, against phase quantities", worst, 1e-6)
        record("MD36", "  energy balance", energy, 1e-9)
    end
end
@testset "settings of the motors" begin
    @test_throws "machine with signals" PermanentMagnetMotor(inductance_q = 1e-3)
    @test_throws "two stars need 6 phases" PermanentMagnetMotor(stars = 2)
    @test_throws "in delta" PermanentMagnetMotor(phases = 6, stars = 2, connection = "delta")
    @test_throws "at least 3 phases" PermanentMagnetMotor(phases = 2, connection = "delta")
end
