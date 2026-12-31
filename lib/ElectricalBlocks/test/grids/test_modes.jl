# Modes of machines on a network, against systems whose modes are known by hand and against the time
# in which a small change goes on. And networks of many buses.

@testset "modes known by hand" begin
    # Two classical machines and a line. With the reactance X between both voltages the power
    # moves with K = E1 E2 cos δ / X. The angle between them swings with 2π f K (1/2H1 + 1/2H2), and
    # if D/H is the same for both it dies away with D/4H. Each takes part as 1/H.
    H, D, reactance = (3.0, 5.0), (1.5, 2.5), 0.2 + 0.4 + 0.3
    f = Grids.load_flow(; buses = 2, lines = [1 2 0 0.4 0 1 0], generators = [1 0 1.02;
                                                                              2 -0.7 1.0])
    machines = [ClassicalMachine(;
                    Grids.terminal(f, k)..., transient_reactance = (0.2, 0.3)[k],
                    inertia = H[k], damping = D[k], mechanical_input = "torque")
                for k in 1:2]
    net = GridNetwork(f, machines)
    blocks = ["n" => net, "a" => machines[1], "b" => machines[2]]
    wires = [
        "a.rotor" => "n.machine_1", "n.stator_1" => "a.stator", "b.rotor" => "n.machine_2",
        "n.stator_2" => "b.stator"]
    inputs = [q for (name, m) in blocks[2:3]
              for q in ("$name.field_voltage" => 1.0,
        "$name.mechanical" => Grids.operating_point(m).start_power)]
    found = Grids.swings(Grids.modes(blocks, wires; inputs))
    K = machines[1].voltage * machines[2].voltage *
        cos(machines[1].start[1] - machines[2].start[1]) /
        reactance
    pull, brake = 100pi * K * (1 / 2H[1] + 1 / 2H[2]), D[1] / 4H[1]
    @test length(found) == 1
    record("GR64", "two machines: eigenvalue against the formula",
        abs(found[1].value - complex(-brake, sqrt(pull - brake^2))), 1e-7)
    record("GR64", "  damping", abs(found[1].damping - brake / sqrt(pull)), 1e-8)
    parts_ = Dict(Grids.shares_of_blocks(found[1]))
    exact = (1 / H[1]) / (1 / H[1] + 1 / H[2])
    record("GR64", "  part of the lighter machine", abs(parts_["a"] - exact), 1e-7)
    record("GR64", "  at rest", Grids.linear_model(blocks, wires; inputs).rest, 1e-12)

    # one machine with a field winding on a stiff grid, with the matrix of its small swings
    m = TransientMachine(;
        leaning(0.7, 1.0)..., windings = "field", mechanical_input = "torque",
        damping = 1.0)
    a, b, δ, e = 0.3 + BEHIND, 1.5 + BEHIND, m.start[1], m.start[3]
    k1 = e * cos(δ) / a - (1.5 - 0.3) / (a * b) * cos(2δ)
    k2, k3, k4 = sin(δ) / a, a / (1.6 + BEHIND), (1.6 - 0.3) * sin(δ) / a
    A = [0 2pi*50 0; -k1/8 -1.0/8 -k2/8; -k4/6 0 -1/(6k3)]
    p = Grids.operating_point(m)
    net = GridNetwork(; lines = [1.0 2 0 BEHIND 0 1 0], stiff = [2.0 1 0],
        machines = [1.0 1 Grids.impedance(m)...])
    found = Grids.modes(
        ["m" => m, "n" => net], ["m.rotor" => "n.machine_1", "n.stator_1" => "m.stator"];
        inputs = [
            "m.field_voltage" => p.start_field_voltage, "m.mechanical" => p.start_power])
    exact = filter(v -> imag(v) >= 0, eigvals(A))
    record("GR64", "one machine with its field against its linear equations",
        maximum(v -> minimum(abs(v - q.value) for q in found), exact), 1e-6)
    @test_throws "nothing is connected to m.mechanical" Grids.modes(["m" => m, "n" => net],
        ["m.rotor" => "n.machine_1", "n.stator_1" => "m.stator"]; inputs = ["m.field_voltage" =>
            1.0])
