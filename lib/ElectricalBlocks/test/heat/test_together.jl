# Electricity, motion and heat in one circuit: a motor lifts a load through a gear, and its winding
# warms a heat sink.

"An ideal DC machine: no resistance and no inertia, only the change between electricity and motion."
struct TestMachine <: TerminalBlock
    constant::Float64
end
function EB.about(::Type{TestMachine})
    EB.About("Machine"; group = "Test", help = "An ideal machine.", source = "None")
end
function EB.settings(::Type{TestMachine})
    [EB.Setting("constant", :number, 0.1; help = "Voltage per speed")]
end
EB.terminals(::TestMachine) = ["p", "n", "shaft"]
EB.kinds(::TestMachine) = [:electric, :electric, :rotation]
EB.parts(b::TestMachine) = [EB.Circuits.transformer("", 1, 2, 3, 0, b.constant)]
EB.publish!(TestMachine)

@testset "a motor lifts a load and warms its heat sink" begin
    V, R, L, k = 24.0, 0.6, 0.02, 0.08
    J, n, radius, m, d, F = 2e-4, 8.0, 0.04, 3.0, 2.0, 5.0
    Cw, Rw, Cs, Rs, n_, rated, Ta = 5.0, 0.8, 60.0, 2.0, 0.25, 40.0, 300.0
    hangs = 4.0                                       # what a counterweight leaves of the weight
    c = circuit(
        ["supply" => VoltageSource(),
            "winding" => HeatingResistor(R), "coil" => Inductor(L),
            "machine" => TestMachine(k), "rotor" => Inertia(J, 0.0), "gear" => Gear(n),
            "wheel" => RackDrive(radius), "meter" => MotionMeter(), "load" => Mass(m, 0.0),
            "guide" => LinearFriction(d, F, 1.0, 0.1), "weight" => ForceSource(),
            "copper" => HeatCapacity(Cw, Ta), "joint" => HeatResistance(resistance = Rw),
            "sink" =>
                HeatSink(heat_capacity = Cs, start_temperature = Ta, resistance = Rs,
                    rated_difference = rated, exponent = n_)],
        ["supply.p winding.p", "winding.n coil.a", "coil.b machine.p",
            "machine.shaft rotor.a gear.a", "gear.b wheel.shaft", "wheel.rod meter.a",
            "meter.b load.a guide.a weight.a", "winding.heat copper.a joint.a",
            "joint.b sink.a"], "supply.n machine.n guide.b")
    # The friction of the guide holds the load until the current is large enough.
    stop = 3.0
    r = run(c,
        ("coil.current", "rotor.speed", "meter.position", "copper.temperature",
            "sink.temperature", "guide.force"),
        stop;
        reltol = 1e-10,
        inputs = ["supply_voltage" => t -> V, "weight_force" => t -> -hangs,
            "sink_air_temperature" => t -> Ta])
    # The same by hand. As long as the load rests, the current grows alone.
    force = k * n / radius                            # of the motor at the load, per ampere
    needed = (F + hangs) / force
    rests = -L / R * log(1 - needed * R / V)
    record(
        "HM19", "motor with gear, load, friction and heat: moment at which the load leaves",
        abs(r.t[findfirst(>(1e-9), r["c.rotor_speed"]) - 1] - rests), 1e-8)
    mass, turns = m + J * (n / radius)^2, n / radius
    function slope(x)
        i, v, _, Tw, Ts = x
        moves = v > 0 || force * i > F + hangs
        q = (Ts - Ta) / Rs * (abs(Ts - Ta) / rated)^n_
        return [(V - R * i - k * turns * v) / L,
            moves ? (force * i - F - hangs - d * v) / mass : 0.0, v,
            (R * i^2 - (Tw - Ts) / Rw) / Cw, ((Tw - Ts) / Rw - q) / Cs]
    end
    function classical(x, from, to, steps)            # Runge and Kutta, order 4
        h = (to - from) / steps
        for _ in 1:steps
            k1 = slope(x)
            k2 = slope(x + h / 2 * k1)
            k3 = slope(x + h / 2 * k2)
            k4 = slope(x + h * k3)
            x += h / 6 * (k1 + 2k2 + 2k3 + k4)
        end
        return x
    end
    x = classical([0.0, 0, 0, Ta, Ta], 0.0, rests, 2000)
    x[1], x[2] = needed * (1 + 1e-15), 1e-300
    x = classical(x, rests, stop, 60_000)
    found = [last(r, "c.coil_current"), last(r, "c.rotor_speed") / turns,
        last(r, "c.meter_position"), last(r, "c.copper_temperature") - Ta,
        last(r, "c.sink_temperature") - Ta]
    x[4:5] .-= Ta
    for (name, a, b) in zip(
        ("current", "speed", "way", "rise of the winding", "rise of the sink"),
        found, x)
        record("HM19", "  $name at the end, against separate equations", abs(a / b - 1), 1e-7)
    end
    record("HM19", "  balance", r.energy["c"], 1e-9)
end
