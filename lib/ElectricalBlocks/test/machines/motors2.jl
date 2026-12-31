# The motor for one phase and its control, switched reluctance machines, and stepper motors.
using ElectricalBlocks: DueBlock

"A circuit from a list of blocks and a list of terminals that are joined."
function wired(blocks, joints, grounds)
    c = Circuit()
    foreach(((name, b),) -> place!(c, name, b), blocks)
    foreach(q -> join!(c, q...), joints)
    ground!(c, grounds...)
    return c
end

# ---------------------------------------------------------------- the induction motor for one phase

const ONE_PHASE = (inertia = 0.004, viscous_friction = 1e-3)
"""
Main and auxiliary winding and two windings of the rotor, with inductances that depend on the
position. A capacitor in series with the auxiliary winding is a state of its own.
"""
struct TwoWindings{M} <: SignalBlock
    machine::M
    capacitance::Float64                 # 0: the auxiliary winding has its own voltage
end
function about(::Type{<:TwoWindings})
    About("Test"; group = "Tests", help = "Test.", source = "None")
end
inports(::TwoWindings) = [Port("voltage"; size = (2,)), Port("angle"), Port("speed")]
outports(::TwoWindings) = [Port("current"; size = (2,)), Port("torque")]
feedthrough(::TwoWindings) = [false, true, false]
initial_continuous(::TwoWindings) = zeros(5)
function two_windings(b, capacitance = 0.0)
    p, k, Lm = b.pole_pairs, b.turns_ratio, b.magnetising_inductance
    Lr = Lm + b.rotor_leakage_inductance
    function inductances(angle)
        s, c = Lm * sin(p * angle), Lm * cos(p * angle)
        return [b.leakage_inductance+Lm 0 c -s
                0 b.auxiliary_leakage_inductance+k^2 * Lm -k*s -k*c
                c -k*s Lr 0
                -s -k*c 0 Lr]
    end
    model = LinearModel(inductances, w -> zeros(4))
    whole = Matrix(1.0I, 4, 4)
    return TwoWindings(
        PhaseMachine(model,
            [b.resistance, b.auxiliary_resistance,
                b.rotor_resistance, b.rotor_resistance],
            whole, whole, 0),
        capacitance)
end
function outputs!(y, b::TwoWindings, x, z, u, t)
    i = winding_currents(b.machine, x[1:4], u[2][])
    y[1] .= i[1:2]
    y[2][] = torque_of(b.machine.model, i, u[2][])
    return nothing
end
function derivatives!(dx, b::TwoWindings, x, z, u, t)
    i = winding_currents(b.machine, x[1:4], u[2][])
    dx[1:4] = [u[1][1], u[1][2] - x[5], 0, 0] - b.machine.resistances .* i
    dx[5] = b.capacitance > 0 ? i[2] / b.capacitance : 0.0
    return nothing
end
"""
The motor for one phase at the mains, beside its windings in phase quantities on a shaft of their
own. With a start capacitor the comparison ends when the switch opens.
"""
function one_phase_start(start, stop)
    b = SinglePhaseInductionMotor(; start, ONE_PHASE...)
    C = start == "run capacitor" ? b.run_capacitance :
        start == "start capacitor" ? b.start_capacitance : 0.0
    mains(t) = 325cos(100pi * t + 0.3)
    second(t) = start == "separate windings" ? 280sin(100pi * t) : mains(t)
    c = start == "separate windings" ?
        wired(
        ["one" => VoltageSource(), "two" => VoltageSource(),
            "motor" => b, "load" => ShaftLoad()],
        [
            ("one.p", "motor.main_p"), ("two.p", "motor.auxiliary_p"), (
                "motor.shaft", "load.shaft")],
        ("one.n", "two.n", "motor.main_n", "motor.auxiliary_n")) :
        wired(["one" => VoltageSource(), "motor" => b, "load" => ShaftLoad()],
        [("one.p", "motor.a"), ("motor.shaft", "load.shaft")], ("one.n", "motor.n"))
    names = ("motor.main_current", "motor.auxiliary_current",
        "motor.torque", "motor.speed", "motor.contact")
    inputs = Pair{String, Any}[
        "p.one_voltage" => mains, "p.load_torque" => t -> 0.3, "s.load" => t -> 0.3,
        "m.voltage" => t -> [mains(t), second(t)]]
    start == "separate windings" && push!(inputs, "p.two_voltage" => second)
    r = simulate(
        ["p" => CircuitBlock(c; outputs = names), "m" => two_windings(b, C),
            "s" => Shaft(; ONE_PHASE...)],
        ["m.torque" => "s.torque", "s.angle" => "m.angle", "s.speed" => "m.speed"], stop; inputs)
    k = findfirst(<(0.5), r["p.motor_contact"])
    ends = start == "start capacitor" && k !== nothing ? k - 1 : length(r.t)
    i = r["m.current"]
    part(a, b) = apart(a[1:ends], b[1:ends])
    worst = max(part(r["p.motor_main_current"], i[1, :]),
        part(r["p.motor_auxiliary_current"], i[2, :]),
        part(r["p.motor_torque"], r["m.torque"]), part(r["p.motor_speed"], r["s.speed"]))
    return (; worst, energy = r.energy["p"],
        opened = ends < length(r.t) ? r["p.motor_speed"][ends + 1] : 0.0,
        after = maximum(abs, r["p.motor_auxiliary_current"][r.t .> r.t[ends] + 0.02]; init = 0.0),
        speed = last(r, "p.motor_speed"), time = r.t[ends])
