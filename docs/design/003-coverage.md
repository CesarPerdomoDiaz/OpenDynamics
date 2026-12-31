# What Simscape Electrical covers and what we have

The yardstick of our [roadmap](002-roadmap.md): the block pages of Simscape Electrical R2026b, read on 30 December 2026, against the blocks of OpenDynamics Studio. The numbers and tables come from one list, [coverage.csv](coverage.csv).

<!-- coverage:result -->
**Of 435 blocks, 360 are covered, 22 partly, 13 can be put together from blocks we have, and 40 are missing.**
<!-- /coverage:result -->

![Bars for each area, divided into covered, partly, buildable and missing](../images/coverage.svg)

<!-- coverage:areas -->
| Area | Blocks | Covered | Partly | Buildable | Missing |
|---|--:|--:|--:|--:|--:|
| Connectors and References | 14 | 5 | 0 | 7 | 2 |
| Electromechanical | 59 | 43 | 14 | 0 | 2 |
| Integrated Circuits | 21 | 21 | 0 | 0 | 0 |
| Passive | 54 | 44 | 1 | 0 | 9 |
| Semiconductors and Converters | 52 | 32 | 2 | 5 | 13 |
| Sensors and Transducers | 24 | 19 | 2 | 1 | 2 |
| Sources | 20 | 19 | 1 | 0 | 0 |
| Switches and Breakers | 13 | 12 | 0 | 0 | 1 |
| Utilities | 3 | 2 | 0 | 0 | 1 |
| DQ0 Components | 4 | 2 | 1 | 0 | 1 |
| Additional Components (SPICE) | 32 | 23 | 1 | 0 | 8 |
| Control | 139 | 138 | 0 | 0 | 1 |
| **Total** | **435** | **360** | **22** | **13** | **40** |
<!-- /coverage:areas -->

- **Covered:** one of our blocks does the same job in ordinary use. Options such as thermal terminals may be absent.
- **Partly:** we have the device or function, but simpler or narrower. The tables below say in what way.
- **Buildable:** no block of its own, but it can be put together from existing ones.
- **Missing:** we have no such block and no reasonable way to put it together.

The number of blocks is not a measure of usefulness. Among the 435 are 17 variants of a pulse generator and 24 standard exciter models that share most of their parts.

## What stood in the way at the start

1. **Circuits were linear.** The solver turned resistors, capacitors, inductors, sources and sensors into one fixed linear system. A switch, a diode or a saturating coil could not be a part of it.
2. **The kinds of circuit part were fixed inside the engine.** An add-on package could bring signal blocks, but no circuit part.
3. **Three-phase networks were balanced.** That is fast and right for drives and symmetrical grids, but it knows no single phase, so no single-phase fault, no unbalance and no harmonics.
4. **The domains did not meet in a circuit.** The DC machine and the battery cell exchange signals and have no terminals.
5. **Heat, magnetism and linear motion** did not exist as connected domains.

## What this comparison does not show

- It was made from documentation. No model was run in both programs, so it says nothing about accuracy or speed.
- The names come from MathWorks' category pages, and the number on every page was checked. The full pages of 18 blocks were read, those where the rating mattered most. The other ratings rest on the name and on general knowledge of such a block.
- Of the *buildable* kinds, seven were built and run: a controlled source, a line in sections, a thermal branch, the Clarke and Park transforms, a moving average, and a memory that is set and holds (its reset was not tried).
- Many of their blocks offer more than a first look shows: thermal terminals, faults, loss tables and a start from a load-flow solution. We had none of these four.
- The older *Specialized Power Systems* library is not counted. MathWorks removed it in R2026a.
- Names that appear on two of their pages are counted on both, as they are there.
- Our energy management, vehicle, drive cycle and general signal blocks have no counterpart in this list. MathWorks may offer such blocks in other products; that was not looked at.

## Block by block

*Stage* is the part of the roadmap in which the block is completed.

<!-- coverage:blocks -->
### Connectors and References

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Electrical Reference | covered | `electrical.ground` |  |  |
| PS Three-Element Demux | covered | `control.demux` |  |  |
| Busbar (DC) | covered | `library.dc_busbar` |  | 3 |
| Cable and Connectors | missing |  |  | 4 |
| Busbar | buildable | `library.three_phase_meter` | a wire is one; the meter shows what flows | 4 |
| Delta Reference (Three-Phase) | buildable | `library.earthing_transformer` | gives a network without a neutral a point to earth | 4 |
| Floating Neutral (Three-Phase) | buildable | `electrical.phase_splitter`, `library.open_end` | the three wires of a splitter joined | 4 |
| Floating Reference | missing |  |  | 1 |
| Grounded Neutral (Three-Phase) | buildable | `electrical.phase_splitter`, `electrical.ground` | the three wires of a splitter joined and earthed | 4 |
| Neutral Port (Three-Phase) | buildable | `electrical.phase_splitter` | the three wires of a splitter joined and led out | 4 |
| Open Circuit | covered | `library.open_end` |  | 1 |
| Open Circuit (Three-Phase) | buildable | `electrical.phase_splitter`, `library.open_end` | an open end on each phase | 4 |
| Phase Permute | buildable | `electrical.phase_splitter` | two splitters with crossed wires | 4 |
| Phase Splitter | covered | `electrical.phase_splitter` |  | 4 |

