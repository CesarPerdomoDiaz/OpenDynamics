# Blocks of ElectricalBlocks

Written by `docs/make_library.jl` from the package itself. 44 blocks so far. Inputs and outputs are shown for the default settings; some settings add more. How to use one: `BridgeModulator(frequency = 20e3)` makes it, and the [interface](../../docs/design/005-library-interface.md) says what a simulator does with it.

| Library | Blocks |
|---|---|
| [Circuits](#circuits) | [Resistor](#resistor), [Capacitor](#capacitor), [Inductor](#inductor), [Coupled inductors](#coupled-inductors), [Ideal transformer](#ideal-transformer), [Voltage source](#voltage-source), [Current source](#current-source), [Ideal switch](#ideal-switch), [Ideal diode](#ideal-diode), [Ideal thyristor](#ideal-thyristor), [Open end](#open-end), [Circuit](#circuit) |
| [Signals and control](#signals-and-control) | [Pulse-width modulator](#pulse-width-modulator), [Bridge modulator](#bridge-modulator), [Modulator for modules in series](#modulator-for-modules-in-series), [Modulation wave](#modulation-wave), [Thyristor pulses](#thyristor-pulses), [Clarke transform](#clarke-transform), [Park transform](#park-transform), [Rotation of axes](#rotation-of-axes), [Symmetrical components](#symmetrical-components), [Transform for five and six phases](#transform-for-five-and-six-phases) |
| [Machines and drives](#machines-and-drives) | [Shaft](#shaft), [Induction machine](#induction-machine), [Permanent-magnet machine](#permanent-magnet-machine), [Synchronous reluctance machine](#synchronous-reluctance-machine), [Machine with magnets and field winding](#machine-with-magnets-and-field-winding), [Brushless DC machine](#brushless-dc-machine), [Machine measurement](#machine-measurement), [Slip measurement](#slip-measurement) |
| [Power stations and grids](#power-stations-and-grids) | [Lead-lag](#lead-lag), [Washout](#washout), [Limited integrator](#limited-integrator), [Value gate](#value-gate), [Exciter saturation](#exciter-saturation), [Exciter with DC machine](#exciter-with-dc-machine), [Exciter with DC machine and PID regulator](#exciter-with-dc-machine-and-pid-regulator), [Exciter with alternator and diodes](#exciter-with-alternator-and-diodes), [Static exciter](#static-exciter), [Static exciter with two regulators](#static-exciter-with-two-regulators), [Stabiliser with one input](#stabiliser-with-one-input), [Governor with droop](#governor-with-droop), [Governor and steam turbine](#governor-and-steam-turbine), [Governor and water turbine](#governor-and-water-turbine) |

## Circuits

### Passive parts

#### Resistor

`Resistor`. Voltage and current are proportional.

**Terminals:** p, n

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 10.0 | Ω | Voltage per current |

*Source:* Ohm's law, v = R·i

#### Capacitor

`Capacitor`. Stores charge. Its voltage cannot jump.

**Terminals:** p, n

| Setting | Default | Unit | |
|---|---|---|---|
| `capacitance` | 0.0001 | F | Charge per voltage |
| `start_voltage` | 0.0 | V | Voltage at the start |

*Source:* i = C·dv/dt

#### Inductor

`Inductor`. Stores magnetic flux. Its current cannot jump, so it needs a path at any time.

**Terminals:** a, b

| Setting | Default | Unit | |
|---|---|---|---|
| `inductance` | 0.001 | H | Flux per current |
| `start_current` | 0.0 | A | Current from a to b at the start |

*Source:* v = L·di/dt

#### Coupled inductors

`CoupledInductors`. Two windings that share a part of their flux. The dots are at a1 and a2.

**Terminals:** a1, b1, a2, b2

| Setting | Default | Unit | |
|---|---|---|---|
| `inductance1` | 0.001 | H | Inductance of the first winding alone |
| `inductance2` | 0.001 | H | Inductance of the second winding alone |
| `coupling` | 0.95 |  | Share of the flux that both have, below 1. For 1, put an ideal transformer beside an inductor |
| `start_current1` | 0.0 | A | Current from a1 to b1 at the start |
| `start_current2` | 0.0 | A | Current from a2 to b2 at the start |

*Source:* v1 = L1·di1/dt + M·di2/dt and v2 = M·di1/dt + L2·di2/dt with M = k·√(L1·L2)

#### Ideal transformer

`IdealTransformer`. Changes voltage and current by a fixed ratio, without losses and without any magnetizing current. Beside an inductor it becomes a real one.

**Terminals:** p1, n1, p2, n2

| Setting | Default | Unit | |
|---|---|---|---|
| `ratio` | 1.0 |  | Voltage between p1 and n1 per voltage between p2 and n2 |

*Source:* v1 = n·v2 and i2 = −n·i1

### Sources

#### Voltage source

`VoltageSource`. The voltage from p to n is the input, whatever the current.

**Terminals:** p, n

**Inputs:** `voltage` in V

| Setting | Default | Unit | |
|---|---|---|---|
| `steady` | false |  | The input changes only in steps. Only then may the source be joined directly to a capacitor (voltage) or an inductor (current) |

*Source:* v = u

#### Current source

`CurrentSource`. The current from p through the source to n is the input, whatever the voltage.

**Terminals:** p, n

**Inputs:** `current` in A

| Setting | Default | Unit | |
|---|---|---|---|
| `steady` | false |  | The input changes only in steps. Only then may the source be joined directly to a capacitor (voltage) or an inductor (current) |

*Source:* i = u

### Valves

#### Ideal switch

`IdealSwitch`. Conducts in both directions while its gate is on and is open otherwise.

**Terminals:** a, b

**Inputs:** `gate`

| Setting | Default | Unit | |
|---|---|---|---|
| `resistance` | 0.0 | Ω | Resistance while it conducts, may be 0 |

*Source:* Mohan, Undeland, Robbins, Power Electronics, chapter 2: idealized valves

#### Ideal diode

`IdealDiode`. Conducts from anode to cathode and blocks the other way.

**Terminals:** anode, cathode

| Setting | Default | Unit | |
|---|---|---|---|
| `forward_voltage` | 0.0 | V | Voltage from which it conducts |
| `resistance` | 0.0 | Ω | Resistance while it conducts, may be 0 |

*Source:* Mohan, Undeland, Robbins, Power Electronics, chapter 2: idealized valves

#### Ideal thyristor

`IdealThyristor`. Conducts from anode to cathode once its gate was on, until its current ends.

**Terminals:** anode, cathode

**Inputs:** `gate`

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
| `alignment` | center |  | Where in the period the pulse lies. One of: center, start, end. |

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
| `resistance` | 1.0 | Ohm | Resistance of one phase of the stator |
| `rotor_resistance` | 0.8 | Ohm | Resistance of one phase of the rotor, referred to the stator |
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
| `resistance` | 0.05 | Ohm | Resistance of one phase of the stator |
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
| `resistance` | 0.5 | Ohm | Resistance of one phase of the stator |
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
| `resistance` | 0.05 | Ohm | Resistance of one phase of the stator |
| `inductance_d` | 0.0006 | H | Inductance in the d axis |
| `inductance_q` | 0.0008 | H | Inductance in the q axis |
| `zero_inductance` | 0.0002 | H | Inductance for a current that is the same in all phases. It counts with a neutral or in delta |
| `magnet_flux` | 0.06 | V*s | Flux linkage of one phase with the magnets, largest value |
| `mutual_inductance` | 0.005 | H | Flux linkage of one phase per ampere in the field winding, largest value |
| `field_resistance` | 5.0 | Ohm | Resistance of the field winding |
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
| `resistance` | 0.2 | Ohm | Resistance of one phase of the stator |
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
| `rotor_resistance` | 0.8 | Ohm | Resistance of one phase of the rotor with everything in series, referred to the stator |
| `pole_pairs` | 2 |  | Pairs of poles |

*Source:* D. W. Novotny, T. A. Lipo, Vector Control and Dynamics of AC Drives, chapter on field orientation: slip speed = rotor resistance * torque / (3/2 pole pairs * rotor flux squared)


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
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or the higher value wins at a gate. One of: none, sum, gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error (negative to lower it), or the lower value wins at a gate. One of: none, sum, gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |

*Source:* Diagram of type DC1C in T. J. Overbye, Power System Stability, open lectures of ECEN 667, Texas A&M University, 2021, lectures 10 and 11; for the supply from the terminals STEPSS documentation, P. Aristidou and T. Van Cutsem, Cyprus University of Technology, CC BY 4.0; documentation of the open program GridKit

#### Exciter with DC machine and PID regulator

`DCExciterPID`. A direct-current machine with a newer digital regulator that is fed from the terminals: an exciter of type DC4B, after the diagram in its source. The edition of 2016 adds a rectifier with a source of its own, which is not included.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `proportional_gain` | 20.0 | pu | Proportional gain, K_P |
| `integral_gain` | 10.0 | 1/s | Integral gain, K_I |
| `derivative_gain` | 2.0 | s | Derivative gain, K_D |
| `derivative_time` | 0.05 | s | Lag of the derivative, T_D |
| `gain` | 1.0 | pu | Gain of the regulator, K_A |
| `time` | 0.05 | s | Lag of the amplifier, T_A |
| `lower` | -5.0 | pu | Lowest output of the regulator |
| `upper` | 5.0 | pu | Highest output of the regulator |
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
| `underexcitation` | none |  | Input for an underexcitation limiter: added to the voltage error, or the higher value wins at a gate. One of: none, sum, gate. |
| `overexcitation` | none |  | Input for an overexcitation limiter: added to the voltage error (negative to lower it), or the lower value wins at a gate. One of: none, sum, gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |

*Source:* Diagram of type DC4B in T. J. Overbye, Power System Stability, open lectures of ECEN 667, Texas A&M University, 2021, lectures 10 and 11

#### Exciter with alternator and diodes

`ACExciter`. An alternator feeds the field through diodes, often without brushes. Its field current is the damping feedback. An exciter of type AC1 in its form of 1981, after the descriptions in its sources, without the limit of the exciter field current of later editions.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `lead_time` | 0.0 | s | Lead of the regulator, T_C |
| `lag_time` | 0.0 | s | Lag of the regulator, T_B |
| `gain` | 200.0 | pu | Gain of the regulator, K_A |
| `time` | 0.02 | s | Lag of the amplifier, T_A |
| `lower` | -10.0 | pu | Lowest output of the regulator |
| `upper` | 10.0 | pu | Highest output of the regulator |
| `exciter_constant` | 1.0 | pu | Resistance of the field circuit, K_E |
| `exciter_time` | 1.0 | s | Time of the exciter, T_E |
| `commutation` | 0.2 | pu | Voltage the rectifier loses with the field current, K_C |
| `demagnetisation` | 0.4 | pu | How strongly the field current weakens the alternator, K_D |
| `saturation` | quadratic |  | Curve through the two points: S = B (E - A)², E S = B (E - A)², or S = A exp(B E). One of: quadratic, scaled quadratic, exponential. |
| `voltage_1` | 4.0 | pu | Voltage of the first point |
| `factor_1` | 0.1 |  | Saturation factor at the first point |
| `voltage_2` | 5.0 | pu | Voltage of the second point |
| `factor_2` | 0.3 |  | Saturation factor at the second point |
| `feedback_gain` | 0.03 | pu | Gain of the damping feedback, K_F |
| `feedback_time` | 1.0 | s | Time of the damping feedback, T_F |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |

*Source:* IEEE Committee Report, Excitation System Models for Power System Stability Studies, IEEE Transactions PAS-100, 1981, type AC1, as shown in T. J. Overbye, Power System Stability, open lectures of ECEN 667, Texas A&M University, 2021, lectures 10 and 11. Equations also in the documentation of the open programs PowerSimulationsDynamics.jl and GridKit

#### Static exciter

`StaticExciter`. A thyristor bridge feeds the field from the terminals, so its highest voltage falls with theirs. An exciter of type ST1 in its form of 1981, after the descriptions in its sources, without the inputs and the field current limiter of later editions.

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
| `time` | 0.01 | s | Lag of the amplifier, T_A. It may be zero |
| `lower` | -5.0 | pu | Lowest field voltage at the rated terminal voltage |
| `upper` | 6.0 | pu | Highest field voltage at the rated terminal voltage |
| `commutation` | 0.05 | pu | Voltage the bridge loses with the field current, K_C |
| `feedback_gain` | 0.0 | pu | Gain of the damping feedback, K_F |
| `feedback_time` | 1.0 | s | Time of the damping feedback, T_F |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |

*Source:* IEEE Committee Report, Excitation System Models for Power System Stability Studies, IEEE Transactions PAS-100, 1981, type ST1, as shown in T. J. Overbye, Power System Stability, open lectures of ECEN 667, Texas A&M University, 2021, lectures 10 and 11. Equations also in the documentation of the open program PowerSimulationsDynamics.jl

#### Static exciter with two regulators

`SourceControlledExciter`. A controlled rectifier behind a source made of terminal voltage and stator current. An inner regulator can hold the field voltage. An exciter of type ST4B, after the descriptions in its sources.

**Inputs:** `terminal_voltage` in pu, `reference` in pu, `stabiliser` in pu, `field_current` in pu

**Outputs:** `field_voltage` in pu

| Setting | Default | Unit | |
|---|---|---|---|
| `filter_time` | 0.0 | s | Lag of the voltage measurement, T_R |
| `proportional_gain` | 4.0 | pu | Proportional gain of the voltage regulator, K_PR |
| `integral_gain` | 4.0 | 1/s | Integral gain of the voltage regulator, K_IR |
| `lower` | -1.0 | pu | Lowest output of the voltage regulator |
| `upper` | 1.0 | pu | Highest output of the voltage regulator |
| `time` | 0.02 | s | Lag of the voltage regulator, T_A |
| `inner_proportional_gain` | 1.0 | pu | Proportional gain of the inner regulator, K_PM |
| `inner_integral_gain` | 0.0 | 1/s | Integral gain of the inner regulator, K_IM |
| `inner_lower` | -1.0 | pu | Lowest output of the inner regulator |
| `inner_upper` | 1.0 | pu | Highest output of the inner regulator |
| `inner_feedback` | 0.0 | pu | Part of the field voltage that the inner regulator reads, K_G |
| `voltage_gain` | 6.0 | pu | Source voltage from the terminal voltage, K_P |
| `voltage_angle` | 0.0 | deg | Angle of this part |
| `current_gain` | 0.0 | pu | Source voltage from the stator current, K_I |
| `source_reactance` | 0.0 | pu | Reactance of the source, X_L |
| `commutation` | 0.1 | pu | Voltage the bridge loses with the field current, K_C |
| `highest_supply` | 8.0 | pu | Highest voltage behind the source |
| `underexcitation` | none |  | Input for an underexcitation limiter, added to the voltage error. One of: none, sum. |
| `overexcitation` | none |  | Input for an overexcitation limiter, which takes over from the inner regulator where it is lower. One of: none, gate. |
| `start_field_voltage` | 2.0 | pu | Field voltage at the start |
| `start_terminal_voltage` | 1.0 | pu | Terminal voltage at the start |
| `start_field_current` | 2.0 | pu | Field current at the start |
| `start_active_current` | 0.8 | pu | Active stator current at the start |
| `start_reactive_current` | 0.3 | pu | Reactive stator current at the start |

*Source:* Type ST4B as shown in T. J. Overbye, Power System Stability, open lectures of ECEN 667, Texas A&M University, 2021, lectures 10 and 11. Equations also in the documentation of the open program GridKit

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