end
"The main winding alone at a constant speed, against the theory of two fields that turn against each other."
function two_fields(slip)
    b = SinglePhaseInductionMotor(
        inertia = 1e6, viscous_friction = 0.0, initial_speed = 50pi * (1 - slip),
        opening_speed = 50.0, closing_speed = 20.0)
    c = wired(["one" => VoltageSource(), "motor" => b, "end" => OpenEnd()],
        [("one.p", "motor.a"), ("motor.shaft", "end.a")], ("one.n", "motor.n"))
    r = simulate(
        ["p" => CircuitBlock(c; outputs = ("motor.current", "motor.torque"))], [], 1.0;
        inputs = ["p.one_voltage" => t -> 325cos(100pi * t)], maxstep = 5e-5, stops = [0.98])
    w = 100pi
    half(s) = 1 / (1 / (im * w * b.magnetising_inductance) +
               1 / (b.rotor_resistance / s + im * w * b.rotor_leakage_inductance)) / 2
    forward, backward = half(slip), half(2 - slip)
    I = 325 / (b.resistance + im * w * b.leakage_inductance + forward + backward)
    k = findfirst(>=(0.98), r.t):length(r.t)
    current = maximum(abs(r["p.motor_current"][n] - real(I * cis(w * r.t[n]))) for n in k) /
              abs(I)
    torque = abs2(I) / 2 * (real(forward) - real(backward)) * b.pole_pairs / w
    return max(current, abs(mean_of(r, "p.motor_torque", 0.02) / torque - 1))
end
"""
The motor with two full bridges and its field-oriented or direct torque control. Returns mean
torque and speed, and how far the torque goes from its mean.
"""
function one_phase_drive(kind; speed = 100.0, V = 400.0, load = 2.0, stop = 0.25)
    motor = SinglePhaseInductionMotor(; start = "separate windings", ONE_PHASE..., initial_speed = speed)
    names = ("motor.main_current", "motor.auxiliary_current",
        "motor.torque", "motor.speed", "motor.angle")
    joints = [("motor.shaft", "load.shaft")]
    if kind == "average"
        c = wired(
            ["m1" => VoltageSource(), "m2" => VoltageSource(),
                "motor" => motor, "load" => ShaftLoad()],
            [joints; ("m1.p", "motor.main_p"); ("m2.p", "motor.auxiliary_p")],
            ("m1.n", "m2.n", "motor.main_n", "motor.auxiliary_n"))
    else
        c = wired(
            ["dc" => VoltageSource(), "h1" => ElectricalBlocks.FullBridge(),
                "h2" => ElectricalBlocks.FullBridge(), "motor" => motor, "load" =>
                    ShaftLoad()],
            [joints; ("dc.p", "h1.p", "h2.p"); ("dc.n", "h1.n", "h2.n");
             ("h1.a", "motor.main_p");
             ("h1.b", "motor.main_n"); ("h2.a", "motor.auxiliary_p");
             ("h2.b", "motor.auxiliary_n")],
            ("dc.n",))
    end
    direct = kind == "table"
    control = direct ?
              SinglePhaseTorqueControl(sampling_frequency = 40e3, current_limit = 15.0) :
              SinglePhaseInductionControl(current_limit = 15.0, rated_flux = 0.6)
    blocks = Pair{String, Any}["p" => CircuitBlock(c; outputs = names), "c" => control,
        "i" => Map((a, b) -> (a, b), (), (); out = (2,)),
        "n" => SpeedController(proportional_gain = 0.2, integral_time = 0.05, torque_limit = 6.0)]
    wires = ["p.motor_main_current" => "i.in1", "p.motor_auxiliary_current" => "i.in2",
        "i.out" => "c.current", "p.motor_speed" => "c.speed", "p.motor_speed" => "n.speed",
        "n.torque_reference" => "c.torque_reference"]
    inputs = Pair{String, Any}["n.speed_reference" => t -> speed, "p.load_torque" => t -> load]
    direct || push!(inputs, "c.supply_voltage" => t -> V)
    if kind == "average"
        for k in 1:2
            push!(blocks, "v$k" => Map(m -> V * m[k], (2,)))
            append!(wires, ["c.reference" => "v$k.in1", "v$k.out" => "p.m$(k)_voltage"])
        end
    else
        push!(inputs, "p.dc_voltage" => t -> V)
        from = direct ? "c.gates" : "mod.gates"
        for k in 1:2
            push!(blocks, "g$k" =>
                Map(g -> (g[4k - 3], g[4k - 2], g[4k - 1], g[4k]), (8,); out = (4,)))
            append!(wires, [from => "g$k.in1", "g$k.out" => "p.h$(k)_gates"])
        end
        if !direct
            push!(blocks, "mod" =>
                ModuleModulator(phases = 2, modules = 1, frequency = 10e3))
            push!(wires, "c.reference" => "mod.reference")
        end
    end
    r = simulate(blocks, wires, stop; inputs, edges = true, reltol = 1e-7, abstol = 1e-9)
    k = findfirst(>=(stop - 0.04), r.t):length(r.t)
    torque = mean_of(r, "p.motor_torque", 0.04)
    return (; torque, speed = mean_of(r, "p.motor_speed", 0.04),
        asked = mean_of(r, "n.torque_reference", 0.04),
        ripple = maximum(abs.(r["p.motor_torque"][k] .- torque)),
        change = maximum(abs, diff(at_samples(r, "p.motor_torque", 40e3)[(end - 1000):end])))
