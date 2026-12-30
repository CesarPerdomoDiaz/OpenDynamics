# Lines against the exact two-port of their sections, and against waves on a line.

"[V1, I1] = two-port · [V2, I2], with I2 leaving at the far end"
inseries(Z) = [1 Z; 0 1]
across(Y) = [1 0; Y 1]
"The chain of all sections. R, L, C and G are those of the whole line."
function chain(n, ends, R, L, C, G, w)
    Z, Y = R + im * w * L, G + im * w * C
    ends == "coils" && return (inseries(Z / 2n) * across(Y / n) * inseries(Z / 2n))^n
    return (across(Y / 2n) * inseries(Z / n) * across(Y / 2n))^n
end
"The same for a line on which R, L, C and G are spread evenly."
function waves(R, L, C, G, w)
    Z, Y = R + im * w * L, G + im * w * C
    g, z = sqrt(Z * Y), sqrt(Z / Y)
    return [cosh(g) z*sinh(g); sinh(g)/z cosh(g)]
end
"How far four amplitudes at the ends are from what a two-port demands."
function misfit(M, near, far)
    wanted = M * far
    return maximum(abs.(near - wanted) ./ abs.(wanted))
end

"A line with a source behind a resistor and a load."
function fed(line, load)
    c = circuit(
        ["supply" => VoltageSource(), "wire" => Resistor(40.0), "line" => line,
            "load" => Resistor(load)],
        ["supply.p wire.p", "wire.n line.a", "line.b load.p"], "supply.n line.n load.n")
    return CircuitBlock(c;
        outputs = ["line." * q
                   for q in ("voltage_a", "current_a", "voltage_b", "current_b")])
end

@testset "line against the two-port of its sections" begin
    l, R, L, C = 20e3, 1e-4, 1e-6, 2e-11
    worst = 0.0
    for n in (1, 2, 7), ends in ("capacitors", "coils"), G in (0.0, 2e-8),
        w in (314.0, 2e4, 9e4),
        load in (5.0, 3000.0)
        b = fed(
            SectionedLine(; length = l, sections = n, ends, resistance = R, inductance = L,
                capacitance = C, conductance = G), load)
        y = answer(b, w)[:, 1]
        worst = max(worst, misfit(chain(n, ends, l * R, l * L, l * C, l * G, w), y[1:2], y[3:4]))
    end
    record("PE15", "line of 1, 2 and 7 sections against the two-ports in a chain", worst, 1e-9)
    # Twice as many sections leave a quarter of the error.
    w, exact = 9e3, waves(l * R, l * L, l * C, 0.0, 9e3)
    least = Inf
    for ends in ("capacitors", "coils")
        errors = map((5, 10, 20, 40)) do n
            y = answer(
                fed(
                    SectionedLine(; length = l, sections = n, ends, resistance = R,
                        inductance = L, capacitance = C), 100.0), w)[:, 1]
            misfit(exact, y[1:2], y[3:4])
        end
        println("      distance from a line with waves, 5 to 40 sections, $ends: ",
            join(round.(errors; sigdigits = 2), ", "))
        least = min(least, minimum(errors[1:3] ./ errors[2:4]))
        @test errors[1] < 0.05
    end
    record("PE16", "part of the error that is left with twice as many sections", 1 / least, 0.27)
end

@testset "pair of lines against two single ones" begin
    # Two equal voltages see L + M and C, two opposite ones L − M and C + 2 Cm.
    l, n = 5e3, 6
    R, L, C, M, Cm = 2e-4, 1.2e-6, 1e-11, 5e-7, 4e-12
    worst = 0.0
    for ends in ("capacitors", "coils"), w in (314.0, 5e4, 3e5)

        line = CoupledLinePair(; length = l, sections = n, ends, resistance = R,
            inductance = L, capacitance = C, mutual_inductance = M, mutual_capacitance = Cm)
        c = circuit(
            ["supply1" => VoltageSource(), "supply2" => VoltageSource(),
                "wire1" => Resistor(30.0), "wire2" => Resistor(30.0), "line" => line,
                "load1" => Resistor(200.0), "load2" => Resistor(200.0)],
            ["supply1.p wire1.p", "wire1.n line.a1",
                "line.b1 load1.p", "supply2.p wire2.p",
                "wire2.n line.a2", "line.b2 load2.p"],
            "supply1.n supply2.n line.n load1.n load2.n")
        b = CircuitBlock(c;
            outputs = ["line.$(what)_$(q)$k" for k in 1:2
                       for q in ("a", "b") for what in ("voltage", "current")])
        H = answer(b, w)
        for (s, Ls, Cs) in ((1, L + M, C), (-1, L - M, C + 2Cm))
            y = H * [1, s]
            two = chain(n, ends, l * R, l * Ls, l * Cs, 0.0, w)
            worst = max(worst, misfit(two, y[1:2], y[3:4]), maximum(abs.(y[5:8] -
                                                                         s * y[1:4])))
        end
    end
    record("PE17", "pair of lines against single lines", worst, 1e-9)
end

@testset "a line is switched on and off" begin
    # Both kinds of ends: a line with capacitors behind the resistance of the source, a breaker,
    # and a line with coils. The breaker opens at a zero of the current, so no coil objects.
    c = circuit(
        ["supply" => VoltageSource(), "inside" => Resistor(20.0),
            "feeder" => SectionedLine(length = 2e3, sections = 2), "breaker" =>
                Breaker(0.01),
            "line" => SectionedLine(length = 1e4, sections = 4, ends = "coils"),
            "load" => Resistor(100.0)],
        ["supply.p inside.p", "inside.n feeder.a",
            "feeder.b breaker.a", "breaker.b line.a",
            "line.b load.p"], "supply.n feeder.n line.n load.n")
    s = simulate(
        ["c" => CircuitBlock(c; outputs = ("line.voltage_b", "breaker.current"),
            largest_step = 1e-4)], [], 0.025; stops = [0.002, 0.007],
        inputs = ["c.supply_voltage" => t -> 325cos(314t),
            "c.breaker_gate" => t -> Float64(0.002 <= t < 0.007)])
    @test 0.0149 < ending(s, "c.breaker_current") < 0.016 &&
          abs(last(s, "c.line_voltage_b")) < 1e-3
    record("PE17", "  energy balance of lines behind a breaker", s.energy["c"], 1e-9)
end
