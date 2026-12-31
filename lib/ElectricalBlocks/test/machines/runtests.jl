# Machines against the same physics in another form (phase.jl), against textbook formulas for the
# steady state, and against exact solutions.
using ElectricalBlocks, Test
import ElectricalBlocks: inports, outports, feedthrough, initial_continuous, outputs!,
                         derivatives!, about, settings
using ElectricalBlocks: SignalBlock, Port, About, Refusal, clarke, unclarke, unpark

include("../record.jl")
include("../host.jl")
include("phase.jl")
const PHYSICS = ElectricalBlocks.Machines

"Voltages as a function of time and of the angle of the shaft."
struct Supply{F} <: SignalBlock
    voltage::F
    terminals::Int
end
Supply(f) = Supply(f, 3)
about(::Type{<:Supply}) = About("Test"; group = "Tests", help = "Test.", source = "None")
inports(::Supply) = [Port("angle")]
outports(b::Supply) = [Port("voltage"; size = (b.terminals,))]
outputs!(y, b::Supply, x, z, u, t) = (y[1] .= b.voltage(t, u[1][]); nothing)

"Three legs of an inverter that switch at once: +V/2 or -V/2."
struct Legs <: SignalBlock
    voltage::Float64
end
about(::Type{<:Legs}) = About("Test"; group = "Tests", help = "Test.", source = "None")
inports(::Legs) = [Port("a"), Port("b"), Port("c")]
outports(::Legs) = [Port("voltage"; size = (3,))]
function outputs!(y, b::Legs, x, z, u, t)
    y[1] .= b.voltage .* (u[1][] - 0.5, u[2][] - 0.5, u[3][] - 0.5)
    return nothing
end

"One of three signals."
struct Pick <: SignalBlock
    number::Int
end
about(::Type{<:Pick}) = About("Test"; group = "Tests", help = "Test.", source = "None")
inports(::Pick) = [Port("in"; size = (3,))]
outports(::Pick) = [Port("out")]
outputs!(y, b::Pick, x, z, u, t) = (y[1][] = u[1][b.number]; nothing)

"Resistors at the slip rings: the voltage that currents out of the rotor make there."
struct Resistors <: SignalBlock
    resistance::Float64
end
about(::Type{<:Resistors}) = About("Test"; group = "Tests", help = "Test.", source = "None")
inports(::Resistors) = [Port("current"; size = (3,))]
outports(::Resistors) = [Port("voltage"; size = (3,))]
outputs!(y, b::Resistors, x, z, u, t) = (y[1] .= -b.resistance .* u[1]; nothing)

"Calls `f(case)()` for every case, side by side if Julia has several threads."
at_once(f, cases) = fetch.([Threads.@spawn f(c)() for c in cases])
"Starts every task, and the results are fetched later by name."
at_start(; tasks...) = (; (name => Threads.@spawn(f()) for (name, f) in tasks)...)
apart(a, b) = maximum(abs, a - b) / max(maximum(abs, a), maximum(abs, b))
const TIMES_OF_CHANGE = [0.1, 0.15, 0.2]
"""
A machine of the package and the same one in phase quantities, or another one, each on a shaft
of its own. Load comes at 0.1 s, the supply changes at 0.15 s and becomes unbalanced at 0.2 s.
Returns the largest difference in a current, the torque or the speed, relative to its largest
value, and the error of the energy balance.
"""
function side_by_side(b; voltage, load, inertia, second = nothing, stop = 0.25,
        reltol = 1e-9, other = phases(b), terminals = 3)
    blocks, wires, inputs = Pair{String, Any}[], Pair{String, String}[], Pair{String, Any}[]
    for (n, machine) in (("1", b), ("2", other))
        append!(blocks, [
            "m$n" => machine, "s$n" => Shaft(; inertia), "v$n" =>
                Supply(voltage, terminals)])
        append!(wires,
            ["s$n.angle" => "m$n.angle", "s$n.speed" => "m$n.speed",
                "s$n.angle" => "v$n.angle",
                "v$n.voltage" => "m$n.voltage", "m$n.torque" => "s$n.torque"])
        push!(inputs, "s$n.load" => t -> t < 0.1 ? 0.0 : load)
        second === nothing || push!(inputs, "m$n.$(first(second))" => last(second))
    end
    r = simulate(blocks, wires, stop; inputs, stops = TIMES_OF_CHANGE, reltol)
    worst = max(
        apart(r["m1.current"], r["m2.current"]), apart(r["m1.torque"], r["m2.torque"]),
        apart(r["s1.speed"], r["s2.speed"]))
    for p in ("rotor_current", "field_current")
        haskey(r.signals, "m1.$p") && (worst = max(worst, apart(r["m1.$p"], r["m2.$p"])))
    end
    return worst, max(r.energy["m1"], r.energy["s1"])