end

# ---------------------------------------------------------------- switched reluctance

"The flux linkage of a phase, written once more: the formula, or the table with cubic pieces."
function flux_function(b)
    if b.flux_from == "formula"
        return (i, q) -> b.saturation_flux * (1 - exp(-i / b.saturation_flux *
                              (b.unaligned_inductance +
                               (b.aligned_inductance -
                                b.unaligned_inductance) * cos(q / 2)^2)))
    end
    # Four coefficients for each piece from one system of equations: values at both ends, equal slope
    # and bend where pieces meet, and level ends.
    x = b.table_angle
    n = length(x) - 1
    coefficients = map(1:length(b.table_current)) do j
        A, r, row = zeros(4n, 4n), zeros(4n), 0
        at_(k) = (4k - 3):4k
        for k in 1:n
            h = x[k + 1] - x[k]
            A[row += 1, at_(k)] = [1, 0, 0, 0]
            r[row] = b.table_flux[j, k]
            A[row += 1, at_(k)] = [1, h, h^2, h^3]
            r[row] = b.table_flux[j, k + 1]
            k == n && continue
            A[row += 1, at_(k)], A[row, at_(k + 1)] = [0, 1, 2h, 3h^2], [0, -1, 0, 0]
            A[row += 1, at_(k)], A[row, at_(k + 1)] = [0, 0, 2, 6h], [0, 0, -2, 0]
        end
        h = x[end] - x[end - 1]
        A[row += 1, at_(1)] = [0, 1, 0, 0]
        A[row += 1, at_(n)] = [0, 1, 2h, 3h^2]
        reshape(A \ r, 4, n)
    end
    return function (i, q)
        real(q) < 0 && (q = -q)
        k = clamp(searchsortedlast(x, real(q)), 1, n)
        d = q - x[k]
        rows = [0 * d;
                [c[1, k] + d * (c[2, k] + d * (c[3, k] + d * c[4, k]))
                 for c in coefficients]]
        steps = [0.0; b.table_current]
        m = clamp(searchsortedlast(steps, real(i)), 1, length(steps) - 1)
        return rows[m] +
               (i - steps[m]) * (rows[m + 1] - rows[m]) / (steps[m + 1] - steps[m])
    end
end
const POINTS = [
    -0.9061798459386640, -0.5384693101056831, 0, 0.5384693101056831, 0.9061798459386640]
const WEIGHTS = [0.2369268850561891, 0.4786286704993665, 128 / 225,
    0.4786286704993665, 0.2369268850561891]
"The integral of a smooth function from a to b in short pieces."
function integral(f, a, b; n = 40)
    h = (b - a) / n
    return sum(h / 2 * WEIGHTS[m] * f(a + h * (k - 1 / 2 + POINTS[m] / 2))
    for k in 1:n, m in 1:5)
end
"""
A switched reluctance machine with the currents as states: di/dt from the slopes of the flux
linkage over current and angle, and the torque from an integral over the current.
"""
struct CurrentForm{F} <: SignalBlock
    flux::F
    b::SwitchedReluctanceMachine
end
function about(::Type{<:CurrentForm})
    About("Test"; group = "Tests", help = "Test.", source = "None")
end
function inports(q::CurrentForm)
    [Port("voltage"; size = (q.b.phases,)), Port("angle"), Port("speed")]
end
outports(q::CurrentForm) = [Port("current"; size = (q.b.phases,)), Port("torque")]
feedthrough(::CurrentForm) = [false, true, false]
initial_continuous(q::CurrentForm) = zeros(q.b.phases)
function position(q::CurrentForm, u, k)
    rem2pi(q.b.rotor_poles * u[2][] - 2pi * (k - 1) / q.b.phases, RoundNearest)
end
over(f, x) = imag(f(x + 1e-30im)) / 1e-30
function outputs!(y, q::CurrentForm, x, z, u, t)
    y[1] .= x
    # a table has corners at its currents, so the integral goes from one to the next
    marks = q.b.flux_from == "table" ? [0.0; q.b.table_current] : [0.0]
    y[2][] = sum(1:(q.b.phases)) do k
        a, i = position(q, u, k), abs(x[k])
        ends = [marks[marks .< i]; i]
        q.b.rotor_poles * sum(
            integral(s -> over(p -> q.flux(s, p), a), ends[m], ends[m + 1]; n = 12)
            for m in 1:(length(ends) - 1);
            init = 0.0)
    end
    return nothing
