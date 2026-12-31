# Roadmap: an open electrical library

**Goal.** A free library for simulating electrical machines, power converters, grids and electronics in Julia, as broad as the commercial libraries engineers use today. Anyone can read its equations, change them and add blocks. The library is a package of its own, so that other block-diagram simulators in Julia can use it as well. Other libraries can follow on the same base.

**Yardstick.** The blocks of Simscape Electrical R2026b, [compared one by one](003-coverage.md) with ours.
<!-- coverage:summary -->
**360 of its 435 blocks are covered today.** We have 22 more in a simpler form, and 13 can be put together from existing blocks. Another 3 are finished in the library package and wait for their place in the program.
<!-- /coverage:summary -->

Written on 30 December 2026. It replaces the limits of the [first development plan](004-first-plan.md), which left out switching converters and three-phase transients.

## Stages

<!-- coverage:stages -->
| Stage |  | Blocks | Covered | In a simpler form | Needs stage | Covered when finished |
|--:|---|--:|--:|--:|---|--:|
| 1 | [Circuit solver](#stage-1-circuit-solver) | 22 | 18 | 0 | – | 52 of 435 |
| 2 | [Signals and control](#stage-2-signals-and-control) | 60 | 59 | 0 | – | 112 of 435 |
| 3 | [Power electronics](#stage-3-power-electronics) | 63 | 55 | 2 | 1, 2 | 175 of 435 |
| 4 | [Three-phase networks and converters](#stage-4-three-phase-networks-and-converters) | 57 | 44 | 2 | 3 | 232 of 435 |
| 5 | [Machines and drives](#stage-5-machines-and-drives) | 63 | 52 | 10 | 4 | 295 of 435 |
| 6 | [Power stations and grids](#stage-6-power-stations-and-grids) | 49 | 43 | 5 | 2; 4 for single-phase faults | 344 of 435 |
| 7 | [Heat, magnetism and motion](#stage-7-heat-magnetism-and-motion) | 30 | 21 | 2 | 1 | 374 of 435 |
| 8 | [Electronics](#stage-8-electronics) | 60 | 38 | 1 | 1 | 434 of 435 |
<!-- /coverage:stages -->

The order follows what depends on what. Stages 2, 5 and 6 begin with blocks that need no circuit: signals, control, and machines whose inputs are voltages. Stages 3 and 4 begin when a circuit can be one block. Heat and motion in stage 7 need only the parts that circuits have already; magnetism and stage 8 wait for nonlinear ones. A stage is finished when its blocks are covered and its checks pass. [Every block and its stage](#every-block-and-its-stage) is listed at the end.

## Design

**1. Few parts in the engine, many blocks in the library.** The engine knows about fifteen circuit parts: resistor, capacitor, inductor, coupled windings, ideal transformer, sources, controlled sources, switch, diode, thyristor, sensors, and parts given by a formula or a table. Every other circuit block, from a relay to a three-level inverter, is a list of such parts with its own symbol, parameters and help. The difficult code stays small, and add-on packages can bring circuit blocks too.

**2. One solver.** A circuit becomes ordinary differential equations, one set for each position of its switches. Open means open, closed may mean no resistance, and the moment of switching is found exactly. A [study](../studies/switching/README.md) tried this on converters with known answers and on 4,000 random circuits before it was chosen.

**3. One network, several kinds of wire.** Heat, magnetic flux and linear motion follow the same two laws as current and voltage. The circuit solver can therefore serve them as well, each with its own units and colour. Wires of different kinds cannot be joined.

**4. The balanced three-phase network stays.** It describes a symmetrical grid with values that are constant in steady state, which keeps long studies fast. Stage 4 adds a second kind in which every phase is a wire of its own, and a link between the two.

**5. The library is a package of its own.** `lib/ElectricalBlocks` (a working title) needs nothing else from this repository. Its blocks are plain functions for inputs, outputs, states and events, which every block-diagram simulator has. Where there are no physical wires, a whole circuit is one ordinary block. The [interface](005-library-interface.md) is described separately.

## When a block counts as covered

1. Its result agrees with one obtained another way. In this order of preference: an exact solution or textbook formula, a published test case, an open simulator, the same physics programmed separately in another form. The open simulators are ngspice for circuits and PowerSimulationsDynamics for power stations.
2. Its energy balance closes, if it handles power.
3. It has a symbol, units, limits for its parameters, plausible default values, and help that names the source of its equations.
4. An example or a test shows it at work together with other blocks.
5. It is part of the library package and works through its [plain interface](005-library-interface.md), with the same result as in OpenDynamics Studio.

**Independent work.** Equations come from textbooks, standards and papers. Nothing is taken from proprietary software: no code, texts, symbols or default values. Proprietary simulators are not used to develop or check this library.

## How the work is done

- `main` always works. Every piece of work has a branch `electrical/…` and comes back through a pull request, after a review and after all tests have passed on Windows, Linux and macOS.
- Stages are worked on side by side where they do not depend on each other. Each has its own folder in the package, so they do not get in each other's way. A finished block of the package appears in the program by itself.
- A pull request brings its tests, its help and the updated documents. `docs/make_coverage.py` keeps the numbers here, in the README and in the comparison in step with one list.
- Decisions that shape the design go into [the decisions](001-decisions.md), with what would change them.
- Releases are decided separately. Good moments are after stages 3, 5 and 8.

## Stage 1: Circuit solver

Switches, diodes and nonlinear parts become parts of a circuit. **Done so far:** the package [ElectricalBlocks](../../lib/ElectricalBlocks/README.md) with the circuit core and the thyristor, circuits as one signal block with settings and text files, and the comparison with ngspice in the automatic tests. Gyrators and controlled sources work inside loops, and small circuits keep their accuracy beside large ones. The adapter for OpenDynamics Studio takes all blocks, and circuits can be drawn. Parts whose value is a signal and parts with a curved law are next.

<!-- coverage:done-1 -->
**Done so far:** 18 of 22 blocks are covered. Types: `OpenEnd`, `Potentiometer`, `Varistor`, `CoupledInductors`, `CoupledWindings`, `IdealDiode`, `IdealSwitch`, `PolynomialCurrentSource`, `PolynomialVoltageSource`, `CurrentControlledSwitch`, `VoltageControlledSwitch`.
<!-- /coverage:done-1 -->

| Work | |
|---|---|
| Library package | `lib/ElectricalBlocks` with the circuit core: the method of the study, with the thyristor added. Tested alone, on Julia 1.10 and the current version |
| Interface | Signal blocks, circuits as one block, settings, and a minimal simulator for the tests |
| Link to the engine | The adapter for OpenDynamics Studio. Equations that change during a run, separately for runs in parallel. All gates of a circuit are read at the same instant. Stored currents and voltages may be put back on their constraint. Thousands of switchings are counted, not listed one by one. Short conduction between two looks at a diode is not missed |
| More parts | Diode, switch, coupled windings, ideal transformer, controlled sources, resistors, coils and capacitors with a value set by a signal, a formula or a table |
| Smooth laws | The network is solved by Newton's method in each evaluation, so a nonlinear part no longer needs a capacitor beside it |
| Blocks made of parts | For the library and for add-on packages, with a guide. Circuits as text files |
| Reference | ngspice runs in the automatic tests on all three systems |

| Check | Limit |
|---|---|
| The converters and rectifiers of the study, now in the program itself | 10⁻⁶ |
| 4,000 random circuits, including the five the study could not solve | each one solved, or refused with a reason that names the parts |
| Diodes, saturating coils and controlled sources against ngspice | 10⁻⁵ |
| Every circuit of these checks as one signal block, without the Studio | same result within 10⁻⁹ |
| Energy balance of every case | 10⁻⁹ |
| Three-phase inverter with 6 switches and 6 diodes at 10 kHz, 0.1 s | below 1 s |
| All circuits of today | same results, not slower to compile or run |

## Stage 2: Signals and control

Pulse generators for two and three levels and for several phases, transforms between phase and rotating quantities, filters, latches and counters, measurements such as RMS value, harmonics, distortion and phase-locked loops, and further controllers.

<!-- coverage:done-2 -->
**Done so far:** 59 of 60 blocks are covered. Types: `SampleAndHold`, `RSTController`, `SmithPredictor`, `VariableLowPass`, `SampledLowPass`, `VariableSecondOrderFilter`, `MovingAverage`, `ChangeDetector`, `Counter`, `SetResetFlipFlop`, `ProgrammedThreePhase`, `ThreePhaseSine`, `StairGenerator`, `AdaptiveController`, `SlidingModeController`, `HarmonicMeasurement`, `WrappedIntegrator`, `SampledWrappedIntegrator`, `Monostable`, `OnOffDelay`, `ShiftRegister`, `ClarkeTransform`, `ParkTransform`, `AxesRotation`, `MultiphaseTransform`, `SymmetricalComponents`, `PowerMeasurement`, `InstantaneousPower`, `RmsMeasurement`, `SequenceMeasurement`, `PhaseLockedLoop`, `DistortionMeasurement`, `PulseWidthModulator`, `ModuleModulator`, `BridgeModulator`, `ModulationWave`, `ThyristorPulses`.
<!-- /coverage:done-2 -->

**In the engine:** events that are known in advance. A pulse generator knows when its next edge comes and says so, and the solver stops there. Looking for the edge afterwards could miss a narrow pulse.

**Checks:** every edge within 10⁻¹² s, down to pulses of a thousandth of the period. Spectra against the published series for pulse-width modulation. RMS value and distortion of sine, square and triangle waves against their exact values. Transforms that return to where they started.

## Stage 3: Power electronics

Switches, breakers with and without arc, relays and fuses; thyristor, GTO, IGBT and MOSFET as ideal valves; buck, boost, buck-boost, choppers and H-bridges with their averaged twins; battery, solar cell, supercapacitor, fuel cell and electrolyser with real terminals; the DC machine in a circuit; single-phase lines and transformers, with saturation.

<!-- coverage:done-3 -->
**Done so far:** 55 of 63 blocks are covered, and 2 more are there in a simpler form. Another 1 are finished in the package. Types: `DCBusbar`, `DCMotor`, `PulseWidthModulator`, `VoltageSource`, `ControlledLoad`, `Supercapacitor`, `IncandescentLamp`, `SectionedLine`, `CoupledLinePair`, `SinglePhaseTransformer`, `TapChangingTransformer`, `CurrentLimiter`, `GateDriver`, `GatedValve`, `HalfBridge`, `IdealThyristor`, `AverageDCConverter`, `AverageBridge`, `DCConverter`, `FullBridge`, `OneQuadrantChopper`, `AsymmetricBridge`, `PowerSensor`, `ProgrammedSignal`, `Battery`, `TableBattery`, `SolarArray`, `FuelCell`, `SupplyRail`, `CurrentSource`, `Electrolyser`, `Breaker`, `PositionSwitch`, `Fuse`, `RelaySwitch`, `Fault`, `DCConverterController`.
<!-- /coverage:done-3 -->

**In the engine:** plots that show ripple honestly. Where the signal is faster than the plot, a band from the smallest to the largest value is drawn instead of a slow wave that does not exist.

**Checks:** voltage ratio and ripple of each converter against its exact solution, with continuous and interrupted current. Averaged against switching model. Controlled rectifier against the cosine formula. Inrush current of a saturated transformer against ngspice. The DC machine in a circuit against the present one.

## Stage 4: Three-phase networks and converters

A three-phase wire with a conductor per phase, neutral points, coupled lines, transformers with their vector groups, breakers, all kinds of faults, sensors, two-level, three-level and modular multilevel converters, diode and thyristor rectifiers.

<!-- coverage:done-4 -->
**Done so far:** 44 of 57 blocks are covered, and 2 more are there in a simpler form. Another 1 are finished in the package. Types: `WiredCable`, `ThreePhaseVariableLoad`, `HarmonicFilter`, `ThreePhaseLine`, `ThreePhaseImpedance`, `MulticonductorLine`, `ThreePhaseLoad`, `ThreePhaseRatedLoad`, `ThreePhaseRLC`, `ThreePhaseTransformer`, `EarthingTransformer`, `PhaseShiftingTransformer`, `ThreeWindingTransformer`, `AverageBridge`, `AverageRectifier`, `ThreePhaseBridge`, `ModularArm`, `ModularLeg`, `ModularConverter`, `DiodeRectifier`, `ThyristorBridge`, `ThreeLevelBridge`, `ViennaRectifier`, `ThreePhaseMeter`, `PowerMeasurement`, `InstantaneousPower`, `ThreePhaseSine`, `ThreePhaseVoltageSource`, `ProgrammedThreePhase`, `ThreePhaseCurrentSource`, `ThreePhaseBreaker`, `PositionSwitch`, `ThreePhaseSwitch`, `ThreePhaseFault`, `CycloconverterController`, `RectifierController`, `ThyristorVoltageController`.
<!-- /coverage:done-4 -->

**Checks:** single-phase, two-phase and three-phase faults against symmetrical components. Phase shift of every vector group. Harmonics of 6-pulse and 12-pulse rectifiers and of two-level and three-level inverters against their formulas. A balanced system must agree with the present network within 10⁻⁶.

## Stage 5: Machines and drives

Saturation, iron loss and measured flux tables for the present machines; brushless DC, switched reluctance, stepper, single-phase and multi-phase machines; encoders and resolvers; six-step, hysteresis, direct-torque and voltage-frequency control, and field-oriented control of machines with a field winding.

<!-- coverage:done-5 -->
**Done so far:** 52 of 63 blocks are covered, and 10 more are there in a simpler form. Types: `InductionMachine`, `InductionMotor`, `MachineMeasurement`, `SlipMeasurement`, `InductionTableMachine`, `SinglePhaseInductionMotor`, `ServoPulseDecoder`, `DCMotor`, `SpeedController`, `DCCurrentController`, `PermanentMagnetMachine`, `PermanentMagnetMotor`, `BrushlessMachine`, `BrushlessMotor`, `PermanentMagnetTableMachine`, `HybridExcitationMachine`, `SynchronousReluctanceMachine`, `StepperMotor`, `StepperMotorDriver`, `StepperDriver`, `SwitchedReluctanceMotor`, `SwitchedReluctanceMachine`, `SynchronousTableMachine`, `SynchronousMachine`, `IncrementalEncoder`, `HallSensors`, `InductivePositionSensor`, `Resolver`, `SixStepCommutation`, `BrushlessCurrentController`, `PulseWidthModulator`, `DCVoltageController`, `HysteresisControl`, `InductionControl`, `CurrentController`, `ScalarControl`, `DirectTorqueControl`, `SinglePhaseTorqueControl`, `DirectTorqueVectorControl`, `SinglePhaseInductionControl`, `RotorFluxObserver`, `ResolverConverter`, `QuadratureDecoder`, `SynchronousControl`, `CurrentReference`, `TorqueEstimator`, `VoltageLimiter`, `FieldCurrentController`, `FieldCurrentReference`, `FieldWindingControl`, `ReluctanceCommutation`, `ReluctanceCurrentController`, `ReluctancePulses`, `ReluctanceHysteresisControl`.
<!-- /coverage:done-5 -->

**Checks:** every machine in two separately written forms, in phase and in rotating quantities, within 10⁻⁶. Torque equal to the change of magnetic energy with position. No-load and locked-rotor points of machines with published data, where such data can be used.

## Stage 6: Power stations and grids

Synchronous machine models used in grid studies, exciters, stabilisers and governors, load flow and a start from its solution, long lines on which waves travel, phasor measurement, impedance scans and solar plant control.

<!-- coverage:done-6 -->
**Done so far:** 43 of 49 blocks are covered, and 5 more are there in a simpler form. Types: `DroopGenerator`, `MechanicalPower`, `SalientPoleMachine`, `TransientMachine`, `RoundRotorMachine`, `GridMachineMeter`, `FieldWindingScale`, `SaturableMachine`, `RoundRotorMachines`, `OverheadLine`, `TravellingWaveLine`, `LoadFlowSource`, `PhasorMeasurement`, `ImpedanceScan`, `SolarPlantController`, `SteamGovernor`, `ACExciter`, `ACExciterSelfFed`, `ACExciterControlled`, `ACExciterTerminalFed`, `ACExciterFieldCurrent`, `ACExciterPID`, `ACExciterPowerStage`, `ACExciterPaths`, `DCExciter`, `DCExciterPID`, `StaticExciter`, `StaticExciterCompound`, `StaticExciterFieldVoltage`, `SourceControlledExciter`, `StaticExciterPaths`, `StaticExciterFeedforward`, `StaticExciterReference`, `StaticExciterFieldCurrent`, `StaticExciterDifferential`, `StaticExciterStages`, `SpeedStabiliser`, `DualStabiliser`, `LoadController`, `SteamTurbineGovernor`, `HydroGovernor`.
<!-- /coverage:done-6 -->

**In the engine:** an exact delay, because a wave takes time to travel along a line. The present continuous delay is an approximation.

**Checks:** one machine on a stiff grid and the nine-bus system against PowerSimulationsDynamics. Load flow against published solutions of the IEEE 9-bus and 14-bus systems. The longest fault a generator survives against the equal-area rule.

**Open:** the exciters follow open descriptions of IEEE Std 421.5, which each block names. Nobody has compared them with the standard itself yet, and for some types there is no open description.

## Stage 7: Heat, magnetism and motion

Thermal parts and optional heat terminals on parts that lose power, magnetic circuits with saturation, solenoids and piezo actuators, linear machines, and sensors for temperature, strain, pressure and acceleration.

<!-- coverage:done-7 -->
**Done so far:** 21 of 30 blocks are covered, and 2 more are there in a simpler form. Types: `MagnetRotor`, `LinearActuator`, `RotaryActuator`, `PiezoBender`, `PiezoStack`, `PiezoRotor`, `Solenoid`, `LinearMotor`, `EddyCurrents`, `Winding`, `CauerLadder`, `FosterLadder`, `HeatSink`, `HeatingResistor`, `Accelerometer`, `RateGyro`, `ProximitySensor`, `PeltierElement`, `PressureTransducer`, `StrainBridge`, `Thermocouple`.
<!-- /coverage:done-7 -->

**Checks:** heat flow through layers against the exact solution. Force of a solenoid equal to the change of magnetic energy with position. Thermocouples against the public reference tables.

## Stage 8: Electronics

Bipolar, field-effect and insulated-gate transistors with their stored charges, operational amplifiers, logic and timers, light-emitting and photodiodes, and the usual sources and parts of circuit simulators.

<!-- coverage:done-8 -->
**Done so far:** 38 of 60 blocks are covered, and 1 more are there in a simpler form. Another 1 are finished in the package. Types: `Comparator`, `AnalogMultiplier`, `VoltageControlledOscillator`, `OperationalAmplifier`, `TransconductanceAmplifier`, `PushPullOutput`, `ThresholdTimer`, `LogicGate`, `LogicMemory`, `Crystal`, `ScatteringNetwork`, `Optocoupler`, `GateThyristor`, `LightEmittingDiode`, `Photodiode`, `TemperatureResistor`, `WaveVoltageSource`, `WaveCurrentSource`, `ExponentialDiode`.
<!-- /coverage:done-8 -->

**In the engine:** an implicit solver that uses the sparse structure of larger circuits, and a start from the operating point.

**Checks:** curves and switching of every device against ngspice. Filters, oscillators and amplifiers against their formulas.

## Risks

| Risk | What we do |
|---|---|
| The library serves one simulator well and the others badly | The interface holds only what all have in common. Every block is tested through it, without the Studio |
| A circuit with very many switches has too many positions | A position is worked out when it first occurs and then kept. Modular converters get a compact model of an arm |
| Very fast parts slow the solver down | Ideal parts are the default, the implicit solver takes over, and the message names the part |
| Hundreds of blocks hide the few that are needed | Sub-groups in the library, search, and an example for every group |
| A block looks right and is wrong | No block counts without an independent result, and every change is reviewed before it reaches `main` |
| A standard or data sheet is not accessible or may not be copied | Only equations are used and the source is named. Without a source, the block waits |

## What needs other people

1. One instructor and a few students do Lab 3 without help while someone watches. Nobody has used the labs yet, and their durations are estimates.
2. Someone who works on Linux or macOS uses the program for a day and reports.
3. People try whether the diagram and its checks help them to find a wrong change that an agent has made.
4. The battery and supercapacitor models are compared with measurements. The tool for it, *Fit to a measurement*, exists; the measurements do not.

## Every block and its stage

<!-- coverage:assignment -->
**1 · Circuit solver.** *Connections:* Floating Reference, Open Circuit. *Basic:* Nonlinear Inductor, Potentiometer, Variable Capacitor, Variable Inductor, Varistor. *Transformers:* Mutual Inductor, Three-Winding Mutual Inductor. *Semiconductors:* Diode, Ideal Semiconductor Switch. *Switches, breakers and relays:* SPST Switch. *SPICE and cosimulation:* PCCCS, PCCCS2, PCCVS, PCCVS2, PVCCS, PVCCS2, PVCVS, PVCVS2, Current-Controlled Switch, Voltage-Controlled Switch.

**2 · Signals and control.** *Sensors:* PS Sensor. *General Control:* Signal Sample and Hold, RST Controller, Smith Predictor Controller, Low-Pass Filter (Variable Time Constant, Discrete or Continuous), Variable-Frequency Second-Order Filter, Moving Average, Change Detector, Counter, Set-Reset Flip-Flop, Programmable Signal Generator (Three-Phase), Sine Wave Generator (Three-Phase), Stair Generator, Model Reference Adaptive Controller, Sliding Mode Controller, Fourier Analysis, Integrator with Wrapped State (Discrete or Continuous), Monostable Flip-Flop, Moving Average (Variable Frequency), On-Off Delay, Serial-In Parallel-Out Shift Register. *Mathematical Transforms:* Clarke Transform, Inverse Clarke Transform, Park Transform, Inverse Park Transform, Clarke to Park Angle Transform, Park to Clarke Angle Transform, Coordinate Transform (Five-Phase), Decoupled Transform (Six-Phase, Dual-Star), Decoupled Transform (Six-Phase, Symmetrical), Inverse Coordinate Transform (Five-Phase), Inverse Decoupled Transform (Six-Phase, Dual-Star), Inverse Decoupled Transform (Six-Phase, Symmetrical), Inverse Symmetrical-Components Transform, Symmetrical-Components Transform. *Measurements:* Power Measurement (Three-Phase), Power Measurement (Three-Phase, Instantaneous), Power Measurement, RMS Measurement, Sequence Analyzer, Sinusoidal Measurement (PLL), Sinusoidal Measurement (PLL, Three-Phase), Total Harmonic Distortion. *Pulse Width Modulation:* PWM Generator, PWM Generator (Multilevel), PWM Generator (Four-phase, Two-level), PWM Generator (Five-phase, Two-level), PWM Generator (Three-phase, Three-level), PWM Generator (Three-phase, Two-level), PWM Generator (Vienna Rectifier), PWM Gate Signal Generator (Three-phase, Three-level), PWM Gate Signal Generator (Three-phase, Two-level), PWM Gate Signal Generator (Four-phase, Two-level), PWM Gate Signal Generator (Five-phase, Two-level), PWM Timing and Waveform Generator (Three-phase, Three-level), PWM Timing and Waveform Generator (Three-phase, Two-level), PWM Timing and Waveform Generator (Four-phase, Two-level), PWM Timing and Waveform Generator (Five-phase, Two-level), Thyristor 6-Pulse Generator, Thyristor 12-Pulse Generator.

**3 · Power electronics.** *Connections:* Busbar (DC). *Brushed Motors:* DC Motor, Shunt Motor. *General Circuits:* Controlled PWM Voltage. *Basic:* Constant Power Load, Dynamic Load, Supercapacitor, Constant Current Load, Incandescent Lamp. *Lines:* DC Cable, Transmission Line, Coupled Lines (Pair). *Transformers:* Center-Tapped Transformer, Nonlinear Transformer, Tap-Changing Transformer, Three-Winding Nonlinear Transformer. *Semiconductors:* Current Limiter, Gate Driver, GTO, Half-Bridge Driver, Half-Bridge (Ideal, Switching), IGBT (Ideal, Switching), MOSFET (Ideal, Switching), Semiconductor Switch Selector, Thyristor (Piecewise Linear). *Converters:* Average-Value DC-DC Converter, Average-Value Chopper, Bidirectional DC-DC Converter, DC-DC Converter, Four-Quadrant Chopper, Average-Value Voltage Source Converter, Boost Converter, Buck Converter, Buck-Boost Converter, H-Bridge, One-Quadrant Chopper, Two-Quadrant Chopper, Four-Pulse Gate Multiplexer, Two-Pulse Gate Multiplexer. *Sensors:* Power Sensor. *Sources:* Programmable Voltage Source, Battery, Battery (Table-Based), Solar Cell, Fuel Cell, Positive Supply Rail, Negative Supply Rail, Piecewise Linear Voltage Source, Piecewise Linear Current Source, Pulse Voltage Source, Pulse Current Source, Electrolyzer. *Switches, breakers and relays:* Circuit Breaker, Circuit Breaker (with arc), DPDT Switch, DPST Switch, Fuse, SPDT Switch, SPMT Switch, SPDT Relay, SPST Relay. *Utilities:* Fault. *Converter Control:* DC-DC Voltage Controller.

**4 · Three-phase networks and converters.** *Connections:* Cable and Connectors, Busbar, Delta Reference (Three-Phase), Floating Neutral (Three-Phase), Grounded Neutral (Three-Phase), Neutral Port (Three-Phase), Open Circuit (Three-Phase), Phase Permute, Phase Splitter. *Basic:* Constant Power Load (Three-Phase), Dynamic Load (Three-Phase), Constant Current Load (Three-Phase), Passive Harmonic Filter (Three-Phase). *Lines:* AC Cable (Three-Phase), Transmission Line (Three-Phase), Coupled Lines (Three-Phase), Multiphase Coupled Lines. *RLC Assemblies:* Delta-Connected Load, Wye-Connected Load, Delta-Connected Variable Load, Wye-Connected Variable Load, Wye-Connected Variable Load (lagging), RLC (Three-Phase). *Transformers:* Two-Winding Transformer (Three-Phase), Earthing Transformer, Phase-Shifting Transformer, Three-Winding Transformer (Three-Phase), Zigzag-Delta-Wye Transformer. *Converters:* AC-DC Converter (Three-Phase), Average-Value Rectifier (Three-Phase), Converter (Three-Phase), Modular Multilevel Converter Arm, Modular Multilevel Converter Leg, Modular Multilevel Converter (Three-Phase), Rectifier (Three-Phase), Three-Level Converter (Three-Phase), Six-Pulse Gate Multiplexer, Eight-Pulse Gate Multiplexer, Twelve-Pulse Gate Multiplexer. *Sensors:* Current Sensor (Three-Phase), Power Sensor (Three-Phase), Current and Voltage Sensor (Three-Phase), Line Voltage Sensor (Three-Phase), Phase Voltage Sensor (Three-Phase). *Sources:* Voltage Source (Three-Phase), Programmable Voltage Source (Three-Phase), Controlled Voltage Source (Three-Phase), Controlled Current Source (Three-Phase), Current Source (Three-Phase). *Switches, breakers and relays:* Circuit Breaker (Three Phase), SPDT Switch (Three-Phase), SPST Switch (Three-Phase). *Utilities:* Fault (Three-Phase). *DQ0 Components:* Dynamic Load (Three-Phase, DQ0). *Converter Control:* Bridge Cycloconverter Voltage Controller (Three-Phase), PFC Rectifier Controller (Three-Phase), Thyristor Rectifier Voltage Controller (Three-Phase).

**5 · Machines and drives.** *Asynchronous:* Induction Machine Squirrel Cage, Induction Machine Wound Rotor, Induction Machine Measurement, FEM-Parameterized Induction Machine (Squirrel Cage), FEM-Parameterized Induction Machine (Wound Rotor), Induction Machine (Single-Phase). *Brushed Motors:* RC Servo, Compound Motor, Universal Motor. *Permanent Magnet:* PMSM, BLDC, FEM-Parameterized PMSM, Hybrid Excitation PMSM, PMSM (Single-Phase), PMSM (Four-Phase), PMSM (Five-Phase), PMSM (Six-Phase, Symmetrical), PMSM (Dual-Star). *Reluctance and Stepper:* Synchronous Reluctance Machine, Stepper Motor, Stepper Motor Driver, Switched Reluctance Machine, Switched Reluctance Machine (Multi-Phase), Unipolar Stepper Motor, Unipolar Stepper Motor Driver. *Synchronous:* FEM-Parameterized Synchronous Machine, Synchronous Machine (Six-Phase). *Encoders and Transducers:* Incremental Shaft Encoder, Hall-Effect Rotary Encoder, Inductive Rotor Position Sensor, Resolver. *DQ0 Components:* Hybrid Excitation PMSM (DQ0). *BLDC Control:* BLDC Commutation Logic, BLDC Current Controller, BLDC Current Controller with PWM Generation. *General Machine Control:* Velocity Controller, DC Current Controller, DC Voltage Controller, Hysteresis Current Controller (Three-Phase). *Induction Machine Control:* Induction Machine Field-Oriented Control, Induction Machine Current Controller, Induction Machine Scalar Control, Induction Machine Direct Torque Control, Induction Machine Direct Torque Control (Single-Phase), Induction Machine Direct Torque Control with Space Vector Modulator, Induction Machine Field-Oriented Control (Single-Phase). *Observers:* Induction Machine Flux Observer, Resolver-to-Digital Converter, Quadrature Shaft Decoder. *PMSM Control:* PMSM Field-Oriented Control, PMSM Current Controller, PMSM Current Controller with Pre-Control, PMSM Current Reference Generator, PMSM Field-Weakening Controller, PMSM Torque Estimator. *Protection:* d-q Voltage Limiter. *SM Control:* SM Current Controller, SM Current Reference Generator, SM Field-Oriented Control. *SRM Control:* SRM Commutation Logic, SRM Current Controller, SRM Current Controller with PWM Generation, SRM Hysteresis Current Controller.

**6 · Power stations and grids.** *System-Level Modeling:* Simplified Generator. *Mechanical:* Machine Mechanical Power. *Synchronous:* Synchronous Machine Salient Pole, Synchronous Machine Model 1.0, Synchronous Machine Round Rotor, Synchronous Machine GENROU, Synchronous Machine Measurement, Simplified Synchronous Machine Measurement, Synchronous Machine Field Circuit, Synchronous Machine GENTPJ, Synchronous Machine GENQEC, Vectorized Synchronous Machine GENROU. *Lines:* Frequency-Dependent Overhead Line (Three-Phase), Multiphase Distributed Parameter Line. *Sources:* Load Flow Source. *Measurements:* Phasor Measurement Unit (PMU, Three-Phase). *Renewables Control:* Impedance Scan (Three-Phase), Solar PV Controller (Three-Phase). *SM Control:* SM Governor with Droop, SM AC1C, SM AC2C, SM AC3C, SM AC4C, SM AC5C, SM AC6C, SM AC7C, SM AC8C, SM AC9C, SM AC10C, SM AC11C, SM DC1C, SM DC2C, SM DC4C, SM ST1C, SM ST2C, SM ST3C, SM ST4C, SM ST5C, SM ST6C, SM ST7C, SM ST8C, SM ST9C, SM ST10C, SM PSS1A, SM PSS2C, SM PSS7C. *Turbine-Governors Control:* Controller LCFB1, Governor Type 1, Governor Type 3.

**7 · Heat, magnetism and motion.** *System-Level Modeling:* Magnetic Rotor, Rotating Air Gap. *Mechatronic Actuators:* FEM-Parameterized Linear Actuator, FEM-Parameterized Rotary Actuator, Generic Linear Actuator, Generic Rotary Actuator, Piezo Bender, Piezo Linear Actuator, Piezo Rotary Actuator, Piezo Stack, Solenoid. *Permanent Magnet:* PMLSM. *Basic:* Eddy Current, Magnetic Core, Nonlinear Reluctance, Winding. *Thermal:* Cauer Thermal Model, Foster Thermal Model, Heatsink, Thermal Resistor. *Sensors:* Accelerometer, Gyro, Proximity Sensor. *Encoders and Transducers:* Peltier Device, Pressure Transducer, PTC Thermistor, Strain Gauge, Thermistor, Thermocouple. *Utilities:* Environment Parameters.

**8 · Electronics.** *General Circuits:* Comparator, Multiplier, Voltage-Controlled Oscillator, Band-Limited Op-Amp, Finite-Gain Op-Amp, Fully Differential Op-Amp, Operational Transconductance Amplifier, Push-Pull Output, Timer. *Logic:* CMOS AND, CMOS NAND, CMOS NOR, CMOS NOT, CMOS OR, CMOS XOR, Schmitt Trigger, S-R Latch, D Latch, D Flip-Flop, CMOS Buffer. *Basic:* Crystal, Diffusion Resistor, S-Parameter Rational Fit. *Semiconductors:* N-Channel IGBT, N-Channel JFET, N-Channel LDMOS FET, N-Channel MOSFET, NMOS Capacitor, NPN Bipolar Transistor, Optocoupler, P-Channel JFET, P-Channel LDMOS FET, P-Channel MOSFET, PMOS Capacitor, PNP Bipolar Transistor, SPICE-Imported MOSFET, Thyristor. *Encoders and Transducers:* Light-Emitting Diode, Photodiode. *SPICE and cosimulation:* SPICE Resistor, DC Voltage Source, Exponential Voltage Source, Piecewise Linear Voltage Source, Pulse Voltage Source, SFFM Voltage Source, Sinusoidal Voltage Source, DC Current Source, Exponential Current Source, Piecewise Linear Current Source, Pulse Current Source, SFFM Current Source, Sinusoidal Current Source, SPICE Diode, SPICE NIGBT, SPICE NJFET, SPICE NMOS, SPICE NPN, SPICE PJFET, SPICE PMOS, SPICE PNP.

**Not planned.** SIMetrix Cosimulation Interface: a link to another company's simulator.
<!-- /coverage:assignment -->