### Electromechanical

**System-Level Modeling**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Motor & Drive (System Level) | covered | `drive.motor` | losses by a formula, no efficiency map |  |
| Wind Turbine (Mechanical) | covered | `shaft.wind_turbine` |  |  |
| Simplified Generator | covered | `library.droop_generator` |  | 6 |
| Magnetic Rotor, Rotating Air Gap | covered | `library.magnet_rotor` |  | 7 |

**Asynchronous**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Simplified Induction Motor | covered | `machine.induction` | ours is the more detailed one |  |
| Induction Machine Squirrel Cage | covered | `library.induction_machine`, `library.induction_motor` |  | 5 |
| Induction Machine Wound Rotor | partly | `library.induction_motor`, `library.induction_machine` | the slip rings are signals, not terminals | 5 |
| Induction Machine Measurement | covered | `library.machine_measurement`, `library.slip_measurement` |  | 5 |
| FEM-Parameterized Induction Machine (Squirrel Cage), FEM-Parameterized Induction Machine (Wound Rotor) | partly | `library.induction_table_machine` | voltages and currents are signals, not terminals | 5 |
| Induction Machine (Single-Phase) | covered | `library.single_phase_induction_motor` |  | 5 |

**Brushed Motors**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| DC Motor, Shunt Motor | covered | `library.dc_motor` |  | 3 |
| RC Servo | covered | `library.servo_pulse_decoder`, `library.dc_motor`, `library.speed_controller`, `library.dc_current_controller` |  | 5 |
| Compound Motor, Universal Motor | covered | `library.dc_motor` |  | 5 |

**Mechanical**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Machine Inertia | covered | `shaft.inertia` |  |  |
| Machine Mechanical Power | partly | `shaft.torque`, `control.expression`, `library.mechanical_power` | voltages and currents are signals, not terminals | 6 |

**Mechatronic Actuators**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| FEM-Parameterized Linear Actuator, FEM-Parameterized Rotary Actuator | missing |  |  | 7 |
| Generic Linear Actuator | covered | `library.linear_actuator` |  | 7 |
| Generic Rotary Actuator | covered | `library.rotary_actuator` |  | 7 |
| Piezo Bender | covered | `library.piezo_bender` |  | 7 |
| Piezo Linear Actuator | covered | `library.piezo_stack` |  | 7 |
| Piezo Rotary Actuator | covered | `library.piezo_rotor` |  | 7 |
| Piezo Stack | covered | `library.piezo_stack` |  | 7 |
| Solenoid | covered | `library.solenoid` |  | 7 |

**Permanent Magnet**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| PMSM | partly | `library.permanent_magnet_motor`, `library.permanent_magnet_machine` | with terminals only for equal inductances in d and q; the form with signals has both | 5 |
| BLDC | covered | `library.brushless_machine`, `library.brushless_motor` |  | 5 |
| FEM-Parameterized PMSM | partly | `library.permanent_magnet_table_machine` | voltages and currents are signals, not terminals | 5 |
| Hybrid Excitation PMSM | partly | `library.hybrid_excitation_machine` | voltages and currents are signals, not terminals | 5 |
| PMLSM | covered | `library.linear_motor` |  | 7 |
| PMSM (Single-Phase), PMSM (Four-Phase), PMSM (Five-Phase), PMSM (Six-Phase, Symmetrical), PMSM (Dual-Star) | covered | `library.permanent_magnet_motor` |  | 5 |

**Reluctance and Stepper**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Synchronous Reluctance Machine | partly | `machine.reluctance`, `library.synchronous_reluctance_machine` | two forms: one with terminals, balanced and without saturation; one with every phase, whose voltages and currents are signals | 5 |
| Stepper Motor | covered | `library.stepper_motor` |  | 5 |
| Stepper Motor Driver | covered | `library.stepper_motor_driver`, `library.stepper_driver` |  | 5 |
| Switched Reluctance Machine, Switched Reluctance Machine (Multi-Phase) | covered | `library.switched_reluctance_motor`, `library.switched_reluctance_machine` |  | 5 |
| Unipolar Stepper Motor | covered | `library.stepper_motor` |  | 5 |
| Unipolar Stepper Motor Driver | covered | `library.stepper_motor_driver`, `library.stepper_driver` |  | 5 |

