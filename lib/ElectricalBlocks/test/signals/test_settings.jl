# Blocks with other settings than the standard ones, in the check that every block has to pass.

@testset "blocks with other settings" begin
    for T in (BridgeModulator, ModulationWave),
        bridge in ("two levels", "three levels", "Vienna rectifier"),
        common_mode in ("none", "harmonic", "space vector", "discontinuous",
            "discontinuous low", "discontinuous high")
        bridge == "Vienna rectifier" && startswith(common_mode, "disc") && continue
        @test check(T(; bridge, common_mode)) && check(T(; bridge, common_mode, phases = 5))
        @test check(T(; bridge, common_mode, phases = 6, stars = 2))
    end
    for sampling in ("once", "twice", "natural"),
        module_type in ("full bridge", "half bridge")

        @test check(BridgeModulator(; sampling, dead_time = 1e-6))
        @test check(ModuleModulator(; sampling, module_type, modules = 3))
    end
    for T in (MovingAverage, RmsMeasurement, HarmonicMeasurement, DistortionMeasurement,
            PowerMeasurement, SequenceMeasurement), frequency_input in (false, true),
        parts in (1, 5)
        @test check(T(; frequency_input, parts))
    end
    @test check(MovingAverage(channels = 3)) && check(PowerMeasurement(phases = 1)) &&
          check(HarmonicMeasurement(orders = [0, 1, 5]))
    for phases in ("three", "one"), filter in (false, true)

        @test check(PhaseLockedLoop(; phases, filter))
    end
    for pulses in ("6", "12"), double in (false, true), enable_input in (false, true)
        @test check(ThyristorPulses(; pulses, double, enable_input))
    end
    for inverse in (false, true)
        for T in (ClarkeTransform, ParkTransform), scale in ("amplitude", "power")

            @test check(T(; inverse, scale))
        end
        for system in ("five phases", "two stars", "six phases"),
            scale in ("amplitude", "power")

            @test check(MultiphaseTransform(; system, inverse, scale, second_turns = 3))
        end
        @test check(AxesRotation(; inverse)) && check(SymmetricalComponents(; inverse))
    end
    for method in ("forward", "backward", "trapezoid")
        @test check(SampledWrappedIntegrator(; method))
    end
    for passes in ("low", "high", "band", "all but a band")
        @test check(VariableSecondOrderFilter(; passes))
    end
    @test check(RSTController(calculation_delay = true)) &&
          check(SmithPredictor(delay_samples = 0))
    for rate_input in (false, true), calculation_delay in (false, true)

        @test check(SlidingModeController(; rate_input, calculation_delay))
    end
    for converter in ("buck", "boost", "buck-boost"), second in ("diode", "valve")

        @test check(DCConverterController(; converter, second))
    end
    @test check(ThyristorVoltageController(integral_gain = 0.0))
    @test check(RectifierController(calculation_delay = true)) &&
          check(SolarPlantController(calculation_delay = true))
    for samples in (8, 33), periods in (1, 3)

        @test check(PhasorMeasurement(; samples, periods))
    end
    for axes in ("d and q", "sequences"), begins in (0.0, 0.1)

        @test check(ImpedanceScan(; axes, begins))
    end
    for method in ("perturb and observe", "incremental conductance")
        @test check(PowerTracker(; method))
    end
    @test check(IslandingDetection(shift_gain = 0.1, largest_rate = 2.0))
    @test check(GridFormingController(inertia_constant = 0.0, virtual_resistance = 0.1,
        virtual_inductance = 1e-3, calculation_delay = true))
end
