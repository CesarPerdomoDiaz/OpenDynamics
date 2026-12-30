# A machine in a circuit: the voltage that its magnets induce behind a constant inductance, as
# docs/design/006-machines-in-circuits.md describes it, against the signal form of the same
# machine in src/machines. The two share no equation.

"The magnets of a machine with three windings: induced voltages, torque, currents of the terminals."
struct TestMagnets <: EB.SignalBlock
    flux::Float64
    pole_pairs::Int
    delta::Bool
end
EB.about(::Type{TestMagnets}) = inside("Magnets", "Turn between three windings.")
function EB.settings(::Type{TestMagnets})
    return [number("flux", 0.02), EB.Setting("pole_pairs", :whole, 4; help = "For a test"),
        EB.Setting("delta", :flag, false; help = "For a test")]
end
function EB.inports(::TestMagnets)
    return [EB.Port("angle"; unit = "rad"), EB.Port("speed"; unit = "rad/s"),
        EB.Port("winding_current"; size = (3,), unit = "A")]
end
function EB.outports(::TestMagnets)
    return [EB.Port("induced"; size = (3,), unit = "V"), EB.Port("torque"; unit = "N*m"),
        EB.Port("current"; size = (3,), unit = "A")]
end
function EB.outputs!(y, b::TestMagnets, x, z, u, t)
    (induced, torque, current), (angle, speed, i) = y, u
    torque[] = 0
    for k in 1:3
        # what the flux in winding k changes by for each radian of the shaft
        slope = -b.pole_pairs * b.flux * sin(b.pole_pairs * angle[] - (k - 1) * 2pi / 3)
        induced[k] = slope * speed[]
        torque[] += slope * i[k]
        current[k] = b.delta ? i[k] - i[mod1(k - 1, 3)] : i[k]
    end
    return nothing
end

struct TestMachine <: TerminalBlock
    resistance::Float64
    inductance::Float64
    zero_inductance::Float64
    flux::Float64
    pole_pairs::Int
    delta::Bool
end
EB.about(::Type{TestMachine}) = inside("Machine", "Magnets and three windings.")
function EB.settings(::Type{TestMachine})
    return [number("resistance", 0.1), number("inductance", 2e-4),
        number("zero_inductance", 1e-4), EB.settings(TestMagnets)...]
end
EB.terminals(::TestMachine) = ["a", "b", "c"]
function EB.parts(b::TestMachine)
    list = Circuits.Part[]
    for k in 1:3
        from, to = k, b.delta ? mod1(k + 1, 3) : 4       # node 4 is the inside of the star
        m = 2k + 2 + !b.delta                           # and m + 1: inside the winding
        # The inputs of the block are angle and speed, so the induced voltages are 3, 4 and 5.
        push!(list, Circuits.resistor("resistance$k", from, m, b.resistance),
            Circuits.inductor("winding$k", m, m + 1, own(b)),
            Circuits.source("induced$k", m + 1, to; input = 2 + k))
    end
    return list
end
"What a winding has for itself, and what it shares with each of the others."
own(b::TestMachine) = (2b.inductance + b.zero_inductance) / 3
shared(b::TestMachine) = (b.zero_inductance - b.inductance) / 3
function EB.couplings(b::TestMachine)
    [(3j - 1, 3k - 1) => shared(b) for (j, k) in ((1, 2), (1, 3), (2, 3))]
end
function EB.measures(::TestMachine)
    ["winding_current" => ([2, 5, 8], :i, "Currents of the windings")]
end
EB.behaviour(b::TestMachine) = TestMagnets(b.flux, b.pole_pairs, b.delta)

"Three signals as one."
struct Together <: EB.SignalBlock end
EB.inports(::Together) = [EB.Port("a"), EB.Port("b"), EB.Port("c")]
EB.outports(::Together) = [EB.Port("abc"; size = (3,))]
EB.outputs!(y, ::Together, x, z, u, t) = (y[1] .= (u[1][], u[2][], u[3][]); nothing)

