# The network block against the full equations of all buses, solved in another way.

"""
The voltages of all buses for the inner voltages and angles of the machines. All equations of the
network are written with real numbers, one pair for each bus, and solved by Newton's method with
slopes from differences. Faults along a line are further buses.
"""
function voltages(
        b, rotors; closed = trues(size(b.lines, 1)), on = trues(size(b.machines, 1)),
        shorted = Dict{Int, ComplexF64}(), pieces = [], whole = false)
    n = b.buses + length(pieces)
    lines = [collect(r) for (k, r) in enumerate(eachrow(b.lines)) if closed[k]]
    for (j, (k, part)) in enumerate(pieces)         # line k has a further bus at `part`
        from, to, r, x, c, ratio, shift = b.lines[k, :]
        filter!(q -> q != b.lines[k, :], lines)
        push!(lines, [from, b.buses + j, part * r, part * x, part * c, ratio, shift],
            [b.buses + j, to, (1 - part) * r, (1 - part) * x, (1 - part) * c, 1, 0])
    end
    function missing_current(q)
        v = complex.(q[1:n], q[(n + 1):2n])
        i = zeros(ComplexF64, n)
        for (from, to, r, x, c, ratio, shift) in lines
            a, w = v[Int(from)] / (ratio * cis(deg2rad(shift))), v[Int(to)]
            j = (a - w) / complex(r, x)
            i[Int(from)] -= (j + im * c / 2 * a) / (ratio * cis(-deg2rad(shift)))
            i[Int(to)] -= -j + im * c / 2 * w
        end
        for (bus, g, s) in eachrow(b.shunts)
            i[Int(bus)] -= complex(g, s) * v[Int(bus)]
        end
        for (bus, p, r, v0, current, power) in eachrow(b.loads)
            k = Int(bus)
            size = max(abs(v[k]), b.lowest_voltage)
            i[k] -= complex(p, -r) * v[k] *
                    ((1 - current - power) / v0^2 + current / (v0 * size) + power / size^2)
        end
        for (k, (bus, rating, r, xd, xq)) in enumerate(eachrow(b.machines))
            on[k] || continue
            # the equations of the stator in the axes of the rotor
            e, δ = complex(rotors[k][1], rotors[k][2]), rotors[k][3]
            d, q = Grids.rotoraxes(reim(e - v[Int(bus)])..., δ)
            id, iq = [r -xq; xd r] \ [d, q]
            i[Int(bus)] += rating * complex(Grids.gridaxes(id, iq, δ)...)
        end
        for (k, y) in shorted
            i[k] = isfinite(y) ? i[k] - y * v[k] : v[k]
        end
        for (bus, size, angle) in eachrow(b.stiff)
            i[Int(bus)] = v[Int(bus)] - size * cis(deg2rad(angle))
        end
        return [real(i); imag(i)]
    end
    q = [ones(n); zeros(n)]
    for _ in 1:60
        f = missing_current(q)
        J = reduce(hcat,
            [(missing_current(q + h) - missing_current(q - h)) / 2e-6
             for h in eachcol(1e-6 * Matrix(I, 2n, 2n))])
        step = J \ f
        q -= step
        maximum(abs, step) < 1e-14 && break
    end
    last_ = whole ? n : b.buses
    return complex.(q[1:last_], q[(n + 1):(n + last_)])
end

"""
Currents into both ends of line `k`, from the voltages `v` of the buses and those at short circuits
along the line, a list of (part of the length, voltage).
"""
function into_line(b, k, v, spots = [])
    from, to, r, x, c, ratio, shift = b.lines[k, :]
    a = v[Int(from)] / (ratio * cis(deg2rad(shift)))
    nodes = [(0.0, a); sort(spots; by = first); (1.0, v[Int(to)])]
    function towards(here, next)
        part = abs(next[1] - here[1])
        return (here[2] - next[2]) / (part * complex(r, x)) + im * part * c / 2 * here[2]
    end
    return towards(nodes[1], nodes[2]) / (ratio * cis(-deg2rad(shift))),
    towards(nodes[end], nodes[end - 1])