**Synchronous**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Simplified Synchronous Machine | covered | `machine.synchronous` | ours is the more detailed one |  |
| Synchronous Machine Model 2.1 | covered | `machine.synchronous` | same windings, balanced in both; field voltage is a signal |  |
| Synchronous Machine Salient Pole | covered | `library.salient_pole_machine` |  | 6 |
| Synchronous Machine Model 1.0 | covered | `library.transient_machine` |  | 6 |
| Synchronous Machine Round Rotor, Synchronous Machine GENROU | covered | `library.round_rotor_machine` |  | 6 |
| Synchronous Machine Measurement, Simplified Synchronous Machine Measurement | partly | `machine.synchronous`, `library.grid_machine_meter` | the machine shows its own values; a second form with voltages and currents as signals | 6 |
| Synchronous Machine Field Circuit | partly | `machine.synchronous`, `library.field_winding_scale` | field voltage is a signal; a second form with voltages and currents as signals | 6 |
| FEM-Parameterized Synchronous Machine | partly | `library.synchronous_table_machine` | voltages and currents are signals, not terminals | 5 |
| Synchronous Machine GENTPJ, Synchronous Machine GENQEC | covered | `library.saturable_machine` |  | 6 |
| Vectorized Synchronous Machine GENROU | partly | `library.round_rotor_machines` | voltages and currents are signals, not terminals | 6 |
| Synchronous Machine (Six-Phase) | partly | `library.synchronous_machine` | voltages and currents are signals, not terminals | 5 |

### Integrated Circuits

**General Circuits**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Comparator | covered | `library.comparator` |  | 8 |
| Multiplier | covered | `library.analog_multiplier` |  | 8 |
| Voltage-Controlled Oscillator | covered | `library.voltage_controlled_oscillator` |  | 8 |
| Band-Limited Op-Amp | covered | `library.operational_amplifier` |  | 8 |
| Controlled PWM Voltage | covered | `library.pulse_width_modulator`, `library.voltage_source` |  | 3 |
| Finite-Gain Op-Amp, Fully Differential Op-Amp | covered | `library.operational_amplifier` |  | 8 |
| Operational Transconductance Amplifier | covered | `library.transconductance_amplifier` |  | 8 |
| Push-Pull Output | covered | `library.push_pull_output` |  | 8 |
| Timer | covered | `library.threshold_timer` |  | 8 |

**Logic**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| CMOS AND, CMOS NAND, CMOS NOR, CMOS NOT, CMOS OR, CMOS XOR, Schmitt Trigger | covered | `library.logic_gate` |  | 8 |
| S-R Latch, D Latch, D Flip-Flop | covered | `library.logic_memory` |  | 8 |
| CMOS Buffer | covered | `library.logic_gate` |  | 8 |

### Passive

**Basic**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Resistor | covered | `electrical.resistor` |  |  |
| Capacitor | covered | `electrical.capacitor` |  |  |
| Inductor | covered | `electrical.inductor` |  |  |
| Constant Power Load (Three-Phase) | covered | `library.three_phase_variable_load` |  | 4 |
| Constant Power Load, Dynamic Load | covered | `library.controlled_load` |  | 3 |
| Dynamic Load (Three-Phase) | covered | `library.three_phase_variable_load` |  | 4 |
| Supercapacitor | covered | `library.supercapacitor` |  | 3 |
| Constant Current Load | covered | `library.controlled_load` |  | 3 |
| Crystal | covered | `library.crystal` |  | 8 |
| Constant Current Load (Three-Phase) | covered | `library.three_phase_variable_load` |  | 4 |
| Diffusion Resistor | missing |  |  | 8 |
| Eddy Current | covered | `library.eddy_currents` |  | 7 |
| Incandescent Lamp | covered | `library.incandescent_lamp` |  | 3 |
| Magnetic Core | missing |  |  | 7 |
| Nonlinear Inductor | missing |  |  | 1 |
| Nonlinear Reluctance | missing |  |  | 7 |
| Passive Harmonic Filter (Three-Phase) | covered | `library.harmonic_filter` |  | 4 |
| Potentiometer | covered | `library.potentiometer` |  | 1 |
| S-Parameter Rational Fit | missing |  |  | 8 |
| Variable Capacitor, Variable Inductor | missing |  |  | 1 |
| Varistor | covered | `library.varistor` |  | 1 |
| Winding | covered | `library.winding` |  | 7 |

**Lines**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| AC Cable (Three-Phase), Transmission Line (Three-Phase) | covered | `library.three_phase_line` |  | 4 |
| DC Cable, Transmission Line | covered | `library.sectioned_line` |  | 3 |
| Coupled Lines (Pair) | covered | `library.coupled_line_pair` |  | 3 |
| Coupled Lines (Three-Phase) | covered | `library.three_phase_impedance` |  | 4 |
| Multiphase Coupled Lines | covered | `library.multiconductor_line` |  | 4 |
| Frequency-Dependent Overhead Line (Three-Phase) | covered | `library.overhead_line` |  | 6 |
| Multiphase Distributed Parameter Line | covered | `library.travelling_wave_line` |  | 6 |

**RLC Assemblies**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Delta-Connected Load, Wye-Connected Load | covered | `library.three_phase_load`, `library.three_phase_rated_load` |  | 4 |
| Delta-Connected Variable Load, Wye-Connected Variable Load, Wye-Connected Variable Load (lagging) | covered | `library.three_phase_variable_load` |  | 4 |
| RLC (Three-Phase) | covered | `library.three_phase_rlc` |  | 4 |