end
function derivatives!(dx, q::CurrentForm, x, z, u, t)
    for k in eachindex(x)
        a, i, side = position(q, u, k), abs(x[k]), x[k] < 0 ? -1.0 : 1.0
        slope, turn = over(s -> q.flux(s, a), i), side * over(p -> q.flux(i, p), a)
        dx[k] = (u[1][k] - q.b.resistance * x[k] - turn * q.b.rotor_poles * u[3][]) / slope
    end
    return nothing
end
function reluctance_forms(; stop = 0.04, given...)
    b = SwitchedReluctanceMachine(; given...)
    n = b.phases
    # enough to saturate, but not so much that the inverse of the flux only shows rounding
    voltage(t) = [30sin(250t - 2pi * k / n) + 6 for k in 1:n]
    r = simulate(
        ["a" => b, "b" => CurrentForm(flux_function(b), b),
            "s" => Shaft(inertia = 0.002),
            "q" => Shaft(inertia = 0.002)],
        ["a.torque" => "s.torque", "s.angle" => "a.angle",
            "s.speed" => "a.speed", "b.torque" => "q.torque",
            "q.angle" => "b.angle", "q.speed" => "b.speed"], stop;
        inputs = ["a.voltage" => voltage, "b.voltage" => voltage,
            "s.load" => t -> -1.0, "q.load" => t -> -1.0],
        reltol = 1e-10, abstol = 1e-12)
    return worst_of(r, (
        "a.current" => "b.current", "a.torque" => "b.torque", "s.speed" => "q.speed")),
    r.energy["a"], maximum(abs, r["a.current"])
end

"""
Asymmetric half bridges by their voltages: +V with both valves, 0 with one, and with none -V until
the flux has ended.
"""
struct HalfBridges <: DueBlock
    phases::Int
end
function about(::Type{<:HalfBridges})
    About("Test"; group = "Tests", help = "Test.", source = "None")
end
function inports(b::HalfBridges)
    [Port("gates"; size = (2b.phases,)), Port("flux"; size = (b.phases,)), Port("supply")]
end
outports(b::HalfBridges) = [Port("voltage"; size = (b.phases,))]
feedthrough(::HalfBridges) = [true, false, true]
initial_continuous(::HalfBridges) = [0.0, 1.0]
"Phases in which a current can flow: from the first pulse to the end of the flux."
function flowing(b::HalfBridges, x, u)
    return sum(1:(b.phases)) do k
        on = u[1][2k - 1] > 0.5 && u[1][2k] > 0.5
        (on || PHYSICS.digit(x[1], k) && u[2][k] > 0) << (k - 1)
    end
end
function outputs!(y, b::HalfBridges, x, z, u, t)
    for k in 1:(b.phases)
        valves = (u[1][2k - 1] > 0.5) + (u[1][2k] > 0.5)
        y[1][k] = valves == 2 ? u[3][] :
                  PHYSICS.digit(x[1], k) ? (valves - 1) * u[3][] : 0.0
    end
    return nothing
end
function ElectricalBlocks.is_due(b::HalfBridges, x, z, u, t)
    flowing(b, x, u) != PHYSICS.tally(x[1])
end
ElectricalBlocks.handle!(x, b::HalfBridges, z, u, t) = (x[1] = flowing(b, x, u); nothing)

"A drive with a switched reluctance machine. `drive` is 1 or -1."
function reluctance_drive(
        kind; chopping = "one valve", drive = 1.0, speed = 60.0, stop = 0.08)
    b = SwitchedReluctanceMachine()
    I, V = 12.0, 300.0
    blocks = Pair{String, Any}["m" => b,
        "s" => Shaft(inertia = 1e6, viscous_friction = 0.0, initial_speed = speed),
        "com" => ReluctanceCommutation(), "h" => HalfBridges(3)]
    wires = ["s.angle" => "m.angle", "s.speed" => "m.speed",
        "s.angle" => "com.angle", "m.torque" => "s.torque",
        "h.voltage" => "m.voltage", "m.flux" => "h.flux"]
    inputs = Pair{String, Any}["s.load" => t -> 0.0, "com.drive" => t -> drive, "h.supply" => t -> V]
    if kind == "hysteresis"
        push!(blocks, "c" => ReluctanceHysteresisControl(; chopping, band = 0.4))
        push!(wires, "c.gates" => "h.gates")
    else
        append!(blocks,
            ["c" => ReluctanceCurrentController(; chopping, bandwidth = 3000.0),
                "pwm" => ReluctancePulses(; chopping)])
        append!(wires, [
            "c.duty" => "pwm.duty", "com.active" => "pwm.active", "pwm.gates" => "h.gates"])
        push!(inputs, "c.supply_voltage" => t -> V)
    end
    append!(wires, ["m.current" => "c.current", "com.active" => "c.active"])
    push!(inputs, "c.current_reference" => t -> I)
    r = simulate(blocks, wires, stop; inputs, edges = true,
        reltol = 1e-7, abstol = 1e-9, maxstep = 1e-4)
    turn = 2pi / 4 / speed                      # one electrical period
    active, i = r["com.active"], r["m.current"]
    # once a phase has reached the band, it does not leave it before it is turned off
    beyond = 0.0
    for k in 1:3
        reached = false
        for n in eachindex(r.t)
            active[k, n] > 0.5 || (reached = false; continue)
            reached |= i[k, n] >= I
            reached && (beyond = max(beyond, abs(i[k, n] - I) - 0.4))
        end
    end
    changes_ = changes(r, "com.active", 1)
    return (;
        torque = mean_of(r, "m.torque", 2turn), beyond, energy = r.energy["m"], changes_,
        least = minimum(i))
