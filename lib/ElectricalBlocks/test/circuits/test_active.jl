# Gyrators and controlled sources, circuits whose pieces differ much in size, and values that are
# far apart.

at(c, name) = findfirst(p -> p.name == name, c.parts)
"Voltage and current of a part in a circuit without states and valves."
function still(ps, u...; part)
    c = Network(ps)
    x, z = initialstates(c), initialmemory(c)
    commutate!(x, z, c, Float64[u...], Bool[])
    return branch(c, at(c, part), x, z, Float64[u...])
end

@testset "amplifiers with feedback" begin
    # An inverting amplifier: v = -gain·(voltage at its input), from 10 to 1e12.
    for gain in (10.0, 1e5, 1e12)
        R1, R2 = 1e3, 47e3
        ps = [source("V", 1, 0; input = 1), resistor("R1", 1, 2, R1),
            resistor("R2", 2, 3, R2), voltage_to_voltage("A", 3, 0, 0, 2, gain),
            resistor("load", 3, 0, 100.0)]
        exact = -R2 / R1 / (1 + (1 + R2 / R1) / gain)
        record("E31", "inverting amplifier, gain $gain",
            abs(still(ps, 0.1; part = "load")[1] /
                (0.1exact) - 1), 1e-12)
    end
    # A transistor amplifier with a resistor at the emitter, as conductance and as gain of the current
    R, RE, RC, rpi, beta = 600.0, 100.0, 2.2e3, 1.5e3, 120.0
    i = 0.01 / (R + rpi + (1 + beta) * RE)
    follower = [source("V", 1, 0; input = 1), resistor("R", 1, 2, R),
        resistor("RE", 4, 0, RE), resistor("RC", 3, 0, RC)]
    one = [follower; resistor("rpi", 2, 4, rpi);
           voltage_to_current("Q", 3, 4, 2, 4, beta / rpi)]
    two = [follower; resistor("rpi", 2, 5, rpi); current_to_current("Q", 3, 4, 5, 4, beta)]
    for ps in (one, two)
        record("E31", "transistor amplifier",
            abs(still(ps, 0.01; part = "RC")[1] /
                (-beta * i * RC) - 1), 1e-12)
    end
    # A current to a voltage
    v = still(
        [source("V", 1, 0; input = 1), resistor("R", 1, 2, 50.0),
            current_to_voltage("H", 3, 0, 2, 0, 200.0), resistor("load", 3, 0, 10.0)],
        5.0;
        part = "load")
    @test v[1] ≈ 5 / 50 * 200 && v[2] ≈ 2
    # An integrator, whose capacitor lies between output and input of a very strong amplifier
    c = Network([source("V", 1, 0; input = 1), resistor("R", 1, 2, 1e4),
        capacitor("C", 2, 3, 1e-6), voltage_to_voltage("A", 3, 0, 0, 2, 1e9)])
    y = travel(c, constant(1.0), t -> Bool[], Float64[], 5e-3)
    record("E31", "integrator", abs(branch(c, 4, y.x, y.z, [1.0])[1] / -0.5 - 1), 1e-8)
end