end

"Balanced voltages; from 0.2 s on phase b has 70 percent. All have 9 V in common, which a star must ignore."
function mains(amplitude; frequency = t -> 50.0, common = 9.0, weak_from = 0.2)
    function (t, _)
        w = 2pi * frequency(t) * t
        return (amplitude * cos(w) + common,
            (t < weak_from ? 1.0 : 0.7) * amplitude * cos(w - 2pi / 3) + common,
            amplitude * cos(w + 2pi / 3) + common)
    end
end
"Voltages that turn with the rotor, other ones from 0.15 s on."
function turning(p, before, after; common = 2.0)
    function (t, angle)
        a, b, c = unclarke(unpark((t < 0.15 ? before : after)..., p * angle)..., common)
        return (a, t < 0.2 ? b : 0.7b, c)
    end
end
const ALL = ("star", "star with neutral", "delta")
const CURVE = (
    saturation_current = [3.0, 5.0, 8.0, 15.0], saturation_flux = [0.6, 0.85, 1.0, 1.1])

@testset "shaft" begin
    # two machines and a load on a shaft with friction that grows with the speed
    b = Shaft(inertia = 0.2, viscous_friction = 0.05, torques = 2, initial_speed = 30.0,
        initial_angle = 1.0)
    r = simulate(["s" => b], [], 6.0;
        inputs = ["s.torque1" => t -> 4.0, "s.torque2" => t -> 1.0, "s.load" => t -> 2.0])
    decay, final = 0.2 / 0.05, 3.0 / 0.05
    speed = @. final + (30 - final) * exp(-r.t / decay)
    angle = @. 1 + final * r.t + (30 - final) * decay * (1 - exp(-r.t / decay))
    record("MD01", "shaft with two machines against the exact solution",
        max(apart(r["s.speed"], speed), apart(r["s.angle"], angle)), 1e-8)
    record("MD01", "  its energy balance", r.energy["s"], 1e-9)
    # Dry friction of 2 N*m stops the shaft after J w / D. Then the load rises until the shaft
    # breaks loose at 2 N*m and turns backwards.
    J, D, w0, from, rise = 0.1, 2.0, 40.0, 3.0, 0.8
    b = Shaft(inertia = J, viscous_friction = 0.0, dry_friction = D, initial_speed = w0)
    r = simulate(["s" => b], [], 7.0; stops = [from],
        inputs = ["s.torque" => t -> 0.0, "s.load" => t -> rise * max(0.0, t - from)])
    halt, loose = J * w0 / D, from + D / rise
    speed(t) = t < halt ? w0 - D / J * t : t < loose ? 0.0 : -rise * (t - loose)^2 / 2J
    way = w0 * halt / 2
    angle(t) = t < halt ? w0 * t - D / J * t^2 / 2 :
               way - (t < loose ? 0.0 : rise * (t - loose)^3 / 6J)
    record("MD01", "shaft that dry friction stops and holds, exact solution",
        max(apart(r["s.speed"], speed.(r.t)), apart(r["s.angle"], angle.(r.t))), 1e-8)
    record("MD01", "  its energy balance", r.energy["s"], 1e-9)
    @test r.events == 2
end