**Thermal**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Cauer Thermal Model | covered | `library.cauer_ladder` |  | 7 |
| Foster Thermal Model | covered | `library.foster_ladder` |  | 7 |
| Heatsink | covered | `library.heat_sink` |  | 7 |
| Thermal Resistor | partly | `library.heating_resistor` | its resistance does not change with its temperature | 7 |

**Transformers**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Two-Winding Transformer (Three-Phase) | covered | `library.three_phase_transformer` |  | 4 |
| Center-Tapped Transformer | covered | `library.single_phase_transformer` |  | 3 |
| Earthing Transformer | covered | `library.earthing_transformer` |  | 4 |
| Mutual Inductor | covered | `library.coupled_inductors` |  | 1 |
| Nonlinear Transformer | missing |  |  | 3 |
| Phase-Shifting Transformer | covered | `library.phase_shifting_transformer` |  | 4 |
| Tap-Changing Transformer | covered | `library.tap_changing_transformer` |  | 3 |
| Three-Winding Mutual Inductor | covered | `library.coupled_windings` |  | 1 |
| Three-Winding Nonlinear Transformer | missing |  |  | 3 |
| Three-Winding Transformer (Three-Phase) | covered | `library.three_winding_transformer` |  | 4 |
| Zigzag-Delta-Wye Transformer | covered | `library.three_winding_transformer`, `library.phase_shifting_transformer` |  | 4 |

### Semiconductors and Converters

**Semiconductors**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Current Limiter | missing |  |  | 3 |
| Diode | covered | `library.ideal_diode` |  | 1 |
| Gate Driver | covered | `library.gate_driver` |  | 3 |
| GTO | covered | `library.gated_valve` |  | 3 |
| Half-Bridge Driver | covered | `library.gate_driver` |  | 3 |
| Half-Bridge (Ideal, Switching) | covered | `library.half_bridge` |  | 3 |
| Ideal Semiconductor Switch | covered | `library.ideal_switch` |  | 1 |
| IGBT (Ideal, Switching), MOSFET (Ideal, Switching) | covered | `library.gated_valve` |  | 3 |
| N-Channel IGBT, N-Channel JFET, N-Channel LDMOS FET, N-Channel MOSFET, NMOS Capacitor, NPN Bipolar Transistor | missing |  |  | 8 |
| Optocoupler | covered | `library.optocoupler` |  | 8 |
| P-Channel JFET, P-Channel LDMOS FET, P-Channel MOSFET, PMOS Capacitor, PNP Bipolar Transistor | missing |  |  | 8 |
| Semiconductor Switch Selector | covered | `library.gated_valve` |  | 3 |
| SPICE-Imported MOSFET | missing |  |  | 8 |
| Thyristor | covered | `library.gate_thyristor` |  | 8 |
| Thyristor (Piecewise Linear) | covered | `library.ideal_thyristor` |  | 3 |

**Converters**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Average-Value Inverter (Three-Phase) | covered | `drive.inverter` |  |  |
| Average-Value Voltage Source Converter (Three-Phase) | covered | `drive.inverter`, `ac.converter` | no diode mode when blocked |  |
| AC-DC Converter (Three-Phase) | partly | `ac.converter`, `library.average_bridge`, `library.rectifier_controller` | the controller that holds the voltage is a block beside the bridge | 4 |
| Average-Value Rectifier (Three-Phase) | covered | `library.average_rectifier` |  | 4 |
| Average-Value DC-DC Converter | covered | `library.average_dc_converter` |  | 3 |
| Average-Value Chopper | covered | `library.average_bridge` |  | 3 |
| Bidirectional DC-DC Converter | covered | `library.dc_converter` |  | 3 |
| DC-DC Converter | partly | `microgrid.converter`, `library.average_dc_converter`, `library.dc_converter_controller` | the controller that holds the voltage is a block beside the converter | 3 |
| Four-Quadrant Chopper | covered | `library.full_bridge` |  | 3 |
| Average-Value Voltage Source Converter | covered | `library.average_bridge` |  | 3 |
| Boost Converter, Buck Converter, Buck-Boost Converter | covered | `library.dc_converter` |  | 3 |
| Converter (Three-Phase) | covered | `library.three_phase_bridge` |  | 4 |
| H-Bridge | covered | `library.full_bridge` |  | 3 |
| Modular Multilevel Converter Arm | covered | `library.modular_arm` |  | 4 |
| Modular Multilevel Converter Leg | covered | `library.modular_leg` |  | 4 |
| Modular Multilevel Converter (Three-Phase) | covered | `library.modular_converter` |  | 4 |
| One-Quadrant Chopper | covered | `library.one_quadrant_chopper` |  | 3 |
| Rectifier (Three-Phase) | covered | `library.diode_rectifier`, `library.thyristor_bridge` |  | 4 |
| Three-Level Converter (Three-Phase) | covered | `library.three_level_bridge`, `library.vienna_rectifier` |  | 4 |
| Two-Quadrant Chopper | covered | `library.half_bridge`, `library.asymmetric_bridge` |  | 3 |
| Four-Pulse Gate Multiplexer | buildable | `control.mux` | all gates of a bridge are one port; a Mux joins single signals | 3 |
| Six-Pulse Gate Multiplexer, Eight-Pulse Gate Multiplexer, Twelve-Pulse Gate Multiplexer | buildable | `control.mux` | all gates of a bridge are one port; a Mux joins single signals | 4 |
| Two-Pulse Gate Multiplexer | buildable | `control.mux` | all gates of a bridge are one port; a Mux joins single signals | 3 |