@testset "gyrators" begin
    # Behind a gyrator a capacitor acts as a coil of r²·C, also when the current has to end.
    V, r, C, R, T, N = 24.0, 50.0, 4e-7, 60.0, 5e-5, 40
    L = r^2 * C
    gate, ts = pulses(T, 0.3, N)
    parts_ = [source("V", 1, 0; input = 1), switch("S", 1, 2; gate = 1), diode("D", 0, 2),
        capacitor("Co", 3, 0, 1e-5), resistor("R", 3, 0, R)]
    a = Network([parts_; inductor("L", 2, 3, L)])
    b = Network([parts_; gyrator("G", 2, 3, 0, 4, r); capacitor("C", 0, 4, C)])
    p, q = travel(a, constant(V), gate, ts, N * T), travel(b, constant(V), gate, ts, N * T)
    record("E32", "converter with a gyrator and a capacitor as coil",
        abs(p.x[1] / q.x[1] - 1), 1e-9)
    record("E32", "  current at the end, of the largest",
        abs(p.x[2] - branch(b, 6, q.x, q.z, [V])[2]) / p.z[end], 1e-9)
    @test p.changes == q.changes > 2N       # the current ends in every period
    # Without a way for the current, the refusal is the same as for a coil.
    c = Network([source("V", 1, 0; input = 1), switch("S", 1, 2; gate = 1),
        gyrator("G", 2, 3, 0, 4, r), capacitor("C", 0, 4, C), resistor("R", 3, 0, R)])
    e = refusal(() -> travel(c, constant(V), t -> [t < 1e-4], [1e-4], 2e-4))
    @test e.code === :jump && says(e, "S", "C")

    # Two windings on one core: each is a gyrator, the core a capacitor, the leakage another.
    # That is a transformer with inductances N²·P. Here with currents from a bridge.
    N1, N2, P, Q, w = 200.0, 35.0, 2e-6, 3e-8, 2pi * 50
    grid = [source("V", 1, 0; input = 1); resistor("R1", 1, 2, 0.5);
            [diode("D$k", a, b; vf = 0.7)
             for (k, (a, b)) in enumerate(((3, 4), (0, 4), (5, 3), (5, 0)))];
            resistor("load", 4, 5, 8.0); capacitor("Co", 4, 5, 1e-3)]
    # The nodes 6 and 7 are magnetic: their potential is a magnetomotive force, and what flows is
    # the rate of the flux. It goes through both windings and the core; beside the first winding
    # some returns through the air.
    magnetic = [grid; gyrator("G1", 2, 0, 0, 6, N1); gyrator("G2", 3, 0, 6, 7, N2);
                capacitor("core", 7, 0, P); capacitor("air", 6, 0, Q)]
    electric = [grid; inductor("Lm", 6, 0, N1^2 * P); inductor("Lair", 2, 6, N1^2 * Q);
                transformer("T", 6, 0, 3, 0, N1 / N2)]
    s = Waves([0.0], [325.0], [w], [0.0])
    a, b = (travel(Network(ps), s, t -> Bool[], Float64[], 0.05)
    for ps in (magnetic, electric))
    record("E32", "transformer with windings on a core, voltage behind a bridge",
        abs(a.x[1] / b.x[1] - 1), 1e-9)
    record("E32", "  its currents, of the largest",
        maximum(abs, a.x[2:3] / N1 - b.x[2:3]) / maximum(abs, b.x[2:3]), 1e-8)
    @test a.changes == b.changes > 5
end

@testset "what a controlled source cannot do is refused" begin
    V, R = source("V", 1, 0; input = 1), resistor("R", 1, 0, 1.0)
    # its own voltage, once more
    e = refusal(() -> Network([
        V, R, voltage_to_voltage("E", 2, 0, 2, 0, 1.0), resistor("R2", 2, 0, 1.0)]))
    @test e.code === :circle && says(e, "E acts back on itself", "gain of exactly one")
    # through a second one, with the product of the gains one
    e = refusal(() -> Network([V, R, voltage_to_voltage("E1", 2, 1, 3, 0, 4.0),
        voltage_to_voltage("E2", 3, 0, 2, 0, 0.25)]))
    @test e.code === :circle && says(e, "E1 and E2")
    # with another gain the same is calculated: v2 = 1 + 4·v3 and v3 = v2/2
    @test still(
        [V, R, voltage_to_voltage("E1", 2, 1, 3, 0, 4.0),
            voltage_to_voltage("E2", 3, 0, 2, 0, 0.5), resistor("load", 3, 0, 1.0)],
        1.0;
        part = "load")[1] ≈ -0.5
    # two that set one voltage, and a current without a way
    e = refusal(() -> Network([
        V, R, voltage_to_voltage("E", 1, 0, 2, 0, 2.0), resistor("R2", 2, 0, 1.0)]))
    @test e.code === :conflict && says(e, "V and E", "same voltage")
    e = refusal(() -> Network([V, R, voltage_to_current("G", 2, 0, 1, 0, 2.0)]))
    @test e.code === :floating && says(e, "G")
    # a voltage that is only read, at a node that nothing else holds
    e = refusal(() -> Network([
        V, R, voltage_to_voltage("E", 1, 3, 2, 0, 2.0), resistor("R2", 3, 0, 1.0)]))
    @test e.code === :floating && says(e, "E")
    for ps in ([gyrator("G", 1, 0, 2, 0, 0.0)], [voltage_to_voltage("E", 1, 0, 2, 0, Inf)])
        @test refusal(() -> Network([V; ps])).code === :value
    end
    @test says(refusal(() -> EB.VoltageControlledVoltageSource(0.0)), "gain of 0")