function phase_cases()
    cases = Any[]
    compare(what, b; given...) = push!(cases, what => () -> side_by_side(b; given...))
    frequency(t) = t < 0.15 ? 50.0 : 40.0
    # A saturation curve and an induced voltage with corners cost a solver accuracy. These two
    # machines get a finer tolerance.
    for connection in ALL
        volts = connection == "delta" ? 190.0 : 325.0
        compare("induction machine with a cage", InductionMachine(; connection);
            voltage = mains(volts; frequency), load = 15.0, inertia = 0.02)
        compare("induction machine with a saturated cage",
            InductionMachine(; connection, CURVE...); reltol = 1e-10,
            voltage = mains(volts; frequency), load = 15.0, inertia = 0.02)
        compare("induction machine with a wound rotor",
            InductionMachine(; connection, rotor = "wound", turns_ratio = 2.5);
            voltage = mains(volts; frequency), load = 15.0, inertia = 0.02,
            second = "rotor_voltage" => t -> [10cos(30t) + 3, 8cos(30t - 2), 3.0])
        compare("permanent-magnet machine, no saliency",
            PermanentMagnetMachine(; connection, inductance_q = 0.5e-3);
            voltage = turning(4, (0.0, 40.0), (-20.0, 50.0)), load = 20.0, inertia = 0.05)
        compare(
            "permanent-magnet machine with saliency", PermanentMagnetMachine(; connection);
            voltage = turning(4, (0.0, 40.0), (-20.0, 50.0)), load = 20.0, inertia = 0.05)
        compare(
            "synchronous reluctance machine", SynchronousReluctanceMachine(; connection);
            voltage = turning(2, (10.0, 60.0), (-30.0, 90.0)), load = 5.0, inertia = 0.02)
        compare("machine with magnets and field winding",
            HybridExcitationMachine(; connection);
            voltage = turning(4, (0.0, 40.0), (-20.0, 50.0)), load = 20.0, inertia = 0.05,
            second = "field_voltage" => t -> t < 0.15 ? 20.0 : -15.0)
        compare("brushless DC machine", BrushlessMachine(; connection); reltol = 1e-10,
            voltage = turning(4, (0.0, 12.0), (-3.0, 16.0)), load = 1.0, inertia = 0.003)
    end
    return cases, at_once(last, cases)
end

@testset "torque is the change of the coenergy" begin
    worst = 0.0
    machines = (InductionMachine(), InductionMachine(; CURVE...), PermanentMagnetMachine(),
        SynchronousReluctanceMachine(), HybridExcitationMachine(), BrushlessMachine())
    for b in machines, k in 1:20
        # currents without a pattern, in the phases
        angle, i = 0.37k, [20sin(1.3k), 17cos(2.1k), -11sin(0.7k + 1)]
        p, model = b.pole_pairs, phases(b).model
        alpha, beta, zero = clarke(i...)
        if b isa InductionMachine
            rotor = [9cos(3.3k), -14sin(k), 0.0]
            rotor[3] = -rotor[1] - rotor[2]
            l = flux_of(model, [i; rotor], angle)
            flux = (clarke(l[1:3]...)...,
                unpark(clarke(l[4:6]...)[1:2]..., p * angle)...)
            stator, turned, _ = PHYSICS.currents(b, flux)
            found = PHYSICS.airgap_torque(b, flux, turned)
            wanted = torque_of(model, [i; rotor], angle)
            back = unclarke(ElectricalBlocks.park(turned..., p * angle)...)
            worst = max(worst, apart([unclarke(stator...)...; back...], [i; rotor]))
        elseif b isa BrushlessMachine
            found = PHYSICS.airgap_torque(
                b, PHYSICS.voltage_per_speed(b, angle), (alpha, beta, zero))
            wanted = torque_of(model, i, angle)
        else
            field = b isa HybridExcitationMachine ? [6sin(1.7k)] : Float64[]
            l = flux_of(model, [i; field], angle)
            a, c, z = clarke(l[1:3]...)
            flux = (ElectricalBlocks.park(a, c, p * angle)..., z, l[4:end]...)
            found = PHYSICS.airgap_torque(b, flux, PHYSICS.currents(b, flux))
            wanted = torque_of(model, [i; field], angle)
        end
        # the size of the torque that these currents could make
        size = 1.5p * sum(abs, i) *
               maximum(abs,
                   flux_of(model,
                       [i;
                        zeros(b isa InductionMachine ? 3 :
                              b isa HybridExcitationMachine ? 1 : 0)],
                       angle))
        worst = max(worst, abs(found - wanted) / size)
    end
    record("MD03", "torque of 6 machines against the change of the coenergy", worst, 1e-12)
