# Faults of one and two phases, against a worked example, and against the same network with its
# three phases one by one.

const TURN_ = cis(2pi / 3)
"Phases a, b, c from positive, negative and zero sequence."
const PHASES = [1 1 1; TURN_^2 TURN_ 1; TURN_ TURN_^2 1]
const FAULT_KINDS = [
    "one phase to ground", "two phases", "two phases to ground", "three phases"]

"""
Positive, negative and zero sequence voltages of all buses, one row for each. Every element is
written for its three phases: lines with a coupling between them, transformers as three pairs of
windings in star and delta, faults as wires between phases and ground. Nothing here knows of
sequences until the voltages are read. `faults` are (bus or (line, part), kind, impedance).
"""
function by_phases(b, rotors, faults)
    n = b.buses + count(f -> f[1] isa Tuple, faults)
    y, source = zeros(ComplexF64, 3n, 3n), zeros(ComplexF64, 3n)
    of(k) = (3k - 2):3k
    # three equal phases, each coupled equally with the two others
    coupled(z1, z0) = (z0 - z1) / 3 * ones(3, 3) + z1 * I
    function line!(i, j, z1, z0, c1, c0)
        s, half = inv(coupled(z1, z0)), im * coupled(c1, c0) / 2
        y[of(i), of(i)] += s + half
        y[of(j), of(j)] += s + half
        y[of(i), of(j)] -= s
        y[of(j), of(i)] -= s
    end
    "Three pairs of windings: a star with grounded neutral, and a delta from phase k to k + 1."
    function windings!(star, delta, z)
        for k in 1:3
            w = zeros(3n)
            w[of(star)[k]] = 1
            w[of(delta)[k]] -= 1 / sqrt(3)
            w[of(delta)[mod1(k + 1, 3)]] += 1 / sqrt(3)
            y .+= w * w' / z
        end
    end
    joints, further = Tuple{Int, String, ComplexF64}[], b.buses
    for (k, (from, to, r, x, c, _, _)) in enumerate(eachrow(b.lines))
        i, j, (r0, x0, c0) = Int(from), Int(to), b.zero_lines[k, :]
        z1, z0 = complex(r, x), complex(r0, x0)
        b.connections[k] == "YNd" && (windings!(i, j, z1); continue)
        b.connections[k] == "dYN" && (windings!(j, i, z1); continue)
        last_ = 0.0
        for (place, kind, z) in faults
            place isa Tuple && place[1] == k || continue
            further += 1
            line!(i, further, (place[2] - last_) .* (z1, z0, c, c0)...)
            push!(joints, (further, kind, z))
            i, last_ = further, place[2]
        end
        line!(i, j, (1 - last_) .* (z1, z0, c, c0)...)
    end
    for (place, kind, z) in faults
        place isa Tuple || push!(joints, (place, kind, z))
    end
    for (bus, p, q, v, _, _) in eachrow(b.loads)
        # three impedances in star, with or without a neutral
        y[of(Int(bus)), of(Int(bus))] += complex(p, -q) / v^2 *
                                         (b.grounded_loads ? I(3) : I(3) - ones(3, 3) / 3)
    end
    for (k, (bus, rating, r, x, _)) in enumerate(eachrow(b.machines))
        r2, x2, r0, x0 = b.sequence_machines[k, :]
        inner_ = PHASES * diagm([1 / complex(r, x), 1 / complex(r2, x2),
            x0 > 0 ? 1 / complex(r0, x0) : 0]) / PHASES * rating
        y[of(Int(bus)), of(Int(bus))] += inner_
        source[of(Int(bus))] += inner_ *
                                (complex(rotors[k][1], rotors[k][2]) * PHASES[:, 1])
    end
    # one unknown current for each wire of a fault
    wires = Tuple{Vector{Float64}, Vector{Float64}, ComplexF64, Int}[]
    for (j, (bus, kind, z)) in enumerate(joints)
        e(k) = (w = zeros(3n); w[of(bus)[k]] = 1; w)
        kind == "one phase to ground" && push!(wires, (e(1), e(1), z, 0))
        kind == "two phases" && push!(wires, (e(2) - e(3), e(2) - e(3), z, 0))
        kind == "two phases to ground" &&
            push!(wires, (e(2), e(2), z, j), (e(3), e(3), z, j))
        kind == "three phases" && append!(wires, [(e(k), e(k), z, 0) for k in 1:3])
    end
    m = length(wires)
    all_ = [y zeros(3n, m); zeros(m, 3n + m)]
    for (k, (into, between, z, group)) in enumerate(wires)
        all_[1:3n, 3n + k] = into
        all_[3n + k, 1:3n] = between
        # two phases to ground share one impedance
        for (l, w) in enumerate(wires)
            (l == k || group > 0 && w[4] == group) && (all_[3n + k, 3n + l] = -z)
        end
    end
    # Behind a delta, without a grounded machine, the three phases may float together. The smallest
    # solution leaves them where they are.
    v = (qr(all_, ColumnNorm()) \ [source; zeros(m)])[1:3n]
    # the places along lines come after the buses
    return reduce(hcat, [PHASES \ v[of(k)] for k in 1:n])