end

@testset "modes of nine buses" begin
    # Three machines, one with an exciter. A little more torque from the start: the speeds have
    # to go on as the linear model says.
    f = flow_of(NINE)
    machines = [
        SalientPoleMachine(; Grids.terminal(f, 1)..., inertia = 9.0, mechanical_input = "torque"),
        RoundRotorMachine(; Grids.terminal(f, 2)..., mechanical_input = "torque"),
        TransientMachine(; Grids.terminal(f, 3)..., mechanical_input = "torque")]
    points = Grids.operating_point.(machines)
    exciter = Grids.at_rest(
        StaticExciter, points[2]; time = 0.05, lower = -20.0, upper = 20.0, gain = 50.0)
    blocks = Any["n" => GridNetwork(f, machines; constant_power = 0.2), "x" => GridMachineMeter(), "e" => exciter]
    append!(blocks, ["m$k" => machines[k] for k in 1:3])
    wires = [["m2.rotor" => "x.rotor", "n.stator_2" => "x.stator",
                 "x.terminal_voltage" => "e.terminal_voltage",
                 "x.field_current" => "e.field_current", "e.field_voltage" => "m2.field_voltage"];
             [w for k in 1:3
              for w in ("m$k.rotor" => "n.machine_$k", "n.stator_$k" => "m$k.stator")]]
    inputs = [["e.reference" => 0.0, "e.stabiliser" => 0.0,
                  "m1.field_voltage" => points[1].start_field_voltage,
                  "m3.field_voltage" => points[3].start_field_voltage];
              ["m$k.mechanical" => points[k].start_power for k in 1:3]]
    model = Grids.linear_model(blocks, wires; inputs)
    small = 1e-6
    push_ = [s == "m2.speed" ? small / 8.0 : 0.0 for s in model.states]          # over 2 H
    r = simulate(blocks, wires, 2.0; reltol = 1e-11, abstol = 1e-13,
        inputs = [k => (_ -> v + (k == "m2.mechanical") * small) for (k, v) in inputs])
    n, speeds = length(push_), [findfirst(==("m$k.speed"), model.states) for k in 1:3]
    whole = [model.A push_; zeros(1, n + 1)]
    worst = size_ = 0.0
    found = [r["m$k.speed"] for k in 1:3]
    for j in 1:15:length(r.t)
        x = (exp(whole * r.t[j]) * [zeros(n); 1.0])[speeds]
        worst = max(worst, maximum(abs(found[k][j] - x[k]) for k in 1:3))
        size_ = max(size_, maximum(abs, x))
    end
    record(
        "GR65", "nine buses: speeds after a small change, against the linear model", worst /
                                                                                     size_, 1e-4)
    list = Grids.swings(Grids.modes(blocks, wires; inputs))
    @test length(list) == 2 && all(m -> 0.5 < m.frequency < 4 && m.damping > 0, list)
    @test all(m -> sum(last, m.shares) ≈ 1, list)
    foreach(m -> println("      ", m), list)
end

"""
A grid of any size: buses on a square lattice, with some lines left out, a generator at every fifth
bus and a load at all others. All numbers follow from the place of a bus.
"""
function lattice(n)
    side = ceil(Int, sqrt(n))
    odd(k, m) = (k * 7919) % m
    lines = [[k k+1 0.01 0.06 + 0.001odd(k, 40) 0.02 1 0]
             for k in 1:(n - 1) if k % side != 0]
    append!(lines,
        [k k+side 0.01 0.08 + 0.001odd(k, 30) 0.02 1 0]
        for k in 1:(n - side) if odd(k, 5) != 0 || k % side == 1)
    loads = [[k 0.15 + 0.01odd(k, 10) 0.05] for k in 1:n if k % 5 != 1]
    each = sum(q[2] for q in loads) / length(1:5:n)
    generators = [[k each * (0.9 + 0.005odd(k, 40)) 1.0 + 0.001odd(k, 30)] for k in 1:5:n]
    return (; buses = n, lines = reduce(vcat, lines), loads = reduce(vcat, loads),
        generators = reduce(vcat, generators))