end

"Two sets of parts in one circuit, joined at the reference only, unless `joint` says how."
function together(one, two; joint = Part[])
    n = maximum(max(p.a, p.b, p.c, p.d) for p in one)
    inputs = maximum((p.k for p in one if p.kind in (:V, :I)); init = 0)
    gates = maximum((p.k for p in one if p.kind in (:S, :H)); init = 0)
    up(q) = q == 0 ? 0 : q + n
    more = [Part("other " * p.name, p.kind, up(p.a), up(p.b), p.val, p.vf,
                p.kind in (:V, :I) ? p.k + inputs : p.kind in (:S, :H) ? p.k + gates : p.k,
                up(p.c), up(p.d), p.x0) for p in two]
    return [one; more; joint]
end

@testset "a small circuit beside a large one" begin
    # Microvolts and nanoamperes beside a converter with 10 kV and milliohms. Judged against the
    # largest values of the whole circuit, the diodes of the small one would be wrong by all of
    # its voltage: a billionth of 10 kV is 10 µV.
    T, N = 1e-4, 30
    gate, ts = pulses(T, 0.4, N)
    small = [source("V", 1, 0; input = 1), resistor("R", 1, 2, 1e3), diode("D", 2, 3),
        diode("back", 0, 2), capacitor("C", 3, 0, 1e-9), resistor("load", 3, 0, 1e5)]
    large = [source("V", 1, 0; input = 1), switch("S", 1, 2; gate = 1), diode("D", 0, 2),
        inductor("L", 2, 3, 1e-3), resistor("R", 3, 4, 1e-3), capacitor("C", 4, 0, 1e-3),
        resistor("load", 4, 0, 5.0)]
    w = 2pi * 1e3
    alone = travel(Network(small), Waves([0.0], [2e-5], [w], [0.0]), gate, ts, N * T)
    c = Network(together(small, large))
    s = Waves([0.0, 1e4], [2e-5, 0.0], [w, 0.0], [0.0, 0.0])
    both = travel(c, s, gate, ts, N * T)
    big = travel(Network(large), constant(1e4), gate, ts, N * T)
    # Every event moves a little with the scale, which grows at other moments here: a billionth
    # each time.
    record("E33", "microvolts beside 10 kV, against the small circuit alone",
        abs(both.x[1] / alone.x[1] - 1), 1e-8)
    record("E33", "  and the large one", maximum(abs, both.x[2:3] ./ big.x - ones(2)), 1e-9)
    @test alone.changes > 8 && length(c.pieces) == 2 && nmemory(c) == 5

    # The same behind a transformer. By hand: the small circuit alone, with what the
    # transformer delivers as its source.
    ratio = 1e9
    c = Network(together(
        small[2:end], [source("V", 1, 0; input = 1), resistor("R", 1, 0, 1e-2)];
        joint = [transformer("T", 4, 0, 1, 0, ratio)]))
    s = Waves([0.0], [2e-5 * ratio], [w], [0.0])
    behind = travel(c, s, gate, ts, N * T)
    record("E33", "microvolts behind a transformer from 20 kV",
        abs(behind.x[1] / alone.x[1] - 1), 1e-8)
end