### Sensors and Transducers

**Sensors**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Current Sensor | covered | `electrical.ammeter` |  |  |
| Voltage Sensor | covered | `electrical.voltmeter` |  |  |
| Current Sensor (Three-Phase) | covered | `library.three_phase_meter` |  | 4 |
| Power Sensor (Three-Phase) | covered | `library.three_phase_meter`, `library.power_measurement`, `library.instantaneous_power` |  | 4 |
| Power Sensor | covered | `library.power_sensor` |  | 3 |
| PS Sensor | buildable | `control.gain`, `control.lookup` |  | 2 |
| Accelerometer | covered | `library.accelerometer` |  | 7 |
| Current and Voltage Sensor (Three-Phase) | covered | `library.three_phase_meter` |  | 4 |
| Gyro | covered | `library.rate_gyro` |  | 7 |
| Line Voltage Sensor (Three-Phase), Phase Voltage Sensor (Three-Phase) | covered | `library.three_phase_meter` |  | 4 |
| Proximity Sensor | covered | `library.proximity_sensor` |  | 7 |

**Encoders and Transducers**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Incremental Shaft Encoder | covered | `library.incremental_encoder` |  | 5 |
| Hall-Effect Rotary Encoder | covered | `library.hall_sensors` |  | 5 |
| Inductive Rotor Position Sensor | covered | `library.inductive_position_sensor` |  | 5 |
| Light-Emitting Diode | covered | `library.light_emitting_diode` |  | 8 |
| Peltier Device | covered | `library.peltier_element` |  | 7 |
| Photodiode | covered | `library.photodiode` |  | 8 |
| Pressure Transducer | covered | `library.pressure_transducer` |  | 7 |
| PTC Thermistor | missing |  |  | 7 |
| Resolver | partly | `library.resolver` | voltages and currents are signals, not terminals | 5 |
| Strain Gauge | partly | `library.strain_bridge` | only together with its bridge: a single resistance that changes during a run waits for the circuit core | 7 |
| Thermistor | missing |  |  | 7 |
| Thermocouple | covered | `library.thermocouple` |  | 7 |

### Sources

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Voltage Source | covered | `electrical.voltage_source` | with any signal block |  |
| Programmable Voltage Source | covered | `library.programmed_signal`, `library.voltage_source` |  | 3 |
| Current Source | covered | `electrical.current_source` | with any signal block |  |
| Voltage Source (Three-Phase) | covered | `library.three_phase_sine`, `library.three_phase_voltage_source` |  | 4 |
| Programmable Voltage Source (Three-Phase) | covered | `library.programmed_three_phase`, `library.three_phase_voltage_source` |  | 4 |
| Controlled Voltage Source (Three-Phase) | covered | `library.three_phase_voltage_source` |  | 4 |
| Battery | covered | `library.battery` |  | 3 |
| Battery (Table-Based) | partly | `microgrid.battery_cell`, `microgrid.battery`, `ev.battery`, `library.table_battery` | on a DC bus or by signals; no temperature or ageing; a second form with voltages and currents as signals | 3 |
| Solar Cell | covered | `library.solar_array` |  | 3 |
| Fuel Cell | covered | `library.fuel_cell` |  | 3 |
| Positive Supply Rail, Negative Supply Rail | covered | `library.supply_rail` |  | 3 |
| Piecewise Linear Voltage Source | covered | `library.programmed_signal`, `library.voltage_source` |  | 3 |
| Piecewise Linear Current Source | covered | `library.programmed_signal`, `library.current_source` |  | 3 |
| Pulse Voltage Source | covered | `library.programmed_signal`, `library.voltage_source` |  | 3 |
| Pulse Current Source | covered | `library.programmed_signal`, `library.current_source` |  | 3 |
| Controlled Current Source (Three-Phase) | covered | `library.three_phase_current_source` |  | 4 |
| Current Source (Three-Phase) | covered | `library.three_phase_sine`, `library.three_phase_current_source` |  | 4 |
| Electrolyzer | covered | `library.electrolyser` |  | 3 |
| Load Flow Source | covered | `library.load_flow_source` |  | 6 |