end
"The regulator of one phase at a coil, against 1 - exp(-bandwidth k T)."
function reluctance_step(chopping)
    c = ReluctanceCurrentController(; phases = 1, chopping)
    V = 200.0
    r = simulate(
        ["c" => c, "s" => Store(8e-3, 0.5), "i" => Map(i -> (i,), (); out = (1,)),
            "v" => Map(d -> V * (chopping == "both valves" ? 2d[1] - 1 : d[1]), (1,))],
        ["s.x" => "i.in1", "i.out" => "c.current", "c.duty" => "v.in1", "v.out" => "s.u"], 0.005;
        inputs = [
            "s.e" => t -> 0.0, "c.current_reference" => t -> 10.0, "c.active" => t -> [1.0],
            "c.supply_voltage" => t -> V])
    return apart(at_samples(r, "s.x", 10e3), [10 * (1 - exp(-0.1k)) for k in 0:49])
end
"The pulses of all phases against single modulators."
function reluctance_pulses()
    duty(k) = t -> 0.5 + 0.4sin(300t + k)
    active(t) = [1.0, t < 0.0021 ? 1.0 : 0.0, 1.0]
    r = simulate(
        ["a" => ReluctancePulses(chopping = "both valves"),
            ["p$k" => PulseWidthModulator() for k in 1:3]...], [], 0.004; stops = [0.0021], edges = true,
        inputs = ["a.duty" => t -> [duty(k)(t) for k in 1:3], "a.active" => active,
            ["p$k.duty" => duty(k) for k in 1:3]...])
    return maximum(abs(r["a.gates"][2k - 1, n] - r["p$k.gate"][n] * active(r.t[n])[k])
    for k in 1:3 for n in eachindex(r.t) if abs(r.t[n] - 0.0021) > 1e-12)
end

# ---------------------------------------------------------------- stepper motors

"A stepper motor at voltages without a pattern, against windings in phase quantities."
function stepper_forms(windings)
    b = StepperMotor(; windings, inertia = 2e-4)
    n = windings == "four" ? 4 : 2
    p, L = 50, b.inductance
    M = windings == "four" ?
        L * [1 b.coupling 0 0; b.coupling 1 0 0; 0 0 1 b.coupling; 0 0 b.coupling 1] :
        L * Matrix(1.0I, 2, 2)
    flux = b.torque_constant / p
    share(w) = windings == "four" ? [cos(p * w), cos(p * w), sin(p * w), sin(p * w)] :
               [cos(p * w), sin(p * w)]
    model = LinearModel(w -> M, w -> flux * share(w))
    whole = Matrix(1.0I, n, n)
    m = PhaseMachine(model, fill(b.resistance, n), whole, whole, 0)
    ends = windings == "four" ? ["a1", "a2", "b1", "b2"] : ["a1", "b1"]
    grounds = windings == "four" ? ["motor.a_tap", "motor.b_tap"] : ["motor.a2", "motor.b2"]
    c = wired(
        [["v$k" => VoltageSource() for k in 1:n]; "motor" => b; "load" => ShaftLoad()],
        [[("v$k.p", "motor.$q") for (k, q) in enumerate(ends)];
         ("motor.shaft", "load.shaft")],
        [["v$k.n" for k in 1:n]; grounds])
    voltage(k) = t -> 6cos(200t - k) + 3sin(530t + k^2)
    # the second half of a pair leads from the tap to its end, so it sees the opposite voltage
    side(k) = windings == "four" && iseven(k) ? -1 : 1
    r = simulate(
        [
            "p" => CircuitBlock(c; outputs = (
                "motor.winding_current", "motor.torque", "motor.speed")),
            "m" => ManyPhases(m, n), "s" =>
                Shaft(inertia = 2e-4, torques = 2, viscous_friction = b.viscous_friction),
            "d" => Map(q -> -b.detent_torque * sin(4p * q), ())],
        ["m.torque" => "s.torque1", "s.angle" => "d.in1",
            "d.out" => "s.torque2", "s.angle" => "m.angle",
            "s.speed" => "m.speed"], 0.05;
        inputs = [["p.v$(k)_voltage" => voltage(k) for k in 1:n];
                  "p.load_torque" => t -> 0.01;
                  "s.load" => t -> 0.01;
                  "m.voltage" => t -> [side(k) * voltage(k)(t) for k in 1:n]])
    return worst_of(r, (
        "p.motor_winding_current" => "m.current", "p.motor_speed" => "s.speed")),
    r.energy["p"]
