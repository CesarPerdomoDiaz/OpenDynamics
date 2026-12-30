# What cannot be solved is refused with the names of the parts and a proposal.

@testset "refused with a reason that names the parts" begin
    s, never = 0.01, t -> Bool[]
    V, none = source("V1", 1, 0; input = 1), Float64[]
    c = Circuit([V, switch("S1", 1, 2; gate = 1), inductor("L1", 2, 3, 1e-3),
        resistor("R1", 3, 0, 2.0)])
    e = refusal(() -> travel(c, constant(10.0), t -> [t < s], [s], 2s))
    @test says(e, "L1", "S1", "5.0 A", "0.0125 J") && e.code === :jump && e.parts == [3, 2]
    c = Circuit([V, resistor("R1", 1, 2, 1.0), capacitor("C1", 2, 0, 1e-3),
        switch("S1", 2, 0; gate = 1)])
    e = refusal(() -> travel(c, constant(10.0), t -> [t > s], [s], 2s))
    @test says(e, "voltage of C1", "S1", "series")
    c = Circuit([V, source("V2", 2, 0; input = 2), switch("S1", 1, 2; gate = 1),
        resistor("R1", 1, 0, 1.0), resistor("R2", 2, 0, 1.0)])
    e = refusal(() -> travel(c, constant(10.0, 5.0), t -> [true], none, s))
    @test says(e, "V1, V2 and S1", "loop") && e.code === :conflict
    # equal now is not equal always
    @test refusal(() -> travel(c, constant(10.0, 10.0), t -> [true], none, s)) !== nothing
    c = Circuit([currentsource("I1", 0, 1; input = 1), switch("S1", 1, 0; gate = 1)])
    @test says(refusal(() -> travel(c, constant(1.0), t -> [false], none, s)), "I1", "no path")
    ps = [V, capacitor("C1", 1, 0, 1e-6; x0 = 5.0)]
    e = refusal(() -> travel(
        Circuit(ps), Waves([5.0], [1.0], [1.0], [0.0]), never, none, s))
    @test says(e, "V1 and C1", "changes in time") && e.code === :moving
    # the same with a source that is known to be constant
    c = Circuit(ps; steady = [1])
    @test travel(c, constant(5.0), never, none, s).x ≈ [5.0]

    e = refusal(() -> Circuit([resistor("R1", 1, 0, 1.0), resistor("R2", 2, 3, 1.0),
        transformer("T1", 1, 0, 2, 3, 2.0)]))
    @test says(e, "R2 and T1", "reference") && e.code === :floating
    @test says(refusal(() -> Circuit([resistor("R1", 2, 0, 1.0)])), "Node 1 has no parts")
    for ps in ([resistor("R1", 1, 0, 0.0)], [capacitor("C1", 1, 0, -1.0)],
        [inductor("L1", 1, 0, NaN)], [inductor("L1", 1, 0, 1.0; x0 = Inf)],
        [diode("D1", 1, 0; r = -1.0)], [diode("D1", 1, 0; vf = -1.0)],
        [resistor("R1", 1, 0, 1.0), resistor("R1", 1, 0, 1.0)], Part[])
        @test refusal(() -> Circuit(ps)).code === :value
    end
    e = refusal(() -> Circuit([inductor("L1", 1, 0, 1.0), inductor("L2", 1, 0, 1.0)];
        coupled = [("L1", "L2") => 1.0]))
    @test says(e, "L1 and L2")
end