end

"The three sequences of the block at one instant: the positive one as numbers, the others as sizes."
function sequences(b, rotors, t)
    v, r = shown(b, rotors, t)
    return v, last(r, "n.negative_voltage"), last(r, "n.zero_voltage")
end

@testset "faults of one and two phases" begin
    # The example of J. L. Kirtley Jr., Introduction to Power Systems, class notes chapter 4, MIT
    # OpenCourseWare 6.061, section 7.4. Two stiff sources, with 0.1 + 0.05 and 0.1 + 0.02 up to
    # the fault. The zero sequence of 0.1 + 0.1 reaches it from the left side only. The notes print
    # the currents through the breaker in the left line, with two digits after the point.
    example(kind) = GridNetwork(; buses = 5, machines = zeros(0, 5),
        lines = [1.0 2 0 0.1 0 1 0; 2 3 0 0.05 0 1 0; 3 4 0 0.02 0 1 0; 4 5 0 0.1 0 1 0],
        stiff = [1.0 1 0; 5 1 0], zero_lines = [0 0.1 0; 0 0.1 0; 0 0.1 0; 0 0.1 0],
        connections = ["YNyn", "line", "line", "none"], bus_faults = [3.0 0 1 0 0],
        bus_fault_kinds = [kind])
    worst = 0.0
    for (kind, printed) in (("three phases", (6.67, 0, 0)),
        ("one phase to ground", (1.33, 1.33, 3.0)), (
        "two phases to ground", (3.81, 2.86, 2.14)),
        ("two phases", (3.33, 3.33, 0)))
        v, v2, v0 = sequences(example(kind), [], 0.5)
        worst = max(worst, maximum(abs, (
            (1 - abs(v[3])) / 0.15, v2[3] / 0.15, v0[3] / 0.2) .- printed))
    end
    record("GR40", "worked example of MIT, currents printed with two digits", worst, 0.005)

    # Nine buses with transformers in star and delta. Rotors that stand somewhere.
    f = flow_of(NINE)
    lines = copy(NINE.lines)
    lines[7:9, 7] = [30, -30, 30]
    common = (; buses = 9, lines,
        loads = [f.loads abs.(f.voltage[Int.(f.loads[:, 1])]) zeros(3, 2)],
        machines = [1.0 2 0.01 0.25 0.25; 2 2 0 0.2 0.2; 3 1 0 0.3 0.3], stiff = zeros(0, 3),
        connections = [fill("line", 6); "YNd"; "dYN"; "YNd"],
        zero_lines = [3 * NINE.lines[1:6, 3] 2.5 * NINE.lines[1:6, 4] 0.6 * NINE.lines[1:6, 5]
                      zeros(3) NINE.lines[7:9, 4] zeros(3)],
        sequence_machines = [0.02 0.2 0.0 0.0; 0.01 0.18 0.0 0.1; 0.03 0.25 0.0 0.0])
    grounded = GridNetwork(; common...)
    @test maximum(abs, by_phases(grounded, STANDING, [])[2:3, :]) < 1e-12
    worst, cases = zeros(3), 0
    for grounded_loads in (false, true),
        z in ((0.0, 0.0), (0.02, 0.05)), kind in FAULT_KINDS,
        place in (7, 2, 5, (4, 0.3))
        at_bus = place isa Int
        b = GridNetwork(; common..., grounded_loads,
            bus_faults = at_bus ? [place 0 1 z...] : zeros(0, 5),
            bus_fault_kinds = at_bus ? [kind] : String[],
            line_faults = at_bus ? zeros(0, 6) : [place[1] place[2] 0 1 z...],
            line_fault_kinds = at_bus ? String[] : [kind])
        exact = by_phases(b, STANDING, [(place, kind, complex(z...))])[:, 1:(b.buses)]
        found = sequences(b, STANDING, 0.5)
        worst = max.(worst,
            [maximum(abs, found[1] - exact[1, :]),
                maximum(abs, found[2] - abs.(exact[2, :])), maximum(abs, found[3] -
                                                                         abs.(exact[3, :]))])
        cases += 1
    end
    for (k, name) in enumerate(("positive", "negative", "zero"))
        record("GR41",
            "$name sequence of nine buses in $cases cases, against the three phases",
            worst[k], 1e-10)
    end
    # three faults at the same time, which feel each other through all sequences
    b = GridNetwork(; common..., bus_faults = [7.0 0 1 0 0.02; 6 0 1 0 0],
        bus_fault_kinds = FAULT_KINDS[1:2], line_faults = [5.0 0.4 0 1 0.01 0],
        line_fault_kinds = FAULT_KINDS[3:3], line_currents = true)
    exact = by_phases(b,
        STANDING,
        [(7, FAULT_KINDS[1], 0.02im), (6, FAULT_KINDS[2], 0.0im),
            ((5, 0.4), FAULT_KINDS[3], 0.01 + 0im)])
    found = sequences(b, STANDING, 0.5)
    v, currents_ = exact[1, :], line_currents(shown(b, STANDING, 0.5)[2])
    exact = exact[:, 1:(b.buses)]
    record("GR63", "currents of all lines, with faults of one and two phases",
        maximum(maximum(abs, currents_[k, :] .-
                             into_line(b, k, v, k == 5 ? [(0.4, v[end])] : []))
        for k in axes(b.lines, 1)), 1e-9)
    record("GR41", "three different faults at the same time",
        max(maximum(abs, found[1] - exact[1, :]),
            maximum(abs, found[2] - abs.(exact[2, :])),
            maximum(abs, found[3] - abs.(exact[3, :]))), 1e-10)
    # after the faults the network is balanced again
    @test all(iszero, last(shown(b, STANDING, 2.0)[2], "n.zero_voltage"))

    # Where nothing is grounded, one phase to ground draws no current. The network goes on as
    # before, and its neutral takes the voltage of the phase.
    free = (;
        lines = [1.0 2 0 0.3 0 1 0], stiff = zeros(0, 3), machines = [1.0 1 0 0.2 0.2],
        loads = [2.0 0.8 0.1 1 0 0], zero_lines = [0 0.9 0], sequence_machines = [0 0.2 0 0
                                                                                  ])
    rotor = [[1.1, 0, 0, 0, 0, 0]]
    before = shown(GridNetwork(; free...), rotor, 0.5)[1]
    v, v2, v0 = sequences(
        GridNetwork(; free..., bus_faults = [2.0 0 1 0 0],
            bus_fault_kinds = FAULT_KINDS[1:1]),
        rotor,
        0.5)
    record("GR42", "one phase to ground in a network without grounding",
        max(maximum(abs, v - before), maximum(abs, v2), maximum(abs, v0 .- abs(before[2]))), 1e-12)
