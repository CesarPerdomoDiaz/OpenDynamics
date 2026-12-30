# Blocks of ElectricalBlocks

Written by `docs/make_library.jl` from the package itself. 86 blocks so far. Inputs and outputs are shown for the default settings; some settings add more. How to use one: `BridgeModulator(frequency = 20e3)` makes it, and the [interface](../../docs/design/005-library-interface.md) says what a simulator does with it.

| Library | Blocks |
|---|---|
| [Circuits](#circuits) | [Resistor](#resistor), [Capacitor](#capacitor), [Inductor](#inductor), [Coupled inductors](#coupled-inductors), [Ideal transformer](#ideal-transformer), [Voltage source](#voltage-source), [Current source](#current-source), [Ideal switch](#ideal-switch), [Ideal diode](#ideal-diode), [Ideal thyristor](#ideal-thyristor), [Open end](#open-end), [Circuit](#circuit) |
| [Signals and control](#signals-and-control) | [Pulse-width modulator](#pulse-width-modulator), [Bridge modulator](#bridge-modulator), [Modulator for modules in series](#modulator-for-modules-in-series), [Modulation wave](#modulation-wave), [Thyristor pulses](#thyristor-pulses), [Clarke transform](#clarke-transform), [Park transform](#park-transform), [Rotation of axes](#rotation-of-axes), [Symmetrical components](#symmetrical-components), [Transform for five and six phases](#transform-for-five-and-six-phases), [Moving average](#moving-average), [RMS value](#rms-value), [Harmonics](#harmonics), [Total harmonic distortion](#total-harmonic-distortion), [Power over a period](#power-over-a-period), [Power of the instant](#power-of-the-instant), [Sequences of three phases](#sequences-of-three-phases), [Phase-locked loop](#phase-locked-loop) |
| [Machines and drives](#machines-and-drives) | [Shaft](#shaft), [Induction machine](#induction-machine), [Permanent-magnet machine](#permanent-magnet-machine), [Synchronous reluctance machine](#synchronous-reluctance-machine), [Machine with magnets and field winding](#machine-with-magnets-and-field-winding), [Brushless DC machine](#brushless-dc-machine), [Machine measurement](#machine-measurement), [Slip measurement](#slip-measurement), [Current controller](#current-controller), [Voltage limiter](#voltage-limiter), [Current references](#current-references), [Speed controller](#speed-controller), [Control of a synchronous machine](#control-of-a-synchronous-machine), [Torque estimator](#torque-estimator), [Rotor flux observer](#rotor-flux-observer), [Control of an induction machine](#control-of-an-induction-machine), [Voltage and frequency control](#voltage-and-frequency-control), [Six-step commutation](#six-step-commutation), [Hysteresis current control](#hysteresis-current-control) |
| [Power stations and grids](#power-stations-and-grids) | [Lead-lag](#lead-lag), [Washout](#washout), [Limited integrator](#limited-integrator), [Value gate](#value-gate), [Exciter saturation](#exciter-saturation), [Exciter with DC machine](#exciter-with-dc-machine), [Exciter with DC machine and PID regulator](#exciter-with-dc-machine-and-pid-regulator), [Exciter with alternator and diodes](#exciter-with-alternator-and-diodes), [Exciter with alternator and PID regulator](#exciter-with-alternator-and-pid-regulator), [Exciter with alternator and regulator of its field current](#exciter-with-alternator-and-regulator-of-its-field-current), [Static exciter](#static-exciter), [Static exciter with two regulators](#static-exciter-with-two-regulators), [Static exciter with three paths](#static-exciter-with-three-paths), [Static exciter with limiter of the field current](#static-exciter-with-limiter-of-the-field-current), [Static exciter with regulator of the field current](#static-exciter-with-regulator-of-the-field-current), [Stabiliser with one input](#stabiliser-with-one-input), [Stabiliser with two inputs](#stabiliser-with-two-inputs), [Governor with droop](#governor-with-droop), [Governor and steam turbine](#governor-and-steam-turbine), [Governor and water turbine](#governor-and-water-turbine), [Load controller](#load-controller) |
| [Power electronics](#power-electronics) | [IGBT, MOSFET or GTO](#igbt-mosfet-or-gto), [Half bridge](#half-bridge), [Full bridge](#full-bridge), [Asymmetric half bridge](#asymmetric-half-bridge), [Chopper for one quadrant](#chopper-for-one-quadrant), [DC converter](#dc-converter), [Switch with positions](#switch-with-positions), [Gates of a position](#gates-of-a-position), [Circuit breaker](#circuit-breaker), [Fault](#fault), [Line or cable](#line-or-cable), [Pair of coupled lines](#pair-of-coupled-lines), [Transformer](#transformer), [Transformer with taps](#transformer-with-taps), [Gate driver](#gate-driver), [Programmed signal](#programmed-signal) |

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

`PowerMeasurement`. Active power with all harmonics, reactive power of the fundamental, positive if the current lags, and apparent power from the RMS values of all phases together. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial".

**Inputs:** `voltage` (3) in V, `current` (3) in A

**Outputs:** `active` in W, `reactive` in var, `apparent` in VA, `power_factor`, `ready`

| Setting | Default | Unit | |
|---|---|---|---|
| `phases` | 3 |  | How many voltages and currents there are. The results are those of all together |
| `frequency` | 50.0 | Hz | One period of it is the window. With "frequency_input" the usual frequency: the input counts from a tenth to ten times this value |
| `frequency_input` | false |  | The frequency comes from an input, for example from a phase-locked loop |
| `parts` | 4 |  | How often in a period the results are renewed |
| `initial` | 0.0 |  | What all outputs show until the first full period has passed. Until then the output "ready" is 0 |

*Source:* IEEE Std 1459-2010, Definitions for the Measurement of Electric Power Quantities; the apparent power is the effective one for three wires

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

`InductionMachine`. An asynchronous machine with a cage or a wound rotor. Its main flux can saturate. Iron loss and the crowding of the current in deep rotor bars are left out.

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

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on symmetrical induction machines. Saturation: the main flux keeps the direction of the magnetising current and follows its no-load curve

#### Permanent-magnet machine

`PermanentMagnetMachine`. A synchronous machine with magnets in the rotor and sinusoidal flux. Different inductances in d and q describe buried magnets. Saturation and iron loss are left out.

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

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on permanent-magnet AC machines

#### Synchronous reluctance machine

`SynchronousReluctanceMachine`. A synchronous machine without magnets or a winding in the rotor. Its torque comes from the difference between the inductances in d and q. Saturation, which matters in real ones, is left out.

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

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on synchronous machines, without the windings of the rotor

#### Machine with magnets and field winding

`HybridExcitationMachine`. A synchronous machine whose field winding strengthens or weakens the flux of its magnets. All quantities of the field winding are its own, not referred to the stator. Saturation and iron loss are left out.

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

*Source:* P. C. Krause, O. Wasynczuk, S. D. Sudhoff, S. Pekarek, Analysis of Electric Machinery and Drive Systems, chapter on synchronous machines, with a field winding and a constant flux of the magnets added in d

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

*Source:* L. Harnefors, H.-P. Nee, Model-Based Current Control of AC Machines Using the Internal Model Control Method, IEEE Transactions on Industry Applications 34 (1998), pages 133-141, here with the exact sampled model of a winding. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739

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

*Source:* S. Morimoto, Y. Takeda, T. Hirasa, K. Taniguchi, Expansion of Operating Limits for Permanent Magnet Motor by Current Vector Control Considering Inverter Capacity, IEEE Transactions on Industry Applications 26 (1990), pages 866-871. The points are calculated exactly at each sample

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

*Source:* K. J. Åström, B. Wittenmark, Computer-Controlled Systems, on digital PID controllers. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739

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

*Source:* S. Morimoto, Y. Takeda, T. Hirasa, K. Taniguchi, Expansion of Operating Limits for Permanent Magnet Motor by Current Vector Control Considering Inverter Capacity, IEEE Transactions on Industry Applications 26 (1990), pages 866-871. L. Harnefors, H.-P. Nee, Model-Based Current Control of AC Machines Using the Internal Model Control Method, IEEE Transactions on Industry Applications 34 (1998), pages 133-141, here with the exact sampled model of a winding. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739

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

*Source:* D. W. Novotny, T. A. Lipo, Vector Control and Dynamics of AC Drives, chapters on field orientation. L. Harnefors, H.-P. Nee, Model-Based Current Control of AC Machines Using the Internal Model Control Method, IEEE Transactions on Industry Applications 34 (1998), pages 133-141, here with the exact sampled model of a winding. Limits: R. Hanus, M. Kinnaert, J.-L. Henrotte, Conditioning Technique, a General Anti-windup and Bumpless Transfer Method, Automatica 23 (1987), pages 729-739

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

*Source:* P. Kundur, Power System Stability and Control, chapter 8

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

*Source:* P. Kundur, Power System Stability and Control, chapter 8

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

*Source:* P. Kundur, Power System Stability and Control, chapter 8

#### Value gate

`ValueGate`. Passes the highest or the lowest of several values. Limiters use it to take over from a regulator.

**Inputs:** `in1`, `in2`

**Outputs:** `out`

| Setting | Default | Unit | |
|---|---|---|---|
| `inputs` | 2 |  | Number of inputs |
| `takes` | highest |  | Which value goes on. One of: highest, lowest. |

*Source:* P. Kundur, Power System Stability and Control, chapter 8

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

*Source:* P. W. Sauer, M. A. Pai, Power System Dynamics and Stability, chapter 4, and the documentation of the open programs PowerSimulationsDynamics.jl and GridKit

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

`ACExciter`. An alternator feeds the field through diodes, often without brushes. Its field current is the damping feedback. In its form of 2016 it is an exciter of type AC1C, which also limits voltage and current of the exciter's field; in that of 1981 one of type AC1.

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
| `feedback_gain` | 0.03 | pu | Gain of the damping feedback, K_F |
| `feedback_time` | 1.0 | s | Time of the damping feedback, T_F |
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

*Source:* P. Kundur, Power System Stability and Control, chapter 12, and the documentation of the open programs GridKit and PowerSimulationsDynamics.jl

#### Stabiliser with two inputs

`DualStabiliser`. Finds the change of speed from speed and electrical power together. So it neither sees the twisting of the shaft nor reacts to a change of the turbine power. A stabiliser of type PSS2C, after the description in its source; with three stages and without the switch it is one of type PSS2B.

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
| `leads` | 0.2, 0.2, 0.0, 0.0 | s | Leads of the four stages |
| `lags` | 0.02, 0.02, 0.0, 0.0 | s | Lags of the four stages. A stage without times does nothing |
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

*Source:* Documentation of the open programs PowerSimulationsDynamics.jl and GridKit; P. Kundur, Power System Stability and Control, chapter 9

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

*Source:* IEEE Committee Report, Dynamic Models for Steam and Hydro Turbines in Power System Studies, IEEE Transactions PAS-92, 1973, as shown in T. J. Overbye, open lectures of ECEN 667, Texas A&M University, 2021, lecture 13; P. Kundur, Power System Stability and Control, chapter 9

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


## Power electronics

### Valves

#### IGBT, MOSFET or GTO

`GatedValve`. A valve that its gate turns on and off. It conducts while the gate is on, so the gate of a GTO stays on as long as it should conduct. All of it is lossless until a voltage or a resistance is set.

**Terminals:** p, n

**Inputs:** `gate`

**Measured:** `voltage`, `current`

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

**Measured:** `voltage`, `current`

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

**Measured:** `voltage`, `current`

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

**Measured:** `voltage`, `current`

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

**Measured:** `voltage`, `current`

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

**Measured:** `output_voltage`, `coil_current`, `capacitor_voltage`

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

### Switches

#### Switch with positions

`PositionSwitch`. Joins the common terminal of each pole to one of its contacts, or to none. The poles are called a, b, c and so on, and the contacts of pole a are a1, a2 and so on. There is one gate for each position, and the block "Gates of a position" makes them from a number.

**Terminals:** a, a1, a2

**Inputs:** `gates` (2)

**Measured:** `voltage_a1`, `voltage_a2`, `current_a1`, `current_a2`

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

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.0 | Ω | Resistance while it is closed, may be 0 |

*Source:* A. Greenwood, Electrical Transients in Power Systems: interruption of the current at its zero

#### Fault

`Fault`. Joins two points through a resistance while its gate is on. For a fault to earth, connect b to the reference.

**Terminals:** a, b

**Inputs:** `gate`

**Measured:** `voltage`, `current`

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.01 | Ω | Resistance of the fault, may be 0 |
| `clears` | at zero |  | When the fault ends after its gate has gone off: when its current passes zero, as an arc does, or at once. At once needs another path for the current of any coil. One of: at zero, at once. |

*Source:* J. J. Grainger, W. D. Stevenson, Power System Analysis: a fault through an impedance

### Lines

#### Line or cable

`SectionedLine`. A line for one phase, or a cable for direct current, from a to b with the return n. Resistance and inductance are those of both conductors together. It is made of sections and good for frequencies at which a section is much shorter than a wave.

**Terminals:** a, b, n

**Measured:** `voltage_a`, `voltage_b`, `current_a`, `current_b`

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

**Measured:** `voltage_a1`, `voltage_b1`, `voltage_a2`, `voltage_b2`, `current_a1`, `current_b1`, `current_a2`, `current_b2`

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

### Transformers

#### Transformer

`SinglePhaseTransformer`. Two to six windings on one core. Winding k lies between pk and nk, and all p have the same polarity. Currents count into the p terminals. The core does not saturate.

**Terminals:** p1, n1, p2, n2

**Measured:** `current1`, `current2`, `core_voltage`, `magnetising_current`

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

**Measured:** `current1`, `current2`, `core_voltage`, `magnetising_current`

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