### Switches and Breakers

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Circuit Breaker | covered | `library.breaker` |  | 3 |
| Circuit Breaker (Three Phase) | covered | `library.three_phase_breaker` |  | 4 |
| Circuit Breaker (with arc) | missing |  |  | 3 |
| DPDT Switch, DPST Switch | covered | `library.position_switch` |  | 3 |
| Fuse | covered | `library.fuse` |  | 3 |
| SPDT Switch | covered | `library.position_switch` |  | 3 |
| SPDT Switch (Three-Phase) | covered | `library.position_switch` |  | 4 |
| SPMT Switch | covered | `library.position_switch` |  | 3 |
| SPST Switch | covered | `library.ideal_switch` |  | 1 |
| SPST Switch (Three-Phase) | covered | `library.three_phase_switch` |  | 4 |
| SPDT Relay, SPST Relay | covered | `library.relay_switch` |  | 3 |

### Utilities

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Environment Parameters | missing |  |  | 7 |
| Fault | covered | `library.fault` |  | 3 |
| Fault (Three-Phase) | covered | `library.three_phase_fault` |  | 4 |

### DQ0 Components

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Converter (Three-Phase, DQ0) | covered | `drive.inverter` |  |  |
| PMSM (DQ0) | covered | `control.pmsm` | constant inductances, no iron loss |  |
| Dynamic Load (Three-Phase, DQ0) | partly | `ac.load` | active and reactive power scale together | 4 |
| Hybrid Excitation PMSM (DQ0) | missing |  |  | 5 |

### Additional Components (SPICE)

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| SPICE Resistor | covered | `library.temperature_resistor` |  | 8 |
| DC Voltage Source, Exponential Voltage Source, Piecewise Linear Voltage Source, Pulse Voltage Source, SFFM Voltage Source, Sinusoidal Voltage Source | covered | `library.wave_voltage_source` |  | 8 |
| DC Current Source, Exponential Current Source, Piecewise Linear Current Source, Pulse Current Source, SFFM Current Source, Sinusoidal Current Source | covered | `library.wave_current_source` |  | 8 |
| PCCCS, PCCCS2 | covered | `library.polynomial_current_source` |  | 1 |
| PCCVS, PCCVS2 | covered | `library.polynomial_voltage_source` |  | 1 |
| PVCCS, PVCCS2 | covered | `library.polynomial_current_source` |  | 1 |
| PVCVS, PVCVS2 | covered | `library.polynomial_voltage_source` |  | 1 |
| SIMetrix Cosimulation Interface | missing |  |  | - |
| Current-Controlled Switch | covered | `library.current_controlled_switch` |  | 1 |
| Voltage-Controlled Switch | covered | `library.voltage_controlled_switch` |  | 1 |
| SPICE Diode | partly | `library.exponential_diode` | the exponential law and the series resistance; without stored charge and breakdown | 8 |
| SPICE NIGBT, SPICE NJFET, SPICE NMOS, SPICE NPN, SPICE PJFET, SPICE PMOS, SPICE PNP | missing |  |  | 8 |

### Control

**BLDC Control**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| BLDC Commutation Logic | covered | `library.six_step_commutation` |  | 5 |
| BLDC Current Controller | covered | `library.brushless_current_controller` |  | 5 |
| BLDC Current Controller with PWM Generation | covered | `library.brushless_current_controller`, `library.pulse_width_modulator`, `library.six_step_commutation` |  | 5 |

**Converter Control**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| DC-DC Voltage Controller | covered | `library.dc_converter_controller` |  | 3 |
| Bridge Cycloconverter Voltage Controller (Three-Phase) | covered | `library.cycloconverter_controller` |  | 4 |
| PFC Rectifier Controller (Three-Phase) | covered | `library.rectifier_controller` |  | 4 |
| Thyristor Rectifier Voltage Controller (Three-Phase) | covered | `library.thyristor_voltage_controller` |  | 4 |

