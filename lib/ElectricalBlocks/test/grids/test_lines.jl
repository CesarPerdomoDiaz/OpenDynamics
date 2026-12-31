# Long lines against the exact solution of their equations in the frequency domain, against a
# lattice of travelling waves, and against lines from sections. And the load flow source.

"""
How a circuit without valves answers sines of the angular frequency w, `name => amplitudes` for its
inputs. Returns the complex amplitudes of all outputs by their names. All states count, also those
inside a block.
"""
function sines(b::CircuitBlock, w, given...)
    x, given = EB.initial_continuous(b), Dict(given)
    fresh(ports) = Tuple(zeros(p.size) for p in ports)
    function both(x, u)
        dx, y = zero(x), fresh(EB.outports(b))
        EB.derivatives!(dx, b, x, [0.0], u, 1.0)
        EB.outputs!(y, b, x, [0.0], u, 1.0)
        return dx, reduce(vcat, vec.(y))
    end
    zero_ = fresh(EB.inports(b))
    columns = [both([Float64(j == k) for j in eachindex(x)], zero_) for k in eachindex(x)]
    A, C = reduce(hcat, first.(columns)), reduce(hcat, last.(columns))
    B, D = zeros(ComplexF64, length(x)), zeros(ComplexF64, size(C, 1))
    for (i, p) in enumerate(EB.inports(b)), (e, a) in enumerate(get(given, p.name, ()))

        u = deepcopy(zero_)
        u[i][e] = 1
        one_ = both(zero(x), u)
        B += a * one_[1]
        D += a * one_[2]
    end
    y, k = C * ((im * w * I - A) \ B) + D, 0
    return Dict(p.name => (k += prod(p.size); y[(k - prod(p.size) + 1):k])
    for p in EB.outports(b))
end

"""
Currents into both ends of a line for the voltages at them, from the equations of a line with the
impedance Z and the admittance Y for a metre.
"""
function twoport(Z, Y, length_)
    n = size(Z, 1)
    E = exp([zeros(n, n) -Z; -Y zeros(n, n)] * length_)      # [v2, i2 out] = E [v1, i1]
    a, b, c, d = E[1:n, 1:n], E[1:n, (n + 1):2n], E[(n + 1):2n, 1:n],
    E[(n + 1):2n, (n + 1):2n]
    bi = inv(b)
    return [-bi*a bi; (d * bi * a-c) -d*bi]
end
"A line between sources with a resistance and a load, and what the two-port says to that."
function line_error(line, Z, Y, f; ends = 5.0)
    n, s = length(EB.terminals(line)) ÷ 2, 2pi * im * f
    letters = ["a", "b", "c"][1:n]
    c = Circuit()
    place!(c, "line", line)
    for q in letters
        place!(c, "e$q", VoltageSource())
        place!(c, "r$q", Resistor(ends))
        place!(c, "l$q", Resistor(300.0 + 40 * findfirst(==(q), letters)))
        join!(c, "e$q.p", "r$q.p")
        join!(c, "r$q.n", "line.$(q)1")
        join!(c, "line.$(q)2", "l$q.p")
        ground!(c, "e$q.n", "l$q.n")
    end
    ground!(c, "line.n")
    e = [100.0 + 0im, 80cis(-2.3), 115cis(1.8)][1:n]
    b = CircuitBlock(c; outputs = [
        "line.voltage1", "line.voltage2", "line.current1", "line.current2"])
    y = sines(b, 2pi * f, ("e$(q)_voltage" => [e[k]] for (k, q) in enumerate(letters))...)
    v = [y["line_voltage1"]; y["line_voltage2"]]
    i = [y["line_current1"]; y["line_current2"]]
    # e = v1 + R i1 at one end, v2 = - Load i2 at the other
    A = twoport(Z(s), Y(s), line.length)
    loads = Diagonal([fill(ends, n); [300.0 + 40k for k in 1:n]])
    exact = (I + loads * A) \ [e; zeros(n)]
    return max(norm(v - exact) / norm(exact), norm(i - A * exact) / norm(A * exact))