end

"A machine at a given speed, long enough to forget its start."
function held(b, voltage, speed, stop; extra = [], more = [])
    blocks = Pair{String, Any}["m" => b, "v" => Supply(voltage), extra...]
    inputs = Pair{String, Any}[]
    for (name, q) in blocks, p in inports(q)

        p.name == "angle" && push!(inputs, "$name.angle" => t -> speed * t)
        p.name == "speed" && push!(inputs, "$name.speed" => t -> speed)
    end
    return simulate(blocks, ["v.voltage" => "m.voltage", more...], stop; inputs)
end
vector(i) = complex(clarke(i...)[1:2]...)

"One point of the induction machine and what its equivalent circuit says: errors of the machine, of the slip and of the powers."
function against_circuit(slip, wound)
    # little magnetising inductance and much resistance, so that the start is soon forgotten
    V, w, stop, external, n = 325.0, 100pi, 1.5, 1.5, 2.0
    b = InductionMachine(;
        rotor = wound ? "wound" : "cage", turns_ratio = n, resistance = 2.0,
        rotor_resistance = 1.5, magnetising_inductance = 0.05)
    Rr = b.rotor_resistance + (wound ? n^2 * external : 0.0)
    speed = (1 - slip) * w / b.pole_pairs
    r = held(b, mains(V; weak_from = Inf), speed, stop;
        extra = [(wound ? ["r" => Resistors(external)] : [])...,
            "p" => MachineMeasurement(pole_pairs = 2),
            "s" => SlipMeasurement(rotor_resistance = Rr, pole_pairs = 2)],
        more = [
            (wound ? ["m.rotor_current" => "r.current", "r.voltage" => "m.rotor_voltage"] :
             [])...,
            "v.voltage" => "p.voltage", "m.current" => "p.current", "m.torque" => "p.torque",
            "m.torque" => "s.torque", "m.rotor_flux" => "s.rotor_flux"])
    Zs = b.resistance + im * w * b.leakage_inductance
    Zr = Rr / slip + im * w * b.rotor_leakage_inductance
    Zm = im * w * b.magnetising_inductance
    I = V / (Zs + Zm * Zr / (Zm + Zr))
    Ir = I * Zm / (Zm + Zr)
    torque = 1.5b.pole_pairs / w * abs2(Ir) * Rr / slip
    S = 1.5V * conj(I)
    return (
        max(abs(vector(last(r, "m.current")) - I * cis(w * stop)) / abs(I),
            abs(last(r, "m.torque") / torque - 1)),
        max(abs(last(r, "s.slip") - slip), abs(last(r, "s.field_speed") / w - 1),
            abs(last(r, "s.flux") / abs(Ir * Rr / slip / w) - 1)),
        max(abs(last(r, "p.electrical_power") - real(S)) / abs(S),
            abs(last(r, "p.reactive_power") - imag(S)) / abs(S),
            abs(last(r, "p.mechanical_power") - torque * speed) / abs(S),
            abs(last(r, "p.current_amplitude") / abs(I) - 1)))
end
function circuit_points()
    points = [(slip, wound) for slip in (1.0, 0.3, 0.05, 0.01, -0.03)
              for wound in (false, true)]
    return at_once(q -> () -> against_circuit(q...), points)
end

"Error of the current at no load, for a point of the saturation curve."
function no_load(current, flux)
    # In step with the field the rotor carries no current, so the stator current is the
    # magnetising current, and the curve gives the voltage that belongs to it.
    # The large resistance makes the machine forget its start soon.
    w, b = 100pi, InductionMachine(; resistance = 4.0, CURVE...)
    V = abs(b.resistance * current + im * w * (b.leakage_inductance * current + flux))
    r = held(b, mains(V; weak_from = Inf), w / 2, 1.2)
    return abs(abs(vector(last(r, "m.current"))) / current - 1)
end
function no_load_points()
    points = ((2.0, 0.4), (5.0, 0.85), (6.5, 0.925), (15.0, 1.1), (22.0, 1.2))
    return at_once(q -> () -> no_load(q...), points)
end

