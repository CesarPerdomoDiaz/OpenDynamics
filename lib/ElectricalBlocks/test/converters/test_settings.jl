# Settings that change what a block is made of, and values that do not fit together.

@testset "every form of the blocks" begin
    forms = Any[]
    for valve in ("MOSFET", "IGBT", "GTO")
        push!(forms, GatedValve(; valve), HalfBridge(; valve, snubber_capacitance = 1e-8))
    end
    push!(forms, OneQuadrantChopper(quadrant = "second"),
        PositionSwitch(poles = 3, positions = 1),
        Fault(clears = "at once"), SectionedLine(ends = "coils", conductance = 1e-9),
        SectionedLine(resistance = 0.0, sections = 1), CoupledLinePair(ends = "coils"),
        CoupledLinePair(mutual_inductance = 0.0, mutual_capacitance = 0.0),
        SinglePhaseTransformer(centre_tap = true, core_resistance = 1e3),
        SinglePhaseTransformer(voltages = [1, 2, 3, 4], resistances = zeros(4),
            leakages = zeros(4), magnetising_inductance = 0.0),
        TapChangingTransformer(taps = [1.0], leakage = 0.0, resistance = 0.0),
        GateDriver(drives = "valve", dead_time = 0.0), PositionGates(7),
        ProgrammedSignal(times = [0, 1, 1], values = [1, 2, 3], period = 2))
    for kind in KINDS, (second, r) in (("diode", 0.0), ("valve", 0.01))

        push!(forms, DCConverter(; kind, second, coil_resistance = r, capacitor_resistance = r))
        push!(forms, AverageDCConverter(; kind, second, coil_resistance = r))
    end
    push!(forms, Battery(resistance = 0.0), FuelCell(one_way = false),
        Electrolyser(resistance = 0.0), Fuse(opens = "at zero"),
        RelaySwitch(poles = 2, contacts = "opening", opens = "at zero"),
        RelaySwitch(contacts = "closing", coil_resistance = 0.0),
        ControlledLoad(capacitance = 0.0, response_time = 1e-3),
        AverageBridge(phases = 1), AverageBridge(phases = 2, resistance = 0.1))
    @test all(check, forms)
end

@testset "what is refused" begin
    function reason(f)
        try
            f()
            return ""
        catch e
            return e isa Refusal ? sprint(showerror, e) : rethrow()
        end
    end
    says(f, word) = occursin(word, reason(f))
    for T in (GatedValve, HalfBridge, FullBridge, AsymmetricBridge, OneQuadrantChopper, DCConverter)
        @test says(() -> T(forward_voltage = 1.0), "MOSFET has no forward voltage")
    end
    @test says(() -> GateDriver(drives = "valve"), "dead_time")
    @test says(() -> AverageDCConverter(second = "valve", diode_voltage = 1.0), "both signs")
    @test says(() -> Battery(pair_resistances = [1.0, 2.0]), "same number")
    @test says(() -> Battery(empty_level = 0.0), "above 0")
    @test says(() -> RelaySwitch(drop_out_current = 1.0), "below")
    @test says(() -> RelaySwitch(travel_time = 1.0), "cannot be longer")
    @test says(() -> GateDriver(shortest_pulse = 1e-6), "longer than the delays")
    @test says(() -> CoupledLinePair(mutual_inductance = 1e-3), "below")
    @test says(() -> SinglePhaseTransformer(voltages = [1.0]), "2 to 6")
    @test says(() -> SinglePhaseTransformer(voltages = [1.0, 2.0, 3.0]), "one number for each")
    @test says(() -> TapChangingTransformer(taps = [1.0, 0.9]), "larger than the one before")
    @test says(() -> ProgrammedSignal(times = [0.0]), "same number")
    @test says(() -> ProgrammedSignal(times = [1.0, 0.0]), "go back")
    @test says(() -> ProgrammedSignal(period = 1e-4), "before the last point")
    @test says(() -> ProgrammedSignal(times = Float64[], values = Float64[]), "one point")
    # a breaker in a circuit file, and names that stay the same for each kind of valve
    for valve in ("MOSFET", "IGBT", "GTO")
        @test EB.measures(HalfBridge(; valve)) == EB.measures(HalfBridge())
    end
end