end

@testset "networks of many buses" begin
    for n in (118, 500)
        f = Grids.load_flow(; lattice(n)...)
        m = size(f.generators, 1)
        machines = [SalientPoleMachine(; Grids.terminal(f, k)..., q_subtransient_reactance = 0.25)
                    for k in 1:m]
        b = GridNetwork(
            f, machines; constant_power = 0.3, constant_current = 0.2, line_currents = true,
            bus_faults = [7 1.0 1.1 0 0.02], line_faults = [10 0.4 2.0 2.1 0 0])
        rotors = [[1.05cos(q.start[1]), 1.05sin(q.start[1]), q.start[1], 0, 0, 0]
                  for q in machines]
        u, y = Tuple(rotors), Tuple(zeros(p.size) for p in EB.outports(b))
        balance_ = stiff = 0.0
        for (stage, t) in ((0.0, 0.5), (1.0, 1.05), (3.0, 2.05))
            outputs!(y, b, [stage], [0.0], u, t)
            v = complex.(y[m + 2], y[m + 3])
            # what flows into each bus: machines, loads, the lines and the short circuits
            into = zeros(ComplexF64, n)
            for k in 1:m
                into[b.bus[k]] += complex(y[k][3], y[k][4])
            end
            for (bus, p, q, v0, current, power) in eachrow(b.loads)
                k = Int(bus)
                size_ = max(abs(v[k]), b.lowest_voltage)
                into[k] -= complex(p, -q) * v[k] *
                           ((1 - current - power) / v0^2 + current / (v0 * size_) +
                            power / size_^2)
            end
            for (l, r) in enumerate(eachrow(b.lines))
                into[Int(r[1])] -= complex(y[m + 6][l], y[m + 7][l])
                into[Int(r[2])] -= complex(y[m + 8][l], y[m + 9][l])
            end
            stage == 1 && (into[7] -= v[7] / 0.02im)
            balance_ = max(balance_, maximum(abs, into))
            # and the lines themselves, but for the one with a short circuit
            for (l, r) in enumerate(eachrow(b.lines))
                stage == 3 && l == 10 && continue
                exact = into_line(b, l, v)
                stiff = max(stiff, abs(exact[1] - complex(y[m + 6][l], y[m + 7][l])),
                    abs(exact[2] - complex(y[m + 8][l], y[m + 9][l])))
            end
        end
        record("GR66",
            "$n buses, $m machines: current that is missing at a bus, in three stages",
            balance_, 1e-9)
        record("GR66", "  currents of the lines from their equations", stiff, 1e-10)
        if n == 500
            time = minimum(@elapsed(outputs!(y, b, [0.0], [0.0], u, 0.5)) for _ in 1:20)
            println("      one solution takes $(round(1e6time; digits = 0)) µs")
            r = simulate([["n" => b]; ["m$k" => machines[k] for k in 1:m]],
                [w for k in 1:m
                 for w in ("m$k.rotor" => "n.machine_$k", "n.stator_$k" => "m$k.stator")], 0.5;
                inputs = [w for (k, q) in enumerate(Grids.operating_point.(machines))
                          for w in ("m$k.field_voltage" => (_ -> q.start_field_voltage),
                    "m$k.mechanical" => (_ -> q.start_power))], reltol = 1e-8)
            record("GR66", "  it stays in its load flow",
                maximum(abs, last(r, "n.voltage") - abs.(f.voltage)), 1e-7)
        end
    end
end