**General Control**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| PI Controller (Discrete or Continuous), PI Controller with Integral Anti-Windup (Discrete or Continuous) | covered | `control.pid`, `control.discrete_pid` |  |  |
| State-Feedback Controller | covered | `control.state_feedback` |  |  |
| Low-Pass Filter (Discrete or Continuous) | covered | `control.first_order`, `control.discrete_tf` | no limits inside the filter |  |
| Second-Order Filter, Second-Order Low-Pass Filter (Discrete or Continuous), Washout (Discrete or Continuous), Lead-Lag (Discrete or Continuous) | covered | `control.transfer_function`, `control.discrete_tf` |  |  |
| Filtered Derivative (Discrete or Continuous) | covered | `control.derivative` |  |  |
| Integrator (Discrete or Continuous) | covered | `control.integrator`, `control.discrete_integrator` |  |  |
| Signal Sample and Hold | covered | `library.sample_and_hold` |  | 2 |
| RST Controller | covered | `library.rst_controller` |  | 2 |
| Smith Predictor Controller | covered | `library.smith_predictor` |  | 2 |
| Low-Pass Filter (Variable Time Constant, Discrete or Continuous) | covered | `library.variable_low_pass`, `library.sampled_low_pass` |  | 2 |
| Variable-Frequency Second-Order Filter | covered | `library.variable_second_order_filter` |  | 2 |
| Moving Average | covered | `library.moving_average` |  | 2 |
| Change Detector | covered | `library.change_detector` |  | 2 |
| Counter | covered | `library.counter` |  | 2 |
| Set-Reset Flip-Flop | covered | `library.set_reset_flip_flop` |  | 2 |
| Programmable Signal Generator (Three-Phase) | covered | `library.programmed_three_phase` |  | 2 |
| Sine Wave Generator (Three-Phase) | covered | `library.three_phase_sine` |  | 2 |
| Stair Generator | covered | `library.stair_generator` |  | 2 |
| Model Reference Adaptive Controller | covered | `library.adaptive_controller` |  | 2 |
| Sliding Mode Controller | covered | `library.sliding_mode_controller` |  | 2 |
| Fourier Analysis | covered | `library.harmonic_measurement` |  | 2 |
| Integrator with Wrapped State (Discrete or Continuous) | covered | `library.wrapped_integrator`, `library.sampled_wrapped_integrator` |  | 2 |
| Monostable Flip-Flop | covered | `library.monostable` |  | 2 |
| Moving Average (Variable Frequency) | covered | `library.moving_average` |  | 2 |
| On-Off Delay | covered | `library.on_off_delay` |  | 2 |
| Serial-In Parallel-Out Shift Register | covered | `library.shift_register` |  | 2 |

**General Machine Control**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Velocity Controller | covered | `library.speed_controller` |  | 5 |
| DC Current Controller | covered | `library.dc_current_controller` |  | 5 |
| DC Voltage Controller | covered | `library.dc_voltage_controller` |  | 5 |
| Hysteresis Current Controller (Three-Phase) | covered | `library.hysteresis_control` |  | 5 |

**Induction Machine Control**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Induction Machine Field-Oriented Control | covered | `library.induction_control` |  | 5 |
| Induction Machine Current Controller | covered | `library.current_controller` |  | 5 |
| Induction Machine Scalar Control | covered | `library.scalar_control` |  | 5 |
| Induction Machine Direct Torque Control | covered | `library.direct_torque_control` |  | 5 |
| Induction Machine Direct Torque Control (Single-Phase) | covered | `library.single_phase_torque_control` |  | 5 |
| Induction Machine Direct Torque Control with Space Vector Modulator | covered | `library.direct_torque_vector_control` |  | 5 |
| Induction Machine Field-Oriented Control (Single-Phase) | covered | `library.single_phase_induction_control` |  | 5 |

**Mathematical Transforms**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Clarke Transform, Inverse Clarke Transform | covered | `library.clarke_transform` |  | 2 |
| Park Transform, Inverse Park Transform | covered | `library.park_transform` |  | 2 |
| Clarke to Park Angle Transform, Park to Clarke Angle Transform | covered | `library.axes_rotation` |  | 2 |
| Coordinate Transform (Five-Phase), Decoupled Transform (Six-Phase, Dual-Star), Decoupled Transform (Six-Phase, Symmetrical), Inverse Coordinate Transform (Five-Phase), Inverse Decoupled Transform (Six-Phase, Dual-Star), Inverse Decoupled Transform (Six-Phase, Symmetrical) | covered | `library.multiphase_transform` |  | 2 |
| Inverse Symmetrical-Components Transform, Symmetrical-Components Transform | covered | `library.symmetrical_components` |  | 2 |

**Measurements**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Power Measurement (Three-Phase) | covered | `library.power_measurement` |  | 2 |
| Power Measurement (Three-Phase, Instantaneous) | covered | `library.instantaneous_power` |  | 2 |
| Phasor Measurement Unit (PMU, Three-Phase) | covered | `library.phasor_measurement` |  | 6 |
| Power Measurement | covered | `library.power_measurement` |  | 2 |
| RMS Measurement | covered | `library.rms_measurement` |  | 2 |
| Sequence Analyzer | covered | `library.sequence_measurement` |  | 2 |
| Sinusoidal Measurement (PLL), Sinusoidal Measurement (PLL, Three-Phase) | covered | `library.phase_locked_loop` |  | 2 |
| Total Harmonic Distortion | covered | `library.distortion_measurement` |  | 2 |

**Observers**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Luenberger Observer | covered | `control.observer` |  |  |
| Induction Machine Flux Observer | covered | `library.rotor_flux_observer` |  | 5 |
| Resolver-to-Digital Converter | covered | `library.resolver_converter` |  | 5 |
| Quadrature Shaft Decoder | covered | `library.quadrature_decoder` |  | 5 |

**PMSM Control**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| PMSM Field-Oriented Control | covered | `library.synchronous_control` |  | 5 |
| PMSM Current Controller, PMSM Current Controller with Pre-Control | covered | `library.current_controller` |  | 5 |
| PMSM Current Reference Generator, PMSM Field-Weakening Controller | covered | `library.current_reference` |  | 5 |
| PMSM Torque Estimator | covered | `library.torque_estimator` |  | 5 |

**Protection**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| d-q Voltage Limiter | covered | `library.voltage_limiter` |  | 5 |