@testset "values that are far apart" begin
    # A transformer with leakage and magnetising inductance. The ratio of the two may be anything.
    for ratio in (1e3, 1e9, 1e12, 1e15)
        Ll, R, Rs, w, V = 1e-6, 10.0, 0.01, 2pi * 50, 100.0
        Lm = Ll * ratio
        c = Network([source("V", 1, 0; input = 1), resistor("Rs", 1, 2, Rs),
            inductor("L1", 2, 3, Ll), inductor("Lm", 3, 0, Lm),
            transformer("T", 3, 0, 4, 0, 2.0), inductor("L2", 4, 5, Ll / 4),
            resistor("R", 5, 0, R)])
        # the same calculated with many digits
        q = Position(c, Bool[])
        exact = Circuits.Position(c, Bool[], BigFloat)[1]
        # each row against its own largest number, unless that is a zero with rounding
        function off(X, Y)
            # The smallest rows that are not zero are 1e-16 of the largest number here, and
            # rounding leaves 1e-32 where the exact value is zero.
            zero_ = 1e-20 * maximum(abs, Y)
            return maximum(maximum(abs, X[i, :] - Y[i, :]) /
                           max(maximum(abs, Y[i, :]), zero_)
            for i in axes(X, 1))
        end
        record("E34", "inductances with a ratio of $ratio",
            maximum(off(getfield(q, f), getfield(exact, f)) for f in (:A, :B, :C, :D)), 1e-9)
    end
    # Three phases with an open star: the case that ended in a raw error
    for ratio in (1e10, 1e12)
        ps = [[source("V$k", k, 0; input = k) for k in 1:3];
              [inductor("L$k", k, 3 + k, 1e-6) for k in 1:3];
              [inductor("Lm$k", 3 + k, 10, 1e-6ratio) for k in 1:3];
              [transformer("T$k", 3 + k, 10, 6 + k, 11, 25.0) for k in 1:3];
              [resistor("R$k", 6 + k, 12, 10.0) for k in 1:3]; resistor("star", 10, 0, 1e6);
              resistor("other", 11, 0, 1e6)]
        c = Network(ps)
        @test lawerror(c, Position(c, Bool[])) < 1e-9
        y = travel(
            c, Waves(zeros(3), fill(1e4, 3), fill(2pi * 50, 3), [0, -2pi / 3, 2pi / 3]),
            t -> Bool[], Float64[], 0.02)
        v = branch(c,
            at(c, "R1"),
            y.x,
            y.z,
            inputs(
                Waves(zeros(3), fill(1e4, 3), fill(2pi * 50, 3), [
                    0, -2pi / 3, 2pi / 3]), 0.02))[1]
        @test isfinite(v) && abs(v) < 1       # the sine is back at zero, a little late because of L
    end
end

@testset "random networks with gyrators and controlled sources" begin
    q = everyposition(1:2000; kinds = ACTIVE)
    println("      ", join(
        ["$n $k"
         for (k, n) in sort!(collect(q.seen); by = last, rev = true)], ", "))
    foreach(f -> println("      ! ", f), first(q.failures, 10))
    record("E30", "2,000 networks with active parts, neither calculated nor refused",
        length(q.failures), 0)
    record("E30", "  laws of all parts, every position", q.laws, 1e-9)
    @test q.seen["made"] > 300
end

@testset "random circuits with transformers and gyrators run" begin
    report("E35", "1,000 random circuits with transformers and gyrators",
        campaign(1:1000; thyristors = true, twosided = true))
    report("E35", "the same circuits with other last digits",
        campaign(1:1000; thyristors = true, twosided = true, nudge = identity))
    # A source at its zero, and diodes that are all within a billionth of their limits: the
    # search has to try the states as they are, not only shifted to the event.
    lost = count(1:300) do k
        try
            run(randomcase(822; thyristors = true, twosided = true, nudge = k); tend = 0.005)
            return false
        catch e
            return e isa Refusal ? true : rethrow()
        end
    end
    record("E35", "one difficult circuit with 300 different last digits, refused", lost, 0)
end
