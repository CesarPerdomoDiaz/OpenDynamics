# Transformers with three windings or any shift, and coupled windings.

"""
Currents into all sides, in sequences, for voltages E behind Zs on side 1 and a load of Z[k] from each
terminal of side k to earth. All neutrals are earthed. A side is `(turns, zero turns, R + jwL, clock)`:
the voltage of a coil for positive and for zero sequence, and "delta" as fifth entry for a delta.
"""
function many_sides(sides, w, E, Zs, Z, L, L0)
    n = length(sides)
    y = zeros(ComplexF64, n, 3)
    outside = [Zs; Z]
    star(s) = s.delta ? s.z / 3 : s.z
    V1 = sides[1].V
    # positive and negative sequence: everything seen from side 1, where the ratio turns the other way
    for (j, sign_) in ((1, 1), (2, -1))
        ratio = [V1 / s.V * cis(-sign_ * s.ahead) for s in sides]
        inside = [abs2(ratio[k]) * (star(sides[k]) + outside[k]) for k in 1:n]
        Zm = im * w * L / (sides[1].delta ? 3 : 1)
        u = E[j] / inside[1] / (sum(1 ./ inside) + 1 / Zm)
        y[1, j] = (E[j] - u) / inside[1]
        for k in 2:n
            y[k, j] = -u / inside[k] * conj(ratio[k])
        end
    end
    # zero sequence, for one volt per turn
    core = sides[1].coil^2 / (im * w * L0) * (sides[1].zigzag ? 3 : 1)
    Y, push = core, 0.0im
    for (k, s) in enumerate(sides)
        s.delta && (Y += s.coil^2 / s.z; continue)
        s.neutral || continue
        Y += s.zero^2 / (s.z + outside[k])
        k == 1 && (push = s.zero * E[3] / (s.z + outside[1]))
    end
    u = push / Y
    for (k, s) in enumerate(sides)
        s.delta || !s.neutral ||
            (y[k, 3] = ((k == 1 ? E[3] : 0) - s.zero * u) / (s.z + outside[k]))
    end
    return y
end
"A side for `many_sides` from its connection and clock number."
function as_side(connection, clock, V, z)
    k = kind(connection)
    turned = k == "star" && clock % 4 == 2 ? -1 : 1          # for side 1 a star, see test_transformers.jl
    return (; V, z, ahead = -clock * pi / 6, delta = k == "delta", zigzag = k == "zigzag",
        neutral = grounded(connection), coil = turns(connection, V),
        zero = k == "star" ? turned * turns(connection, V) : 0.0)
end

@testset "three windings in all connections" begin
    w, Zs, Z, L, L0 = 2pi * 50, 2.0, [6.0, 11.0], 0.8, 0.05
    V, R, X = [400.0, 150.0, 90.0], [0.3, 0.05, 0.02], [2e-3, 4e-4, 3e-4]
    # every connection of side 1 with some pairs of the others, and clock numbers that go round
    cases = [(c1, KINDS[mod1(i + j, 5)], KINDS[mod1(2i + 3j, 5)], i + 5j)
             for (i, c1) in enumerate(KINDS) for j in 1:5]
    worst = together(cases) do c1, c2, c3, n
        pick(c, m) = (q = clocks(c1, c); q[mod1(n * m, length(q))])
        k2, k3 = pick(c2, 1), pick(c3, 5)
        b = ThreeWindingTransformer(connection1 = c1, connection2 = c2, connection3 = c3,
            clock2 = k2, clock3 = k3, voltage1 = V[1], voltage2 = V[2], voltage3 = V[3],
            resistance1 = R[1], resistance2 = R[2], resistance3 = R[3], leakage1 = X[1],
            leakage2 = X[2], leakage3 = X[3], magnetising_inductance = L,
            zero_magnetising_inductance = L0, core_resistance = 0.0)
        load(k) = ThreePhaseLoad(connection = "star with neutral", resistance = [Z[k]], inductance = [0.0])
        c = circuit(
            ["grid" => ThreePhaseVoltageSource(Zs, 0.0),
                "t" => b, "two" => load(1), "three" => load(2)],
            ["grid.abc t.abc1", "t.abc2 two.abc", "t.abc3 three.abc"],
            "grid.n two.n three.n" *
            join(" t.n$k" for (k, q) in enumerate((c1, c2, c3)) if grounded(q)))
        y = answer(CircuitBlock(c; outputs = ("t.current1", "t.current2", "t.current3")),
            w, "grid_voltage" => UNEVEN)
        sides = [as_side(q, k, V[j], R[j] + im * w * X[j])
                 for (j, (q, k)) in enumerate(((c1, 0), (c2, k2), (c3, k3)))]
        wanted = many_sides(sides, w, sequences(UNEVEN), Zs, Z, L, L0)
        return maximum(off(y["t_current$k"], FROM_SEQUENCES * wanted[k, :]) for k in 1:3)
    end
    println("      cases: ", length(cases))
    record("TP25", "three windings with uneven voltages against sequences", maximum(worst), 1e-9)