end
"The same from the block, one row for each line."
function line_currents(r)
    part(name) = last(r, "n.$(name)_current")
    return [
            complex.(part("real_from"), part("imaginary_from")) complex.(part("real_to"),
                part("imaginary_to"))]
end

"The voltages of the block at the time `t`, for rotors that stand still."
function shown(b, rotors, t)
    r = simulate(["n" => b], [], t; reltol = 1e-6,
        inputs = ["n.machine_$k" => (_ -> q) for (k, q) in enumerate(rotors)])
    return complex.(last(r, "n.real_voltage"), last(r, "n.imaginary_voltage")), r
end

const FAULTS = (; bus_faults = [7 1.0 1.1 0 0; 5 2.0 2.1 0.01 0.02],
    line_faults = [4 0.3 3.0 3.1 0 0; 4 0.6 4.0 4.1 0.0 0.05],
    open_lines = [5 5.0 5.5; 8 5.2 5.6], lost_loads = [2 6.0 6.1], lost_machines = [
                                                                                    3 7.0 7.1
                                                                                    ])
"What each of these stages is for the function above, with a time within it."
const WHAT = [(0.5, (;)), (1.05, (; shorted = Dict(7 => complex(Inf)))),
    (2.05, (; shorted = Dict(5 => 1 / complex(0.01, 0.02)))),
    (3.05, (; pieces = [(4, 0.3)], shorted = Dict(10 => complex(Inf)))),
    (4.05, (; pieces = [(4, 0.6)], shorted = Dict(10 => 1 / complex(0, 0.05)))),
    (5.1, (; closed = (1:9) .!= 5)), (7.05, (; on = [true, true, false])), (8.0, (;))]
"Rotors that stand somewhere, so that no axis is special."
const STANDING = [
    [1.05cos(0.1), 1.05sin(0.1), 0.3, 0, 0, 0], [1.1cos(0.4), 1.1sin(0.4), 1.0, 0, 0, 0],
    [1.02cos(0.3), 1.02sin(0.3), 0.8, 0, 0, 0]]

