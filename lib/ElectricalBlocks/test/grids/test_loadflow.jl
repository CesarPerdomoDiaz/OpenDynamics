# The load flow against published solutions, and against cases worked out by hand.

degrees(v) = rad2deg.(angle.(v))
function flow_of(q; given...)
    Grids.load_flow(; buses = length(q.voltage), q.lines, q.loads,
        shunts = get(q, :shunts, zeros(0, 3)), q.generators, given...)
end

"What is missing at each bus, counted branch by branch instead of with a matrix."
function missing_power(f)
    s = zeros(ComplexF64, f.buses)
    for (bus, p, q) in eachrow(f.loads)
        s[Int(bus)] -= complex(p, q)
    end
    for (g, given) in zip(eachrow(f.generators), f.generation)
        s[Int(g[1])] += given
    end
    for (bus, g, b) in eachrow(f.shunts)
        s[Int(bus)] -= abs2(f.voltage[Int(bus)]) * complex(g, -b)
    end
    for (from, to, r, x, charging, ratio, shift) in eachrow(f.lines)
        # an ideal transformer at the first bus, then a line with half its charging at each end
        a, b = f.voltage[Int(from)] / (ratio * cis(deg2rad(shift))), f.voltage[Int(to)]
        i = (a - b) / complex(r, x)
        s[Int(from)] -= a * conj(i + im * charging / 2 * a)
        s[Int(to)] -= b * conj(-i + im * charging / 2 * b)
    end
    return maximum(abs, s)
end

@testset "load flow" begin
    for (q, name, volts, degree, power) in (
        (FOURTEEN, "14 buses, archive", 2e-3, 0.02, 0.02),
        ((; FOURTEEN..., FOURTEEN.solved...), "14 buses, pandapower", 1e-9, 1e-7, 1e-9),
        (NINE, "9 buses", 6e-6, 6e-5, 6e-6))
        f = flow_of(q)
        record("GR30", "$name: voltages against the published ones",
            maximum(abs, abs.(f.voltage) - q.voltage), volts)
        record("GR30", "  angles in degrees", maximum(abs, degrees(f.voltage) - q.angle), degree)
        record("GR30", "  active and reactive power of the generators",
            maximum(abs, f.generation - complex.(q.power, q.reactive)), power)
        record("GR30", "  power missing at a bus, counted by branches", missing_power(f), 1e-11)
    end
    # Two buses: with a load P + j Q behind a reactance x, the square of the voltage solves
    # v² + (2 Q x - 1) v + x² (P² + Q²) = 0.
    p, q, x = 0.6, 0.2, 0.3
    two(p, q; given...) = Grids.load_flow(; buses = 2, lines = [1 2 0 x 0 1 0],
        generators = [1 0 1.0], loads = [2 p q], given...)
    half = 0.5 - q * x
    f = two(p, q)
    record("GR31", "two buses against the formula",
        abs(abs2(f.voltage[2]) - half - sqrt(half^2 - x^2 * (p^2 + q^2))), 1e-12)
    # the most that the line can carry with Q = 0 is 1 / 2x
    @test two(0.999 / 2x, 0.0).mismatch < 1e-9
    @test_throws "of the power is missing" two(1.001 / 2x, 0.0)
    # a phase shifter turns the angle and changes nothing else
    g = Grids.load_flow(; buses = 2, lines = [1 2 0 x 0 1 25], generators = [1 0 1.0], loads = [
                                                                                                2 p q
                                                                                                ])
    record("GR31", "phase shifter of 25 degrees",
        abs(g.voltage[2] * cis(deg2rad(25)) - f.voltage[2]), 1e-12)

    # A generator with a limit of its reactive power. Without one it would give Q = (V² - V cos δ)/x
    # for V = 1.05; with the limit 0.05 the voltage is what that leaves.
    limited(high) = Grids.load_flow(; buses = 2, lines = [1 2 0 x 0 1 0],
        generators = [1 0 1.0 -Inf Inf; 2 0.5 1.05 -0.1 high])
    free, held = limited(9.0), limited(0.05)
    δ = asin(0.5x / 1.05)
    record("GR31", "reactive power of a generator that holds its voltage",
        abs(imag(free.generation[2]) - (1.05^2 - 1.05cos(δ)) / x), 1e-12)
    half = 0.5 + 0.05x
    record("GR31", "voltage of a generator at its limit",
        abs(abs2(held.voltage[2]) - half - sqrt(half^2 - x^2 * (0.5^2 + 0.05^2))), 1e-12)
    @test free.held == [true, true] && held.held == [true, false]

    # a limit that is reached on the way, but not in the solution, does not stay
    f = Grids.load_flow(; buses = 14, FOURTEEN.lines, FOURTEEN.loads, FOURTEEN.shunts,
        generators = [FOURTEEN.generators[:, 1:3] fill(-0.2, 5) fill(0.45, 5)])
    @test all(f.held)
    for (words, change) in (("names bus 3", (; loads = [3 1 0])),
        ("needs 7 columns", (; lines = [1 2 0 x 0 1])), (
        "no line joins bus 3", (; buses = 3)),
        ("no generator at the slack", (; slack = 2)),
        ("neither resistance nor reactance", (; lines = [1 2 0 0 0 1 0])),
        ("different voltages", (; generators = [1 0 1.0; 1 0 1.1])))
        @test_throws words Grids.load_flow(;
            (; buses = 2, lines = [1 2 0 x 0 1 0],
            generators = [1 0 1.0], loads = [2 p q], change...)...)
    end
end