end
"""
A stepper motor with its driver and its valves. It gets `pulses` forward and then a third of them
backward. Returns how far it stands from where it should, in full steps. With `twin`, the same motor
also runs at the block that has driver and valves in one, and both are compared.
"""
function stepping(stepping_, windings; pulses = 6, load = 0.0, per_step = 1, twin = false)
    motor = StepperMotor(;
        windings, detent_torque = 0.0, viscous_friction = 0.03, inertia = 1e-4,
        inductance = 0.01)
    driver = StepperDriver(; windings, stepping = stepping_, microsteps = 4, band = 0.15)
    V = 24.0
    if windings == "two"
        c = wired(
            ["dc" => VoltageSource(), "h1" => ElectricalBlocks.FullBridge(),
                "h2" => ElectricalBlocks.FullBridge(), "motor" => motor, "load" =>
                    ShaftLoad()],
            [("dc.p", "h1.p", "h2.p"), ("dc.n", "h1.n", "h2.n"),
                ("h1.a", "motor.a1"), ("h1.b", "motor.a2"),
                ("h2.a", "motor.b1"), ("h2.b", "motor.b2"), ("motor.shaft", "load.shaft")], ("dc.n",))
        n = 2
    else
        list = Pair{String, Any}["dc" => VoltageSource(), "motor" => motor, "load" => ShaftLoad()]
        # the diodes to the clamp take the energy of the leakage flux
        push!(list, "clamp" => VoltageSource())
        joints = Any[("dc.p", "motor.a_tap", "motor.b_tap"), ("motor.shaft", "load.shaft")]
        grounds = ["dc.n", "clamp.n"]
        rail = ["clamp.p"]
        for (k, q) in enumerate(("a1", "a2", "b1", "b2"))
            append!(list, ["t$k" => IdealSwitch(), "d$k" => IdealDiode(),
                "e$k" => IdealDiode()])
            push!(joints, ("motor.$q", "t$k.a", "d$k.cathode", "e$k.anode"))
            push!(rail, "e$k.cathode")
            append!(grounds, ["t$k.b", "d$k.anode"])
        end
        push!(joints, Tuple(rail))
        c = wired(list, joints, grounds)
        n = 4
    end
    back = pulses ÷ 3
    period_ = 6e-3
    step(t) = mod(t, period_) > period_ / 2 && t < (pulses + back) * period_ ? 1.0 : 0.0
    blocks = Pair{String, Any}[
        "p" => CircuitBlock(c; outputs = ("motor.winding_current", "motor.angle")),
        "c" => driver]
    wires = ["p.motor_winding_current" => "c.current"]
    for k in 1:n
        push!(blocks,
            "g$k" => (n == 2 ?
             Map(g -> (g[4k - 3], g[4k - 2], g[4k - 1], g[4k]), (8,); out = (4,)) :
             Map(g -> g[k], (4,))))
        append!(wires, ["c.gates" => "g$k.in1",
            "g$k.out" => (n == 2 ? "p.h$(k)_gates" : "p.t$(k)_gate")])
    end
    stop = (pulses + back) * period_ + 0.05
    inputs = Pair{String, Any}[
        "p.dc_voltage" => t -> V, "p.load_torque" => t -> load, "c.step" => step,
        "c.direction" => t -> t < pulses * period_ ? 1.0 : 0.0, "c.enable" => t -> 1.0]
    windings == "four" && push!(inputs, "p.clamp_voltage" => t -> 4V)
    if twin
        whole = StepperMotorDriver(;
            windings, stepping = stepping_, microsteps = 4, band = 0.15,
            clamp_voltage = 3V)
        taps = windings == "four" ? ("motor.a_tap", "motor.b_tap") : ()
        q = wired(
            ["dc" => VoltageSource(), "d" => whole,
                "motor" => motor, "load" => ShaftLoad()],
            [("dc.p", "d.p", taps...), ("dc.n", "d.n"), ("motor.shaft", "load.shaft"),
                [("d.$e", "motor.$e") for e in ("a1", "a2", "b1", "b2")]...], ("dc.n",))
        push!(blocks, "q" =>
            CircuitBlock(q; outputs = ("motor.winding_current", "motor.angle")))
        given = Dict(inputs)
        append!(inputs,
            ["q.dc_voltage" => given["p.dc_voltage"],
                "q.load_torque" => given["p.load_torque"],
                ["q.d_$e" => given["c.$e"] for e in ("step", "direction", "enable")]...])
    end
    r = simulate(blocks, wires, stop; inputs, reltol = 1e-6, abstol = 1e-8, maxstep = 1e-3,
        stops = [k * period_ / 2 for k in 1:(2 * (pulses + back))])
    first_ = stepping_ == "full" ? 0.5 : 0.0            # both windings on: half a step further
    wanted = (pulses - back) / per_step + first_
    I = stepping_ == "full" ? sqrt(2) : 1.0
    lag = asin(load / (0.3 * I)) / (pi / 2)
    return abs(mean_of(r, "p.motor_angle", 0.01) / (2pi / 200) - (wanted - lag)),
    last(r, "c.position"),
    twin ?
    worst_of(r, ("p.motor_winding_current" => "q.motor_winding_current",
        "p.motor_angle" => "q.motor_angle")) : 0.0, twin ? r.energy["q"] : 0.0