**Pulse Width Modulation**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| PWM Generator | covered | `library.pulse_width_modulator` |  | 2 |
| PWM Generator (Multilevel) | covered | `library.module_modulator` |  | 2 |
| PWM Generator (Four-phase, Two-level), PWM Generator (Five-phase, Two-level), PWM Generator (Three-phase, Three-level), PWM Generator (Three-phase, Two-level), PWM Generator (Vienna Rectifier), PWM Gate Signal Generator (Three-phase, Three-level), PWM Gate Signal Generator (Three-phase, Two-level), PWM Gate Signal Generator (Four-phase, Two-level), PWM Gate Signal Generator (Five-phase, Two-level) | covered | `library.bridge_modulator` |  | 2 |
| PWM Timing and Waveform Generator (Three-phase, Three-level), PWM Timing and Waveform Generator (Three-phase, Two-level), PWM Timing and Waveform Generator (Four-phase, Two-level), PWM Timing and Waveform Generator (Five-phase, Two-level) | covered | `library.modulation_wave` |  | 2 |
| Thyristor 6-Pulse Generator, Thyristor 12-Pulse Generator | covered | `library.thyristor_pulses` |  | 2 |

**Renewables Control**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Impedance Scan (Three-Phase) | covered | `library.impedance_scan` |  | 6 |
| Solar PV Controller (Three-Phase) | covered | `library.solar_plant_controller` |  | 6 |

**SM Control**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| SM Governor with Droop | covered | `library.steam_governor` |  | 6 |
| SM AC1C, SM AC2C | covered | `library.ac_exciter` |  | 6 |
| SM AC3C | covered | `library.ac_exciter_self_fed` |  | 6 |
| SM AC4C | covered | `library.ac_exciter_controlled` |  | 6 |
| SM AC5C | covered | `library.ac_exciter` |  | 6 |
| SM AC6C | covered | `library.ac_exciter_terminal_fed` |  | 6 |
| SM AC7C | covered | `library.ac_exciter_field_current` |  | 6 |
| SM AC8C | covered | `library.ac_exciter_pid` |  | 6 |
| SM AC9C | covered | `library.ac_exciter_power_stage` |  | 6 |
| SM AC10C | missing |  |  | 6 |
| SM AC11C | covered | `library.ac_exciter_paths` |  | 6 |
| SM DC1C, SM DC2C | covered | `library.dc_exciter` |  | 6 |
| SM DC4C | covered | `library.dc_exciter_pid` |  | 6 |
| SM ST1C | covered | `library.static_exciter` |  | 6 |
| SM ST2C | covered | `library.static_exciter_compound` |  | 6 |
| SM ST3C | covered | `library.static_exciter_field_voltage` |  | 6 |
| SM ST4C | covered | `library.source_controlled_exciter` |  | 6 |
| SM ST5C | covered | `library.static_exciter_paths` |  | 6 |
| SM ST6C | covered | `library.static_exciter_feedforward` |  | 6 |
| SM ST7C | covered | `library.static_exciter_reference` |  | 6 |
| SM ST8C | covered | `library.static_exciter_field_current` |  | 6 |
| SM ST9C | covered | `library.static_exciter_differential` |  | 6 |
| SM ST10C | covered | `library.static_exciter_stages` |  | 6 |
| SM PSS1A | covered | `library.speed_stabiliser` |  | 6 |
| SM PSS2C, SM PSS7C | covered | `library.dual_stabiliser` |  | 6 |
| SM Current Controller | covered | `library.field_current_controller` |  | 5 |
| SM Current Reference Generator | covered | `library.field_current_reference` |  | 5 |
| SM Field-Oriented Control | covered | `library.field_winding_control` |  | 5 |

**SRM Control**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| SRM Commutation Logic | covered | `library.reluctance_commutation` |  | 5 |
| SRM Current Controller | covered | `library.reluctance_current_controller` |  | 5 |
| SRM Current Controller with PWM Generation | covered | `library.reluctance_current_controller`, `library.reluctance_pulses` |  | 5 |
| SRM Hysteresis Current Controller | covered | `library.reluctance_hysteresis_control` |  | 5 |

**Turbine-Governors Control**

| Simscape Electrical | Status | Ours | Difference | Stage |
|---|---|---|---|--:|
| Controller LCFB1 | covered | `library.load_controller` |  | 6 |
| Governor Type 1 | covered | `library.steam_turbine_governor` |  | 6 |
| Governor Type 3 | covered | `library.hydro_governor` |  | 6 |
<!-- /coverage:blocks -->

## Sources

- [Block categories of Simscape Electrical](https://www.mathworks.com/help/sps/simscape-based-blocks.html), R2026b, with all their pages
- [Moving models away from Specialized Power Systems](https://www.mathworks.com/help/sps/ug/upgrade-sps-models-to-use-simscape-blocks.html)

Simscape, Simscape Electrical and Simulink are trademarks of The MathWorks, Inc. This project is not connected with MathWorks.