end

@testset "two rectifiers behind three windings" begin
    # A star and a delta of the same voltage: their 5th and 7th harmonics cancel in the grid, and the
    # 11th and 13th add up. Twelve pulses.
    V, f, I0 = 325.0, 50.0, 20.0
    t = ThreeWindingTransformer(
        connection1 = "star", connection2 = "star", connection3 = "delta",
        clock2 = 0, clock3 = 1, voltage1 = 400.0, voltage2 = 400.0, voltage3 = 400.0,
        resistance1 = 0.0, resistance2 = 0.0, resistance3 = 0.0, leakage1 = 0.0, leakage2 = 0.0,
        leakage3 = 0.0, magnetising_inductance = 10.0, core_resistance = 0.0)
    rectifier = DiodeRectifier(diode_resistance = 1e-3)
    c = circuit(
        ["grid" => ThreePhaseVoltageSource(0.0, 0.0),
            "t" => t, "star" => rectifier, "delta" => rectifier,
            "one" => CurrentSource(true), "two" => CurrentSource(true)],
        ["grid.abc t.abc1", "t.abc2 star.abc",
            "t.abc3 delta.abc", "star.p one.p", "delta.p two.p"],
        "grid.n star.n one.n delta.n two.n")
    s = simulate(
        ["c" => CircuitBlock(c; outputs = "t.current1", largest_step = 2e-4),
            "a" => Pick(3, 1),
            "h" => HarmonicMeasurement(orders = [5.0, 7, 11, 13], frequency = f)],
        ["c.t_current1" => "a.all", "a.one" => "h.signal"], 0.025;
        inputs = ["c.grid_voltage" => waves(phases(V * cis(0.2), 0, 0), 2pi * f),
            "c.one_current" => t -> I0, "c.two_current" => t -> I0])
    wanted = 2 * 2sqrt(3) / pi * I0 ./ [Inf, Inf, 11, 13]
    record("TP26", "harmonics 5, 7, 11, 13 of twelve pulses",
        maximum(abs, last(s, "h.amplitude") - wanted) / I0, 1e-6)
    record("TP26", "  energy balance", s.energy["c"], 1e-9)
end

@testset "any shift between two sides" begin
    w, Zs, Z, V, L, L0 = 2pi * 50, 1.5, 7.0, (400.0, 300.0), 0.9, 0.06
    z = (0.2 + im * w * 1e-3, 0.1 + im * w * 6e-4)
    angles = [-pi, -2.5, -pi / 3, -0.4, 0.0, pi / 12, pi / 6, 1.0, pi / 3, 2.2, pi]
    worst = together([(c1, a, n) for c1 in KINDS for a in angles for n in (true, false)]) do c1,
    ahead, neutral
        b = PhaseShiftingTransformer(connection1 = c1, neutral2 = neutral, shift = ahead,
            voltage1 = V[1], voltage2 = V[2], resistance1 = real(z[1]), leakage1 = imag(z[1]) /
                                                                                   w,
            resistance2 = real(z[2]), leakage2 = imag(z[2]) / w, magnetising_inductance = L,
            zero_magnetising_inductance = L0)
        c = circuit(
            ["grid" => ThreePhaseVoltageSource(Zs, 0.0), "t" => b,
                "load" =>
                    ThreePhaseLoad(connection = "star with neutral", resistance = [Z], inductance = [0.0])],
            ["grid.abc t.abc1", "t.abc2 load.abc"],
            "grid.n load.n" * (grounded(c1) ? " t.n1" : "") * (neutral ? " t.n2" : ""))
        y = answer(CircuitBlock(c; outputs = ("t.current1", "t.current2")), w, "grid_voltage" =>
            UNEVEN)
        # For equal fluxes the two windings of a phase count with their signs: solve for the turns that
        # give the angle from the axes of the limbs, by hand from two equations.
        limb = kind(c1) == "delta" ? pi / 6 : kind(c1) == "zigzag" ? -pi / 6 : 0.0
        a = mod(ahead - limb, 2pi)
        j = floor(Int, a / (pi / 3) + 1e-9)
        x = [cos(j * pi / 3) cos((j + 1) * pi / 3); sin(j * pi / 3) sin((j + 1) * pi / 3)] \
            [cos(a), sin(a)]
        one = as_side(c1, 0, V[1], z[1])
        two = (;
            V = V[2], z = z[2], ahead, delta = false, zigzag = false, neutral, coil = 0.0,
            zero = V[2] / sqrt(3) * (-1)^j * (x[1] - x[2]))
        wanted = many_sides([one, two], w, sequences(UNEVEN), Zs, [Z], L, L0)
        return maximum(off(y["t_current$k"], FROM_SEQUENCES * wanted[k, :]) for k in 1:2)
    end
    println("      cases: ", length(worst))
    record("TP27", "transformer with any shift against sequences", maximum(worst), 1e-9)