end

"""
A servo made of single blocks: decoder, a controller for position, speed and current, a DC motor at
a bridge on average, and a gear. The pulses ask for one angle and then for another one.
"""
function servo()
    motor = DCMotor(
        armature_resistance = 2.0, armature_inductance = 1e-3, magnet_constant = 0.01,
        inertia = 2e-6, viscous_friction = 1e-6)
    gear, V = 100, 6.0
    c = wired(["dc" => VoltageSource(), "motor" => motor, "load" => ShaftLoad()],
        [("dc.p", "motor.p"), ("motor.shaft", "load.shaft")], ("dc.n", "motor.n"))
    wide(t) = t < 0.3 ? 1.75e-3 : 1.2e-3
    r = simulate(
        ["p" => CircuitBlock(c; outputs = ("motor.current", "motor.speed", "motor.angle")),
            "d" => ServoPulseDecoder(), "k" =>
                Map((w, q) -> gear * clamp(50 * (w - q / gear), -6, 6), (), ()),
            "n" =>
                SpeedController(proportional_gain = 4e-4, integral_time = 0.05, torque_limit = 0.02),
            "i" => Map(T -> T / 0.01, ()),
            "c" =>
                DCCurrentController(resistance = 2.0, inductance = 1e-3, voltage_constant = 0.01)],
        ["d.angle_reference" => "k.in1", "p.motor_angle" => "k.in2",
            "k.out" => "n.speed_reference",
            "p.motor_speed" => "n.speed", "n.torque_reference" => "i.in1", "i.out" => "c.current_reference",
            "p.motor_current" => "c.current", "p.motor_speed" => "c.speed", "c.voltage" => "p.dc_voltage"],
        0.8; reltol = 1e-7, abstol = 1e-9,
        inputs = ["c.supply_voltage" => t -> V, "p.load_torque" => t -> 1e-3,
            "d.pulse" => t -> mod(t, 0.02) < wide(t) && t < 0.6 ? 1.0 : 0.0],
        stops = [[0.02n for n in 1:30]; [0.02n + wide(0.02n) for n in 0:29]])
    at_(t) = searchsortedlast(r.t, t)
    # the straight line from 1 ms at -45 degrees to 2 ms at 45 degrees
    wanted = [(1.75 - 1.5) * pi / 2, (1.2 - 1.5) * pi / 2]
    seen = [r["d.angle_reference"][at_(t)] for t in (0.29, 0.59)]
    stands = [r["p.motor_angle"][at_(t)] / gear for t in (0.29, 0.59)]
    lost = r.t[findfirst(k -> r.t[k] > 0.3 && r["d.valid"][k] < 0.5, eachindex(r.t))]
    return maximum(abs, seen - wanted), maximum(abs, stands - wanted),
    abs(lost - (0.58 + 1.2e-3 + 0.1))
end

const REST = at_start(servo = servo,
    separate = () -> one_phase_start("separate windings", 0.15), run_ = () -> one_phase_start(
        "run capacitor", 0.15),
    start_ = () -> one_phase_start("start capacitor", 0.4), fields = () -> max(
        two_fields(0.05), two_fields(0.3)),
    pulses = () -> one_phase_drive("pulses"), average = () -> one_phase_drive("average"),
    direct = () -> one_phase_drive("table"),
    formula = () -> reluctance_forms(), table = () -> reluctance_forms(flux_from = "table"),
    many = () -> reluctance_forms(phases = 5, rotor_poles = 8),
    band = () -> reluctance_drive("hysteresis"), both = () -> reluctance_drive(
        "hysteresis"; chopping = "both valves"),
    brake = () -> reluctance_drive("hysteresis"; drive = -1.0, chopping = "both valves"),
    regulated = () -> reluctance_drive("regulator"), step = () -> max(
        reluctance_step("one valve"), reluctance_step("both valves")),
    edges = reluctance_pulses, two = () -> stepper_forms("two"), four = () -> stepper_forms("four"),
    micro = () -> stepping("micro", "two"; per_step = 4, twin = true),
    loaded = () -> stepping("full", "two"; load = 0.1),
    taps_half = () -> stepping("half", "four"; per_step = 2, twin = true))
found(name) = fetch(REST[name])