function phasor_diagram()
    # The two-reaction diagram, read from the terminals: V - (R + jXq) I lies on the q axis, and
    # there it is as long as the voltage of the magnets plus (Xd - Xq) Id.
    worst, speed, stop = 0.0, 120.0, 0.6
    cases = (
        (PermanentMagnetMachine(), b -> b.magnet_flux, 50.0),
        (PermanentMagnetMachine(inductance_q = 0.5e-3), b -> b.magnet_flux, 45.0),
        (SynchronousReluctanceMachine(resistance = 3.0), b -> 0.0, 300.0),
        (HybridExcitationMachine(field_resistance = 20.0),
            b -> b.magnet_flux + b.mutual_inductance * 40.0 / b.field_resistance, 50.0))
    for (b, excitation, V) in cases, load_angle in (-0.4, 0.3, 0.8)

        p = b.pole_pairs
        w = p * speed
        source(t, angle) = unclarke(unpark(0.0, V, p * angle + load_angle)..., 3.0)
        field = b isa HybridExcitationMachine
        r = simulate(["m" => b, "v" => Supply(source)], ["v.voltage" => "m.voltage"], stop;
            inputs = ["m.angle" => t -> speed * t, "m.speed" => t -> speed,
                "v.angle" => t -> speed * t, (field ? ["m.field_voltage" => t -> 40.0] :
                                              [])...])
        turn = cis(-w * stop)                          # from here on, d is the real axis
        U = im * V * cis(load_angle)
        I = vector(last(r, "m.current")) * turn
        E = U - (b.resistance + im * w * b.inductance_q) * I
        wanted = im * (w * excitation(b) + w * (b.inductance_d - b.inductance_q) * real(I))
        given_ = 1.5real(U * conj(I)) - 1.5b.resistance * abs2(I)
        worst = max(worst, abs(E - wanted) / V,
            abs(last(r, "m.torque") * speed - given_) / (1.5V * abs(I)))
    end
    return worst
end

@testset "brushless DC machine in six steps" begin
    # With the same current in two phases while both voltages are flat, the torque is constant.
    b, I, worst = BrushlessMachine(), 12.0, 0.0
    for angle in range(-pi / 6 + 1e-9, pi / 6 - 1e-9; length = 101)
        # phase c passes zero in the middle of these 60 degrees
        k = PHYSICS.voltage_per_speed(b, (angle - 2pi / 3) / b.pole_pairs)
        torque = PHYSICS.airgap_torque(b, k, clarke(I, -I, 0.0))
        worst = max(worst, abs(abs(torque) / (2b.voltage_constant * I) - 1))
    end
    record("MD07", "torque over one step against 2 k I", worst, 1e-12)
    # Fourier series of a trapezoid whose ramps last 30 degrees
    N = 6000
    first_ = 2 / N *
             sum(PHYSICS.trapezoid(2pi * n / N, 2 / 3) * sin(2pi * n / N) for n in 1:N)
    ramp = pi / 6
    record(
        "MD07", "  first harmonic of its voltage", abs(first_ -
                                                       4sin(ramp) / (pi * ramp)), 1e-6)
end

function pulses()
    # Three modulators, an inverter, machine, shaft and measurement, all in one run. The duty
    # cycles follow the angle of the shaft. Beside it the same drive in phase quantities.
    V, b, blocks, wires = 100.0, PermanentMagnetMachine(), Pair{String, Any}[],
    Pair{String, String}[]
    duty(t, angle) = 0.5 .+ unclarke(unpark(-10.0, 35.0, 4angle)...) ./ V
    for (n, machine) in (("1", b), ("2", phases(b)))
        append!(blocks,
            ["m$n" => machine, "s$n" => Shaft(inertia = 0.01), "legs$n" => Legs(V),
                "d$n" => Supply(duty)])
        append!(wires,
            ["s$n.angle" => "m$n.angle", "s$n.speed" => "m$n.speed",
                "s$n.angle" => "d$n.angle",
                "legs$n.voltage" => "m$n.voltage", "m$n.torque" => "s$n.torque"])
        for (k, leg) in enumerate(("a", "b", "c"))
            append!(blocks,
                [
                    "pick$n$leg" => Pick(k), "pwm$n$leg" =>
                        PulseWidthModulator(frequency = 10e3)])
            append!(wires,
                ["d$n.voltage" => "pick$n$leg.in", "pick$n$leg.out" => "pwm$n$leg.duty",
                    "pwm$n$leg.gate" => "legs$n.$leg"])
        end
    end
    push!(blocks, "p" => MachineMeasurement(pole_pairs = 4))
    append!(wires,
        ["legs1.voltage" => "p.voltage", "m1.current" => "p.current",
            "m1.torque" => "p.torque", "s1.angle" => "p.angle", "s1.speed" => "p.speed"])
    r = simulate(blocks, wires, 0.02; edges = true,
        inputs = ["s1.load" => t -> 3.0, "s2.load" => t -> 3.0])
    return r