end

@testset "coupled windings" begin
    w = 700.0
    L = [2.0 1.1 -0.7 0.2; 1.1 1.5 -0.4 0.3; -0.7 -0.4 1.0 0.1; 0.2 0.3 0.1 0.8] * 1e-3
    R, loads = [0.2, 0.0, 0.1, 0.05], [3.0, 5.0, 0.7]
    b = CoupledWindings(L, R)
    c = circuit(
        [
            "supply" => VoltageSource(), "w" => b, ["r$k" => Resistor(loads[k - 1])
                                                    for k in 2:4]...],
        ["supply.p w.p1", ["w.p$k r$k.p" for k in 2:4]...],
        "supply.n w.n1 " * join(["w.n$k r$k.n" for k in 2:4], " "))
    y = answer(CircuitBlock(c), w, "supply_voltage" => fill(2.0 + 1im))
    i = (Diagonal([R[1]; R[2:4] + loads]) + im * w * L) \ [2.0 + 1im, 0, 0, 0]
    v = [2.0 + 1im; -loads .* i[2:4]]
    record("TP28", "four coupled windings against their matrix",
        max(off([y["w_current$k"] for k in 1:4], i), off([y["w_voltage$k"] for k in 1:4], v)), 1e-9)
end

@testset "line with conductors that all differ" begin
    # Two-ports of blocks: a chain of the sections, with matrices in place of numbers.
    n, l = 5, 20e3
    ground_ = [0.9, 0.9, 1.1, 0.6, 0.8] * 1e-4                  # what each feels of two returns
    R = Diagonal([2.0, 2.5, 2.2, 6.0, 9.0] * 1e-4) + ground_ * ground_' / 1e-4 +
        [i <= 2 && j <= 2 ? 3e-5 : 0.0 for i in 1:n, j in 1:n]
    distance(i, j) = i == j ? 0.02 : 2.0 + 1.3abs(i - j)
    L = [2e-7 * log(900 / distance(i, j)) for i in 1:n, j in 1:n]
    between = [i == j ? 0.0 : 3e-12 / abs(i - j) for i in 1:n, j in 1:n]
    C = Diagonal(vec(sum(between; dims = 2)) + [4.0, 4.5, 5.0, 6.0, 0.0] * 1e-12) - between
    sym(M) = Matrix((M + M') / 2)
    R, L, C = sym(R), sym(L), sym(C)
    loads, E = [50.0, 120.0, 30.0, 400.0, 5.0],
    [100.0 + 0im, 80cis(-2), 90cis(2.2), 0, 10.0]
    names = ["a", "b", "c", "d", "e"]
    worst = 0.0
    for sections in (1, 4), ends in ("capacitors", "coils"), w in (314.0, 2e4)
        blocks = Any["line" => MulticonductorLine(l, sections, ends, R, L, C)]
        joints, ground = String[], "line.n"
        for k in 1:n
            push!(blocks, "s$k" => VoltageSource(), "r$k" => Resistor(7.0), "z$k" =>
                Resistor(loads[k]))
            push!(joints, "s$k.p r$k.p", "r$k.n line.$(names[k])1", "line.$(names[k])2 z$k.p")
            ground *= " s$k.n z$k.n"
        end
        y = answer(
            CircuitBlock(circuit(blocks, joints, ground);
                outputs = [
                    "line.voltage1", "line.voltage2", "line.current1", "line.current2"]),
            w, ["s$(k)_voltage" => fill(E[k]) for k in 1:n]...)
        O, One = zeros(n, n), Matrix(1.0I, n, n)
        Z, Y = l * (R + im * w * L), im * w * l * C
        along(q) = [One q*Z; O One]
        across_(q) = [One O; q*Y One]
        m = 1 / sections
        T = ends == "coils" ? (along(m / 2) * across_(m) * along(m / 2))^sections :
            (across_(m / 2) * along(m) * across_(m / 2))^sections
        near, far = [y["line_voltage1"]; y["line_current1"]],
        [y["line_voltage2"]; -y["line_current2"]]
        found = T * far
        worst = max(worst, off(near[1:n], found[1:n]), off(near[(n + 1):end], found[(n + 1):end]))
        # and the ends: sources behind 7 Ω, loads
        worst = max(worst, off(E - 7near[(n + 1):end], near[1:n]), off(
            loads .*
            far[(n + 1):end], far[1:n]))
    end
    record("TP29", "five different conductors against a chain of matrices", worst, 1e-9)
end