"""
Gates of three half bridges for sinusoidal voltages, with a dead time, all off before `start`.
Returns a function of time for each leg and all moments at which one changes.
"""
function drive(depth, frequency, phase, start, stop; T = 1e-4, dead = 2e-6)
    edges = [Float64[] for _ in 1:3]           # upper on, upper off, lower on, lower off, and so on
    for n in 0:(round(Int, (stop - start) / T) - 1), k in 1:3

        t = start + n * T
        d = (1 + depth * cos(2pi * frequency * t + phase - (k - 1) * 2pi / 3)) / 2
        up, down = t + (1 - d) * T / 2, t + (1 + d) * T / 2
        append!(edges[k], (up + dead, down, down + dead, up + T - dead))
    end
    # The lower valve ends just before the upper one of the next period begins.
    for list in edges
        for i in 4:4:(length(list) - 4)
            list[i] = list[i + 1] - dead
        end
        list[end] = stop
    end
    function gates(k)
        list = edges[k]
        return t -> (i = searchsortedlast(list, t); [i % 4 == 1 && i > 0, i % 4 == 3])
    end
    return gates, reduce(vcat, edges)
end

"A machine at a battery and an inverter, and its signal form that gets the same voltages."
function machine_run(; delta, speed, depth, stop = 0.012, start = 0.002)
    R, L, L0, flux, p, supply = 0.1, 2e-4, 1e-4, 0.02, 4, 48.0
    c = Circuit()
    place!(c, "battery", VoltageSource(steady = true))
    place!(c, "machine", TestMachine(R, L, L0, flux, p, delta))
    ground!(c, "battery.n")
    for (k, a) in enumerate("abc")
        place!(c, "leg$k", EB.HalfBridge())
        join!(c, "leg$k.p", "battery.p")
        join!(c, "leg$k.n", "battery.n")
        join!(c, "leg$k.out", "machine.$a")
    end
    b = CircuitBlock(c;
        outputs = [["leg$k.voltage" for k in 1:3]; "machine.current"; "machine.torque"])
    gates, moments = drive(depth, speed * p / 2pi, pi / 2 + 0.3, start, stop)
    inputs = Pair{String, Any}["circuit.leg$(k)_gates" => gates(k) for k in 1:3]
    push!(inputs, "circuit.battery_voltage" => t -> supply, "shaft.load" => t -> 0.2)
    signal = EB.PermanentMagnetMachine(resistance = R, inductance_d = L, inductance_q = L,
        zero_inductance = L0, magnet_flux = flux, pole_pairs = p,
        connection = delta ? "delta" : "star")
    shaft = EB.Shaft(inertia = 2e-3, initial_speed = speed, initial_angle = 0.0)
    r = simulate(
        ["circuit" => b, "together" => Together(), "signal" => signal, "shaft" => shaft],
        [["circuit.leg$(k)_voltage" => "together.$a" for (k, a) in enumerate("abc")];
         "together.abc" => "signal.voltage"; "shaft.angle" => "signal.angle";
         "shaft.speed" => "signal.speed"; "shaft.angle" => "circuit.machine_angle";
         "shaft.speed" => "circuit.machine_speed";
         "circuit.machine_torque" => "shaft.torque"],
        stop; inputs, stops = moments, maxstep = 1e-5)
    i, j = r["circuit.machine_current"], r["signal.current"]
    apart(a, b) = maximum(abs, a - b) / maximum(abs, a)
    return (; r, current = maximum(abs, i - j) / (supply / R),
        i, before = maximum(abs, i[:, r.t .< start]),
        torque = apart(r["circuit.machine_torque"], r["signal.torque"]),
        energy = r.energy["circuit"])
end