@testset "induction motor for one phase" begin
    for (name, what) in ((:separate, "separate windings"),
        (:run_, "run capacitor"), (:start_, "start capacitor"))
        q = found(name)
        record("MD37", "motor for one phase, $what, against phase quantities", q.worst, 1e-6)
        record("MD37", "  energy balance", q.energy, 1e-8)
    end
    q = found(:start_)
    record("MD37", "speed at which the centrifugal switch opens", abs(q.opened / 115 - 1), 1e-9)
    record("MD37", "  current of the auxiliary winding after that", q.after, 1e-9)
    record("MD37", "main winding alone, against two fields that turn against each other", found(:fields), 1e-4)
    @test q.speed > 130
    @test_throws "lower speed" SinglePhaseInductionMotor(closing_speed = 200.0)
end
@testset "control of the motor for one phase" begin
    p, q, d = found(:pulses), found(:average), found(:direct)
    record(
        "MD38", "field-oriented: mean torque, pulses against average", abs(p.torque /
                                                                           q.torque - 1), 2e-3)
    record("MD38", "  mean speed", abs(p.speed / q.speed - 1), 1e-3)
    record("MD38", "  torque that is asked for, average", abs(q.asked / q.torque - 1), 1e-2)
    record("MD38", "  largest distance of the torque from its mean, average, in N*m", q.ripple, 0.05)
    # The torque stays between one band and one change below the reference and one change above it.
    record(
        "MD38", "direct: distance from the mean by the width of that range", d.ripple /
                                                                             (0.2 +
                                                                              2d.change), 1)
    record(
        "MD38", "  mean torque against the field-oriented one", abs(d.torque / q.torque -
                                                                    1), 1e-2)
end
@testset "switched reluctance" begin
    for (name, what) in ((:formula, "formula"), (:table, "table"), (:many, "five phases"))
        worst, energy, most = found(name)
        record("MD39", "reluctance machine, $what, against a form with currents as states", worst, 1e-6)
        record("MD39", "  energy balance", energy, 1e-8)
        @test most > 15                    # so far that it saturates
    end
    h, b, q, r = found(:band), found(:both), found(:brake), found(:regulated)
    speed = 60.0
    # phase 1 is fed from -2.8 to -0.8 in each period of pi/2
    wanted = sort!([((n * 2pi + a) / 4 / speed, on) for n in 0:10
                    for (a, on) in ((-2.8, true), (-0.8, false))
                    if 0 < (n * 2pi + a) / 4 / speed < 0.08])
    record("MD40", "commutation at exact angles, in seconds", edge_error(h.changes_, wanted), 1e-9)
    record("MD40", "current beyond its band, one valve and both", max(h.beyond, b.beyond), 1e-9)
    record("MD40", "regulator at a coil against 1 - exp(-bandwidth k T)", found(:step), 1e-9)
    record("MD40", "pulses of all phases against single modulators", found(:edges), 0)
    # the regulator follows more slowly where the inductance is large, so its torque is smaller
    @test 0.7 < r.torque / h.torque < 1
    record("MD40", "  energy balance", max(h.energy, b.energy, q.energy, r.energy), 1e-6)
    @test h.torque > 1 && q.torque < -1 && min(h.least, b.least, q.least, r.least) > -1e-6
    @test_throws "not smaller" SwitchedReluctanceMachine(unaligned_inductance = 0.1)
    @test_throws "4 currents" SwitchedReluctanceMachine(table_flux = [0.1 0.05; 0.2 0.1])
    @test_throws "does not rise" SwitchedReluctanceMachine(
        table_current = [1.0, 2.0], table_angle = [0.0, pi],
        table_flux = [0.2 0.1; 0.3 0.05])
    @test_throws "after it is turned on" ReluctanceCommutation(turn_on = -0.5, turn_off = -1.0)
end
@testset "stepper motors" begin
    for (name, what) in ((:two, "two windings"), (:four, "four halves"))
        worst, energy = found(name)
        record("MD41", "stepper motor with $what against phase quantities", worst, 1e-6)
        record("MD41", "  energy balance", energy, 1e-8)
    end
    for (name, what) in ((:micro, "micro steps"), (
        :loaded, "full steps under load"),
        (:taps_half, "four halves, half steps"))
        off, position_ = found(name)
        record("MD42", "$what forward and back: distance from the exact place, in steps", off, 3e-2)
        @test position_ == 4
    end
    # the sequences, written by hand
    sequences = ("full" => [(1, 1), (-1, 1), (-1, -1), (1, -1)],
        "one winding" => [(1, 0), (0, 1), (-1, 0), (0, -1)],
        "half" => [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)])
    wrong = sum(PHYSICS.pattern(StepperDriver(; stepping), n) !=
                Float64.(list[mod1(n + 1, length(list))])
    for (stepping, list) in sequences for n in -20:20)
    record("MD42", "wrong places in the sequences of full and half steps", wrong, 0)
    @test_throws "multiple of 4" StepperMotor(steps = 202)
end
@testset "servo" begin
    seen, stands, lost = found(:servo)
    record("MD43", "wanted angle of a servo from its pulses, in rad", seen, 1e-12)
    record("MD43", "  angle at which it stands under load, in rad", stands, 5e-3)
    record("MD43", "  moment at which missing pulses are noticed, in seconds", lost, 1e-12)
    @test_throws "shorter than the timeout" ServoPulseDecoder(timeout = 1e-3)
end