@testset "network" begin
    f = flow_of(NINE)
    alike = [RoundRotorMachine() for _ in 1:3]
    salient = [SalientPoleMachine(q_subtransient_reactance = 0.35), RoundRotorMachine(),
        TransientMachine(windings = "field", q_reactance = 0.9, stator_resistance = 0.01)]
    for (machines, shares, name) in ((alike, (0.0, 0.0), "impedances and equal axes"),
        (salient, (0.0, 0.0), "axes that differ"),
        (salient, (0.3, 0.5), "axes that differ, loads with constant current and power"))
        b = GridNetwork(
            f, machines; ratings = [2.0, 2.0, 1.0], constant_current = shares[1],
            constant_power = shares[2], shunts = [8 0.01 0.1], FAULTS...)
        worst = 0.0
        for (t, what) in WHAT
            v, _ = shown(b, STANDING, t)
            worst = max(worst, maximum(abs, v - voltages(b, STANDING; what...)))
        end
        record("GR32", "network in eight stages: $name", worst, 1e-10)
    end

    # The currents of all lines in the same stages. One of them is a transformer with a tap and a
    # phase shift here, and it has the short circuits along its length.
    lines = copy(f.lines)
    lines[4, 6:7] = [0.96, 12.0]
    turned = Grids.LoadFlow(f.buses, lines, (getfield(f, k) for k in 3:nfields(f))...)
    b = GridNetwork(turned, salient; ratings = [2.0, 2.0, 1.0], constant_current = 0.3,
        constant_power = 0.5, line_currents = true, FAULTS...)
    worst = 0.0
    for (t, what) in WHAT
        what = (; closed = trues(size(lines, 1)), pieces = [], what...)
        v = voltages(b, STANDING; what..., whole = true)
        found = line_currents(shown(b, STANDING, t)[2])
        for k in axes(lines, 1)
            spots = [(part, v[b.buses + j])
                     for (j, (l, part)) in enumerate(what.pieces) if l == k]
            exact = what.closed[k] ? into_line(b, k, v, spots) : (0.0, 0.0)
            worst = max(worst, maximum(abs, found[k, :] .- exact))
        end
    end
    record("GR63", "currents into both ends of all lines, in eight stages", worst, 1e-9)

    # current and voltage of the machines belong together, on their own rating
    b = GridNetwork(f, salient; ratings = [2.0, 2.0, 1.0], FAULTS...)
    _, r = shown(b, STANDING, 1.05)
    worst = 0.0
    for (k, m) in enumerate(salient)
        ra, xd, xq = Grids.impedance(m)
        s = last(r, "n.stator_$k")
        e = Grids.rotoraxes(STANDING[k][1], STANDING[k][2], STANDING[k][3])
        v, i = Grids.rotoraxes(s[1], s[2], STANDING[k][3]),
        Grids.rotoraxes(s[3], s[4], STANDING[k][3])
        worst = max(worst, abs(v[1] - e[1] + ra * i[1] - xq * i[2]),
            abs(v[2] - e[2] + ra * i[2] + xd * i[1]))
    end
    record("GR32", "voltage and current of each stator", worst, 1e-12)
    # every change comes at its exact time
    _, r = shown(b, STANDING, 8.0)
    jumps = [r.t[k]
             for k in 2:length(r.t)
             if maximum(abs, r["n.voltage"][:, k] - r["n.voltage"][:, k - 1]) > 1e-9]
    times = sort!(unique([
        1.0, 1.1, 2.0, 2.1, 3.0, 3.1, 4.0, 4.1, 5.0, 5.5, 5.2, 5.6, 6.0, 6.1, 7.0, 7.1]))
    @test length(jumps) == length(times)
    record("GR32", "times at which the network changes", maximum(abs, jumps - times), 1e-14)

    # a machine that is off shows its inner voltage and no current, and a part of the network
    # that is cut off has no voltage
    _, r = shown(b, STANDING, 7.05)
    @test last(r, "n.stator_3") == [STANDING[3][1:2]; 0; 0; 0]
    b = GridNetwork(f, alike; open_lines = [1 0 9; 3 0 9])
    @test last(shown(b, STANDING, 1.0)[2], "n.voltage")[5] == 0

    # Constant power P behind the reactance X = 0.6. Up to P = 1 / 2X the voltage follows from
    # v⁴ - v² + X² P² = 0. A load that asks for more pulls the voltage down to where it acts as
    # the impedance 0.1² / P.
    function pulled(p)
        b = GridNetwork(
            machines = [1.0 1 0 0.2 0.2], stiff = zeros(0, 3), lowest_voltage = 0.1,
            loads = [2.0 p 0 1 0 1])
        y = Tuple(zeros(p.size) for p in outports(b))
        outputs!(y, b, [0.0], [0.0], ([1.0, 0, 0, 0, 0],), 0.0)
        return y[2][2]
    end
    record("GR32", "voltage of a load near and beyond what the line can carry",
        max(abs(pulled(0.83)^2 - 0.5 - sqrt(0.25 - (0.6 * 0.83)^2)),
            abs(pulled(3.0) - 1 / hypot(1, 0.6 * 3.0 / 0.1^2))), 1e-10)

    for (words, change) in (("names bus 5", (; machines = [5.0 1 0 0.2 0.2])),
        ("needs 7 columns", (; lines = [1.0 2 0 0.1])), (
        "ends before it begins", (; bus_faults = [1.0 2 1 0 0])),
        ("a machine or a stiff bus", (; machines = zeros(0, 5), stiff = zeros(0, 3))),
        ("at the stiff bus 2", (; bus_faults = [2.0 1 2 0 0])),
        ("a place between 0 and 1", (; line_faults = [1.0 1 1 2 0 0])),
        ("shares from 0 to 1", (; loads = [2.0 1 0 1 0.6 0.6])),
        ("cancel each other",
        (; machines = zeros(0, 5), stiff = [1.0 1 0], shunts = [2.0 0 2.5])))
        @test_throws words GridNetwork(; change...)
    end
end