@testset "a machine with magnets at an inverter" begin
    # Every valve is open at the start and for 2 µs at each change, and nothing needs a resistor
    # beside a winding for that.
    @test check(TestMagnets(0.02, 4, true))
    cases = [
        ("star, driven from 150 rad/s", (; delta = false, speed = 150.0, depth = 0.7)),
        ("star, from rest", (; delta = false, speed = 0.0, depth = 0.1)),
        ("delta, driven from 100 rad/s", (; delta = true, speed = 100.0, depth = 0.25)),
        ("delta, too fast: it charges the battery before",
            (; delta = true, speed = 700.0, depth = 0.9)),
        ("star, too fast", (; delta = false, speed = 600.0, depth = 0.9))]
    for ((name, _), q) in zip(cases, fetch.([Threads.@spawn machine_run(; how...)
                                             for (_, how) in cases]))
        println("      ", name, ": largest current ", round(maximum(abs, q.i); digits = 1),
            " A, before the first pulse ", round(q.before; digits = 1), " A, ", q.r.events,
            " events")
        @test (q.before > 1) == occursin("too fast", name)
        @test maximum(abs, q.i) > 5
        # A current that would end within the next nanosecond ends at once. The network allows
        # 2e-8 of full scale for that, and full scale is what the supply can drive through the
        # smallest resistor, here 480 A. The signal form keeps such a rest for some milliseconds.
        record("E29", "machine in a circuit, $name: currents, of full scale", q.current, 2e-8)
        record("E29", "  torque", q.torque, 1e-7)
        record("E29", "  energy balance", q.energy, 1e-7)
    end
end

@testset "different inductances in d and q need one more number" begin
    # The coils have the smaller inductance L_d in every direction. What is missing in q is a
    # voltage in proportion to the slope of i_q, which itself depends on that voltage: one linear
    # equation for one number. The slopes have to be those of coils that have the inductances of
    # this angle. This is what docs/design/006-machines-in-circuits.md proposes for later.
    Ld, Lq, L0, R = 2e-4, 5e-4, 1e-4, 0.1
    axis(angle) = [-sin(angle - (k - 1) * 2pi / 3) for k in 1:3]          # q, for the phases a, b, c
    function inverter(L)
        ps = [source("supply", 1, 0; input = 1)]
        for k in 1:3
            push!(ps, switch("upper$k", 1, 1 + k; gate = 2k - 1), diode("a$k", 1 + k, 1),
                switch("lower$k", 1 + k, 0; gate = 2k), diode("b$k", 0, 1 + k),
                resistor("R$k", 1 + k, 4 + k, R), inductor("L$k", 4 + k, 7 + k, L[k, k]),
                source("E$k", 7 + k, 11; input = 1 + k))
        end
        return Network(ps;
            coupled = [("L1", "L2") => L[1, 2], ("L1", "L3") => L[1, 3],
                ("L2", "L3") => L[2, 3]])
    end
    round_ = Ld * I + fill((L0 - Ld) / 3, 3, 3)
    c, worst, least = inverter(round_), 0.0, Inf
    rng = Xoshiro(1)
    for angle in 2pi * rand(rng, 6)
        q = axis(angle)
        exact = inverter(round_ + (Lq - Ld) * 2 / 3 * q * q')
        for _ in 1:20
            gates = reduce(vcat, rand(rng, ([true, false], [false, true], [false, false]), 3))
            x = 20randn(rng, 3)
            x .-= sum(x) / 3
            u, z = [48.0; 10randn(rng, 3)], initialmemory(c)
            all(!, gates) && (x .= 0)
            commutate!(x, z, c, u, gates)
            slope(c, u) = derivatives!(zeros(3), c, x, z, u)
            in_q(s) = 2 / 3 * q' * slope(c, u + s * [0; q])
            a, b = in_q(0.0), in_q(0.0) - in_q(1.0)
            least = min(least, 1 + (Lq - Ld) * b)
            s = (Lq - Ld) * a / (1 + (Lq - Ld) * b)
            d = slope(exact, u)
            worst = max(worst, maximum(abs, slope(c, u + s * [0; q]) - d) /
                               max(maximum(abs, d), 48 / Lq))
        end
    end
    record("E29", "slopes with different inductances, from one linear equation", worst, 1e-10)
    @test least > 1 - 1e-9                 # so it can always be solved
end