end

# The long runs do not depend on each other. They start together, as far as there are threads.
const PHASES = Threads.@spawn phase_cases()
const PULSES = Threads.@spawn pulses()
const CIRCUIT = Threads.@spawn circuit_points()
const NO_LOAD = Threads.@spawn no_load_points()
const PHASORS = Threads.@spawn phasor_diagram()

@testset "every machine in phase quantities" begin
    cases, results = fetch(PHASES)
    for what in unique(first.(cases))
        worst = maximum(first(r) for (c, r) in zip(cases, results) if first(c) == what)
        energy = maximum(last(r) for (c, r) in zip(cases, results) if first(c) == what)
        record("MD02", what * ", against phases", worst, 1e-6)
        record("MD02", "  its energy balance", energy, 1e-9)
    end
end

@testset "induction machine against its equivalent circuit" begin
    results = fetch(CIRCUIT)
    for (k, what) in enumerate((
        "current and torque at 10 points against the equivalent circuit",
        "  slip, speed of the field and rotor flux, measured",
        "  active, reactive and mechanical power, measured"))
        record("MD04", what, maximum(r[k] for r in results), 1e-7)
    end
end

@testset "saturation at no load" begin
    record("MD05", "magnetising current at 5 points of the curve", maximum(fetch(NO_LOAD)), 1e-7)
end

@testset "synchronous machines against the phasor diagram" begin
    record("MD06", "voltage, current and torque at 12 points", fetch(PHASORS), 1e-7)
end

@testset "a drive fed with pulses" begin
    r = fetch(PULSES)
    record("MD08", "machine fed with 200 periods of pulses, against phases",
        max(apart(r["m1.current"], r["m2.current"]), apart(r["m1.torque"], r["m2.torque"]),
            apart(r["s1.speed"], r["s2.speed"])), 1e-6)
    record("MD08", "  energy balance of machine and shaft", max(r.energy["m1"], r.energy["s1"]), 1e-9)
    i = r["p.current_dq0"]
    formula = @. 1.5 * (0.1 * i[2, :] + (0.5e-3 - 1e-3) * i[1, :] * i[2, :]) * 4
    record("MD08", "  torque from the measured currents d and q", apart(formula, r["m1.torque"]), 1e-12)
    @test last(r, "s1.speed") > 20
end

include("control.jl")
include("control2.jl")
include("sensors.jl")
include("motors.jl")
include("motors2.jl")
include("magnetics.jl")
include("drivers.jl")
include("currenttables.jl")

