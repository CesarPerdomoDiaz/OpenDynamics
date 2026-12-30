# What cannot be solved is refused with the names of the parts and a proposal.

@testset "refused with a reason that names the parts" begin
    s, never = 0.01, t -> Bool[]
    V, none = source("V1", 1, 0; input = 1), Float64[]
    c = Network([V, switch("S1", 1, 2; gate = 1), inductor("L1", 2, 3, 1e-3),
        resistor("R1", 3, 0, 2.0)])
    e = refusal(() -> travel(c, constant(10.0), t -> [t < s], [s], 2s))
    @test says(e, "L1", "S1", "5.0 A", "0.0125 J") && e.code === :jump && e.parts == [3, 2]
    c = Network([V, resistor("R1", 1, 2, 1.0), capacitor("C1", 2, 0, 1e-3),
        switch("S1", 2, 0; gate = 1)])
    e = refusal(() -> travel(c, constant(10.0), t -> [t > s], [s], 2s))
    @test says(e, "voltage of C1", "S1", "series")
    c = Network([V, source("V2", 2, 0; input = 2), switch("S1", 1, 2; gate = 1),
        resistor("R1", 1, 0, 1.0), resistor("R2", 2, 0, 1.0)])
    e = refusal(() -> travel(c, constant(10.0, 5.0), t -> [true], none, s))
    @test says(e, "V1, V2 and S1", "loop") && e.code === :conflict
    # equal now is not equal always
    @test refusal(() -> travel(c, constant(10.0, 10.0), t -> [true], none, s)) !== nothing
    c = Network([currentsource("I1", 0, 1; input = 1), switch("S1", 1, 0; gate = 1)])
    @test says(refusal(() -> travel(c, constant(1.0), t -> [false], none, s)), "I1", "no path")
    ps = [V, capacitor("C1", 1, 0, 1e-6; x0 = 5.0)]
    e = refusal(() -> Network(ps))
    @test says(e, "V1 fixes the voltage of C1", "may change in time") && e.code === :moving
    # the same with a source that is known to be constant
    c = Network(ps; steady = [1])
    @test travel(c, constant(5.0), never, none, s).x ≈ [5.0]

    e = refusal(() -> Network([resistor("R1", 1, 0, 1.0), resistor("R2", 2, 3, 1.0),
        transformer("T1", 1, 0, 2, 3, 2.0)]))
    @test says(e, "R2 and T1", "reference") && e.code === :floating
    @test says(refusal(() -> Network([resistor("R1", 2, 0, 1.0)])), "Node 1 has no parts")
    for ps in ([resistor("R1", 1, 0, 0.0)], [capacitor("C1", 1, 0, -1.0)],
        [inductor("L1", 1, 0, NaN)], [inductor("L1", 1, 0, 1.0; x0 = Inf)],
        [diode("D1", 1, 0; r = -1.0)], [diode("D1", 1, 0; vf = -1.0)],
        [resistor("R1", 1, 0, 1.0), resistor("R1", 1, 0, 1.0)], Part[])
        @test refusal(() -> Network(ps)).code === :value
    end
    e = refusal(() -> Network([inductor("L1", 1, 0, 1.0), inductor("L2", 1, 0, 1.0)];
        coupled = [("L1", "L2") => 1.0]))
    @test says(e, "L1 and L2")
end

@testset "what no position of the valves can cure is refused at once" begin
    V, R = source("V1", 1, 0; input = 1), resistor("R1", 1, 0, 1.0)
    valve = switch("S1", 1, 0; gate = 1, r = 1.0)
    code(ps; kw...) = (
        e = refusal(() -> Network([ps; valve]; kw...)); (e.code, sort(e.parts)))
    # two sources at the same nodes, also through a transformer, and one that is shorted
    @test code([V, source("V2", 1, 0; input = 2), R]) == (:conflict, [1, 2])
    @test code([V, transformer("T1", 1, 0, 2, 0, 2.0), source("V2", 2, 0; input = 2)]) ==
          (:conflict, [1, 2, 3])
    @test code([V, transformer("T1", 1, 0, 0, 0, 2.0)]) == (:conflict, [1, 2])
    # three in a circle
    @test code([V, source("V2", 2, 1; input = 2), source("V3", 2, 0; input = 3)]) ==
          (:conflict, [1, 2, 3])
    # a current without a way, and one that a coil cannot follow
    @test says(refusal(() -> Network([V, R, currentsource("I1", 0, 2; input = 2)])), "I1", "reference")
    @test code([V, R, currentsource("I1", 0, 2; input = 2), inductor("L1", 2, 0, 1.0)]) ==
          (:moving, [3, 4])
    @test Network([V, R, currentsource("I1", 0, 2; input = 2), inductor("L1", 2, 0, 1.0)];
        steady = [2]) isa Network
    e = refusal(() -> Network([V, source("V2", 1, 0; input = 2), R]))
    @test says(e, "V1 and V2", "same voltage", "Keep one")
end

@testset "ideal transformers in parallel" begin
    # Nothing decides how two ideal ones share. Equal ones share equally, as real ones do.
    for n in (2, 3), ratio in (1.0, 2.5)

        ps = [source("V1", 1, 0; input = 1), resistor("R1", 2, 0, 2.0)]
        append!(ps, transformer("T$k", 1, 0, 2, 0, ratio) for k in 1:n)
        c = Network(ps)
        x, z = initialstates(c), initialmemory(c)
        commutate!(x, z, c, [10.0], Bool[])
        for k in 1:n
            @test branch(c, 2 + k, x, z, [10.0])[1] ≈ 10
            @test branch(c, 2 + k, x, z, [10.0])[2] ≈ 10 / ratio^2 / 2 / n rtol = 1e-9
        end
        @test lawerror(c, Position(c, Bool[])) < 1e-12
    end
    # With different ratios they are a short circuit of the source.
    e = refusal(() -> Network([source("V1", 1, 0; input = 1), resistor("R1", 2, 0, 2.0),
        transformer("T1", 1, 0, 2, 0, 1.0), transformer("T2", 1, 0, 2, 0, 2.0)]))
    @test e.code === :conflict && says(e, "T1", "T2")
end