end

@testset "long line in the frequency domain" begin
    # no two of the three matrices have the same modes
    R = 1e-4 * [2 1 1; 1 2.5 1; 1 1 2]
    L = 1e-6 * [2.0 0.7 0.6; 0.7 1.9 0.5; 0.6 0.5 2.2]
    C = 1e-11 * [1.0 -0.2 -0.1; -0.2 1.1 -0.25; -0.1 -0.25 0.9]
    line = TravellingWaveLine(;
        length = 100e3, sections = 4, resistance = R, inductance = L,
        capacitance = C)
    worst(fs) = maximum(line_error(line, s -> R + s * L, s -> s * C, f) for f in fs)
    record(
        "GR50", "line with three conductors, at 0.1, 50 and 1000 Hz", worst((
            0.1, 50.0, 1e3)), 1e-9)
    record("GR50", "  a section is half a wave long, at 5 kHz", worst(5e3), 1e-4)
    one = TravellingWaveLine(; length = 20e3, sections = 1, resistance = [1e-4;;],
        inductance = [1.5e-6;;], capacitance = [1e-11;;])
    record("GR50", "line with one conductor",
        line_error(one, s -> [1e-4 + 1.5e-6s;;], s -> [1e-11s;;], 500.0),
        1e-9)

    # A line from its wires, against the values that it is calculated with: with several states at
    # each place it is as exact as before.
    b = OverheadLine(ground_wires = [-5.0 28.0; 5.0 28.0], wires = 2, sections = 2, branches = 5)
    Y(s) = s * inv(b.inside.waves.modes * diagm(1 ./ b.inside.waves.slowness) *
               b.inside.waves.modes')
    record("GR51", "overhead line with its own impedance",
        maximum(line_error(b, s -> Grids.impedance(b, s), Y, f) for f in (0.1, 50.0, 1e3)), 1e-9)
end

"Carson's integral for the return through the ground, with a cosine for the distance across."
function carson(height, across, depth)
    # λ = tan² θ takes the long tail into a finite interval
    f(θ) = (q = tan(θ)^2;
        exp(-height * q) * cos(across * q) / (q + sqrt(q^2 + 1 / depth^2)) * 2tan(θ) /
        cos(θ)^2)
    n, h = 40_000, (pi / 2 - 1e-6) / 40_000
    return h / 3 * sum((k in (0, n) ? 1 : isodd(k) ? 4 : 2) * f(k * h) for k in 0:n)
end
"The ratio of I₀ and I₁ from their power series."
function ratio_by_series(z)
    a = b = zero(z)
    p, q = one(z), z / 2
    for k in 1:200
        a, b = a + p, b + q
        p *= (z / 2)^2 / k^2
        q *= (z / 2)^2 / (k * (k + 1))
    end
    return a / b
end

@testset "overhead line from its wires" begin
    worst = maximum(abs(Grids.besselratio(z) / ratio_by_series(z) - 1)
    for z in (0.01 + 0im, 0.3cis(0.7), 2.0cis(pi / 4), 12.0cis(pi / 4)))
    record("GR52", "skin effect: continued fraction against the power series", worst, 1e-9)
    wire = Grids.Conductors([0.0], [20.0], 0.015, 5e-5, 1, 0.4)
    # well below 50 Hz a wire has its resistance and μ/8π; at a megahertz it is a plane surface
    low = Grids.internal(wire, 0.1im)
    record("GR52", "  a wire at low frequency", abs(low - (5e-5 + 0.1im * 5e-8)) / 5e-5, 1e-6)
    w = 2pi * 1e6
    plane = sqrt(im * w * Grids.VACUUM * 5e-5 * pi * 0.015^2) / (2pi * 0.015)
    record("GR52", "  a wire at a high frequency, as a plane surface",
        abs(Grids.internal(wire, im * w) / plane - 1), 0.02)

    # The return through the ground by a mirror at a complex depth, against Carson's integral.
    worst = 0.0
    for f in (50.0, 1e3, 1e5), across in (0.0, 8.0)

        p = 1 / sqrt(2pi * im * f * Grids.VACUUM * 0.01)
        mirror = across == 0 ? log((20 + p) / 20) :
                 log((across^2 + (40 + 2p)^2) / (across^2 + 40^2)) / 2
        worst = max(worst, abs(mirror / 2carson(40.0, across, p) - 1))
    end
    record("GR52", "return through the ground, against Carson's integral", worst, 0.03)

    # what the terms with positive matrices make of it
    for (b, name) in ((OverheadLine(), "three wires"),
        (OverheadLine(transposed = true, wires = 4, ground_wires = [-5.0 30.0; 5.0 30.0]),
        "bundles with ground wires, transposed"))
        lines = [Grids.Conductors(
            b.conductors[:, 1], b.conductors[:, 2], b.radius, b.resistance,
            b.wires, b.spacing)]
        isempty(b.ground_wires) || push!(lines,
            Grids.Conductors(b.ground_wires[:, 1],
                b.ground_wires[:, 2], b.ground_radius, b.ground_resistance, 1, b.spacing))
        exact(s) = (m = Grids.impedance(lines, 1 / b.earth_conductivity, s, 3);
            b.transposed ? Grids.mean_places(m) : m)
        worst = maximum(norm(part.(Grids.impedance(b, 2pi * im * f) -
                                   exact(2pi * im * f))) /
                        norm(part.(exact(2pi * im * f)))
        for f in exp10.(0:0.1:5), part in (real, imag))
        record("GR52", "impedance of $name in rational form", worst, 0.03)
        @test all(m -> eigmin(Symmetric(m)) > -1e-9 * norm(m), b.inside.waves.more)
    end
end

"A front onto a line from a source behind a resistance. The far end is open or has a load."
function front_onto(line, near, far, front; stop, stops)
    c = Circuit()
    place!(c, "e", VoltageSource())
    place!(c, "r", Resistor(near))
    place!(c, "line", line)
    place!(c, "l", Resistor(far))
    join!(c, "e.p", "r.p")
    join!(c, "r.n", "line.a1")
    join!(c, "line.a2", "l.p")
    ground!(c, "e.n", "line.n", "l.n")
    return simulate(
        ["c" => CircuitBlock(c; outputs = ["line.voltage1", "line.voltage2"])], [], stop;
        inputs = ["c.e_voltage" => front], stops, reltol = 1e-9, abstol = 1e-9)
end

@testset "travelling waves" begin
    # A lattice of waves: a line without losses with Z = 400 Ω and the time T, a source behind
    # 100 Ω and a load of 1200 Ω. A front arrives with 400/500 of its size. The load throws half of
    # it back, and the source -3/5 of that.
    T, Z, n = 3e-4, 400.0, 6
    line = TravellingWaveLine(; length = 90e3, sections = n, resistance = [0.0;;],
        inductance = [Z * T / 90e3;;], capacitance = [T / Z / 90e3;;])
    front(t) = 100clamp(t / (T / n), 0, 1)                 # as long as one section
    r = front_onto(line, 100.0, 1200.0, front; stop = 8T, stops = [T / n])
    near(t) = 0.8 *
              (front(t) + sum(0.5 * (-0.3)^(k - 1) * 0.4 * front(t - 2k * T) for k in 1:4))
    far(t) = 0.8 * sum((-0.3)^(k - 1) * 1.5 * front(t - (2k - 1) * T) for k in 1:4)
    function off_front(name, f, away)
        v = r["c.$name"]
        maximum(abs(v[k] - f(t))
        for (k, t) in enumerate(r.t)
        if !away || minimum(abs(t - q * T) for q in 0:8) > 2T / n)
    end
    record("GR53", "lattice of waves at the source, in volt of 100",
        off_front("line_voltage1", near, true), 0.3)
    record("GR53", "lattice of waves at the load, in volt of 100", off_front("line_voltage2", far, true), 0.3)
    record("GR53",
        "  on the fronts themselves",
        max(off_front("line_voltage1", near, false),
            off_front("line_voltage2", far, false)),
        6.0)
    record("GR53", "energy that is not accounted for, line without losses", r.energy["c"], 1e-6)

    # The same step on an overhead line: exact in the frequency domain, and back by a Fourier
    # series of a square wave that is slow enough for everything to settle.
    b = OverheadLine(
        conductors = [0.0 20.0], length = 30e3, sections = 6, highest_frequency = 2e4,
        branches = 7)
    r = front_onto(b, 200.0, 800.0, t -> 100.0; stop = 1e-3, stops = Float64[])
    record("GR53", "energy that is not accounted for, line with frequency dependence",
        r.energy["c"], 1e-6)
    C = b.inside.waves.modes[1]^-2 * b.inside.waves.slowness[1]
    period = 0.04
    function answered(s)
        A = twoport(Grids.impedance(b, s), [C * s;;], b.length)
        return ((I + Diagonal([200.0, 800.0]) * A) \ [1.0, 0.0])[2]
    end
    # a smooth front: the terms die away like a bell curve above 6 kHz
    values = [answered(2pi * im * k / period) * exp(-(k / period / 6e3)^2) / (pi * k) * 2
              for k in 1:2:1099]
    square(t) = 50real(answered(1e-9 + 0im)) +
                100sum(imag(v * cispi(2k * t / period)) for (k, v) in zip(1:2:1099, values))
    # the block with the same smooth step: the answers to many steps, weighted by the bell curve
    width, v2 = 1 / (pi * 6e3), r["c.line_voltage2"]
    at(t) = t <= 0 ? 0.0 :
            (k = clamp(searchsortedlast(r.t, t), 1, length(r.t) - 1);
        a = (t - r.t[k]) / (r.t[k + 1] - r.t[k]);
        (1 - a) * v2[k] + a * v2[k + 1])
    smooth(t) = sum(at(t - q * width) * exp(-q^2) for q in -4:0.02:4) /
                sum(exp(-q^2) for q in -4:0.02:4)
    record("GR53", "step on an overhead line against its Fourier series, in volt of 100",
        maximum(abs(smooth(t) - square(t)) for t in 0.5e-4:0.5e-4:7e-4), 0.05)
end

@testset "short line as three-phase line" begin
    # 10 km: at 50 Hz its waves do not matter, and a line from 60 sections says the same
    R1, L1, R0, L0, C1, C0 = 1e-4, 1.1e-6, 3.5e-4, 3.7e-6, 1.2e-11, 5e-12
    mixed(one, zero_) = [i == j ? (zero_ + 2one) / 3 : (zero_ - one) / 3
                         for i in 1:3, j in 1:3]
    waves_ = TravellingWaveLine(; length = 10e3, sections = 1, resistance = mixed(R1, R0),
        inductance = mixed(L1, L0), capacitance = mixed(C1, C0))
    sections = ThreePhaseLine(;
        length = 10e3, sections = 60, resistance = R1, inductance = L1,
        zero_resistance = R0, zero_inductance = L0, capacitance = C1, zero_capacitance = C0)
    found = map((waves_, sections)) do line
        c = Circuit()
        place!(c, "grid", ThreePhaseVoltageSource(0.5, 1e-3))
        place!(c, "line", line)
        place!(c, "load", ThreePhaseLoad(connection = "star with neutral",
            resistance = [80.0, 200.0, 900.0]))
        join!(c, "grid.abc", "line.abc1")
        join!(c, "line.abc2", "load.abc")
        ground!(c, "grid.n", "line.n", "load.n")
        y = sines(CircuitBlock(c), 100pi, "grid_voltage" =>
            [100.0 + 0im, 80cis(-2.3), 115cis(1.8)])
        [y["line_voltage2"]; y["line_current1"]]
    end
    record("GR54", "short line against 60 sections, at 50 Hz",
        maximum(abs.(found[1] - found[2]) ./ abs.(found[2])), 1e-7)
end

@testset "lines: checks and refusals" begin
    for b in (TravellingWaveLine(), OverheadLine(sections = 1),
        TravellingWaveLine(length = 1e3, sections = 1, resistance = [1e-4;;],
        inductance = [1.5e-6;;], capacitance = [1e-11;;]))
        @test check(b)
    end
    for (words, make) in (("not symmetrical",
        () -> TravellingWaveLine(inductance = [2e-6 1e-6 0; 0 2e-6 0; 0 0 2e-6])),
        ("rows", () -> TravellingWaveLine(resistance = [1e-4 0.0; 0.0 1e-4])),
        ("energy that it does not have",
        () -> TravellingWaveLine(capacitance = 1e-11 *
                                               [1 -0.6 -0.6; -0.6 1 -0.6; -0.6 -0.6 1])),
        ("faster than light",
        () -> TravellingWaveLine(inductance = 1e-7 * [2.0 1 1; 1 2 1; 1 1 2])),
        ("same place", () -> OverheadLine(conductors = [0.0 20.0; 0.01 20.0; 5.0 20.0])),
        ("too low", () -> OverheadLine(conductors = [0.0 0.02])),
        ("above the lowest", () -> OverheadLine(highest_frequency = 0.5)))
        @test_throws words make()
    end
end

@testset "load flow source" begin
    # two buses and a line: the circuit begins in the solution and stays there
    base, power, w = 20e3, 10e6, 100pi
    z = base^2 / power
    flow = Grids.load_flow(; buses = 2, lines = [1 2 0.02 0.1 0 1 0], slack = 1,
        generators = [1 0 1.02; 2 0.6 1.0], loads = [2 1.1 0.3])
    source(k; given...) = LoadFlowSource(flow, k; voltage = base, power, given...)
    v1, v2 = flow.voltage .* (base / sqrt(3))
    i = (v1 - v2) / (complex(0.02, 0.1) * z)                    # along the line, in phase a
    phase(q, k, t = 0.0) = real(sqrt(2) * q * cis(w * t - 2pi * (k - 1) / 3))
    c = Circuit()
    place!(c, "one", source(1; resistance = 0.2, inductance = 5e-3))
    place!(c, "two", source(2; resistance = 0.0, inductance = 8e-3))
    for (k, q) in enumerate(("a", "b", "c"))
        place!(c, "r$q", Resistor(0.02z))
        place!(c, "l$q", Inductor(0.1z / w, phase(i, k)))
        # the load: a resistor and a coil side by side
        place!(c, "p$q", Resistor(3abs2(v2) / 1.1power))
        x = 3abs2(v2) / 0.3power
        place!(c, "q$q", Inductor(x / w, phase(v2 / (im * x), k)))
        join!(c, "one.$q", "r$q.p")
        join!(c, "r$q.n", "l$q.a")
        join!(c, "l$q.b", "two.$q", "p$q.p", "q$q.a")
        ground!(c, "p$q.n", "q$q.b")
    end
    ground!(c, "one.n", "two.n")
    r = simulate(
        ["c" => CircuitBlock(c; outputs = ["one.voltage", "two.voltage"])], [], 0.04;
        reltol = 1e-10, abstol = 1e-9)
    worst = maximum(((r["c.one_voltage"], v1), (r["c.two_voltage"], v2))) do (v, q)
        maximum(abs(v[k, j] - phase(q, k, t)) / abs(q) for k in 1:3
        for (j, t) in enumerate(r.t))
    end
    record("GR55", "two sources and a line stay in the load flow", worst, 1e-7)
    @test check(source(1))
    @test check(LoadFlowSource(resistance = 0.0, inductance = 0.0))
end