# after all others, because it counts the memory that is allocated
@testset "all settings" begin
    for connection in ALL
        for b in (InductionMachine(; connection), InductionMachine(; connection, rotor = "wound"),
            InductionMachine(; connection, CURVE...), PermanentMagnetMachine(; connection),
            SynchronousReluctanceMachine(; connection), HybridExcitationMachine(;
            connection),
            BrushlessMachine(; connection), BrushlessMachine(; connection, flat_part = 0.0))
            @test check(b)
        end
    end
    for b in (CurrentController(calculation_delay = true), CurrentController(flux_input = true),
        CurrentController(priority = "d", resistance = 0.0),
        SynchronousControl(calculation_delay = true, feedforward = false, priority = "q"),
        SynchronousControl(magnet_flux = 0.0), CurrentReference(magnet_flux = 0.0),
        InductionControl(calculation_delay = true, flux_choice = "least current"),
        VoltageLimiter(priority = "d"), SixStepCommutation(chopping = "both", advance = 0.2),
        FieldCurrentController(calculation_delay = true, field_bridge = "one direction"),
        FieldCurrentController(magnet_flux = 0.0, feedforward = false, priority = "d"),
        FieldCurrentReference(lowest_field_current = -20.0),
        FieldCurrentReference(magnet_flux = 0.0, lowest_field_current = 1.0),
        FieldWindingControl(calculation_delay = true, magnet_flux = 0.0),
        BrushlessCurrentController(calculation_delay = true, chopping = "both"),
        DCCurrentController(bridge = "one direction", calculation_delay = true),
        DirectTorqueControl(calculation_delay = true),
        DirectTorqueVectorControl(calculation_delay = true),
        IncrementalEncoder(lines = 1), InductivePositionSensor(filter_time = 1e-4),
        ResolverConverter(signals = "demodulated"), HallSensors(misplacement = [
        0.1, 0.0, 0.2]))
        @test check(b)
    end
    for b in (DCMotor(field = "separate"), DCMotor(field = "compound", coupling = 0.5),
        InductionMotor(rotor = "wound", connection = "star with neutral"),
        PermanentMagnetMotor(phases = 1), PermanentMagnetMotor(phases = 6, stars = 2),
        BrushlessMotor(connection = "delta"), StepperMotor(windings = "four"),
        SinglePhaseInductionMotor(start = "both capacitors"),
        SinglePhaseInductionMotor(start = "separate windings"),
        SwitchedReluctanceMachine(flux_from = "table"), ReluctanceCurrentController(calculation_delay = true),
        ReluctancePulses(chopping = "both valves"), StepperDriver(windings = "four", stepping = "micro"),
        SinglePhaseInductionControl(calculation_delay = true),
        SinglePhaseTorqueControl(calculation_delay = true))
        @test check(b)
    end
    losses = (iron_resistance = 300.0, hysteresis_share = 0.4, temperature_input = true)
    smooth = (; CURVE..., saturation_shape = "smooth")
    for b in (PermanentMagnetMachine(; losses...), HybridExcitationMachine(; losses...),
        SynchronousReluctanceMachine(; losses...), InductionMachine(; losses...),
        InductionMachine(; losses..., smooth..., rotor = "wound"),
        PermanentMagnetTableMachine(; losses...),
        PermanentMagnetTableMachine(connection = "delta"), ripple_machine(true),
        ripple_machine(false; torque = torque_table(ripple_machine(false))),
        SynchronousMachine(; losses...), SynchronousMachine(; CURVE..., losses...),
        SynchronousMachine(stars = 2, dampers = false, connection = "delta"),
        SynchronousMachine(; stars = 2, mutual_leakage_inductance = 1e-3,
        initial_field_current = 3.0, CURVE...))
        @test check(b)
    end
    for b in (SwitchedReluctanceMotor(phases = 4, rotor_poles = 6, flux_from = "table"),
        SwitchedReluctanceMotor(resistance = 0.0),
        ReluctanceBridge(phases = 4, valve = "IGBT", forward_voltage = 1.0),
        StepperMotorDriver(windings = "four"), StepperMotorDriver(stepping = "micro", valve = "IGBT"))
        @test check(b)
    end
    for b in (SynchronousTableMachine(; losses..., initial_field_current = 0.0),
        SynchronousTableMachine(connection = "delta"), field_table_machine(false),
        InductionTableMachine(; losses...), InductionTableMachine(rotor = "wound", connection = "delta"))
        @test check(b)
    end
    @test check(Shaft(torques = 3, dry_friction = 0.5)) &&
          check(Shaft(dry_friction = 5.0, initial_speed = -3.0))
    @test_throws "2 currents, but 1 flux" InductionMachine(
        saturation_current = [1.0, 2.0], saturation_flux = [1.0])
    @test_throws "have to rise" InductionMachine(
        saturation_current = [1.0, 2.0], saturation_flux = [1.0, 0.9])
    @test_throws "too large" HybridExcitationMachine(mutual_inductance = 9e-3)
    @test_throws "one of star, star with neutral, delta" PermanentMagnetMachine(connection = "Y")
end
