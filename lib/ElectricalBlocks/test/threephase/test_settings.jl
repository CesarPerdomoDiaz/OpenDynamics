# Choices that change terminals, inputs or the kind of parts pass the test for simulators, and what
# does not fit is refused.

@testset "choices" begin
    for b in (ThreePhaseMeter(neutral = false),
        ThreePhaseLoad(connection = "delta", resistance = [1.0, 0.0, 2.0], inductance = [0.0]),
        ThreePhaseBreaker(poles = "one by one", resistance = 0.1),
        ThreePhaseFault(phases = "ab", earth = false),
        ThreePhaseFault(phases = "c", clears = "at once", earth_resistance = 1.0),
        ThreePhaseFault(earth = false),
        ThreePhaseVariableLoad(connection = "delta", powers = "one by one", kind = "constant current"),
        PhaseShiftingTransformer(connection1 = "delta", neutral2 = true, shift = -2.0),
        MulticonductorLine(resistance = [1e-4;;], inductance = [1e-6;;], capacitance = [0.0;;]),
        ThreeLevelBridge(kind = "valves to the middle", valve = "IGBT", snubber_capacitance = 1e-8),
        ModularArm(module_type = "full bridge", modules = 2, forward_voltage = 1.0),
        AverageRectifier(valves = "diodes"),
        ThreePhaseTransformer(connection1 = "zigzag", connection2 = "star", clock = 5,
        zero_magnetising_inductance = 1.0))
        @test check(b)
    end
end

@testset "refusals" begin
    says(f, text) = (e = try
            f()
        catch e
            e
        end;
        e isa Refusal && occursin(text, sprint(showerror, e)))
    @test says(() -> ThreePhaseTransformer(clock = 0), "clock number 0. It has to be odd")
    @test says(() -> ThreePhaseTransformer(connection1 = "star", clock = 3), "even")
    @test says(
        () -> ThreePhaseTransformer(connection2 = "delta", clock = 0, resistance1 = 0.0,
            leakage1 = 0.0, resistance2 = 0.0, leakage2 = 0.0),
        "delta")
    @test says(() -> ThreePhaseFault(phases = "a", earth = false), "needs \"earth\"")
    @test says(() -> ThreePhaseImpedance(zero_resistance = 0.01), "zero_resistance")
    @test says(() -> ThreePhaseLine(zero_capacitance = 1e-6), "zero_capacitance")
    @test says(() -> ThreePhaseLoad(resistance = [1.0, 2.0]), "one number for all phases or three")
    @test says(() -> ThreePhaseRLC(resistance = [0.0], inductance = [0.0]), "above 0")
    @test says(() -> ThreePhaseRatedLoad(active_power = [0.0], inductive_power = [0.0]), "above 0")
    @test says(() -> HarmonicFilter(order = 1.0), "above 1")
    @test says(() -> ThreeWindingTransformer(clock3 = 0), "clock number 0. It has to be odd")
    @test says(
        () -> ThreeWindingTransformer(connection2 = "delta", clock2 = 1, resistance2 = 0.0,
            leakage2 = 0.0, resistance3 = 0.0, leakage3 = 0.0), "only one can be without")
    @test says(() -> CoupledWindings(resistances = [1.0]), "1 rows and 1 columns")
    @test says(
        () -> CoupledWindings(inductance = [1.0 1.0; 1.0 1.0], resistances = [
            0.0, 0.0]), "too closely")
    @test says(
        () -> CoupledWindings(inductance = [1.0 0.5; 0.4 1.0], resistances = [
            0.0, 0.0]), "symmetric")
    lines(; more...) = MulticonductorLine(; resistance = [1.0 0.0; 0.0 1.0],
        inductance = [1.0 0.5; 0.5 1.0], capacitance = [1.0 -0.5; -0.5 1.0], more...)
    @test check(lines())
    @test says(() -> lines(resistance = [1.0 2.0; 2.0 1.0]), "gain power")
    @test says(() -> lines(capacitance = [1.0 0.5; 0.5 1.0]), "does not belong")
    @test says(() -> ThreeLevelBridge(kind = "valves to the middle", valve = "GTO"), "diodes beside")
    @test says(() -> ThreePhaseBridge(forward_voltage = 1.0), "MOSFET")
    @test says(() -> HarmonicFilter(kind = "C-type", quality = 1.0), "at least 2")
end
