# The stepper driver with its valves, and the switched reluctance motor at its bridge.

"""
Asymmetric half bridges by their voltages, for a machine with an iron resistance beside its turns. It
gives the voltage that a machine without this resistance needs for the same flux, and the current
of the terminals. With both valves a phase gets +V, with one of them 0, with none -V. Once the
current of the terminals has ended nothing conducts, and the current of the turns closes through the iron.
"""
struct IronBridges <: SignalBlock
    phases::Int
    resistance::Float64
    iron::Float64
end
function about(::Type{<:IronBridges})
    About("Test"; group = "Tests", help = "Test.", source = "None")
end
function inports(b::IronBridges)
    [Port("gates"; size = (2b.phases,)), Port("turns"; size = (b.phases,)), Port("supply")]
end
function outports(b::IronBridges)
    [Port("voltage"; size = (b.phases,)), Port("current"; size = (b.phases,))]
end
function outputs!(y, b::IronBridges, x, z, u, t)
    for k in 1:(b.phases)
        valves, i = (u[1][2k - 1] > 0.5) + (u[1][2k] > 0.5), u[2][k]
        # V = R (i + e/iron) + e for the voltage e of the turns, but never less than the iron alone gives
        e = max(((valves - 1) * u[3][] - b.resistance * i) / (1 + b.resistance / b.iron), -b.iron *
                                                                                          i)
        y[1][k] = e + b.resistance * i
        y[2][k] = i + e / b.iron
    end
    return nothing
end

"A drive with bridge, motor and load, switched valve by valve, and the same with signals only."
function reluctance_at_bridge(;
        chopping, phases = 3, rotor_poles = 4, V = 150.0, stop = 0.018)
    motor = SwitchedReluctanceMotor(;
        phases, rotor_poles, inertia = 0.02, viscous_friction = 0.01,
        initial_speed = 50.0, initial_angle = 0.3, iron_resistance = 400.0)
    machine = SwitchedReluctanceMachine(; phases, rotor_poles)
    c = wired(
        ["dc" => VoltageSource(), "h" => ReluctanceBridge(; phases), "m" => motor,
            "load" => ShaftLoad()],
        [("dc.p", "h.p"), ("dc.n", "h.n"), ("m.shaft", "load.shaft"),
            [("h.$q", "m.$q") for q in PHYSICS.phase_ends(phases)]...], ("dc.n",))
    outputs = Tuple("m.$q" for q in ("winding_current", "torque", "speed", "angle", "flux"))
    blocks = ["p" => CircuitBlock(c; outputs),
        "com" => ReluctanceCommutation(; phases, rotor_poles),
        "c" => ReluctanceHysteresisControl(; phases, chopping, band = 0.5),
        "b" => machine, "i" =>
            IronBridges(phases, machine.resistance, motor.iron_resistance),
        "s" =>
            Shaft(inertia = 0.02, viscous_friction = 0.01, initial_speed = 50.0, initial_angle = 0.3)]
    wires = ["p.m_angle" => "com.angle", "com.active" => "c.active",
        "p.m_winding_current" => "c.current",
        "c.gates" => "p.h_gates", "c.gates" => "i.gates", "b.current" => "i.turns",
        "i.voltage" => "b.voltage", "b.torque" => "s.torque", "s.angle" => "b.angle",
        "s.speed" => "b.speed"]
    r = simulate(
        blocks, wires, stop; edges = true, reltol = 1e-7, abstol = 1e-9, maxstep = 1e-4,
        inputs = [
            "p.dc_voltage" => t -> V, "p.load_torque" => t -> -3.0, "s.load" => t -> -3.0,
            "i.supply" => t -> V, "com.drive" => t -> 1.0, "c.current_reference" =>
                t -> 12.0])
    return (;
        error = worst_of(r,
            ("p.m_winding_current" => "i.current", "p.m_torque" => "b.torque",
                "p.m_speed" => "s.speed", "p.m_flux" => "b.flux")),
        energy = r.energy["p"], most = maximum(r["b.current"]), least = minimum(r["p.m_winding_current"]))
end
"""
How much an iron resistance of 200 Ω changes the flux, with one long pulse for each phase: while more
than 3 A flows, and at any time.
"""
function iron_effect()
    b, V, speed = SwitchedReluctanceMachine(), 80.0, 100.0
    r = simulate(
        ["com" => ReluctanceCommutation(),
            "g" => Map(a -> (a[1], a[1], a[2], a[2], a[3], a[3]), (3,); out = (6,)),
            "a" => b, "h" => HalfBridges(3), "c" => b, "i" =>
                IronBridges(3, b.resistance, 200.0)],
        ["com.active" => "g.in1", "g.out" => "h.gates",
            "g.out" => "i.gates", "a.flux" => "h.flux",
            "h.voltage" => "a.voltage", "c.current" => "i.turns", "i.voltage" => "c.voltage"], 0.016;
        edges = true, reltol = 1e-7, abstol = 1e-9, maxstep = 1e-4,
        inputs = ["com.drive" => t -> 1.0, "h.supply" => t -> V, "i.supply" => t -> V,
            [q => t -> speed * t for q in ("com.angle", "a.angle", "c.angle")]...,
            ["$q.speed" => t -> speed for q in "ac"]...])
    away, top = abs.(r["a.flux"] - r["c.flux"]), maximum(r["a.flux"])
    @test 10 < maximum(r["a.current"]) < 40
    return maximum(away[r["a.current"] .> 3]) / top, maximum(away) / top
end

const DRIVERS = at_start(one = () -> reluctance_at_bridge(chopping = "one valve"),
    both = () -> reluctance_at_bridge(chopping = "both valves", phases = 4, rotor_poles = 6),
    iron = iron_effect)

@testset "drivers with their valves" begin
    for (name, what) in ((:micro, "two windings, micro steps"), (
        :taps_half, "four halves, half steps"))
        _, _, twin, energy = found(name)
        record("MD51", "stepper motor driver, $what, against single bridges", twin, 1e-5)
        record("MD51", "  energy balance", energy, 1e-6)
    end
    for (name, what) in ((:one, "3 phases, one valve"), (:both, "4 phases, both valves"))
        r = fetch(DRIVERS[name])
        record("MD52", "reluctance motor at its bridge, $what, against signals", r.error, 1e-6)
        record("MD52", "  energy balance", r.energy, 1e-8)
        @test r.most > 11 && r.least > -1e-6
    end
    # The iron takes R/iron of the voltage, here 0.5/200. Below V/iron, here 0.4 A, the flux does
    # not end with the current, but fades away within a fraction of a millisecond.
    fed, always = fetch(DRIVERS.iron)
    record("MD52", "flux with 200 Ω for the iron against none, while fed", fed, 5e-3)
    record("MD52", "  and at the end of each current", always, 1e-1)
    @test_throws "not smaller" SwitchedReluctanceMotor(unaligned_inductance = 0.1)
    @test_throws "no forward voltage" ReluctanceBridge(forward_voltage = 1.0)
    @test_throws "no forward voltage" StepperMotorDriver(forward_voltage = 1.0)
end