end

@testset "longest faults of each kind" begin
    # One machine with a transformer and two lines to a stiff grid, a short circuit at the high
    # side of the transformer. Seen from the positive sequence it is a reactance there: that of the
    # negative and the zero sequence in series, that of the negative one, or both in parallel. The
    # equal-area rule then gives the longest time.
    xd, x2, xt, xl = 0.3, 0.2, 0.15, 0.4               # two lines of 0.8 in parallel
    zero_l = 1.0                                        # also in parallel
    other(a, b) = a * b / (a + b)
    minus, zero_ = other(x2 + xt, xl), other(xt, zero_l)
    δ0 = asin(0.8 * (xt + xl))
    m = ClassicalMachine(; transient_reactance = xd, mechanical_input = "torque",
        start_angle = rad2deg(δ0), start_active_power = 0.8,
        start_reactive_power = (1 - cos(δ0)) / (xt + xl))
    e, before = m.voltage, xd + xt + xl
    high = e / before
    first_ = asin(0.8 / high)
    times = Float64[]
    wrong = 0
    for (kind, shunt) in (("one phase to ground", minus + zero_), ("two phases", minus),
        ("two phases to ground", other(minus, zero_)), ("three phases", 0.0))
        # star of xd + xt, xl and the shunt into a triangle; without a shunt no power passes
        low = shunt == 0 ? 0.0 : e / (before + (xd + xt) * xl / shunt)
        last_ = acos((0.8 * (pi - 2first_) - (high + low) * cos(first_)) / (high - low))
        fall(x, t) = [2pi * 50 * x[2], (0.8 - low * sin(x[1])) / 8.0]
        t0, t1 = 0.0, 2.0
        for _ in 1:45
            mid = (t0 + t1) / 2
            march(fall, [first_, 0.0], mid, 500)[1] < last_ ? (t0 = mid) : (t1 = mid)
        end
        push!(times, t0)
        function keeps(time)
            net = GridNetwork(; buses = 3, stiff = [3.0 1 0], machines = [1.0 1 0 xd xd],
                lines = [1.0 2 0 xt 0 1 -30; 2 3 0 2xl 0 1 0; 2 3 0 2xl 0 1 0],
                connections = ["dYN", "line", "line"],
                zero_lines = [0 xt 0; 0 2zero_l 0; 0 2zero_l 0], sequence_machines = [
                                                                                      0 x2 0 0
                                                                                      ],
                bus_faults = [2.0 0 time 0 0], bus_fault_kinds = [kind])
            # the machine stands on the delta side, 30 degrees behind
            r = simulate(
                [
                    "m" => ClassicalMachine(; transient_reactance = xd,
                        mechanical_input = "torque", start_angle = rad2deg(δ0) - 30,
                        start_active_power = 0.8,
                        start_reactive_power = (1 - cos(δ0)) / (xt + xl)),
                    "n" => net],
                ["m.rotor" => "n.machine_1", "n.stator_1" => "m.stator"], 5.0;
                inputs = ["m.field_voltage" => t -> 0.0, "m.mechanical" => t -> 0.8])
            return maximum(r["m.rotor"][3, :]) + pi / 6 < pi
        end
        wrong += !keeps(t0 * 0.9999) + keeps(t0 * 1.0001)
    end
    println("      longest times in s: ", join(round.(times; digits = 3), ", "))
    record("GR43", "longest fault of each kind: wrong judgements 0.01 % around it", wrong, 0)
    @test issorted(times; rev = true)                   # one phase is the mildest, three the worst

    ask = (; bus_faults = [1.0 0 1 0 0], bus_fault_kinds = ["one phase to ground"],
        sequence_machines = [0 0.2 0 0], zero_lines = [0 1.0 0])
    @test check(GridNetwork(; ask...))
    for (words, change) in (("is no kind of fault", (; bus_fault_kinds = ["two phase"])),
        ("needs one kind for each", (; bus_fault_kinds = ["two phases", "two phases"])),
        ("needs the negative sequence", (; sequence_machines = zeros(0, 4))),
        ("needs the zero sequence of each line", (; zero_lines = zeros(0, 3))),
        ("is no connection", (; connections = ["Yy"])),
        ("in the zero sequence", (; zero_lines = zeros(1, 3))),
        ("cannot lie along it",
        (; connections = ["YNd"], line_faults = [1.0 0.5 0 1 0 0],
            line_fault_kinds = ["one phase to ground"])))
        @test_throws words GridNetwork(; ask..., change...)
    end
end
