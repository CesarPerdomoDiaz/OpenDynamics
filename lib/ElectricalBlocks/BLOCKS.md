# Blocks of ElectricalBlocks

Written by `docs/make_library.jl` from the package itself. 306 blocks so far. Inputs and outputs are shown for the default settings; some settings add more. How to use one: `BridgeModulator(frequency = 20e3)` makes it, and the [interface](../../docs/design/005-library-interface.md) says what a simulator does with it.

| Library | Blocks |
|---|---|
| [Circuits](#circuits) | [Resistor](#resistor), [Capacitor](#capacitor), [Inductor](#inductor), [Coupled inductors](#coupled-inductors), [Ideal transformer](#ideal-transformer), [Gyrator](#gyrator), [Voltage-controlled voltage source](#voltage-controlled-voltage-source), [Voltage-controlled current source](#voltage-controlled-current-source), [Current-controlled voltage source](#current-controlled-voltage-source), [Current-controlled current source](#current-controlled-current-source), [Voltage source](#voltage-source), [Current source](#current-source), [Ideal switch](#ideal-switch), [Ideal diode](#ideal-diode), [Ideal thyristor](#ideal-thyristor), [Open end](#open-end), [Circuit](#circuit), [Variable resistor](#variable-resistor), [Potentiometer](#potentiometer), [Varistor](#varistor), [Exponential diode](#exponential-diode), [Resistor from a curve](#resistor-from-a-curve), [Incandescent lamp](#incandescent-lamp), [Polynomial voltage source](#polynomial-voltage-source), [Polynomial current source](#polynomial-current-source) |
| [Signals and control](#signals-and-control) | [Pulse-width modulator](#pulse-width-modulator), [Bridge modulator](#bridge-modulator), [Modulator for modules in series](#modulator-for-modules-in-series), [Modulation wave](#modulation-wave), [Thyristor pulses](#thyristor-pulses), [Clarke transform](#clarke-transform), [Park transform](#park-transform), [Rotation of axes](#rotation-of-axes), [Symmetrical components](#symmetrical-components), [Transform for five and six phases](#transform-for-five-and-six-phases), [Moving average](#moving-average), [RMS value](#rms-value), [Harmonics](#harmonics), [Total harmonic distortion](#total-harmonic-distortion), [Power over a period](#power-over-a-period), [Power of the instant](#power-of-the-instant), [Sequences of three phases](#sequences-of-three-phases), [Phase-locked loop](#phase-locked-loop), [Three-phase sine](#three-phase-sine), [Programmed three-phase wave](#programmed-three-phase-wave), [Stairs](#stairs), [Wave of a source](#wave-of-a-source), [Voltage source with a wave](#voltage-source-with-a-wave), [Current source with a wave](#current-source-with-a-wave), [Sample and hold](#sample-and-hold), [Set-reset flip-flop](#set-reset-flip-flop), [Shift register](#shift-register), [Counter](#counter), [Change detector](#change-detector), [Monostable flip-flop](#monostable-flip-flop), [On-off delay](#on-off-delay), [Low-pass filter with variable time constant](#low-pass-filter-with-variable-time-constant), [Sampled low-pass filter with variable time constant](#sampled-low-pass-filter-with-variable-time-constant), [Second-order filter with variable frequency](#second-order-filter-with-variable-frequency), [Wrapped integrator](#wrapped-integrator), [Sampled wrapped integrator](#sampled-wrapped-integrator), [RST controller](#rst-controller), [Smith predictor](#smith-predictor), [Adaptive controller with reference model](#adaptive-controller-with-reference-model), [Sliding mode controller](#sliding-mode-controller), [Voltage controller for a DC converter](#voltage-controller-for-a-dc-converter), [Voltage controller for a thyristor bridge](#voltage-controller-for-a-thyristor-bridge), [Voltage controller for a cycloconverter](#voltage-controller-for-a-cycloconverter), [Controller for a rectifier with a power factor of one](#controller-for-a-rectifier-with-a-power-factor-of-one), [Phasor measurement](#phasor-measurement), [Impedance scan](#impedance-scan), [Controller for a solar plant](#controller-for-a-solar-plant), [Wind turbine](#wind-turbine), [Pitch controller](#pitch-controller), [Power tracker](#power-tracker), [Islanding detection](#islanding-detection), [Grid-forming controller](#grid-forming-controller) |
| [Machines and drives](#machines-and-drives) | [Shaft](#shaft), [Induction machine](#induction-machine), [Permanent-magnet machine](#permanent-magnet-machine), [Synchronous reluctance machine](#synchronous-reluctance-machine), [Machine with magnets and field winding](#machine-with-magnets-and-field-winding), [Permanent-magnet machine from tables](#permanent-magnet-machine-from-tables), [Synchronous machine](#synchronous-machine), [Synchronous machine from tables](#synchronous-machine-from-tables), [Induction machine from tables](#induction-machine-from-tables), [Brushless DC machine](#brushless-dc-machine), [Machine measurement](#machine-measurement), [Slip measurement](#slip-measurement), [Current controller](#current-controller), [Voltage limiter](#voltage-limiter), [Current references](#current-references), [Speed controller](#speed-controller), [Control of a synchronous machine](#control-of-a-synchronous-machine), [Torque estimator](#torque-estimator), [Rotor flux observer](#rotor-flux-observer), [Control of an induction machine](#control-of-an-induction-machine), [Voltage and frequency control](#voltage-and-frequency-control), [Six-step commutation](#six-step-commutation), [Hysteresis current control](#hysteresis-current-control), [Current controller with field winding](#current-controller-with-field-winding), [Current references with field winding](#current-references-with-field-winding), [Control of a machine with field winding](#control-of-a-machine-with-field-winding), [Brushless current controller](#brushless-current-controller), [DC current controller](#dc-current-controller), [DC voltage controller](#dc-voltage-controller), [Direct torque control](#direct-torque-control), [Direct torque control with space vectors](#direct-torque-control-with-space-vectors), [Incremental encoder](#incremental-encoder), [Quadrature decoder](#quadrature-decoder), [Hall sensors](#hall-sensors), [Hall decoder](#hall-decoder), [Inductive position sensor](#inductive-position-sensor), [Resolver](#resolver), [Resolver converter](#resolver-converter), [DC motor](#dc-motor), [Induction motor](#induction-motor), [Permanent-magnet motor](#permanent-magnet-motor), [Brushless DC motor](#brushless-dc-motor), [Induction motor for one phase](#induction-motor-for-one-phase), [Control of an induction motor for one phase](#control-of-an-induction-motor-for-one-phase), [Direct torque control for one phase](#direct-torque-control-for-one-phase), [Switched reluctance machine](#switched-reluctance-machine), [Reluctance commutation](#reluctance-commutation), [Reluctance hysteresis control](#reluctance-hysteresis-control), [Reluctance current controller](#reluctance-current-controller), [Reluctance pulses](#reluctance-pulses), [Stepper motor](#stepper-motor), [Stepper driver logic](#stepper-driver-logic), [Servo pulse decoder](#servo-pulse-decoder), [Switched reluctance motor](#switched-reluctance-motor), [Reluctance bridge](#reluctance-bridge), [Stepper motor driver](#stepper-motor-driver) |
| [Power stations and grids](#power-stations-and-grids) | [Lead-lag](#lead-lag), [Washout](#washout), [Limited integrator](#limited-integrator), [Value gate](#value-gate), [Exciter saturation](#exciter-saturation), [Exciter with DC machine](#exciter-with-dc-machine), [Exciter with DC machine and PID regulator](#exciter-with-dc-machine-and-pid-regulator), [Exciter with alternator and diodes](#exciter-with-alternator-and-diodes), [Exciter with alternator and PID regulator](#exciter-with-alternator-and-pid-regulator), [Exciter with alternator and regulator of its field current](#exciter-with-alternator-and-regulator-of-its-field-current), [Exciter with alternator that feeds its regulator](#exciter-with-alternator-that-feeds-its-regulator), [Exciter with alternator and thyristors](#exciter-with-alternator-and-thyristors), [Exciter with alternator and regulator fed from the terminals](#exciter-with-alternator-and-regulator-fed-from-the-terminals), [Exciter with alternator and power stage](#exciter-with-alternator-and-power-stage), [Exciter with alternator and three regulators](#exciter-with-alternator-and-three-regulators), [Static exciter](#static-exciter), [Static exciter with two regulators](#static-exciter-with-two-regulators), [Static exciter with three paths](#static-exciter-with-three-paths), [Static exciter with limiter of the field current](#static-exciter-with-limiter-of-the-field-current), [Static exciter with regulator of the field current](#static-exciter-with-regulator-of-the-field-current), [Static exciter with compound source](#static-exciter-with-compound-source), [Static exciter with loop of the field voltage](#static-exciter-with-loop-of-the-field-voltage), [Static exciter with limited reference](#static-exciter-with-limited-reference), [Static exciter with differential part](#static-exciter-with-differential-part), [Static exciter with path for the stabiliser](#static-exciter-with-path-for-the-stabiliser), [Stabiliser with one input](#stabiliser-with-one-input), [Stabiliser with two inputs](#stabiliser-with-two-inputs), [Governor with droop](#governor-with-droop), [Governor and steam turbine](#governor-and-steam-turbine), [Governor and water turbine](#governor-and-water-turbine), [Load controller](#load-controller), [Classical machine](#classical-machine), [Machine with transient windings](#machine-with-transient-windings), [Machine with round rotor](#machine-with-round-rotor), [Machine with salient poles](#machine-with-salient-poles), [Machine with saturated reactances](#machine-with-saturated-reactances), [Several machines with round rotor](#several-machines-with-round-rotor), [Meter of a grid machine](#meter-of-a-grid-machine), [Network in phasors](#network-in-phasors), [Line with travelling waves](#line-with-travelling-waves), [Overhead line that depends on the frequency](#overhead-line-that-depends-on-the-frequency), [Load flow source](#load-flow-source), [Simple generator with droop](#simple-generator-with-droop), [Mechanical power](#mechanical-power), [Scale of a field winding](#scale-of-a-field-winding) |
| [Power electronics](#power-electronics) | [IGBT, MOSFET or GTO](#igbt-mosfet-or-gto), [Half bridge](#half-bridge), [Full bridge](#full-bridge), [Asymmetric half bridge](#asymmetric-half-bridge), [Chopper for one quadrant](#chopper-for-one-quadrant), [DC converter](#dc-converter), [Switch with positions](#switch-with-positions), [Gates of a position](#gates-of-a-position), [Circuit breaker](#circuit-breaker), [Fault](#fault), [Line or cable](#line-or-cable), [Pair of coupled lines](#pair-of-coupled-lines), [Transformer](#transformer), [Transformer with taps](#transformer-with-taps), [Gate driver](#gate-driver), [Programmed signal](#programmed-signal), [Battery](#battery), [Battery from tables](#battery-from-tables), [Supercapacitor](#supercapacitor), [Fuel cell](#fuel-cell), [Electrolyser](#electrolyser), [Solar cells](#solar-cells), [Fuse](#fuse), [Relay](#relay), [Load with constant power or current](#load-with-constant-power-or-current), [DC converter, mean values](#dc-converter-mean-values), [Bridge, mean values](#bridge-mean-values), [Power sensor](#power-sensor), [Supply rail](#supply-rail), [Busbar for direct current](#busbar-for-direct-current), [Switch controlled by a voltage](#switch-controlled-by-a-voltage), [Switch controlled by a current](#switch-controlled-by-a-current), [Current limiter](#current-limiter), [Cable with plugs](#cable-with-plugs) |
| [Three-phase networks and converters](#three-phase-networks-and-converters) | [Three-phase voltage source](#three-phase-voltage-source), [Three-phase current source](#three-phase-current-source), [Three-phase meter](#three-phase-meter), [Three-phase RLC](#three-phase-rlc), [Three-phase load](#three-phase-load), [Three-phase load by its power](#three-phase-load-by-its-power), [Harmonic filter](#harmonic-filter), [Three-phase impedance](#three-phase-impedance), [Three-phase line or cable](#three-phase-line-or-cable), [Three-phase transformer](#three-phase-transformer), [Earthing transformer](#earthing-transformer), [Three-phase switch](#three-phase-switch), [Three-phase breaker](#three-phase-breaker), [Three-phase fault](#three-phase-fault), [Three-phase bridge](#three-phase-bridge), [Three-phase bridge with three levels](#three-phase-bridge-with-three-levels), [Vienna rectifier](#vienna-rectifier), [Three-phase diode rectifier](#three-phase-diode-rectifier), [Three-phase thyristor bridge](#three-phase-thyristor-bridge), [Arm of modules](#arm-of-modules), [Leg of modules](#leg-of-modules), [Modular multilevel converter](#modular-multilevel-converter), [Three-phase rectifier, mean values](#three-phase-rectifier-mean-values), [Three-phase transformer with three windings](#three-phase-transformer-with-three-windings), [Phase-shifting transformer](#phase-shifting-transformer), [Coupled windings](#coupled-windings), [Line with several conductors](#line-with-several-conductors), [Three-phase load that follows signals](#three-phase-load-that-follows-signals) |
| [Heat, magnetism and motion](#heat-magnetism-and-motion) | [Heat capacity](#heat-capacity), [Resistance to heat](#resistance-to-heat), [Layers of a chip (Cauer)](#layers-of-a-chip-cauer), [Layers of a chip (Foster)](#layers-of-a-chip-foster), [Heat sink](#heat-sink), [Resistor with heat](#resistor-with-heat), [Source of heat](#source-of-heat), [Surroundings](#surroundings), [Meter for heat](#meter-for-heat), [Housing](#housing), [Inertia](#inertia), [Spring of a shaft](#spring-of-a-shaft), [Friction or damper of a shaft](#friction-or-damper-of-a-shaft), [Clutch or brake](#clutch-or-brake), [Gear](#gear), [Rack, wheel or screw](#rack-wheel-or-screw), [Source of torque](#source-of-torque), [Shaft with a given speed](#shaft-with-a-given-speed), [Meter of a shaft](#meter-of-a-shaft), [Mass](#mass), [Spring](#spring), [Friction or damper](#friction-or-damper), [Stop](#stop), [Source of force](#source-of-force), [Motion with a given speed](#motion-with-a-given-speed), [Meter of motion in a line](#meter-of-motion-in-a-line), [Frame](#frame), [Winding on a core](#winding-on-a-core), [Core or air gap](#core-or-air-gap), [Permanent magnet](#permanent-magnet), [Eddy currents](#eddy-currents), [Source of magnetomotive force](#source-of-magnetomotive-force), [Source of flux](#source-of-flux), [Magnetic meter](#magnetic-meter), [Magnetic ground](#magnetic-ground), [Solenoid](#solenoid), [Actuator that turns](#actuator-that-turns), [Actuator in a line](#actuator-in-a-line), [Piezo stack](#piezo-stack), [Piezo bender](#piezo-bender), [Piezo actuator that turns](#piezo-actuator-that-turns), [Linear motor with magnets](#linear-motor-with-magnets), [Rotor with magnets](#rotor-with-magnets), [Thermocouple](#thermocouple), [Peltier element](#peltier-element), [Accelerometer](#accelerometer), [Gyro](#gyro), [Proximity sensor](#proximity-sensor), [Strain gauges in a bridge](#strain-gauges-in-a-bridge), [Pressure transducer](#pressure-transducer) |
| [Electronics](#electronics) | [Operational amplifier](#operational-amplifier), [Transconductance amplifier](#transconductance-amplifier), [Push-pull output](#push-pull-output), [Multiplier](#multiplier), [Comparator](#comparator), [Logic gate](#logic-gate), [Latch or flip-flop](#latch-or-flip-flop), [Timer](#timer), [Voltage-controlled oscillator](#voltage-controlled-oscillator), [Crystal](#crystal), [Resistor with temperature](#resistor-with-temperature), [Light-emitting diode](#light-emitting-diode), [Photodiode](#photodiode), [Optocoupler](#optocoupler), [Thyristor with gate](#thyristor-with-gate), [Network from S-parameters](#network-from-s-parameters) |

## Circuits

### Passive parts

#### Resistor

`Resistor`. Voltage and current are proportional.

**Terminals:** p, n

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 10.0 | Ω | Voltage per current |

*Source:* Ohm's law, v = R·i

#### Capacitor

`Capacitor`. Stores charge. Its voltage cannot jump.

**Terminals:** p, n

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `capacitance` | 0.0001 | F | Charge per voltage |
| `start_voltage` | 0.0 | V | Voltage at the start |

*Source:* i = C·dv/dt

#### Inductor

`Inductor`. Stores magnetic flux. Its current cannot jump, so it needs a path at any time.

**Terminals:** a, b

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `inductance` | 0.001 | H | Flux per current |
| `start_current` | 0.0 | A | Current from a to b at the start |

*Source:* v = L·di/dt

#### Coupled inductors

`CoupledInductors`. Two windings that share a part of their flux. The dots are at a1 and a2.

**Terminals:** a1, b1, a2, b2

**Measured:** `voltage1`, `current1`, `voltage2`, `current2`

| Setting | Default | Unit | |
|---|---|---|---|
| `inductance1` | 0.001 | H | Inductance of the first winding alone |
| `inductance2` | 0.001 | H | Inductance of the second winding alone |
| `coupling` | 0.95 |  | Share of the flux that both have, below 1. For 1, put an ideal transformer beside an inductor |
| `start_current1` | 0.0 | A | Current from a1 to b1 at the start |
| `start_current2` | 0.0 | A | Current from a2 to b2 at the start |

*Source:* v1 = L1·di1/dt + M·di2/dt and v2 = M·di1/dt + L2·di2/dt with M = k·√(L1·L2)

#### Ideal transformer

`IdealTransformer`. Changes voltage and current by a fixed ratio, without losses and without any magnetising current. Beside an inductor it becomes a real one.

**Terminals:** p1, n1, p2, n2

**Measured:** `voltage1`, `current1`

| Setting | Default | Unit | |
|---|---|---|---|
| `ratio` | 1.0 |  | Voltage between p1 and n1 per voltage between p2 and n2 |

*Source:* v1 = n·v2 and i2 = −n·i1

#### Gyrator

`Gyrator`. The voltage of each side is proportional to the current of the other. It loses nothing. A capacitor behind it acts as an inductor.

**Terminals:** p1, n1, p2, n2

**Measured:** `voltage1`, `current1`

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 1.0 | Ω | Voltage from p1 to n1 per current from p2 to n2 |

*Source:* B. D. H. Tellegen, The gyrator, a new electric network element, Philips Research Reports 3 (1948): v1 = r·i2 and v2 = −r·i1

#### Variable resistor

`VariableResistor`. A resistor whose resistance is a signal. It may be zero, and it may change at any time.

**Terminals:** p, n

**Inputs:** `resistance` in Ω

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `usual_resistance` | 10.0 | Ω | A resistance of about the right size. It decides only how fast the solution is found |

*Source:* Ohm's law, v = R·i

#### Potentiometer

`Potentiometer`. A resistor with a contact, the wiper, that slides from a to b. Its place is a signal.

**Terminals:** a, b, wiper

**Inputs:** `place`

**Measured:** `voltage` (Voltages from a to the contact and from there to b), `current` (Currents from a to the contact and from there to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 10000.0 | Ω | From a to b |
| `least_resistance` | 0.0 | Ω | Resistance between the contact and an end when it stands there |

*Source:* Ohm's law for the two parts of the track

### Controlled sources

#### Voltage-controlled voltage source

`VoltageControlledVoltageSource`. The voltage from p to n follows the voltage between the control terminals, which carry no current.

**Terminals:** p, n, control_p, control_n

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `gain` | 1.0 |  | Voltage from p to n per voltage from control_p to control_n |

*Source:* L. W. Nagel, SPICE2: A Computer Program to Simulate Semiconductor Circuits, 1975: linear dependent sources

#### Voltage-controlled current source

`VoltageControlledCurrentSource`. The current from p through the source to n follows the voltage between the control terminals, which carry no current.

**Terminals:** p, n, control_p, control_n

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `gain` | 1.0 | S | Current from p to n per voltage from control_p to control_n |

*Source:* L. W. Nagel, SPICE2: A Computer Program to Simulate Semiconductor Circuits, 1975: linear dependent sources

#### Current-controlled voltage source

`CurrentControlledVoltageSource`. The voltage from p to n follows the current through the control terminals, which are joined like by a wire.

**Terminals:** p, n, control_p, control_n

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `gain` | 1.0 | Ω | Voltage from p to n per current from control_p to control_n |

*Source:* L. W. Nagel, SPICE2: A Computer Program to Simulate Semiconductor Circuits, 1975: linear dependent sources

#### Current-controlled current source

`CurrentControlledCurrentSource`. The current from p through the source to n follows the current through the control terminals, which are joined like by a wire.

**Terminals:** p, n, control_p, control_n

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `gain` | 1.0 |  | Current from p to n per current from control_p to control_n |

*Source:* L. W. Nagel, SPICE2: A Computer Program to Simulate Semiconductor Circuits, 1975: linear dependent sources

#### Polynomial voltage source

`PolynomialVoltageSource`. Its voltage is a polynomial of one or two voltages or currents elsewhere in the circuit. It may stand in a loop.

**Terminals:** p, n, control_p, control_n

**Measured:** `voltage`, `current` (Current from p through the source to n)

| Setting | Default | Unit | |
|---|---|---|---|
| `control` | voltage |  | What it follows. Control terminals for a current are joined like by a wire. One of: voltage, current. |
| `controls` | 1 |  | How many quantities it follows |
| `coefficients` | 0.0, 1.0 |  | For x: 1, x, x², x³ and so on. For x and y: 1, x, y, x², x·y, y², x³, x²·y, x·y², y³ and so on. Those that are left out are 0 |

*Source:* ngspice manual, dependent sources with POLY: the order of the coefficients

#### Polynomial current source

`PolynomialCurrentSource`. Its current is a polynomial of one or two voltages or currents elsewhere in the circuit. It may stand in a loop.

**Terminals:** p, n, control_p, control_n

**Measured:** `voltage`, `current` (Current from p through the source to n)

| Setting | Default | Unit | |
|---|---|---|---|
| `control` | voltage |  | What it follows. Control terminals for a current are joined like by a wire. One of: voltage, current. |
| `controls` | 1 |  | How many quantities it follows |
| `coefficients` | 0.0, 1.0 |  | For x: 1, x, x², x³ and so on. For x and y: 1, x, y, x², x·y, y², x³, x²·y, x·y², y³ and so on. Those that are left out are 0 |

*Source:* ngspice manual, dependent sources with POLY: the order of the coefficients

### Sources

#### Voltage source

`VoltageSource`. The voltage from p to n is the input, whatever the current.

**Terminals:** p, n

**Inputs:** `voltage` in V

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `steady` | false |  | The input changes only in steps. Only then may the source be joined directly to a capacitor (voltage) or an inductor (current) |

*Source:* v = u

#### Current source

`CurrentSource`. The current from p through the source to n is the input, whatever the voltage.

**Terminals:** p, n

**Inputs:** `current` in A

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `steady` | false |  | The input changes only in steps. Only then may the source be joined directly to a capacitor (voltage) or an inductor (current) |

*Source:* i = u

### Valves

#### Ideal switch

`IdealSwitch`. Conducts in both directions while its gate is on and is open otherwise.

**Terminals:** a, b

**Inputs:** `gate`

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.0 | Ω | Resistance while it conducts, may be 0 |

*Source:* Mohan, Undeland, Robbins, Power Electronics, chapter 2: idealized valves

#### Ideal diode

`IdealDiode`. Conducts from anode to cathode and blocks the other way.

**Terminals:** anode, cathode

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `forward_voltage` | 0.0 | V | Voltage from which it conducts |
| `resistance` | 0.0 | Ω | Resistance while it conducts, may be 0 |

*Source:* Mohan, Undeland, Robbins, Power Electronics, chapter 2: idealized valves

#### Ideal thyristor

`IdealThyristor`. Conducts from anode to cathode once its gate was on, until its current ends.

**Terminals:** anode, cathode

**Inputs:** `gate`

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `forward_voltage` | 0.0 | V | Voltage from which it conducts |
| `resistance` | 0.0 | Ω | Resistance while it conducts, may be 0 |

*Source:* Mohan, Undeland, Robbins, Power Electronics, chapter 2: idealized valves

### Connections

#### Open end

`OpenEnd`. Marks a terminal that is left open on purpose. No current flows.

**Terminals:** a

*Source:* i = 0

### Circuits

#### Circuit

`CircuitBlock`. A circuit with ideal switches, diodes and thyristors as one block.

**Inputs:** `supply_current` in A

**Outputs:** `load_voltage` in V

| Setting | Default | Unit | |
|---|---|---|---|
| `circuit` | text |  | The blocks and their joints, as text |
| `outputs` | load.voltage |  | The voltages and currents that are needed |
| `largest_step` | Inf | s | Longest step of the solver. A diode that conducts for a shorter time within one step is missed. A sixtieth of a period is mostly enough, a thousandth finds nearly everything |

*Source:* Kirchhoff's laws, with one set of equations for each position of the valves

### Nonlinear parts

#### Varistor

`Varistor`. Conducts little below its voltage and very much above it, in both directions alike. It limits overvoltages.

**Terminals:** p, n

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `voltage` | 390.0 | V | Voltage at the rated current |
| `current` | 0.001 | A | Rated current, mostly 1 mA |
| `exponent` | 30.0 |  | How steep the current rises, 25 to 50 for zinc oxide |

*Source:* i = I·(|v|/V)^α with the sign of v: M. Matsuoka, Nonohmic Properties of Zinc Oxide Ceramics, Japanese Journal of Applied Physics 10 (1971), pages 736-746

#### Exponential diode

`ExponentialDiode`. A diode with the exponential law of a junction, and the resistance of its material in series. It stores no charge.

**Terminals:** anode, cathode

**Measured:** `current`, `junction_voltage` (Voltage of the junction alone)

| Setting | Default | Unit | |
|---|---|---|---|
| `saturation_current` | 1.0e-14 | A | Current that flows backwards |
| `emission_coefficient` | 1.0 |  | 1 for an ideal junction, up to 2 for others |
| `resistance` | 0.0 | Ω | Resistance of the material in series, may be 0 |
| `temperature` | 300.15 | K | Temperature of the junction. The saturation current is the one at this temperature |

*Source:* i = Is·(exp(v/(N·Vt)) − 1): W. Shockley, The Theory of p-n Junctions in Semiconductors and p-n Junction Transistors, Bell System Technical Journal 28 (1949), pages 435-489

#### Resistor from a curve

`CurveResistor`. Its current is a smooth curve through points that were measured. Beyond the last points it goes on straight.

**Terminals:** p, n

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `voltages` | -10.0, -1.0, 0.0, 1.0, 10.0 | V | Voltages of the points, each larger than the one before |
| `currents` | -1.0, -0.5, 0.0, 0.5, 1.0 | A | Current at each voltage. It may never fall |

*Source:* F. N. Fritsch, R. E. Carlson, Monotone Piecewise Cubic Interpolation, SIAM Journal on Numerical Analysis 17 (1980), pages 238-246

#### Incandescent lamp

`IncandescentLamp`. A filament whose resistance grows with its temperature. Cold, it takes many times the current that it takes when it glows.

**Terminals:** p, n

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `voltage` | 230.0 | V | Rated voltage |
| `power` | 60.0 | W | Power at the rated voltage |
| `temperature` | 2700.0 | K | Temperature of the filament at the rated voltage |
| `surroundings` | 293.15 | K | Temperature around it, also that of the filament at the start |
| `heat_capacity` | 0.005 | J/K | Heat capacity of the filament |
| `exponent` | 1.2 |  | The resistance grows with the temperature to this power, 1.2 for tungsten |

*Source:* Heat balance of a filament that loses its heat by radiation. Resistance over temperature: D. C. Agrawal, Heating-times of tungsten filament incandescent lamps, World Journal of Engineering 8 (2011)


## Signals and control

### Pulses

#### Pulse-width modulator

`PulseWidthModulator`. Turns a duty cycle into pulses. The duty cycle is read once in each period.

**Inputs:** `duty`

**Outputs:** `gate`

| Setting | Default | Unit | |
|---|---|---|---|
| `frequency` | 10000.0 | Hz | Pulses per second |
| `phase` | 0.0 |  | Delay of all periods, as a part of one |
| `alignment` | centre |  | Where in the period the pulse lies. One of: centre, start, end. |

*Source:* N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 7

#### Bridge modulator

`BridgeModulator`. Turns one reference for each phase, from -1 to 1, into the gates of a bridge. Beyond that range a leg stays at its rail. A leg with three levels has its four valves in the order from top to bottom, and the triangles of its two pairs are in phase.

**Inputs:** `reference` (3)

**Outputs:** `gates` (6)

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | Legs of the bridge |
| `bridge` | two levels |  | Two levels: two valves in a leg. Three levels: four. Vienna rectifier: one switch in each phase, to the middle of the supply. One of: two levels, three levels, Vienna rectifier. |
| `common_mode` | none |  | What is added to all phases, so that more of the supply can be used. Harmonic: the third for three phases, the fifth for five. Space vector: the zero states are shared equally. Discontinuous: one leg rests at the nearer rail, or always at the low or the high one. One of: none, harmonic, space vector, discontinuous, discontinuous low, discontinuous high. |
| `stars` | 1 |  | Groups of phases with a neutral point of their own, one after the other. Each has its own common mode |
| `frequency` | 10000.0 | Hz | Periods of the triangle per second |
| `phase` | 0.0 |  | Delay of all periods, as a part of one |
| `sampling` | once |  | How often in a period the references are read. Natural: they are compared with the triangle at every moment. One of: once, twice, natural. |
| `dead_time` | 0.0 | s | After one valve of a pair goes off, the other waits this long |
| `largest_step` | 0.0 | s | Longest step of the solver, 0 for no limit. Only for natural sampling with references that can be steeper than the triangle: they may cross it twice in one half period, which a long step does not see |

*Source:* D. G. Holmes, T. A. Lipo, Pulse Width Modulation for Power Converters, 2003, chapters 3, 5, 6 and 11; A. M. Hava, R. J. Kerkman, T. A. Lipo, IEEE Transactions on Power Electronics 14 (1999) 1; space vectors with three levels: B. P. McGrath, D. G. Holmes, T. Lipo, the same journal 18 (2003) 6

#### Modulator for modules in series

`ModuleModulator`. Turns the reference of each chain, from -1 to 1, into the gates of all its modules. Their triangles are shifted evenly, so that the ripple of N full bridges begins at 2N times the frequency.

**Inputs:** `reference` (3)

**Outputs:** `gates` (48)

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | Chains of modules, each with a reference of its own. A converter with an upper and a lower arm in each phase has two for each phase |
| `modules` | 4 |  | Modules in each chain |
| `module_type` | full bridge |  | Full bridge: four valves, a voltage of both signs. Half bridge: two valves, the voltage or nothing. One of: full bridge, half bridge. |
| `frequency` | 10000.0 | Hz | Periods of the triangle per second |
| `phase` | 0.0 |  | Delay of all periods, as a part of one |
| `sampling` | once |  | How often in a period the references are read. Natural: they are compared with the triangle at every moment. One of: once, twice, natural. |
| `dead_time` | 0.0 | s | After one valve of a pair goes off, the other waits this long |
| `largest_step` | 0.0 | s | Longest step of the solver, 0 for no limit. Only for natural sampling with references that can be steeper than the triangle: they may cross it twice in one half period, which a long step does not see |

*Source:* D. G. Holmes, T. A. Lipo, Pulse Width Modulation for Power Converters, 2003, chapter 11

#### Modulation wave

`ModulationWave`. Adds the common mode to the references of a bridge and gives the share of a period in which each gate is on, without dead time. The pulse of an upper valve lies in the middle of the period, so it begins at (1 - duty)/2 and ends at (1 + duty)/2.

**Inputs:** `reference` (3)

**Outputs:** `wave` (3), `duty` (6)

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | Legs of the bridge |
| `bridge` | two levels |  | Two levels: two valves in a leg. Three levels: four. Vienna rectifier: one switch in each phase, to the middle of the supply. One of: two levels, three levels, Vienna rectifier. |
| `common_mode` | none |  | What is added to all phases, so that more of the supply can be used. Harmonic: the third for three phases, the fifth for five. Space vector: the zero states are shared equally. Discontinuous: one leg rests at the nearer rail, or always at the low or the high one. One of: none, harmonic, space vector, discontinuous, discontinuous low, discontinuous high. |
| `stars` | 1 |  | Groups of phases with a neutral point of their own, one after the other. Each has its own common mode |

*Source:* D. G. Holmes, T. A. Lipo, Pulse Width Modulation for Power Converters, 2003, chapters 3, 5, 6 and 11; A. M. Hava, R. J. Kerkman, T. A. Lipo, IEEE Transactions on Power Electronics 14 (1999) 1; space vectors with three levels: B. P. McGrath, D. G. Holmes, T. Lipo, the same journal 18 (2003) 6

#### Thyristor pulses

`ThyristorPulses`. Fires the valves of a bridge one after the other, a sixth of a period apart. The firing angle counts from the moment at which a diode would take over, and is limited to 0 to π.

**Inputs:** `angle` in rad, `firing` in rad

**Outputs:** `gates` (6)

| Setting | Default | Unit | |
|---|---|---|---|
| `pulses` | 6 |  | Pulses in each period: one bridge or two. One of: 6, 12. |
| `width` | 0.35 | rad | Length of a pulse |
| `double` | true |  | Each valve gets a second pulse when the next one is fired. A bridge needs it to begin, and when its current has gaps |
| `shift` | 0.5235987755982988 | rad | How far the voltages of the second bridge lag behind those of the first |
| `largest_step` | 0.002 | s | Longest step of the solver. It has to be shorter than a third of a period of the grid, because an angle that has gone much further cannot be told from one that went back |
| `enable_input` | false |  | An input switches all pulses on and off, for example to change between two bridges |

*Source:* N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 6

### Transforms

#### Clarke transform

`ClarkeTransform`. Three phases as a vector in standing axes and a zero component, or back. The axis alpha lies on phase a.

**Inputs:** `phases` (3)

**Outputs:** `vector` (3)

| Setting | Default | Unit | |
|---|---|---|---|
| `inverse` | false |  | The way back |
| `scale` | amplitude |  | What stays the same. Amplitude: a balanced set gives a vector as long as its amplitude. Power: the product of voltage and current, without the factor 3/2. One of: amplitude, power. |

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, Analysis of Electric Machinery and Drive Systems, chapter 3

#### Park transform

`ParkTransform`. Three phases as a vector in turning axes and a zero component, or back. The d axis lies on phase a when the angle is zero, and q is a quarter turn ahead.

**Inputs:** `phases` (3), `angle` in rad

**Outputs:** `vector` (3)

| Setting | Default | Unit | |
|---|---|---|---|
| `inverse` | false |  | The way back |
| `scale` | amplitude |  | What stays the same. Amplitude: a balanced set gives a vector as long as its amplitude. Power: the product of voltage and current, without the factor 3/2. One of: amplitude, power. |

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, Analysis of Electric Machinery and Drive Systems, chapter 3

#### Rotation of axes

`AxesRotation`. A vector in standing axes seen from turning ones, or back. The zero component stays as it is.

**Inputs:** `vector` (3), `angle` in rad

**Outputs:** `vector` (3)

| Setting | Default | Unit | |
|---|---|---|---|
| `inverse` | false |  | The way back |

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, Analysis of Electric Machinery and Drive Systems, chapter 3

#### Symmetrical components

`SymmetricalComponents`. Phasors of three phases as positive, negative and zero sequence, all referred to phase a, or back. Phasors are given by their real and imaginary parts.

**Inputs:** `real` (3), `imaginary` (3)

**Outputs:** `real` (3), `imaginary` (3)

| Setting | Default | Unit | |
|---|---|---|---|
| `inverse` | false |  | The way back |

*Source:* C. L. Fortescue, Method of symmetrical co-ordinates applied to the solution of polyphase networks, Transactions of the AIEE 37 (1918)

#### Transform for five and six phases

`MultiphaseTransform`. Splits the phases into a first plane, which carries the fundamental, a second plane for the harmonics that do not mix with it, and zero components; or back. With the angle zero the axes stand still.

**Inputs:** `phases` (5), `angle` in rad

**Outputs:** `vector` (5)

| Setting | Default | Unit | |
|---|---|---|---|
| `system` | five phases |  | Two stars: a1, b1, c1, a2, b2, c2, the second one 30° behind the first. Six phases: 60° from each to the next. One of: five phases, two stars, six phases. |
| `inverse` | false |  | The way back |
| `scale` | amplitude |  | What stays the same. Amplitude: a balanced set gives a vector as long as its amplitude. Power: the product of voltage and current, without a factor. One of: amplitude, power. |
| `second_turns` | 0 |  | How often the axes of the second plane turn while those of the first turn once. 0: they stand still. 3: they follow the third harmonic of a five-phase machine. 5 or -7: the fifth or the seventh harmonic with two stars |

*Source:* Two stars: Y. Zhao, T. A. Lipo, Space vector PWM control of dual three-phase induction machine using vector space decomposition, IEEE Transactions on Industry Applications 31 (1995) 5. Five and six phases: the same decomposition for equal angles

### Measurements

#### Moving average

`MovingAverage`. Mean value over the last period of a frequency. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial".

**Inputs:** `signal`

**Outputs:** `mean`, `ready`

| Setting | Default | Unit | |
|---|---|---|---|
| `channels` | 1 |  | Signals, each with a mean value of its own |
| `frequency` | 50.0 | Hz | One period of it is the window. With "frequency_input" the usual frequency: the input counts from a tenth to ten times this value |
| `frequency_input` | false |  | The frequency comes from an input, for example from a phase-locked loop |
| `parts` | 4 |  | How often in a period the results are renewed |
| `initial` | 0.0 |  | What all outputs show until the first full period has passed. Until then the output "ready" is 0 |

*Source:* Definition of the mean value: the integral over a period, divided by its duration

#### RMS value

`RmsMeasurement`. Root of the mean square over the last period, with the mean value and all harmonics. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial".

**Inputs:** `signal`

**Outputs:** `rms`, `ready`

| Setting | Default | Unit | |
|---|---|---|---|
| `channels` | 1 |  | Signals, each with an RMS value of its own |
| `frequency` | 50.0 | Hz | One period of it is the window. With "frequency_input" the usual frequency: the input counts from a tenth to ten times this value |
| `frequency_input` | false |  | The frequency comes from an input, for example from a phase-locked loop |
| `parts` | 4 |  | How often in a period the results are renewed |
| `initial` | 0.0 |  | What all outputs show until the first full period has passed. Until then the output "ready" is 0 |

*Source:* Definition of the RMS value: the root of the mean of the square over a period

#### Harmonics

`HarmonicMeasurement`. Amplitude and phase of chosen harmonics. Harmonic h is A cos(h w t + phase), with t from the time zero, or from the start of the run if the frequency is an input. For the order 0 the amplitude is the mean value with its sign. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial".

**Inputs:** `signal`

**Outputs:** `amplitude`, `phase` in rad, `ready`

| Setting | Default | Unit | |
|---|---|---|---|
| `orders` | 1.0 |  | Which harmonics: 1 is the fundamental, 0 the mean value |
| `frequency` | 50.0 | Hz | One period of it is the window. With "frequency_input" the usual frequency: the input counts from a tenth to ten times this value |
| `frequency_input` | false |  | The frequency comes from an input, for example from a phase-locked loop |
| `parts` | 4 |  | How often in a period the results are renewed |
| `initial` | 0.0 |  | What all outputs show until the first full period has passed. Until then the output "ready" is 0 |

*Source:* Fourier series: the coefficients are averages over a period

#### Total harmonic distortion

`DistortionMeasurement`. RMS value of all harmonics from the second on, up to any order, relative to the fundamental. The mean value does not count. 0.05 means 5 %. Without a fundamental the ratio has no limit, and the output stays at 10⁹. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial".

**Inputs:** `signal`

**Outputs:** `distortion`, `fundamental`, `harmonics`, `ready`

| Setting | Default | Unit | |
|---|---|---|---|
| `relative_to` | fundamental |  | RMS value of all harmonics divided by that of the fundamental, or by that of the whole signal without its mean value. One of: fundamental, total. |
| `frequency` | 50.0 | Hz | One period of it is the window. With "frequency_input" the usual frequency: the input counts from a tenth to ten times this value |
| `frequency_input` | false |  | The frequency comes from an input, for example from a phase-locked loop |
| `parts` | 4 |  | How often in a period the results are renewed |
| `initial` | 0.0 |  | What all outputs show until the first full period has passed. Until then the output "ready" is 0 |

*Source:* A. Arranz-Gimon and others, A Review of Total Harmonic Distortion Factors for the Measurement of Harmonic and Interharmonic Pollution in Modern Power Systems, Energies 14 (2021) 6467, equation 1; the harmonics follow from the RMS value less mean value and fundamental

#### Power over a period

`PowerMeasurement`. Active power with all harmonics, reactive power of the fundamental, positive if the current lags, and apparent power from the RMS values of all phases together. The current of a neutral wire is not counted. IEEE Std 1459 counts it, so its apparent power differs if that wire is loaded. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial".

**Inputs:** `voltage` (3) in V, `current` (3) in A

**Outputs:** `active` in W, `reactive` in var, `apparent` in VA, `power_factor`, `ready`

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | How many voltages and currents there are. The results are those of all together |
| `frequency` | 50.0 | Hz | One period of it is the window. With "frequency_input" the usual frequency: the input counts from a tenth to ten times this value |
| `frequency_input` | false |  | The frequency comes from an input, for example from a phase-locked loop |
| `parts` | 4 |  | How often in a period the results are renewed |
| `initial` | 0.0 |  | What all outputs show until the first full period has passed. Until then the output "ready" is 0 |

*Source:* N. Muñoz-Galeano, J. C. Alfonso-Gil, S. Orts-Grau, S. Seguí-Chilet, F. J. Gimeno-Sales, Instantaneous approach to IEEE Std. 1459 power terms and quality indices, Electric Power Systems Research 125 (2015), equations 6 to 8 for the apparent power

#### Power of the instant

`InstantaneousPower`. Active and reactive power of three phases at every moment, without a window. With balanced sines both are constant. The reactive power is positive if the current lags.

**Inputs:** `voltage` (3) in V, `current` (3) in A

**Outputs:** `active` in W, `reactive` in var, `zero` in W

*Source:* H. Akagi, Y. Kanazawa, A. Nabae, Instantaneous Reactive Power Compensators Comprising Switching Devices without Energy Storage Components, IEEE Transactions on Industry Applications IA-20 (1984) 3

#### Sequences of three phases

`SequenceMeasurement`. Splits the fundamental of three phases, or one harmonic, into positive, negative and zero sequence. Phases are those of phase a, counted as in the block for harmonics. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial".

**Inputs:** `phases` (3)

**Outputs:** `amplitude` (3), `phase` (3) in rad, `ready`

| Setting | Default | Unit | |
|---|---|---|---|
| `order` | 1 |  | Which harmonic is split, 1 for the fundamental |
| `frequency` | 50.0 | Hz | One period of it is the window. With "frequency_input" the usual frequency: the input counts from a tenth to ten times this value |
| `frequency_input` | false |  | The frequency comes from an input, for example from a phase-locked loop |
| `parts` | 4 |  | How often in a period the results are renewed |
| `initial` | 0.0 |  | What all outputs show until the first full period has passed. Until then the output "ready" is 0 |

*Source:* C. L. Fortescue, Method of symmetrical co-ordinates applied to the solution of polyphase networks, Transactions of the AIEE 37 (1918), with the phasors from the Fourier series

#### Phase-locked loop

`PhaseLockedLoop`. Angle, frequency and amplitude of a voltage. At the start it assumes the usual frequency, the angle 0 and the amplitude 0; the outputs are right only after it has locked, some 5/(damping * natural frequency) seconds later.

**Inputs:** `voltage` (3) in V

**Outputs:** `angle` in rad, `frequency` in Hz, `amplitude` in V

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | three |  | Phases of the voltage. One of: three, one. |
| `filter` | true |  | Take only the positive sequence of three phases, so that unequal phases do no harm. It makes the loop slower. One phase always needs the filter |
| `frequency` | 50.0 | Hz | Usual frequency, with which the loop starts. The filter follows from half to one and a half times this value |
| `natural_frequency` | 100.0 | rad/s | How fast the loop is. With the filter it has to stay well below damping * filter_gain * 2π * frequency |
| `damping` | 0.7 |  | Damping of the loop, 1 for no oscillation |
| `filter_gain` | 1.4 |  | Width of the filter: a smaller value suppresses harmonics better and reacts later |
| `smallest_amplitude` | 1.0 | V | Below this amplitude the loop reacts less and less. Without a voltage it keeps its frequency |

*Source:* Loop and filter: Y. Han, M. Luo, X. Zhao, J. M. Guerrero, L. Xu, Comparative Performance Evaluation of Orthogonal-Signal-Generators-Based Single-Phase PLL Algorithms, IEEE Transactions on Power Electronics 31 (2016) 5; one phase: M. Ciobotaru, R. Teodorescu, F. Blaabjerg, A new single-phase PLL structure based on second order generalized integrator, PESC 2006; positive sequence: P. Rodriguez and others, New positive-sequence voltage detector for grid synchronization of power converters under faulty grid conditions, PESC 2006

#### Phasor measurement

`PhasorMeasurement`. Phasor of the positive sequence of three phases, frequency and its rate of change, in regular reports. All values of a report belong to the same moment: 1 + periods periods of the grid before the report. Every phasor is a weighted mean over two periods, so a sudden change is smeared over this time. Harmonics and unequal phases cancel out exactly at the rated frequency.

**Inputs:** `phases` (3)

**Outputs:** `amplitude`, `angle` in rad, `frequency` in Hz, `rate` in Hz/s, `ready`

| Setting | Default | Unit | |
|---|---|---|---|
| `frequency` | 50.0 | Hz | Rated frequency of the grid. Angles are measured against a cosine of exactly this frequency |
| `samples` | 32 |  | Samples in each period. The highest harmonic that does no harm is two less |
| `periods` | 1 |  | Periods from one report to the next. Frequency and its rate come from three reports |
| `initial` | 0.0 |  | What all outputs show until there are three reports. Until then "ready" is 0 |

*Source:* D. Macii, D. Belega, D. Petri, IpDFT-Tuned Estimation Algorithms for PMUs: Overview and Performance Comparison, Applied Sciences 11 (2021) 2318, equations 27 to 31, here with the angles of three reports around the middle one. Triangular weights of the class for protection: description of the open project xphasor, 2026. Amplitude: divided by the gain of this filter at the measured frequency

#### Impedance scan

`ImpedanceScan`. Adds a small sine to the axis d, then to the axis q, for one frequency after the other, and finds the impedance from the voltages and currents that answer. The disturbance is meant for a three-phase current source beside the plant or a voltage source in series. The scan takes 2 * (settling + window) for each frequency.

**Inputs:** `voltage` (3) in V, `current` (3) in A

**Outputs:** `disturbance` (3), `resistance` (4 × 4) in Ω, `reactance` (4 × 4) in Ω, `finished`

| Setting | Default | Unit | |
|---|---|---|---|
| `frequencies` | 10.0, 30.0, 100.0, 300.0 | Hz | Frequencies of the disturbance, as they are seen in turning axes. In the phases, f appears as f plus and minus the frequency of the grid |
| `amplitude` | 1.0 |  | Peak value of the disturbance, in the unit of what it drives. Small enough that a controlled plant answers in proportion, large enough to be measured |
| `axes` | d and q |  | How the answer is given. d and q: in axes that turn with the grid. Sequences: for the vector that turns forward and its mirror image; then a grid of equal phases has nothing beside the diagonal. One of: d and q, sequences. |
| `window` | 0.1 | s | Time over which each answer is measured. All frequencies have to fit into it a whole number of times |
| `settling` | 0.1 | s | Time before each measurement in which the disturbance is already on, so that the grid settles |
| `begins` | 0.0 | s | Time after the start of the run at which the scan begins |
| `grid_frequency` | 50.0 | Hz | Frequency with which the axes turn |
| `phase` | 0.0 | rad | Angle of the d axis at the time zero, for example that of the voltage |

*Source:* M. Saad and others, A dq-Domain Impedance Measurement Methodology for Three-Phase Converters in Distributed Energy Systems, Energies 11 (2018) 2732, equations 2 to 12, with constant axes instead of a phase-locked loop

### Sources

#### Three-phase sine

`ThreePhaseSine`. Three equal sines, a third of a period apart, and their angle.

**Outputs:** `phases` (3), `angle` in rad

| Setting | Default | Unit | |
|---|---|---|---|
| `amplitude` | 325.0 |  | Peak value of each phase, in the unit you want at the output |
| `frequency` | 50.0 | Hz | Frequency. A negative one turns backwards |
| `phase` | 0.0 | rad | Angle of phase a at the time zero. Phase a is largest at the angle zero |
| `offset` | 0.0 |  | Added to all three phases |
| `order` | a, b, c |  | Which phase follows which. One of: a, b, c, a, c, b. |

*Source:* Definition of a balanced set of three phases

#### Programmed three-phase wave

`ProgrammedThreePhase`. Three phases whose amplitude, frequency and phase go through points, in lines or steps: a voltage dip, a drifting grid, a jump of the angle. Harmonics and unequal phases can be added, also for a while only. The angle is the exact integral of the frequency.

**Outputs:** `phases` (3), `angle` in rad, `frequency` in Hz

| Setting | Default | Unit | |
|---|---|---|---|
| `amplitude` | 325.0 |  | Peak value of each phase, in the unit you want at the output |
| `frequency` | 50.0 | Hz | Frequency. A negative one turns backwards |
| `phase` | 0.0 | rad | Angle of phase a at the time zero. Phase a is largest at the angle zero |
| `times` | none | s | Points of the programme, in rising order. The same time twice makes a jump. Empty: nothing changes |
| `amplitude_factors` | none |  | Factor of the amplitude at each point, 1 for no change. Empty: always 1 |
| `frequency_changes` | none | Hz | What is added to the frequency at each point. Empty: nothing |
| `phase_changes` | none | rad | What is added to the angle at each point. Empty: nothing |
| `disturbance_factors` | none |  | Factor of the harmonics and of the unequal phases at each point: 0 without, 1 as they are set. Empty: always 1 |
| `shape` | lines |  | Straight lines from point to point, or each value until the next point. Before the first point its values hold, after the last one likewise. One of: lines, steps. |
| `negative_sequence` | 0.0 |  | Peak value of a set that turns backwards, as a part of the amplitude. It makes the phases unequal |
| `negative_phase` | 0.0 | rad | Its phase |
| `zero_sequence` | 0.0 |  | Peak value of a sine that all phases have in common, as a part of the amplitude |
| `zero_phase` | 0.0 | rad | Its phase |
| `harmonic_orders` | none |  | Orders of the harmonics, such as 5 and 7. Each has the order of phases that it has in a grid: 7 forward, 5 backward, 3 the same in all |
| `harmonic_parts` | none |  | Their peak values, as parts of the amplitude |
| `harmonic_phases` | none | rad | Their phases in phase a. Empty: all zero |

*Source:* Definitions of balanced sets, symmetrical components and harmonics. Harmonic h of a phase that comes later by a third of a period is later by h thirds of its own

#### Stairs

`StairGenerator`. A value that rises or falls in equal steps, once or again and again. For any other list of values take the programmed signal.

**Outputs:** `value`

| Setting | Default | Unit | |
|---|---|---|---|
| `first_value` | 0.0 |  | Value of the first stair |
| `step` | 1.0 |  | From one stair to the next, negative to go down |
| `steps` | 5 |  | How many steps there are. Stairs are one more |
| `duration` | 0.1 | s | Time on each stair |
| `delay` | 0.0 | s | Time at which it begins. The first value holds before |
| `afterwards` | stay |  | What follows the last stair: it holds, the first one comes again, or the same stairs lead back, up and down without end. One of: stay, begin again, go back. |

*Source:* Definition: first value plus number of the stair times step

#### Wave of a source

`SourceWave`. The waves that sources have in circuit simulators, as a signal: constant, damped sine, pulse, exponential rise and fall, lines through points, and a sine with a swinging frequency. Every corner is known in advance.

**Outputs:** `wave`

| Setting | Default | Unit | |
|---|---|---|---|
| `wave` | sine |  | The other settings say for which wave they count. One of: constant, sine, pulse, exponential, points, frequency modulation. |
| `offset` | 0.0 |  | Constant: the value. Sine and frequency modulation: the mean value. Pulse and exponential: the value before and after |
| `amplitude` | 1.0 |  | Sine and frequency modulation: the peak value. Pulse and exponential: how far the wave rises above the offset |
| `delay` | 0.0 | s | All but constant: time at which the wave begins. Before, it has the value of its first moment |
| `frequency` | 1000.0 | Hz | Sine and frequency modulation: the frequency, without modulation |
| `phase` | 0.0 | rad | Sine and frequency modulation: the angle at the beginning |
| `damping` | 0.0 | 1/s | Sine: how fast it dies away, as exp(-damping t) |
| `rise_time` | 1.0e-6 | s | Pulse: time for the rise, 0 for a jump |
| `width` | 0.0005 | s | Pulse: time at the top. Exponential: time from the beginning of the rise to that of the fall |
| `fall_time` | 1.0e-6 | s | Pulse: time for the fall, 0 for a jump |
| `period` | 0.0 | s | Pulse and points: time after which the wave comes again, 0 for only once |
| `rise_time_constant` | 0.0001 | s | Exponential: time constant of the rise |
| `fall_time_constant` | 0.0001 | s | Exponential: time constant of the fall |
| `times` | 0.0, 0.001 | s | Points: when they are reached, counted from the delay, in rising order. The same time twice makes a jump |
| `values` | 0.0, 1.0 |  | Points: the value at each, with straight lines between them |
| `modulation_index` | 1.0 |  | Frequency modulation: how far the angle swings, in radians. The frequency swings by this times the modulation frequency |
| `modulation_frequency` | 100.0 | Hz | Frequency modulation: how often it swings per second |
| `modulation_phase` | 0.0 | rad | Frequency modulation: angle of the swing at the beginning |

*Source:* Definitions of the independent sources: ngspice manual, sections on pulse, sinusoidal, exponential, piece-wise linear and single-frequency FM sources, compared with the program

#### Voltage source with a wave

`WaveVoltageSource`. The voltage from p to n follows a wave of its own, whatever the current: constant, damped sine, pulse, exponential, lines through points, or a sine with a swinging frequency.

**Terminals:** p, n

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `wave` | sine |  | The other settings say for which wave they count. One of: constant, sine, pulse, exponential, points, frequency modulation. |
| `offset` | 0.0 |  | Constant: the value. Sine and frequency modulation: the mean value. Pulse and exponential: the value before and after |
| `amplitude` | 1.0 |  | Sine and frequency modulation: the peak value. Pulse and exponential: how far the wave rises above the offset |
| `delay` | 0.0 | s | All but constant: time at which the wave begins. Before, it has the value of its first moment |
| `frequency` | 1000.0 | Hz | Sine and frequency modulation: the frequency, without modulation |
| `phase` | 0.0 | rad | Sine and frequency modulation: the angle at the beginning |
| `damping` | 0.0 | 1/s | Sine: how fast it dies away, as exp(-damping t) |
| `rise_time` | 1.0e-6 | s | Pulse: time for the rise, 0 for a jump |
| `width` | 0.0005 | s | Pulse: time at the top. Exponential: time from the beginning of the rise to that of the fall |
| `fall_time` | 1.0e-6 | s | Pulse: time for the fall, 0 for a jump |
| `period` | 0.0 | s | Pulse and points: time after which the wave comes again, 0 for only once |
| `rise_time_constant` | 0.0001 | s | Exponential: time constant of the rise |
| `fall_time_constant` | 0.0001 | s | Exponential: time constant of the fall |
| `times` | 0.0, 0.001 | s | Points: when they are reached, counted from the delay, in rising order. The same time twice makes a jump |
| `values` | 0.0, 1.0 |  | Points: the value at each, with straight lines between them |
| `modulation_index` | 1.0 |  | Frequency modulation: how far the angle swings, in radians. The frequency swings by this times the modulation frequency |
| `modulation_frequency` | 100.0 | Hz | Frequency modulation: how often it swings per second |
| `modulation_phase` | 0.0 | rad | Frequency modulation: angle of the swing at the beginning |

*Source:* Definitions of the independent sources: ngspice manual, sections on pulse, sinusoidal, exponential, piece-wise linear and single-frequency FM sources, compared with the program

#### Current source with a wave

`WaveCurrentSource`. The current from p through the source to n follows a wave of its own, whatever the voltage: constant, damped sine, pulse, exponential, lines through points, or a sine with a swinging frequency.

**Terminals:** p, n

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `wave` | sine |  | The other settings say for which wave they count. One of: constant, sine, pulse, exponential, points, frequency modulation. |
| `offset` | 0.0 |  | Constant: the value. Sine and frequency modulation: the mean value. Pulse and exponential: the value before and after |
| `amplitude` | 1.0 |  | Sine and frequency modulation: the peak value. Pulse and exponential: how far the wave rises above the offset |
| `delay` | 0.0 | s | All but constant: time at which the wave begins. Before, it has the value of its first moment |
| `frequency` | 1000.0 | Hz | Sine and frequency modulation: the frequency, without modulation |
| `phase` | 0.0 | rad | Sine and frequency modulation: the angle at the beginning |
| `damping` | 0.0 | 1/s | Sine: how fast it dies away, as exp(-damping t) |
| `rise_time` | 1.0e-6 | s | Pulse: time for the rise, 0 for a jump |
| `width` | 0.0005 | s | Pulse: time at the top. Exponential: time from the beginning of the rise to that of the fall |
| `fall_time` | 1.0e-6 | s | Pulse: time for the fall, 0 for a jump |
| `period` | 0.0 | s | Pulse and points: time after which the wave comes again, 0 for only once |
| `rise_time_constant` | 0.0001 | s | Exponential: time constant of the rise |
| `fall_time_constant` | 0.0001 | s | Exponential: time constant of the fall |
| `times` | 0.0, 0.001 | s | Points: when they are reached, counted from the delay, in rising order. The same time twice makes a jump |
| `values` | 0.0, 1.0 |  | Points: the value at each, with straight lines between them |
| `modulation_index` | 1.0 |  | Frequency modulation: how far the angle swings, in radians. The frequency swings by this times the modulation frequency |
| `modulation_frequency` | 100.0 | Hz | Frequency modulation: how often it swings per second |
| `modulation_phase` | 0.0 | rad | Frequency modulation: angle of the swing at the beginning |

*Source:* Definitions of the independent sources: ngspice manual, sections on pulse, sinusoidal, exponential, piece-wise linear and single-frequency FM sources, compared with the program

### Logic and time

#### Sample and hold

`SampleAndHold`. Keeps the value that a signal has when the trigger comes. With "at the edge", what is on at the start does not count. For samples at regular times take a sampled block.

**Inputs:** `signal`, `trigger`

**Outputs:** `held`

| Setting | Default | Unit | |
|---|---|---|---|
| `channels` | 1 |  | Signals that are kept together |
| `mode` | at the edge |  | At the edge: the value at which the trigger goes on is kept until the next time. While on: the output follows the signal, and keeps the last value when the trigger goes off. One of: at the edge, while on. |
| `initial` | 0.0 |  | The output before the first trigger |

*Source:* Definition

#### Set-reset flip-flop

`SetResetFlipFlop`. Goes on when "set" is on, off when "reset" is on, and otherwise stays as it is. An input that is on at the start counts.

**Inputs:** `set`, `reset`

**Outputs:** `on`, `off`

| Setting | Default | Unit | |
|---|---|---|---|
| `priority` | reset |  | Which input wins if both are on. One of: set, reset. |
| `initial` | false |  | The output at the start |

*Source:* Truth table of the set-reset latch

#### Shift register

`ShiftRegister`. When "clock" goes on, every value moves on by one place and the input takes the first. All values can be read at the same time. What is on at the start does not count as going on. While "reset" is on, nothing is taken in.

**Inputs:** `value`, `clock`, `reset`

**Outputs:** `values` (8)

| Setting | Default | Unit | |
|---|---|---|---|
| `places` | 8 |  | How many values are kept |
| `initial` | 0.0 |  | All values at the start and after a reset |

*Source:* Definition

#### Counter

`Counter`. Counts by one, up or down, each time its input goes on. What is on at the start does not count as going on. While "reset" is on, it stays at the first value.

**Inputs:** `pulses`, `reset`

**Outputs:** `value`, `last`

| Setting | Default | Unit | |
|---|---|---|---|
| `first_value` | 0 |  | Where it begins, and where a reset leads |
| `last_value` | 10 |  | Where it ends. Below the first value it counts down |
| `at_the_end` | begin again |  | What the next pulse after the last value does. One of: begin again, stay. |

*Source:* Definition

#### Change detector

`ChangeDetector`. Compares a signal with its value one sample before. The output is 1 for the one sample at which it has changed. At the first sample there is nothing to compare, so the output is 0.

**Inputs:** `signal`

**Outputs:** `changed`, `change`

| Setting | Default | Unit | |
|---|---|---|---|
| `direction` | any |  | Which changes count. One of: any, up, down. |
| `threshold` | 0.0 |  | Only a change by more than this counts |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |

*Source:* Definition

#### Monostable flip-flop

`Monostable`. Gives a pulse of fixed length each time its input goes on, or off. What is on at the start does not count as going on. The end of the pulse is known in advance, so it is exact.

**Inputs:** `trigger`

**Outputs:** `pulse`

| Setting | Default | Unit | |
|---|---|---|---|
| `duration` | 0.001 | s | Length of the pulse |
| `edge` | going on |  | What starts a pulse. One of: going on, going off, both. |
| `prolong` | false |  | A new start during a pulse makes it last the full time from then on. Otherwise it is ignored |

*Source:* Definition

#### On-off delay

`OnOffDelay`. The output goes on when the input has been on without a break for the first time, and off when it has been off for the second. Shorter pulses and gaps are left out. The output begins with 0; an input that is on at the start counts as going on then.

**Inputs:** `signal`

**Outputs:** `late`

| Setting | Default | Unit | |
|---|---|---|---|
| `on_delay` | 0.001 | s | How long the input has to be on before the output goes on |
| `off_delay` | 0.001 | s | How long the input has to be off before the output goes off |

*Source:* Definition

### Filters

#### Low-pass filter with variable time constant

`VariableLowPass`. Smooths a signal. The time constant is an input and may change at any time; the output does not jump when it does.

**Inputs:** `signal`, `time_constant` in s

**Outputs:** `filtered`

| Setting | Default | Unit | |
|---|---|---|---|
| `smallest_time_constant` | 1.0e-6 | s | A smaller time constant at the input counts as this one, because the filter would become endlessly fast |
| `initial` | 0.0 |  | The output at the start |

*Source:* Differential equation of the first order: time constant * dy/dt = signal - y

#### Sampled low-pass filter with variable time constant

`SampledLowPass`. Smooths a signal in steps. At every sample it has the value of the continuous filter whose inputs are held between the samples.

**Inputs:** `signal`, `time_constant` in s

**Outputs:** `filtered`

| Setting | Default | Unit | |
|---|---|---|---|
| `smallest_time_constant` | 1.0e-6 | s | A smaller time constant at the input counts as this one, because the filter would become endlessly fast |
| `initial` | 0.0 |  | The output at the start |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |

*Source:* Differential equation of the first order: time constant * dy/dt = signal - y. Its exact solution over one sample

#### Second-order filter with variable frequency

`VariableSecondOrderFilter`. Low-pass, high-pass, band-pass or notch filter whose frequency is an input, for example from a phase-locked loop. In the middle of its band, or far on the side it lets through, the gain is 1.

**Inputs:** `signal`, `frequency` in Hz

**Outputs:** `filtered`

| Setting | Default | Unit | |
|---|---|---|---|
| `passes` | low |  | What it lets through: frequencies below the one at the input, above it, around it, or all but those around it. One of: low, high, band, all but a band. |
| `damping` | 0.7 |  | A small value gives a peak at the frequency, or a narrow band |

*Source:* Transfer functions of the second order, w²/(s² + 2 d w s + w²) and its relatives, as two integrators whose speed follows w

#### Wrapped integrator

`WrappedIntegrator`. Integrates a signal, for example a speed to an angle. At one end of its range it goes on at the other, so that it never grows without limit and stays exact in long runs.

**Inputs:** `rate`

**Outputs:** `value`

| Setting | Default | Unit | |
|---|---|---|---|
| `lower` | 0.0 |  | Lower end of the range, which belongs to it |
| `upper` | 6.283185307179586 |  | Upper end of the range. From here the value goes on at the lower end |
| `initial` | 0.0 |  | The output at the start |

*Source:* Definition of the integral, less whole ranges

#### Sampled wrapped integrator

`SampledWrappedIntegrator`. Integrates a signal in steps, for example a speed to an angle in a controller. At one end of its range it goes on at the other. The first sample shows the initial value.

**Inputs:** `rate`

**Outputs:** `value`

| Setting | Default | Unit | |
|---|---|---|---|
| `lower` | 0.0 |  | Lower end of the range, which belongs to it |
| `upper` | 6.283185307179586 |  | Upper end of the range. From here the value goes on at the lower end |
| `initial` | 0.0 |  | The output at the start |
| `method` | forward |  | Forward: the signal is taken as constant until the next sample, and the output does not depend on it at once. Backward: as constant since the last sample. Trapezoid: as a straight line since the last sample. One of: forward, backward, trapezoid. |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |

*Source:* Rectangle and trapezoid rule, less whole ranges

### Controllers

#### RST controller

`RSTController`. R output = T reference - S measured, with polynomials in the delay of one sample. Every linear controller for one output has this form. At a limit it does not wind up. The defaults are a controller with a proportional and an integral part.

**Inputs:** `reference`, `measured`

**Outputs:** `output`

| Setting | Default | Unit | |
|---|---|---|---|
| `r` | 1.0, -1.0 |  | Coefficients of the output. First the present sample, then one sample back, and so on |
| `s` | 1.2, -1.0 |  | Coefficients of the measured value |
| `t` | 0.2 |  | Coefficients of the reference |
| `recovery` | 1.0 |  | Polynomial that takes the place of "r" while the output is at a limit. It has to be stable. The value 1 alone forgets the past at once |
| `lower_limit` | -1.0e6 |  | Smallest output |
| `upper_limit` | 1.0e6 |  | Largest output |
| `sampling_frequency` | 1000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* B. Wittenmark, K. J. Åström, K.-E. Årzén, Computer Control: An Overview, IFAC Professional Brief: polynomial design, and equation 66 for the limits

#### Smith predictor

`SmithPredictor`. A controller with a proportional and an integral part for a plant that answers only after a delay. It sees what the plant would show without the delay, from a model of the first order, so it can be as fast as without it. The plant has to be stable by itself. The delay is a whole number of samples; one that varies continuously is not possible.

**Inputs:** `reference`, `measured`

**Outputs:** `output`, `predicted`

| Setting | Default | Unit | |
|---|---|---|---|
| `proportional_gain` | 2.0 |  | Output for each unit of the error |
| `integral_gain` | 20.0 | 1/s | How fast the output grows for each unit of the error |
| `model_gain` | 1.0 |  | Measured value for each unit of the output, at rest |
| `model_time_constant` | 0.1 | s | Time constant of the plant, without its delay |
| `delay_samples` | 10 |  | Delay of the plant in samples. Only whole samples are possible, because a block has a fixed number of states. Choose the sampling frequency to match |
| `lower_limit` | -1.0e6 |  | Smallest output |
| `upper_limit` | 1.0e6 |  | Largest output |
| `sampling_frequency` | 1000.0 | Hz | How often per second the block reads its inputs |

*Source:* J. E. Normey-Rico, T. L. M. Santos, R. C. C. Flesch, B. C. Torrico, Control of dead-time process: From the Smith predictor to general multi-input multi-output dead-time compensators, Frontiers in Control Engineering 3 (2022), section 3.1

#### Adaptive controller with reference model

`AdaptiveController`. output = gain * reference - feedback * measured + offset. The gains change until the plant follows the reference like the model. For plants that behave like the first order and whose output rises with the input. Nothing is adjusted while the output is at a limit.

**Inputs:** `reference`, `measured`

**Outputs:** `output`, `model`, `gains` (3)

| Setting | Default | Unit | |
|---|---|---|---|
| `model_time_constant` | 0.1 | s | The plant should follow the reference like a filter of the first order with this time constant |
| `adaptation` | 10.0 |  | How fast both gains are adjusted. The effect grows with the square of the signals, so scale these to about 1. Too fast for the sampling makes the gains swing |
| `offset_adaptation` | 0.0 |  | How fast an offset is adjusted that cancels a constant disturbance, 0 for none |
| `dead_zone` | 0.0 |  | Errors up to this size change nothing, so that noise does not make the gains drift |
| `reference_gain` | 0.0 |  | Gain of the reference at the start |
| `feedback_gain` | 0.0 |  | Gain of the measured value at the start |
| `lower_limit` | -1.0e6 |  | Smallest output |
| `upper_limit` | 1.0e6 |  | Largest output |
| `sampling_frequency` | 1000.0 | Hz | How often per second the block reads its inputs |

*Source:* Adaptation law from a Lyapunov function: D. Giaouris, Robust and Adaptive Control Systems, course EEE8115, Newcastle University, chapter 5, equations 15 to 18, here for a plant of the first order with unknown gain. Dead zone: I. D. Landau, R. Lozano, M. M'Saad, A. Karimi, Adaptive Control, section 10.4

#### Sliding mode controller

`SlidingModeController`. output = (known + slope * rate + switching_gain * sign(s)) / plant_gain, with s = rate + slope * error, where rate is that of the error. For plants whose acceleration follows the output, such as a position. It does not need to know the disturbances, only how large they can be.

**Inputs:** `error`, `known`, `rate`

**Outputs:** `output`, `distance`

| Setting | Default | Unit | |
|---|---|---|---|
| `plant_gain` | 1.0 |  | Acceleration of the measured value for each unit of the output, as well as it is known |
| `slope` | 50.0 | 1/s | On the line the error dies away with the time constant 1/slope |
| `switching_gain` | 10.0 |  | Size of the part that switches, as an acceleration. It has to be larger than everything unknown that acts on the plant |
| `linear_gain` | 0.0 |  | Adds a part in proportion to the distance from the line, which is then reached faster from far away |
| `boundary_layer` | 0.0 |  | Within this distance from the line the output changes in proportion instead of switching. 0: it switches at every sample, which is exact but rough. Less than half of switching_gain / sampling_frequency makes it swing |
| `rate_input` | true |  | The rate of the error is an input. Otherwise it is the difference between two samples |
| `lower_limit` | -1.0e6 |  | Smallest output |
| `upper_limit` | 1.0e6 |  | Largest output |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* D. Giaouris, Robust and Adaptive Control Systems, course EEE8115, Newcastle University, chapter 5, equations 7 to 12. The boundary layer is the same law with a steep line in place of the jump

#### Voltage controller for a DC converter

`DCConverterController`. Finds the duty cycle for a wanted output voltage, through a loop for the current of the coil. It should read once in each period of the pulses, at their beginning, with pulses in the centre: there the current has its mean value. For a buck-boost converter the output voltage and its reference are negative.

**Inputs:** `voltage_reference` in V, `output_voltage` in V, `coil_current` in A, `input_voltage` in V

**Outputs:** `duty`, `current_reference` in A

| Setting | Default | Unit | |
|---|---|---|---|
| `converter` | buck |  | Kind of the converter. One of: buck, boost, buck-boost. |
| `second` | diode |  | What carries the current while the first valve is off, as in the converter. With a diode no current flows back, and a small load leaves gaps in it. One of: diode, valve. |
| `inductance` | 0.0001 | H | Inductance of its coil |
| `capacitance` | 0.0001 | F | Capacitance at its output |
| `current_bandwidth` | 10000.0 | rad/s | How fast the current of the coil follows. At most about a third of the sampling frequency |
| `voltage_bandwidth` | 1000.0 | rad/s | How fast the voltage follows, about a tenth of the bandwidth of the current. A boost or buck-boost converter needs less: when it has to give more, its output falls first |
| `current_limit` | 20.0 | A | Largest wanted current of the coil, with two valves in both directions. The ripple comes on top |
| `largest_duty` | 0.95 |  | Largest duty cycle |
| `sampling_frequency` | 20000.0 | Hz | How often per second the block reads its inputs |

*Source:* Averaged equations: L. Corradini, D. Maksimović, P. Mattavelli, R. Zane, Digital Control of High-Frequency Switched-Mode Power Converters, chapter 1. Gaps in the current: mean value of a triangle. Bandwidth as a setting: S. Lechat Sanjuan, Voltage Oriented Control of Three-Phase Boost PWM Converters, master thesis, Chalmers University of Technology, 2010, section 3.4

#### Voltage controller for a thyristor bridge

`ThyristorVoltageController`. Turns the wanted mean voltage of a bridge with six pulses into the firing angle for the thyristor pulses. The drop by overlap is added in advance, and an integral part removes the rest. A negative voltage makes the bridge an inverter.

**Inputs:** `voltage_reference` in V, `current` in A, `grid_amplitude` in V, `grid_frequency` in Hz, `voltage` in V

**Outputs:** `firing` in rad

| Setting | Default | Unit | |
|---|---|---|---|
| `grid_inductance` | 0.001 | H | Inductance of each phase of the grid. While a current changes from valve to valve it costs voltage |
| `integral_gain` | 20.0 | 1/s | How fast the measured voltage corrects what the formula does not know. 0: the formula alone, and the voltage is not read |
| `smallest_firing` | 0.1 | rad | Smallest firing angle, so that the voltage across a valve is positive when it is fired |
| `largest_firing` | 2.6 | rad | Largest firing angle. Below π by enough for a current to change its valve and for the valve to recover, or the bridge fails as an inverter |
| `sampling_frequency` | 5000.0 | Hz | How often per second the block reads its inputs |

*Source:* Mean voltage with overlap: Wikipedia, HVDC converter, section on the line-commutated six-pulse bridge

#### Voltage controller for a cycloconverter

`CycloconverterController`. Makes three voltages of low frequency from a grid, with a bridge for each direction of each current. Only one bridge of a phase has pulses, so no current circulates between them. When its current has ended, the other one takes over after a pause: at once if the wanted voltage has the other sign, otherwise after a sixth of a period without a current. The wanted frequency should stay below about a third of that of the grid.

**Inputs:** `voltage_reference` (3) in V, `current` (3) in A, `grid_amplitude` in V, `grid_frequency` in Hz

**Outputs:** `firing` (6) in rad, `enable` (6)

| Setting | Default | Unit | |
|---|---|---|---|
| `grid_inductance` | 0.001 | H | Inductance of each phase of the grid. While a current changes from valve to valve it costs voltage |
| `zero_current` | 0.1 | A | A smaller current counts as none |
| `pause` | 0.001 | s | Time without pulses before the other bridge takes over. It has to be longer than the valves need to recover, or both bridges short the grid |
| `smallest_firing` | 0.1 | rad | Smallest firing angle, so that the voltage across a valve is positive when it is fired |
| `largest_firing` | 2.6 | rad | Largest firing angle. Below π by enough for a current to change its valve and for the valve to recover, or the bridge fails as an inverter |
| `sampling_frequency` | 5000.0 | Hz | How often per second the block reads its inputs |

*Source:* Firing angles from the comparison with cosine waves, with opposite commands for both bridges: E. M. Langham, S. Hrynkiewicz, Cycloconverters and methods of operating them, EP 0030468 A1 (1981). Mean voltage with overlap: Wikipedia, HVDC converter, section on the line-commutated six-pulse bridge. The rule for the change of the bridge is our own

#### Controller for a rectifier with a power factor of one

`RectifierController`. Keeps the direct voltage of a bridge with six valves and takes sines in phase with the voltage from the grid. Power can flow back. The bridge can only raise the voltage: the direct voltage has to be above the peak value between two phases, also at the start.

**Inputs:** `voltage_reference` in V, `direct_voltage` in V, `current` (3) in A, `grid_voltage` (3) in V, `angle` in rad, `grid_frequency` in Hz

**Outputs:** `reference` (3), `current_dq` (2) in A, `current_reference` (2) in A

| Setting | Default | Unit | |
|---|---|---|---|
| `inductance` | 0.005 | H | Inductance between grid and rectifier in each phase |
| `resistance` | 0.1 | Ω | Resistance of each phase |
| `capacitance` | 0.001 | F | Capacitance at the direct voltage |
| `current_bandwidth` | 1000.0 | rad/s | How fast the currents follow, at most about a tenth of 2π times the sampling frequency |
| `voltage_bandwidth` | 100.0 | rad/s | How fast the direct voltage follows, about a tenth of the bandwidth of the currents |
| `current_limit` | 50.0 | A | Largest current vector: the peak value of one phase |
| `reactive_current` | 0.0 | A | Peak value of a current a quarter turn ahead of the voltage. 0 for a power factor of one |
| `voltage_limit` | 1.1547005383792517 |  | Longest voltage vector, 1 for half the direct voltage. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* S. Lechat Sanjuan, Voltage Oriented Control of Three-Phase Boost PWM Converters, master thesis, Chalmers University of Technology, 2010, sections 3.4 and 3.5, with the exact sampled model of a coil

#### Controller for a solar plant

`SolarPlantController`. Searches for the voltage at which the cells give most, by small steps, and keeps going in the direction in which the power rises. The bridge feeds what arrives into the grid, with the reactive power that is asked for. In a voltage dip the reactive current has priority, the search waits, and if the grid cannot take the power, the direct voltage rises a little and the boost converter takes less. Unequal phases are not treated separately.

**Inputs:** `array_voltage` in V, `array_current` in A, `direct_reference` in V, `direct_voltage` in V, `grid_current` (3) in A, `grid_voltage` (3) in V, `angle` in rad, `grid_frequency` in Hz, `reactive_power` in var

**Outputs:** `duty`, `reference` (3), `array_reference` in V, `dip`

| Setting | Default | Unit | |
|---|---|---|---|
| `boost_inductance` | 0.002 | H | Coil of the boost converter |
| `array_capacitance` | 0.0001 | F | Capacitance across the cells |
| `boost_current_limit` | 40.0 | A | Largest current of that coil |
| `array_bandwidth` | 500.0 | rad/s | How fast the voltage of the cells follows. The current of the coil is eight times as fast, so at most about a tenth of the sampling frequency |
| `start_voltage` | 300.0 | V | Voltage of the cells at which the search begins, a little below that without a load |
| `search_step` | 4.0 | V | Step of the voltage in the search. Larger steps find the best point faster and swing more around it |
| `search_interval` | 0.02 | s | Time between two steps. The power counts in its second half, so the voltage has to settle in the first |
| `inductance` | 0.005 | H | Inductance between bridge and grid in each phase |
| `resistance` | 0.1 | Ω | Resistance of each phase |
| `capacitance` | 0.001 | F | Capacitance at the direct voltage |
| `current_bandwidth` | 1500.0 | rad/s | How fast the currents in the grid follow, at most about a tenth of 2π times the sampling frequency |
| `voltage_bandwidth` | 150.0 | rad/s | How fast the direct voltage follows, about a tenth of the bandwidth of the currents |
| `voltage_limit` | 1.1547005383792517 |  | Longest voltage vector, 1 for half the direct voltage. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `grid_amplitude` | 325.0 | V | Rated peak value of a phase of the grid |
| `rated_current` | 20.0 | A | Rated peak value of the current of a phase |
| `current_limit` | 24.0 | A | Largest peak value of the current of a phase |
| `dead_band` | 0.1 |  | A voltage below its rated value by more than this part is a dip |
| `support_gain` | 2.0 |  | Reactive current in a dip, in rated currents for each rated voltage that is missing |
| `direct_margin` | 0.05 |  | Part by which the direct voltage may be too high before the boost converter takes less from the cells. At twice this it takes nothing |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* Search and structure with two stages: S. Fahad and others, An Advanced Two-Stage Grid Connected PV System: A Fractional-Order Controller, arXiv 2004.14106 (2020), here with loops designed as in the other blocks. Reactive current in a dip in proportion to the missing voltage and before the active one: Y. Guo, B. C. Pal, R. A. Jabr, Global Optimality of Inverter Dynamic Voltage Support, arXiv 2106.16096 (2021), equation 8 and the usual rule they compare with. The way the boost converter gives way is our own

#### Pitch controller

`PitchController`. Turns the blades of a wind turbine so that the rotor keeps its rated speed in strong wind. In weak wind the blades stay at the smallest pitch, and the generator has to control the speed. The gains follow from natural frequency and damping, for a generator with constant torque.

**Inputs:** `speed` in rad/s

**Outputs:** `pitch` in rad

| Setting | Default | Unit | |
|---|---|---|---|
| `rated_speed` | 1.9 | rad/s | Speed of the rotor that is held |
| `inertia` | 6.0e6 | kg*m^2 | Inertia of rotor and generator, seen from the rotor |
| `sensitivity` | 3.3e6 | W | By how much the power falls for each radian of pitch, at rated speed and power and at the smallest pitch |
| `doubling_pitch` | 0.2 | rad | Pitch at which this sensitivity has doubled. The controller gets weaker in the same measure |
| `natural_frequency` | 0.6 | rad/s | How fast the loop is |
| `damping` | 0.7 |  | Damping of the loop, 1 for no oscillation |
| `smallest_pitch` | 0.0 | rad | Pitch in weak wind, where the turbine takes the most power |
| `largest_pitch` | 1.5 | rad | Pitch at which the blades stand in the wind |
| `largest_rate` | 0.14 | rad/s | How fast the blades can turn |
| `sampling_frequency` | 100.0 | Hz | How often per second the block reads its inputs |

*Source:* D. S. Zalkind and others, Constrained Power Reference Control for Wind Turbines, arXiv 2107.10213, section 4.1: a controller with a proportional and an integral part whose gain falls with the pitch. The gains follow here from the balance of power at the shaft

#### Power tracker

`PowerTracker`. Finds the voltage at which solar cells give the most power and asks for it. A converter with a control of its input voltage has to follow within half an interval.

**Inputs:** `voltage` in V, `current` in A

**Outputs:** `voltage_reference` in V, `power` in W

| Setting | Default | Unit | |
|---|---|---|---|
| `method` | perturb and observe |  | Perturb and observe: goes on as long as the power rises, and swings around the best point. Incremental conductance: compares the change of the current with the current itself, which tells the side of the best point, and rests when it has passed it. One of: perturb and observe, incremental conductance. |
| `start_voltage` | 300.0 | V | Voltage at which the search begins, a little below that without a load |
| `step` | 4.0 | V | Step of the voltage |
| `interval` | 0.02 | s | Time between two steps. Voltage and current count in its second half |
| `tolerance` | 0.02 |  | Incremental conductance: it rests until the current has changed by this part |
| `lowest_voltage` | 0.0 | V | The search does not go below |
| `highest_voltage` | 1000.0 | V | The search does not go above |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |

*Source:* Perturb and observe: S. Fahad and others, arXiv 2004.14106 (2020). Incremental conductance: E. Kim, M. Warner, I. Bhattacharya, Adaptive Step Size Incremental Conductance Based Maximum Power Point Tracking (MPPT), arXiv 2011.07649, here with a fixed step and a rest within one step of the best point

#### Islanding detection

`IslandingDetection`. Tells a converter that the grid has been switched off and that it feeds an island: voltage, frequency or its rate of change pass a limit. If load and power match, that never happens by itself. An angle for the current that grows with the error of the frequency makes it happen, while a strong grid does not notice.

**Inputs:** `amplitude` in V, `frequency` in Hz, `reset`

**Outputs:** `island`, `angle_shift` in rad, `rate` in Hz/s

| Setting | Default | Unit | |
|---|---|---|---|
| `rated_amplitude` | 325.0 | V | Rated peak value of a phase |
| `rated_frequency` | 50.0 | Hz | Rated frequency |
| `lowest_voltage` | 0.88 |  | Lower limit of the voltage, as a part of the rated one |
| `highest_voltage` | 1.1 |  | Upper limit |
| `lowest_frequency` | 49.0 | Hz | Lower limit of the frequency |
| `highest_frequency` | 51.0 | Hz | Upper limit |
| `largest_rate` | 0.0 | Hz/s | Largest rate of change of the frequency in both directions, 0 for no limit |
| `rate_window` | 0.1 | s | Time constant over which this rate is measured |
| `delay` | 0.1 | s | How long a limit has to be passed without a break before it counts |
| `chopping` | 0.0 |  | How far the current is ahead of the voltage at the rated frequency, as a part of a quarter of a turn. It moves the frequency of an island away |
| `shift_gain` | 0.0 | s | By how much this part grows for each hertz above the rated frequency. Then an island drives its own frequency away. A load with the quality Q needs more than 4 Q / (π rated frequency) |
| `sampling_frequency` | 5000.0 | Hz | How often per second the block reads its inputs |

*Source:* W. Bower, M. Ropp, Evaluation of Islanding Detection Methods for Photovoltaic Utility-interactive Power Systems, report IEA PVPS T5-09 (2002): limits in section 4.1.1, frequency shift in 4.2.5, equations 5 and 6, here with the angle of the fundamental instead of gaps in the current

#### Grid-forming controller

`GridFormingController`. Sets the voltage of a converter like a generator does: its frequency falls with the active power, with the inertia of a rotor that is not there, and its voltage falls with the reactive power. It needs no other source and no phase-locked loop. The voltage is set directly, so a coil has to follow the converter. The current is not limited: a short circuit needs a protection.

**Inputs:** `current` (3) in A, `direct_voltage` in V, `power_reference` in W, `reactive_reference` in var

**Outputs:** `reference` (3), `angle` in rad, `frequency` in Hz, `active` in W, `reactive` in var

| Setting | Default | Unit | |
|---|---|---|---|
| `rated_frequency` | 50.0 | Hz | Frequency at the wanted power |
| `rated_amplitude` | 325.0 | V | Peak value of a phase at the wanted reactive power |
| `rated_power` | 10000.0 | W | Power to which the droops refer |
| `frequency_droop` | 0.02 |  | Part of the rated frequency by which it falls when the rated power is given beyond the wanted one. Converters side by side share a load in inverse proportion to it |
| `voltage_droop` | 0.05 |  | The same for the voltage and the reactive power |
| `inertia_constant` | 2.0 | s | Energy that a rotor would hold, divided by the rated power. With 0 the frequency follows the power at once |
| `voltage_time` | 0.05 | s | Time constant with which the voltage follows the reactive power |
| `virtual_resistance` | 0.2 | Ω | The voltage falls with the current as if this resistance were there, without losses. It damps: with 0, converters at a short line can swing against each other more and more |
| `virtual_inductance` | 0.0 | H | The same with an inductance, at the present frequency. It helps converters at a short line to share |
| `voltage_limit` | 1.1547005383792517 |  | Longest voltage vector, 1 for half the direct voltage. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `start_angle` | 0.0 | rad | Angle of the voltage at the start |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* B. K. Poolla, D. Groß, F. Dörfler, Placement and Implementation of Grid-Forming and Grid-Following Virtual Inertia and Fast Frequency Response, arXiv 1807.01942, equation 4. Droop with a low-pass filter is the same: Y. Li, Y. Gu, T. C. Green, arXiv 2105.13094, section II

### Machines

#### Wind turbine

`WindTurbine`. Torque and power of the rotor of a wind turbine. The power coefficient depends on the tip speed ratio and on the pitch of the blades; its best value is 0.438 at a ratio of 6.3 without pitch. A formula for turbines in general, not for a certain one. Below a ratio of 1 it does not hold, and the torque stays as it is there.

**Inputs:** `wind_speed` in m/s, `speed` in rad/s, `pitch` in rad

**Outputs:** `torque` in N*m, `power` in W, `power_coefficient`, `tip_speed_ratio`

| Setting | Default | Unit | |
|---|---|---|---|
| `radius` | 40.0 | m | Length of a blade with half of the hub |
| `air_density` | 1.225 | kg/m³ | Density of the air |

*Source:* A. Al Ameri, A. Ounissa, C. Nichita, A. Djamal, Power Loss Analysis for Wind Power Grid Integration Based on Weibull Distribution, Energies 10 (2017) 463, equations 1 to 4, with the pitch in degrees and the denominator 1 + pitch³


## Machines and drives

### Shafts and loads

#### Shaft

`Shaft`. A stiff turning mass with friction. It adds the torques of its machines and gives angle and speed. The angle counts on over many turns.

**Inputs:** `torque` in N*m, `load` in N*m

**Outputs:** `angle` in rad, `speed` in rad/s

| Setting | Default | Unit | |
|---|---|---|---|
| `inertia` | 0.01 | kg*m^2 | Inertia of everything that turns |
| `viscous_friction` | 0.001 | N*m*s/rad | Friction torque that grows with the speed, per speed |
| `dry_friction` | 0.0 | N*m | Friction torque that does not depend on the speed. At rest it holds the shaft until the other torques exceed it |
| `torques` | 1 |  | How many machines drive the shaft |
| `initial_speed` | 0.0 | rad/s | Speed at the start |
| `initial_angle` | 0.0 | rad | Angle at the start |

*Source:* Newton's second law for a turning body. Dry friction with a true standstill: D. Karnopp, Computer Simulation of Stick-Slip Friction in Mechanical Dynamic Systems, Journal of Dynamic Systems, Measurement, and Control 107 (1985), pages 100-103

### Machines

#### Induction machine

`InductionMachine`. An asynchronous machine with a cage or a wound rotor. Its main flux can saturate, along a curve that was measured or calculated. Iron loss, placed beside the flux linkage of the rotor, and a temperature of the stator winding are options. The crowding of the current in deep rotor bars is left out.

**Inputs:** `voltage` (3) in V, `angle` in rad, `speed` in rad/s

**Outputs:** `current` (3) in A, `torque` in N*m, `stator_flux` (2) in V*s, `rotor_flux` (2) in V*s

| Setting | Default | Unit | |
|---|---|---|---|
| `rotor` | cage |  | A cage, or a winding with slip rings and ports of its own. One of: cage, wound. |
| `resistance` | 1.0 | Ω | Resistance of one phase of the stator |
| `rotor_resistance` | 0.8 | Ω | Resistance of one phase of the rotor, referred to the stator |
| `leakage_inductance` | 0.005 | H | Leakage inductance of one phase of the stator |
| `rotor_leakage_inductance` | 0.005 | H | Leakage inductance of one phase of the rotor, referred to the stator |
| `magnetising_inductance` | 0.15 | H | Main flux linkage per magnetising current, without saturation |
| `saturation_current` | none | A | Magnetising currents of the saturation curve, peak values of one phase, rising. An empty list means no saturation |
| `saturation_flux` | none | V*s | Main flux linkages that belong to them, peak values of one phase, rising. The curve replaces the magnetising inductance. It begins at zero and goes on straight after its last point |
| `turns_ratio` | 1.0 |  | Effective turns of the stator per turn of a wound rotor |
| `pole_pairs` | 2 |  | Pairs of poles |
| `connection` | star |  | Connection of the windings. With a neutral, voltages count against it. One of: star, star with neutral, delta. |
| `saturation_shape` | straight |  | How the points of the saturation curve are joined: by straight lines, or by a curve without corners. One of: straight, smooth. |
| `iron_resistance` | 0.0 | Ω | Resistance beside the induced voltage of a phase, in which the iron loss arises. 0 for no iron loss |
| `iron_frequency` | 50.0 | Hz | Frequency at which the iron resistance has this value |
| `hysteresis_share` | 0.0 |  | Part of the iron loss at that frequency which comes from hysteresis and grows with the frequency. The rest, from eddy currents, grows with its square |
| `temperature_input` | false |  | Read the temperature of the copper from an input, and give copper and iron loss as outputs |
| `temperature_coefficient` | 0.0039 | 1/K | How much more resistance the stator winding has for each kelvin, as a part of its value |
| `reference_temperature` | 293.15 | K | Temperature at which the resistance has the given value |

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on symmetrical induction machines. Saturation: the main flux keeps the direction of the magnetising current and follows its no-load curve. Iron loss: N. Diringer, Iron Losses in PMSMs, ELSYS Note 13, Technische Hochschule Nürnberg 2024. Copper: the resistance grows in a straight line with the temperature

#### Permanent-magnet machine

`PermanentMagnetMachine`. A synchronous machine with magnets in the rotor and sinusoidal flux. Different inductances in d and q describe buried magnets. Iron loss and a temperature of the copper are options. Saturation is left out; the machine from tables has it.

**Inputs:** `voltage` (3) in V, `angle` in rad, `speed` in rad/s

**Outputs:** `current` (3) in A, `torque` in N*m

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.05 | Ω | Resistance of one phase of the stator |
| `inductance_d` | 0.0005 | H | Inductance in the d axis |
| `inductance_q` | 0.001 | H | Inductance in the q axis |
| `zero_inductance` | 0.0002 | H | Inductance for a current that is the same in all phases. It counts with a neutral or in delta |
| `magnet_flux` | 0.1 | V*s | Flux linkage of one phase with the magnets, largest value |
| `pole_pairs` | 4 |  | Pairs of poles |
| `connection` | star |  | Connection of the windings. With a neutral, voltages count against it. One of: star, star with neutral, delta. |
| `iron_resistance` | 0.0 | Ω | Resistance beside the induced voltage of a phase, in which the iron loss arises. 0 for no iron loss |
| `iron_frequency` | 50.0 | Hz | Frequency at which the iron resistance has this value |
| `hysteresis_share` | 0.0 |  | Part of the iron loss at that frequency which comes from hysteresis and grows with the frequency. The rest, from eddy currents, grows with its square |
| `temperature_input` | false |  | Read the temperature of the copper from an input, and give copper and iron loss as outputs |
| `temperature_coefficient` | 0.0039 | 1/K | How much more resistance the stator winding has for each kelvin, as a part of its value |
| `reference_temperature` | 293.15 | K | Temperature at which the resistance has the given value |

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on permanent-magnet AC machines. Iron loss: N. Diringer, Iron Losses in PMSMs, ELSYS Note 13, Technische Hochschule Nürnberg 2024. Copper: the resistance grows in a straight line with the temperature

#### Synchronous reluctance machine

`SynchronousReluctanceMachine`. A synchronous machine without magnets or a winding in the rotor. Its torque comes from the difference between the inductances in d and q. Iron loss and a temperature of the copper are options. Saturation, which matters in real ones, is left out; the machine from tables has it.

**Inputs:** `voltage` (3) in V, `angle` in rad, `speed` in rad/s

**Outputs:** `current` (3) in A, `torque` in N*m

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.5 | Ω | Resistance of one phase of the stator |
| `inductance_d` | 0.1 | H | Inductance in the d axis |
| `inductance_q` | 0.02 | H | Inductance in the q axis |
| `zero_inductance` | 0.005 | H | Inductance for a current that is the same in all phases. It counts with a neutral or in delta |
| `pole_pairs` | 2 |  | Pairs of poles |
| `connection` | star |  | Connection of the windings. With a neutral, voltages count against it. One of: star, star with neutral, delta. |
| `iron_resistance` | 0.0 | Ω | Resistance beside the induced voltage of a phase, in which the iron loss arises. 0 for no iron loss |
| `iron_frequency` | 50.0 | Hz | Frequency at which the iron resistance has this value |
| `hysteresis_share` | 0.0 |  | Part of the iron loss at that frequency which comes from hysteresis and grows with the frequency. The rest, from eddy currents, grows with its square |
| `temperature_input` | false |  | Read the temperature of the copper from an input, and give copper and iron loss as outputs |
| `temperature_coefficient` | 0.0039 | 1/K | How much more resistance the stator winding has for each kelvin, as a part of its value |
| `reference_temperature` | 293.15 | K | Temperature at which the resistance has the given value |

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on synchronous machines, without the windings of the rotor. Iron loss: N. Diringer, Iron Losses in PMSMs, ELSYS Note 13, Technische Hochschule Nürnberg 2024. Copper: the resistance grows in a straight line with the temperature

#### Machine with magnets and field winding

`HybridExcitationMachine`. A synchronous machine whose field winding strengthens or weakens the flux of its magnets. All quantities of the field winding are its own, not referred to the stator. Iron loss and a temperature of the copper are options, saturation is left out.

**Inputs:** `voltage` (3) in V, `angle` in rad, `speed` in rad/s, `field_voltage` in V

**Outputs:** `current` (3) in A, `torque` in N*m, `field_current` in A

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.05 | Ω | Resistance of one phase of the stator |
| `inductance_d` | 0.0006 | H | Inductance in the d axis |
| `inductance_q` | 0.0008 | H | Inductance in the q axis |
| `zero_inductance` | 0.0002 | H | Inductance for a current that is the same in all phases. It counts with a neutral or in delta |
| `magnet_flux` | 0.06 | V*s | Flux linkage of one phase with the magnets, largest value |
| `mutual_inductance` | 0.005 | H | Flux linkage of one phase per ampere in the field winding, largest value |
| `field_resistance` | 5.0 | Ω | Resistance of the field winding |
| `field_inductance` | 0.2 | H | Inductance of the field winding |
| `pole_pairs` | 4 |  | Pairs of poles |
| `connection` | star |  | Connection of the windings. With a neutral, voltages count against it. One of: star, star with neutral, delta. |
| `iron_resistance` | 0.0 | Ω | Resistance beside the induced voltage of a phase, in which the iron loss arises. 0 for no iron loss |
| `iron_frequency` | 50.0 | Hz | Frequency at which the iron resistance has this value |
| `hysteresis_share` | 0.0 |  | Part of the iron loss at that frequency which comes from hysteresis and grows with the frequency. The rest, from eddy currents, grows with its square |
| `temperature_input` | false |  | Read the temperature of the copper from an input, and give copper and iron loss as outputs |
| `temperature_coefficient` | 0.0039 | 1/K | How much more resistance the stator winding has for each kelvin, as a part of its value |
| `reference_temperature` | 293.15 | K | Temperature at which the resistance has the given value |

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on synchronous machines, with a field winding and a constant flux of the magnets added in d. Iron loss: N. Diringer, Iron Losses in PMSMs, ELSYS Note 13, Technische Hochschule Nürnberg 2024. Copper: the resistance grows in a straight line with the temperature

#### Permanent-magnet machine from tables

`PermanentMagnetTableMachine`. A permanent-magnet or reluctance machine whose flux linkages were calculated or measured, with saturation, cross-coupling and, with several angles, the ripple of the torque. A table that no machine can have is refused, with the place. Beyond the table it goes on with the smallest inductance in it. Between two points of the table everything is smooth; at the points the inductance can jump a little, the less the closer they are.

**Inputs:** `voltage` (3) in V, `angle` in rad, `speed` in rad/s

**Outputs:** `current` (3) in A, `torque` in N*m

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.02 | Ω | Resistance of one phase of the stator |
| `current_d` | -200.0, -150.0, -100.0, -50.0, 0.0, 50.0 | A | Currents d of the table, rising, with zero among them |
| `current_q` | 0.0, 40.0, 80.0, 120.0, 160.0, 200.0 | A | Currents q of the table, rising. If they begin at zero, the other half is the mirror image |
| `flux_d` | table | V*s | Flux linkage d: a row for each current d and a column for each current q. With several angles, one block of rows after the other |
| `flux_q` | table | V*s | Flux linkage q in the same places |
| `angles` | 1 |  | Number of angles in the table, odd and evenly spread over one period of the angle. 1 for a flux that is the same for all angles |
| `angle_periods` | 6 |  | How often the table repeats in one electrical turn |
| `torque` | table | N*m | Torque in the same places, if it was calculated or measured as well. An empty table means the torque that fits to the flux linkages. On average over the angles both have to agree. Only this table can hold the torque without any current, because the flux linkages do not show it |
| `allowed_mismatch` | 0.1 |  | How well the tables have to fit together: the largest contradiction between flux d and flux q as a part of the inductance, and between torque and flux as a part of the largest torque |
| `zero_inductance` | 0.0001 | H | Inductance for a current that is the same in all phases. It counts with a neutral or in delta |
| `pole_pairs` | 4 |  | Pairs of poles |
| `connection` | star |  | Connection of the windings. With a neutral, voltages count against it. One of: star, star with neutral, delta. |
| `iron_resistance` | 0.0 | Ω | Resistance beside the induced voltage of a phase, in which the iron loss arises. 0 for no iron loss |
| `iron_frequency` | 50.0 | Hz | Frequency at which the iron resistance has this value |
| `hysteresis_share` | 0.0 |  | Part of the iron loss at that frequency which comes from hysteresis and grows with the frequency. The rest, from eddy currents, grows with its square |
| `temperature_input` | false |  | Read the temperature of the copper from an input, and give copper and iron loss as outputs |
| `temperature_coefficient` | 0.0039 | 1/K | How much more resistance the stator winding has for each kelvin, as a part of its value |
| `reference_temperature` | 293.15 | K | Temperature at which the resistance has the given value |

*Source:* Currents and torque as slopes of one energy function: J. Li, T. Foißner, F. Martin, A. Piippo, M. Hinkkanen, Gradient Networks for Magnetic Modeling of Synchronous Machines, arXiv 2602.14947. The function through the points of a table is derived here. Iron loss: N. Diringer, Iron Losses in PMSMs, ELSYS Note 13, Technische Hochschule Nürnberg 2024. Copper: the resistance grows in a straight line with the temperature

#### Synchronous machine

`SynchronousMachine`. A synchronous machine with a field winding, for generators and large drives. It has one stator winding with three phases, or two of them for six phases. Damper windings, saturation of the main flux, iron loss and a temperature of the stator winding are options. The quantities of the field winding are its own, not referred to the stator.

**Inputs:** `voltage` (3) in V, `angle` in rad, `speed` in rad/s, `field_voltage` in V

**Outputs:** `current` (3) in A, `torque` in N*m, `field_current` in A

| Setting | Default | Unit | |
|---|---|---|---|
| `stars` | 1 |  | Number of windings with three phases in the stator: 1, or 2 for six phases |
| `star_shift` | 0.5235987755982988 | rad | Electrical angle by which the second winding lies ahead of the first |
| `resistance` | 0.3 | Ω | Resistance of one phase of the stator |
| `leakage_inductance` | 0.003 | H | Leakage inductance of one phase of the stator |
| `mutual_leakage_inductance` | 0.0 | H | Leakage flux linkage d or q of one star per ampere d or q in either star, on top of the leakage inductance. It counts with two stars |
| `zero_inductance` | 0.002 | H | Inductance for a current that is the same in all phases. It counts with a neutral or in delta |
| `magnetising_inductance_d` | 0.08 | H | Main flux linkage per magnetising current in d, without saturation |
| `magnetising_inductance_q` | 0.04 | H | Main flux linkage per magnetising current in q, without saturation |
| `saturation_current` | none | A | Magnetising currents in d of the saturation curve, peak values of one phase, rising. An empty list means no saturation |
| `saturation_flux` | none | V*s | Main flux linkages that belong to them, peak values of one phase, rising. A curve without corners joins the points. It replaces the inductance in d, and that in q keeps its ratio to it |
| `field_ratio` | 5.0 |  | Current in d, as a peak value of the stator, that magnetises as much as one ampere in the field winding |
| `field_resistance` | 2.0 | Ω | Resistance of the field winding |
| `field_leakage_inductance` | 0.4 | H | Leakage inductance of the field winding |
| `initial_field_current` | 0.0 | A | Current in the field winding at the start, with all other currents zero |
| `dampers` | true |  | Damper windings in the rotor |
| `damper_resistance_d` | 1.0 | Ω | Resistance of the damper winding d, referred to the stator |
| `damper_leakage_inductance_d` | 0.004 | H | Leakage inductance of the damper winding d, referred to the stator |
| `damper_resistance_q` | 1.0 | Ω | Resistance of the damper winding q, referred to the stator |
| `damper_leakage_inductance_q` | 0.004 | H | Leakage inductance of the damper winding q, referred to the stator |
| `pole_pairs` | 2 |  | Pairs of poles |
| `connection` | star |  | Connection of the windings. With a neutral, voltages count against it. One of: star, star with neutral, delta. |
| `iron_resistance` | 0.0 | Ω | Resistance beside the induced voltage of a phase, in which the iron loss arises. 0 for no iron loss |
| `iron_frequency` | 50.0 | Hz | Frequency at which the iron resistance has this value |
| `hysteresis_share` | 0.0 |  | Part of the iron loss at that frequency which comes from hysteresis and grows with the frequency. The rest, from eddy currents, grows with its square |
| `temperature_input` | false |  | Read the temperature of the copper from an input, and give copper and iron loss as outputs |
| `temperature_coefficient` | 0.0039 | 1/K | How much more resistance the stator winding has for each kelvin, as a part of its value |
| `reference_temperature` | 293.15 | K | Temperature at which the resistance has the given value |

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on synchronous machines. Two stars: N. Amiri, S. Ebrahimi, J. Jatskevich, H. W. Dommel, Voltage-Behind-Reactance Model of Six-Phase Synchronous Machine Considering Stator Mutual Leakage Inductance, IPST 2015. Saturation from one coenergy function of both axes is derived here. Iron loss: N. Diringer, Iron Losses in PMSMs, ELSYS Note 13, Technische Hochschule Nürnberg 2024. Copper: the resistance grows in a straight line with the temperature

#### Synchronous machine from tables

`SynchronousTableMachine`. A synchronous machine with a field winding whose flux linkages were calculated or measured over the currents d, q and field, with saturation and cross-coupling of all three. Tables that no machine can have are refused, with the place. Beyond the table it goes on with the smallest inductances in it. Between two points of the table everything is smooth; at the points the inductance can jump a little, the less the closer they are. The change with the angle and damper windings are left out.

**Inputs:** `voltage` (3) in V, `angle` in rad, `speed` in rad/s, `field_voltage` in V

**Outputs:** `current` (3) in A, `torque` in N*m, `field_current` in A

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.02 | Ω | Resistance of one phase of the stator |
| `current_d` | -120.0, -60.0, 0.0, 60.0, 120.0 | A | Currents d of the table, rising, with zero among them |
| `current_q` | 0.0, 60.0, 120.0 | A | Currents q of the table, rising. If they begin at zero, the other half is the mirror image |
| `current_field` | 0.0, 5.0, 10.0 | A | Currents of the field winding in the table, rising. If they begin at zero, the other half follows from changed poles, and the currents d have to go equally far in both directions |
| `flux_d` | table | V*s | Flux linkage d: a row for each current d and a column for each current q, one block of rows for each field current after the other |
| `flux_q` | table | V*s | Flux linkage q in the same places |
| `flux_field` | table | V*s | Flux linkage of the field winding in the same places, with its own turns, not referred to the stator |
| `allowed_mismatch` | 0.1 |  | How well the tables have to fit together: the largest contradiction between two flux linkages as a part of the inductance |
| `zero_inductance` | 0.0001 | H | Inductance for a current that is the same in all phases. It counts with a neutral or in delta |
| `field_resistance` | 2.0 | Ω | Resistance of the field winding |
| `initial_field_current` | 4.0 | A | Current in the field winding at the start, within the table, with all other currents zero |
| `pole_pairs` | 4 |  | Pairs of poles |
| `connection` | star |  | Connection of the windings. With a neutral, voltages count against it. One of: star, star with neutral, delta. |
| `iron_resistance` | 0.0 | Ω | Resistance beside the induced voltage of a phase, in which the iron loss arises. 0 for no iron loss |
| `iron_frequency` | 50.0 | Hz | Frequency at which the iron resistance has this value |
| `hysteresis_share` | 0.0 |  | Part of the iron loss at that frequency which comes from hysteresis and grows with the frequency. The rest, from eddy currents, grows with its square |
| `temperature_input` | false |  | Read the temperature of the copper from an input, and give copper and iron loss as outputs |
| `temperature_coefficient` | 0.0039 | 1/K | How much more resistance the stator winding has for each kelvin, as a part of its value |
| `reference_temperature` | 293.15 | K | Temperature at which the resistance has the given value |

*Source:* Flux linkages over the three currents: Y. Bergheim, F. Jonczyk, R. Scheer, J. Andert, FPGA-Based Real-Time Simulation of Externally Excited Synchronous Machines, Energies 19 (2026) 1661. That they are slopes of one function, and the function through the points, is derived here as in the permanent-magnet machine from tables. Iron loss: N. Diringer, Iron Losses in PMSMs, ELSYS Note 13, Technische Hochschule Nürnberg 2024. Copper: the resistance grows in a straight line with the temperature

#### Induction machine from tables

`InductionTableMachine`. An asynchronous machine with a cage or a wound rotor whose main flux and rotor leakage flux were calculated or measured. Both can saturate and weaken each other, as in machines with closed or skewed slots of the rotor. The tables count the sizes of the currents, so the machine is right at every slip and in every transient. The leakage of the stator is constant. Beyond the tables only a constant inductance is left. Between two points of the table everything is smooth; at the points the inductance can jump a little, the less the closer they are. The crowding of the current in deep rotor bars is left out.

**Inputs:** `voltage` (3) in V, `angle` in rad, `speed` in rad/s

**Outputs:** `current` (3) in A, `torque` in N*m, `stator_flux` (2) in V*s, `rotor_flux` (2) in V*s

| Setting | Default | Unit | |
|---|---|---|---|
| `rotor` | cage |  | A cage, or a winding with slip rings and ports of its own. One of: cage, wound. |
| `resistance` | 1.0 | Ω | Resistance of one phase of the stator |
| `rotor_resistance` | 0.8 | Ω | Resistance of one phase of the rotor, referred to the stator |
| `leakage_inductance` | 0.005 | H | Leakage inductance of one phase of the stator |
| `magnetising_current` | 0.0, 3.0, 6.0, 12.0, 24.0 | A | Magnetising currents of the tables, rising from zero: peak values of the sum of the currents of stator and rotor |
| `rotor_current_size` | 0.0, 10.0, 25.0, 60.0 | A | Rotor currents of the tables, rising from zero: peak values, referred to the stator |
| `main_flux` | table | V*s | Main flux linkage, peak value of one phase: a row for each magnetising current and a column for each rotor current. Zero in the first row |
| `rotor_leakage_flux` | table | V*s | Leakage flux linkage of the rotor in the same places, referred to the stator. Zero in the first column |
| `allowed_mismatch` | 0.1 |  | How well the tables have to fit together: the largest contradiction between both as a part of the inductance |
| `turns_ratio` | 1.0 |  | Effective turns of the stator per turn of a wound rotor |
| `pole_pairs` | 2 |  | Pairs of poles |
| `connection` | star |  | Connection of the windings. With a neutral, voltages count against it. One of: star, star with neutral, delta. |
| `iron_resistance` | 0.0 | Ω | Resistance beside the induced voltage of a phase, in which the iron loss arises. 0 for no iron loss |
| `iron_frequency` | 50.0 | Hz | Frequency at which the iron resistance has this value |
| `hysteresis_share` | 0.0 |  | Part of the iron loss at that frequency which comes from hysteresis and grows with the frequency. The rest, from eddy currents, grows with its square |
| `temperature_input` | false |  | Read the temperature of the copper from an input, and give copper and iron loss as outputs |
| `temperature_coefficient` | 0.0039 | 1/K | How much more resistance the stator winding has for each kelvin, as a part of its value |
| `reference_temperature` | 293.15 | K | Temperature at which the resistance has the given value |

*Source:* Main flux and rotor leakage flux over the sizes of two currents, and the condition that they belong to one energy: M. Hinkkanen, A.-K. Repo, M. Ranta, J. Luomi, Small-Signal Modeling of Mutual Saturation in Induction Machines, IEEE Transactions on Industry Applications 46 (2010) 965-973. The function through the points and the way back to the currents are derived here. Iron loss: N. Diringer, Iron Losses in PMSMs, ELSYS Note 13, Technische Hochschule Nürnberg 2024. Copper: the resistance grows in a straight line with the temperature

#### Brushless DC machine

`BrushlessMachine`. A machine with magnets whose induced voltage is a trapezoid, fed in six steps. Saturation and iron loss are left out.

**Inputs:** `voltage` (3) in V, `angle` in rad, `speed` in rad/s

**Outputs:** `current` (3) in A, `torque` in N*m

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.2 | Ω | Resistance of one phase of the stator |
| `inductance` | 0.0005 | H | Inductance of one phase less the mutual inductance to another one, or half of what is measured between two terminals of a star |
| `zero_inductance` | 0.0003 | H | Inductance for a current that is the same in all phases. It counts with a neutral or in delta |
| `voltage_constant` | 0.05 | V*s/rad | Flat top of the voltage induced in one phase, per speed of the shaft |
| `flat_part` | 0.6666666666666666 |  | How much of each half wave is flat. 2/3 is 120 degrees, 0 gives a triangle |
| `pole_pairs` | 4 |  | Pairs of poles |
| `connection` | star |  | Connection of the windings. With a neutral, voltages count against it. One of: star, star with neutral, delta. |

*Source:* P. Pillay, R. Krishnan, Modeling, Simulation, and Analysis of Permanent-Magnet Motor Drives, Part II: The Brushless DC Motor Drive, IEEE Transactions on Industry Applications 25 (1989), pages 274-279

#### Switched reluctance machine

`SwitchedReluctanceMachine`. A machine with teeth on stator and rotor, whose phases are fed one after the other. Its flux saturates and comes from a formula or a table. The phases do not influence each other; iron loss is left out.

**Inputs:** `voltage` (3) in V, `angle` in rad, `speed` in rad/s

**Outputs:** `current` (3) in A, `torque` in N*m, `flux` (3) in V*s

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | Number of phases |
| `rotor_poles` | 4 |  | Poles of the rotor. Each phase pulls this many times in a turn |
| `resistance` | 0.5 | Ω | Resistance of one phase of the stator |
| `flux_from` | formula |  | Where the flux linkage comes from. The formula needs three numbers, the table measured or calculated points. One of: formula, table. |
| `aligned_inductance` | 0.06 | H | Formula: inductance for small currents where the poles face each other |
| `unaligned_inductance` | 0.008 | H | Formula: inductance for small currents where a pole faces a gap |
| `saturation_flux` | 0.5 | V*s | Formula: flux linkage that a large current approaches |
| `table_current` | 2.0, 5.0, 10.0, 20.0 | A | Table: currents of its rows, rising. Zero current means zero flux and has no row |
| `table_angle` | 0.0, 0.7, 1.4, 2.1, 3.141592653589793 | rad | Table: electrical angles of its columns, rising, from 0 where the poles face each other to π. The other half is its mirror image |
| `table_flux` | table | V*s | Table: flux linkage for each current and angle. Straight lines between the currents, smooth curves over the angle. Beyond the last current it goes on straight |

*Source:* Formula for the flux linkage: L. Wang, K. T. Lionel, P. Chen, L. Yang, Parameter Identification of Nonlinear Flux-Linkage Model for Switched Reluctance Motor, Journal of Engineering Science and Technology Review 17 (2024) 2. Tables, coenergy and torque: Š. Mašić, J. Žorda, S. Smaka, Computation of Static, Steady-state and Dynamic Characteristics of the Switched Reluctance Motor, Automatika 43 (2002) 3-4

### Machine measurements

#### Machine measurement

`MachineMeasurement`. Power at the terminals and on the shaft, and voltages and currents in the axes d and q of the rotor. All values are those of the instant. For windings in delta, d and q belong to the terminals, not to the windings.

**Inputs:** `voltage` (3) in V, `current` (3) in A, `torque` in N*m, `angle` in rad, `speed` in rad/s

**Outputs:** `voltage_dq0` (3) in V, `current_dq0` (3) in A, `current_amplitude` in A, `electrical_power` in W, `reactive_power` in var, `mechanical_power` in W

| Setting | Default | Unit | |
|---|---|---|---|
| `pole_pairs` | 2 |  | Pairs of poles |

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on reference-frame theory. Reactive power of the instant: H. Akagi, Y. Kanazawa, A. Nabae, Instantaneous Reactive Power Compensators Comprising Switching Devices without Energy Storage Components, IEEE Transactions on Industry Applications IA-20 (1984), pages 625-630

#### Slip measurement

`SlipMeasurement`. Slip of an induction machine from the speed at which its rotor flux turns, also while voltage and speed change. Not for a rotor that is fed by a source of its own.

**Inputs:** `torque` in N*m, `rotor_flux` (2) in V*s, `speed` in rad/s

**Outputs:** `slip`, `field_speed` in rad/s, `flux` in V*s

| Setting | Default | Unit | |
|---|---|---|---|
| `rotor_resistance` | 0.8 | Ω | Resistance of one phase of the rotor with everything in series, referred to the stator |
| `pole_pairs` | 2 |  | Pairs of poles |

*Source:* D. W. Novotny, T. A. Lipo, Vector Control and Dynamics of AC Drives, chapter on field orientation: slip speed = rotor resistance * torque / (3/2 pole pairs * rotor flux squared)

#### Incremental encoder

`IncrementalEncoder`. Two channels, a and b, with a number of pulses in each turn. When the shaft turns forward, a leads b by a quarter of a pulse. The index is on for one quarter of a pulse in each turn.

**Inputs:** `angle` in rad

**Outputs:** `a`, `b`, `index`

| Setting | Default | Unit | |
|---|---|---|---|
| `lines` | 1024 |  | Pulses of each channel in one turn. Counting all edges gives four times as many steps |
| `offset` | 0.0 | rad | Angle of the shaft at which the index pulse begins |
| `largest_step` | 0.0 | s | Longest step of the solver, 0 for no limit. A shaft that turns back within one step can cross an edge twice, which a long step does not see |

*Source:* Signals of both channels: Freescale Semiconductor, Encoder Position and Speed Sensing Utilizing the Quad Timer on the MC56F827xx DSCs, application note AN4813, 2013

#### Quadrature decoder

`QuadratureDecoder`. Counts all four edges of each pulse of an incremental encoder, up or down. The angle counts from where the shaft stood at the start until the index comes, and is right from then on. The speed is the way between the last edges of two samples by the exact time between them, so it is good at high and at low speed.

**Inputs:** `a`, `b`, `index`

**Outputs:** `angle` in rad, `speed` in rad/s, `found`, `lost`

| Setting | Default | Unit | |
|---|---|---|---|
| `lines` | 1024 |  | Pulses of each channel in one turn |
| `offset` | 0.0 | rad | Angle at which the index begins |
| `sampling_frequency` | 10000.0 | Hz | How often per second the speed is calculated |

*Source:* Edges by the time between them: Freescale Semiconductor, Encoder Position and Speed Sensing Utilizing the Quad Timer on the MC56F827xx DSCs, application note AN4813, 2013. Counting of all edges: D. Collins, How are encoders used for speed measurement?, motioncontroltips.com

#### Hall sensors

`HallSensors`. Three switches that are on while a north pole of the rotor is nearer than a quarter of an electrical turn. Together they tell in which sixth of an electrical turn the rotor stands.

**Inputs:** `angle` in rad

**Outputs:** `hall` (3)

| Setting | Default | Unit | |
|---|---|---|---|
| `pole_pairs` | 4 |  | Pairs of poles |
| `misplacement` | 0.0, 0.0, 0.0 | rad | By which electrical angle each of the three sensors sits too far forward |
| `largest_step` | 0.0 | s | Longest step of the solver, 0 for no limit. A shaft that turns back within one step can cross an edge twice, which a long step does not see |

*Source:* Freescale Semiconductor, BLDC Motor Control with Hall Effect Sensors Using the 9S08MP, application note AN4058, 2010. Here each sensor sits at the axis of its phase, so that no table is needed

#### Hall decoder

`HallDecoder`. Angle and speed of a shaft from three Hall sensors. The speed is a sixth of an electrical turn by the time that it took. Until two edges in the same direction have been seen, the angle is the middle of the present sixth. The angle is right within one pair of poles, but which pair it is stays unknown.

**Inputs:** `hall` (3)

**Outputs:** `angle` in rad, `speed` in rad/s, `valid`

| Setting | Default | Unit | |
|---|---|---|---|
| `pole_pairs` | 4 |  | Pairs of poles |

*Source:* Speed from the length of a pulse: Freescale Semiconductor, BLDC Motor Control with Hall Effect Sensors Using the 9S08MP, application note AN4058, 2010

#### Inductive position sensor

`InductivePositionSensor`. Sine and cosine of the angle of a shaft, without the high frequency that carries them inside the sensor. Unequal amplitudes, offsets and a wrong distance of the coils can be set. The resolver converter turns the signals into an angle.

**Inputs:** `angle` in rad

**Outputs:** `sine` in V, `cosine` in V

| Setting | Default | Unit | |
|---|---|---|---|
| `periods` | 4 |  | Periods of sine and cosine in one turn of the shaft: the number of lobes of the target. Often the same as the pairs of poles |
| `amplitude` | 1.0 | V | Amplitude of both signals |
| `mismatch` | 0.0 |  | By which part the sine is larger than the cosine |
| `sine_offset` | 0.0 | V | Constant part of the sine signal |
| `cosine_offset` | 0.0 | V | Constant part of the cosine signal |
| `phase_error` | 0.0 | rad | By which electrical angle the two coils are further apart than a quarter period |
| `filter_time` | 0.0 | s | Time constant with which the electronics smooth the signals, 0 for none |

*Source:* Y. Liu, Inductive Sensing Design for Position Sensing in Traction Inverter, Texas Instruments, application brief SNOAAB1, 2024. Offsets and phase error: H. Qin, Z. Wu, Angle Tracking Observer with Improved Accuracy for Resolver-to-Digital Conversion, Symmetry 11 (2019) 1347

#### Resolver

`Resolver`. A turning transformer. Its primary winding is fed with a high frequency, and the voltages of the two secondary windings follow the sine and the cosine of the angle. A turning shaft adds a small voltage a quarter period later.

**Inputs:** `excitation` in V, `angle` in rad, `speed` in rad/s

**Outputs:** `sine` in V, `cosine` in V, `current` in A

| Setting | Default | Unit | |
|---|---|---|---|
| `periods` | 1 |  | Periods of sine and cosine in one turn of the shaft |
| `ratio` | 0.5 |  | Largest voltage of a secondary winding by the voltage that the inductance of the primary one sees |
| `resistance` | 50.0 | Ω | Resistance of the primary winding. With the inductance it shifts the signals in time |
| `inductance` | 0.005 | H | Inductance of the primary winding |

*Source:* Signals: H. Qin, Z. Wu, Angle Tracking Observer with Improved Accuracy for Resolver-to-Digital Conversion, Symmetry 11 (2019) 1347. Resistance and the voltage from the speed follow from Faraday's law, derived here

#### Resolver converter

`ResolverConverter`. Angle and speed of a shaft from the sine and cosine signals of a resolver or another sensor. At a constant speed there is no lag; with a resolver, the high frequency leaves an error of about damping * natural_frequency * speed / (2 (2π excitation_frequency)^2), mostly some millionths of a turn. With more than one period in a turn, it does not know which period it is in and takes the one nearest to its first angle.

**Inputs:** `sine` in V, `cosine` in V

**Outputs:** `angle` in rad, `speed` in rad/s, `excitation` in V

| Setting | Default | Unit | |
|---|---|---|---|
| `signals` | modulated |  | Modulated: a resolver, fed with the high frequency from here. Demodulated: a sensor that gives sine and cosine themselves. One of: modulated, demodulated. |
| `periods` | 1 |  | Periods of sine and cosine in one turn of the shaft |
| `signal_amplitude` | 2.0 | V | Largest voltage of the sine and cosine signals. A wrong value makes the loop faster or slower, but not wrong |
| `excitation_amplitude` | 4.0 | V | Amplitude of the voltage for the primary winding |
| `excitation_frequency` | 10000.0 | Hz | Its frequency |
| `delay_angle` | 0.0 | rad | By which phase angle of the high frequency the signals come early. The angle whose tangent is resistance by reactance of the primary winding |
| `natural_frequency` | 2000.0 | rad/s | How fast the loop is. While the shaft gets faster, the electrical angle lags by periods * acceleration / natural_frequency^2, and the speed by 2 * damping / natural_frequency. It has to stay well below the high frequency |
| `damping` | 0.7 |  | Damping of the loop, 1 for no oscillation |
| `initial_angle` | 0.0 | rad | Angle of the shaft with which the loop begins |

*Source:* Error signal and loop of the second type: H. Qin, Z. Wu, Angle Tracking Observer with Improved Accuracy for Resolver-to-Digital Conversion, Symmetry 11 (2019) 1347. The high frequency is removed by a product with itself, derived here

#### Servo pulse decoder

`ServoPulseDecoder`. Turns the length of each pulse into the wanted angle of a servo. The angle changes when a pulse ends and stays until the next one ends. With a DC motor, a gear, a sensor and a controller this makes a complete servo.

**Inputs:** `pulse`

**Outputs:** `angle_reference` in rad, `valid`

| Setting | Default | Unit | |
|---|---|---|---|
| `shortest_pulse` | 0.001 | s | Length of a pulse that asks for the lowest angle |
| `longest_pulse` | 0.002 | s | Length of a pulse that asks for the highest angle |
| `lowest_angle` | -0.7853981633974483 | rad | Lowest angle |
| `highest_angle` | 0.7853981633974483 | rad | Highest angle |
| `timeout` | 0.1 | s | Without a pulse for this long, the output `valid` goes to 0 |

*Source:* A straight line from pulse length to angle, with the usual range of 1 to 2 milliseconds

### Control

#### Current controller

`CurrentController`. Two regulators for the currents d and q of a machine, with the voltages that couple them. For an induction machine use the leakage inductance seen from the stator, a flux input of rotor flux times mutual by rotor inductance, and the angle and speed of the flux.

**Inputs:** `current_reference` (2) in A, `current` (3) in A, `angle` in rad, `speed` in rad/s, `supply_voltage` in V

**Outputs:** `reference` (3), `voltage` (2) in V

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.05 | Ω | Resistance of one phase of the stator |
| `inductance_d` | 0.0005 | H | Inductance in the d axis |
| `inductance_q` | 0.001 | H | Inductance in the q axis |
| `magnet_flux` | 0.1 | V*s | Flux linkage in d that does not come from the current d |
| `flux_input` | false |  | Read this flux linkage from an input instead, for machines in which it changes |
| `pole_pairs` | 4 |  | Pairs of poles, if angle and speed are those of the shaft. 1 if they are electrical |
| `bandwidth` | 1000.0 | rad/s | How fast the currents follow: the error falls by the factor e in the time 1/bandwidth. With calculation delay, more than a quarter of the sampling frequency makes them overshoot |
| `voltage_limit` | 1.0 |  | Longest voltage vector, 1 for half the supply. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `priority` | none |  | What is kept if the voltage vector is too long. None: its direction. d or q: that part, as far as possible. One of: none, d, q. |
| `feedforward` | true |  | Add the voltages that the turning field induces, so that d and q do not disturb each other |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* L. Harnefors, H.-P. Nee, Model-Based Current Control of AC Machines Using the Internal Model Control Method, IEEE Transactions on Industry Applications 34 (1998), pages 133-141, here with the exact sampled model of a winding. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739. Only the details of this paper were looked up; its rule is cited from memory

#### Voltage limiter

`VoltageLimiter`. Shortens a voltage vector d, q that is longer than the inverter can give. Either its direction is kept, or one of its two parts.

**Inputs:** `voltage` (2) in V, `supply_voltage` in V

**Outputs:** `voltage` (2) in V, `limited`

| Setting | Default | Unit | |
|---|---|---|---|
| `voltage_limit` | 1.0 |  | Longest voltage vector, 1 for half the supply. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `priority` | none |  | What is kept if the voltage vector is too long. None: its direction. d or q: that part, as far as possible. One of: none, d, q. |

*Source:* Geometry of a circle. Its radius for each kind of modulation: D. G. Holmes, T. A. Lipo, Pulse Width Modulation for Power Converters, 2003, chapters 5 and 6

#### Current references

`CurrentReference`. Currents d and q for a wanted torque: most torque per ampere at low speed, a weaker field where the voltage runs out, and most torque per volt beyond. It relies on the data of the machine and does not correct them.

**Inputs:** `torque_reference` in N*m, `speed` in rad/s, `supply_voltage` in V

**Outputs:** `current_reference` (2) in A, `torque` in N*m

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.05 | Ω | Resistance of one phase of the stator |
| `inductance_d` | 0.0005 | H | Inductance in the d axis |
| `inductance_q` | 0.001 | H | Inductance in the q axis |
| `magnet_flux` | 0.1 | V*s | Flux linkage of one phase with the magnets, 0 for a reluctance machine |
| `pole_pairs` | 4 |  | Pairs of poles |
| `current_limit` | 50.0 | A | Longest current vector: the peak value of one phase |
| `voltage_limit` | 1.0 |  | Longest voltage vector, 1 for half the supply. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `voltage_reserve` | 0.05 |  | Part of the voltage that is kept for the current controller. The field is weakened when the rest is used up |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |

*Source:* S. Morimoto, Y. Takeda, T. Hirasa, K. Taniguchi, Expansion of Operating Limits for Permanent Magnet Motor by Current Vector Control Considering Inverter Capacity, IEEE Transactions on Industry Applications 26 (1990), pages 866-871. Only a summary of its abstract was read; the limits are cited from memory. The points are calculated exactly at each sample

#### Speed controller

`SpeedController`. A sampled regulator with a proportional and an integral part and a limit on the torque.

**Inputs:** `speed_reference` in rad/s, `speed` in rad/s

**Outputs:** `torque_reference` in N*m

| Setting | Default | Unit | |
|---|---|---|---|
| `proportional_gain` | 0.5 | N*m*s/rad | Torque per error of the speed. The inertia times this many radians per second is the bandwidth |
| `integral_time` | 0.1 | s | In this time the integral adds as much torque as the proportional part gives for a steady error |
| `torque_limit` | 50.0 | N*m | Largest torque in both directions |
| `sampling_frequency` | 1000.0 | Hz | How often per second the block reads its inputs |

*Source:* K. J. Åström, B. Wittenmark, Computer-Controlled Systems, on digital PID controllers. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739. Only the details of this paper were looked up; its rule is cited from memory

#### Control of a synchronous machine

`SynchronousControl`. Field-oriented control of a permanent-magnet or reluctance machine. It follows a torque with the least current and weakens the field where the voltage runs out.

**Inputs:** `torque_reference` in N*m, `current` (3) in A, `angle` in rad, `speed` in rad/s, `supply_voltage` in V

**Outputs:** `reference` (3), `current_reference` (2) in A

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.05 | Ω | Resistance of one phase of the stator |
| `inductance_d` | 0.0005 | H | Inductance in the d axis |
| `inductance_q` | 0.001 | H | Inductance in the q axis |
| `magnet_flux` | 0.1 | V*s | Flux linkage of one phase with the magnets, 0 for a reluctance machine |
| `pole_pairs` | 4 |  | Pairs of poles |
| `current_limit` | 50.0 | A | Longest current vector: the peak value of one phase |
| `voltage_limit` | 1.0 |  | Longest voltage vector, 1 for half the supply. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `voltage_reserve` | 0.05 |  | Part of the voltage that is kept for the current controller. The field is weakened when the rest is used up |
| `bandwidth` | 1000.0 | rad/s | How fast the currents follow: the error falls by the factor e in the time 1/bandwidth. With calculation delay, more than a quarter of the sampling frequency makes them overshoot |
| `priority` | none |  | What is kept if the voltage vector is too long. None: its direction. d or q: that part, as far as possible. One of: none, d, q. |
| `feedforward` | true |  | Add the voltages that the turning field induces, so that d and q do not disturb each other |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* S. Morimoto, Y. Takeda, T. Hirasa, K. Taniguchi, Expansion of Operating Limits for Permanent Magnet Motor by Current Vector Control Considering Inverter Capacity, IEEE Transactions on Industry Applications 26 (1990), pages 866-871. Only a summary of its abstract was read; the limits are cited from memory. L. Harnefors, H.-P. Nee, Model-Based Current Control of AC Machines Using the Internal Model Control Method, IEEE Transactions on Industry Applications 34 (1998), pages 133-141, here with the exact sampled model of a winding. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739. Only the details of this paper were looked up; its rule is cited from memory

#### Torque estimator

`TorqueEstimator`. The torque of a permanent-magnet or reluctance machine from its measured currents.

**Inputs:** `current` (3) in A, `angle` in rad

**Outputs:** `torque` in N*m

| Setting | Default | Unit | |
|---|---|---|---|
| `inductance_d` | 0.0005 | H | Inductance in the d axis |
| `inductance_q` | 0.001 | H | Inductance in the q axis |
| `magnet_flux` | 0.1 | V*s | Flux linkage of one phase with the magnets, 0 for a reluctance machine |
| `pole_pairs` | 4 |  | Pairs of poles |

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on permanent-magnet AC machines

#### Rotor flux observer

`RotorFluxObserver`. Size, angle and speed of the rotor flux of an induction machine, and its torque, from the measured currents and speed. It needs no voltage and works from standstill on. A wrong rotor resistance, as in a warm rotor, turns the angle.

**Inputs:** `current` (3) in A, `speed` in rad/s

**Outputs:** `flux` in V*s, `angle` in rad, `field_speed` in rad/s, `torque` in N*m

| Setting | Default | Unit | |
|---|---|---|---|
| `rotor_resistance` | 0.8 | Ω | Resistance of one phase of the rotor, referred to the stator |
| `rotor_leakage_inductance` | 0.005 | H | Leakage inductance of one phase of the rotor, referred to the stator |
| `magnetising_inductance` | 0.15 | H | Main flux linkage per magnetising current |
| `pole_pairs` | 2 |  | Pairs of poles |
| `least_flux` | 0.05 | V*s | Without a flux the slip has no meaning. Below this value it is calculated as if there were this much |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |

*Source:* D. W. Novotny, T. A. Lipo, Vector Control and Dynamics of AC Drives, chapters on field orientation. The rotor equation is solved exactly for a current that changes evenly between two samples

#### Control of an induction machine

`InductionControl`. Field-oriented control along the rotor flux. It follows a torque and weakens the field where the voltage runs out. It relies on the data of the machine and leaves saturation out.

**Inputs:** `torque_reference` in N*m, `current` (3) in A, `speed` in rad/s, `supply_voltage` in V

**Outputs:** `reference` (3), `current_reference` (2) in A, `flux` in V*s

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 1.0 | Ω | Resistance of one phase of the stator |
| `rotor_resistance` | 0.8 | Ω | Resistance of one phase of the rotor, referred to the stator |
| `leakage_inductance` | 0.005 | H | Leakage inductance of one phase of the stator |
| `rotor_leakage_inductance` | 0.005 | H | Leakage inductance of one phase of the rotor, referred to the stator |
| `magnetising_inductance` | 0.15 | H | Main flux linkage per magnetising current |
| `pole_pairs` | 2 |  | Pairs of poles |
| `rated_flux` | 0.9 | V*s | Largest rotor flux, peak value of one phase |
| `flux_choice` | constant |  | Constant: the rated flux, for a quick torque. Least current: only as much flux as the torque needs. Both weaken the field where the voltage runs out. One of: constant, least current. |
| `flux_gain` | 4.0 |  | Additional current d for a flux that is not yet as wanted, as a multiple of the missing magnetising current. It makes the flux faster by this factor plus one |
| `least_flux` | 0.05 | V*s | Without a flux the slip has no meaning. Below this value it is calculated as if there were this much |
| `current_limit` | 50.0 | A | Longest current vector: the peak value of one phase |
| `voltage_limit` | 1.0 |  | Longest voltage vector, 1 for half the supply. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `voltage_reserve` | 0.05 |  | Part of the voltage that is kept for the current controller. The field is weakened when the rest is used up |
| `bandwidth` | 1000.0 | rad/s | How fast the currents follow: the error falls by the factor e in the time 1/bandwidth. With calculation delay, more than a quarter of the sampling frequency makes them overshoot |
| `priority` | none |  | What is kept if the voltage vector is too long. None: its direction. d or q: that part, as far as possible. One of: none, d, q. |
| `feedforward` | true |  | Add the voltages that the turning field induces, so that d and q do not disturb each other |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* D. W. Novotny, T. A. Lipo, Vector Control and Dynamics of AC Drives, chapters on field orientation. L. Harnefors, H.-P. Nee, Model-Based Current Control of AC Machines Using the Internal Model Control Method, IEEE Transactions on Industry Applications 34 (1998), pages 133-141, here with the exact sampled model of a winding. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739. Only the details of this paper were looked up; its rule is cited from memory

#### Voltage and frequency control

`ScalarControl`. Feeds a machine with a voltage in proportion to its frequency. The shaft of an induction machine stays behind the wanted speed by the slip. A negative speed turns the field backwards.

**Inputs:** `speed_reference` in rad/s, `supply_voltage` in V

**Outputs:** `reference` (3), `frequency` in Hz

| Setting | Default | Unit | |
|---|---|---|---|
| `rated_voltage` | 325.0 | V | Voltage at the rated frequency and above, peak value of one phase |
| `rated_frequency` | 50.0 | Hz | Up to here the voltage grows in proportion. Above, the field gets weaker |
| `boost_voltage` | 10.0 | V | Voltage at standstill, for the resistance of the stator, peak value of one phase |
| `ramp` | 50.0 | Hz/s | Fastest change of the frequency |
| `pole_pairs` | 2 |  | Pairs of poles |
| `voltage_limit` | 1.0 |  | Longest voltage vector, 1 for half the supply. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |

*Source:* D. W. Novotny, T. A. Lipo, Vector Control and Dynamics of AC Drives, introduction to AC drives

#### Six-step commutation

`SixStepCommutation`. Connects two of the three phases of a brushless machine to the supply, those whose induced voltage is at its flat top. The third is off. A pulse input sets how much of the supply is used.

**Inputs:** `angle` in rad, `drive`, `pulse`

**Outputs:** `gates` (6)

| Setting | Default | Unit | |
|---|---|---|---|
| `pole_pairs` | 4 |  | Pairs of poles |
| `advance` | 0.0 | rad | Electrical angle by which each step comes earlier when the shaft turns forward |
| `chopping` | upper |  | Which valves the pulse interrupts. Upper: the current goes on through the lower valve and a diode. Both: it goes back to the supply. One of: upper, both. |

*Source:* R. Krishnan, Permanent Magnet Synchronous and Brushless DC Motor Drives, chapter on brushless DC machines

#### Hysteresis current control

`HysteresisControl`. Switches each leg of an inverter so that the current of its phase stays near its reference. The frequency of the pulses follows by itself. In a star without neutral the phases disturb each other, and a current can go up to twice as far.

**Inputs:** `current_reference` (3) in A, `current` (3) in A

**Outputs:** `gates` (6)

| Setting | Default | Unit | |
|---|---|---|---|
| `band` | 1.0 | A | The leg switches when the current is this far from its reference |

*Source:* D. M. Brod, D. W. Novotny, Current Control of VSI-PWM Inverters, IEEE Transactions on Industry Applications 21 (1985), pages 562-570

#### Current controller with field winding

`FieldCurrentController`. Regulators for the currents d and q and the field current of a synchronous machine. The field and the d axis share a flux, so both are regulated together: a step of one current does not disturb the other.

**Inputs:** `current_reference` (2) in A, `field_current_reference` in A, `current` (3) in A, `field_current` in A, `angle` in rad, `speed` in rad/s, `supply_voltage` in V, `field_supply_voltage` in V

**Outputs:** `reference` (3), `voltage` (2) in V, `field_voltage` in V, `field_reference`

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.05 | Ω | Resistance of one phase of the stator |
| `inductance_d` | 0.0006 | H | Inductance in the d axis |
| `inductance_q` | 0.0008 | H | Inductance in the q axis |
| `magnet_flux` | 0.06 | V*s | Flux linkage of one phase with the magnets, 0 for a machine with a field winding only |
| `mutual_inductance` | 0.005 | H | Flux linkage of one phase per ampere in the field winding, largest value |
| `field_resistance` | 5.0 | Ω | Resistance of the field winding |
| `field_inductance` | 0.2 | H | Inductance of the field winding |
| `pole_pairs` | 4 |  | Pairs of poles, if angle and speed are those of the shaft. 1 if they are electrical |
| `bandwidth` | 1000.0 | rad/s | How fast the currents follow: the error falls by the factor e in the time 1/bandwidth. With calculation delay, more than a quarter of the sampling frequency makes them overshoot |
| `field_bandwidth` | 200.0 | rad/s | The same for the field current. Its winding is slow, so a high value asks for a high voltage |
| `voltage_limit` | 1.0 |  | Longest voltage vector, 1 for half the supply. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `priority` | none |  | What is kept if the voltage vector is too long. None: its direction. d or q: that part, as far as possible. One of: none, d, q. |
| `feedforward` | true |  | Add the voltages that the turning field induces, so that d and q do not disturb each other |
| `field_bridge` | both directions |  | Whether the converter of the field winding can also give a negative voltage, which removes the field current quickly. One of: one direction, both directions. |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* Derived here from the equations of the machine, solved exactly for one period: P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on synchronous machines, cited from memory. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739. Only the details of this paper were looked up; its rule is cited from memory

#### Current references with field winding

`FieldCurrentReference`. Currents d and q and the field current for a wanted torque, with the least heat in the windings. The field current changes slowly, so d and q are chosen for the field current that there is, and the torque is right meanwhile, too.

**Inputs:** `torque_reference` in N*m, `field_current` in A, `speed` in rad/s, `supply_voltage` in V

**Outputs:** `current_reference` (2) in A, `field_current_reference` in A, `torque` in N*m

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.05 | Ω | Resistance of one phase of the stator |
| `inductance_d` | 0.0006 | H | Inductance in the d axis |
| `inductance_q` | 0.0008 | H | Inductance in the q axis |
| `magnet_flux` | 0.06 | V*s | Flux linkage of one phase with the magnets, 0 for a machine with a field winding only |
| `mutual_inductance` | 0.005 | H | Flux linkage of one phase per ampere in the field winding, largest value |
| `field_resistance` | 5.0 | Ω | Resistance of the field winding |
| `pole_pairs` | 4 |  | Pairs of poles |
| `current_limit` | 50.0 | A | Longest current vector: the peak value of one phase |
| `lowest_field_current` | 0.0 | A | Smallest field current. A positive value keeps a flux without torque, so that a torque comes quickly. A negative one lets the field winding weaken the magnets |
| `highest_field_current` | 10.0 | A | Largest field current |
| `voltage_limit` | 1.0 |  | Longest voltage vector, 1 for half the supply. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `voltage_reserve` | 0.05 |  | Part of the voltage that is kept for the current controller. The field is weakened when the rest is used up |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |

*Source:* The point with the least heat is derived here and calculated exactly at each sample. Limits of current and voltage: S. Morimoto, Y. Takeda, T. Hirasa, K. Taniguchi, Expansion of Operating Limits for Permanent Magnet Motor by Current Vector Control Considering Inverter Capacity, IEEE Transactions on Industry Applications 26 (1990), pages 866-871. Only a summary of its abstract was read; the limits are cited from memory

#### Control of a machine with field winding

`FieldWindingControl`. Field-oriented control of a synchronous machine with a field winding, with or without magnets. It follows a torque with the least heat in the windings and weakens the field where the voltage runs out.

**Inputs:** `torque_reference` in N*m, `current` (3) in A, `field_current` in A, `angle` in rad, `speed` in rad/s, `supply_voltage` in V, `field_supply_voltage` in V

**Outputs:** `reference` (3), `field_voltage` in V, `field_reference`, `current_reference` (2) in A, `field_current_reference` in A

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.05 | Ω | Resistance of one phase of the stator |
| `inductance_d` | 0.0006 | H | Inductance in the d axis |
| `inductance_q` | 0.0008 | H | Inductance in the q axis |
| `magnet_flux` | 0.06 | V*s | Flux linkage of one phase with the magnets, 0 for a machine with a field winding only |
| `mutual_inductance` | 0.005 | H | Flux linkage of one phase per ampere in the field winding, largest value |
| `field_resistance` | 5.0 | Ω | Resistance of the field winding |
| `field_inductance` | 0.2 | H | Inductance of the field winding |
| `pole_pairs` | 4 |  | Pairs of poles |
| `current_limit` | 50.0 | A | Longest current vector: the peak value of one phase |
| `lowest_field_current` | 0.0 | A | Smallest field current. A positive value keeps a flux without torque, so that a torque comes quickly. A negative one lets the field winding weaken the magnets |
| `highest_field_current` | 10.0 | A | Largest field current |
| `voltage_limit` | 1.0 |  | Longest voltage vector, 1 for half the supply. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `voltage_reserve` | 0.05 |  | Part of the voltage that is kept for the current controller. The field is weakened when the rest is used up |
| `bandwidth` | 1000.0 | rad/s | How fast the currents follow: the error falls by the factor e in the time 1/bandwidth. With calculation delay, more than a quarter of the sampling frequency makes them overshoot |
| `field_bandwidth` | 200.0 | rad/s | The same for the field current. Its winding is slow, so a high value asks for a high voltage |
| `priority` | none |  | What is kept if the voltage vector is too long. None: its direction. d or q: that part, as far as possible. One of: none, d, q. |
| `feedforward` | true |  | Add the voltages that the turning field induces, so that d and q do not disturb each other |
| `field_bridge` | both directions |  | Whether the converter of the field winding can also give a negative voltage, which removes the field current quickly. One of: one direction, both directions. |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* The point with the least heat is derived here and calculated exactly at each sample. Limits of current and voltage: S. Morimoto, Y. Takeda, T. Hirasa, K. Taniguchi, Expansion of Operating Limits for Permanent Magnet Motor by Current Vector Control Considering Inverter Capacity, IEEE Transactions on Industry Applications 26 (1990), pages 866-871. Only a summary of its abstract was read; the limits are cited from memory. Derived here from the equations of the machine, solved exactly for one period: P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on synchronous machines, cited from memory. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739. Only the details of this paper were looked up; its rule is cited from memory

#### Brushless current controller

`BrushlessCurrentController`. Regulates the current that flows through the two active phases of a brushless machine. Its outputs go to a pulse-width modulator and to the six-step commutation. To brake a turning machine with a controlled current, the pulses have to interrupt both valves.

**Inputs:** `current_reference` in A, `current` (3) in A, `angle` in rad, `speed` in rad/s, `supply_voltage` in V

**Outputs:** `duty`, `drive`, `current` in A

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.2 | Ω | Resistance of one phase of the stator |
| `inductance` | 0.0005 | H | Inductance of one phase less the mutual inductance to another one, or half of what is measured between two terminals of a star |
| `voltage_constant` | 0.05 | V*s/rad | Flat top of the voltage induced in one phase, per speed of the shaft |
| `pole_pairs` | 4 |  | Pairs of poles |
| `advance` | 0.0 | rad | Electrical angle by which each step comes earlier when the shaft turns forward |
| `chopping` | upper |  | Which valves the pulse interrupts. Upper: the current goes on through the lower valve and a diode. Both: it goes back to the supply. One of: upper, both. |
| `bandwidth` | 1000.0 | rad/s | How fast the currents follow: the error falls by the factor e in the time 1/bandwidth. With calculation delay, more than a quarter of the sampling frequency makes them overshoot |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* Average voltage of both kinds of chopping, and braking: Freescale Semiconductor, BLDC Motor Control with Hall Effect Sensors Using the 9S08MP, application note AN4058. Regulator for the exact sampled model of a coil, derived here. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739. Only the details of this paper were looked up; its rule is cited from memory

#### DC current controller

`DCCurrentController`. Regulates the current of a DC machine through a chopper or a full bridge. The voltage that the speed induces is known in advance and added.

**Inputs:** `current_reference` in A, `current` in A, `speed` in rad/s, `supply_voltage` in V

**Outputs:** `reference`, `voltage` in V

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.5 | Ω | Resistance of the winding |
| `inductance` | 0.005 | H | Inductance of the winding |
| `voltage_constant` | 0.5 | V*s/rad | Induced voltage per speed of the shaft, 0 for a coil |
| `bridge` | both directions |  | Whether the converter can give a negative voltage as well. One of: one direction, both directions. |
| `bandwidth` | 1000.0 | rad/s | How fast the currents follow: the error falls by the factor e in the time 1/bandwidth. With calculation delay, more than a quarter of the sampling frequency makes them overshoot |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* Regulator for the exact sampled model of a coil, derived here. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739. Only the details of this paper were looked up; its rule is cited from memory

#### DC voltage controller

`DCVoltageController`. Asks for the current that keeps the voltage of a capacitor, such as the one between two converters. A current controller has to provide it. The current of the load is added at once, if it is measured.

**Inputs:** `voltage_reference` in V, `voltage` in V, `load_current` in A

**Outputs:** `current_reference` in A

| Setting | Default | Unit | |
|---|---|---|---|
| `capacitance` | 0.001 | F | Capacitance whose voltage is kept |
| `bandwidth` | 100.0 | rad/s | How fast the voltage follows. It has to be well below the bandwidth of the current |
| `integral_time` | 0.05 | s | In this time the integral adds as much current as the proportional part gives for a steady error |
| `lowest_current` | -50.0 | A | Smallest current. 0 if it cannot flow back |
| `highest_current` | 50.0 | A | Largest current |
| `sampling_frequency` | 1000.0 | Hz | How often per second the block reads its inputs |

*Source:* Charge of a capacitor in one period, derived here. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739. Only the details of this paper were looked up; its rule is cited from memory

#### Direct torque control

`DirectTorqueControl`. Switches the valves of an inverter directly so that torque and stator flux of an induction machine stay within bands. The torque reacts at once, but it has a ripple that depends on the sampling frequency.

**Inputs:** `torque_reference` in N*m, `current` (3) in A, `speed` in rad/s, `supply_voltage` in V

**Outputs:** `gates` (6), `torque` in N*m, `flux` in V*s

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 1.0 | Ω | Resistance of one phase of the stator |
| `rotor_resistance` | 0.8 | Ω | Resistance of one phase of the rotor, referred to the stator |
| `leakage_inductance` | 0.005 | H | Leakage inductance of one phase of the stator |
| `rotor_leakage_inductance` | 0.005 | H | Leakage inductance of one phase of the rotor, referred to the stator |
| `magnetising_inductance` | 0.15 | H | Main flux linkage per magnetising current |
| `pole_pairs` | 2 |  | Pairs of poles |
| `rated_flux` | 0.9 | V*s | Flux linkage of the stator that is kept, peak value of one phase |
| `least_flux` | 0.05 | V*s | Without a flux the slip has no meaning. Below this value it is calculated as if there were this much |
| `current_limit` | 50.0 | A | Longest current vector: the peak value of one phase |
| `torque_limit` | 50.0 | N*m | Largest torque in both directions |
| `torque_band` | 0.5 | N*m | The valves act when the torque is this far from its reference. Decisions fall at samples only, so it goes beyond by what it changes in one period |
| `flux_band` | 0.01 | V*s | The same for the flux linkage of the stator |
| `voltage_reserve` | 0.05 |  | Part of the voltage that is kept for the current controller. The field is weakened when the rest is used up |
| `sampling_frequency` | 40000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* C. Djamila, M. Yahia, Direct Torque Control Strategies of Induction Machine: Comparative Studies, in: Direct Torque Control Strategies of Electrical Machines, IntechOpen 2020, DOI 10.5772/intechopen.90199, with the table of Takahashi and Noguchi. The zero vector is the one that switches fewer valves. Added here: the limits of current and angle, and a vector along the flux, which the table lacks, to build up a flux that is too small by twice its band while the torque is right. The flux is found from currents and speed, as in the rotor flux observer

#### Direct torque control with space vectors

`DirectTorqueVectorControl`. Controls torque and stator flux of an induction machine through a modulator, with pulses of a constant frequency and little ripple. It has no regulators to tune and relies on the data of the machine.

**Inputs:** `torque_reference` in N*m, `current` (3) in A, `speed` in rad/s, `supply_voltage` in V

**Outputs:** `reference` (3), `torque` in N*m, `flux` in V*s

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 1.0 | Ω | Resistance of one phase of the stator |
| `rotor_resistance` | 0.8 | Ω | Resistance of one phase of the rotor, referred to the stator |
| `leakage_inductance` | 0.005 | H | Leakage inductance of one phase of the stator |
| `rotor_leakage_inductance` | 0.005 | H | Leakage inductance of one phase of the rotor, referred to the stator |
| `magnetising_inductance` | 0.15 | H | Main flux linkage per magnetising current |
| `pole_pairs` | 2 |  | Pairs of poles |
| `rated_flux` | 0.9 | V*s | Flux linkage of the stator that is kept, peak value of one phase |
| `least_flux` | 0.05 | V*s | Without a flux the slip has no meaning. Below this value it is calculated as if there were this much |
| `current_limit` | 50.0 | A | Longest current vector: the peak value of one phase |
| `torque_limit` | 50.0 | N*m | Largest torque in both directions |
| `bandwidth` | 1500.0 | rad/s | How fast the flux moves to where it should be. With calculation delay, more than a quarter of the sampling frequency makes it overshoot |
| `voltage_limit` | 1.0 |  | Longest voltage vector, 1 for half the supply. A modulator without common mode allows 1, one with space vectors or a third harmonic 1.1547 |
| `voltage_reserve` | 0.05 |  | Part of the voltage that is kept for the current controller. The field is weakened when the rest is used up |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* Torque from the angle between both fluxes: C. Djamila, M. Yahia, Direct Torque Control Strategies of Induction Machine: Comparative Studies, in: Direct Torque Control Strategies of Electrical Machines, IntechOpen 2020, DOI 10.5772/intechopen.90199. The voltage for one period is derived here. The flux is found from currents and speed, as in the rotor flux observer

#### Control of an induction motor for one phase

`SinglePhaseInductionControl`. Field-oriented control of a motor with a main and an auxiliary winding, each at a full bridge. The torque is steady although the windings differ, because the currents are controlled so that the rotor sees a machine with two equal phases.

**Inputs:** `torque_reference` in N*m, `current` (2) in A, `speed` in rad/s, `supply_voltage` in V

**Outputs:** `reference` (2), `current_reference` (2) in A, `flux` in V*s

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 2.0 | Ω | Resistance of the main winding |
| `auxiliary_resistance` | 8.0 | Ω | Resistance of the auxiliary winding |
| `rotor_resistance` | 3.0 | Ω | Resistance of the rotor, referred to the main winding |
| `leakage_inductance` | 0.008 | H | Leakage inductance of the main winding |
| `auxiliary_leakage_inductance` | 0.012 | H | Leakage inductance of the auxiliary winding |
| `rotor_leakage_inductance` | 0.008 | H | Leakage inductance of the rotor, referred to the main winding |
| `magnetising_inductance` | 0.2 | H | Main flux linkage of the main winding per magnetising current |
| `turns_ratio` | 1.3 |  | Effective turns of the auxiliary winding per turn of the main one |
| `pole_pairs` | 2 |  | Pairs of poles |
| `rated_flux` | 0.8 | V*s | Flux linkage that is kept, largest value, referred to the main winding |
| `least_flux` | 0.05 | V*s | Without a flux the slip has no meaning. Below this value it is calculated as if there were this much |
| `current_limit` | 50.0 | A | Longest current vector: the peak value of one phase |
| `bandwidth` | 1000.0 | rad/s | How fast the currents follow: the error falls by the factor e in the time 1/bandwidth. With calculation delay, more than a quarter of the sampling frequency makes them overshoot |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* Machine: A. B. Dehkordi, A Single-Phase Induction Machine Model for Real-Time Digital Simulation, International Conference on Power Systems Transients 2015. D. W. Novotny, T. A. Lipo, Vector Control and Dynamics of AC Drives, chapters on field orientation, cited from memory. The voltages for one period are derived here from the exact sampled model of each winding

#### Direct torque control for one phase

`SinglePhaseTorqueControl`. Switches two full bridges directly so that torque and stator flux of a motor with a main and an auxiliary winding stay within bands. The ripple depends on the sampling frequency.

**Inputs:** `torque_reference` in N*m, `current` (2) in A, `speed` in rad/s

**Outputs:** `gates` (8), `torque` in N*m, `flux` in V*s

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 2.0 | Ω | Resistance of the main winding |
| `auxiliary_resistance` | 8.0 | Ω | Resistance of the auxiliary winding |
| `rotor_resistance` | 3.0 | Ω | Resistance of the rotor, referred to the main winding |
| `leakage_inductance` | 0.008 | H | Leakage inductance of the main winding |
| `auxiliary_leakage_inductance` | 0.012 | H | Leakage inductance of the auxiliary winding |
| `rotor_leakage_inductance` | 0.008 | H | Leakage inductance of the rotor, referred to the main winding |
| `magnetising_inductance` | 0.2 | H | Main flux linkage of the main winding per magnetising current |
| `turns_ratio` | 1.3 |  | Effective turns of the auxiliary winding per turn of the main one |
| `pole_pairs` | 2 |  | Pairs of poles |
| `rated_flux` | 0.8 | V*s | Flux linkage that is kept, largest value, referred to the main winding |
| `least_flux` | 0.05 | V*s | Without a flux the slip has no meaning. Below this value it is calculated as if there were this much |
| `current_limit` | 50.0 | A | Longest current vector: the peak value of one phase |
| `torque_band` | 0.2 | N*m | The valves act when the torque is this far from its reference |
| `flux_band` | 0.01 | V*s | The same for the flux linkage of the stator, referred to the main winding |
| `sampling_frequency` | 40000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* Machine: A. B. Dehkordi, A Single-Phase Induction Machine Model for Real-Time Digital Simulation, International Conference on Power Systems Transients 2015. Principle: C. Djamila, M. Yahia, Direct Torque Control Strategies of Induction Machine: Comparative Studies, in: Direct Torque Control Strategies of Electrical Machines, IntechOpen 2020, DOI 10.5772/intechopen.90199. The table for four voltage directions and the limits of current and angle are derived here

#### Reluctance commutation

`ReluctanceCommutation`. Turns the phases of a switched reluctance machine on and off at given angles. To brake, it uses the mirrored angles behind the aligned position.

**Inputs:** `angle` in rad, `drive`

**Outputs:** `active` (3)

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | Number of phases |
| `rotor_poles` | 4 |  | Poles of the rotor. Each phase pulls this many times in a turn |
| `turn_on` | -2.8 | rad | Electrical angle at which a phase is turned on, 0 for the aligned position and -π for the unaligned one. Early, where the inductance is small, the current rises quickly |
| `turn_off` | -0.8 | rad | Electrical angle at which it is turned off, so early that the current has ended before it brakes |
| `largest_step` | 0.0 | s | Longest step of the solver, 0 for no limit. A shaft that turns back within one step can cross an edge twice, which a long step does not see |

*Source:* Š. Mašić, J. Žorda, S. Smaka, Computation of Static, Steady-state and Dynamic Characteristics of the Switched Reluctance Motor, Automatika 43 (2002) 3-4, on the angles; the mirrored ones for braking follow from the symmetry of the machine

#### Reluctance hysteresis control

`ReluctanceHysteresisControl`. Switches the asymmetric half bridge of each active phase of a switched reluctance machine so that its current stays near the reference. A phase that is no longer active is switched off with both valves, and its current ends quickly.

**Inputs:** `current_reference` in A, `current` (3) in A, `active` (3)

**Outputs:** `gates` (6)

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | Number of phases |
| `band` | 0.5 | A | The valves switch when the current is this far from its reference |
| `chopping` | one valve |  | What happens while the current is large enough. One valve: the current goes on through the other one and a diode, with little ripple. Both valves: it goes back to the supply. One of: one valve, both valves. |

*Source:* Š. Mašić, J. Žorda, S. Smaka, Computation of Static, Steady-state and Dynamic Characteristics of the Switched Reluctance Motor, Automatika 43 (2002) 3-4, on the current limited by chopping

#### Reluctance current controller

`ReluctanceCurrentController`. A sampled regulator for each phase of a switched reluctance machine. It gives duty cycles for the pulses of the asymmetric half bridges. The regulator of a phase that is not active starts anew.

**Inputs:** `current_reference` in A, `current` (3) in A, `active` (3), `supply_voltage` in V

**Outputs:** `duty` (3)

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | Number of phases |
| `resistance` | 0.5 | Ω | Resistance of one phase of the stator |
| `inductance` | 0.008 | H | Smallest inductance of a phase, the unaligned one. Where the real one is larger, the current follows more slowly, and never too fast |
| `bandwidth` | 1000.0 | rad/s | How fast the currents follow: the error falls by the factor e in the time 1/bandwidth. With calculation delay, more than a quarter of the sampling frequency makes them overshoot |
| `chopping` | one valve |  | What happens while the current is large enough. One valve: the current goes on through the other one and a diode, with little ripple. Both valves: it goes back to the supply. One of: one valve, both valves. |
| `sampling_frequency` | 10000.0 | Hz | How often per second the block reads its inputs |
| `calculation_delay` | false |  | The outputs appear one period after the inputs were read, as in a controller that needs this time to calculate |

*Source:* Regulator for the exact sampled model of a coil, derived here. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739. Only the details of this paper were looked up; its rule is cited from memory

#### Stepper driver logic

`StepperDriver`. Counts step pulses up or down and switches the valves so that the currents of a stepper motor turn its field by one step for each pulse. Two windings: a full bridge for each. Four windings: one valve from each outer end to the lower rail, with the taps at the upper one. The stepper motor driver has the valves inside.

**Inputs:** `step`, `direction`, `enable`, `current` (2) in A

**Outputs:** `gates` (8), `current_reference` (2) in A, `position`

| Setting | Default | Unit | |
|---|---|---|---|
| `windings` | two |  | Two windings, whose current has to change its direction, or four halves with a tap in the middle of each pair, whose currents have one direction. One of: two, four. |
| `stepping` | full |  | Full: both windings carry current, a quarter of an electrical turn for each pulse. One winding: the same with one winding at a time. Half: both in turns, steps of half the size. Micro: currents that follow a sine and a cosine. One of: full, one winding, half, micro. |
| `microsteps` | 8 |  | Micro steps in a full step |
| `peak_current` | 1.0 | A | Largest current of a winding |
| `band` | 0.05 | A | The valves switch when a current is this far from its reference |

*Source:* The sequences follow from the currents that hold the rotor at an angle: sine and cosine of it, or only their signs. Derived here

### Motors

#### DC motor

`DCMotor`. A motor with a commutator, with magnets or a separate, shunt, series or compound field. With a series field it also runs on alternating current, as a universal motor. A series motor without a load runs away. Saturation, iron loss and the voltage of the brushes are left out.

**Terminals:** p, n, shaft

**Measured:** `armature_current` (Current of the armature), `speed` (Speed of the shaft)

| Setting | Default | Unit | |
|---|---|---|---|
| `field` | magnets |  | Where the flux comes from. Separate: a winding with terminals of its own. Shunt: that winding beside the armature. Series: a winding in series with the armature, also for alternating current as in a universal motor. Compound: shunt and series, with the shunt winding directly at the terminals. One of: magnets, separate, shunt, series, compound. |
| `armature_resistance` | 0.5 | Ω | Resistance of the armature with its brushes |
| `armature_inductance` | 0.005 | H | Inductance of the armature |
| `magnet_constant` | 0.5 | V*s/rad | With magnets: induced voltage per speed, the same as torque per current |
| `field_constant` | 0.5 | H | With a separate, shunt or compound field: induced voltage per speed and per ampere in the field winding |
| `field_resistance` | 100.0 | Ω | Resistance of the separate or shunt field winding |
| `field_inductance` | 10.0 | H | Inductance of the separate or shunt field winding |
| `series_constant` | 0.02 | H | With a series or compound field: induced voltage per speed and per ampere in the series winding. Negative in a compound motor whose two fields oppose each other |
| `series_resistance` | 0.1 | Ω | Resistance of the series field winding |
| `series_inductance` | 0.002 | H | Inductance of the series field winding |
| `coupling` | 0.0 |  | With a compound field: share of the flux that both field windings have in common, below 1 |
| `inertia` | 0.01 | kg*m^2 | Inertia of the rotor. That of a load comes from what is joined to the shaft |
| `viscous_friction` | 0.001 | N*m*s/rad | Friction torque that grows with the speed, per speed |
| `initial_speed` | 0.0 | rad/s | Speed at the start |
| `initial_angle` | 0.0 | rad | Angle at the start |

*Source:* Separate, shunt and series field: K. Subhas, Electrical Drives, lecture notes, Malla Reddy College of Engineering and Technology, 2021. Compound field: the fluxes of both windings add up on their common poles, derived here

#### Induction motor

`InductionMotor`. An asynchronous machine for circuits, with a cage or a wound rotor. The slip rings of a wound rotor are signals, not terminals. Saturation, iron loss and deep rotor bars are left out; the induction machine with signals has a saturation curve.

**Terminals:** a, b, c, shaft

**Measured:** `winding_current` (Currents of the windings), `speed` (Speed of the shaft)

| Setting | Default | Unit | |
|---|---|---|---|
| `rotor` | cage |  | A cage, or a winding with slip rings and ports of its own. One of: cage, wound. |
| `resistance` | 1.0 | Ω | Resistance of one phase of the stator |
| `rotor_resistance` | 0.8 | Ω | Resistance of one phase of the rotor, referred to the stator |
| `leakage_inductance` | 0.005 | H | Leakage inductance of one phase of the stator |
| `rotor_leakage_inductance` | 0.005 | H | Leakage inductance of one phase of the rotor, referred to the stator |
| `magnetising_inductance` | 0.15 | H | Main flux linkage per magnetising current, without saturation |
| `turns_ratio` | 1.0 |  | Effective turns of the stator per turn of a wound rotor |
| `pole_pairs` | 2 |  | Pairs of poles |
| `connection` | star |  | Connection of the windings. With a neutral, voltages count against it. One of: star, star with neutral, delta. |
| `inertia` | 0.01 | kg*m^2 | Inertia of the rotor. That of a load comes from what is joined to the shaft |
| `viscous_friction` | 0.001 | N*m*s/rad | Friction torque that grows with the speed, per speed |
| `initial_speed` | 0.0 | rad/s | Speed at the start |
| `initial_angle` | 0.0 | rad | Angle at the start |

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on symmetrical induction machines. Saturation: the main flux keeps the direction of the magnetising current and follows its no-load curve. Iron loss: N. Diringer, Iron Losses in PMSMs, ELSYS Note 13, Technische Hochschule Nürnberg 2024. Copper: the resistance grows in a straight line with the temperature. Here with the flux of the rotor as a voltage behind the leakage inductance

#### Permanent-magnet motor

`PermanentMagnetMotor`. A synchronous machine for circuits, with magnets on the surface of the rotor and sinusoidal flux. One to six phases, or two stars of three. A single phase has no torque in some positions and does not start by itself. Saturation and iron loss are left out.

**Terminals:** a, b, c, shaft

**Measured:** `winding_current` (Currents of the windings), `speed` (Speed of the shaft)

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | Number of windings. They are spread evenly over an electrical turn; two windings are a quarter turn apart |
| `stars` | 1 |  | Two for six phases in two stars of three, each with a neutral point of its own |
| `star_shift` | 0.5235987755982988 | rad | With two stars: electrical angle by which the second one sits ahead of the first, so that its voltages come later |
| `resistance` | 0.05 | Ω | Resistance of one phase of the stator |
| `inductance_d` | 0.0005 | H | Inductance in the d axis |
| `inductance_q` | 0.0005 | H | Inductance in the q axis |
| `zero_inductance` | 0.0002 | H | Inductance for currents that make no turning field: the same in all phases or, with more than three, those that cancel in the air gap. Without effect for one or two phases |
| `magnet_flux` | 0.1 | V*s | Flux linkage of one phase with the magnets, largest value |
| `pole_pairs` | 4 |  | Pairs of poles |
| `connection` | star |  | Connection of the windings. With a neutral, voltages count against it. One of: star, star with neutral, delta. |
| `inertia` | 0.01 | kg*m^2 | Inertia of the rotor. That of a load comes from what is joined to the shaft |
| `viscous_friction` | 0.001 | N*m*s/rad | Friction torque that grows with the speed, per speed |
| `initial_speed` | 0.0 | rad/s | Speed at the start |
| `initial_angle` | 0.0 | rad | Angle at the start |

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on permanent-magnet AC machines, cited from memory. More than three phases: M. Zabaleta, Permanent Magnet Multiphase Machine Modeling and Control for MV Wind Energy Applications, thesis, Liverpool John Moores University 2018

#### Brushless DC motor

`BrushlessMotor`. A machine for circuits with magnets and a trapezoidal induced voltage, fed in six steps. While a phase is off, its terminal shows the induced voltage. Saturation and iron loss are left out.

**Terminals:** a, b, c, shaft

**Measured:** `winding_current` (Currents of the windings), `speed` (Speed of the shaft)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.2 | Ω | Resistance of one phase of the stator |
| `inductance` | 0.0005 | H | Inductance of one phase less the mutual inductance to another one, or half of what is measured between two terminals of a star |
| `zero_inductance` | 0.0003 | H | Inductance for a current that is the same in all phases. It counts with a neutral or in delta |
| `voltage_constant` | 0.05 | V*s/rad | Flat top of the voltage induced in one phase, per speed of the shaft |
| `flat_part` | 0.6666666666666666 |  | How much of each half wave is flat. 2/3 is 120 degrees, 0 gives a triangle |
| `pole_pairs` | 4 |  | Pairs of poles |
| `connection` | star |  | Connection of the windings. With a neutral, voltages count against it. One of: star, star with neutral, delta. |
| `inertia` | 0.01 | kg*m^2 | Inertia of the rotor. That of a load comes from what is joined to the shaft |
| `viscous_friction` | 0.001 | N*m*s/rad | Friction torque that grows with the speed, per speed |
| `initial_speed` | 0.0 | rad/s | Speed at the start |
| `initial_angle` | 0.0 | rad | Angle at the start |

*Source:* P. Pillay, R. Krishnan, Modeling, Simulation, and Analysis of Permanent-Magnet Motor Drives, Part II: The Brushless DC Motor Drive, IEEE Transactions on Industry Applications 25 (1989), pages 274-279

#### Induction motor for one phase

`SinglePhaseInductionMotor`. An asynchronous motor with a main and an auxiliary winding, a cage, capacitors and a centrifugal switch. Without the auxiliary winding it has no torque at rest. Saturation and iron loss are left out.

**Terminals:** a, n, shaft

**Measured:** `main_current` (Current of the main winding), `auxiliary_current` (Current of the auxiliary winding), `speed` (Speed of the shaft)

| Setting | Default | Unit | |
|---|---|---|---|
| `start` | start capacitor |  | What feeds the auxiliary winding. Start capacitor: through a capacitor until the centrifugal switch opens. Run capacitor: always through another one. Both: the first one beside the second at the start. Split phase: directly, until the switch opens. Separate windings: each has terminals of its own, for a converter. One of: start capacitor, run capacitor, both capacitors, split phase, separate windings. |
| `resistance` | 2.0 | Ω | Resistance of the main winding |
| `auxiliary_resistance` | 8.0 | Ω | Resistance of the auxiliary winding |
| `rotor_resistance` | 3.0 | Ω | Resistance of the rotor, referred to the main winding |
| `leakage_inductance` | 0.008 | H | Leakage inductance of the main winding |
| `auxiliary_leakage_inductance` | 0.012 | H | Leakage inductance of the auxiliary winding |
| `rotor_leakage_inductance` | 0.008 | H | Leakage inductance of the rotor, referred to the main winding |
| `magnetising_inductance` | 0.2 | H | Main flux linkage of the main winding per magnetising current |
| `turns_ratio` | 1.3 |  | Effective turns of the auxiliary winding per turn of the main one |
| `start_capacitance` | 0.0001 | F | Capacitor for the start |
| `run_capacitance` | 2.0e-5 | F | Capacitor that stays connected |
| `opening_speed` | 115.0 | rad/s | The centrifugal switch opens when the shaft turns faster, in either direction. The current then goes on to its next zero |
| `closing_speed` | 60.0 | rad/s | It closes again when the shaft turns slower |
| `pole_pairs` | 2 |  | Pairs of poles |
| `inertia` | 0.01 | kg*m^2 | Inertia of the rotor. That of a load comes from what is joined to the shaft |
| `viscous_friction` | 0.001 | N*m*s/rad | Friction torque that grows with the speed, per speed |
| `initial_speed` | 0.0 | rad/s | Speed at the start |
| `initial_angle` | 0.0 | rad | Angle at the start |

*Source:* A. B. Dehkordi, A Single-Phase Induction Machine Model for Real-Time Digital Simulation, International Conference on Power Systems Transients 2015. Here with the flux of the rotor as a voltage behind the leakage inductances

#### Stepper motor

`StepperMotor`. A motor whose rotor goes from step to step. With a constant current in both windings it holds its position. Two windings need a full bridge each, four halves only one valve each. When such a valve opens, the current goes over to the other half, but the energy of the leakage flux needs a path of its own, such as a diode to a higher voltage. Saturation and iron loss are left out.

**Terminals:** a1, a2, b1, b2, shaft

**Measured:** `winding_current` (Currents of the windings, from a1 to a2 and from b1 to b2), `speed` (Speed of the shaft)

| Setting | Default | Unit | |
|---|---|---|---|
| `windings` | two |  | Two windings, whose current has to change its direction, or four halves with a tap in the middle of each pair, whose currents have one direction. One of: two, four. |
| `steps` | 200 |  | Full steps in a turn, a multiple of 4 |
| `resistance` | 1.5 | Ω | Resistance of a winding, or of one half |
| `inductance` | 0.003 | H | Inductance of a winding, or of one half alone |
| `coupling` | 0.95 |  | With four windings: share of the flux that both halves of a pair have in common, below 1 |
| `torque_constant` | 0.3 | V*s/rad | Largest torque of one winding per ampere, which is also its induced voltage per speed. For four windings, that of one half |
| `detent_torque` | 0.02 | N*m | Largest torque without current, which holds the rotor at its full steps |
| `inertia` | 5.0e-5 | kg*m^2 | Inertia of the rotor. That of a load comes from what is joined to the shaft |
| `viscous_friction` | 0.001 | N*m*s/rad | Friction torque that grows with the speed, per speed |
| `initial_speed` | 0.0 | rad/s | Speed at the start |
| `initial_angle` | 0.0 | rad | Angle at the start |

*Source:* The equations of a permanent-magnet machine with two phases and many pairs of poles: P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, cited from memory. The detent torque is taken as a sine with four periods in an electrical turn, a common simplification

#### Switched reluctance motor

`SwitchedReluctanceMotor`. A motor for circuits with teeth on stator and rotor, whose phases are fed one after the other. Its flux saturates and comes from a formula or a table. A resistance beside the turns stands for the loss in the iron. The phases do not influence each other.

**Terminals:** a1, a2, b1, b2, c1, c2, shaft

**Measured:** `winding_current` (Currents of the phases, from their first to their second end, with that of the iron), `induced_voltage` (Voltages of the turns, without that of the resistance), `speed` (Speed of the shaft)

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | Number of phases |
| `rotor_poles` | 4 |  | Poles of the rotor. Each phase pulls this many times in a turn |
| `resistance` | 0.5 | Ω | Resistance of one phase of the stator |
| `flux_from` | formula |  | Where the flux linkage comes from. The formula needs three numbers, the table measured or calculated points. One of: formula, table. |
| `aligned_inductance` | 0.06 | H | Formula: inductance for small currents where the poles face each other |
| `unaligned_inductance` | 0.008 | H | Formula: inductance for small currents where a pole faces a gap |
| `saturation_flux` | 0.5 | V*s | Formula: flux linkage that a large current approaches |
| `table_current` | 2.0, 5.0, 10.0, 20.0 | A | Table: currents of its rows, rising. Zero current means zero flux and has no row |
| `table_angle` | 0.0, 0.7, 1.4, 2.1, 3.141592653589793 | rad | Table: electrical angles of its columns, rising, from 0 where the poles face each other to π. The other half is its mirror image |
| `table_flux` | table | V*s | Table: flux linkage for each current and angle. Straight lines between the currents, smooth curves over the angle. Beyond the last current it goes on straight |
| `iron_resistance` | 2000.0 | Ω | Resistance beside the turns of each phase that stands for eddy currents in the iron. It also gives the current a path while all valves block. 0 for none; then there has to be a path outside at any time |
| `inertia` | 0.01 | kg*m^2 | Inertia of the rotor. That of a load comes from what is joined to the shaft |
| `viscous_friction` | 0.001 | N*m*s/rad | Friction torque that grows with the speed, per speed |
| `initial_speed` | 0.0 | rad/s | Speed at the start |
| `initial_angle` | 0.0 | rad | Angle at the start |

*Source:* Formula for the flux linkage: L. Wang, K. T. Lionel, P. Chen, L. Yang, Parameter Identification of Nonlinear Flux-Linkage Model for Switched Reluctance Motor, Journal of Engineering Science and Technology Review 17 (2024) 2. Tables, coenergy and torque: Š. Mašić, J. Žorda, S. Smaka, Computation of Static, Steady-state and Dynamic Characteristics of the Switched Reluctance Motor, Automatika 43 (2002) 3-4

### Pulses

#### Reluctance pulses

`ReluctancePulses`. Turns the duty cycles of all phases of a switched reluctance machine into the gates of its asymmetric half bridges. A duty cycle is read once in each period, but a phase that is no longer active is switched off at once.

**Inputs:** `duty` (3), `active` (3)

**Outputs:** `gates` (6)

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | Number of phases |
| `frequency` | 10000.0 | Hz | Pulses per second |
| `chopping` | one valve |  | What happens while the current is large enough. One valve: the current goes on through the other one and a diode, with little ripple. Both valves: it goes back to the supply. One of: one valve, both valves. |

*Source:* The pulses are those of the pulse-width modulator. Both kinds of chopping: Š. Mašić, J. Žorda, S. Smaka, Computation of Static, Steady-state and Dynamic Characteristics of the Switched Reluctance Motor, Automatika 43 (2002) 3-4, on asymmetric half bridges

### Bridges

#### Reluctance bridge

`ReluctanceBridge`. Two valves and two diodes for each phase of a switched reluctance motor. The current of a phase keeps its direction. With both valves the phase gets the supply voltage, with one of them none, and with neither the current goes back to the supply. It takes the gates as the reluctance controllers give them.

**Terminals:** p, n, a1, a2, b1, b2, c1, c2

**Inputs:** `gates` (6)

**Measured:** `voltage` (Voltage of each phase, from its first to its second end), `current` (Current of each phase, out of its first end)

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | Number of phases |
| `valve` | MOSFET |  | What a gate that is on allows. MOSFET: current in both directions, with a diode beside it. IGBT: current forwards only, with a diode beside it. GTO: current forwards only, without a diode. One of: MOSFET, IGBT, GTO. |
| `resistance` | 0.0 | Ω | Resistance of a valve while it conducts, may be 0 |
| `forward_voltage` | 0.0 | V | Voltage from which an IGBT or a GTO conducts. A MOSFET has none |
| `diode_voltage` | 0.0 | V | Voltage from which a diode conducts |
| `diode_resistance` | 0.0 | Ω | Resistance of a diode while it conducts, may be 0 |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* Š. Mašić, J. Žorda, S. Smaka, Computation of Static, Steady-state and Dynamic Characteristics of the Switched Reluctance Motor, Automatika 43 (2002) 3-4, on asymmetric half bridges

#### Stepper motor driver

`StepperMotorDriver`. Moves a stepper motor on by one step for each pulse, and limits its currents by switching. Two windings: a full bridge for each. Four windings: one valve from each outer end to n, with a clamp for the leakage flux; the taps of the motor are joined to the supply.

**Terminals:** p, n, a1, a2, b1, b2

**Measured:** `current` (Currents of the windings, out of a1 and out of b1)

| Setting | Default | Unit | |
|---|---|---|---|
| `windings` | two |  | Two windings, whose current has to change its direction, or four halves with a tap in the middle of each pair, whose currents have one direction. One of: two, four. |
| `stepping` | full |  | Full: both windings carry current, a quarter of an electrical turn for each pulse. One winding: the same with one winding at a time. Half: both in turns, steps of half the size. Micro: currents that follow a sine and a cosine. One of: full, one winding, half, micro. |
| `microsteps` | 8 |  | Micro steps in a full step |
| `peak_current` | 1.0 | A | Largest current of a winding |
| `band` | 0.05 | A | The valves switch when a current is this far from its reference |
| `clamp_voltage` | 60.0 | V | With four windings: how far an outer end can rise above the supply before a clamp takes its current. The clamp turns the energy of the leakage flux into heat. It has to be larger than the supply voltage, because the halves act on each other like a transformer |
| `valve` | MOSFET |  | What a gate that is on allows. MOSFET: current in both directions, with a diode beside it. IGBT: current forwards only, with a diode beside it. GTO: current forwards only, without a diode. One of: MOSFET, IGBT, GTO. |
| `resistance` | 0.0 | Ω | Resistance of a valve while it conducts, may be 0 |
| `forward_voltage` | 0.0 | V | Voltage from which an IGBT or a GTO conducts. A MOSFET has none |
| `diode_voltage` | 0.0 | V | Voltage from which a diode conducts |
| `diode_resistance` | 0.0 | Ω | Resistance of a diode while it conducts, may be 0 |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* The sequences follow from the currents that hold the rotor at an angle: sine and cosine of it, or only their signs. Derived here


## Power stations and grids

### Control pieces

#### Lead-lag

`LeadLag`. Gain times (1 + s lead) / (1 + s lag). A limit on the state is left as soon as the input allows it, a limit on the output only when the state has come back.

**Inputs:** `in`

**Outputs:** `out`

| Setting | Default | Unit | |
|---|---|---|---|
| `gain` | 1.0 |  | Output for a constant input of one |
| `lead_time` | 0.0 | s | Time in the numerator, zero for a lag |
| `lag_time` | 0.1 | s | Time in the denominator |
| `limit` | none |  | Without a limit, on the output only, or on the state itself. One of: none, output, state. |
| `lower` | -1.0 |  | Lower limit, if there is one |
| `upper` | 1.0 |  | Upper limit, if there is one |
| `initial` | 0.0 |  | Output at the start |

*Source:* Documentation of the open programs PowerSimulationsDynamics.jl and GridKit, whose controllers are made of these pieces

#### Washout

`Washout`. Gain times s T / (1 + s T): passes changes and forgets what stays. It starts at rest, with the output zero.

**Inputs:** `in`

**Outputs:** `out`

| Setting | Default | Unit | |
|---|---|---|---|
| `gain` | 1.0 |  | Output just after the input has jumped by one |
| `time` | 10.0 | s | Time after which a jump has faded to 37 percent |
| `limited` | false |  | Limits on the output |
| `lower` | -0.1 |  | Lower limit, if there is one |
| `upper` | 0.1 |  | Upper limit, if there is one |

*Source:* Documentation of the open programs PowerSimulationsDynamics.jl and GridKit, whose controllers are made of these pieces

#### Limited integrator

`LimitedIntegrator`. Gain divided by s. With a limit on the state it leaves the limit at the instant at which the input changes its sign.

**Inputs:** `in`

**Outputs:** `out`

| Setting | Default | Unit | |
|---|---|---|---|
| `gain` | 1.0 | 1/s | Rate of the output for an input of one |
| `limit` | state |  | Without a limit, on the output only, or on the state itself. One of: none, output, state. |
| `lower` | -1.0 |  | Lower limit, if there is one |
| `upper` | 1.0 |  | Upper limit, if there is one |
| `initial` | 0.0 |  | Output at the start |

*Source:* Documentation of the open programs PowerSimulationsDynamics.jl and GridKit, whose controllers are made of these pieces

#### Value gate

`ValueGate`. Passes the highest or the lowest of several values. Limiters use it to take over from a regulator.

**Inputs:** `in1`, `in2`

**Outputs:** `out`

| Setting | Default | Unit | |
|---|---|---|---|
| `inputs` | 2 |  | Number of inputs |
| `takes` | highest |  | Which value goes on. One of: highest, lowest. |

*Source:* Documentation of the open programs PowerSimulationsDynamics.jl and GridKit, whose controllers are made of these pieces

#### Exciter saturation

`ExciterSaturation`. How much more field current an exciter needs because its iron saturates, from the factor at two voltages.

**Inputs:** `voltage` in pu

**Outputs:** `added` in pu, `factor`

| Setting | Default | Unit | |
|---|---|---|---|
| `saturation` | quadratic |  | Curve through the two points: S = B (E - A)², E S = B (E - A)², or S = A exp(B E). One of: quadratic, scaled quadratic, exponential. |
| `voltage_1` | 3.0 | pu | Voltage of the first point |
| `factor_1` | 0.1 |  | Saturation factor at the first point |
| `voltage_2` | 4.0 | pu | Voltage of the second point |
| `factor_2` | 0.3 |  | Saturation factor at the second point |

*Source:* Documentation of the open programs PowerSimulationsDynamics.jl and GridKit; T. J. Overbye, open lectures of ECEN 667, Texas A&M University, 2021, lecture 11

### Exciters

#### Exciter with DC machine

`DCExciter`. A direct-current machine feeds the field, and a regulator with a lag feeds the field of that machine. With an independent supply it is an exciter of type DC1C, fed from the terminals one of type DC2C, after the descriptions in its sources.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `lead_time` | 0.0 | s | Lead of the regulator, T_C |
| `lag_time` | 0.0 | s | Lag of the regulator, T_B |
| `gain` | 50.0 | pu | Gain of the regulator, K_A |
| `time` | 0.05 | s | Lag of the amplifier, T_A |
| `lower` | -5.0 | pu | Lowest output of the regulator |
| `upper` | 5.0 | pu | Highest output of the regulator |
| `supply` | independent |  | What feeds the regulator. From the terminals, its limits are proportional to their voltage. One of: independent, terminals. |
| `exciter_constant` | 1.0 | pu | Resistance of the field circuit, K_E. Below 1 if the exciter feeds its own field |
| `self_excited` | false |  | Choose K_E so that the regulator has nothing to do in the operating point, as if its rheostat had been set by hand |
| `exciter_time` | 0.5 | s | Time of the exciter, T_E |
| `lowest_voltage` | 0.0 | pu | Lowest field voltage |
| `saturation` | quadratic |  | Curve through the two points: S = B (E - A)², E S = B (E - A)², or S = A exp(B E). One of: quadratic, scaled quadratic, exponential. |
| `voltage_1` | 3.0 | pu | Voltage of the first point |
| `factor_1` | 0.1 |  | Saturation factor at the first point |
| `voltage_2` | 4.0 | pu | Voltage of the second point |
| `factor_2` | 0.3 |  | Saturation factor at the second point |
| `feedback_gain` | 0.05 | pu | Gain of the damping feedback, K_F |
| `feedback_time` | 1.0 | s | Time of the damping feedback, T_F |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator. At a gate the higher value goes on. One of: none, sum, gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |

*Source:* Diagram of type DC1C in T. J. Overbye, Power System Stability, open lectures of ECEN 667, Texas A&M University, 2021, lectures 10 and 11; for the supply from the terminals STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0; documentation of the open program GridKit

#### Exciter with DC machine and PID regulator

`DCExciterPID`. A direct-current machine with a newer digital regulator. In its form of 2016 it is an exciter of type DC4C: a rectifier with a source of its own stands between regulator and machine. In that of 2005 it is one of type DC4B.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `form` | 2016 |  | The edition whose description is followed. In that of 2005 the terminal voltage feeds the regulator, and the settings of the source do not count. One of: 2005, 2016. |
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `proportional_gain` | 20.0 | pu | Proportional gain, K_P |
| `integral_gain` | 10.0 | 1/s | Integral gain, K_I |
| `derivative_gain` | 2.0 | s | Derivative gain, K_D |
| `derivative_time` | 0.05 | s | Lag of the derivative, T_D |
| `gain` | 1.0 | pu | Gain of the regulator, K_A |
| `time` | 0.05 | s | Lag of the amplifier, T_A |
| `lower` | -5.0 | pu | Lowest output of the regulator |
| `upper` | 5.0 | pu | Highest output of the regulator |
| `source` | terminals |  | The rectifier is fed from the terminals of the machine, or from a constant voltage. One of: terminals, independent. |
| `voltage_gain` | 1.0 | pu | Source voltage from the terminal voltage, or the constant one, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `source_commutation` | 0.0 | pu | Voltage the rectifier loses with its current |
| `highest_supply` | 2.0 | pu | Highest voltage behind the rectifier |
| `exciter_constant` | 1.0 | pu | Resistance of the field circuit, K_E. Below 1 if the exciter feeds its own field |
| `self_excited` | false |  | Choose K_E so that the regulator has nothing to do in the operating point, as if its rheostat had been set by hand |
| `exciter_time` | 0.8 | s | Time of the exciter, T_E |
| `lowest_voltage` | 0.0 | pu | Lowest field voltage |
| `saturation` | quadratic |  | Curve through the two points: S = B (E - A)², E S = B (E - A)², or S = A exp(B E). One of: quadratic, scaled quadratic, exponential. |
| `voltage_1` | 3.0 | pu | Voltage of the first point |
| `factor_1` | 0.1 |  | Saturation factor at the first point |
| `voltage_2` | 4.0 | pu | Voltage of the second point |
| `factor_2` | 0.3 |  | Saturation factor at the second point |
| `feedback_gain` | 0.0 | pu | Gain of the damping feedback, K_F |
| `feedback_time` | 1.0 | s | Time of the damping feedback, T_F |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator. At a gate the higher value goes on. One of: none, sum, gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* For the form of 2005 the diagram of type DC4B in T. J. Overbye, Power System Stability, open lectures of ECEN 667, Texas A&M University, 2021, lectures 10 and 11; for that of 2016 STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Exciter with alternator and diodes

`ACExciter`. An alternator feeds the field through diodes, often without brushes. In its form of 2016 it is an exciter of type AC1C, which also limits voltage and current of the exciter's field. With a second stage that reads this current it is one of type AC2C, and with a feedback from the regulator one of type AC5C. In its form of 1981 it is one of type AC1.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `form` | 2016 |  | The edition whose description is followed. In that of 1981 only the regulator is limited, and the voltage of the exciter does not fall below zero. One of: 1981, 2016. |
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `lead_time` | 0.0 | s | Lead of the regulator, T_C |
| `lag_time` | 0.0 | s | Lag of the regulator, T_B |
| `gain` | 200.0 | pu | Gain of the regulator, K_A |
| `time` | 0.02 | s | Lag of the amplifier, T_A |
| `lower` | -10.0 | pu | Lowest output of the regulator |
| `upper` | 10.0 | pu | Highest output of the regulator |
| `second_gain` | 1.0 | pu | Gain of a second stage, K_B |
| `current_feedback` | 0.0 | pu | Part of the exciter's field current that the second stage reads, K_H |
| `lowest_drive` | -8.0 | pu | Lowest field voltage of the exciter |
| `highest_drive` | 8.0 | pu | Highest field voltage of the exciter |
| `exciter_constant` | 1.0 | pu | Resistance of the field circuit, K_E |
| `exciter_time` | 1.0 | s | Time of the exciter, T_E |
| `lowest_voltage` | 0.0 | pu | Lowest voltage of the exciter |
| `highest_field_current` | 20.0 | pu | Highest field current of the exciter |
| `commutation` | 0.2 | pu | Voltage the diodes lose with the field current, K_C |
| `demagnetisation` | 0.4 | pu | How strongly the field current weakens the alternator, K_D |
| `saturation` | quadratic |  | Curve through the two points: S = B (E - A)², E S = B (E - A)², or S = A exp(B E). One of: quadratic, scaled quadratic, exponential. |
| `voltage_1` | 4.0 | pu | Voltage of the first point |
| `factor_1` | 0.1 |  | Saturation factor at the first point |
| `voltage_2` | 5.0 | pu | Voltage of the second point |
| `factor_2` | 0.3 |  | Saturation factor at the second point |
| `feedback_from` | field current |  | What the damping feedback reads: the field current of the exciter, or the output of the regulator. One of: field current, regulator. |
| `feedback_gain` | 0.03 | pu | Gain of the damping feedback, K_F |
| `feedback_time` | 1.0 | s | Time of the damping feedback, T_F |
| `feedback_lead_time` | 0.0 | s | Lead in this feedback, T_F3 |
| `feedback_lag_time` | 0.0 | s | Second lag in this feedback, T_F2 |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate behind the regulator. At a gate the higher value goes on. One of: none, sum, output gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate behind the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, output gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |

*Source:* For the form of 1981 IEEE Committee Report, Excitation System Models for Power System Stability Studies, IEEE Transactions PAS-100, 1981, as shown in T. J. Overbye, Power System Stability, open lectures of ECEN 667, Texas A&M University, 2021, lectures 10 and 11, and the documentation of the open programs PowerSimulationsDynamics.jl and GridKit; for what that of 2016 adds STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Exciter with alternator and PID regulator

`ACExciterPID`. An alternator with diodes. A digital regulator with three parts drives it through a rectifier with a source of its own. An exciter of type AC8C, after the description in its source; with a constant source it is close to the older AC8B.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `proportional_gain` | 50.0 | pu | Proportional gain, K_P |
| `integral_gain` | 10.0 | 1/s | Integral gain, K_I |
| `derivative_gain` | 10.0 | s | Derivative gain, K_D |
| `derivative_time` | 0.05 | s | Lag of the derivative, T_D |
| `regulator_lower` | -10.0 | pu | Lowest output of the voltage regulator |
| `regulator_upper` | 10.0 | pu | Highest output of the voltage regulator |
| `gain` | 1.0 | pu | Gain of the regulator, K_A |
| `time` | 0.02 | s | Lag of the amplifier, T_A |
| `lower` | -10.0 | pu | Lowest output of the regulator |
| `upper` | 10.0 | pu | Highest output of the regulator |
| `source` | terminals |  | The rectifier is fed from the terminals of the machine, or from a constant voltage. One of: terminals, independent. |
| `voltage_gain` | 1.0 | pu | Source voltage from the terminal voltage, or the constant one, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `source_commutation` | 0.0 | pu | Voltage the rectifier loses with its current |
| `highest_supply` | 2.0 | pu | Highest voltage behind the rectifier |
| `exciter_constant` | 1.0 | pu | Resistance of the field circuit, K_E |
| `exciter_time` | 1.0 | s | Time of the exciter, T_E |
| `lowest_voltage` | 0.0 | pu | Lowest voltage of the exciter |
| `highest_field_current` | 20.0 | pu | Highest field current of the exciter |
| `commutation` | 0.2 | pu | Voltage the diodes lose with the field current, K_C |
| `demagnetisation` | 0.4 | pu | How strongly the field current weakens the alternator, K_D |
| `saturation` | quadratic |  | Curve through the two points: S = B (E - A)², E S = B (E - A)², or S = A exp(B E). One of: quadratic, scaled quadratic, exponential. |
| `voltage_1` | 4.0 | pu | Voltage of the first point |
| `factor_1` | 0.1 |  | Saturation factor at the first point |
| `voltage_2` | 5.0 | pu | Voltage of the second point |
| `factor_2` | 0.3 |  | Saturation factor at the second point |
| `stabiliser_place` | error |  | The stabiliser is added to the voltage error, or late: after the gate of the underexcitation limiter. One of: error, late. |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. At a gate the higher value goes on. One of: none, sum, gate, output gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate, output gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Exciter with alternator and regulator of its field current

`ACExciterFieldCurrent`. An alternator with diodes. The voltage regulator gives the reference for an inner regulator, which reads field current and field voltage. An exciter of type AC7C, after the description in its source.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `proportional_gain` | 20.0 | pu | Proportional gain, K_P |
| `integral_gain` | 5.0 | 1/s | Integral gain, K_I |
| `derivative_gain` | 0.0 | s | Derivative gain, K_D |
| `derivative_time` | 0.05 | s | Lag of the derivative, T_D |
| `regulator_lower` | -5.0 | pu | Lowest output of the voltage regulator |
| `regulator_upper` | 5.0 | pu | Highest output of the voltage regulator |
| `inner_proportional_gain` | 20.0 | pu | Proportional gain of the inner regulator |
| `inner_integral_gain` | 0.0 | 1/s | Integral gain of the inner regulator |
| `inner_lower` | -20.0 | pu | Lowest output of the inner regulator |
| `inner_upper` | 20.0 | pu | Highest output of the inner regulator |
| `voltage_feedback` | 0.0 | pu | Part of the field voltage that the inner regulator reads, K_F1 |
| `current_feedback` | 0.1 | pu | Part of the exciter's field current that the inner regulator reads, K_F2 |
| `supplied_by` | source |  | What the inner regulator's rectifier is fed from: the source, or the field voltage itself. One of: source, field voltage. |
| `own_supply` | 1.0 | pu | Part of the field voltage in the second case, K_R |
| `negative_share` | 0.0 | pu | How far the drive of the exciter may be negative, as a part of its field current, K_L |
| `source` | terminals |  | The rectifier is fed from the terminals of the machine, or from a constant voltage. One of: terminals, independent. |
| `voltage_gain` | 1.0 | pu | Source voltage from the terminal voltage, or the constant one, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `source_commutation` | 0.0 | pu | Voltage the rectifier loses with its current |
| `highest_supply` | 2.0 | pu | Highest voltage behind the rectifier |
| `exciter_constant` | 1.0 | pu | Resistance of the field circuit, K_E |
| `exciter_time` | 1.0 | s | Time of the exciter, T_E |
| `lowest_voltage` | 0.0 | pu | Lowest voltage of the exciter |
| `highest_field_current` | 20.0 | pu | Highest field current of the exciter |
| `commutation` | 0.2 | pu | Voltage the diodes lose with the field current, K_C |
| `demagnetisation` | 0.4 | pu | How strongly the field current weakens the alternator, K_D |
| `saturation` | quadratic |  | Curve through the two points: S = B (E - A)², E S = B (E - A)², or S = A exp(B E). One of: quadratic, scaled quadratic, exponential. |
| `voltage_1` | 4.0 | pu | Voltage of the first point |
| `factor_1` | 0.1 |  | Saturation factor at the first point |
| `voltage_2` | 5.0 | pu | Voltage of the second point |
| `factor_2` | 0.3 |  | Saturation factor at the second point |
| `feedback_gain` | 0.0 | pu | Gain of the damping feedback, K_F |
| `feedback_time` | 1.0 | s | Time of the damping feedback, T_F |
| `stabiliser_place` | error |  | The stabiliser is added to the voltage error, or late: after the gate of the underexcitation limiter. One of: error, late. |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. At a gate the higher value goes on. One of: none, sum, gate, output gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator, or a gate behind the inner regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate, output gate, last gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Exciter with alternator that feeds its regulator

`ACExciterSelfFed`. An alternator with diodes. The regulator takes its power from the field voltage itself, so the drive of the exciter is a product of both. An exciter of type AC3C, after the description in its source.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `proportional_gain` | 1.0 | pu | Proportional gain, K_P |
| `integral_gain` | 0.0 | 1/s | Integral gain, K_I |
| `derivative_gain` | 0.0 | s | Derivative gain, K_D |
| `derivative_time` | 0.1 | s | Lag of the derivative, T_D |
| `regulator_lower` | -5.0 | pu | Lowest output of the voltage regulator |
| `regulator_upper` | 5.0 | pu | Highest output of the voltage regulator |
| `lead_time` | 0.0 | s | Lead of the regulator, T_C |
| `lag_time` | 0.0 | s | Lag of the regulator, T_B |
| `gain` | 40.0 | pu | Gain of the regulator, K_A |
| `time` | 0.02 | s | Lag of the amplifier, T_A |
| `lower` | -1.0 | pu | Lowest output of the regulator |
| `upper` | 1.0 | pu | Highest output of the regulator |
| `own_supply` | 4.0 | pu | Voltage of the regulator's supply, as a multiple of the field voltage, K_R |
| `exciter_constant` | 1.0 | pu | Resistance of the field circuit, K_E |
| `exciter_time` | 1.0 | s | Time of the exciter, T_E |
| `lowest_voltage` | 0.0 | pu | Lowest voltage of the exciter |
| `highest_field_current` | 20.0 | pu | Highest field current of the exciter |
| `commutation` | 0.2 | pu | Voltage the diodes lose with the field current, K_C |
| `demagnetisation` | 0.4 | pu | How strongly the field current weakens the alternator, K_D |
| `saturation` | quadratic |  | Curve through the two points: S = B (E - A)², E S = B (E - A)², or S = A exp(B E). One of: quadratic, scaled quadratic, exponential. |
| `voltage_1` | 4.0 | pu | Voltage of the first point |
| `factor_1` | 0.1 |  | Saturation factor at the first point |
| `voltage_2` | 5.0 | pu | Voltage of the second point |
| `factor_2` | 0.3 |  | Saturation factor at the second point |
| `feedback_gain` | 0.1 | pu | Gain of the damping feedback, K_F |
| `feedback_time` | 1.0 | s | Time of the damping feedback, T_F |
| `bend_voltage` | 2.5 | pu | Field voltage at which the gain of the feedback changes, E_FDN |
| `gain_beyond` | 0.05 | pu | Gain of the feedback above this voltage, K_N |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate behind the regulator. At a gate the higher value goes on. One of: none, sum, output gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate behind the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, output gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Exciter with alternator and thyristors

`ACExciterControlled`. An alternator with a constant voltage feeds the field through a controlled rectifier. Its ceiling does not depend on the terminals. An exciter of type AC4C, after the description in its source.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `lowest_error` | -0.2 | pu | Lowest voltage error that counts |
| `highest_error` | 0.2 | pu | Highest voltage error that counts |
| `lead_time` | 0.0 | s | Lead of the regulator, T_C |
| `lag_time` | 0.0 | s | Lag of the regulator, T_B |
| `gain` | 200.0 | pu | Gain of the regulator, K_A |
| `time` | 0.02 | s | Lag of the rectifier, T_A |
| `lower` | -5.0 | pu | Lowest field voltage |
| `upper` | 6.0 | pu | Highest field voltage without field current |
| `commutation` | 0.05 | pu | Voltage the rectifier loses with the field current, K_C |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator. At a gate the higher value goes on. One of: none, sum, gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Exciter with alternator and regulator fed from the terminals

`ACExciterTerminalFed`. An alternator with diodes. The electronic regulator lives on the terminal voltage, so its limits fall with it, and a limiter of the exciter's field current takes away from its output. An exciter of type AC6C, after the description in its source.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `gain` | 400.0 | pu | Gain of the regulator, K_A |
| `lead_time` | 0.1 | s | Lead of the first stage, T_K |
| `time` | 0.05 | s | Lag of the first stage, T_A |
| `second_lead_time` | 2.0 | s | Lead of the second stage, T_C |
| `second_lag_time` | 8.0 | s | Lag of the second stage, T_B |
| `lower` | -60.0 | pu | Lowest output of the second stage |
| `upper` | 60.0 | pu | Highest output of the second stage |
| `lowest_drive` | -30.0 | pu | Lowest field voltage of the exciter at the rated terminal voltage |
| `highest_drive` | 40.0 | pu | Highest field voltage of the exciter at the rated terminal voltage |
| `limiter_reference` | 15.0 | pu | Field current of the exciter above which its limiter works, V_FELIM |
| `limiter_gain` | 50.0 | pu | Gain of this limiter, K_H |
| `limiter_lead_time` | 0.02 | s | Lead of this limiter, T_J |
| `limiter_lag_time` | 0.1 | s | Lag of this limiter, T_H |
| `limiter_highest` | 60.0 | pu | Most that this limiter takes away |
| `exciter_constant` | 1.0 | pu | Resistance of the field circuit, K_E |
| `exciter_time` | 1.0 | s | Time of the exciter, T_E |
| `lowest_voltage` | 0.0 | pu | Lowest voltage of the exciter |
| `highest_field_current` | 20.0 | pu | Highest field current of the exciter |
| `commutation` | 0.2 | pu | Voltage the diodes lose with the field current, K_C |
| `demagnetisation` | 0.4 | pu | How strongly the field current weakens the alternator, K_D |
| `saturation` | quadratic |  | Curve through the two points: S = B (E - A)², E S = B (E - A)², or S = A exp(B E). One of: quadratic, scaled quadratic, exponential. |
| `voltage_1` | 4.0 | pu | Voltage of the first point |
| `factor_1` | 0.1 |  | Saturation factor at the first point |
| `voltage_2` | 5.0 | pu | Voltage of the second point |
| `factor_2` | 0.3 |  | Saturation factor at the second point |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate behind the regulator. At a gate the higher value goes on. One of: none, sum, output gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate behind the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, output gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Exciter with alternator and power stage

`ACExciterPowerStage`. An alternator with diodes. A voltage regulator gives the reference for a regulator of the exciter's field current, which drives a thyristor bridge or a chopper. A second source may add voltage from the stator current. An exciter of type AC9C, after the description in its source; only the narrow transitions of the chopper are an addition.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `proportional_gain` | 10.0 | pu | Proportional gain, K_P |
| `integral_gain` | 10.0 | 1/s | Integral gain, K_I |
| `derivative_gain` | 0.0 | s | Derivative gain, K_D |
| `derivative_time` | 0.05 | s | Lag of the derivative, T_D |
| `regulator_lower` | 0.0 | pu | Lowest output of the voltage regulator |
| `regulator_upper` | 5.0 | pu | Highest output of the voltage regulator |
| `current_feedback` | 0.2 | pu | Part of the exciter's field current that the inner regulator reads, K_F |
| `current_time` | 0.01 | s | Lag of this measurement, T_F |
| `inner_proportional_gain` | 5.0 | pu | Proportional gain of the inner regulator |
| `inner_integral_gain` | 0.0 | 1/s | Integral gain of the inner regulator |
| `inner_lower` | -1.0 | pu | Lowest output of the inner regulator |
| `inner_upper` | 1.0 | pu | Highest output of the inner regulator |
| `gain` | 20.0 | pu | Gain of the regulator, K_A |
| `time` | 0.005 | s | Lag of the amplifier, T_A |
| `lower` | -20.0 | pu | Lowest output of the regulator |
| `upper` | 20.0 | pu | Highest output of the regulator |
| `power_stage` | thyristors |  | Thyristors give the voltage of the amplifier. A chopper gives it, nothing, or the voltage of its freewheeling path reversed. One of: thyristors, chopper. |
| `on_above` | 0.0 | pu | Chopper: output of the inner regulator from which it gives voltage, V_LIM1 |
| `reversed_below` | -0.1 | pu | Chopper: output below which its voltage is reversed, V_LIM2 |
| `transition` | 0.01 | pu | Chopper: range below each level over which its voltage goes to the next one. The source describes a jump, which could repeat without end |
| `freewheel_gain` | 0.4 | pu | Chopper: reversed voltage as a part of the exciter's field current, K_FW |
| `freewheel_lowest` | 0.0 | pu | Chopper: lowest reversed voltage |
| `freewheel_highest` | 10.0 | pu | Chopper: highest reversed voltage |
| `source` | terminals |  | The rectifier is fed from the terminals of the machine, or from a constant voltage. One of: terminals, independent. |
| `voltage_gain` | 1.0 | pu | Source voltage from the terminal voltage, or the constant one, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `source_commutation` | 0.0 | pu | Voltage the rectifier loses with its current |
| `highest_supply` | 2.0 | pu | Highest voltage behind the rectifier |
| `second_gain` | 0.0 | pu | Voltage of a second source for the stator current, which is added |
| `second_commutation` | 0.0 | pu | Voltage its rectifier loses with its current |
| `second_highest` | 1.0 | pu | Highest voltage of the second source |
| `exciter_constant` | 1.0 | pu | Resistance of the field circuit, K_E |
| `exciter_time` | 1.0 | s | Time of the exciter, T_E |
| `lowest_voltage` | 0.0 | pu | Lowest voltage of the exciter |
| `highest_field_current` | 20.0 | pu | Highest field current of the exciter |
| `commutation` | 0.2 | pu | Voltage the diodes lose with the field current, K_C |
| `demagnetisation` | 0.4 | pu | How strongly the field current weakens the alternator, K_D |
| `saturation` | quadratic |  | Curve through the two points: S = B (E - A)², E S = B (E - A)², or S = A exp(B E). One of: quadratic, scaled quadratic, exponential. |
| `voltage_1` | 4.0 | pu | Voltage of the first point |
| `factor_1` | 0.1 |  | Saturation factor at the first point |
| `voltage_2` | 5.0 | pu | Voltage of the second point |
| `factor_2` | 0.3 |  | Saturation factor at the second point |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator. At a gate the higher value goes on. One of: none, sum, gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Exciter with alternator and three regulators

`ACExciterPaths`. An alternator with diodes. Voltage regulator, limiters and stabiliser each have a regulator of their own, and the one in charge drives the exciter. A second source can help while the terminal voltage is low. An exciter of type AC11C, after the description in its source; only the narrow range in which the second source comes in is an addition.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `gain` | 20.0 | pu | Gain of the voltage regulator, K_PA |
| `integral_time` | 2.0 | s | Integral time of the voltage regulator, T_IA |
| `under_gain` | 20.0 | pu | Gain of the regulator for underexcitation, K_PU |
| `under_integral_time` | 2.0 | s | Integral time of this regulator, T_IU |
| `over_gain` | 20.0 | pu | Gain of the regulator for overexcitation, K_PO |
| `over_integral_time` | 2.0 | s | Integral time of this regulator, T_IO |
| `derivative_gain` | 4.0 |  | How much more fast changes count in the first two regulators and in the stabiliser's path, K_B |
| `derivative_time` | 0.5 | s | Time of this part, T_B |
| `regulator_lower` | -10.0 | pu | Lowest output of the voltage regulator |
| `regulator_upper` | 10.0 | pu | Highest output of the voltage regulator |
| `stabiliser_lower` | -3.0 | pu | Lowest output of the stabiliser's own path |
| `stabiliser_upper` | 3.0 | pu | Highest output of the stabiliser's own path |
| `lower` | 0.0 | pu | Lowest sum of regulator and stabiliser |
| `upper` | 10.0 | pu | Highest sum of regulator and stabiliser |
| `source` | terminals |  | The rectifier is fed from the terminals of the machine, or from a constant voltage. One of: terminals, independent. |
| `voltage_gain` | 1.0 | pu | Source voltage from the terminal voltage, or the constant one, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `source_commutation` | 0.0 | pu | Voltage the rectifier loses with its current |
| `highest_supply` | 2.0 | pu | Highest voltage behind the rectifier |
| `second_gain` | 0.0 | pu | Voltage of a second source for the stator current, which is added |
| `second_constant` | 0.0 | pu | Constant part of the second source, K_BOOST |
| `second_commutation` | 0.0 | pu | Voltage its rectifier loses with its current |
| `second_highest` | 1.0 | pu | Highest voltage of the second source |
| `second_below` | 0.0 | pu | Terminal voltage below which the second source is added, V_BOOST. Zero leaves it out |
| `second_range` | 0.01 | pu | Range below this voltage over which the second source comes in. The source describes a switch, which could work without end |
| `exciter_constant` | 1.0 | pu | Resistance of the field circuit, K_E |
| `exciter_time` | 1.0 | s | Time of the exciter, T_E |
| `lowest_voltage` | 0.0 | pu | Lowest voltage of the exciter |
| `highest_field_current` | 20.0 | pu | Highest field current of the exciter |
| `commutation` | 0.2 | pu | Voltage the diodes lose with the field current, K_C |
| `demagnetisation` | 0.4 | pu | How strongly the field current weakens the alternator, K_D |
| `saturation` | quadratic |  | Curve through the two points: S = B (E - A)², E S = B (E - A)², or S = A exp(B E). One of: quadratic, scaled quadratic, exponential. |
| `voltage_1` | 4.0 | pu | Voltage of the first point |
| `factor_1` | 0.1 |  | Saturation factor at the first point |
| `voltage_2` | 5.0 | pu | Voltage of the second point |
| `factor_2` | 0.3 |  | Saturation factor at the second point |
| `stabiliser_place` | error |  | The stabiliser is added to the voltage error, or has a regulator of its own whose output is added, always or only while a limiter has taken over at the first gates. One of: error, own path while a limiter acts, own path. |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. At a gate the higher value goes on. One of: none, sum, gate, output gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate, output gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Static exciter

`StaticExciter`. A thyristor bridge feeds the field from the terminals, so its highest voltage falls with theirs. In its form of 2016 it is an exciter of type ST1C, in that of 1981 one of type ST1.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `form` | 2016 |  | The edition whose description is followed. In that of 1981 the regulator itself has no limits, and the current also lowers the lowest field voltage. One of: 1981, 2016. |
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `lowest_error` | -0.2 | pu | Lowest voltage error that counts |
| `highest_error` | 0.2 | pu | Highest voltage error that counts |
| `lead_time` | 0.0 | s | Lead of the regulator, T_C |
| `lag_time` | 0.0 | s | Lag of the regulator, T_B |
| `second_lead_time` | 0.0 | s | Lead of the second stage |
| `second_lag_time` | 0.0 | s | Lag of the second stage |
| `gain` | 200.0 | pu | Gain of the regulator, K_A |
| `time` | 0.01 | s | Lag of the amplifier, T_A. It may be zero |
| `regulator_lower` | -10.0 | pu | Lowest output of the voltage regulator |
| `regulator_upper` | 10.0 | pu | Highest output of the voltage regulator |
| `lower` | -5.0 | pu | Lowest field voltage at the rated terminal voltage |
| `upper` | 6.0 | pu | Highest field voltage at the rated terminal voltage |
| `commutation` | 0.05 | pu | Voltage the bridge loses with the field current, K_C |
| `feedback_gain` | 0.0 | pu | Gain of the damping feedback, K_F |
| `feedback_time` | 1.0 | s | Time of the damping feedback, T_F |
| `current_limit` | 5.0 | pu | Field current above which the limiter works, I_LR |
| `current_gain` | 0.0 | pu | Gain of the limiter of the field current, K_LR. Zero turns it off |
| `stabiliser_place` | error |  | The stabiliser is added to the voltage error, or late: behind the regulator. One of: error, late. |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. At a gate the higher value goes on. One of: none, sum, gate, output gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate, output gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |

*Source:* For the form of 1981 IEEE Committee Report, Excitation System Models for Power System Stability Studies, IEEE Transactions PAS-100, 1981, as shown in T. J. Overbye, Power System Stability, open lectures of ECEN 667, Texas A&M University, 2021, lectures 10 and 11, and the documentation of the open program PowerSimulationsDynamics.jl; for what that of 2016 adds STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Static exciter with two regulators

`SourceControlledExciter`. A controlled rectifier behind a source made of terminal voltage and stator current. An inner regulator can hold the field voltage. In its form of 2016 it is an exciter of type ST4C, in that of 2005 one of type ST4B.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `form` | 2016 |  | The edition whose description is followed. In that of 2005 the lag lies between the two regulators, and the rectifier has no limits of its own. One of: 2005, 2016. |
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `proportional_gain` | 4.0 | pu | Proportional gain of the voltage regulator, K_PR |
| `integral_gain` | 4.0 | 1/s | Integral gain of the voltage regulator, K_IR |
| `lower` | -1.0 | pu | Lowest output of the voltage regulator |
| `upper` | 1.0 | pu | Highest output of the voltage regulator |
| `time` | 0.02 | s | Lag, T_A. It may be zero |
| `inner_proportional_gain` | 1.0 | pu | Proportional gain of the inner regulator |
| `inner_integral_gain` | 0.0 | 1/s | Integral gain of the inner regulator |
| `inner_lower` | -1.0 | pu | Lowest output of the inner regulator |
| `inner_upper` | 1.0 | pu | Highest output of the inner regulator |
| `bridge_lower` | -1.0 | pu | Lowest signal of the rectifier |
| `bridge_upper` | 1.0 | pu | Highest signal of the rectifier |
| `inner_feedback` | 0.0 | pu | Part of the field voltage that the inner regulator reads, K_G |
| `feedback_time` | 0.0 | s | Lag of this feedback, T_G |
| `highest_feedback` | 10.0 | pu | Highest value of this feedback |
| `source` | terminals |  | The rectifier is fed from the terminals of the machine, or from a constant voltage. One of: terminals, independent. |
| `voltage_gain` | 6.0 | pu | Source voltage from the terminal voltage, or the constant one, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `commutation` | 0.1 | pu | Voltage the rectifier loses with its current |
| `highest_supply` | 8.0 | pu | Highest voltage behind the rectifier |
| `stabiliser_place` | error |  | The stabiliser is added to the voltage error, or late: after the gate of the underexcitation limiter. One of: error, late. |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. At a gate the higher value goes on. One of: none, sum, gate, output gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate, output gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* For the form of 2005 the diagram of type ST4B in T. J. Overbye, Power System Stability, open lectures of ECEN 667, Texas A&M University, 2021, lectures 10 and 11 and the documentation of the open program GridKit; for what that of 2016 changes STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Static exciter with three paths

`StaticExciterPaths`. A thyristor bridge at the terminals. Voltage regulator and limiters each have two stages of lead and lag of their own, and the path of the one that acts drives the bridge. An exciter of type ST5C, after the description in its source.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `gain` | 200.0 | pu | Gain of the regulator, K_R |
| `regulator_times` | 1.0, 5.0, 0.5, 0.1 | s | Two stages of the voltage regulator: first lead, first lag, second lead, second lag |
| `under_times` | 1.0, 5.0, 0.5, 0.1 | s | Two stages while the underexcitation limiter has taken over: first lead, first lag, second lead, second lag |
| `over_times` | 1.0, 5.0, 0.5, 0.1 | s | Two stages while the overexcitation limiter has taken over: first lead, first lag, second lead, second lag |
| `lower` | -5.0 | pu | Lowest output, also at the rated terminal voltage |
| `upper` | 6.0 | pu | Highest output, also at the rated terminal voltage |
| `commutation` | 0.05 | pu | Voltage the bridge loses with the field current, K_C |
| `time` | 0.005 | s | Lag of the thyristor bridge, T_1 |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator. At a gate the higher value goes on. One of: none, sum, gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Static exciter with limiter of the field current

`StaticExciterFeedforward`. A controlled rectifier. The voltage regulator acts through an inner regulator of the field voltage and past it, and a limiter of the field current takes over at a gate. An exciter of type ST6C, after the descriptions in its sources.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `proportional_gain` | 20.0 | pu | Proportional gain of the voltage regulator, K_PA |
| `integral_gain` | 40.0 | 1/s | Integral gain of the voltage regulator, K_IA |
| `regulator_lower` | -5.0 | pu | Lowest output of the voltage regulator |
| `regulator_upper` | 5.0 | pu | Highest output of the voltage regulator |
| `direct_gain` | 1.0 | pu | Gain past the inner regulator, K_FF |
| `inner_gain` | 1.0 | pu | Gain of the inner regulator, K_M |
| `inner_feedback` | 1.0 | pu | Part of the field voltage that the inner regulator reads, K_G |
| `feedback_time` | 0.02 | s | Lag of this feedback, T_G |
| `lower` | -4.0 | pu | Lowest output of the inner regulator |
| `upper` | 5.0 | pu | Highest output of the inner regulator |
| `bridge_lower` | -4.0 | pu | Lowest signal of the rectifier |
| `bridge_upper` | 5.0 | pu | Highest signal of the rectifier |
| `time` | 0.01 | s | Lag of the rectifier, T_A. It may be zero |
| `current_limit` | 5.0 | pu | Field current at which the limiter leaves nothing, K_CI I_LR |
| `current_gain` | 15.0 | pu | Gain of the limiter of the field current, K_LR |
| `source` | terminals |  | The rectifier is fed from the terminals of the machine, or from a constant voltage. One of: terminals, independent. |
| `voltage_gain` | 1.0 | pu | Source voltage from the terminal voltage, or the constant one, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `source_current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `commutation` | 0.02 | pu | Voltage the rectifier loses with its current |
| `highest_supply` | 2.0 | pu | Highest voltage behind the rectifier |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator, or added behind the first gates, or a gate behind the regulator. At a gate the higher value goes on. One of: none, sum, gate, late sum, output gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator, or added behind the first gates, or a gate behind the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate, late sum, output gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0; the documentation of the open program PowerSimulationsDynamics.jl describes the older type ST6B with the same inner regulator and limiter

#### Static exciter with regulator of the field current

`StaticExciterFieldCurrent`. A controlled rectifier. The voltage regulator gives the reference for an inner regulator of the field current. A second source can add voltage from the stator current. An exciter of type ST8C, after the descriptions in its sources.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `proportional_gain` | 5.0 | pu | Proportional gain of the voltage regulator, K_PR |
| `integral_gain` | 10.0 | 1/s | Integral gain of the voltage regulator, K_IR |
| `regulator_lower` | 0.0 | pu | Lowest output of the voltage regulator |
| `regulator_upper` | 5.0 | pu | Highest output of the voltage regulator |
| `inner_proportional_gain` | 5.0 | pu | Proportional gain of the inner regulator |
| `inner_integral_gain` | 5.0 | 1/s | Integral gain of the inner regulator |
| `inner_lower` | -5.0 | pu | Lowest output of the inner regulator |
| `inner_upper` | 6.0 | pu | Highest output of the inner regulator |
| `current_feedback` | 1.0 | pu | Part of the field current that the inner regulator reads, K_F |
| `feedback_time` | 0.01 | s | Lag of this measurement, T_F |
| `gain` | 1.0 | pu | Gain of the rectifier, K_A |
| `time` | 0.01 | s | Lag of the rectifier, T_A |
| `lower` | -5.0 | pu | Lowest signal of the rectifier |
| `upper` | 6.0 | pu | Highest signal of the rectifier |
| `source` | terminals |  | The rectifier is fed from the terminals of the machine, or from a constant voltage. One of: terminals, independent. |
| `voltage_gain` | 1.0 | pu | Source voltage from the terminal voltage, or the constant one, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `commutation` | 0.05 | pu | Voltage the rectifier loses with its current |
| `highest_supply` | 2.0 | pu | Highest voltage behind the rectifier |
| `second_gain` | 0.0 | pu | Voltage of a second source for the stator current, which is added, K_I2 |
| `second_commutation` | 0.0 | pu | Voltage its rectifier loses with the field current |
| `second_highest` | 1.0 | pu | Highest voltage of the second source |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator. At a gate the higher value goes on. One of: none, sum, gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0; documentation of the open program PowerSimulationsDynamics.jl, without the second source and the limiters

#### Static exciter with compound source

`StaticExciterCompound`. The rectifier is fed from terminal voltage and stator current together, and the regulator controls how much of it reaches the field. The field voltage never becomes negative. An exciter of type ST2C, after the description in its source.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `proportional_gain` | 1.0 | pu | Proportional gain of the voltage regulator, K_PR |
| `integral_gain` | 0.0 | 1/s | Integral gain of the voltage regulator, K_IR |
| `regulator_lower` | -1.0 | pu | Lowest output of the voltage regulator |
| `regulator_upper` | 1.0 | pu | Highest output of the voltage regulator |
| `gain` | 100.0 | pu | Gain of the regulator, K_A |
| `time` | 0.1 | s | Lag of the amplifier, T_A |
| `lower` | 0.0 | pu | Lowest output of the regulator |
| `upper` | 1.0 | pu | Highest output of the regulator |
| `source` | terminals |  | The rectifier is fed from the terminals of the machine, or from a constant voltage. One of: terminals, independent. |
| `voltage_gain` | 5.0 | pu | Source voltage from the terminal voltage, or the constant one, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `commutation` | 0.5 | pu | Voltage the rectifier loses with its current |
| `highest_supply` | 8.0 | pu | Highest voltage behind the rectifier |
| `exciter_constant` | 1.0 | pu | Part of the field voltage that the source has to make up for, K_E |
| `exciter_time` | 0.5 | s | Time of the exciter, T_E |
| `highest_voltage` | 6.0 | pu | Highest field voltage |
| `feedback_gain` | 0.05 | pu | Gain of the damping feedback, K_F |
| `feedback_time` | 1.0 | s | Time of the damping feedback, T_F |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator. At a gate the higher value goes on. One of: none, sum, gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Static exciter with loop of the field voltage

`StaticExciterFieldVoltage`. A controlled rectifier behind a source made of terminal voltage and stator current. The voltage regulator gives the reference for a loop that holds the field voltage. An exciter of type ST3C, after the description in its source.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `lowest_error` | -0.2 | pu | Lowest voltage error that counts |
| `highest_error` | 0.2 | pu | Highest voltage error that counts |
| `proportional_gain` | 1.0 | pu | Proportional gain of the voltage regulator, K_PR |
| `integral_gain` | 0.0 | 1/s | Integral gain of the voltage regulator, K_IR |
| `regulator_lower` | -1.0 | pu | Lowest output of the voltage regulator |
| `regulator_upper` | 1.0 | pu | Highest output of the voltage regulator |
| `lead_time` | 0.0 | s | Lead of the regulator, T_C |
| `lag_time` | 0.0 | s | Lag of the regulator, T_B |
| `gain` | 200.0 | pu | Gain behind the regulator, K_A |
| `lower` | -10.0 | pu | Lowest reference of the inner loop |
| `upper` | 10.0 | pu | Highest reference of the inner loop |
| `inner_gain` | 8.0 | pu | Gain of the inner loop, K_M |
| `time` | 0.4 | s | Lag of the inner loop, T_M |
| `bridge_lower` | 0.0 | pu | Lowest signal of the rectifier |
| `bridge_upper` | 1.0 | pu | Highest signal of the rectifier |
| `inner_feedback` | 1.0 | pu | Part of the field voltage that the inner loop reads, K_G |
| `highest_feedback` | 6.0 | pu | Highest value of this feedback |
| `source` | terminals |  | The rectifier is fed from the terminals of the machine, or from a constant voltage. One of: terminals, independent. |
| `voltage_gain` | 6.0 | pu | Source voltage from the terminal voltage, or the constant one, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `commutation` | 0.2 | pu | Voltage the rectifier loses with its current |
| `highest_supply` | 8.0 | pu | Highest voltage behind the rectifier |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator. At a gate the higher value goes on. One of: none, sum, gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Static exciter with limited reference

`StaticExciterReference`. A thyristor bridge at the terminals. The limiters change the reference of the voltage, which has limits of its own, and a slow feedback of the field voltage replaces an integral. An exciter of type ST7C, after the descriptions in its sources. In both, the feedback lowers the limits behind the gain; with K_L = K_H = 1 the upper one is then below many usual operating points.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `voltage_lead_time` | 0.0 | s | Lead of the measured voltage, T_G |
| `voltage_lag_time` | 0.0 | s | Lag of the measured voltage, T_F |
| `lowest_reference` | 0.8 | pu | Lowest reference of the voltage |
| `highest_reference` | 1.2 | pu | Highest reference of the voltage |
| `gain` | 40.0 | pu | Gain of the regulator, K_PA |
| `lead_time` | 0.0 | s | Lead of the regulator, T_C |
| `lag_time` | 0.0 | s | Lag of the regulator, T_B |
| `lower` | -4.0 | pu | Lowest field voltage at the rated terminal voltage |
| `upper` | 5.0 | pu | Highest field voltage at the rated terminal voltage |
| `feedback_gain` | 1.0 | pu | Part of the field voltage that is fed back, K_IA |
| `feedback_time` | 3.0 | s | Lag of this feedback, T_IA |
| `low_share` | 0.2 | pu | Part of the feedback in the lower limit behind the gain, K_H |
| `high_share` | 0.2 | pu | Part of the feedback in the upper limit behind the gain, K_L |
| `time` | 0.01 | s | Lag of the rectifier, T_A. It may be zero |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. At a gate the higher value goes on. One of: none, sum, gate, output gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate, output gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0; compared with the model of the open program Dynawo (RTE, MPL 2.0), which is wired in the same way

#### Static exciter with differential part

`StaticExciterDifferential`. A controlled rectifier. Fast changes of the terminal voltage act on it directly, outside a dead band. Its integral is a feedback of its own limited output, so it never runs away. An exciter of type ST9C, after the description in its source; the change between the two integral times is sharp.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `derivative_gain` | 0.02 | s | How strongly the rate of the voltage counts, T_CD |
| `derivative_time` | 0.02 | s | Lag of this rate, T_BD |
| `deadband` | 0.05 | pu | Rate that is ignored, to each side, Z_A |
| `gain` | 10.0 | pu | Gain of the regulator, K_A |
| `integral_time` | 2.0 | s | Integral time of the regulator, T_A |
| `under_integral_time` | 2.0 | s | Integral time while the underexcitation limiter has taken over, T_AUEL |
| `lower` | -0.8 | pu | Lowest output of the regulator |
| `upper` | 1.0 | pu | Highest output of the regulator |
| `bridge_gain` | 1.0 | pu | Gain of the rectifier, K_AS |
| `time` | 0.005 | s | Lag of the rectifier, T_AS |
| `source` | terminals |  | The rectifier is fed from the terminals of the machine, or from a constant voltage. One of: terminals, independent. |
| `voltage_gain` | 6.0 | pu | Source voltage from the terminal voltage, or the constant one, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `commutation` | 0.1 | pu | Voltage the rectifier loses with its current |
| `highest_supply` | 8.0 | pu | Highest voltage behind the rectifier |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator. At a gate the higher value goes on. One of: none, sum, gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

#### Static exciter with path for the stabiliser

`StaticExciterStages`. A controlled rectifier. Voltage regulator, limiters and stabiliser each have two stages of lead and lag, and the stabiliser can go on working while a limiter is in charge. An exciter of type ST10C, after the description in its source.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `gain` | 400.0 | pu | Gain of the regulator, K_R |
| `regulator_times` | 1.0, 5.0, 0.5, 0.1 | s | Two stages of the voltage regulator and of the stabiliser's path: first lead, first lag, second lead, second lag |
| `under_times` | 1.0, 5.0, 0.5, 0.1 | s | Two stages while the underexcitation limiter has taken over: first lead, first lag, second lead, second lag |
| `over_times` | 1.0, 5.0, 0.5, 0.1 | s | Two stages while the overexcitation limiter has taken over: first lead, first lag, second lead, second lag |
| `stabiliser_lower` | -3.0 | pu | Lowest output of the stabiliser's own path |
| `stabiliser_upper` | 3.0 | pu | Highest output of the stabiliser's own path |
| `lower` | -5.0 | pu | Lowest signal of the rectifier |
| `upper` | 6.0 | pu | Highest signal of the rectifier |
| `time` | 0.005 | s | Lag of the rectifier, T_1 |
| `source` | terminals |  | The rectifier is fed from the terminals of the machine, or from a constant voltage. One of: terminals, independent. |
| `voltage_gain` | 1.0 | pu | Source voltage from the terminal voltage, or the constant one, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `commutation` | 0.05 | pu | Voltage the rectifier loses with its current |
| `highest_supply` | 2.0 | pu | Highest voltage behind the rectifier |
| `stabiliser_place` | error |  | The stabiliser is added to the voltage error, or has a regulator of its own whose output is added, always or only while a limiter has taken over at the first gates. One of: error, own path while a limiter acts, own path. |
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. At a gate the higher value goes on. One of: none, sum, gate, output gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error, or a gate at the regulator, or a gate behind the regulator. In a sum it is negative to lower the voltage, at a gate the lower value goes on. One of: none, sum, gate, output gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

### Stabilisers

#### Stabiliser with one input

`SpeedStabiliser`. Damps the swings of a machine through its exciter: a washout, a filter against twisting of the shaft, two stages of lead and lag, and limits. Its input is speed, frequency or power, as its change or as a whole. A stabiliser of type PSS1A, after the descriptions in its sources.

**Inputs:** `in` in pu

**Outputs:** `signal` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `gain` | 10.0 | pu | Gain, K_S |
| `transducer_time` | 0.02 | s | Lag of the measurement |
| `washout_time` | 10.0 | s | Time after which a lasting change is forgotten |
| `filter_a1` | 0.0 | s | Filter: factor of s in the first denominator |
| `filter_a2` | 0.0 | s^2 | Filter: factor of s² in the first denominator |
| `filter_a3` | 0.0 | s | Filter: factor of s in the second denominator |
| `filter_a4` | 0.0 | s^2 | Filter: factor of s² in the second denominator |
| `filter_a5` | 0.0 | s | Filter: factor of s in the numerator |
| `filter_a6` | 0.0 | s^2 | Filter: factor of s² in the numerator |
| `lead_1` | 0.2 | s | Lead of the first stage |
| `lag_1` | 0.02 | s | Lag of the first stage |
| `lead_2` | 0.2 | s | Lead of the second stage |
| `lag_2` | 0.02 | s | Lag of the second stage |
| `lower` | -0.1 | pu | Lowest output |
| `upper` | 0.1 | pu | Highest output |

*Source:* Documentation of the open programs GridKit and PowerSimulationsDynamics.jl

#### Stabiliser with two inputs

`DualStabiliser`. Finds the change of speed from speed and electrical power together. So it neither sees the twisting of the shaft nor reacts to a change of the turbine power. A stabiliser of type PSS2C, after the description in its source; with three stages and without the switch it is one of type PSS2B, and with integrators one of type PSS7C.

**Inputs:** `first` in pu, `second` in pu

**Outputs:** `signal` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `lower_1` | -1.0 | pu | Lowest value of the first input that counts |
| `upper_1` | 1.0 | pu | Highest value of the first input that counts |
| `washouts_1` | 10.0, 10.0 | s | Two washouts of the first input. Zero leaves one out |
| `transducer_1` | 0.0 | s | Lag of the first input |
| `lower_2` | -2.0 | pu | Lowest value of the second input that counts |
| `upper_2` | 2.0 | pu | Highest value of the second input that counts |
| `washouts_2` | 10.0, 0.0 | s | Two washouts of the second input. Zero leaves one out |
| `transducer_2` | 10.0 | s | Lag of the second input, which makes an integral of it |
| `gain_2` | 1.0 | pu | Gain of the second input, K_S2. For power it is the lag divided by twice the inertia constant |
| `gain_3` | 1.0 | pu | How much of the second signal is added before the filter, K_S3 |
| `ramp_lead` | 0.5 | s | Lead of the filter that follows a ramp, T_8 |
| `ramp_lag` | 0.1 | s | Lag of this filter, T_9 |
| `ramp_lags` | 5 |  | Lags in each stage of this filter, M |
| `ramp_stages` | 1 |  | Stages of this filter, N. Zero leaves it out |
| `gain` | 10.0 | pu | Gain of the stabiliser, K_S1 |
| `compensation` | lead and lag |  | How the phase is corrected: by four stages of lead and lag, or by a chain of integrators whose sum is fed back. One of: lead and lag, integrators. |
| `leads` | 0.2, 0.2, 0.0, 0.0 | s | Leads of the four stages |
| `lags` | 0.02, 0.02, 0.0, 0.0 | s | Lags of the four stages. A stage without times does nothing |
| `direct_gain` | 25.0 | pu | What passes the integrators at once, K_0 |
| `integrator_times` | 0.05, 0.05, 0.0, 0.0 | s | Times of the four integrators. Zero at the third or the fourth ends the chain before it |
| `integrator_gains` | 10.0, 1.0, 1.0, 1.0 | pu | Part of each integrator in the output, K_1 to K_4 |
| `lower` | -0.1 | pu | Lowest output |
| `upper` | 0.1 | pu | Highest output |
| `switched` | false |  | The stabiliser works only while the machine gives enough power, an input of its own |
| `power_on` | 0.3 | pu | Power above which it is switched on |
| `power_off` | 0.2 | pu | Power below which it is switched off |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

### Governors

#### Governor with droop

`SteamGovernor`. The simplest governor: the valve follows the speed with a droop, and a steam turbine with a reheater follows the valve. A governor of type TGOV1, after the descriptions in its sources.

**Inputs:** `speed` in pu, `load_reference` in pu

**Outputs:** `power` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `droop` | 0.05 | pu | Change of speed that moves the valve through its whole way |
| `valve_time` | 0.4 | s | Lag of the valve and the steam behind it |
| `lower` | 0.0 | pu | Lowest position of the valve |
| `upper` | 1.0 | pu | Highest position of the valve |
| `lead_time` | 2.0 | s | Lead of the turbine: share of the high pressure times the reheater time |
| `lag_time` | 7.0 | s | Time of the reheater |
| `damping` | 0.0 | pu | Power the turbine loses with speed |
| `start_power` | 0.8 | pu | Mechanical power at the start |

*Source:* Documentation of the open programs PowerSimulationsDynamics.jl and GridKit

#### Governor and steam turbine

`SteamTurbineGovernor`. A valve with limits on its speed and its way, and a steam turbine of up to four stages on one or two shafts. A governor of type IEEEG1, after the descriptions in its sources. The dead band at the valve, a loose gear, is not included.

**Inputs:** `speed` in pu, `load_reference` in pu

**Outputs:** `first_power` in pu, `second_power` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `gain` | 20.0 | pu | Change of the valve for a change of speed, one over the droop |
| `lead_time` | 0.0 | s | Lead of the speed relay |
| `lag_time` | 0.0 | s | Lag of the speed relay |
| `deadband` | 0.0 | pu | Change of speed that is ignored, to each side |
| `deadband_form` | step |  | Outside the dead band, the whole change of speed counts, or only what lies beyond its edge. One of: step, offset. |
| `servo_time` | 0.2 | s | Time of the servo motor |
| `opening_rate` | 0.2 | 1/s | Fastest opening of the valve |
| `closing_rate` | 0.3 | 1/s | Fastest closing of the valve |
| `lower` | 0.0 | pu | Lowest position of the valve |
| `upper` | 1.0 | pu | Highest position of the valve |
| `valve_curve` | table |  | Steam flow for the position of the valve: one row for each point, with position and flow, both rising |
| `stage_times` | 0.3, 7.0, 0.5, 0.0 | s | Lags of the steam: inlet, reheater, crossover, second reheater. Zero leaves one out |
| `first_shaft` | 0.3, 0.3, 0.4, 0.0 |  | Share of the power behind each lag, on the first shaft |
| `second_shaft` | 0.0, 0.0, 0.0, 0.0 |  | Share of the power behind each lag, on the second shaft |
| `start_power` | 0.8 | pu | Mechanical power of both shafts at the start |

*Source:* IEEE Committee Report, Dynamic Models for Steam and Hydro Turbines in Power System Studies, IEEE Transactions PAS-92, 1973, and the documentation of the open program GridKit

#### Governor and water turbine

`HydroGovernor`. A gate with limits on its speed and its way, an additional droop for fast changes, and a water turbine for small changes. When the gate opens, the power falls at first, because the water has to gain speed. A governor of type IEEEG3, after the descriptions in its sources. The load reference is a position of the gate.

**Inputs:** `speed` in pu, `load_reference` in pu

**Outputs:** `power` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `droop` | 0.05 | pu | Lasting droop, from the gate back to the speed |
| `transient_droop` | 0.4 | pu | Additional droop for fast changes |
| `reset_time` | 5.0 | s | Time after which the additional droop has faded |
| `pilot_time` | 0.05 | s | Lag of the pilot valve |
| `servo_time` | 0.2 | s | Time of the servo motor of the gate |
| `opening_rate` | 0.15 | 1/s | Fastest opening of the gate |
| `closing_rate` | 0.15 | 1/s | Fastest closing of the gate |
| `lower` | 0.0 | pu | Lowest position of the gate |
| `upper` | 1.0 | pu | Highest position of the gate |
| `water_time` | 1.0 | s | Time the head needs to bring the water to its rated speed |
| `flow_head` | 0.5 | pu | Change of flow for a change of head, a11 |
| `flow_gate` | 1.0 | pu | Change of flow for a change of gate, a13 |
| `torque_head` | 1.5 | pu | Change of torque for a change of head, a21 |
| `torque_gate` | 1.0 | pu | Change of torque for a change of gate, a23 |
| `start_power` | 0.8 | pu | Mechanical power at the start |

*Source:* IEEE Committee Report, Dynamic Models for Steam and Hydro Turbines in Power System Studies, IEEE Transactions PAS-92, 1973, as shown in T. J. Overbye, open lectures of ECEN 667, Texas A&M University, 2021, lecture 13

#### Load controller

`LoadController`. Brings the electrical power back to its set value within minutes. It moves the load reference of a governor. A controller of type LCFB1, after the description in its source.

**Inputs:** `power` in pu, `speed` in pu, `load_setting` in pu

**Outputs:** `load_reference` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `transducer_time` | 1.0 | s | Lag of the measured power |
| `frequency_bias` | 10.0 | pu | Power that a change of speed is worth, so that the controller does not work against the governor |
| `deadband` | 0.0 | pu | Error that is ignored, to each side |
| `highest_error` | 0.1 | pu | Highest error that counts, to each side |
| `proportional_gain` | 0.0 | pu | Proportional gain, K_P |
| `integral_gain` | 0.02 | 1/s | Integral gain, K_I |
| `limit` | 0.2 | pu | Largest change of the reference, up or down |
| `start_power` | 0.8 | pu | Electrical power at the start |

*Source:* STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0, after one description only

### Machines for grids

#### Classical machine

`ClassicalMachine`. The simplest synchronous machine: a constant voltage behind a reactance, and the inertia of the shaft. Good for the first swing. It does not read the field voltage.

**Inputs:** `stator` (5) in pu, `field_voltage` in pu, `mechanical` in pu

**Outputs:** `rotor` (6) in pu, `speed` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `transient_reactance` | 0.3 | pu | Reactance behind which the voltage stays, x'd |
| `stator_resistance` | 0.0 | pu | Resistance of the stator |
| `inertia` | 4.0 | s | Inertia constant H: energy at rated speed for each unit of the rating |
| `damping` | 0.0 | pu | Torque that brakes for a change of speed, D |
| `frequency` | 50.0 | Hz | Rated frequency |
| `mechanical_input` | power |  | What the turbine gives. Power is divided by the speed. One of: power, torque. |
| `voltage_with_speed` | false |  | The inner voltage grows with the speed. Descriptions differ in this; without it, the speed counts as rated in the stator |
| `start_voltage` | 1.0 | pu | Voltage at the terminals at the start |
| `start_angle` | 0.0 | deg | Angle of this voltage at the start |
| `start_active_power` | 0.8 | pu | Active power at the start |
| `start_reactive_power` | 0.3 | pu | Reactive power at the start |

*Source:* Documentation of the open program PowerSimulationsDynamics.jl

#### Machine with transient windings

`TransientMachine`. A synchronous machine whose rotor has a field winding and one winding in the q axis, or the field winding alone, which is also called model 1.0. Both axes may have different transient reactances. The iron raises the field current by a factor that follows the transient voltage of the q axis.

**Inputs:** `stator` (5) in pu, `field_voltage` in pu, `mechanical` in pu

**Outputs:** `rotor` (6) in pu, `speed` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `windings` | field and q axis |  | The windings of the rotor. With the field alone, the transient values of the q axis do not count. One of: field, field and q axis. |
| `d_reactance` | 1.6 | pu | Synchronous reactance of the d axis, xd |
| `q_reactance` | 1.5 | pu | Synchronous reactance of the q axis, xq |
| `d_transient_reactance` | 0.3 | pu | Transient reactance of the d axis, x'd |
| `q_transient_reactance` | 0.5 | pu | Transient reactance of the q axis, x'q |
| `d_transient_time` | 6.0 | s | Transient time of the d axis with an open stator, T'd0 |
| `q_transient_time` | 0.8 | s | Transient time of the q axis with an open stator, T'q0 |
| `saturation` | scaled quadratic |  | Curve through the two factors: S = B (ψ - A)², ψ S = B (ψ - A)², or S = B ψ^A. One of: quadratic, scaled quadratic, power. |
| `factor_10` | 0.0 |  | Saturation factor at the flux 1.0 |
| `factor_12` | 0.0 |  | Saturation factor at the flux 1.2 |
| `stator_resistance` | 0.0 | pu | Resistance of the stator |
| `inertia` | 4.0 | s | Inertia constant H: energy at rated speed for each unit of the rating |
| `damping` | 0.0 | pu | Torque that brakes for a change of speed, D |
| `frequency` | 50.0 | Hz | Rated frequency |
| `mechanical_input` | power |  | What the turbine gives. Power is divided by the speed. One of: power, torque. |
| `voltage_with_speed` | false |  | The inner voltage grows with the speed. Descriptions differ in this; without it, the speed counts as rated in the stator |
| `start_voltage` | 1.0 | pu | Voltage at the terminals at the start |
| `start_angle` | 0.0 | deg | Angle of this voltage at the start |
| `start_active_power` | 0.8 | pu | Active power at the start |
| `start_reactive_power` | 0.3 | pu | Reactive power at the start |

*Source:* Documentation of the open program PowerSimulationsDynamics.jl, machine with one winding in each axis. For the saturation WECC, Key issues with the Kis term in generator models GENTPJ and GENQEJ, 2026, field current of the type GENSAL

#### Machine with round rotor

`RoundRotorMachine`. A synchronous machine for steam and gas turbines: field and damper in the d axis, two windings in the q axis, and saturation of both axes. A machine of type GENROU, or GENROE with the power law, after the descriptions in its sources.

**Inputs:** `stator` (5) in pu, `field_voltage` in pu, `mechanical` in pu

**Outputs:** `rotor` (6) in pu, `speed` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `d_reactance` | 1.8 | pu | Synchronous reactance of the d axis, xd |
| `q_reactance` | 1.7 | pu | Synchronous reactance of the q axis, xq |
| `d_transient_reactance` | 0.3 | pu | Transient reactance of the d axis, x'd |
| `q_transient_reactance` | 0.5 | pu | Transient reactance of the q axis, x'q |
| `subtransient_reactance` | 0.25 | pu | Subtransient reactance of both axes, x'' |
| `leakage_reactance` | 0.2 | pu | Leakage reactance of the stator, xl |
| `d_transient_time` | 8.0 | s | Transient time of the d axis with an open stator, T'd0 |
| `q_transient_time` | 0.8 | s | Transient time of the q axis with an open stator, T'q0 |
| `d_subtransient_time` | 0.03 | s | Subtransient time of the d axis, T''d0 |
| `q_subtransient_time` | 0.05 | s | Subtransient time of the q axis, T''q0 |
| `saturation` | scaled quadratic |  | Curve through the two factors: S = B (ψ - A)², ψ S = B (ψ - A)², or S = B ψ^A. One of: quadratic, scaled quadratic, power. |
| `factor_10` | 0.1 |  | Saturation factor at the flux 1.0 |
| `factor_12` | 0.4 |  | Saturation factor at the flux 1.2 |
| `stator_resistance` | 0.0 | pu | Resistance of the stator |
| `inertia` | 4.0 | s | Inertia constant H: energy at rated speed for each unit of the rating |
| `damping` | 0.0 | pu | Torque that brakes for a change of speed, D |
| `frequency` | 50.0 | Hz | Rated frequency |
| `mechanical_input` | power |  | What the turbine gives. Power is divided by the speed. One of: power, torque. |
| `voltage_with_speed` | false |  | The inner voltage grows with the speed. Descriptions differ in this; without it, the speed counts as rated in the stator |
| `start_voltage` | 1.0 | pu | Voltage at the terminals at the start |
| `start_angle` | 0.0 | deg | Angle of this voltage at the start |
| `start_active_power` | 0.8 | pu | Active power at the start |
| `start_reactive_power` | 0.3 | pu | Reactive power at the start |

*Source:* Documentation of the open program PowerSimulationsDynamics.jl; documentation of the open program GridKit

#### Machine with salient poles

`SalientPoleMachine`. A synchronous machine for water turbines: field and damper in the d axis, a damper in the q axis, and saturation of the d axis. A machine of type GENSAL, or GENSAE with the power law, after the descriptions in its sources.

**Inputs:** `stator` (5) in pu, `field_voltage` in pu, `mechanical` in pu

**Outputs:** `rotor` (6) in pu, `speed` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `d_reactance` | 1.1 | pu | Synchronous reactance of the d axis, xd |
| `q_reactance` | 0.7 | pu | Synchronous reactance of the q axis, xq |
| `d_transient_reactance` | 0.3 | pu | Transient reactance of the d axis, x'd |
| `subtransient_reactance` | 0.2 | pu | Subtransient reactance of the d axis, x''d |
| `q_subtransient_reactance` | 0.2 | pu | Subtransient reactance of the q axis, x''q |
| `leakage_reactance` | 0.12 | pu | Leakage reactance of the stator, xl |
| `d_transient_time` | 6.0 | s | Transient time of the d axis with an open stator, T'd0 |
| `d_subtransient_time` | 0.04 | s | Subtransient time of the d axis, T''d0 |
| `q_subtransient_time` | 0.06 | s | Subtransient time of the q axis, T''q0 |
| `saturation` | scaled quadratic |  | Curve through the two factors: S = B (ψ - A)², ψ S = B (ψ - A)², or S = B ψ^A. One of: quadratic, scaled quadratic, power. |
| `factor_10` | 0.1 |  | Saturation factor at the flux 1.0 |
| `factor_12` | 0.4 |  | Saturation factor at the flux 1.2 |
| `stator_resistance` | 0.0 | pu | Resistance of the stator |
| `inertia` | 4.0 | s | Inertia constant H: energy at rated speed for each unit of the rating |
| `damping` | 0.0 | pu | Torque that brakes for a change of speed, D |
| `frequency` | 50.0 | Hz | Rated frequency |
| `mechanical_input` | power |  | What the turbine gives. Power is divided by the speed. One of: power, torque. |
| `voltage_with_speed` | false |  | The inner voltage grows with the speed. Descriptions differ in this; without it, the speed counts as rated in the stator |
| `start_voltage` | 1.0 | pu | Voltage at the terminals at the start |
| `start_angle` | 0.0 | deg | Angle of this voltage at the start |
| `start_active_power` | 0.8 | pu | Active power at the start |
| `start_reactive_power` | 0.3 | pu | Reactive power at the start |

*Source:* Documentation of the open program PowerSimulationsDynamics.jl; documentation of the open program GridKit, where both subtransient reactances are equal

#### Machine with saturated reactances

`SaturableMachine`. A synchronous machine with a round rotor or salient poles, in which the iron makes all reactances smaller but the leakage. A machine of type GENQEC, GENTPJ or GENTPF, after the descriptions in its sources. In the network it needs a row in the table of the saturated machines. In its stator, the speed counts as rated.

**Inputs:** `stator` (5) in pu, `field_voltage` in pu, `mechanical` in pu

**Outputs:** `rotor` (6) in pu, `speed` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `form` | GENQEC |  | Whose description is followed. Without current in the saturation, GENTPJ is GENTPF. One of: GENQEC, GENTPJ. |
| `d_reactance` | 1.8 | pu | Synchronous reactance of the d axis, xd |
| `q_reactance` | 1.7 | pu | Synchronous reactance of the q axis, xq |
| `d_transient_reactance` | 0.3 | pu | Transient reactance of the d axis, x'd |
| `q_transient_reactance` | 0.5 | pu | Transient reactance of the q axis, x'q. For salient poles it is equal to xq, and T'q0 is long |
| `d_subtransient_reactance` | 0.25 | pu | Subtransient reactance of the d axis, x''d |
| `q_subtransient_reactance` | 0.25 | pu | Subtransient reactance of the q axis, x''q |
| `leakage_reactance` | 0.2 | pu | Leakage reactance of the stator, xl. It does not saturate |
| `d_transient_time` | 8.0 | s | Transient time of the d axis with an open stator, T'd0 |
| `q_transient_time` | 0.8 | s | Transient time of the q axis with an open stator, T'q0 |
| `d_subtransient_time` | 0.03 | s | Subtransient time of the d axis, T''d0 |
| `q_subtransient_time` | 0.05 | s | Subtransient time of the q axis, T''q0 |
| `saturation` | scaled quadratic |  | Curve through the two factors: S = B (ψ - A)², ψ S = B (ψ - A)², or S = B ψ^A. One of: quadratic, scaled quadratic, power. |
| `factor_10` | 0.1 |  | Saturation factor at the flux 1.0 |
| `factor_12` | 0.4 |  | Saturation factor at the flux 1.2 |
| `current_saturation` | 0.0 | pu | How much the stator current adds to the flux that saturates the iron, K_is. Only for GENTPJ |
| `field_compensation` | 0.0 | pu | How much more field current is needed for each unit of the current in the d axis, K_w. Only for GENQEC. Its effect is limited to 0.4 |
| `stator_resistance` | 0.0 | pu | Resistance of the stator |
| `inertia` | 4.0 | s | Inertia constant H: energy at rated speed for each unit of the rating |
| `damping` | 0.0 | pu | Torque that brakes for a change of speed, D |
| `frequency` | 50.0 | Hz | Rated frequency |
| `mechanical_input` | power |  | What the turbine gives. Power is divided by the speed. One of: power, torque. |
| `start_voltage` | 1.0 | pu | Voltage at the terminals at the start |
| `start_angle` | 0.0 | deg | Angle of this voltage at the start |
| `start_active_power` | 0.8 | pu | Active power at the start |
| `start_reactive_power` | 0.3 | pu | Reactive power at the start |

*Source:* For GENQEC Q. Wang, GENQEC Generator Dynamic Model Specification, revision 3, BC Hydro, published by WECC, 2020. For GENTPJ M. S. Islam, G. Laera, M. de Castro Fernandes, L. Vanfretti, C. Mishra, K. D. Jones, Modeling Specialized Electric Power Generators, Excitation Systems and Prime Movers used by North American Utilities, 2023, appendix; compared with WECC, Key issues with the Kis term in generator models GENTPJ and GENQEJ, 2026

#### Several machines with round rotor

`RoundRotorMachines`. Equal machines with round rotor in one block, with lists instead of single signals. Each has its own operating point and its own place in the network. What one of them does is described at the block "Machine with round rotor".

**Inputs:** `stator_1` (5) in pu, `stator_2` (5) in pu, `stator_3` (5) in pu, `field_voltage` (3) in pu, `mechanical` (3) in pu

**Outputs:** `rotor_1` (6) in pu, `rotor_2` (6) in pu, `rotor_3` (6) in pu, `speed` (3) in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `count` | 3 |  | Number of machines |
| `d_reactance` | 1.8 | pu | Synchronous reactance of the d axis, xd |
| `q_reactance` | 1.7 | pu | Synchronous reactance of the q axis, xq |
| `d_transient_reactance` | 0.3 | pu | Transient reactance of the d axis, x'd |
| `q_transient_reactance` | 0.5 | pu | Transient reactance of the q axis, x'q |
| `subtransient_reactance` | 0.25 | pu | Subtransient reactance of both axes, x'' |
| `leakage_reactance` | 0.2 | pu | Leakage reactance of the stator, xl |
| `d_transient_time` | 8.0 | s | Transient time of the d axis with an open stator, T'd0 |
| `q_transient_time` | 0.8 | s | Transient time of the q axis with an open stator, T'q0 |
| `d_subtransient_time` | 0.03 | s | Subtransient time of the d axis, T''d0 |
| `q_subtransient_time` | 0.05 | s | Subtransient time of the q axis, T''q0 |
| `saturation` | scaled quadratic |  | Curve through the two factors: S = B (ψ - A)², ψ S = B (ψ - A)², or S = B ψ^A. One of: quadratic, scaled quadratic, power. |
| `factor_10` | 0.1 |  | Saturation factor at the flux 1.0 |
| `factor_12` | 0.4 |  | Saturation factor at the flux 1.2 |
| `stator_resistance` | 0.0 | pu | Resistance of the stator |
| `inertia` | 4.0 | s | Inertia constant H: energy at rated speed for each unit of the rating |
| `damping` | 0.0 | pu | Torque that brakes for a change of speed, D |
| `frequency` | 50.0 | Hz | Rated frequency |
| `mechanical_input` | power |  | What the turbine gives. Power is divided by the speed. One of: power, torque. |
| `voltage_with_speed` | false |  | The inner voltage grows with the speed. Descriptions differ in this; without it, the speed counts as rated in the stator |
| `start_voltage` | 1.0 | pu | Voltage at the terminals at the start. One number for all machines, or one for each |
| `start_angle` | 0.0 | deg | Angle of this voltage at the start. One number for all machines, or one for each |
| `start_active_power` | 0.8 | pu | Active power at the start. One number for all machines, or one for each |
| `start_reactive_power` | 0.3 | pu | Reactive power at the start. One number for all machines, or one for each |

*Source:* Documentation of the open program PowerSimulationsDynamics.jl; documentation of the open program GridKit

#### Meter of a grid machine

`GridMachineMeter`. Finds the values that need both the machine and the network, such as power, terminal voltage and field current. Exciters read them. It fits every machine for grid studies.

**Inputs:** `rotor` (6) in pu, `stator` (5) in pu

**Outputs:** `field_current` in pu, `terminal_voltage` in pu, `current` in pu, `active_power` in pu, `reactive_power` in pu, `active_current` in pu, `reactive_current` in pu, `load_angle` in rad

*Source:* Documentation of the open program PowerSimulationsDynamics.jl; documentation of the open program GridKit

#### Scale of a field winding

`FieldWindingScale`. Joins the field of a machine in per unit to a circuit, such as a rectifier. In the circuit the winding is a current source: it takes the current from here and gives back the voltage at its terminals. Resistance and inductance of the winding are already in the machine.

**Inputs:** `voltage` in V, `field_current` in pu

**Outputs:** `field_voltage` in pu, `current` in A

| Setting | Default | Unit | |
|---|---|---|---|
| `base_voltage` | 100.0 | V | Voltage of the field winding at which the machine has its rated voltage without load and saturation |
| `base_current` | 500.0 | A | Current of the field winding at that point |

*Source:* Per unit values of the field winding, as in the documentation of the open program PowerSimulationsDynamics.jl

### Networks

#### Network in phasors

`GridNetwork`. Lines, transformers with taps, shunts and loads, and all machines with their stators. It finds the voltages of all buses at each instant. Faults of one, two or three phases and outages begin and end at given times. The frequency counts as rated in all reactances.

**Inputs:** `machine_1` (6) in pu

**Outputs:** `stator_1` (5) in pu, `voltage` (2) in pu, `real_voltage` (2) in pu, `imaginary_voltage` (2) in pu, `negative_voltage` (2) in pu, `zero_voltage` (2) in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `buses` | 2 |  | Number of buses |
| `lines` | table |  | Lines and transformers, all in per unit on the base of the network. Columns: from bus, to bus, resistance, reactance, charging, ratio on the side of the first bus, phase shift in degrees |
| `machines` | table |  | Machines, with what they show the network on their own rating. Columns: bus, rating as a multiple of the base, resistance, reactance of the d axis, reactance of the q axis |
| `stiff` | table |  | Buses with a voltage that nothing changes. Columns: bus, voltage, angle in degrees |
| `shunts` | table |  | Coils, capacitors and resistances to ground. Columns: bus, conductance, susceptance |
| `loads` | table |  | Loads. What has no constant current or power is an impedance. Columns: bus, active power, reactive power, voltage at which it takes them, share with constant current, share with constant power |
| `lowest_voltage` | 0.7 | pu | Below this voltage, loads with constant current or power act as impedances. A load that asks for more than the lines can carry pulls the voltage down to there |
| `bus_faults` | table |  | Short circuits at a bus. Without resistance and reactance it is direct. Columns: bus, begin, end, resistance, reactance |
| `bus_fault_kinds` | none |  | Kind of each of these faults: three phases, one phase to ground, two phases, two phases to ground. An empty list means three phases. The resistance and the reactance lie between phase and ground, between the two phases, or from both together to ground |
| `line_faults` | table |  | Short circuits along a line. Columns: line, place as a part of its length, begin, end, resistance, reactance |
| `line_fault_kinds` | none |  | Kind of each of these faults, as for a bus |
| `open_lines` | table |  | Lines that are open for a time. Columns: number, begin, end |
| `lost_loads` | table |  | Loads that are off for a time. Columns: number, begin, end |
| `lost_machines` | table |  | Machines that are off for a time. Columns: number, begin, end |
| `connections` | none |  | How the zero sequence passes each line or transformer, for faults to ground: line, YNyn for a transformer with both stars grounded, YNd or dYN for a grounded star on the first or the second side and a delta on the other, none for all others. An empty list means lines |
| `zero_lines` | table |  | Values of the zero sequence for each line or transformer, for faults to ground. They contain three times the impedance of a neutral. Columns: resistance, reactance, charging |
| `sequence_machines` | table |  | Impedances of each machine on its own rating, for faults of one or two phases. Without a reactance of the zero sequence its neutral is not grounded. Columns: resistance and, reactance of the negative sequence, resistance and, reactance of the zero sequence |
| `grounded_loads` | false |  | Loads and shunts are stars with a grounded neutral. Otherwise they carry no zero sequence |
| `saturated_machines` | table |  | Machines whose reactances saturate, on their own rating. Columns: number, leakage reactance, saturation at the flux 1.0, at 1.2, how much the current adds to the flux, part of the saturation in the q axis |
| `saturation_curves` | none |  | Curve of each of these machines: quadratic, scaled quadratic, power. An empty list means scaled quadratic |
| `line_currents` | false |  | Outputs for the current into both ends of each line and transformer |

*Source:* Documentation of the open program PowerSimulationsDynamics.jl, network model; for faults of one and two phases J. L. Kirtley Jr., Introduction to Power Systems, class notes chapter 4, MIT OpenCourseWare 6.061, 2011

### Lines

#### Line with travelling waves

`TravellingWaveLine`. A long line or cable for up to twelve conductors that act on each other, with the same values at all frequencies. For three phases the terminals are a1, b1, c1 and a2, b2, c2, for more it goes on with d. The waves themselves are the states, so there is no delay and no fixed step. Seen from outside the line is its characteristic impedance with a voltage behind it, so it can be joined to a source, a switch or another line directly.

**Terminals:** a1, b1, c1, a2, b2, c2, n

**Measured:** `voltage1` (Voltages of the first end against n), `voltage2` (Voltages of the second end against n), `current1` (Currents into the first end), `current2` (Currents into the second end)

| Setting | Default | Unit | |
|---|---|---|---|
| `length` | 100000.0 | m | Length |
| `sections` | 4 |  | Number of equal sections. A section may be as long as half a wave of the highest frequency that matters: with four of them, 100 km are good up to 6 kHz. Far shorter waves die away. A front that rises in the time of one section overshoots by 1 %, a sudden step by 6 % |
| `resistance` | table | Ω/m | Resistance per metre, one row and one column for each conductor. What stands beside the diagonal is the resistance of the common return |
| `inductance` | table | H/m | Inductance per metre in the same form |
| `capacitance` | table | F/m | Charge per metre and volt in the same form. The numbers beside the diagonal are zero or negative |

*Source:* Equations of a line with distributed values. Discontinuous Galerkin method with upwind flux: N. Chalmers and L. Krivodonova, Spatial and modal superconvergence of the discontinuous Galerkin method for linear equations, arXiv:1501.02851

#### Overhead line that depends on the frequency

`OverheadLine`. A long overhead line from the places of its wires, with the skin effect and the return through the ground. Both raise the resistance and lower the inductance at high frequencies, so a steep wave is worn down as on a real line. The waves themselves are the states, so there is no delay and no fixed step. Seen from outside the line is its characteristic impedance with a voltage behind it, so it can be joined to a source, a switch or another line directly. It never gives energy that it did not get.

**Terminals:** a1, b1, c1, a2, b2, c2, n

**Measured:** `voltage1` (Voltages of the first end against n), `voltage2` (Voltages of the second end against n), `current1` (Currents into the first end), `current2` (Currents into the second end)

| Setting | Default | Unit | |
|---|---|---|---|
| `length` | 100000.0 | m | Length |
| `sections` | 4 |  | Number of equal sections. A section may be as long as half a wave of the highest frequency that matters: with four of them, 100 km are good up to 6 kHz. Far shorter waves die away. A front that rises in the time of one section overshoots by 1 %, a sudden step by 6 % |
| `conductors` | table | m | One row for each conductor. Columns: place across the line, mean height above the ground |
| `radius` | 0.015 | m | Radius of one wire of the conductors |
| `resistance` | 5.0e-5 | Ω/m | Resistance of one such wire for direct current |
| `wires` | 1 |  | Wires in the bundle of each conductor |
| `spacing` | 0.4 | m | Distance between two neighbours in a bundle |
| `ground_wires` | table | m | One row for each wire that is joined to the ground at every tower. Columns: place across the line, mean height above the ground |
| `ground_radius` | 0.006 | m | Radius of these wires |
| `ground_resistance` | 0.001 | Ω/m | Their resistance for direct current |
| `earth_conductivity` | 0.01 | S/m | Conductivity of the ground, about 0.03 when wet and 0.001 when rocky |
| `transposed` | false |  | The conductors change places so often that all are alike |
| `lowest_frequency` | 1.0 | Hz | From here on the impedance is met. For direct current it is always exact |
| `highest_frequency` | 100000.0 | Hz | Up to here the impedance is met |
| `branches` | 10 |  | Number of terms that follow the impedance over the frequency. Each adds half as many states as a line without them has. Two for each decade meet it within a few percent |

*Source:* T. F. R. D. Martins, A. C. S. Lima, S. Carneiro Jr., Effect of impedance approximate formulae on frequency dependence realization, International Conference on Power Systems Transients, 2005, equations 2, 8 and 9. Discontinuous Galerkin method with upwind flux: N. Chalmers and L. Krivodonova, Spatial and modal superconvergence of the discontinuous Galerkin method for linear equations, arXiv:1501.02851

### Sources

#### Load flow source

`LoadFlowSource`. Three sines behind an impedance. Size and angle of the inner voltage follow from the values of a load flow at the terminals, and the currents begin with them. So if the rest of the circuit also begins there, nothing has to settle. Afterwards the inner voltage stays as it is.

**Terminals:** a, b, c, n

**Measured:** `voltage` (Voltages of the terminals a, b, c against n), `current` (Current into the terminals a, b, c)

| Setting | Default | Unit | |
|---|---|---|---|
| `voltage` | 10000.0 | V | Voltage between two phases at the terminals in the load flow, as RMS value |
| `angle` | 0.0 | deg | Angle of the voltage of phase a against n in the load flow. At 0, its peak is at the time 0 |
| `active_power` | 1.0e6 | W | Active power out of the terminals in the load flow |
| `reactive_power` | 0.0 | var | Reactive power out of the terminals in the load flow |
| `frequency` | 50.0 | Hz | Frequency |
| `resistance` | 0.1 | Ω | Resistance of each phase, may be 0 |
| `inductance` | 0.01 | H | Inductance of each phase, may be 0 |

*Source:* Power of three equal phases, S = 3 V conj(I), and a voltage behind an impedance

#### Simple generator with droop

`DroopGenerator`. Three sines behind an impedance, whose frequency follows from a shaft with a governor and whose size a regulator sets. Both have droop, so several of them on one network share its load without any other connection. A machine without windings of its own: good for a micro grid or as a grid with a finite strength.

**Terminals:** a, b, c, n

**Measured:** `voltage` (Voltages of the terminals a, b, c against n), `current` (Current into the terminals a, b, c)

| Setting | Default | Unit | |
|---|---|---|---|
| `rated_power` | 1.0e6 | VA | Rated apparent power |
| `voltage` | 400.0 | V | Rated voltage between two phases, as RMS value |
| `frequency` | 50.0 | Hz | Rated frequency |
| `power_droop` | 0.05 | pu | By how much the frequency falls, as a part of the rated one, while the power rises by the rated one |
| `voltage_droop` | 0.05 | pu | By how much the voltage falls, as a part of the rated one, while the reactive power rises by the rated one |
| `inertia` | 1.0 | s | Inertia constant H: energy at rated speed for each unit of the rating |
| `damping` | 0.0 | pu | Torque that brakes for a change of speed |
| `governor_time` | 0.2 | s | Lag of governor and turbine |
| `regulator_time` | 0.1 | s | Integral time of the voltage regulator |
| `highest_power` | 1.0 | pu | Highest power of the turbine. The lowest is zero |
| `resistance` | 0.005 | pu | Resistance of the stator, may be 0 |
| `reactance` | 0.2 | pu | Reactance of the stator |
| `start_active_power` | 0.0 | W | Active power at the start |
| `start_reactive_power` | 0.0 | var | Reactive power at the start |
| `start_angle` | 0.0 | deg | Angle of the voltage of phase a at the start |

*Source:* Swing equation, a governor and a voltage regulator with droop. The mechanical equation as in the documentation of the open program PowerSimulationsDynamics.jl

#### Mechanical power

`MechanicalPower`. The torque with which a turbine, an engine or a brake turns power into motion, for the shaft of a machine. Negative power brakes a shaft that turns forward.

**Inputs:** `power` in W, `speed` in rad/s

**Outputs:** `torque` in N*m

| Setting | Default | Unit | |
|---|---|---|---|
| `lowest_speed` | 10.0 | rad/s | Below this speed the torque stays as it is there, because a machine at rest cannot take any power |

*Source:* Power is torque times speed


## Power electronics

### Valves

#### IGBT, MOSFET or GTO

`GatedValve`. A valve that its gate turns on and off. It conducts while the gate is on, so the gate of a GTO stays on as long as it should conduct. All of it is lossless until a voltage or a resistance is set.

**Terminals:** p, n

**Inputs:** `gate`

**Measured:** `voltage` (Voltage from p to n), `current` (Current into p, with that of diode and snubber)

| Setting | Default | Unit | |
|---|---|---|---|
| `valve` | MOSFET |  | What a gate that is on allows. MOSFET: current in both directions, with a diode beside it. IGBT: current forwards only, with a diode beside it. GTO: current forwards only, without a diode. One of: MOSFET, IGBT, GTO. |
| `resistance` | 0.0 | Ω | Resistance of a valve while it conducts, may be 0 |
| `forward_voltage` | 0.0 | V | Voltage from which an IGBT or a GTO conducts. A MOSFET has none |
| `diode_voltage` | 0.0 | V | Voltage from which a diode conducts |
| `diode_resistance` | 0.0 | Ω | Resistance of a diode while it conducts, may be 0 |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics: idealized valves, and chapter 27 on snubbers

### Bridges

#### Half bridge

`HalfBridge`. Two valves between the rails p and n, with the output between them. Current can flow in both directions, the voltage has one sign: a chopper for two quadrants. If both gates are on, the supply is shorted.

**Terminals:** p, n, out

**Inputs:** `gates` (2)

**Measured:** `voltage` (Voltage from out to n), `current` (Current out of the terminal out)

| Setting | Default | Unit | |
|---|---|---|---|
| `valve` | MOSFET |  | What a gate that is on allows. MOSFET: current in both directions, with a diode beside it. IGBT: current forwards only, with a diode beside it. GTO: current forwards only, without a diode. One of: MOSFET, IGBT, GTO. |
| `resistance` | 0.0 | Ω | Resistance of a valve while it conducts, may be 0 |
| `forward_voltage` | 0.0 | V | Voltage from which an IGBT or a GTO conducts. A MOSFET has none |
| `diode_voltage` | 0.0 | V | Voltage from which a diode conducts |
| `diode_resistance` | 0.0 | Ω | Resistance of a diode while it conducts, may be 0 |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 7 and the one on inverters

#### Full bridge

`FullBridge`. Four valves between the rails p and n, with the load between a and b. Voltage and current can have both signs: a chopper for four quadrants, or an inverter for one phase.

**Terminals:** p, n, a, b

**Inputs:** `gates` (4)

**Measured:** `voltage` (Voltage from a to b), `current` (Current out of the terminal a and back into b)

| Setting | Default | Unit | |
|---|---|---|---|
| `valve` | MOSFET |  | What a gate that is on allows. MOSFET: current in both directions, with a diode beside it. IGBT: current forwards only, with a diode beside it. GTO: current forwards only, without a diode. One of: MOSFET, IGBT, GTO. |
| `resistance` | 0.0 | Ω | Resistance of a valve while it conducts, may be 0 |
| `forward_voltage` | 0.0 | V | Voltage from which an IGBT or a GTO conducts. A MOSFET has none |
| `diode_voltage` | 0.0 | V | Voltage from which a diode conducts |
| `diode_resistance` | 0.0 | Ω | Resistance of a diode while it conducts, may be 0 |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 7 and the one on inverters

#### Asymmetric half bridge

`AsymmetricBridge`. One valve leads from p to a, the other from b to n, and two diodes return the current to the supply. Current flows only from a through the load to b, the voltage can have both signs: a chopper for two quadrants.

**Terminals:** p, n, a, b

**Inputs:** `gates` (2)

**Measured:** `voltage` (Voltage from a to b), `current` (Current out of the terminal a and back into b)

| Setting | Default | Unit | |
|---|---|---|---|
| `valve` | MOSFET |  | What a gate that is on allows. MOSFET: current in both directions, with a diode beside it. IGBT: current forwards only, with a diode beside it. GTO: current forwards only, without a diode. One of: MOSFET, IGBT, GTO. |
| `resistance` | 0.0 | Ω | Resistance of a valve while it conducts, may be 0 |
| `forward_voltage` | 0.0 | V | Voltage from which an IGBT or a GTO conducts. A MOSFET has none |
| `diode_voltage` | 0.0 | V | Voltage from which a diode conducts |
| `diode_resistance` | 0.0 | Ω | Resistance of a diode while it conducts, may be 0 |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* R. W. Erickson, D. Maksimović, Fundamentals of Power Electronics: converters with two transistors

#### Chopper for one quadrant

`OneQuadrantChopper`. One valve and one diode between the rails p and n, with the output between them. For one quadrant only, choose a GTO: the diode beside another valve lets a load with a higher voltage than the supply feed back.

**Terminals:** p, n, out

**Inputs:** `gate`

**Measured:** `voltage` (Voltage from out to n), `current` (Current out of the terminal out)

| Setting | Default | Unit | |
|---|---|---|---|
| `quadrant` | first |  | First: the valve leads from p to the output and drives a current into the load. Second: it leads from the output to n, and the load returns energy to p. One of: first, second. |
| `valve` | MOSFET |  | What a gate that is on allows. MOSFET: current in both directions, with a diode beside it. IGBT: current forwards only, with a diode beside it. GTO: current forwards only, without a diode. One of: MOSFET, IGBT, GTO. |
| `resistance` | 0.0 | Ω | Resistance of a valve while it conducts, may be 0 |
| `forward_voltage` | 0.0 | V | Voltage from which an IGBT or a GTO conducts. A MOSFET has none |
| `diode_voltage` | 0.0 | V | Voltage from which a diode conducts |
| `diode_resistance` | 0.0 | Ω | Resistance of a diode while it conducts, may be 0 |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 7

### Converters

#### DC converter

`DCConverter`. A buck, boost or buck-boost converter with its coil and output capacitor. Input and output share the terminal n. The supply is not part of it.

**Terminals:** in, n, out

**Inputs:** `gate`

**Measured:** `output_voltage` (Voltage from out to n), `coil_current` (Current of the coil, positive when power flows from in to out), `capacitor_voltage` (Voltage of the capacitor without its resistance)

| Setting | Default | Unit | |
|---|---|---|---|
| `kind` | buck |  | Buck: lowers the voltage. Boost: raises it. Buck-boost: both, and the output is negative. One of: buck, boost, buck-boost. |
| `second` | diode |  | What carries the current of the coil while the first valve is off. A diode: power flows from in to out. A valve: power flows in both directions. One of: diode, valve. |
| `inductance` | 0.0001 | H | Inductance of the coil |
| `coil_resistance` | 0.0 | Ω | Resistance of the coil, may be 0 |
| `capacitance` | 0.0001 | F | Capacitance at the output |
| `capacitor_resistance` | 0.0 | Ω | Resistance in series with the capacitor, may be 0 |
| `start_current` | 0.0 | A | Current of the coil at the start, positive when power flows from in to out |
| `start_voltage` | 0.0 | V | Voltage of the capacitor at the start, negative for a buck-boost converter |
| `valve` | MOSFET |  | What a gate that is on allows. MOSFET: current in both directions, with a diode beside it. IGBT: current forwards only, with a diode beside it. GTO: current forwards only, without a diode. One of: MOSFET, IGBT, GTO. |
| `resistance` | 0.0 | Ω | Resistance of a valve while it conducts, may be 0 |
| `forward_voltage` | 0.0 | V | Voltage from which an IGBT or a GTO conducts. A MOSFET has none |
| `diode_voltage` | 0.0 | V | Voltage from which a diode conducts |
| `diode_resistance` | 0.0 | Ω | Resistance of a diode while it conducts, may be 0 |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* R. W. Erickson, D. Maksimović, Fundamentals of Power Electronics: steady state, and chapter 5 for interrupted current; N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 7

#### DC converter, mean values

`AverageDCConverter`. A buck, boost or buck-boost converter as it behaves on average over the pulses, for long runs and for the design of controllers. It takes the duty cycle, not gates, and shows no ripple. Gaps in the current of the coil are included.

**Terminals:** in, n, out

**Measured:** `input_voltage` (Voltage from in to n), `output_voltage` (Voltage from out to n), `coil_current` (Current of the coil, positive when power flows from in to out)

| Setting | Default | Unit | |
|---|---|---|---|
| `kind` | buck |  | Buck: lowers the voltage. Boost: raises it. Buck-boost: both, and the output is negative. One of: buck, boost, buck-boost. |
| `second` | diode |  | What carries the current of the coil while the first valve is off. A diode: power flows from in to out, and the current may have gaps. A valve: power flows in both directions. One of: diode, valve. |
| `inductance` | 0.0001 | H | Inductance of the coil |
| `coil_resistance` | 0.0 | Ω | Resistance of the coil, may be 0 |
| `capacitance` | 0.0001 | F | Capacitance at the output |
| `supply_capacitance` | 0.0001 | F | Capacitor across the supply, 0 for none. With a resistance or a coil in the supply it has to be there, with an ideal source it has to be 0 or the source "steady" |
| `frequency` | 50000.0 | Hz | Pulses per second. It decides from which current on there are gaps |
| `resistance` | 0.0 | Ω | Resistance of whichever valve conducts, may be 0 |
| `forward_voltage` | 0.0 | V | Voltage over the first valve while it conducts |
| `diode_voltage` | 0.0 | V | Voltage over the diode while it conducts |
| `start_current` | 0.0 | A | Current of the coil at the start, positive when power flows from in to out |
| `start_voltage` | 0.0 | V | Voltage of the output at the start, negative for a buck-boost converter |
| `start_supply_voltage` | 0.0 | V | Voltage of the capacitor across the supply at the start |

*Source:* G. Spiazzi, Modeling approaches for switching converters, lecture at the University of Padova: switching cell, and full-order model with gaps in the current

#### Bridge, mean values

`AverageBridge`. A voltage source converter as it behaves on average over the pulses, for long runs and for the design of controllers. It takes the references of the modulator, not gates. Between p and n the legs draw as much power as they give to a, b, c. Dead time and a bridge with all gates off are not described.

**Terminals:** p, n, a, b, c

**Measured:** `supply_voltage` (Voltage from p to n), `current` (Current out of the terminals a, b, c, …)

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | Legs of the bridge. 1 is a chopper for two quadrants, 2 one for four quadrants or an inverter for one phase, 3 a converter for three phases |
| `inductance` | 0.001 | H | Coil in series with each leg, 0 for none. Then the load has to have one, because the bridge has to know its currents |
| `resistance` | 0.0 | Ω | Resistance of a leg and its coil together, may be 0 |
| `supply_capacitance` | 0.001 | F | Capacitor across the supply, 0 for none. With a resistance or a coil in the supply it has to be there, with an ideal source it has to be 0 or the source "steady" |
| `start_supply_voltage` | 0.0 | V | Voltage of the capacitor across the supply at the start |

*Source:* C. Arghir, T. Jouini, F. Dörfler, Grid-forming Control for Power Converters based on Matching of Synchronous Machines, arXiv:1706.09495, equations 3: the bridge without losses

### Switches

#### Switch with positions

`PositionSwitch`. Joins the common terminal of each pole to one of its contacts, or to none. The poles are called a, b, c and so on, and the contacts of pole a are a1, a2 and so on. There is one gate for each position, and the block "Gates of a position" makes them from a number.

**Terminals:** a, a1, a2

**Inputs:** `gates` (2)

**Measured:** `voltage_a1` (Voltage from a to a1), `voltage_a2` (Voltage from a to a2), `current_a1` (Current from a to a1), `current_a2` (Current from a to a2)

| Setting | Default | Unit | |
|---|---|---|---|
| `poles` | 1 |  | Circuits that are switched together |
| `positions` | 2 |  | Contacts of each pole |
| `resistance` | 0.0 | Ω | Resistance of a closed contact, may be 0 |

*Source:* Kirchhoff's laws: a closed contact is a resistance, an open one carries no current

#### Gates of a position

`PositionGates`. Turns on the gate whose number is nearest to the input. At 0, or beyond the last position, all gates are off.

**Inputs:** `position`

**Outputs:** `gates` (2)

| Setting | Default | Unit | |
|---|---|---|---|
| `positions` | 2 |  | How many positions there are |

*Source:* Definition: gate k is 1 while the input rounds to k

#### Circuit breaker

`Breaker`. Closed while its gate is on. When the gate goes off, it opens at the next moment at which its current is zero, as the arc in a breaker ends there. The voltage of the arc is left out, so it cannot interrupt a direct current.

**Terminals:** a, b

**Inputs:** `gate`

**Measured:** `voltage` (Voltage from a to b), `current` (Current from a to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.0 | Ω | Resistance while it is closed, may be 0 |

*Source:* A. Greenwood, Electrical Transients in Power Systems: interruption of the current at its zero

#### Fault

`Fault`. Joins two points through a resistance while its gate is on. For a fault to earth, connect b to the reference.

**Terminals:** a, b

**Inputs:** `gate`

**Measured:** `voltage` (Voltage from a to b), `current` (Current from a to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.01 | Ω | Resistance of the fault, may be 0 |
| `clears` | at zero |  | When the fault ends after its gate has gone off: when its current passes zero, as an arc does, or at once. At once needs another path for the current of any coil. One of: at zero, at once. |

*Source:* J. J. Grainger, W. D. Stevenson, Power System Analysis: a fault through an impedance

#### Switch controlled by a voltage

`VoltageControlledSwitch`. Closes when the voltage from control_p to control_n rises above the threshold, and opens when it falls below. The control takes no current. An ideal open switch cannot carry the current of a coil, so that needs another path.

**Terminals:** p, n, control_p, control_n

**Measured:** `control` (Voltage from control_p to control_n), `voltage` (Voltage from p to n), `current` (Current from p to n, without that of the open resistance)

| Setting | Default | Unit | |
|---|---|---|---|
| `threshold` | 1.0 | V | Voltage in the middle between closing and opening. It counts from control_p to control_n |
| `hysteresis` | 0.0 | V | How much higher the value for closing is than that for opening. In between the switch stays as it is |
| `begins` | open |  | How the switch is at the start, if the value lies between both. One of: open, closed. |
| `resistance` | 0.01 | Ω | Resistance of the closed switch, may be 0 |
| `open_resistance` | 0.0 | Ω | Resistance of the open switch, 0 for an ideal one that lets nothing pass |

*Source:* ngspice User's Manual, sections 3.3.15 and 3.3.16: switches with a threshold and a hysteresis

#### Switch controlled by a current

`CurrentControlledSwitch`. Closes when the current from control_p to control_n rises above the threshold, and opens when it falls below. Both control terminals are joined like by a wire. An ideal open switch cannot carry the current of a coil, so that needs another path.

**Terminals:** p, n, control_p, control_n

**Measured:** `control` (Current from control_p to control_n), `voltage` (Voltage from p to n), `current` (Current from p to n, without that of the open resistance)

| Setting | Default | Unit | |
|---|---|---|---|
| `threshold` | 0.01 | A | Current in the middle between closing and opening. It counts from control_p to control_n |
| `hysteresis` | 0.0 | A | How much higher the value for closing is than that for opening. In between the switch stays as it is |
| `begins` | open |  | How the switch is at the start, if the value lies between both. One of: open, closed. |
| `resistance` | 0.01 | Ω | Resistance of the closed switch, may be 0 |
| `open_resistance` | 0.0 | Ω | Resistance of the open switch, 0 for an ideal one that lets nothing pass |

*Source:* ngspice User's Manual, sections 3.3.15 and 3.3.16: switches with a threshold and a hysteresis

### Lines

#### Line or cable

`SectionedLine`. A line for one phase, or a cable for direct current, from a to b with the return n. Resistance and inductance are those of both conductors together. It is made of sections and good for frequencies at which a section is much shorter than a wave.

**Terminals:** a, b, n

**Measured:** `voltage_a` (Voltage from a to n), `voltage_b` (Voltage from b to n), `current_a` (Current into the line at a), `current_b` (Current out of the line at b)

| Setting | Default | Unit | |
|---|---|---|---|
| `length` | 1000.0 | m | Length |
| `sections` | 5 |  | Number of equal sections. Twice as many leave a quarter of the error, but are twice as fast to swing |
| `ends` | capacitors |  | What stands at both ends. Capacitors: a switch may open there, but a voltage source needs a resistance or a coil in between. Coils: a voltage source may be joined directly, but a switch there cannot interrupt the current. One of: capacitors, coils. |
| `resistance` | 0.0001 | Ω/m | Resistance per metre, may be 0 |
| `inductance` | 5.0e-7 | H/m | Inductance per metre |
| `capacitance` | 1.0e-10 | F/m | Capacitance per metre to the terminal n |
| `conductance` | 0.0 | S/m | Leakage per metre to the terminal n, may be 0 |

*Source:* J. J. Grainger, W. D. Stevenson, Power System Analysis: equivalent circuit of a transmission line

#### Pair of coupled lines

`CoupledLinePair`. Two equal conductors with a common return n. The first leads from a1 to b1, the second from a2 to b2. A current or voltage of one acts on the other. It is made of sections and good for frequencies at which a section is much shorter than a wave.

**Terminals:** a1, b1, a2, b2, n

**Measured:** `voltage_a1` (Voltage from a1 to n), `voltage_b1` (Voltage from b1 to n), `voltage_a2` (Voltage from a2 to n), `voltage_b2` (Voltage from b2 to n), `current_a1` (Current into the line at a1), `current_b1` (Current out of the line at b1), `current_a2` (Current into the line at a2), `current_b2` (Current out of the line at b2)

| Setting | Default | Unit | |
|---|---|---|---|
| `length` | 1000.0 | m | Length |
| `sections` | 5 |  | Number of equal sections. Twice as many leave a quarter of the error, but are twice as fast to swing |
| `ends` | capacitors |  | What stands at both ends. Capacitors: a switch may open there, but a voltage source needs a resistance or a coil in between. Coils: a voltage source may be joined directly, but a switch there cannot interrupt the current. One of: capacitors, coils. |
| `resistance` | 0.0001 | Ω/m | Resistance per metre, may be 0 |
| `inductance` | 1.0e-6 | H/m | Inductance per metre |
| `capacitance` | 1.0e-11 | F/m | Capacitance per metre to the terminal n |
| `mutual_inductance` | 4.0e-7 | H/m | Mutual inductance of the two conductors per metre |
| `mutual_capacitance` | 2.0e-12 | F/m | Capacitance between the two conductors per metre |

*Source:* C. R. Paul, Analysis of Multiconductor Transmission Lines

#### Cable with plugs

`WiredCable`. Joins the terminals a1, a2 and so on to b1, b2 and so on, each through a wire and two contacts. The wires do not act on each other, and there is no capacitance between them. The blocks for lines have both.

**Terminals:** a1, a2, b1, b2

**Measured:** `voltage` (Voltage of each wire from side a to side b), `current` (Current of each wire from side a to side b)

| Setting | Default | Unit | |
|---|---|---|---|
| `wires` | 2 |  | Number of wires |
| `length` | 1.0 | m | Length of the cable |
| `resistance` | 0.02 | Ω/m | Resistance of each wire per metre, may be 0 |
| `inductance` | 0.0 | H/m | Inductance of each wire per metre, 0 for none. With it, a switch cannot interrupt the current of a wire without another path |
| `contact_resistance` | 0.005 | Ω | Resistance of one contact. Each wire has two, one in the plug at each end |

*Source:* Ohm's law and v = L·di/dt

### Transformers

#### Transformer

`SinglePhaseTransformer`. Two to six windings on one core. Winding k lies between pk and nk, and all p have the same polarity. Currents count into the p terminals. The core does not saturate.

**Terminals:** p1, n1, p2, n2

**Measured:** `current1` (Current into p1), `current2` (Current into p2), `core_voltage` (Voltage that the flux induces, seen from the first winding), `magnetising_current` (Magnetising current, seen from the first winding)

| Setting | Default | Unit | |
|---|---|---|---|
| `voltages` | 200.0, 100.0 | V | Rated voltage of each winding, 2 to 6 of them. They only set the ratios |
| `resistances` | 0.1, 0.025 | Ω | Resistance of each winding, may be 0 |
| `leakages` | 0.001, 0.00025 | H | Leakage inductance of each winding, may be 0 |
| `centre_tap` | false |  | Gives the second winding a terminal c2 in its middle. Each half has half of its voltage, resistance and leakage |
| `magnetising_inductance` | 1.0 | H | Inductance of the core seen from the first winding, 0 leaves the magnetising current out |
| `core_resistance` | 0.0 | Ω | Resistance beside it that stands for the losses in the core, 0 leaves them out |

*Source:* A. E. Fitzgerald, C. Kingsley, S. D. Umans, Electric Machinery, chapter 2

#### Transformer with taps

`TapChangingTransformer`. The gates choose the tap of the second winding that is in use, and so its voltage. One gate is on at a time, and the current passes from one tap to the next without a gap if both gates change at once. Then the current of the first winding jumps, so a coil in front of it needs a core resistance as another path. For taps on the side of the supply, turn the block round.

**Terminals:** p1, n1, p2, n2

**Inputs:** `gates` (3)

**Measured:** `current1` (Current into p1), `current2` (Current into p2), `core_voltage` (Voltage that the flux induces, seen from the first winding), `magnetising_current` (Magnetising current, seen from the first winding)

| Setting | Default | Unit | |
|---|---|---|---|
| `voltage1` | 200.0 | V | Rated voltage of the first winding |
| `voltage2` | 100.0 | V | Voltage of the second winding at a tap with the value 1 |
| `taps` | 0.9, 1.0, 1.1 |  | Turns in use at each tap, as a part of the rated turns, in rising order |
| `resistance` | 0.05 | Ω | Resistance of both windings together, seen from the second one, may be 0 |
| `leakage` | 0.0005 | H | Leakage inductance of both windings together, seen from the second one, may be 0 |
| `switch_resistance` | 0.0 | Ω | Resistance of the contact at a tap. Above 0, two taps may be closed at once |
| `magnetising_inductance` | 1.0 | H | Inductance of the core seen from the first winding, 0 leaves the magnetising current out |
| `core_resistance` | 0.0 | Ω | Resistance beside it that stands for the losses in the core, 0 leaves them out |

*Source:* A. E. Fitzgerald, C. Kingsley, S. D. Umans, Electric Machinery, chapter 2

### Pulses

#### Gate driver

`GateDriver`. Passes a command on to one valve or to the two valves of a half bridge, with delays, a dead time, and without pulses that are too short. A pulse that the delays shorten to nothing does not reach the gate.

**Inputs:** `command`

**Outputs:** `gates` (2)

| Setting | Default | Unit | |
|---|---|---|---|
| `drives` | leg |  | One valve, or the upper and lower valve of a half bridge that take turns. One of: valve, leg. |
| `turn_on_delay` | 1.0e-7 | s | From the command to the gate when a valve goes on |
| `turn_off_delay` | 1.0e-7 | s | From the command to the gate when a valve goes off |
| `dead_time` | 1.0e-6 | s | Only for a leg: at least this long both gates are off when the valves take turns |
| `shortest_pulse` | 0.0 | s | Changes of the command that last for less are left out. Not longer than the delays, because the driver has to wait to see how long a pulse lasts |

*Source:* N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics, chapter 28. Short pulses are left out like in the inertial delay of IEEE Std 1076

### Sources

#### Programmed signal

`ProgrammedSignal`. Steps, ramps, pulses, or any line through points. A pulse with slopes needs four points and a period. Before the first point the first value holds, after the last point the last one. In front of a voltage or current source it makes a programmable source.

**Outputs:** `value`

| Setting | Default | Unit | |
|---|---|---|---|
| `times` | 0.0, 0.001 | s | When the points are reached, in rising order. The same time twice makes a jump |
| `values` | 0.0, 1.0 |  | The value at each point |
| `shape` | lines |  | Straight lines from point to point, or each value until the next point. One of: lines, steps. |
| `period` | 0.0 | s | Time after which everything begins again, 0 for once only |
| `delay` | 0.0 | s | Time at which it begins. The first value holds before |

*Source:* Straight line through two points

#### Fuel cell

`FuelCell`. A stack of hydrogen fuel cells at a fixed temperature and pressure, with the losses of activation, resistance and gas supply, and the charge layer that holds the voltage for a moment.

**Terminals:** p, n

**Measured:** `voltage` (Voltage from p to n), `current` (Current into p: positive while it takes power, negative while it gives power)

| Setting | Default | Unit | |
|---|---|---|---|
| `cells` | 50 |  | Cells in a row |
| `ideal_voltage` | 1.2 | V | Voltage of a cell without any losses. For hydrogen and oxygen at 25 °C and standard pressure it is 1.229 V |
| `activation_voltage` | 0.05 | V | Slope of the overvoltage over the logarithm of a large current |
| `exchange_current` | 0.05 | A | Current from which on the overvoltage grows with the logarithm |
| `resistance` | 0.002 | Ω | Resistance of a cell, may be 0 |
| `layer_capacitance` | 2.0 | F | Capacitance of the charge layer of a cell |
| `one_way` | true |  | An ideal diode in series keeps the current from flowing back |
| `limiting_current` | 100.0 | A | Largest lasting current, because no more gas reaches the electrodes |
| `concentration_voltage` | 0.03 | V | How the voltage falls near this current: by this times −ln(1 − i / limit) |

*Source:* U.S. Department of Energy, Fuel Cell Handbook, seventh edition (2004), equations 2-20 and 2-29. V. Liso and others, Energies 11 (2018) 3273, equation 31: activation also for small currents

#### Solar cells

`SolarArray`. The current of a module or a field of equal modules in equal light, from its voltage, the light and the temperature. A capacitor lies across the terminals.

**Terminals:** p, n

**Measured:** `voltage` (Voltage from p to n), `current` (Current out of p)

| Setting | Default | Unit | |
|---|---|---|---|
| `photocurrent` | 8.0 | A | Current that the light makes at the reference |
| `saturation_current` | 1.0e-9 | A | Saturation current of the diode at the reference |
| `ideality` | 1.1 |  | Ideality of the diode, about 1 to 2 |
| `cells_in_series` | 60 |  | Cells in a row in a module |
| `series_resistance` | 0.3 | Ω | Resistor in series, for a module |
| `shunt_resistance` | 300.0 | Ω | Resistor across the diode at the reference, for a module. It grows as the light fades |
| `current_coefficient` | 0.004 | A/K | How the photocurrent grows with the temperature |
| `band_gap` | 1.121 | eV | Band gap at the reference, 1.121 for silicon |
| `band_gap_coefficient` | -0.0002677 | 1/K | How it changes with the temperature, as a part of itself |
| `reference_light` | 1000.0 | W/m² | Light at which the values above hold |
| `reference_temperature` | 298.15 | K | Temperature of the cells at which they hold |
| `modules_in_series` | 1 |  | Modules in a row |
| `strings` | 1 |  | Equal rows side by side |
| `capacitance` | 1.0e-5 | F | Capacitor across the terminals. The current of the cells depends at once on their voltage, so the voltage has to come from somewhere |
| `start_voltage` | 0.0 | V | Voltage of this capacitor at the start |

*Source:* pvlib python, user guide on single diode models and calcparams_desoto (BSD licence), which name W. De Soto and others, Solar Energy 80 (2006) 78, and A. Jain, A. Kapoor (2004)

#### Supply rail

`SupplyRail`. Holds its terminal at a constant voltage from the reference, whatever the current. It may be joined directly to a capacitor that begins at the same voltage.

**Terminals:** v

**Measured:** `voltage` (Voltage of the rail), `current` (Current into the rail: negative while it gives power)

| Setting | Default | Unit | |
|---|---|---|---|
| `voltage` | 5.0 | V | Voltage of the rail from the reference, below 0 for a negative one |

*Source:* v = constant

### Storage

#### Battery

`Battery`. A battery whose open voltage follows a formula: it falls fast at first, then slowly, and fast again near the end. Temperature, ageing and self-discharge are left out.

**Terminals:** p, n

**Measured:** `voltage` (Voltage from p to n), `current` (Current into p: positive while it takes power, negative while it gives power)

| Setting | Default | Unit | |
|---|---|---|---|
| `capacity` | 5.0 | A·h | Charge of a full cell |
| `full_voltage` | 3.7 | V | Open voltage of a full cell without the extra voltage |
| `fall` | 0.02 | V | How the open voltage falls: by this times (1 − s) / s at the charge level s |
| `extra_voltage` | 0.4 | V | Extra voltage of a full cell that fades at the beginning of the discharge |
| `extra_rate` | 5.0 |  | How fast it fades: it falls to 5 % after 3 / rate of the capacity |
| `resistance` | 0.02 | Ω | Resistance of a cell, may be 0 |
| `pair_resistances` | 0.01 | Ω | Resistor of each resistor-capacitor pair of a cell, 0 to 3 of them |
| `pair_capacitances` | 2000.0 | F | Capacitor of each pair |
| `empty_level` | 0.05 |  | Charge level at which the battery counts as empty. Full is 1 |
| `at_limit` | stop |  | What happens when the battery is empty or more than full. Stop: the run ends with a message. Go on: the output "limit" says so, the charge is counted on, and the open voltage keeps its last value. One of: stop, go on. |
| `start_level` | 1.0 |  | Charge level at the start |
| `cells_in_series` | 1 |  | Cells in a row, their voltages add up |
| `strings` | 1 |  | Equal rows side by side, their currents add up |

*Source:* O. Tremblay, L.-A. Dessaint, Experimental Validation of a Battery Dynamic Model for EV Applications, World Electric Vehicle Journal 3 (2009): open voltage of equation 1. N. Tian and others, arXiv:2003.06504: resistor-capacitor pairs, equations 1 and 2

#### Battery from tables

`TableBattery`. A battery whose open voltage, resistance and resistor-capacitor pairs are given at some charge levels, with straight lines in between. Temperature, ageing and self-discharge are left out. In a circuit it is a voltage source in series with a resistor, both given by its outputs.

**Inputs:** `current` in A

**Outputs:** `voltage` in V, `resistance` in Ω, `level`, `limit`

| Setting | Default | Unit | |
|---|---|---|---|
| `capacity` | 5.0 | A·h | Charge of a full cell |
| `levels` | 0.0, 0.1, 0.5, 0.9, 1.0 |  | Charge levels of the tables, in rising order |
| `voltages` | 3.0, 3.4, 3.7, 4.0, 4.2 | V | Open voltage of a cell at each level |
| `resistances` | 0.04, 0.03, 0.02, 0.02, 0.02 | Ω | Resistance of a cell at each level, handed on to the output "resistance" |
| `pair_resistances` | table | Ω | Resistor of each resistor-capacitor pair: a row for each level, a column for each pair, 0 to 3 of them |
| `pair_capacitances` | table | F | Capacitor of each pair, in the same way |
| `empty_level` | 0.05 |  | Charge level at which the battery counts as empty. Full is 1 |
| `at_limit` | stop |  | What happens when the battery is empty or more than full. Stop: the run ends with a message. Go on: the output "limit" says so, the charge is counted on, and the open voltage keeps its last value. One of: stop, go on. |
| `start_level` | 1.0 |  | Charge level at the start |
| `cells_in_series` | 1 |  | Cells in a row, their voltages add up |
| `strings` | 1 |  | Equal rows side by side, their currents add up |

*Source:* N. Tian and others, One-Shot Parameter Identification of the Thevenin's Model for Batteries, arXiv:2003.06504, equations 1 and 2

#### Supercapacitor

`Supercapacitor`. A double-layer capacitor whose charge moves on into slow branches, so its voltage changes after the current has ended.

**Terminals:** p, n

**Measured:** `voltage` (Voltage from p to n), `current` (Current into p: positive while it takes power, negative while it gives power)

| Setting | Default | Unit | |
|---|---|---|---|
| `capacitance` | 100.0 | F | Capacitance of an empty cell in the fast branch |
| `capacitance_slope` | 20.0 | F/V | How much this capacitance grows with its voltage |
| `resistance` | 0.01 | Ω | Resistor of the fast branch |
| `slow_resistances` | 1.0, 10.0 | Ω | Resistor of each slow branch, 0 to 2 of them |
| `slow_capacitances` | 10.0, 20.0 | F | Capacitor of each slow branch |
| `leakage_resistance` | 0.0 | Ω | Resistor across a cell through which it loses its charge, 0 for none |
| `start_voltage` | 0.0 | V | Voltage of all capacitors of a cell at the start |
| `highest_voltage` | 3.0 | V | Voltage that a cell should not exceed. The output "limit" tells when it does |
| `cells_in_series` | 1 |  | Cells in a row, their voltages add up |
| `strings` | 1 |  | Equal rows side by side, their currents add up |

*Source:* M. Zucca and others, Extensive Validation of the Three-Branch Model in Simulating the Static and the Dynamic Behavior of EDLC Supercapacitors, Energies 19 (2026) 1221, equations 2 to 9

#### Electrolyser

`Electrolyser`. A stack of cells that make hydrogen from water, at a fixed temperature and pressure, with the losses of activation and resistance, and the charge layer.

**Terminals:** p, n

**Measured:** `voltage` (Voltage from p to n), `current` (Current into p: positive while it takes power, negative while it gives power)

| Setting | Default | Unit | |
|---|---|---|---|
| `cells` | 20 |  | Cells in a row |
| `ideal_voltage` | 1.2 | V | Voltage of a cell without any losses. For hydrogen and oxygen at 25 °C and standard pressure it is 1.229 V |
| `activation_voltage` | 0.06 | V | Slope of the overvoltage over the logarithm of a large current |
| `exchange_current` | 0.01 | A | Current from which on the overvoltage grows with the logarithm |
| `resistance` | 0.002 | Ω | Resistance of a cell, may be 0 |
| `layer_capacitance` | 5.0 | F | Capacitance of the charge layer of a cell |
| `one_way` | true |  | An ideal diode in series keeps the current from flowing back |

*Source:* V. Liso and others, Modelling and Experimental Analysis of a Polymer Electrolyte Membrane Water Electrolysis Cell at Different Operating Temperatures, Energies 11 (2018) 3273, equations 27 to 36

### Protection

#### Fuse

`Fuse`. Melts when the integral of its squared current reaches a limit, and stays open for ever. The voltage of the arc is left out.

**Terminals:** a, b

**Measured:** `voltage` (Voltage from a to b), `current` (Current from a to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `melting_integral` | 100.0 | A²·s | Integral of the squared current that melts the fuse when it is fast |
| `holding_current` | 10.0 | A | Largest current that the fuse carries for ever, because it cools as fast as it is heated. 0: it never cools |
| `resistance` | 0.001 | Ω | Resistance of the fuse, may be 0 |
| `opens` | at once |  | How a contact ends its current. At once needs another path for the current of any coil. At zero waits until the current passes zero, as an arc does with alternating current, and never ends a direct current. One of: at once, at zero. |

*Source:* DigiKey, Fuse I²t rating, melting point, and interrupt rating: melting integral. Cooling: heat balance of a body with one temperature

#### Relay

`RelaySwitch`. A coil between p and n that moves contacts. Pole a joins its terminal a to a1 while the relay is pulled and to a2 while it rests, pole b does the same with b1 and b2, and so on. The contacts change after the times of the relay, without bouncing. If the coil lets go before the contact has moved, nothing happens. The relay is at rest at the start.

**Terminals:** p, n, a, a1, a2

**Measured:** `voltage` (Voltage of the coil from p to n), `current` (Current of the coil from p to n), `current_a1` (Current from a to a1), `current_a2` (Current from a to a2)

| Setting | Default | Unit | |
|---|---|---|---|
| `pick_up_current` | 0.05 | A | Current of the coil, in either direction, that pulls the contact |
| `drop_out_current` | 0.01 | A | Current at which the coil lets go |
| `operate_time` | 0.01 | s | From the pull until the first contact is closed |
| `release_time` | 0.005 | s | From letting go until the second contact is closed |
| `travel_time` | 0.001 | s | Part of these times in which both contacts are open |
| `coil_resistance` | 200.0 | Ω | Resistance of the coil, may be 0 |
| `coil_inductance` | 0.5 | H | Inductance of the coil, the same in all positions |
| `poles` | 1 |  | Circuits that are switched together |
| `contacts` | both |  | Which contacts each pole has: one that closes when the relay is pulled, one that opens then, or both. One of: both, closing, opening. |
| `contact_resistance` | 0.0 | Ω | Resistance of a closed contact, may be 0 |
| `opens` | at once |  | How a contact ends its current. At once needs another path for the current of any coil. At zero waits until the current passes zero, as an arc does with alternating current, and never ends a direct current. One of: at once, at zero. |

*Source:* Matsushita Electric Works, Relay Technical Information, Definition of Relay Terminology: pick-up, drop-out, operate and release time

#### Current limiter

`CurrentLimiter`. Behaves like a small resistor until its current reaches a limit. Then the current stays at the limit, whatever the voltage is, and the limiter turns the rest of the power into heat. A coil in series that carries more at the start is refused.

**Terminals:** p, n

**Measured:** `voltage` (Voltage from p to n), `current` (Current from p to n), `limiter_voltage` (Voltage over the part for each direction, 0 while it does not limit)

| Setting | Default | Unit | |
|---|---|---|---|
| `limit_forward` | 1.0 | A | Largest current from p to n |
| `limit_backward` | 1.0 | A | Largest current from n to p |
| `resistance` | 0.01 | Ω | Resistance below the limits, may be 0 |

*Source:* Definition: a resistance, and a constant current beyond it. Built from two current sources, each with an ideal diode beside it

### Loads

#### Load with constant power or current

`ControlledLoad`. The current of a load that takes the power or the current that the input asks for. Below its lowest voltage it becomes the resistor that takes the same there.

**Terminals:** p, n

**Measured:** `voltage` (Voltage from p to n), `current` (Current into p)

| Setting | Default | Unit | |
|---|---|---|---|
| `kind` | constant power |  | What the input "demand" sets. One of: constant power, constant current. |
| `lowest_voltage` | 10.0 | V | Below this voltage the load acts as a resistor |
| `response_time` | 0.0 | s | Time constant with which the current follows, 0 for none |
| `capacitance` | 0.0001 | F | Capacitor across the terminals, 0 for none. Without a response time the current depends at once on the voltage, and then a capacitor has to be here or beside the load |
| `start_voltage` | 0.0 | V | Voltage of this capacitor at the start |

*Source:* EPRI, OpenDSS documentation, Load Models That Nearly Always Converge: a straight line below the lowest voltage

### Measurements

#### Power sensor

`PowerSensor`. Measures voltage, current and power without changing the circuit. The current flows from a to b, the voltage is measured from there to n.

**Terminals:** a, b, n

**Measured:** `voltage` (Voltage from a to n), `current` (Current from a to b)

*Source:* Power is voltage times current

### Connections

#### Busbar for direct current

`DCBusbar`. Joins several circuits and measures the current of each. It can have a capacitor, and a resistance at each connection.

**Terminals:** bar1, bar2, bar3, n

**Measured:** `voltage` (Voltage from the bar to n), `current` (Current from each terminal into the bar)

| Setting | Default | Unit | |
|---|---|---|---|
| `connections` | 3 |  | Number of terminals at the bar |
| `capacitance` | 0.0 | F | Capacitor between the bar and n, 0 for none |
| `resistance` | 0.0 | Ω | Resistance between each terminal and the bar, may be 0 |
| `start_voltage` | 0.0 | V | Voltage of the capacitor at the start |

*Source:* Kirchhoff's current law


## Three-phase networks and converters

### Sources

#### Three-phase voltage source

`ThreePhaseVoltageSource`. Three voltages against the neutral n, each behind a resistance and an inductance. Any waveform can be given, also an unbalanced one. For a grid with other values for a fault to earth, set both to 0 and put a three-phase impedance in front.

**Terminals:** a, b, c, n

**Inputs:** `voltage` (3) in V

**Measured:** `voltage` (Voltages of the terminals a, b, c against n), `current` (Current into the terminals a, b, c)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.1 | Ω | Resistance in each phase, may be 0 |
| `inductance` | 0.001 | H | Inductance in each phase, may be 0 |

*Source:* J. J. Grainger, W. D. Stevenson, Power System Analysis: a voltage behind an impedance

#### Three-phase current source

`ThreePhaseCurrentSource`. Three currents that flow into the terminals a, b, c and out of n, whatever the voltages. The currents of a machine or a load that is a signal block fit without a change of sign. For currents that feed the network, give them a minus.

**Terminals:** a, b, c, n

**Inputs:** `current` (3) in A

**Measured:** `voltage` (Voltages of the terminals a, b, c against n), `current` (Current into the terminals a, b, c, with those of the resistors)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.0 | Ω | Resistor from each phase to n beside the source, 0 for none. It gives the current another path where a coil or a valve could block it |

*Source:* Kirchhoff's current law

### Measurements

#### Three-phase meter

`ThreePhaseMeter`. Put into the wires, it measures the currents from side 1 to side 2, the voltages against n and those between the phases. It takes no power and changes nothing. With the block "Power over a period" or "Power of the instant" it becomes a power meter; the power from side 1 to side 2 is positive.

**Terminals:** a1, b1, c1, a2, b2, c2, n

**Measured:** `current` (Current from a1 to a2, b1 to b2, c1 to c2), `line_voltage` (Voltages between the phases: a to b, b to c, c to a), `voltage` (Voltages of the phases a, b, c against n)

| Setting | Default | Unit | |
|---|---|---|---|
| `neutral` | true |  | Gives the meter a terminal n, against which it measures the voltages of the phases. Without it, only the voltages between the phases are measured |

*Source:* Definition: a current meter without voltage and voltage meters without current

### Loads and impedances

#### Three-phase RLC

`ThreePhaseRLC`. Resistor, coil and capacitor of each phase between side 1 and side 2, in series or side by side. The phases do not act on each other and may differ. A phase in which all three are 0 is left open.

**Terminals:** a1, b1, c1, a2, b2, c2

**Measured:** `voltage` (Voltage from a1 to a2, b1 to b2, c1 to c2), `current` (Current from a1 to a2, b1 to b2, c1 to c2)

| Setting | Default | Unit | |
|---|---|---|---|
| `arrangement` | in series |  | How resistor, coil and capacitor of a phase are joined. One of: in series, side by side. |
| `resistance` | 0.1 | Ω | Resistance of a phase. One number for all phases, or three. 0 leaves it out |
| `inductance` | 0.001 | H | Inductance of a phase. One number for all phases, or three. 0 leaves it out |
| `capacitance` | 0.0 | F | Capacitance of a phase. One number for all phases, or three. 0 leaves it out |

*Source:* Ohm's law, v = L·di/dt and i = C·dv/dt

#### Three-phase load

`ThreePhaseLoad`. Resistor, coil and capacitor in each branch of a star or a delta, in series or side by side. The branches may differ. A branch in which all three are 0 is left open.

**Terminals:** a, b, c

**Measured:** `current` (Current into the terminals a, b, c), `branch_voltage` (Voltages of the branches from a, b and c to the common point), `branch_current` (Currents of the branches from a, b and c to the common point)

| Setting | Default | Unit | |
|---|---|---|---|
| `connection` | star |  | Star with the common point inside, star with it at the terminal n, or delta: branches from a to b, b to c and c to a. One of: star, star with neutral, delta. |
| `arrangement` | in series |  | How resistor, coil and capacitor of a phase are joined. One of: in series, side by side. |
| `resistance` | 10.0 | Ω | Resistance of a phase. One number for all phases, or three. 0 leaves it out |
| `inductance` | 0.01 | H | Inductance of a phase. One number for all phases, or three. 0 leaves it out |
| `capacitance` | 0.0 | F | Capacitance of a phase. One number for all phases, or three. 0 leaves it out |

*Source:* Ohm's law, v = L·di/dt and i = C·dv/dt

#### Three-phase load by its power

`ThreePhaseRatedLoad`. Resistor, coil and capacitor in each branch of a star or a delta. Their values follow from the powers at rated voltage and frequency and then stay, so at another voltage the power changes with its square. A branch without any power is left open.

**Terminals:** a, b, c

**Measured:** `current` (Current into the terminals a, b, c), `branch_voltage` (Voltages of the branches from a, b and c to the common point), `branch_current` (Currents of the branches from a, b and c to the common point)

| Setting | Default | Unit | |
|---|---|---|---|
| `connection` | star |  | Star with the common point inside, star with it at the terminal n, or delta: branches from a to b, b to c and c to a. One of: star, star with neutral, delta. |
| `arrangement` | in series |  | How resistor, coil and capacitor of a phase are joined. One of: in series, side by side. |
| `voltage` | 400.0 | V | Rated voltage between two phases, RMS value |
| `frequency` | 50.0 | Hz | Rated frequency |
| `active_power` | 10000.0 | W | Active power at rated voltage and frequency. One number for all three branches together, or one for each branch |
| `inductive_power` | 5000.0 | var | Reactive power that the coils take. One number for all three branches together, or one for each branch |
| `capacitive_power` | 0.0 | var | Reactive power that the capacitors give. One number for all three branches together, or one for each branch |

*Source:* J. J. Grainger, W. D. Stevenson, Power System Analysis: complex power, Z = |V|²/(P - jQ)

#### Harmonic filter

`HarmonicFilter`. Takes harmonics out of the network and gives reactive power at the grid frequency. Capacitor, coil and resistor follow from the reactive power, the harmonic and the quality.

**Terminals:** a, b, c

**Measured:** `current` (Current into the terminals a, b, c), `branch_voltage` (Voltages of the branches from a, b and c to the common point), `branch_current` (Currents of the branches from a, b and c to the common point)

| Setting | Default | Unit | |
|---|---|---|---|
| `kind` | tuned |  | Tuned: capacitor, coil and a small resistor in series. High-pass: a resistor beside the coil, so that higher harmonics pass too. C-type: a second capacitor in series with that coil, which keeps the current of the grid frequency away from the resistor. One of: tuned, high-pass, C-type. |
| `connection` | star |  | Star with the common point inside, star with it at the terminal n, or delta: branches from a to b, b to c and c to a. One of: star, star with neutral, delta. |
| `voltage` | 400.0 | V | Rated voltage between two phases, RMS value |
| `frequency` | 50.0 | Hz | Rated frequency |
| `reactive_power` | 10000.0 | var | Reactive power that all three phases give at rated voltage and frequency |
| `order` | 5.0 |  | The harmonic at which the reactance is zero, above 1. It need not be a whole number |
| `quality` | 30.0 |  | Tuned: reactance of the coil at the tuned harmonic per resistance. Else: resistance per reactance of the main capacitor there, at least 2. Large values filter sharply, small ones damp more |

*Source:* S. H. E. Abdel Aleem, A. F. Zobaa, Optimal C-type Filter for Harmonics Mitigation and Resonance Damping in Industrial Distribution Systems (accepted text in the archive of Brunel University), equations 1 to 4 and 9. The other two kinds follow from the same two demands: the reactive power, and no reactance at the tuned harmonic

#### Three-phase load that follows signals

`ThreePhaseVariableLoad`. Takes the active and reactive power that its inputs ask for, with constant power, constant current or constant impedance. Each branch of the star or delta looks at its own voltage, so it also fits unequal phases. It reacts within about a period and is meant for the fundamental, not for harmonics. At the start it finds the voltage first and takes little. In a star without neutral, unequal powers move the common point, and the voltages of the branches can differ a lot.

**Terminals:** a, b, c

**Inputs:** `active_power` in W, `reactive_power` in var

**Measured:** `current` (Current into the terminals a, b, c), `branch_voltage` (Voltages of the branches from a, b and c to the common point), `branch_current` (Currents of the branches from a, b and c to the common point)

| Setting | Default | Unit | |
|---|---|---|---|
| `connection` | star |  | Star with the common point inside, star with it at the terminal n, or delta: branches from a to b, b to c and c to a. One of: star, star with neutral, delta. |
| `kind` | constant power |  | How the power changes with the voltage: not at all, in proportion, or with its square. The inputs give the power at rated voltage. One of: constant power, constant current, constant impedance. |
| `powers` | together |  | One number for all three branches together, which they share equally, or one for each branch. One of: together, one by one. |
| `voltage` | 400.0 | V | Rated voltage between two phases, RMS value |
| `lowest_voltage` | 200.0 | V | Below this voltage between two phases, RMS value, a branch with constant power or current becomes the impedance that takes the same there |
| `frequency` | 50.0 | Hz | Rated frequency |
| `filter_gain` | 1.4 |  | Width of the filter that finds amplitude and phase of the voltage: a smaller value suppresses harmonics better and reacts later |
| `filter_capacitance` | 1.0e-6 | F | Capacitor in each branch, beside the current. Where the grid has a coil, the current needs this path. 0 leaves it out |
| `filter_resistance` | 30.0 | Ω | Resistor in series with this capacitor. It damps the oscillation with the coil of the grid |

*Source:* J. J. Grainger, W. D. Stevenson, Power System Analysis: complex power. Filter: M. Ciobotaru, R. Teodorescu, F. Blaabjerg, A new single-phase PLL structure based on second order generalized integrator, PESC 2006. Low voltage: a straight line from the lowest voltage to zero, after EPRI, OpenDSS documentation, Load Models That Nearly Always Converge

### Lines

#### Three-phase impedance

`ThreePhaseImpedance`. Resistance and inductance of three equal phases, given for balanced currents and for a current to earth. It stands for a short line or for the inside of a grid. The mutual resistance is that of the common return, a third of the difference between zero and positive sequence. It is the same at all frequencies.

**Terminals:** a1, b1, c1, a2, b2, c2

**Measured:** `voltage` (Voltage from a1 to a2, b1 to b2, c1 to c2), `current` (Current from a1 to a2, b1 to b2, c1 to c2)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.1 | Ω | Resistance of a phase for balanced currents (positive sequence), may be 0 |
| `inductance` | 0.001 | H | Inductance of a phase for balanced currents (positive sequence) |
| `zero_resistance` | 0.3 | Ω | Resistance of a phase for a current that is the same in all phases (zero sequence). It holds the resistance of the return three times, so it is at least "resistance" |
| `zero_inductance` | 0.003 | H | Inductance of a phase for a current that is the same in all phases (zero sequence) |

*Source:* J. J. Grainger, W. D. Stevenson, Power System Analysis: series impedance of a transposed line in symmetrical components

#### Three-phase line or cable

`ThreePhaseLine`. A transposed line from side 1 to side 2, with earth or the screens at the terminal n. It is made of sections and good for frequencies at which a section is much shorter than a wave. The mutual resistance is that of the common return, a third of the difference between zero and positive sequence. It is the same at all frequencies.

**Terminals:** a1, b1, c1, a2, b2, c2, n

**Measured:** `voltage1` (Voltages of a1, b1, c1 against n), `voltage2` (Voltages of a2, b2, c2 against n), `current1` (Current into the terminals a1, b1, c1), `current2` (Current into the terminals a2, b2, c2)

| Setting | Default | Unit | |
|---|---|---|---|
| `length` | 10000.0 | m | Length |
| `sections` | 3 |  | Number of equal sections. Twice as many leave a quarter of the error, but are twice as fast to swing |
| `ends` | capacitors |  | What stands at both ends. Capacitors: a switch may open there, but a voltage source needs a resistance or a coil in between. Coils: a voltage source may be joined directly, but a switch there cannot interrupt the current. One of: capacitors, coils. |
| `resistance` | 0.0001 | Ω/m | Resistance per metre for balanced currents (positive sequence), may be 0 |
| `inductance` | 1.0e-6 | H/m | Inductance per metre for balanced currents (positive sequence) |
| `zero_resistance` | 0.0003 | Ω/m | Resistance per metre for a current that is the same in all phases (zero sequence). It holds the resistance of the return three times, so it is at least "resistance" |
| `zero_inductance` | 3.0e-6 | H/m | Inductance per metre for a current that is the same in all phases (zero sequence) |
| `capacitance` | 1.0e-11 | F/m | Capacitance per metre for balanced voltages (positive sequence) |
| `zero_capacitance` | 6.0e-12 | F/m | Capacitance per metre for a voltage that is the same in all phases (zero sequence), that is from one phase to earth |

*Source:* J. J. Grainger, W. D. Stevenson, Power System Analysis: series impedance and capacitance of a transposed line in symmetrical components, and the equivalent circuit of a line

#### Line with several conductors

`MulticonductorLine`. One to twelve conductors with a common return at n, such as phases with a neutral or two circuits on one tower. The conductors are called a, b, c, d and so on, and lead from a1 to a2, b1 to b2. They may all be different. It is made of sections and good for frequencies at which a section is much shorter than a wave.

**Terminals:** a1, b1, c1, d1, a2, b2, c2, d2, n

**Measured:** `voltage1` (Voltages of side 1 against n), `voltage2` (Voltages of side 2 against n), `current1` (Currents into the terminals of side 1), `current2` (Currents into the terminals of side 2)

| Setting | Default | Unit | |
|---|---|---|---|
| `length` | 10000.0 | m | Length |
| `sections` | 3 |  | Number of equal sections. Twice as many leave a quarter of the error, but are twice as fast to swing |
| `ends` | capacitors |  | What stands at both ends. Capacitors: a switch may open there, but a voltage source needs a resistance or a coil in between. Coils: a voltage source may be joined directly, but a switch there cannot interrupt the current. One of: capacitors, coils. |
| `resistance` | table | Ω/m | Resistance per metre. One row and one column for each conductor. On the diagonal that of a conductor and of the return together, elsewhere that of the common return |
| `inductance` | table | H/m | Inductance per metre. One row and one column for each conductor. On the diagonal that of a conductor with the return, elsewhere the mutual inductance of two |
| `capacitance` | table | F/m | Capacitance per metre. One row and one column for each conductor. On the diagonal the sum of all capacitances of a conductor, elsewhere the capacitance between two of them with a minus. All values 0 leave it out, and the line then needs no sections |

*Source:* C. R. Paul, Analysis of Multiconductor Transmission Lines: matrices per unit length

### Transformers

#### Three-phase transformer

`ThreePhaseTransformer`. Two windings for each phase, in star, delta or zigzag. The clock number of a vector group such as Dyn11 is a setting: if side 1 has the higher voltage, 11 is the number in that name. The shift comes from the way the windings are joined, so it is also right for unbalanced voltages and for harmonics. The core does not saturate.

**Terminals:** a1, b1, c1, a2, b2, c2, n2

**Measured:** `current1` (Current into the terminals a1, b1, c1), `current2` (Current into the terminals a2, b2, c2), `core_voltage` (Voltages that the flux in the limbs causes in the coils of side 1), `magnetising_current` (Magnetising currents of the limbs, in the coils of side 1)

| Setting | Default | Unit | |
|---|---|---|---|
| `connection1` | delta |  | Connection of side 1. With neutral it has a terminal n1. One of: star, star with neutral, delta, zigzag, zigzag with neutral. |
| `connection2` | star with neutral |  | Connection of side 2. With neutral it has a terminal n2. One of: star, star with neutral, delta, zigzag, zigzag with neutral. |
| `clock` | 11 |  | Clock number: side 2 lags side 1 by this number times 30°. Even for star and star, delta and delta, or delta and zigzag, odd for the others |
| `voltage1` | 20000.0 | V | Rated voltage between two phases of side 1 |
| `voltage2` | 400.0 | V | Voltage between two phases of side 2 without load. Only the ratio of both counts |
| `resistance1` | 15.0 | Ω | Resistance of one phase of side 1: in delta between two terminals, in zigzag both halves together. May be 0 |
| `leakage1` | 0.2 | H | Leakage inductance of one phase of side 1: in delta between two terminals, in zigzag both halves together. May be 0 |
| `resistance2` | 0.002 | Ω | Resistance of one phase of side 2: in delta between two terminals, in zigzag both halves together. May be 0 |
| `leakage2` | 2.5e-5 | H | Leakage inductance of one phase of side 2: in delta between two terminals, in zigzag both halves together. May be 0 |
| `magnetising_inductance` | 1000.0 | H | Inductance that one phase of side 1 shows for balanced voltages without load: in delta between two terminals, else from a terminal to the neutral |
| `zero_magnetising_inductance` | 0.0 | H | The same for a flux that is equal in all three limbs. In a core with three limbs it returns through the air, and the value is much smaller. 0 stands for the same value, as with three separate cores |
| `core_resistance` | 1.0e6 | Ω | Resistance beside the magnetising inductance for the losses in the core, 0 leaves them out |

*Source:* A. E. Fitzgerald, C. Kingsley, S. D. Umans, Electric Machinery: transformers; article "Vector group" of Wikipedia (CC BY-SA 4.0, version of 30 November 2025) for the clock number

#### Earthing transformer

`EarthingTransformer`. Gives a network without a neutral a point n that can be earthed. Each phase has two halves on two limbs. Equal currents in all phases cancel each other on every limb, so a current to earth passes easily, while balanced voltages drive only the magnetising current.

**Terminals:** a, b, c, n

**Measured:** `current` (Current into the terminals a, b, c), `neutral_current` (Current into the terminal n), `magnetising_current` (Magnetising currents of the limbs, in one half of a phase)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 1.0 | Ω | Resistance of one phase, both halves together. A current to earth meets only this and the leakage. May be 0 |
| `leakage` | 0.01 | H | Leakage inductance of one phase, both halves together, may be 0 |
| `magnetising_inductance` | 100.0 | H | Inductance from a terminal to n for balanced voltages |
| `core_resistance` | 0.0 | Ω | Resistance from a terminal to n for the losses in the core at balanced voltages, 0 leaves them out |

*Source:* A. E. Fitzgerald, C. Kingsley, S. D. Umans, Electric Machinery: transformers; article "Zigzag transformer" of Wikipedia (CC BY-SA 4.0, version of 18 September 2025) for the place of the halves

#### Three-phase transformer with three windings

`ThreeWindingTransformer`. Three windings for each phase on one core, each in star, delta or zigzag and with a clock number of its own. With a star and a delta of the same voltage it feeds two rectifiers whose ripples fill each other's gaps. The leakage inductances are those of the equivalent star, which follows from three short-circuit tests. The core does not saturate.

**Terminals:** a1, b1, c1, n1, a2, b2, c2, n2, a3, b3, c3

**Measured:** `current1` (Current into the terminals a1, b1, c1), `current2` (Current into the terminals a2, b2, c2), `current3` (Current into the terminals a3, b3, c3), `core_voltage` (Voltages that the flux in the limbs causes in the coils of side 1), `magnetising_current` (Magnetising currents of the limbs, in the coils of side 1)

| Setting | Default | Unit | |
|---|---|---|---|
| `connection1` | star with neutral |  | Connection of side 1. With neutral it has a terminal n1. One of: star, star with neutral, delta, zigzag, zigzag with neutral. |
| `connection2` | star with neutral |  | Connection of side 2. With neutral it has a terminal n2. One of: star, star with neutral, delta, zigzag, zigzag with neutral. |
| `connection3` | delta |  | Connection of side 3. With neutral it has a terminal n3. One of: star, star with neutral, delta, zigzag, zigzag with neutral. |
| `clock2` | 0 |  | Clock number of side 2: it lags side 1 by this number times 30°. Even for star and star, delta and delta, or delta and zigzag, odd for the others |
| `clock3` | 11 |  | Clock number of side 3: it lags side 1 by this number times 30°. Even for star and star, delta and delta, or delta and zigzag, odd for the others |
| `voltage1` | 100000.0 | V | Voltage between two phases of side 1 without load. Only the ratios count |
| `voltage2` | 20000.0 | V | Voltage between two phases of side 2 without load. Only the ratios count |
| `voltage3` | 10000.0 | V | Voltage between two phases of side 3 without load. Only the ratios count |
| `resistance1` | 1.0 | Ω | Resistance of one phase of side 1: in delta between two terminals, in zigzag both halves together. May be 0 |
| `resistance2` | 0.05 | Ω | Resistance of one phase of side 2: in delta between two terminals, in zigzag both halves together. May be 0 |
| `resistance3` | 0.05 | Ω | Resistance of one phase of side 3: in delta between two terminals, in zigzag both halves together. May be 0 |
| `leakage1` | 0.1 | H | Leakage inductance of one phase of side 1: in delta between two terminals, in zigzag both halves together. May be 0 |
| `leakage2` | 0.002 | H | Leakage inductance of one phase of side 2: in delta between two terminals, in zigzag both halves together. May be 0 |
| `leakage3` | 0.003 | H | Leakage inductance of one phase of side 3: in delta between two terminals, in zigzag both halves together. May be 0 |
| `magnetising_inductance` | 1000.0 | H | Inductance that one phase of side 1 shows for balanced voltages without load: in delta between two terminals, else from a terminal to the neutral |
| `zero_magnetising_inductance` | 0.0 | H | The same for a flux that is equal in all three limbs. In a core with three limbs it returns through the air, and the value is much smaller. 0 stands for the same value, as with three separate cores |
| `core_resistance` | 1.0e6 | Ω | Resistance beside the magnetising inductance for the losses in the core, 0 leaves them out |

*Source:* A. E. Fitzgerald, C. Kingsley, S. D. Umans, Electric Machinery: transformers; J. J. Grainger, W. D. Stevenson, Power System Analysis: equivalent circuit of three windings; article "Vector group" of Wikipedia (CC BY-SA 4.0, version of 30 November 2025) for the clock number

#### Phase-shifting transformer

`PhaseShiftingTransformer`. Side 2 is ahead of side 1 by any angle. Each of its phases has two windings in series on two limbs, and their numbers of turns make the angle, as in a zigzag with unequal halves. Several of them feed rectifiers with 18, 24 or more pulses, or drive power through one of two parallel lines.

**Terminals:** a1, b1, c1, a2, b2, c2

**Measured:** `current1` (Current into the terminals a1, b1, c1), `current2` (Current into the terminals a2, b2, c2), `core_voltage` (Voltages that the flux in the limbs causes in the coils of side 1), `magnetising_current` (Magnetising currents of the limbs, in the coils of side 1)

| Setting | Default | Unit | |
|---|---|---|---|
| `connection1` | delta |  | Connection of side 1. With neutral it has a terminal n1. One of: star, star with neutral, delta, zigzag, zigzag with neutral. |
| `neutral2` | false |  | Gives side 2 a terminal n2, the common point of its phases |
| `shift` | 0.2617993877991494 | rad | Angle by which side 2 is ahead of side 1. Below zero it lags |
| `voltage1` | 400.0 | V | Rated voltage between two phases of side 1 |
| `voltage2` | 400.0 | V | Voltage between two phases of side 2 without load. Only the ratio of both counts |
| `resistance1` | 0.02 | Ω | Resistance of one phase of side 1: in delta between two terminals, in zigzag both halves together. May be 0 |
| `leakage1` | 0.0002 | H | Leakage inductance of one phase of side 1: in delta between two terminals, in zigzag both halves together. May be 0 |
| `resistance2` | 0.02 | Ω | Resistance of one phase of side 2, both windings together. May be 0 |
| `leakage2` | 0.0002 | H | Leakage inductance of one phase of side 2, both windings together. May be 0 |
| `magnetising_inductance` | 2.0 | H | Inductance that one phase of side 1 shows for balanced voltages without load: in delta between two terminals, else from a terminal to the neutral |
| `zero_magnetising_inductance` | 0.0 | H | The same for a flux that is equal in all three limbs. In a core with three limbs it returns through the air, and the value is much smaller. 0 stands for the same value, as with three separate cores |
| `core_resistance` | 0.0 | Ω | Resistance beside the magnetising inductance for the losses in the core, 0 leaves them out |

*Source:* A. E. Fitzgerald, C. Kingsley, S. D. Umans, Electric Machinery: transformers. The numbers of turns follow from the sine rule for two voltages that are 60° apart

#### Coupled windings

`CoupledWindings`. One to twelve windings with a mutual inductance between any two. Winding k lies between pk and nk, with its dot at pk. The currents count into the p terminals.

**Terminals:** p1, n1, p2, n2, p3, n3

**Measured:** `voltage1` (Voltage from p1 to n1), `voltage2` (Voltage from p2 to n2), `voltage3` (Voltage from p3 to n3), `current1` (Current into p1), `current2` (Current into p2), `current3` (Current into p3)

| Setting | Default | Unit | |
|---|---|---|---|
| `inductance` | table | H | One row and one column for each winding. On the diagonal the inductance of a winding alone, elsewhere the mutual inductance of two, below zero if their dots are at opposite ends |
| `resistances` | 0.01, 0.01, 0.01 | Ω | Resistance of each winding, may be 0 |

*Source:* v = R·i + L·di/dt with a matrix L

### Switches

#### Three-phase switch

`ThreePhaseSwitch`. Joins side 1 and side 2 while its gate is on. It opens at once, so the current of a coil needs another path then. To open at the zero of the current, take the three-phase breaker.

**Terminals:** a1, b1, c1, a2, b2, c2

**Inputs:** `gate`

**Measured:** `voltage` (Voltage from a1 to a2, b1 to b2, c1 to c2), `current` (Current from a1 to a2, b1 to b2, c1 to c2)

| Setting | Default | Unit | |
|---|---|---|---|
| `poles` | together |  | One gate for all three poles, or one for each. One of: together, one by one. |
| `resistance` | 0.0 | Ω | Resistance of a closed pole, may be 0 |

*Source:* Kirchhoff's laws: a closed contact is a resistance, an open one carries no current

#### Three-phase breaker

`ThreePhaseBreaker`. Closed while its gate is on. When the gate goes off, each pole opens at the next zero of its own current, as the arc in a breaker ends there. The voltage of the arc is left out, so it cannot interrupt a direct current.

**Terminals:** a1, b1, c1, a2, b2, c2

**Inputs:** `gate`

**Measured:** `voltage` (Voltage from a1 to a2, b1 to b2, c1 to c2), `current` (Current from a1 to a2, b1 to b2, c1 to c2)

| Setting | Default | Unit | |
|---|---|---|---|
| `poles` | together |  | One gate for all three poles, or one for each. One of: together, one by one. |
| `resistance` | 0.0 | Ω | Resistance of a closed pole, may be 0 |

*Source:* A. Greenwood, Electrical Transients in Power Systems: interruption of the current at its zero

#### Three-phase fault

`ThreePhaseFault`. Joins the chosen phases with each other while its gate is on, and with n if the fault reaches earth. All seven choices of phases are possible; one phase alone needs earth.

**Terminals:** a, b, c, n

**Inputs:** `gate`

**Measured:** `current` (Current into the terminals a, b, c), `earth_current` (Current of the fault to earth, out of n)

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | abc |  | The phases that take part. One of: a, b, c, ab, bc, ca, abc. |
| `earth` | true |  | The fault reaches earth, and the block has a terminal n for it |
| `resistance` | 0.01 | Ω | Resistance of the fault in each phase. It may be 0 where no capacitor is shorted |
| `earth_resistance` | 0.0 | Ω | Resistance from the common point of the fault to n, may be 0 |
| `clears` | at zero |  | When the fault ends after its gate has gone off: in each phase when its current passes zero, as an arc does, or at once. At once needs another path for the current of any coil. One of: at zero, at once. |

*Source:* J. J. Grainger, W. D. Stevenson, Power System Analysis: unsymmetrical faults through impedances

### Converters

#### Three-phase bridge

`ThreePhaseBridge`. Six valves between the rails p and n: an inverter, or a rectifier that can also give energy back. The currents count into a, b, c, so an inverter that feeds a load shows them with a minus. If both gates of a leg are on, the supply is shorted.

**Terminals:** p, n, a, b, c

**Inputs:** `gates` (6)

**Measured:** `voltage` (Voltages of the terminals a, b, c against n), `current` (Current into the terminals a, b, c), `supply_current` (Current into the terminal p)

| Setting | Default | Unit | |
|---|---|---|---|
| `valve` | MOSFET |  | What a gate that is on allows. MOSFET: current in both directions, with a diode beside it. IGBT: current forwards only, with a diode beside it. GTO: current forwards only, without a diode. One of: MOSFET, IGBT, GTO. |
| `resistance` | 0.0 | Ω | Resistance of a valve while it conducts, may be 0 |
| `forward_voltage` | 0.0 | V | Voltage from which an IGBT or a GTO conducts. A MOSFET has none |
| `diode_voltage` | 0.0 | V | Voltage from which a diode conducts |
| `diode_resistance` | 0.0 | Ω | Resistance of a diode while it conducts, may be 0 |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics: inverters for three phases

#### Three-phase bridge with three levels

`ThreeLevelBridge`. Joins each phase to the upper rail p, the middle m or the lower rail n. For p the first two gates of a phase are on, for m the two in the middle, for n the last two. The currents count into a, b, c, so an inverter that feeds a load shows them with a minus.

**Terminals:** p, m, n, a, b, c

**Inputs:** `gates` (12)

**Measured:** `voltage` (Voltages of the terminals a, b, c against m), `current` (Current into the terminals a, b, c), `supply_current` (Current into the terminal p)

| Setting | Default | Unit | |
|---|---|---|---|
| `kind` | diodes to the middle |  | Diodes: four valves in a row between the rails, each for half the voltage, and two diodes to the middle. Valves: two valves between the rails for the whole voltage, and two others back to back lead to the middle. The gates are the same. One of: diodes to the middle, valves to the middle. |
| `valve` | MOSFET |  | What a gate that is on allows. MOSFET: current in both directions, with a diode beside it. IGBT: current forwards only, with a diode beside it. GTO: current forwards only, without a diode. One of: MOSFET, IGBT, GTO. |
| `resistance` | 0.0 | Ω | Resistance of a valve while it conducts, may be 0 |
| `forward_voltage` | 0.0 | V | Voltage from which an IGBT or a GTO conducts. A MOSFET has none |
| `diode_voltage` | 0.0 | V | Voltage from which a diode conducts |
| `diode_resistance` | 0.0 | Ω | Resistance of a diode while it conducts, may be 0 |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* A. Nabae, I. Takahashi, H. Akagi, A New Neutral-Point-Clamped PWM Inverter, IEEE Transactions on Industry Applications IA-17 (1981) 5: the kind with diodes. With valves: Kirchhoff's laws for the same three levels

#### Vienna rectifier

`ViennaRectifier`. Six diodes and one switch in each phase. While the switch is on, the phase is joined to the middle m and the current of its coil grows. When it is off, the coil drives its current through a diode into p or out of n. Power flows only into the output.

**Terminals:** p, m, n, a, b, c

**Inputs:** `gates` (3)

**Measured:** `voltage` (Voltages of the terminals a, b, c against m), `current` (Current into the terminals a, b, c), `supply_current` (Current into the terminal p)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.0 | Ω | Resistance of a switch while it conducts, may be 0 |
| `diode_voltage` | 0.0 | V | Voltage from which a diode conducts |
| `diode_resistance` | 0.0 | Ω | Resistance of a diode while it conducts, may be 0 |

*Source:* J. W. Kolar, F. C. Zach, A Novel Three-Phase Utility Interface Minimizing Line Current Harmonics of High-Power Telecommunications Rectifier Modules, INTELEC 1994

#### Three-phase diode rectifier

`DiodeRectifier`. Six diodes from the phases a, b, c to the output p and n. The voltage has six pulses in each period. At voltage sources without any resistance or coil, give the diodes a small resistance.

**Terminals:** a, b, c, p, n

**Measured:** `voltage` (Voltage from p to n), `current` (Current into the terminals a, b, c), `output_current` (Current out of the terminal p)

| Setting | Default | Unit | |
|---|---|---|---|
| `diode_voltage` | 0.0 | V | Voltage from which a diode conducts |
| `diode_resistance` | 0.0 | Ω | Resistance of a diode while it conducts, may be 0 |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics: diode rectifiers for three phases

#### Three-phase thyristor bridge

`ThyristorBridge`. Six thyristors from the phases a, b, c to the output p and n. The current flows out of p only. With a firing angle above a quarter turn the voltage is negative, and power goes back into the grid.

**Terminals:** a, b, c, p, n

**Inputs:** `gates` (6)

**Measured:** `voltage` (Voltage from p to n), `current` (Current into the terminals a, b, c), `output_current` (Current out of the terminal p)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.0 | Ω | Resistance of a thyristor while it conducts, may be 0 |
| `forward_voltage` | 0.0 | V | Voltage from which a thyristor conducts |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* N. Mohan, T. M. Undeland, W. P. Robbins, Power Electronics: thyristor converters for three phases

#### Arm of modules

`ModularArm`. Modules in series from p to n, each with a capacitor and two or four valves, and a coil. The modulator for modules in series gives the gates. Nothing here keeps the capacitors at the same voltage, that is the task of a controller.

**Terminals:** p, n

**Inputs:** `gates` (8)

**Measured:** `arm_current` (Currents of the arms from the upper to the lower end: arm), `arm_voltage` (Voltages of the modules of each arm together, without its coil: arm)

| Setting | Default | Unit | |
|---|---|---|---|
| `modules` | 4 |  | Modules in each arm |
| `module_type` | half bridge |  | Half bridge: two valves, the module gives the voltage of its capacitor or nothing. Full bridge: four valves, it can also give the voltage with the other sign and block a fault on the direct side. One of: half bridge, full bridge. |
| `capacitance` | 0.005 | F | Capacitor of a module |
| `start_voltage` | 200.0 | V | Voltage of each capacitor at the start |
| `forward_voltage` | 0.0 | V | Voltage from which valves and diodes conduct. Both have the same |
| `short_resistance` | 0.01 | Ω | Resistance of a leg whose two gates are on at once. It empties the capacitor of the module |
| `resistance` | 0.0 | Ω | Resistance of a valve or a diode while it conducts, the same for both, may be 0 |
| `arm_inductance` | 0.002 | H | Coil in each arm |
| `arm_resistance` | 0.01 | Ω | Resistance of that coil, may be 0 |

*Source:* M. Liu, Z. Li, X. Yang, A Universal Mathematical Model of Modular Multilevel Converter with Half-Bridge, Energies 13 (2020) 4464, equations 1 and 2 for modules with one gate on. Legs without a gate follow from the direction in which their diodes conduct

#### Leg of modules

`ModularLeg`. An arm of modules from p to the phase a, and one from a to n. The gates of the upper arm come first. The modulator for modules in series gives the gates. Nothing here keeps the capacitors at the same voltage, that is the task of a controller.

**Terminals:** p, n, a

**Inputs:** `gates` (16)

**Measured:** `arm_current` (Currents of the arms from the upper to the lower end: upper, lower), `arm_voltage` (Voltages of the modules of each arm together, without its coil: upper, lower)

| Setting | Default | Unit | |
|---|---|---|---|
| `modules` | 4 |  | Modules in each arm |
| `module_type` | half bridge |  | Half bridge: two valves, the module gives the voltage of its capacitor or nothing. Full bridge: four valves, it can also give the voltage with the other sign and block a fault on the direct side. One of: half bridge, full bridge. |
| `capacitance` | 0.005 | F | Capacitor of a module |
| `start_voltage` | 200.0 | V | Voltage of each capacitor at the start |
| `forward_voltage` | 0.0 | V | Voltage from which valves and diodes conduct. Both have the same |
| `short_resistance` | 0.01 | Ω | Resistance of a leg whose two gates are on at once. It empties the capacitor of the module |
| `resistance` | 0.0 | Ω | Resistance of a valve or a diode while it conducts, the same for both, may be 0 |
| `arm_inductance` | 0.002 | H | Coil in each arm |
| `arm_resistance` | 0.01 | Ω | Resistance of that coil, may be 0 |

*Source:* M. Liu, Z. Li, X. Yang, A Universal Mathematical Model of Modular Multilevel Converter with Half-Bridge, Energies 13 (2020) 4464, equations 1 and 2 for modules with one gate on. Legs without a gate follow from the direction in which their diodes conduct

#### Modular multilevel converter

`ModularConverter`. Three legs of modules between p and n, with the phases a, b, c. The arms are in the order upper a, lower a, upper b, and so on. The modulator for modules in series gives the gates. Nothing here keeps the capacitors at the same voltage, that is the task of a controller.

**Terminals:** p, n, a, b, c

**Inputs:** `gates` (48)

**Measured:** `arm_current` (Currents of the arms from the upper to the lower end: upper_a, lower_a, upper_b, lower_b, upper_c, lower_c), `arm_voltage` (Voltages of the modules of each arm together, without its coil: upper_a, lower_a, upper_b, lower_b, upper_c, lower_c)

| Setting | Default | Unit | |
|---|---|---|---|
| `modules` | 4 |  | Modules in each arm |
| `module_type` | half bridge |  | Half bridge: two valves, the module gives the voltage of its capacitor or nothing. Full bridge: four valves, it can also give the voltage with the other sign and block a fault on the direct side. One of: half bridge, full bridge. |
| `capacitance` | 0.005 | F | Capacitor of a module |
| `start_voltage` | 200.0 | V | Voltage of each capacitor at the start |
| `forward_voltage` | 0.0 | V | Voltage from which valves and diodes conduct. Both have the same |
| `short_resistance` | 0.01 | Ω | Resistance of a leg whose two gates are on at once. It empties the capacitor of the module |
| `resistance` | 0.0 | Ω | Resistance of a valve or a diode while it conducts, the same for both, may be 0 |
| `arm_inductance` | 0.002 | H | Coil in each arm |
| `arm_resistance` | 0.01 | Ω | Resistance of that coil, may be 0 |

*Source:* M. Liu, Z. Li, X. Yang, A Universal Mathematical Model of Modular Multilevel Converter with Half-Bridge, Energies 13 (2020) 4464, equations 1 and 2 for modules with one gate on. Legs without a gate follow from the direction in which their diodes conduct

#### Three-phase rectifier, mean values

`AverageRectifier`. A bridge with six thyristors or diodes without ripple and harmonics. The direct voltage is the mean value with overlap, and the alternating currents are sines. It is good for changes much slower than a period, for a current that has no gaps, and for an overlap below a sixth of a period. Both sides are joined only by their power, so the direct side needs a point at the reference of its own.

**Terminals:** a, b, c, p, n

**Inputs:** `firing` in rad

**Measured:** `voltage` (Voltage from p to n), `current` (Current into the terminals a, b, c), `output_current` (Current out of the terminal p), `line_voltage` (Voltages between the phases: a to b, b to c, c to a)

| Setting | Default | Unit | |
|---|---|---|---|
| `valves` | thyristors |  | Thyristors have a firing angle as input. Diodes are thyristors with the angle zero. One of: thyristors, diodes. |
| `commutation_inductance` | 0.001 | H | Inductance of each phase in front of the valves, may be 0. It delays the change from one valve to the next, which costs voltage. It is part of this block, so do not put it into the circuit again |
| `frequency` | 50.0 | Hz | Frequency of the grid |
| `resistance` | 0.01 | Ω | Resistance of a valve while it conducts, may be 0. The direct current passes two of them |
| `forward_voltage` | 0.0 | V | Voltage from which a valve conducts |
| `output_inductance` | 0.001 | H | Coil at the output p. 0 leaves it out; then the circuit needs a coil there, so that the current cannot jump |
| `filter_capacitance` | 1.0e-5 | F | Capacitor between each two phases, which carries what the averages leave out. 0 leaves it out; then the circuit needs capacitors or voltage sources without impedance there |

*Source:* Article "HVDC converter" of Wikipedia (CC BY-SA 4.0) for the mean voltage with overlap. The alternating current is the fundamental of blocks of a third of a period, 2√3/π times the direct current, and lags so far that both sides have the same power


## Heat, magnetism and motion

### Heat

#### Heat capacity

`HeatCapacity`. A body that stores heat and has the same temperature everywhere.

**Terminals:** a

**Measured:** `temperature` (Temperature, from the absolute zero), `heat_flow` (Heat flow into the body)

| Setting | Default | Unit | |
|---|---|---|---|
| `heat_capacity` | 100.0 | J/K | Heat for one kelvin: the mass times the specific heat of its material |
| `start_temperature` | 300.0 | K | Temperature at the start |

*Source:* C·dT/dt = heat flow into the body, with C = mass · specific heat: documentation of the Modelica Standard Library 4.0.0 (Modelica Association, BSD licence), Thermal.HeatTransfer.Components, HeatCapacitor

#### Resistance to heat

`HeatResistance`. The heat flow is proportional to the difference of the temperatures. The resistance is given directly, or follows from a flat wall or from a surface in air or in a liquid.

**Terminals:** a, b

**Measured:** `difference` (Temperature of a less that of b), `heat_flow` (Heat flow from a to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `given_by` | value |  | Value: the resistance itself. Wall: thickness / (conductivity · area). Surface: 1 / (coefficient · area). Settings that are not needed have no effect. One of: value, wall, surface. |
| `resistance` | 1.0 | K/W | Difference of the temperatures per heat flow, for "value" |
| `area` | 0.01 | m² | Area that the heat passes, for "wall" and "surface" |
| `thickness` | 0.01 | m | Thickness of the wall |
| `conductivity` | 1.0 | W/(m·K) | Conductivity of the material of the wall |
| `coefficient` | 10.0 | W/(m²·K) | Heat flow from the surface per area and kelvin |

*Source:* Wall: R. Künzi, Thermal Design of Power Electronic Circuits, CERN-2015-003, arXiv:1607.01578 (CC BY 4.0), equation 10. Surface: documentation of the Modelica Standard Library 4.0.0 (Modelica Association, BSD licence), Thermal.HeatTransfer.Components, Convection

#### Layers of a chip (Cauer)

`CauerLadder`. The way of the heat from a chip to its case, layer by layer. Every node is a real place, so ladders can be joined to others and to a heat sink.

**Terminals:** junction, case

**Measured:** `temperature` (Temperature of the junction), `layers` (Temperature of each layer), `heat_flow` (Heat flow into the case)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistances` | 0.05, 0.1, 0.2, 0.1 | K/W | Resistance of each stage, from the junction to the case |
| `heat_capacities` | 0.02, 0.1, 0.5, 2.0 | J/K | Heat capacity of each layer, from the junction to the case. Each comes before the resistance of the same number |
| `start_temperature` | 300.0 | K | Temperature at the start |

*Source:* R. Künzi, Thermal Design of Power Electronic Circuits, CERN-2015-003, arXiv:1607.01578 (CC BY 4.0), section 3.3, figure 9

#### Layers of a chip (Foster)

`FosterLadder`. The way of the heat from a chip to its case, from the resistances and time constants of a data sheet. Its inner nodes are no places. All heat arrives at the case at once, so with a heat sink behind it the case warms up too early; layers (Cauer) do not have this fault. Junction and case have the same temperature at the start.

**Terminals:** junction, case

**Measured:** `temperature` (Temperature of the junction), `difference` (Temperature of the junction less that of the case), `heat_flow` (Heat flow into the junction, the same as into the case)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistances` | 0.05, 0.1, 0.2, 0.1 | K/W | Resistance of each stage, from the junction to the case |
| `time_constants` | 0.001, 0.01, 0.1, 0.5 | s | Time constant of each stage, as in the data sheet |

*Source:* R. Künzi, Thermal Design of Power Electronic Circuits, CERN-2015-003, arXiv:1607.01578 (CC BY 4.0), section 3.3, figure 10 and equation 8

#### Heat sink

`HeatSink`. Stores heat and gives it to the air, still or moved by a fan. The temperature of the air is an input. What the air of a closed box takes up is the output "heat_flow", for a source of heat at that box.

**Terminals:** a

**Inputs:** `air_temperature` in K

**Measured:** `temperature` (Temperature of the sink)

| Setting | Default | Unit | |
|---|---|---|---|
| `heat_capacity` | 200.0 | J/K | Heat for one kelvin |
| `start_temperature` | 300.0 | K | Temperature at the start |
| `cooling` | still air |  | Still air: the warm air rises by itself. Fan: the speed of the air is an input. One of: still air, fan. |
| `resistance` | 1.0 | K/W | Resistance from the sink to still air at the difference "rated_difference" |
| `rated_difference` | 50.0 | K | Difference between sink and air at which "resistance" holds |
| `exponent` | 0.25 |  | The heat per kelvin grows with this power of the difference. A quarter for smooth flow, 0 for a constant resistance |
| `air_speeds` | 0.0, 1.0, 2.0, 5.0 | m/s | Speeds of the air in the table for "fan", in rising order |
| `fan_resistances` | 1.0, 0.6, 0.4, 0.25 | K/W | Resistance from the sink to the air at each speed |

*Source:* Still air: the heat per kelvin grows with the fourth root of the difference as long as the air flows smoothly, as in the formula of Churchill and Chu for an upright plate, printed under "Nusselt number" in Wikipedia. Moving air: the resistance as a table over the speed, as data sheets give it

#### Resistor with heat

`HeatingResistor`. A resistor whose loss flows out of its terminal "heat" as heat. It stores none itself; join a heat capacity for that.

**Terminals:** p, n, heat

**Measured:** `voltage` (Voltage from p to n), `current` (Current from p to n)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 10.0 | Ω | Voltage per current. It does not change with the temperature |

*Source:* Ohm's law, v = R·i, and Joule's law, P = R·i²

#### Source of heat

`HeatSource`. The input is the heat flow into the terminal, such as the losses of a machine that are known as a signal.

**Terminals:** a

**Inputs:** `heat_flow` in W

**Measured:** `heat_flow` (Heat flow into the terminal)

*Source:* Definition: heat flow = input

#### Surroundings

`TemperatureSource`. Air, water or anything else whose temperature is the input, however much heat it takes.

**Terminals:** a

**Inputs:** `temperature` in K

**Measured:** `heat_flow` (Heat flow into the surroundings)

| Setting | Default | Unit | |
|---|---|---|---|
| `steady` | false |  | The input changes only in steps. Only then may the source be joined directly to something that stores energy |

*Source:* Definition: temperature = input

#### Meter for heat

`HeatMeter`. Measures the temperature, the heat flow from a to b, and the heat that has passed since the start. For the temperature alone, leave b at an open end.

**Terminals:** a, b

**Measured:** `temperature` (Temperature, from the absolute zero), `heat_flow` (Heat flow from a to b)

*Source:* Definition: heat = ∫ heat flow dt

### Motion

#### Housing

`Housing`. Does not turn, whatever torque acts on it. A brake, a bearing or a spring that is held at one end needs it.

**Terminals:** a

**Measured:** `torque` (Torque on the housing)

*Source:* Definition: speed = 0

#### Inertia

`Inertia`. A stiff body on a shaft. Its speed cannot jump.

**Terminals:** a

**Measured:** `speed` (Speed), `torque` (Torque that speeds it up)

| Setting | Default | Unit | |
|---|---|---|---|
| `inertia` | 0.01 | kg·m² | Torque per angular acceleration |
| `start_speed` | 0.0 | rad/s | Speed at the start |

*Source:* Newton's second law for a turning body, torque = J·dω/dt

#### Spring of a shaft

`TorsionSpring`. A shaft or coupling that twists under its torque, with a damper beside it if wanted.

**Terminals:** a, b

**Measured:** `torque` (Torque from a to b, with that of the damper), `difference` (Speed of a less that of b)

| Setting | Default | Unit | |
|---|---|---|---|
| `stiffness` | 100.0 | N·m/rad | Torque per angle |
| `damping` | 0.0 | N·m·s/rad | Torque of the damper beside it, per difference of the speeds |
| `start_twist` | 0.0 | rad | Angle of a ahead of b at the start. At 0 there is no torque |

*Source:* Hooke's law, and a damper whose resistance grows with the speed; both side by side

#### Friction or damper of a shaft

`RotaryFriction`. Friction between two things, or between one and a housing or frame: a part that grows with the speed, and a dry part that does not. Dry friction holds at rest until the load exceeds it. With "friction" 0 it is a damper.

**Terminals:** a, b

**Measured:** `torque` (Friction, from a to b), `difference` (Speed of a less that of b), `reserve` (What is missing until it slides forwards, and until it slides backwards)

| Setting | Default | Unit | |
|---|---|---|---|
| `damping` | 0.001 | N·m·s/rad | Friction that grows with the speed, per speed |
| `friction` | 0.1 | N·m | Dry friction while sliding, the same at every speed |
| `rest_ratio` | 1.0 |  | Friction at rest per friction while sliding. Above 1 it takes a jerk to begin |
| `usual_speed` | 1.0 | rad/s | A speed as it occurs here, roughly. Less than a billionth of it counts as rest |

*Source:* Sliding, the friction has a fixed size and acts against the motion. At rest it holds whatever is needed, up to its size times a ratio of at least 1: documentation of the Modelica Standard Library 4.0.0 (Modelica Association, BSD licence), Mechanics.Rotational.Components, BearingFriction and Clutch

#### Clutch or brake

`Clutch`. Carries a torque by dry friction, as strong as the input presses. It slips until both sides turn alike, then it holds them together until the load exceeds what it can carry. With b at a housing it is a brake.

**Terminals:** a, b

**Inputs:** `pressure`

**Measured:** `torque` (Torque from a to b), `difference` (Speed of a less that of b), `reserve` (What is missing until it slips forwards, and until it slips backwards)

| Setting | Default | Unit | |
|---|---|---|---|
| `torque` | 10.0 | N·m | Torque that it carries while it slips, at the pressure 1. For discs: coefficient of friction · force · mean radius · number of surfaces |
| `rest_ratio` | 1.0 |  | Friction at rest per friction while sliding. Above 1 it takes a jerk to begin |
| `usual_speed` | 1.0 | rad/s | A speed as it occurs here, roughly. Less than a billionth of it counts as rest |

*Source:* Sliding, the friction has a fixed size and acts against the motion. At rest it holds whatever is needed, up to its size times a ratio of at least 1: documentation of the Modelica Standard Library 4.0.0 (Modelica Association, BSD licence), Mechanics.Rotational.Components, BearingFriction and Clutch

#### Gear

`Gear`. Two shafts with a fixed ratio of their speeds. Its housing stands still. Inertia, friction and springs are blocks beside it.

**Terminals:** a, b

**Measured:** `speed` (Speed of a), `torque` (Torque into a), `output_torque` (Torque out of b)

| Setting | Default | Unit | |
|---|---|---|---|
| `ratio` | 10.0 |  | Speed of a per speed of b. Below 0, they turn in opposite directions |

*Source:* ω_a = ratio·ω_b, and no power is lost: torque_b = ratio·torque_a

#### Rack, wheel or screw

`RackDrive`. Turns the motion of a shaft into motion in a line, and back, without losses or play.

**Terminals:** shaft, rod

**Measured:** `speed` (Speed of the shaft), `torque` (Torque into the shaft), `force` (Force out of the rod)

| Setting | Default | Unit | |
|---|---|---|---|
| `radius` | 0.02 | m | Way in a line per radian: the radius of the wheel, or the lead of a screw divided by 2π |

*Source:* v = radius·ω and torque = radius·force: documentation of the Modelica Standard Library 4.0.0 (Modelica Association, BSD licence), Mechanics.Rotational.Components.IdealGearR2T

#### Source of torque

`TorqueSource`. The input is the torque on the shaft, whatever its speed. Below 0 it is a load on a shaft that turns forward.

**Terminals:** a

**Inputs:** `torque` in N*m

**Measured:** `torque` (Torque on the shaft)

*Source:* Definition: torque = input

#### Shaft with a given speed

`SpeedSource`. The input is the speed, whatever torque it takes. Join it to an inertia through a spring.

**Terminals:** a

**Inputs:** `speed` in rad/s

**Measured:** `torque` (Torque that it needs, out of the terminal)

| Setting | Default | Unit | |
|---|---|---|---|
| `steady` | false |  | The input changes only in steps. Only then may the source be joined directly to something that stores energy |

*Source:* Definition: speed = input

#### Meter of a shaft

`RotationMeter`. Measures speed and torque, and sums up the angle and the work that has passed from a to b. For speed and angle alone, leave b at an open end.

**Terminals:** a, b

**Measured:** `speed` (Speed), `torque` (Torque from a to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `start_angle` | 0.0 | rad | Angle at the start |

*Source:* Definitions: angle = ∫ speed dt, work = ∫ torque·speed dt

#### Mass

`Mass`. A stiff body that moves in a line. Its speed cannot jump. Its weight, if it counts, is a source of force beside it.

**Terminals:** a

**Measured:** `speed` (Speed), `force` (Force that speeds it up)

| Setting | Default | Unit | |
|---|---|---|---|
| `mass` | 1.0 | kg | Force per acceleration |
| `start_speed` | 0.0 | m/s | Speed at the start |

*Source:* Newton's second law, force = m·dv/dt

#### Spring

`LinearSpring`. A spring between two things that move in a line, with a damper beside it if wanted.

**Terminals:** a, b

**Measured:** `force` (Force from a to b, with that of the damper), `difference` (Speed of a less that of b)

| Setting | Default | Unit | |
|---|---|---|---|
| `stiffness` | 1000.0 | N/m | Force per length |
| `damping` | 0.0 | N·s/m | Force of the damper beside it, per difference of the speeds |
| `start_shift` | 0.0 | m | How far a has moved towards b at the start. At 0 there is no force |

*Source:* Hooke's law, and a damper whose resistance grows with the speed; both side by side

#### Friction or damper

`LinearFriction`. Friction between two things, or between one and a housing or frame: a part that grows with the speed, and a dry part that does not. Dry friction holds at rest until the load exceeds it. With "friction" 0 it is a damper.

**Terminals:** a, b

**Measured:** `force` (Friction, from a to b), `difference` (Speed of a less that of b), `reserve` (What is missing until it slides forwards, and until it slides backwards)

| Setting | Default | Unit | |
|---|---|---|---|
| `damping` | 1.0 | N·s/m | Friction that grows with the speed, per speed |
| `friction` | 1.0 | N | Dry friction while sliding, the same at every speed |
| `rest_ratio` | 1.0 |  | Friction at rest per friction while sliding. Above 1 it takes a jerk to begin |
| `usual_speed` | 0.1 | m/s | A speed as it occurs here, roughly. Less than a billionth of it counts as rest |

*Source:* Sliding, the friction has a fixed size and acts against the motion. At rest it holds whatever is needed, up to its size times a ratio of at least 1: documentation of the Modelica Standard Library 4.0.0 (Modelica Association, BSD licence), Mechanics.Rotational.Components, BearingFriction and Clutch

#### Stop

`LinearStop`. Limits the way of a against b between two stiff stops, and tells the position. In between it does nothing. A stop pushes like a spring with a damper and never pulls.

**Terminals:** a, b

**Measured:** `force` (Force of the stops, from a to b), `difference` (Speed of a less that of b)

| Setting | Default | Unit | |
|---|---|---|---|
| `lowest` | -0.01 | m | Position of a against b at which it meets the lower stop |
| `highest` | 0.01 | m | Position at which it meets the upper stop |
| `stiffness` | 1.0e6 | N/m | Force per length that it goes into the stop |
| `damping` | 100.0 | N·s/m | Force per speed while it touches. It takes the energy of the bounce |
| `start_position` | 0.0 | m | Position at the start, between both stops |

*Source:* Spring and damper that act only in contact: documentation of the Modelica Standard Library 4.0.0 (Modelica Association, BSD licence), Mechanics.Translational.Components, ElastoGap. That the contact never pulls is done here in the simplest way: the force ends when it reaches zero

#### Source of force

`ForceSource`. The input is the force on what is joined to it, whatever its speed.

**Terminals:** a

**Inputs:** `force` in N

**Measured:** `force` (Force on the terminal)

*Source:* Definition: force = input

#### Motion with a given speed

`VelocitySource`. The input is the speed in a line, whatever force it takes. Join it to a mass through a spring.

**Terminals:** a

**Inputs:** `speed` in m/s

**Measured:** `force` (Force that it needs, out of the terminal)

| Setting | Default | Unit | |
|---|---|---|---|
| `steady` | false |  | The input changes only in steps. Only then may the source be joined directly to something that stores energy |

*Source:* Definition: speed = input

#### Meter of motion in a line

`MotionMeter`. Measures speed and force, and sums up the position and the work that has passed from a to b. For speed and position alone, leave b at an open end.

**Terminals:** a, b

**Measured:** `speed` (Speed), `force` (Force from a to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `start_position` | 0.0 | m | Position at the start |

*Source:* Definitions: position = ∫ speed dt, work = ∫ force·speed dt

#### Frame

`Frame`. Does not move, whatever force acts on it: the floor, a wall or the frame of a machine.

**Terminals:** a

**Measured:** `force` (Force on the frame)

*Source:* Definition: speed = 0

### Magnetism

#### Winding on a core

`Winding`. Changes current into magnetomotive force and the rate of the flux into voltage. A current into p drives flux out of the north end. Several windings on one core make a transformer.

**Terminals:** p, n, south, north

**Measured:** `current` (Current from p to n), `induced_voltage` (Voltage of the turns, without that of the resistance)

| Setting | Default | Unit | |
|---|---|---|---|
| `turns` | 100.0 |  | Number of turns |
| `resistance` | 0.0 | Ω | Resistance of the wire |

*Source:* F = turns·i and v = turns·dΦ/dt: J. L. Kirtley Jr., class notes of 6.061, chapter 6: Magnetic Circuit Analog to Electric Circuits, MIT OpenCourseWare, sections 3.2 and 4

#### Core or air gap

`Reluctance`. The flux is proportional to the magnetomotive force. For iron, for an air gap and for stray flux. Saturation, hysteresis and the wider field around a gap are left out.

**Terminals:** a, b

**Measured:** `inner_mmf` (Magnetomotive force from a to b), `flux_rate` (Rate of the flux from a to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `given_by` | geometry |  | Value: the reluctance itself. Geometry: length / (permeability · area). Settings that are not needed have no effect. One of: value, geometry. |
| `reluctance` | 1.0e6 | 1/H | Magnetomotive force per flux, for "value" |
| `length` | 0.01 | m | Length of the way of the flux |
| `area` | 0.0001 | m² | Area that the flux passes |
| `relative_permeability` | 1.0 |  | Permeability compared with the vacuum: 1 for an air gap, some thousands for iron |
| `start_flux` | 0.0 | V*s | Flux at the start. The same for all parts in a row. If a magnet is in the circuit, the flux that it drives there; from 0 the flux would have to build up first, or is refused where nothing holds it back |

*Source:* J. L. Kirtley Jr., class notes of 6.061, chapter 6: Magnetic Circuit Analog to Electric Circuits, MIT OpenCourseWare, sections 3.3 and 3.4: R = length / (permeability · area)

#### Permanent magnet

`PermanentMagnet`. Drives flux out of its north pole. It is a source of magnetomotive force with its own reluctance in a row. It cannot lose its magnetism.

**Terminals:** south, north

**Measured:** `inner_mmf` (Magnetomotive force that its own reluctance takes), `flux_rate` (Rate of the flux out of the north pole)

| Setting | Default | Unit | |
|---|---|---|---|
| `remanence` | 1.2 | T | Flux density of the magnet while its poles are joined by iron |
| `length` | 0.01 | m | Length of the way of the flux |
| `area` | 0.0001 | m² | Area that the flux passes |
| `relative_permeability` | 1.05 |  | Slope of its line compared with the vacuum, a little above 1 for strong magnets |
| `start_flux` | 0.0 | V*s | Flux at the start. The same for all parts in a row. If a magnet is in the circuit, the flux that it drives there; from 0 the flux would have to build up first, or is refused where nothing holds it back |

*Source:* B = remanence + µ0·µr·H along the magnet, so F = remanence·length/(µ0·µr) behind R = length/(µ0·µr·area). Reluctance: J. L. Kirtley Jr., class notes of 6.061, chapter 6: Magnetic Circuit Analog to Electric Circuits, MIT OpenCourseWare, section 3.3

#### Eddy currents

`EddyCurrents`. Slows down a changing flux and turns its power into heat, like a shorted turn around the core. In a row with the core.

**Terminals:** a, b

**Measured:** `mmf` (Magnetomotive force from a to b, the same as the eddy current), `flux_rate` (Rate of the flux from a to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `given_by` | value |  | Value: the conductance itself. Geometry: area / (resistivity · length) of the path of the current. One of: value, geometry. |
| `conductance` | 100.0 | S | Conductance of the core as one shorted turn, for "value" |
| `resistivity` | 1.0e-7 | Ω·m | Resistivity of the core |
| `path_length` | 0.05 | m | Average length of the way of the current around the flux |
| `path_area` | 0.0001 | m² | Area that this current passes |

*Source:* F = conductance·dΦ/dt, conductance = area/(resistivity·length): documentation of the Modelica Standard Library 4.0.0 (Modelica Association, BSD licence), Magnetic.FluxTubes.Basic, EddyCurrent

#### Source of magnetomotive force

`MmfSource`. The input is the magnetomotive force that drives flux out of the north end: a winding whose current is known.

**Terminals:** south, north

**Inputs:** `mmf` in A

**Measured:** `back_flux_rate` (Rate of the flux into the north end)

| Setting | Default | Unit | |
|---|---|---|---|
| `steady` | false |  | The input changes only in steps. Only then may the source be joined directly to something that stores energy |

*Source:* Definition: magnetomotive force = input

#### Source of flux

`FluxSource`. The input is the rate of the flux out of the north end: a single turn whose voltage is known. With the input 0 the flux keeps its value.

**Terminals:** south, north

**Inputs:** `flux_rate` in V

**Measured:** `back_mmf` (Magnetomotive force from south to north)

| Setting | Default | Unit | |
|---|---|---|---|
| `start_flux` | 0.0 | V*s | Flux at the start. The same for all parts in a row. If a magnet is in the circuit, the flux that it drives there; from 0 the flux would have to build up first, or is refused where nothing holds it back |

*Source:* Definition: rate of the flux = input

#### Magnetic meter

`MagneticMeter`. Measures the flux from a to b, its rate, and the magnetomotive force against the magnetic ground. The flux is summed up from its rate, so it needs the right value at the start.

**Terminals:** a, b

**Measured:** `mmf` (Magnetomotive force against the magnetic ground), `flux_rate` (Rate of the flux from a to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `start_flux` | 0.0 | V*s | Flux at the start. The same for all parts in a row. If a magnet is in the circuit, the flux that it drives there; from 0 the flux would have to build up first, or is refused where nothing holds it back |

*Source:* Definition: flux = ∫ rate dt

#### Magnetic ground

`MagneticGround`. The point from which magnetomotive forces are counted. Every magnetic circuit needs one, anywhere. No flux goes through it.

**Terminals:** a

**Measured:** `flux_rate` (Rate of the flux into the ground)

*Source:* Definition: magnetomotive force = 0

#### Rotor with magnets

`MagnetRotor`. A round rotor with magnets and the air gap around it. Join a winding to each pole of the stator, the other ends of the windings to each other, and the result is a motor. The rotor has no inertia of its own. At the start the flux is the one that the magnets drive through iron without reluctance.

**Terminals:** pole1, pole2, pole3, shaft

**Measured:** `speed` (Speed of the shaft), `gap_mmf` (Magnetomotive force of the gap under each pole), `flux_rate` (Rate of the flux from each pole into the rotor)

| Setting | Default | Unit | |
|---|---|---|---|
| `poles` | 3 |  | Poles of the stator, evenly around the rotor |
| `pole_pairs` | 1 |  | Pairs of poles of the rotor |
| `magnet_mmf` | 500.0 | A | Largest magnetomotive force of the magnets |
| `gap_reluctance` | 1.0e6 | 1/H | Reluctance of the gap under one pole of the stator, with that of the magnets |
| `start_angle` | 0.0 | rad | Angle at the start. At 0 a north pole of the rotor stands under pole 1 |

*Source:* Derived here from the energy of a magnetic field with several windings, torque = −∂W/∂θ at constant flux: J. L. Kirtley Jr., class notes 1 of 6.685: Electromagnetic Forces, section 3.1, MIT OpenCourseWare. The field of the magnets is a cosine around the rotor

### Actuators

#### Solenoid

`Solenoid`. A coil that pulls its plunger home, whatever the direction of the current. The rod needs a mass, mostly a spring that pushes it out again, and a stop at the gap 0. Saturation is left out, so the force is too large near home at high currents.

**Terminals:** p, n, rod

**Measured:** `current` (Current from p to n), `speed` (Speed of the rod, positive outwards), `induced_voltage` (Voltage of the turns, without that of the resistance)

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 10.0 | Ω | Resistance of the wire |
| `iron_resistance` | 1000.0 | Ω | Resistance beside the turns that stands for eddy currents in the iron. It also gives the current a path when a switch opens. 0 for none; then there has to be a path outside at any time |
| `turns` | 1000.0 |  | Turns of the coil |
| `area` | 0.0001 | m² | Area of the gap that closes |
| `closed_gap` | 0.0002 | m | What is left of the gap when the plunger is home. The reluctance of iron and side gaps counts here as a length of air |
| `start_gap` | 0.005 | m | How far the plunger is from home at the start |

*Source:* J. L. Kirtley Jr., class notes 1 of 6.685: Electromagnetic Forces, section 3.1.1, MIT OpenCourseWare: L = µ0·area·turns²/(gap + rest of the gap), force from the energy at constant flux

#### Actuator that turns

`RotaryActuator`. A motor with its electronics, seen from outside. It gives what the input asks for, within its largest torque or force and its largest power, and takes the power for that from the supply. While it brakes, it gives power back. If the voltage is too low, it turns itself off.

**Terminals:** p, n, shaft

**Inputs:** `reference` in N*m

**Measured:** `current` (Current into p), `inner_voltage` (Voltage of the capacitor inside), `speed` (Speed)

| Setting | Default | Unit | |
|---|---|---|---|
| `largest_torque` | 5.0 | N·m | Largest torque in both directions |
| `largest_power` | 500.0 | W | Largest mechanical power in both directions. It limits the torque at high speed |
| `time_constant` | 0.002 | s | Time constant with which the torque follows |
| `standby_power` | 5.0 | W | Power that it takes while it gives no torque |
| `loss` | 1.0 | W/(N·m)² | Loss divided by the square of the torque |
| `lowest_voltage` | 12.0 | V | Below this voltage inside it turns itself off |
| `restart_voltage` | 16.0 | V | Above this voltage it turns itself on again |
| `input_resistance` | 0.05 | Ω | Resistance of the wires to the capacitor inside. Without it, only a source that changes in steps may be joined directly |
| `input_capacitance` | 0.001 | F | Capacitor inside, at the supply |
| `start_voltage` | 0.0 | V | Voltage of this capacitor at the start |
| `inertia` | 0.001 | kg·m² | Inertia of its own |

*Source:* Balance of power: voltage · current = torque · speed + standby power + loss · torque². The torque follows with one time constant, within its limits

#### Actuator in a line

`LinearActuator`. An actuator that pushes and pulls, with its electronics, seen from outside. It gives what the input asks for, within its largest torque or force and its largest power, and takes the power for that from the supply. While it brakes, it gives power back. If the voltage is too low, it turns itself off.

**Terminals:** p, n, rod

**Inputs:** `reference` in N

**Measured:** `current` (Current into p), `inner_voltage` (Voltage of the capacitor inside), `speed` (Speed)

| Setting | Default | Unit | |
|---|---|---|---|
| `largest_force` | 500.0 | N | Largest force in both directions |
| `largest_power` | 500.0 | W | Largest mechanical power in both directions. It limits the force at high speed |
| `time_constant` | 0.002 | s | Time constant with which the force follows |
| `standby_power` | 5.0 | W | Power that it takes while it gives no force |
| `loss` | 0.0001 | W/N² | Loss divided by the square of the force |
| `lowest_voltage` | 12.0 | V | Below this voltage inside it turns itself off |
| `restart_voltage` | 16.0 | V | Above this voltage it turns itself on again |
| `input_resistance` | 0.05 | Ω | Resistance of the wires to the capacitor inside. Without it, only a source that changes in steps may be joined directly |
| `input_capacitance` | 0.001 | F | Capacitor inside, at the supply |
| `start_voltage` | 0.0 | V | Voltage of this capacitor at the start |
| `mass` | 0.5 | kg | Mass of its own that moves |

*Source:* Balance of power: voltage · current = torque · speed + standby power + loss · torque². The torque follows with one time constant, within its limits

#### Piezo stack

`PiezoStack`. Gets longer with the voltage and pushes a and b apart. Pressed together, it gives charge. Its mass is left out; put one at the rod. Hysteresis and creep are left out, too.

**Terminals:** p, n, a, b

**Measured:** `current` (Current into p), `inner_voltage` (Voltage of the ceramic, without that of the leads), `force` (Pushes a and b apart if positive: the flow from a to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `given_by` | data sheet |  | Data sheet: free stroke, blocking force and capacitance. Material: size and constants of the ceramic. Settings that are not needed have no effect. One of: data sheet, material. |
| `free_stroke` | 2.0e-5 | m | Stroke at the rated voltage without a load |
| `blocking_force` | 1000.0 | N | Force at the rated voltage if nothing can move |
| `rated_voltage` | 100.0 | V | Voltage for these two values |
| `capacitance` | 5.0e-6 | F | Capacitance while it is free to move |
| `layers` | 200 |  | Number of layers |
| `layer_thickness` | 0.0001 | m | Thickness of a layer |
| `area` | 2.5e-5 | m² | Area of a layer |
| `strain_per_field` | 5.0e-10 | m/V | Piezoelectric coefficient of the material: d33 for a stack, the size of d31 for a bender |
| `elastic_modulus` | 5.0e10 | Pa | Stress per strain while the electrodes are joined |
| `relative_permittivity` | 2000.0 |  | Permittivity compared with the vacuum, without a load |
| `lead_resistance` | 1.0 | Ω | Resistance of the wires. Without it, only a source that changes in steps may be joined directly |
| `damping` | 0.0 | N·s/m | Friction inside, per speed |

*Source:* Linear piezoelectric equations S = s·T + d·E and D = d·T + ε·E, printed under "Piezoelectricity" in Wikipedia, for layers in a row for the force and side by side for the voltage. Free stroke and blocking force: Piezo Systems, Inc., Introduction to Piezo Transducers, catalog 8 (2011), figures 7 and 8

#### Piezo bender

`PiezoBender`. Held at one end, it bends with the voltage and moves its tip far, but with little force. The tip moves against the holder: b against a. Its mass, hysteresis and creep are left out. From the material, the capacitance is that of the plates, without the small part that bending adds or takes.

**Terminals:** p, n, a, b

**Measured:** `current` (Current into p), `inner_voltage` (Voltage of the ceramic, without that of the leads), `force` (Pushes a and b apart if positive: the flow from a to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `given_by` | data sheet |  | Data sheet: free stroke, blocking force and capacitance. Material: size and constants of the ceramic. Settings that are not needed have no effect. One of: data sheet, material. |
| `free_stroke` | 0.0005 | m | Stroke at the rated voltage without a load |
| `blocking_force` | 0.5 | N | Force at the rated voltage if nothing can move |
| `rated_voltage` | 60.0 | V | Voltage for these two values |
| `capacitance` | 1.0e-7 | F | Capacitance while it is free to move |
| `connection` | parallel |  | Parallel: each strip gets the whole voltage. Series: half of it. One of: parallel, series. |
| `length` | 0.03 | m | Free length |
| `width` | 0.01 | m | Width |
| `thickness` | 0.0005 | m | Thickness of both strips together |
| `strain_per_field` | 2.0e-10 | m/V | Piezoelectric coefficient of the material: d33 for a stack, the size of d31 for a bender |
| `elastic_modulus` | 6.0e10 | Pa | Stress per strain while the electrodes are joined |
| `relative_permittivity` | 2000.0 |  | Permittivity compared with the vacuum, without a load |
| `lead_resistance` | 1.0 | Ω | Resistance of the wires. Without it, only a source that changes in steps may be joined directly |
| `damping` | 0.0 | N·s/m | Friction inside, per speed |

*Source:* Tip of a bender: Piezo Systems, Inc., Introduction to Piezo Transducers, catalog 8 (2011), X = 3·L²·V·d31/T² in parallel and half of it in series. Stiffness of a beam held at one end, E·W·T³/(4·L³). The rest follows from Linear piezoelectric equations S = s·T + d·E and D = d·T + ε·E, printed under "Piezoelectricity" in Wikipedia

#### Piezo actuator that turns

`PiezoRotor`. Turns b against a by a small angle in proportion to the voltage, such as a tilting table. A motor that walks round in many small steps is something else.

**Terminals:** p, n, a, b

**Measured:** `current` (Current into p), `inner_voltage` (Voltage of the ceramic, without that of the leads), `torque` (Pushes a and b apart if positive: the flow from a to b)

| Setting | Default | Unit | |
|---|---|---|---|
| `free_angle` | 0.002 | rad | Angle at the rated voltage without a load |
| `blocking_torque` | 0.5 | N·m | Torque at the rated voltage if nothing can turn |
| `rated_voltage` | 100.0 | V | Voltage for these two values |
| `capacitance` | 1.0e-6 | F | Capacitance while it is free to move |
| `lead_resistance` | 1.0 | Ω | Resistance of the wires. Without it, only a source that changes in steps may be joined directly |
| `damping` | 0.0 | N·m·s/rad | Friction inside, per speed |

*Source:* The same equations as for a stack, with torque and angle. Linear piezoelectric equations S = s·T + d·E and D = d·T + ε·E, printed under "Piezoelectricity" in Wikipedia

#### Linear motor with magnets

`LinearMotor`. A synchronous motor with magnets that moves in a line. Its magnets lie on the surface, so its inductance does not depend on the position. Saturation, cogging and the ends of the motor are left out.

**Terminals:** a, b, c, rod

**Measured:** `winding_current` (Currents of the windings), `speed` (Speed of the rod)

| Setting | Default | Unit | |
|---|---|---|---|
| `connection` | star |  | Connection of the windings. In delta, winding a lies between the terminals a and b. One of: star, star with neutral, delta. |
| `resistance` | 1.0 | Ω | Resistance of one winding |
| `inductance` | 0.005 | H | Inductance that three currents with the sum zero see, the same in all positions |
| `zero_inductance` | 0.001 | H | Inductance for a current that is the same in all windings. It counts with a neutral or in delta |
| `magnet_flux` | 0.05 | V*s | Flux linkage of one winding with the magnets, largest value |
| `pole_pitch` | 0.02 | m | Distance from a north pole to the next south pole |
| `start_position` | 0.0 | m | Position at the start. At 0 a north pole stands on winding a |
| `mass` | 1.0 | kg | Mass of what moves |
| `damping` | 0.0 | N·s/m | Friction force that grows with the speed, per speed |
| `start_speed` | 0.0 | m/s | Speed at the start |

*Source:* Thrust 3π/(2·pole pitch)·(flux d·current q − flux q·current d): Y. Zhou and others, End Effect Analysis of a Slot-Less Long-Stator Permanent Magnet Linear Synchronous Motor, Symmetry 13 (2021) 1939, equation 14. Here it is written for the three windings, with a sinusoidal flux

### Sensors

#### Thermocouple

`Thermocouple`. Gives a small voltage between its hot and its cold end. It takes no heat. How slowly it follows depends on its surroundings: join a heat capacity and a resistance to heat.

**Terminals:** p, n, hot, cold

**Measured:** `hot_temperature` (Temperature of the hot end), `cold_temperature` (Temperature of the cold end), `current` (Current into p)

| Setting | Default | Unit | |
|---|---|---|---|
| `sensitivity` | 4.0e-5 | V/K | Voltage per kelvin at 273.15 K, the difference of the two wires |
| `sensitivity_slope` | 0.0 | V/K² | How much the sensitivity grows per kelvin |
| `resistance` | 5.0 | Ω | Resistance of the wires |

*Source:* V = ∫ (S of the first wire − S of the second) dT from the cold to the hot end, printed under "Thermocouple" in Wikipedia. Here S is a straight line over the temperature

#### Peltier element

`PeltierElement`. A current from p to n takes heat from the face "cold" and gives it to the face "hot", together with its loss. Backwards it pumps the other way. With two temperatures and a load it is a generator. Its values do not change with the temperature.

**Terminals:** p, n, hot, cold

**Measured:** `current` (Current from p to n), `hot_temperature` (Temperature of the hot face), `cold_temperature` (Temperature of the cold face)

| Setting | Default | Unit | |
|---|---|---|---|
| `seebeck` | 0.05 | V/K | Voltage per kelvin between the faces, of all pairs together |
| `resistance` | 2.0 | Ω | Electric resistance between p and n |
| `conductance` | 0.5 | W/K | Heat flow from face to face per kelvin, without a current |
| `face_capacity` | 10.0 | J/K | Heat capacity of each of the two faces |
| `start_temperature` | 300.0 | K | Temperature at the start |

*Source:* D. Mitrani and others, Lumped and Distributed Parameter SPICE Models of TE Devices, arXiv:0801.1037, equations 1 to 4

#### Accelerometer

`Accelerometer`. Gives a voltage in proportion to the acceleration of what it sits on. Gravity is not part of it. The supply of its electronics is left out.

**Terminals:** a, p, n

**Measured:** `spring_force` (Force of the spring on the inner mass), `current` (Current out of p)

| Setting | Default | Unit | |
|---|---|---|---|
| `inner_mass` | 1.0e-6 | kg | Mass inside that swings. The sensor takes this force from what it sits on |
| `sensitivity` | 0.02 | V/(m/s²) | Output voltage per reading |
| `offset` | 2.5 | V | Output voltage at rest |
| `largest_swing` | 2.0 | V | The output stays within this distance from its value at rest |
| `output_resistance` | 100.0 | Ω | Resistance in the output |
| `natural_frequency` | 1000.0 | Hz | Frequency at which its inner mass would swing |
| `damping_ratio` | 0.7 |  | Damping of this swing. From 1 on it does not swing any more |
| `start_speed` | 0.0 | m/s | Speed of the inner mass at the start, the same as that of what it sits on |

*Source:* Newton's second law for a mass on a spring with a damper: at rest against the housing, the force of the spring is mass · acceleration. The principle is described under "Accelerometer" in Wikipedia

#### Gyro

`RateGyro`. Gives a voltage in proportion to the speed with which it turns. It takes no torque. The supply of its electronics is left out.

**Terminals:** a, p, n

**Measured:** `speed` (Speed of rotation), `current` (Current out of p)

| Setting | Default | Unit | |
|---|---|---|---|
| `sensitivity` | 0.2 | V/(rad/s) | Output voltage per reading |
| `offset` | 2.5 | V | Output voltage at rest |
| `largest_swing` | 2.0 | V | The output stays within this distance from its value at rest |
| `output_resistance` | 100.0 | Ω | Resistance in the output |
| `natural_frequency` | 1000.0 | Hz | Frequency at which its inner mass would swing |
| `damping_ratio` | 0.7 |  | Damping of this swing. From 1 on it does not swing any more |

*Source:* The Coriolis force on a mass that vibrates, and so its deflection, is proportional to the speed of rotation: "Vibrating structure gyroscope" in Wikipedia, Theory of operation. Here the deflection follows like a mass on a spring with a damper

#### Proximity sensor

`ProximitySensor`. Switches between p and n when the target a comes near the sensor b, without touching it. It answers at once. The distance is counted from the speeds, beginning with the one at the start.

**Terminals:** a, b, p, n

**Measured:** `difference` (Speed of a less that of b), `current` (Current from p to n)

| Setting | Default | Unit | |
|---|---|---|---|
| `switching_distance` | 0.005 | m | Distance at which it notices something that comes nearer. For metals other than steel it is shorter |
| `hysteresis` | 0.1 |  | How much further something has to go away again, as a part of the switching distance |
| `contact` | closes |  | What the output does when something is near. One of: closes, opens. |
| `start_distance` | 0.02 | m | Distance of a from b at the start |
| `resistance` | 1.0 | Ω | Resistance of the output while it is closed |

*Source:* Switching distance and hysteresis, the distance between the two switch points, usually 5 to 10 %: Pepperl+Fuchs, knowledge base for inductive sensors, key technical data

#### Strain gauges in a bridge

`StrainBridge`. Gives a small voltage between out_p and out_n in proportion to its supply and to the strain, which is the input. The bridge itself keeps its four equal resistors, and what the gauges change is a voltage in its output. That is right up to the square of the change.

**Terminals:** p, n, out_p, out_n

**Inputs:** `signal`

**Measured:** `inner_voltage` (Voltage of the bridge), `current` (Current of the supply)

| Setting | Default | Unit | |
|---|---|---|---|
| `arrangement` | quarter bridge |  | Quarter: one gauge. Half: two, one is stretched and the other pressed. Full: four, two of each. One of: quarter bridge, half bridge, full bridge. |
| `gauge_factor` | 2.0 |  | Relative change of the resistance of a gauge per strain |
| `offset` | 0.0 | V/V | Output per supply without any strain, because the resistors are not quite equal |
| `resistance` | 350.0 | Ω | Resistance of each of the four resistors, and so of the bridge from both sides |
| `lead_resistance` | 1.0 | Ω | Resistance of the wires of the supply |
| `input_capacitance` | 1.0e-5 | F | Capacitor beside the bridge, at its supply |

*Source:* J. M. Cimbala, Stress, Strain, and Strain Gages, lecture notes, Penn State University, 2013: the exact output of a bridge, Vs·(R3·R1 − R4·R2)/((R2 + R3)·(R1 + R4)), with one, two or four gauges

#### Pressure transducer

`PressureTransducer`. A membrane with four strain gauges in a full bridge. It gives a small voltage between out_p and out_n in proportion to its supply and to the pressure, which is the input. The bridge itself keeps its four equal resistors, and what the gauges change is a voltage in its output. That is right up to the square of the change.

**Terminals:** p, n, out_p, out_n

**Inputs:** `signal` in Pa

**Measured:** `inner_voltage` (Voltage of the bridge), `current` (Current of the supply)

| Setting | Default | Unit | |
|---|---|---|---|
| `rated_pressure` | 1.0e6 | Pa | Pressure at which it gives the rated output |
| `rated_output` | 0.02 | V/V | Output per supply at this pressure |
| `offset` | 0.0 | V/V | Output per supply without pressure |
| `resistance` | 350.0 | Ω | Resistance of each of the four resistors, and so of the bridge from both sides |
| `lead_resistance` | 1.0 | Ω | Resistance of the wires of the supply |
| `input_capacitance` | 1.0e-5 | F | Capacitor beside the bridge, at its supply |

*Source:* J. M. Cimbala, Stress, Strain, and Strain Gages, lecture notes, Penn State University, 2013: the exact output of a bridge, Vs·(R3·R1 − R4·R2)/((R2 + R3)·(R1 + R4)), with one, two or four gauges


## Electronics

### Amplifiers

#### Operational amplifier

`OperationalAmplifier`. Amplifies the voltage between its inputs. Gain and bandwidth are finite, and the output stays between the rails, which it can reach. Offset, slew rate and a limit of the output current are left out. If the supply is an ideal source, mark it as steady.

**Terminals:** in_p, in_n, out, p, n

**Measured:** `input_voltage` (Voltage from in_p to in_n), `current` (Current out of the terminal out)

| Setting | Default | Unit | |
|---|---|---|---|
| `gain` | 100000.0 |  | Open-loop gain for slow signals |
| `bandwidth` | 1.0e6 | Hz | Gain times bandwidth: the frequency at which the open-loop gain has fallen to 1. 0: the gain is the same for all frequencies |
| `input_resistance` | 1.0e7 | Ω | Resistance between the inputs |
| `output_resistance` | 50.0 | Ω | Resistance in series with each output, may be 0 |
| `outputs` | one |  | One output, or two that move in opposite directions around the voltage of the terminal common. One of: one, two. |
| `supply` | terminals |  | Terminals: the rails p and n are terminals, and the output current comes from them. Fixed: the output stays between two voltages from the reference, and nobody sees where its current comes from. One of: terminals, fixed. |
| `highest_output` | 12.0 | V | Upper limit of the output, only for a fixed supply |
| `lowest_output` | -12.0 | V | Lower limit of the output, only for a fixed supply |

*Source:* B. Baker, Operational Amplifier Macromodels: A Comparison, Burr-Brown AB-046 (1993): gain stage with resistor, capacitor and clamping diodes, output current from the supplies. Texas Instruments SLYT383: gain-bandwidth product. J. Miller, SLVA417, equation 1: two outputs

#### Transconductance amplifier

`TransconductanceAmplifier`. Turns the voltage between its inputs into a current out of its output. The voltage of the output stays between the rails. The current itself has no limit. If the supply is an ideal source, mark it as steady.

**Terminals:** in_p, in_n, out, p, n

**Measured:** `input_voltage` (Voltage from in_p to in_n), `current` (Current out of the terminal out)

| Setting | Default | Unit | |
|---|---|---|---|
| `transconductance` | 0.001 | S | Current out of the output per voltage from in_p to in_n |
| `input_resistance` | 1.0e7 | Ω | Resistance between the inputs |
| `output_resistance` | 1.0e6 | Ω | Resistance from the output to the reference, 0 for none |
| `supply` | terminals |  | Terminals: the rails p and n are terminals, and the output current comes from them. Fixed: the output stays between two voltages from the reference, and nobody sees where its current comes from. One of: terminals, fixed. |
| `highest_output` | 12.0 | V | Upper limit of the output, only for a fixed supply |
| `lowest_output` | -12.0 | V | Lower limit of the output, only for a fixed supply |

*Source:* Texas Instruments, LM13700 Dual Operational Transconductance Amplifiers, data sheet, equation 3: small input voltages

#### Push-pull output

`PushPullOutput`. Two transistors that take turns: one draws the output current from the rail p, the other leads it to the rail n. The output follows the input, less the base voltage. For small inputs neither conducts, which is the crossover distortion of such a stage.

**Terminals:** in, out, p, n

**Measured:** `current` (Current out of the terminal out)

| Setting | Default | Unit | |
|---|---|---|---|
| `base_voltage` | 0.6 | V | Voltage between base and emitter from which a transistor conducts |
| `current_gain` | 100.0 |  | Collector current per base current |
| `base_resistance` | 10.0 | Ω | Resistance between the input and both bases, may be 0 |

*Source:* S. Palermo, ECEN326 Electronic Circuits, lecture 8: Output Stages and Power Amplifiers, Texas A&M University

#### Multiplier

`AnalogMultiplier`. Its output is the voltage from x_p to x_n times that from y_p to y_n, divided by a fixed voltage. Both may have either sign, and the output stays between the rails. Offset and errors of the scale are left out. If the supply is an ideal source, mark it as steady.

**Terminals:** x_p, x_n, y_p, y_n, out, p, n

**Measured:** `x_voltage` (Voltage from x_p to x_n), `y_voltage` (Voltage from y_p to y_n), `current` (Current out of the terminal out)

| Setting | Default | Unit | |
|---|---|---|---|
| `scale_voltage` | 10.0 | V | The output is the product of both input voltages divided by this |
| `bandwidth` | 1.0e6 | Hz | Frequency at which the output has fallen by 3 dB. 0: the output follows at once, and then it may not act back on the inputs without a capacitor or a coil in between |
| `input_resistance` | 1.0e7 | Ω | Resistance between the inputs |
| `output_resistance` | 10.0 | Ω | Resistance in series with the output, may be 0 |
| `supply` | terminals |  | Terminals: the rails p and n are terminals, and the output current comes from them. Fixed: the output stays between two voltages from the reference, and nobody sees where its current comes from. One of: terminals, fixed. |
| `highest_output` | 12.0 | V | Upper limit of the output, only for a fixed supply |
| `lowest_output` | -12.0 | V | Lower limit of the output, only for a fixed supply |

*Source:* Texas Instruments, MPY634 Wide Bandwidth Precision Analog Multiplier, SBFS017: transfer function

### Logic

#### Comparator

`Comparator`. Its output is high while the voltage from in_p to in_n is above the threshold. In between the two thresholds of a hysteresis it keeps its state.

**Terminals:** in_p, in_n, out, p, n

**Measured:** `difference` (Voltage from in_p to in_n), `current` (Current out of the terminal out)

| Setting | Default | Unit | |
|---|---|---|---|
| `threshold` | 0.0 | V | Voltage from in_p to in_n at which the output changes |
| `hysteresis` | 0.0 | V | How much higher the voltage for rising is than that for falling |
| `delay` | 1.0e-7 | s | From a change of the inputs to the output. A change that is taken back within this time does not reach the output |
| `output` | push-pull |  | Push-pull: joined to p or to n. Open collector: joined to n or to nothing, so it needs a resistor to a supply. One of: push-pull, open collector. |
| `output_resistance` | 50.0 | Ω | Resistance between the output and the rail to which it is joined |
| `input_resistance` | 1.0e7 | Ω | Resistance between the inputs |

*Source:* Definition: a decision with two thresholds, a delay and a switch at the output

#### Logic gate

`LogicGate`. A gate with voltages at its terminals. Its inputs are compared with parts of the supply between p and n, and its output is joined to one of the rails through a resistance. With two different levels an inverter or a buffer is a Schmitt trigger.

**Terminals:** in1, in2, out, p, n

**Measured:** `inputs` (Voltage of each input from the rail n), `supply` (Voltage from p to n), `current` (Current out of the terminal out)

| Setting | Default | Unit | |
|---|---|---|---|
| `operation` | NAND |  | When the output is high. XOR: for an odd number of high inputs. One of: AND, NAND, OR, NOR, XOR, XNOR, NOT, buffer. |
| `inputs` | 2 |  | Number of inputs, 1 for NOT and buffer |
| `high_level` | 0.5 |  | Voltage above which an input counts as high, as a part of the supply |
| `low_level` | 0.5 |  | Voltage below which it counts as low. In between it keeps its level: a Schmitt trigger |
| `delay` | 1.0e-8 | s | From a change of the inputs to the output. A change that is taken back within this time does not reach the output |
| `output_resistance` | 100.0 | Ω | Resistance between the output and the rail to which it is joined |
| `input_capacitance` | 1.0e-11 | F | Capacitance from each input to the rail n, 0 for none |
| `input_resistance` | 0.0 | Ω | Resistance from each input to the rail n, 0 for none |

*Source:* onsemi, AND9983: CMOS inverters with a threshold at half of the supply and a propagation delay, Schmitt triggers with two thresholds

#### Latch or flip-flop

`LogicMemory`. Keeps one bit. Its terminals are q and its opposite q_not, and two inputs: s and r, d and enable, or d and clock. It begins at 0. If both inputs of an SR latch are high, both outputs are low, and it is reset if both fall at once.

**Terminals:** d, clock, q, q_not, p, n

**Measured:** `inputs` (Voltage of each input from the rail n), `supply` (Voltage from p to n), `current` (Current out of q and q_not)

| Setting | Default | Unit | |
|---|---|---|---|
| `kind` | D flip-flop |  | SR latch: the first input sets, the second resets. D latch: follows the first input while the second is high. D flip-flop: takes the first input when the second rises. One of: SR latch, D latch, D flip-flop. |
| `high_level` | 0.5 |  | Voltage above which an input counts as high, as a part of the supply |
| `low_level` | 0.5 |  | Voltage below which it counts as low. In between it keeps its level: a Schmitt trigger |
| `delay` | 1.0e-8 | s | From a change of the inputs to the output. A change that is taken back within this time does not reach the output |
| `output_resistance` | 100.0 | Ω | Resistance between the output and the rail to which it is joined |
| `input_capacitance` | 1.0e-11 | F | Capacitance from each input to the rail n, 0 for none |
| `input_resistance` | 0.0 | Ω | Resistance from each input to the rail n, 0 for none |

*Source:* A. Stoytchev, CprE 281 Digital Logic, lecture 25: D Flip-Flops, Iowa State University: latch from NOR gates, gated D latch, flip-flop with a positive edge

#### Timer

`ThresholdTimer`. The output goes high when the trigger falls below one third of the supply, and low when the threshold rises above two thirds. While it is low, the terminal discharge is joined to n. The terminal control has the upper threshold, and the lower one is half of it. Join reset to p if it is not used, and mark an unused control or discharge as an open end.

**Terminals:** trigger, threshold, control, reset, discharge, out, p, n

**Measured:** `trigger_voltage` (Voltage from trigger to n), `threshold_voltage` (Voltage from threshold to n), `control_voltage` (Voltage from control to n), `reset_voltage` (Voltage from reset to n), `current` (Current out of the terminal out), `discharge_current` (Current into the terminal discharge)

| Setting | Default | Unit | |
|---|---|---|---|
| `divider_resistance` | 5000.0 | Ω | Each of the three equal resistors in series between p and n that make the thresholds |
| `reset_level` | 0.7 | V | Below this voltage from n the terminal reset holds the output low |
| `delay` | 1.0e-7 | s | From a change of the inputs to the output. A change that is taken back within this time does not reach the output |
| `output_resistance` | 10.0 | Ω | Resistance between the output and the rail to which it is joined |
| `discharge_resistance` | 10.0 | Ω | Resistance from the terminal discharge to n while the output is low |

*Source:* Texas Instruments, xx555 Precision Timers, SLFS022: table 6-1 for the function, equations 1 to 4 for the oscillator

### Sources

#### Voltage-controlled oscillator

`VoltageControlledOscillator`. Its frequency is a straight line of the voltage at its input, between two limits. The phase never jumps, so a change of the voltage only changes how fast the wave goes on. The supply is left out.

**Terminals:** in, out, n

**Measured:** `control_voltage` (Voltage from in to n), `current` (Current out of the terminal out)

| Setting | Default | Unit | |
|---|---|---|---|
| `shape` | sine |  | Shape of the wave. One of: sine, square, triangle. |
| `center_frequency` | 10000.0 | Hz | Frequency while the voltage at the input is 0 |
| `sensitivity` | 1000.0 | Hz/V | Change of the frequency per volt at the input |
| `lowest_frequency` | 0.0 | Hz | The frequency does not fall below this |
| `highest_frequency` | 100000.0 | Hz | The frequency does not rise above this |
| `amplitude` | 1.0 | V | Height of the wave above its middle |
| `offset` | 0.0 | V | Middle of the wave |
| `input_resistance` | 1.0e6 | Ω | Resistance from in to n |
| `output_resistance` | 50.0 | Ω | Resistance in series with the output |

*Source:* M. Perrott, 6.976 High Speed Communication Circuits and Systems, lecture 11, MIT OpenCourseWare: frequency in proportion to the voltage, phase as its integral

### Passive parts

#### Crystal

`Crystal`. A quartz crystal as a resistor, a coil and a capacitor in series, with a capacitor beside them. It swings for as many periods as its quality says, so a run needs many steps. Other resonances and the influence of temperature are left out.

**Terminals:** a, b

**Measured:** `voltage` (Voltage from a to b), `current` (Current from a to b, also that of the parallel capacitance), `motion_current` (Current of the coil, the motion of the quartz)

| Setting | Default | Unit | |
|---|---|---|---|
| `series_frequency` | 1.0e6 | Hz | Frequency of the series resonance. It gives the inductance, L = 1 / ((2π f)² C) |
| `resistance` | 100.0 | Ω | Resistance at the series resonance, for the losses of the motion |
| `series_capacitance` | 1.0e-14 | F | Capacitance in series with the inductance, often some thousandths of a picofarad |
| `parallel_capacitance` | 5.0e-12 | F | Capacitance of the electrodes and the case, across the terminals |

*Source:* Texas Instruments, SZZA043: Use of the CMOS Unbuffered Inverter in Oscillator Circuits, figure 2

#### Resistor with temperature

`TemperatureResistor`. A resistor whose value depends on a temperature that is given as a setting, by a linear and a quadratic coefficient.

**Terminals:** p, n

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 1000.0 | Ω | Resistance at the nominal temperature |
| `linear_coefficient` | 0.0 | 1/K | Relative change of the resistance per kelvin |
| `quadratic_coefficient` | 0.0 | 1/K² | The same with the square of the difference |
| `temperature` | 300.15 | K | Temperature of the resistor. It stays the same during a run |
| `nominal_temperature` | 300.15 | K | Temperature at which the resistance was measured |

*Source:* ngspice User's Manual, section 3.3.3, equation 14: R = R₀ (1 + a (T − T₀) + b (T − T₀)²)

#### Network from S-parameters

`ScatteringNetwork`. A linear network with several ports, such as a filter, a plug or a board, given by a sum of poles that was fitted to its S-parameters. A fit that gives energy at some frequency is refused. The energy that it stores is counted as heat. The example is two resistors of 30 Ω with a capacitor of 25 µF between them.

**Terminals:** p1, n1, p2, n2

**Measured:** `voltage` (Voltage of each port from p to n), `current` (Current into the terminal p of each port)

| Setting | Default | Unit | |
|---|---|---|---|
| `ports` | 2 |  | Number of ports |
| `reference_resistance` | 50.0 | Ω | Resistance to which the S-parameters refer, the same for all ports |
| `poles_real` | -1000.0 | 1/s | Real part of each pole, below 0 |
| `poles_imaginary` | 0.0 | rad/s | Imaginary part of each pole. Of a pair only the one above 0 is given, and it stands for both |
| `residues_real` | table | 1/s | Real part of the residues, a row for each pole. The columns are S11, S12 and so on, then S21, S22 and so on |
| `residues_imaginary` | table | 1/s | Imaginary part of the residues, in the same order |
| `direct` | table |  | The S-parameters at very high frequencies, a row and a column for each port |

*Source:* B. Gustavsen, A. Semlyen, Fast Passivity Assessment for S-Parameter Rational Models Via a Half-Size Test Matrix, IEEE Transactions on Microwave Theory and Techniques 56 (2008) 12: poles and residues, and the frequencies at which a fit begins to give energy

### Light

#### Light-emitting diode

`LightEmittingDiode`. A diode with a forward voltage and a resistance, whose light is in proportion to its current. It needs a resistor in series. That the light rises more slowly at large currents and when warm is left out.

**Terminals:** anode, cathode

**Measured:** `voltage` (Voltage from anode to cathode), `current` (Current from anode to cathode)

| Setting | Default | Unit | |
|---|---|---|---|
| `forward_voltage` | 1.8 | V | Voltage from which the diode conducts |
| `resistance` | 10.0 | Ω | How much the voltage rises with the current from there, may be 0 |
| `light_per_current` | 0.5 | W/A | Power of the light per current |

*Source:* Lumileds, AB20-3 Electrical Design Considerations: linear forward voltage model, light roughly in proportion to the current

#### Photodiode

`Photodiode`. Light sets a current free that flows from cathode to anode. Without a voltage it works as a small solar cell, with a voltage backwards as a sensor whose current is in proportion to the light.

**Terminals:** anode, cathode

**Measured:** `voltage` (Voltage from anode to cathode), `current` (Current into the anode: negative while light drives it)

| Setting | Default | Unit | |
|---|---|---|---|
| `current_per_light` | 0.5 | A/W | Current per power of the light, called responsivity |
| `forward_voltage` | 0.5 | V | Voltage from which the diode conducts. Without a load the light can hardly raise it further |
| `junction_resistance` | 1.0 | Ω | How much the voltage of the junction rises with its current from there. With 0 and a capacitance, a simulator has to meet the forward voltage exactly |
| `shunt_resistance` | 1.0e8 | Ω | Resistance beside the diode. With a voltage backwards it gives the current in the dark |
| `series_resistance` | 10.0 | Ω | Resistance of the contacts, may be 0 |
| `capacitance` | 0.0 | F | Capacitance of the junction, 0 for none. A usual one has some picofarads and needs steps of nanoseconds, so give it only where the speed matters. That it falls with the voltage is left out |

*Source:* OSI Optoelectronics, Photodiode Characteristics and Applications: equivalent circuit in figure 3, responsivity

#### Optocoupler

`Optocoupler`. Carries a signal between two circuits that are not joined. The current of the transistor follows that of the diode, until the circuit around it allows no more. The transistor blocks a voltage backwards. The capacitance between both sides is left out.

**Terminals:** anode, cathode, collector, emitter

**Measured:** `diode_current` (Current from anode to cathode), `voltage` (Voltage from collector to emitter), `current` (Current into the collector)

| Setting | Default | Unit | |
|---|---|---|---|
| `transfer_ratio` | 1.0 |  | Current of the collector per current of the diode, while the transistor is not saturated |
| `forward_voltage` | 1.2 | V | Voltage from which the diode conducts |
| `resistance` | 5.0 | Ω | How much the voltage of the diode rises with its current, may be 0 |
| `saturation_voltage` | 0.2 | V | Lowest voltage from collector to emitter while the transistor conducts |
| `dark_resistance` | 1.0e8 | Ω | Resistance beside the transistor. It gives the current of the collector in the dark |
| `time_constant` | 5.0e-6 | s | Time constant with which the transistor follows the light, 0 for none |

*Source:* Vishay, Application Note 02, Optocouplers and Solid-State Relays: current transfer ratio. The time constant is a simplification of ours

### Valves

#### Thyristor with gate

`GateThyristor`. Blocks until a current into its gate fires it, and then conducts from anode to cathode without the gate, until its current is too small. The gate behaves like a diode to the cathode. Firing by a steep or a high voltage, the recovery time and the influence of the temperature are left out.

**Terminals:** anode, cathode, gate

**Measured:** `voltage` (Voltage from anode to cathode), `gate_current` (Current of the gate, without that of the resistor beside it), `current` (Current from anode to cathode, without that of the capacitor beside)

| Setting | Default | Unit | |
|---|---|---|---|
| `trigger_current` | 0.02 | A | Current of the gate that fires the thyristor, without that of the resistor beside it |
| `gate_voltage` | 0.8 | V | Voltage from which the gate takes a current |
| `gate_resistance` | 10.0 | Ω | Resistance of the gate above this voltage, may be 0 |
| `gate_shunt` | 1000.0 | Ω | Resistor from the gate to the cathode, beside the rest of the gate |
| `forward_voltage` | 1.0 | V | Voltage from anode to cathode from which it conducts |
| `resistance` | 0.01 | Ω | Resistance while it conducts, may be 0 |
| `holding_current` | 0.0 | A | Below this current it blocks. The rest of the current ends at once, so a coil in series then needs another path, such as the capacitor beside the thyristor. 0: it conducts until the current is zero |
| `latching_current` | 0.0 | A | Current that has to be reached before the gate current ends, or the thyristor blocks again. Not below the holding current |
| `snubber_capacitance` | 0.0 | F | Capacitor beside each valve, in series with a resistor, 0 for none |
| `snubber_resistance` | 10.0 | Ω | Resistor in series with the capacitor beside a valve |

*Source:* STMicroelectronics, AN302 Thyristors and TRIACs: holding current. Idealized valves as for the other valves
