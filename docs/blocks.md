<!-- Written by docs/make_blocks.jl. Change the help of the block instead. -->
# Block reference

The 421 built-in blocks. Those of the [electrical library](#electrical-library) are at the end, the 115 others come first with their terminals and settings. Numbers accept units, such as `20 ms`. In the editor, the same help appears when a block is selected; `opendynamics blocks <word>` searches it from a terminal.

| Group | Blocks |
|---|---|
| [Sources](#sources) | Time, Constant, Random Noise, Data Profile, Pulse Train, Ramp, Sine, Step |
| [Math](#math) | Unit Conversion, Demux, Expression, Gain, Math Function, Matrix Gain, Mux, Product, Selector, Sum |
| [Logic](#logic) | Compare, Logic, Minimum or Maximum, Switch |
| [Nonlinear](#nonlinear) | Dead Zone, Lookup Table, Lookup Table 2-D, Quantizer, Rate Limiter, Relay, Saturation |
| [Continuous](#continuous) | Transport Delay, Derivative, First-Order Plant, Integrator, State Space, Transfer Function |
| [Discrete](#discrete) | Discrete Delay, Discrete Integrator, Discrete Rate Limiter, Discrete State Space, Discrete Transfer Function, Rate Transition, Unit Delay, Sample and Hold |
| [Controllers](#controllers) | Discrete PID, Luenberger Observer, PID Controller, State Feedback |
| [Plants](#plants) | Cart and Pole, DC Motor, Inverted Pendulum, PM Synchronous Machine |
| [Displays](#displays) | Scope, Terminator |
| [Structure](#structure) | Input Port, Note, Output Port, Subsystem |
| [Electrical](#electrical) | Current Sensor, Capacitor, Current Source, Ground, Inductor, Phase Splitter, Resistor, Voltage Source, Voltage Sensor |
| [Three-Phase](#three-phase) | Capacitor Bank, Grid Converter, Three-Phase Grid, Three-Phase Line, Three-Phase Load, Transformer |
| [Machines](#machines) | DC Machine, Induction Machine, Permanent-Magnet Machine, Synchronous Reluctance Machine, Synchronous Machine, Wound-Rotor Machine |
| [Drives](#drives) | Field-Oriented Controller, Induction Motor Controller, Inverter, Electric Drive (system level) |
| [Rotation](#rotation) | Flexible Shaft, Gear, Inertia, Mechanical Load, Speed Sensor, Torque Source, Wind Turbine |
| [Grids with phasors](#grids-with-phasors) | Bus, Line, Grid Load, Grid Settings, Shunt, Stiff Grid, Grid Transformer |
| [Vehicle](#vehicle) | Traction Battery, Drive Cycle, Driver, Vehicle Body |
| [Microgrid](#microgrid) | DC Bus, Energy Management |
| [Power devices](#power-devices) | Reversible Drive, Signed Generator, Dispatchable Generator, Grid Connection, Load, PV Generator, PV Array |
| [Storage](#storage) | Battery, Battery Cell, Bidirectional Converter, Energy Store, Supercapacitor, Supercapacitor Cell |
| [Electrical library](#electrical-library) | Passive parts, Controlled sources, Sources with terminals, Valves, Connections, Circuits as blocks, Nonlinear parts, Pulses, Transforms, Measurements, Sources, Logic and time, Filters, Controllers, Machines with signals, Shafts and loads, Machine measurements, Machine control, Motors, Bridges, Control pieces, Exciters, Stabilisers, Governors, Machines for grids, Networks, Lines, Converters, Switches, Transformers, Storage with terminals, Storage with signals, Protection, Loads and impedances, Meters, Heat, Motion, Magnetism, Actuators, Sensors, Amplifiers, Logic circuits, Light |

## Sources

### Constant

`control.constant` · A constant value or vector.

Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Value | `value` | [1] |  |  |
| Unit | `unit` | – |  | Unit of the output. Leave empty for a plain number. |

### Data Profile

`control.profile` · Plays back recorded or synthetic data. Interval data are held (zero-order hold) unless linear interpolation is chosen.

Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Data | `data` | data |  | Timestamps in seconds with values, typed in or read from a CSV file next to the model. |
| Unit | `unit` | – |  | Unit of the output. Leave empty for a plain number. |

### Pulse Train

`control.pulse` · Periodic rectangular pulses.

Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Amplitude | `amplitude` | 1 |  |  |
| Period | `period` | 1 | s |  |
| Duty cycle | `duty` | 0.5 |  |  |
| Delay | `delay` | 0 | s |  |
| Unit | `unit` | – |  | Unit of the output. Leave empty for a plain number. |

### Ramp

`control.ramp` · Constant until the start time, then rises with the given slope.

Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Slope | `slope` | 1 | 1/s |  |
| Start time | `time` | 0 | s |  |
| Initial value | `initial` | 0 |  |  |
| Unit | `unit` | – |  | Unit of the output. Leave empty for a plain number. |

### Random Noise

`control.noise` · Gaussian samples, held between ticks. The sequence depends only on the run seed, the block path and the stream, so runs are repeatable.

Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Mean | `mean` | 0 |  |  |
| Standard deviation | `std` | 1 |  |  |
| Sample time | `Ts` | 0.1 | s | Period between samples. |
| Sample offset | `offset` | 0 | s | Time of the first sample. |
| Stream | `stream` | 0 |  | Different streams give independent sequences for the same run seed. |
| Unit | `unit` | – |  | Unit of the output. Leave empty for a plain number. |

### Sine

`control.sine` · y = bias + amplitude·sin(ω t + φ).

Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Amplitude | `amplitude` | 1 |  |  |
| Angular frequency | `frequency` | 1 | rad/s |  |
| Phase | `phase` | 0 | rad |  |
| Bias | `bias` | 0 |  |  |
| Unit | `unit` | – |  | Unit of the output. Leave empty for a plain number. |

### Step

`control.step` · Switches from the initial to the final value at the step time. At exactly the step time the output already has its final value.

Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Step time | `time` | 0 | s |  |
| Initial value | `initial` | 0 |  |  |
| Final value | `final` | 1 |  |  |
| Unit | `unit` | – |  | Unit of the output. Leave empty for a plain number. |

### Time

`control.clock` · The simulation time.

Outputs: `y` [s]

## Math

### Demux

`control.demux` · Splits a vector into parts of the given sizes.

Inputs: `u`  
Outputs: `y1`, `y2`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Sizes | `sizes` | [1, 1] |  |  |

### Expression

`control.expression` · Evaluates a formula in the inputs u1, u2, … and time t. Only arithmetic, comparisons and elementary functions are understood; the text is parsed, never run as a program.

Inputs: `u1`, `u2`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Formula | `expr` | u1^2 + sin(u2) |  |  |
| Inputs | `n` | 2 |  |  |

### Gain

`control.gain` · Multiplies its input by K. For a vector input, K may be a scalar or one gain per element.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Gain K | `K` | [1] |  |  |
| Output unit | `unit` | – |  | Unit of the output; the gain carries the ratio. |

### Math Function

`control.math` · An elementary function applied to each element.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Function | `fn` | sin |  | one of: abs, cos, exp, log, sign, sin, sqrt, square, tan, tanh. |

### Matrix Gain

`control.matrix_gain` · Multiplies a vector by a matrix.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Matrix K | `K` | [[1, 0]] |  |  |

### Mux

`control.mux` · Stacks its inputs into one vector.

Inputs: `u1`, `u2`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Inputs | `n` | 2 |  |  |

### Product

`control.product` · Multiplies (*) or divides (/) its inputs in order.

Inputs: `u1`, `u2`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Operations | `ops` | ** |  |  |

### Selector

`control.selector` · Picks elements of a vector by position, starting at 1.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Elements | `index` | [1] |  |  |
| Input width | `width` | 2 |  |  |

### Sum

`control.sum` · Adds or subtracts its inputs. Write one sign per input, for example +- for a feedback comparison. All inputs must share a unit.

Inputs: `u1`, `u2`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Signs | `signs` | +- |  |  |

### Unit Conversion

`control.convert` · Converts between units of the same quantity.

Inputs: `u` [rpm]  
Outputs: `y` [rad/s]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| From | `from` | rpm |  |  |
| To | `to` | rad/s |  |  |

## Logic

### Compare

`control.compare` · 1 while the comparison of input a with input b holds, else 0. An open input b counts as the threshold given here.

Inputs: `a`, `b`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Comparison | `op` | > |  | one of: >, >=, <, <=. |
| Threshold | `threshold` | 0 |  | Used while input b is not connected. |

### Logic

`control.logic` · Combines conditions. Any value other than 0 counts as true; the output is 1 or 0.

Inputs: `u1`, `u2`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Operation | `op` | and |  | one of: and, or, xor, not. |
| Inputs | `n` | 2 |  |  |

### Minimum or Maximum

`control.minmax` · The smallest or largest of its inputs.

Inputs: `u1`, `u2`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Take the | `op` | min |  | one of: min, max. |
| Inputs | `n` | 2 |  |  |

### Switch

`control.switch` · Passes input a while the condition is at or above the threshold, else input b. The instant of change is located exactly.

Inputs: `a`, `c`, `b`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Threshold | `threshold` | 0.5 |  |  |

## Nonlinear

### Dead Zone

`control.deadzone` · Zero inside the band, offset outside it.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Lower limit | `lower` | -1 |  |  |
| Upper limit | `upper` | 1 |  |  |

### Lookup Table

`control.lookup` · Straight lines between the given points. Passing a point is located exactly.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Input points | `x` | [0, 1, 2] |  | Increasing. |
| Output values | `y` | [0, 1, 1.5] |  |  |
| Beyond the ends | `outside` | hold |  | one of: hold, extend. hold keeps the end value, extend continues the last line. |

### Lookup Table 2-D

`control.lookup2` · A table in two inputs, bilinear between points and held at its edges.

Inputs: `u`, `v`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Points of input u | `x` | [0, 1] |  |  |
| Points of input v | `y` | [0, 1] |  |  |
| Values | `z` | [[0, 0], [0, 1]] |  | One row for each point of u, one column for each point of v. |

### Quantizer

`control.quantizer` · Rounds to the nearest multiple of a step, as an encoder or converter does.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Step | `q` | 0.1 |  |  |

### Rate Limiter

`control.rate_limiter` · Follows its input no faster than the given rates. Within them it follows with the short time constant Tf, which a continuous model needs.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Fastest rise | `up` | 1 | 1/s |  |
| Fastest fall | `down` | 1 | 1/s | Given as a positive number. |
| Following time Tf | `Tf` | 0.001 | s |  |
| Initial output | `y0` | 0 |  |  |

### Relay

`control.relay` · Switches on above one threshold and off below a lower one. The gap prevents endless switching.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Switch-on point | `on` | 0.5 |  |  |
| Switch-off point | `off` | -0.5 |  |  |
| Output when on | `yon` | 1 |  |  |
| Output when off | `yoff` | 0 |  |  |

### Saturation

`control.saturation` · Limits its input to a range. Reaching or leaving a limit is located exactly.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Lower limit | `lower` | -1 |  |  |
| Upper limit | `upper` | 1 |  |  |

## Continuous

### Derivative

`control.derivative` · The slope of its input, smoothed by a first-order filter. An exact derivative of a jump would be infinite.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Filter time Tf | `Tf` | 0.01 | s |  |
| Initial input | `x0` | 0 |  |  |

### First-Order Plant

`control.first_order` · A plant with one time constant.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Static gain K | `K` | 1 |  |  |
| Time constant τ | `tau` | 1 | s |  |
| Initial output | `x0` | 0 |  |  |

### Integrator

`control.integrator` · Accumulates its input over time. Optional limits stop the state at a boundary, and an optional reset input restores the initial value.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Initial value | `x0` | [0] |  |  |
| Limit output | `limited` | false |  |  |
| Lower limit | `lower` | -1.0e6 |  |  |
| Upper limit | `upper` | 1.0e6 |  |  |
| Reset | `reset` | none |  | one of: none, rising, falling. Reset when the reset input crosses zero in this direction. |
| Reset value from input | `external` | false |  |  |

### State Space

`control.state_space` · A linear system in state-space form with any number of inputs and outputs. Large sparse A matrices are stored sparsely.

Inputs: `u`  
Outputs: `y`, `x`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| A | `A` | [[0, 1], [-1, -1]] |  |  |
| B | `B` | [[0], [1]] |  |  |
| C | `C` | [[1, 0]] |  |  |
| D | `D` | [[0]] |  |  |
| Initial state | `x0` | [0] |  |  |

### Transfer Function

`control.transfer_function` · A rational transfer function in s, coefficients from the highest power down. Realised in controllable canonical form, starting at rest.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Numerator | `num` | [1] |  |  |
| Denominator | `den` | [1, 1] |  |  |

### Transport Delay

`control.delay` · Delays a smooth signal. A continuous model cannot hold a history, so this is a Padé approximation: right in phase up to about n/Td rad/s, with ripple after a jump. For a sampled signal use Discrete Delay, which is exact.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Delay | `Td` | 0.1 | s |  |
| Order n | `n` | 4 |  |  |

## Discrete

### Discrete Delay

`control.discrete_delay` · Outputs the input from n samples ago. Exact.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Samples n | `n` | 3 |  |  |
| Initial output | `x0` | 0 |  |  |
| Sample time | `Ts` | 0.1 | s | Period between samples. |
| Sample offset | `offset` | 0 | s | Time of the first sample. |

### Discrete Integrator

`control.discrete_integrator` · Accumulates samples with the chosen rule.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Gain | `K` | 1 |  |  |
| Initial value | `x0` | 0 |  |  |
| Rule | `method` | forward |  | one of: forward, backward, trapezoidal. |
| Sample time | `Ts` | 0.1 | s | Period between samples. |
| Sample offset | `offset` | 0 | s | Time of the first sample. |

### Discrete Rate Limiter

`control.discrete_rate_limiter` · Changes by at most rate times sample time in each sample.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Fastest rise | `up` | 1 | 1/s |  |
| Fastest fall | `down` | 1 | 1/s | Given as a positive number. |
| Initial output | `y0` | 0 |  |  |
| Sample time | `Ts` | 0.1 | s | Period between samples. |
| Sample offset | `offset` | 0 | s | Time of the first sample. |

### Discrete State Space

`control.discrete_state_space` · A sampled linear system.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| A | `A` | [[0.9]] |  |  |
| B | `B` | [[0.1]] |  |  |
| C | `C` | [[1]] |  |  |
| D | `D` | [[0]] |  |  |
| Initial state | `x0` | [0] |  |  |
| Sample time | `Ts` | 0.1 | s | Period between samples. |
| Sample offset | `offset` | 0 | s | Time of the first sample. |

### Discrete Transfer Function

`control.discrete_tf` · A rational transfer function in z, coefficients from the highest power down.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Numerator | `num` | [0.1] |  |  |
| Denominator | `den` | [1, -0.9] |  |  |
| Sample time | `Ts` | 0.1 | s | Period between samples. |
| Sample offset | `offset` | 0 | s | Time of the first sample. |

### Rate Transition

`control.rate_transition` · Carries data from one sample rate to another. At a shared instant the receiver sees the value the sender has just computed, unless the one-sample delay is on.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Sample time | `Ts` | 0.1 | s | Period between samples. |
| Sample offset | `offset` | 0 | s | Time of the first sample. |
| Add one-sample delay | `delay` | false |  | Output the value from the previous receiving sample. Use it when the slow side must not depend on the fast side within the same instant. |
| Initial output | `y0` | 0 |  |  |

### Sample and Hold

`control.zoh` · Samples its input at every tick and holds it until the next.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Sample time | `Ts` | 0.1 | s | Period between samples. |
| Sample offset | `offset` | 0 | s | Time of the first sample. |
| Output before the first sample | `y0` | 0 |  |  |

### Unit Delay

`control.unit_delay` · Outputs the input from the previous sample.

Inputs: `u`  
Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Initial output | `x0` | [0] |  |  |
| Sample time | `Ts` | 0.1 | s | Period between samples. |
| Sample offset | `offset` | 0 | s | Time of the first sample. |

## Controllers

### Discrete PID

`control.discrete_pid` · Sampled PID with the same terms as the continuous one. The output is computed first, limited, and only then is the integral updated.

Inputs: `r`, `y`  
Outputs: `u`, `v`, `I`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Proportional gain Kp | `Kp` | 1 |  |  |
| Integral gain Ki | `Ki` | 1 | 1/s | Integral action is Ki ∫ e dt, so Ki = Kp/Ti. |
| Derivative gain Kd | `Kd` | 0 | s |  |
| Derivative filter Tf | `Tf` | 0.01 | s | Time constant of the first-order filter on the derivative. |
| Setpoint weight b | `b` | 1 |  | Fraction of the reference seen by the proportional term. |
| Derivative setpoint weight c | `c` | 0 |  | 0 differentiates only the measurement, 1 differentiates the error. |
| Lower limit | `lower` | -1.0e6 |  |  |
| Upper limit | `upper` | 1.0e6 |  |  |
| Anti-windup | `antiwindup` | conditional |  | one of: none, conditional, back-calculation. |
| Tracking time Tt | `Tt` | 1 | s | Back-calculation only. |
| Initial integral | `I0` | 0 |  |  |
| Output unit | `unit` | – |  |  |
| Integration rule | `method` | forward |  | one of: forward, backward. forward: the output uses the integral accumulated up to the previous sample. backward: the present error is included. |
| Sample time | `Ts` | 0.1 | s | Period between samples. |
| Sample offset | `offset` | 0 | s | Time of the first sample. |

### Luenberger Observer

`control.observer` · Estimates the state of a linear plant from its input and measured output.

Inputs: `u`, `y`  
Outputs: `xhat`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| A | `A` | [[0, 1], [0, 0]] |  |  |
| B | `B` | [[0], [1]] |  |  |
| C | `C` | [[1, 0]] |  |  |
| Observer gain L | `L` | [[2], [1]] |  |  |
| Initial estimate | `x0` | [0] |  |  |

### PID Controller

`control.pid` · Continuous PID in parallel form with a filtered derivative, output limits and anti-windup. The output is limited after all three terms are added.

Inputs: `r`, `y`  
Outputs: `u`, `v`, `I`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Proportional gain Kp | `Kp` | 1 |  |  |
| Integral gain Ki | `Ki` | 1 | 1/s | Integral action is Ki ∫ e dt, so Ki = Kp/Ti. |
| Derivative gain Kd | `Kd` | 0 | s |  |
| Derivative filter Tf | `Tf` | 0.01 | s | Time constant of the first-order filter on the derivative. |
| Setpoint weight b | `b` | 1 |  | Fraction of the reference seen by the proportional term. |
| Derivative setpoint weight c | `c` | 0 |  | 0 differentiates only the measurement, 1 differentiates the error. |
| Lower limit | `lower` | -1.0e6 |  |  |
| Upper limit | `upper` | 1.0e6 |  |  |
| Anti-windup | `antiwindup` | conditional |  | one of: none, conditional, back-calculation. |
| Tracking time Tt | `Tt` | 1 | s | Back-calculation only. |
| Initial integral | `I0` | 0 |  |  |
| Output unit | `unit` | – |  |  |

### State Feedback

`control.state_feedback` · u = Kr·r − K x. The order of K must match the order of the state vector.

Inputs: `x`, `r`  
Outputs: `u`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Gain K | `K` | [[1, 1]] |  |  |
| Reference gain Kr | `Kr` | 1 |  |  |
| State order | `states` | x1, x2 |  | For documentation: the names of the states in the order K expects them. |

## Plants

### Cart and Pole

`control.cart_pole` · A pole with a point mass at its tip, hinged on a cart that a force pushes. The angle is measured from upright, where the equilibrium is unstable.

Inputs: `F` [N]  
Outputs: `x` [m], `theta` [rad], `state`, `v` [m/s], `w` [rad/s], `a` [m/s²]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Cart mass | `M` | 1 | kg |  |
| Pole mass | `m` | 0.1 | kg |  |
| Pole length | `l` | 0.5 | m |  |
| Cart friction | `b` | 0 | N·s/m |  |
| Gravity | `g` | 9.81 | m/s² |  |
| Initial position | `x0` | 0 | m |  |
| Initial speed | `v0` | 0 | m/s |  |
| Initial angle | `theta0` | 0.1 | rad |  |
| Initial angular speed | `w0` | 0 | rad/s |  |

### DC Motor

`control.dc_motor` · Permanent-magnet DC machine. Positive load torque opposes positive rotation; with it negative, the shaft drives the machine and it generates.

Inputs: `v` [V], `tau` [N·m]  
Outputs: `w` [rad/s], `i` [A], `torque` [N·m], `loss` [W], `p` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Armature resistance | `R` | 2 | Ω |  |
| Armature inductance | `L` | 0.1 | H |  |
| Inertia | `J` | 0.01 | kg·m² |  |
| Viscous friction | `b` | 0.01 | N·m·s/rad |  |
| Machine constant ke = kt | `k` | 0.1 | V·s/rad | In SI units the back-EMF and torque constants are the same number. |
| Initial current | `i0` | 0 | A |  |
| Initial speed | `w0` | 0 | rad/s |  |

### Inverted Pendulum

`control.pendulum` · A torque-driven pendulum. The angle is measured from upright, where the equilibrium is unstable.

Inputs: `tau` [N·m]  
Outputs: `theta` [rad], `w` [rad/s], `x`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Mass | `m` | 0.2 | kg |  |
| Length | `l` | 0.5 | m |  |
| Friction | `b` | 0.01 | N·m·s/rad |  |
| Gravity | `g` | 9.81 | m/s² |  |
| Initial angle | `theta0` | 0.1 | rad |  |
| Initial speed | `w0` | 0 | rad/s |  |

### PM Synchronous Machine

`control.pmsm` · A permanent-magnet synchronous machine in rotor coordinates with sinusoidal flux. Voltages and currents are peak phase values (amplitude-invariant transformation). Positive load torque opposes positive rotation.

Inputs: `vd` [V], `vq` [V], `tau` [N·m]  
Outputs: `w` [rad/s], `id` [A], `iq` [A], `torque` [N·m], `p` [W], `loss` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Phase resistance | `R` | 0.5 | Ω |  |
| Inductance Ld | `Ld` | 0.004 | H |  |
| Inductance Lq | `Lq` | 0.006 | H |  |
| Magnet flux linkage | `psi` | 0.12 | V·s/rad |  |
| Pole pairs | `pp` | 4 |  |  |
| Inertia | `J` | 0.002 | kg·m² |  |
| Viscous friction | `b` | 0.0005 | N·m·s/rad |  |
| Initial speed | `w0` | 0 | rad/s |  |

## Displays

### Scope

`control.scope` · Plots its inputs in the scope panel. Traces are recorded at the run's output interval.

Inputs: `u1`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Inputs | `n` | 1 |  |  |

### Terminator

`control.terminator` · Marks an output as deliberately unused.

Inputs: `u`

## Structure

### Input Port

`core.inport` · A terminal on the left of the enclosing subsystem.

Outputs: `y`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Label | `label` | port |  |  |
| Kind | `kind` | signal |  | one of: signal, power, electrical, phases, shaft, ac, grid, rotation, translation, heat, magnetic. |

### Note

`core.note` · Text on the diagram.

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Text | `text` | Note |  |  |

### Output Port

`core.outport` · A terminal on the right of the enclosing subsystem.

Inputs: `u`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Label | `label` | port |  |  |
| Kind | `kind` | signal |  | one of: signal, power, electrical, phases, shaft, ac, grid, rotation, translation, heat, magnetic. |

### Subsystem

`core.subsystem` · Groups blocks. Add Input Port and Output Port blocks inside to create terminals.

## Electrical

### Capacitor

`electrical.capacitor` · Linear capacitor. Voltage is v₊ − v₋ and positive current enters the + pin.

Inputs: `p`  
Outputs: `n`, `v` [V], `i` [A]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Capacitance | `C` | 0.001 | F |  |
| Initial voltage | `x0` | 0 | V |  |

### Current Sensor

`electrical.ammeter` · Measures the current through it without a voltage drop. Voltage is v₊ − v₋ and positive current enters the + pin.

Inputs: `p`  
Outputs: `n`, `v` [V], `i` [A]

### Current Source

`electrical.current_source` · Drives the current given by its signal input out of the + pin. Voltage is v₊ − v₋ and positive current enters the + pin.

Inputs: `p`, `u` [A]  
Outputs: `n`, `v` [V], `i` [A]

### Ground

`electrical.ground` · The reference potential. Each separate circuit needs one. It also holds what moves: joined to a shaft or to something that moves in a line, it is a wall that stands still.

Inputs: `p`

### Inductor

`electrical.inductor` · Linear inductor. Voltage is v₊ − v₋ and positive current enters the + pin.

Inputs: `p`  
Outputs: `n`, `v` [V], `i` [A]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Inductance | `L` | 0.001 | H |  |
| Initial current | `x0` | 0 | A |  |

### Phase Splitter

`electrical.phase_splitter` · Leads three phases to single pins and back. Crossing two single wires changes the order of the phases.

Inputs: `abc`  
Outputs: `a`, `b`, `c`

### Resistor

`electrical.resistor` · Linear resistor. Voltage is v₊ − v₋ and positive current enters the + pin.

Inputs: `p`  
Outputs: `n`, `v` [V], `i` [A]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Resistance | `R` | 1000 | Ω |  |

### Voltage Sensor

`electrical.voltmeter` · Measures a voltage without drawing current. Voltage is v₊ − v₋ and positive current enters the + pin.

Inputs: `p`  
Outputs: `n`, `v` [V], `i` [A]

### Voltage Source

`electrical.voltage_source` · Holds the voltage given by its signal input. Voltage is v₊ − v₋ and positive current enters the + pin.

Inputs: `p`, `u` [V]  
Outputs: `n`, `v` [V], `i` [A]

## Three-Phase

### Capacitor Bank

`ac.capacitor` · Capacitors that supply reactive power, for example to an induction machine. At the end of a line they hold the voltage. Directly on a stiff grid their charging current after a voltage step is left out.

Inputs: `ac`  
Outputs: `q` [var], `i` [A]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Reactive power supplied | `Q` | 5000 | var | At rated voltage and frequency |
| Line voltage | `V` | 400 | V | Between two phases, RMS |
| Frequency | `f` | 50 | Hz |  |

### Grid Converter

`ac.converter` · Joins a DC bus to a three-phase grid. It follows an active and a reactive power reference with a current controller, in both directions, so it can be a rectifier, a solar inverter or a charger that feeds back.

Inputs: `bus`, `pref` [W], `qref` [var]  
Outputs: `ac`, `p` [W], `pac` [W], `q` [var], `i` [A], `loss` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Rated power | `S` | 20000 | VA |  |
| Rated line voltage | `V` | 400 | V | Sets the current limit together with the rated power. |
| Efficiency | `eta` | 0.97 |  |  |
| Current response time | `tau` | 0.002 | s |  |

### Three-Phase Grid

`ac.grid` · A stiff public grid: balanced voltages of fixed size and frequency. Join a Three-Phase Line to it for a weak grid. The optional input scales the voltage, for example to 0.5 during a sag.

Inputs: `level`  
Outputs: `ac`, `p` [W], `q` [var], `i` [A]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Line voltage | `V` | 400 | V | Between two phases, RMS |
| Frequency | `f` | 50 | Hz |  |
| Phase angle | `angle` | 0 | deg |  |

### Three-Phase Line

`ac.line` · Resistance and inductance in series, per phase: a cable, a filter or the impedance of a weak grid. A capacitor bank or a resistive load has to hold the voltage at its far end.

Inputs: `a`  
Outputs: `b`, `i` [A], `loss` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Resistance | `R` | 0.1 | Ω |  |
| Inductance | `L` | 0.001 | H |  |

### Three-Phase Load

`ac.load` · A balanced load given by the power it takes at rated voltage: a resistance, a resistance with an inductance, or a load that takes the same power whatever the voltage.

Inputs: `ac`  
Outputs: `p` [W], `q` [var], `i` [A]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Behaviour | `kind` | resistive |  | one of: resistive, inductive, power. |
| Active power | `P` | 10000 | W |  |
| Reactive power | `Q` | 3000 | var | Not used by a resistive load. |
| Line voltage | `V` | 400 | V | Between two phases, RMS |
| Frequency | `f` | 50 | Hz |  |

### Transformer

`ac.transformer` · A three-phase transformer with its short-circuit impedance. The magnetising current and the phase shift of a delta winding are left out. The voltage at the far side needs a capacitor bank or a resistive load.

Inputs: `a`  
Outputs: `b`, `i` [A], `loss` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Rated power | `S` | 100000 | VA |  |
| Line voltage at a | `V1` | 20000 | V |  |
| Line voltage at b | `V2` | 400 | V |  |
| Short-circuit voltage | `uk` | 0.04 | pu |  |
| Resistive part of it | `ur` | 0.01 | pu |  |
| Frequency | `f` | 50 | Hz |  |

## Machines

### DC Machine

`machine.dc` · A commutator machine on a shaft with magnets or a field winding. A series winding gives a high starting torque and runs away without load; a shunt winding holds the speed. The flux is proportional to the field current.

Inputs: `v` [V]  
Outputs: `shaft`, `w` [rad/s], `i` [A], `ifield` [A], `torque` [N·m], `p` [W], `loss` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Field | `field` | magnets |  | one of: magnets, series, shunt. |
| Armature resistance | `Ra` | 0.5 | Ω |  |
| Armature inductance | `La` | 0.005 | H |  |
| Machine constant | `k` | 1 | V·s/rad | With magnets |
| Mutual inductance to the field | `Laf` | 0.05 | H | With a winding: back-EMF = Laf·i_field·ω |
| Field resistance | `Rf` | 0.3 | Ω | A shunt winding needs far more than a series winding |
| Field inductance | `Lf` | 0.01 | H |  |
| Rotor inertia | `J` | 0.1 | kg·m² |  |
| Viscous friction | `b` | 0 | N·m·s/rad |  |
| Initial speed | `w0` | 0 | rad/s |  |

### Induction Machine

`machine.induction` · A squirrel-cage asynchronous machine, the most common industrial motor and the generator of simple wind turbines. The fluxes are states, so start-up currents and voltage sags are included. Saturation and iron loss are not.

Inputs: `ac`  
Outputs: `shaft`, `w` [rad/s], `torque` [N·m], `p` [W], `q` [var], `i` [A], `loss` [W], `slip` [1]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Stator resistance | `Rs` | 0.8 | Ω |  |
| Rotor resistance | `Rr` | 0.6 | Ω |  |
| Stator leakage inductance | `Lls` | 0.004 | H |  |
| Rotor leakage inductance | `Llr` | 0.004 | H |  |
| Magnetising inductance | `Lm` | 0.12 | H |  |
| Pole pairs | `pp` | 2 |  |  |
| At the start | `start` | running |  | one of: running, switched on. running: the fluxes begin at their steady state for the initial speed. switched on: they begin at zero. |
| Rotor inertia | `J` | 0.1 | kg·m² |  |
| Viscous friction | `b` | 0 | N·m·s/rad |  |
| Initial speed | `w0` | 0 | rad/s |  |

### Permanent-Magnet Machine

`machine.pmsm` · A synchronous machine with magnets in the rotor, as in most electric cars. Different inductances in d and q describe buried magnets, which add reluctance torque. Feed it from an Inverter with a Field-Oriented Controller. Saturation and iron loss are not included.

Inputs: `ac`  
Outputs: `shaft`, `w` [rad/s], `torque` [N·m], `p` [W], `q` [var], `i` [A], `loss` [W], `id` [A], `iq` [A]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Stator resistance | `Rs` | 0.02 | Ω |  |
| Inductance Ld | `Ld` | 0.00025 | H |  |
| Inductance Lq | `Lq` | 0.0006 | H |  |
| Magnet flux linkage | `psi` | 0.07 | Wb |  |
| Pole pairs | `pp` | 4 |  |  |
| Initial rotor angle | `delta0` | 0 | deg | Electrical, relative to the network coordinates |
| Rotor inertia | `J` | 0.1 | kg·m² |  |
| Viscous friction | `b` | 0 | N·m·s/rad |  |
| Initial speed | `w0` | 0 | rad/s |  |

### Synchronous Machine

`machine.synchronous` · A machine with a field winding and dampers, as in power stations and ship generators. It must turn at the speed of the network; its load angle grows with the power, and it falls out of step beyond the limit. `excitation` 1 gives rated voltage at no load.

Inputs: `ac`, `e` [pu]  
Outputs: `shaft`, `w` [rad/s], `torque` [N·m], `p` [W], `q` [var], `i` [A], `loss` [W], `delta` [rad], `ifield` [A]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Stator resistance | `Rs` | 0.2 | Ω |  |
| Stator leakage inductance | `Ll` | 0.0015 | H |  |
| Magnetising inductance d | `Lmd` | 0.024 | H |  |
| Magnetising inductance q | `Lmq` | 0.014 | H |  |
| Field resistance | `Rf` | 0.02 | Ω |  |
| Field leakage inductance | `Llf` | 0.0025 | H |  |
| Damper resistance d | `Rkd` | 0.25 | Ω |  |
| Damper leakage d | `Llkd` | 0.0012 | H |  |
| Damper resistance q | `Rkq` | 0.3 | Ω |  |
| Damper leakage q | `Llkq` | 0.0015 | H |  |
| Pole pairs | `pp` | 2 |  |  |
| Line voltage | `V` | 400 | V | Between two phases, RMS |
| Frequency | `f` | 50 | Hz |  |
| Initial load angle | `delta0` | 0 | deg |  |
| At the start | `start` | running |  | one of: running, switched on. running: the fluxes begin at their steady state for the initial speed. switched on: they begin at zero. |
| Rotor inertia | `J` | 0.1 | kg·m² |  |
| Viscous friction | `b` | 0 | N·m·s/rad |  |
| Initial speed | `w0` | 157.08 | rad/s |  |

### Synchronous Reluctance Machine

`machine.reluctance` · A synchronous machine without magnets or rotor windings. Its torque comes only from the difference between the inductances in d and q. Saturation, which matters in real ones, is not included.

Inputs: `ac`  
Outputs: `shaft`, `w` [rad/s], `torque` [N·m], `p` [W], `q` [var], `i` [A], `loss` [W], `id` [A], `iq` [A]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Stator resistance | `Rs` | 0.5 | Ω |  |
| Inductance Ld | `Ld` | 0.12 | H |  |
| Inductance Lq | `Lq` | 0.03 | H |  |
| Pole pairs | `pp` | 2 |  |  |
| Initial rotor angle | `delta0` | 0 | deg | Electrical, relative to the network coordinates |
| Rotor inertia | `J` | 0.1 | kg·m² |  |
| Viscous friction | `b` | 0 | N·m·s/rad |  |
| Initial speed | `w0` | 0 | rad/s |  |

### Wound-Rotor Machine

`machine.wound_rotor` · An asynchronous machine with slip rings. Add resistance to the rotor for a gentle start, or feed the rotor with a voltage as in a doubly fed wind generator. Rotor quantities are referred to the stator and given in the rotating coordinates of the network.

Inputs: `ac`, `vrd` [V], `vrq` [V]  
Outputs: `shaft`, `w` [rad/s], `torque` [N·m], `p` [W], `q` [var], `i` [A], `loss` [W], `slip` [1], `pr` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Stator resistance | `Rs` | 0.8 | Ω |  |
| Rotor resistance | `Rr` | 0.6 | Ω |  |
| Stator leakage inductance | `Lls` | 0.004 | H |  |
| Rotor leakage inductance | `Llr` | 0.004 | H |  |
| Magnetising inductance | `Lm` | 0.12 | H |  |
| Pole pairs | `pp` | 2 |  |  |
| External rotor resistance | `Rext` | 0 | Ω |  |
| At the start | `start` | running |  | one of: running, switched on. running: the fluxes begin at their steady state for the initial speed. switched on: they begin at zero. |
| Rotor inertia | `J` | 0.1 | kg·m² |  |
| Viscous friction | `b` | 0 | N·m·s/rad |  |
| Initial speed | `w0` | 0 | rad/s |  |

## Drives

### Electric Drive (system level)

`drive.motor` · Motor, inverter and torque control as one block, for studies over minutes and hours. It delivers the torque asked for within its torque and power ratings, after a short delay, and its losses follow a formula. Use an Inverter with a machine and a controller to see currents and voltages.

Inputs: `bus`, `torque` [N·m]  
Outputs: `shaft`, `w` [rad/s], `p` [W], `t` [N·m], `limit` [N·m], `eff` [1], `loss` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Largest torque | `Tmax` | 250 | N·m |  |
| Largest power | `Pmax` | 100000 | W |  |
| Torque response time | `tau` | 0.05 | s |  |
| Rotor inertia | `J` | 0.05 | kg·m² |  |
| Initial speed | `w0` | 0 | rad/s |  |
| Constant loss | `P0` | 150 | W |  |
| Copper loss | `kc` | 0.08 |  | W/(N·m)², times the square of the torque |
| Iron and friction loss | `ki` | 0.6 |  | W·s/rad, times the speed |
| Windage and eddy loss | `kw` | 0.0008 |  | W·s²/rad², times the square of the speed |

### Field-Oriented Controller

`drive.foc` · Makes a permanent-magnet or reluctance machine follow a torque with the least current. Above the speed where the voltage runs out it weakens the field. The machine data are the controller's estimates and may differ from the machine.

Inputs: `torque` [N·m], `w` [rad/s], `i` [A], `vbus` [V]  
Outputs: `v` [V], `wf` [rad/s], `idref` [A], `iqref` [A]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Stator resistance | `Rs` | 0.02 | Ω |  |
| Inductance Ld | `Ld` | 0.00025 | H |  |
| Inductance Lq | `Lq` | 0.0006 | H |  |
| Magnet flux linkage | `psi` | 0.07 | Wb |  |
| Pole pairs | `pp` | 4 |  |  |
| Current loop bandwidth | `bandwidth` | 2000 | rad/s |  |
| Current limit | `Imax` | 400 | A | Length of the current vector: the peak phase value |
| Voltage kept in reserve | `reserve` | 0.05 | 1 | Field weakening begins this far below the voltage limit |
| Field-weakening speed | `weaken` | 200 | 1/s |  |

### Induction Motor Controller

`drive.induction_foc` · Indirect field-oriented control: makes an induction machine follow a torque through an inverter. The slip frequency is computed from the machine data, so wrong data, such as a warm rotor, spoil the torque. The flux is reduced above base speed.

Inputs: `torque` [N·m], `w` [rad/s], `i` [A], `vbus` [V]  
Outputs: `v` [V], `wf` [rad/s], `idref` [A], `iqref` [A], `psi` [Wb]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Stator resistance | `Rs` | 0.8 | Ω |  |
| Rotor resistance | `Rr` | 0.6 | Ω |  |
| Stator leakage inductance | `Lls` | 0.004 | H |  |
| Rotor leakage inductance | `Llr` | 0.004 | H |  |
| Magnetising inductance | `Lm` | 0.12 | H |  |
| Pole pairs | `pp` | 2 |  |  |
| Current loop bandwidth | `bandwidth` | 2000 | rad/s |  |
| Current limit | `Imax` | 25 | A | Length of the current vector: the peak phase value |
| Voltage kept in reserve | `reserve` | 0.05 | 1 | Field weakening begins this far below the voltage limit |
| Rotor flux | `flux` | 0.95 | Wb |  |

### Inverter

`drive.inverter` · A three-phase inverter between a DC bus and one machine or load, averaged over the switching period. It gives the voltage its controller asks for, up to what the DC bus allows with space-vector modulation, and takes the power and its losses from the bus.

Inputs: `bus`, `v` [V], `wf` [rad/s]  
Outputs: `ac`, `i` [A], `p` [W], `use` [1], `loss` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Standby loss | `P0` | 50 | W |  |
| Loss per ampere | `Vce` | 1 | V | Times the length of the current vector: conduction and switching |
| Loss resistance | `Ron` | 0.002 | Ω | Times the square of the length of the current vector |

## Rotation

### Flexible Shaft

`shaft.flexible` · A spring and damper between two shafts, for torsional vibration. Each side needs its own inertia.

Inputs: `a`  
Outputs: `b`, `torque` [N·m], `twist` [rad]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Stiffness | `k` | 1000 | N·m/rad |  |
| Damping | `d` | 1 | N·m·s/rad |  |

### Gear

`shaft.gear` · A rigid gear without play. Side b turns `ratio` times slower than side a and carries `ratio` times the torque, less friction. Friction is given at side a.

Inputs: `a`  
Outputs: `b`, `loss` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Ratio a : b | `ratio` | 9 |  |  |
| Viscous friction at a | `b` | 0 | N·m·s/rad |  |
| Constant drag at a | `drag` | 0 | N·m |  |
| Inertia at a | `J` | 0 | kg·m² |  |

### Inertia

`shaft.inertia` · A rotating mass such as a flywheel or a rotor. Parts wired to the same shaft turn together, and their inertias add up.

Inputs: `shaft`  
Outputs: `w` [rad/s]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Inertia | `J` | 0.1 | kg·m² |  |
| Viscous friction | `b` | 0 | N·m·s/rad |  |
| Initial speed | `w0` | 0 | rad/s |  |

### Mechanical Load

`shaft.load` · A torque that opposes rotation: constant like a hoist, proportional to speed, or growing with its square like a fan or pump.

Inputs: `shaft`, `scale`  
Outputs: `p` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Behaviour | `kind` | fan |  | one of: fan, constant, viscous. |
| Torque at rated speed | `T` | 10 | N·m |  |
| Rated speed | `wn` | 150 | rad/s |  |

### Speed Sensor

`shaft.sensor` · Reads the speed of a shaft without loading it.

Inputs: `shaft`  
Outputs: `w` [rad/s]

### Torque Source

`shaft.torque` · Puts a torque given by a signal on the shaft. A negative value brakes positive rotation.

Inputs: `tau` [N·m]  
Outputs: `shaft`, `p` [W]

### Wind Turbine

`shaft.wind_turbine` · A rotor in the wind. Its efficiency depends on the ratio of blade-tip speed to wind speed and on the blade angle, and peaks at 0.48 for a ratio of 8.1. Connect a gear to reach the speed of a generator.

Inputs: `wind` [m/s], `pitch` [deg]  
Outputs: `shaft`, `p` [W], `cp` [1], `tip` [1]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Blade length | `R` | 10 | m |  |
| Air density | `rho` | 1.225 | kg/m³ |  |
| Inertia | `J` | 5000 | kg·m² |  |
| Initial speed | `w0` | 0 | rad/s |  |

## Grids with phasors

### Bus

`grid.bus` · A place in a grid with one voltage. Join lines, transformers, machines and loads to it. The load flow shows its voltage.

Inputs: `bus`  
Outputs: `v` [pu], `angle` [deg], `v2` [pu], `v0` [pu]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Short circuit | `fault` | none |  | one of: none, three phases, one phase to ground, two phases, two phases to ground. Between which conductors. For anything but three phases, each machine and line needs its values for unbalanced faults. |
| Begins | `fault_from` | 1 | s | Seconds from the start of the run |
| Ends | `fault_to` | 1.1 | s | Seconds from the start of the run |
| Resistance | `fault_R` | 0 | pu |  |
| Reactance | `fault_X` | 0 | pu |  |

### Grid Load

`grid.load` · What a town or a plant takes. The load flow uses its power as it stands. In the run, the part without a constant current or power is an impedance.

Inputs: `bus`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Active power | `P` | 50 | MW |  |
| Reactive power | `Q` | 15 | Mvar |  |
| Share with constant current | `current` | 0 |  |  |
| Share with constant power | `power` | 0 |  |  |
| Off for a time | `out` | false |  |  |
| From | `out_from` | 1 | s |  |
| To | `out_to` | 0 | s | 0 means until the end of the run |

### Grid Settings

`grid.settings` · What holds for all grids with phasors in the model. Without this block, the base is 100 MVA.

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Base power | `base` | 100 | MVA |  |
| Loads act as impedances below | `lowest` | 0.7 | pu |  |
| Neutrals of loads and shunts are grounded | `grounded` | false |  | Then they carry current in faults to ground |

### Grid Transformer

`grid.transformer` · A transformer between two buses, with a tap and a phase shift on side a.

Inputs: `a`  
Outputs: `b`, `Pa` [MW], `Qa` [Mvar], `Pb` [MW], `Qb` [Mvar]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Resistance | `R` | 0 | pu |  |
| Reactance | `X` | 0.1 | pu |  |
| Tap ratio at a | `ratio` | 1 |  | Voltage of a per voltage of b without load, both in per unit |
| Phase shift | `shift` | 0 | deg | Of side a ahead of side b |
| Open for a time | `out` | false |  |  |
| From | `out_from` | 1 | s |  |
| To | `out_to` | 0 | s | 0 means until the end of the run |
| Windings | `connection` | YNd |  | one of: YNyn, YNd, dYN, none. Which stars are grounded, side a first. Only faults to ground need it. |
| Resistance | `R0` | 0 | pu |  |
| Reactance | `X0` | 0 | pu | With 0 for both, those of the transformer count |

### Line

`grid.line` · A line or cable between two buses, with half of its charging at each end. A short circuit can lie along it, and it can be open for a time.

Inputs: `a`  
Outputs: `b`, `Pa` [MW], `Qa` [Mvar], `Pb` [MW], `Qb` [Mvar]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Resistance | `R` | 0.01 | pu |  |
| Reactance | `X` | 0.1 | pu |  |
| Charging | `B` | 0 | pu | Susceptance of the whole line |
| Short circuit | `fault` | none |  | one of: none, three phases, one phase to ground, two phases, two phases to ground. Between which conductors. For anything but three phases, each machine and line needs its values for unbalanced faults. |
| Place | `place` | 0.5 |  | As a part of the length, from the first end |
| Begins | `fault_from` | 1 | s | Seconds from the start of the run |
| Ends | `fault_to` | 1.1 | s | Seconds from the start of the run |
| Resistance | `fault_R` | 0 | pu |  |
| Reactance | `fault_X` | 0 | pu |  |
| Open for a time | `out` | false |  |  |
| From | `out_from` | 1 | s |  |
| To | `out_to` | 0 | s | 0 means until the end of the run |
| Resistance | `R0` | 0 | pu |  |
| Reactance | `X0` | 0 | pu | Needed for faults to ground, often two to four times that of the line |
| Charging | `B0` | 0 | pu |  |

### Shunt

`grid.shunt` · A capacitor bank or a reactor at a bus. Its power grows with the square of the voltage.

Inputs: `bus`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Reactive power | `Q` | 20 | Mvar | Given at rated voltage. Above 0 a capacitor, below 0 a reactor |
| Losses | `P` | 0 | MW | At rated voltage |

### Stiff Grid

`grid.source` · The rest of a large grid: a voltage that nothing changes. It gives or takes whatever the others leave.

Inputs: `bus`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Voltage | `V` | 1 | pu |  |
| Angle | `angle` | 0 | deg | Counts only for the first stiff grid of a network. The load flow finds the others |
| Active power | `P` | 0 | MW | What a second stiff grid gives. The first one balances the network |

## Vehicle

### Drive Cycle

`ev.cycle` · A speed to follow: the European urban cycle (195 s), the extra-urban one (400 s), or four urban and one extra-urban (1180 s). Pauses for changing gear are left out, so it is not for certification. Use a Data Profile for your own.

Outputs: `v` [m/s]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Cycle | `cycle` | urban |  | one of: urban, extra-urban, combined. |
| Speed scale | `scale` | 1 |  |  |
| Repeat | `repeat` | false |  |  |

### Driver

`ev.driver` · Follows a speed with the motor and the brakes. Slowing down is left to the motor as far as its torque allows, which returns energy to the battery; the friction brakes do the rest, and take over completely near standstill.

Inputs: `vref` [m/s], `v` [m/s]  
Outputs: `torque` [N·m], `brake` [N], `force` [N]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Vehicle mass | `m` | 1600 | kg | An estimate, used to anticipate the force |
| Reaction | `Kp` | 4 | 1/s | Acceleration asked for per speed error |
| Correction | `Ki` | 1 |  | 1/s²: removes a lasting error |
| Wheel radius | `r` | 0.32 | m |  |
| Gear ratio | `ratio` | 9 |  |  |
| Largest motor torque | `Tmax` | 250 | N·m |  |
| Largest braking torque of the motor | `Tregen` | 120 | N·m | 0 turns energy recovery off |
| Recovery fades out below | `vfade` | 2 | m/s |  |
| Largest brake force | `Fbrake` | 12000 | N |  |

### Traction Battery

`ev.battery` · A battery pack connected directly to the DC bus, as in an electric car: the bus follows the battery voltage. Give the bus a capacitance of a few millifarads and a matching initial voltage. Ageing, temperature and the limits of a battery manager are not included.

Inputs: `bus`  
Outputs: `soc` [1], `i` [A], `p` [W], `used` [J], `loss` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Capacity | `energy` | 50 | kWh | Energy between empty and full at open circuit |
| Initial state of charge | `soc0` | 0.8 |  |  |
| Open-circuit voltage | `ocv` | [300, 340, 352, 362, 378, 400] | V | At equally spaced states of charge from empty to full |
| Resistance | `R` | 0.06 | Ω |  |

### Vehicle Body

`ev.vehicle` · A road vehicle moving straight ahead on its driven axle: air drag, rolling resistance, slope and friction brakes. Wheels do not slip, and weight shift between axles is not included.

Inputs: `shaft`, `brake` [N], `slope` [1], `wind` [m/s]  
Outputs: `v` [m/s], `x` [m], `height` [m], `air` [N], `roll` [N], `resist` [N], `friction` [N]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Mass | `m` | 1600 | kg |  |
| Wheel radius | `r` | 0.32 | m |  |
| Drag area Cd·A | `CdA` | 0.62 | m² |  |
| Rolling resistance | `Crr` | 0.01 | 1 |  |
| Inertia of all wheels | `Jw` | 4 | kg·m² |  |
| Air density | `rho` | 1.2 | kg/m³ |  |
| Gravity | `g` | 9.81 | m/s² |  |
| Initial speed | `v0` | 0 | m/s |  |

## Microgrid

### DC Bus

`microgrid.bus` · A named DC bus with finite capacitance. Draw a wire from any device's power terminal to the bar. The run stops, with an explanation, if the voltage leaves the protection limits.

Inputs: `bus`  
Outputs: `v` [V], `net` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Capacitance | `C` | 0.02 | F |  |
| Initial voltage | `V0` | 400 | V |  |
| Nominal voltage | `Vnom` | 400 | V |  |
| Undervoltage trip | `Vmin` | 200 | V | The run stops here, before a constant-power load makes the equations singular. |
| Overvoltage trip | `Vmax` | 500 | V |  |
| Reporting band, low | `low` | 0.97 | 1 | Per unit of nominal. Used only to report the time spent outside. |
| Reporting band, high | `high` | 1.04 | 1 |  |

### Energy Management

`microgrid.ems` · Reads every device on its bus at each sample and shares out power. A faster continuous regulator holds the bus voltage between samples using the same devices.

Inputs: `bus`  
Outputs: `need` [W], `slow` [W], `fast` [W], `unmet` [W], `status`

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Policy | `policy` | hybrid |  | one of: rule, hybrid, predictive. |
| Sample time | `Ts` | 0.1 | s | Period between samples. |
| Sample offset | `offset` | 0 | s | Time of the first sample. |
| Storage roles | `assignments` | data |  | slow: follows filtered demand; fast: takes the rest; manual: left to its own command input. |
| Filter time constant | `Tf` | 20 | s | Demand slower than this goes to slow storage. |
| Recovery time | `Trec` | 60 | s | How quickly slow storage restores the fast store. |
| Fast store target | `target` | 0.6 |  | Fraction of usable energy to return to. |
| Voltage reference | `Vref` | 0 | V | 0 uses the bus nominal voltage. |
| Proportional gain | `Kp` | 400 | W/V |  |
| Integral gain | `Ki` | 4000 | W/(V·s) |  |
| Planning interval | `step` | 10 | s |  |
| Intervals ahead | `horizon` | 12 |  |  |
| Forecast | `forecast` | periodic |  | one of: perfect, periodic, persistence. perfect reads future profile values and is only an offline bound; periodic repeats what was measured one period ago; persistence holds the last measurement. |
| Forecast period | `period` | 100 | s |  |
| Final energy target | `terminal` | 1 |  | Energy at the end of the plan relative to the start of the run. |
| Price of missing final energy per kWh | `terminalprice` | 0.5 |  |  |
| Cycling cost per kWh | `cycling` | 0.02 |  |  |
| Peak power cost per kW | `peak` | 0 |  | Penalises the highest slow-storage power in the plan. |
| Cost of shed demand per kWh | `shedprice` | 10 |  |  |
| Solver time limit | `timelimit` | 1 | s |  |

## Power devices

### Dispatchable Generator

`microgrid.genset` · A generator set or fuel cell that delivers the commanded power up to its rating. It cannot absorb power. Start-up, minimum load and wear are not modelled.

Inputs: `bus`, `u` [W]  
Outputs: `p` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Rated power | `importmax` | 3000 | W | Largest power it can deliver to the bus. |
| Availability | `available` | data |  | 1 available, 0 out of service. |
| Response time | `tau` | 0.5 | s |  |
| Fuel cost per kWh delivered | `price` | data |  |  |
| Efficiency | `eta` | 0.35 |  | Electrical energy delivered per unit of fuel energy. Used to report the fuel. |

### Grid Connection

`microgrid.grid` · Imports or exports the commanded power within its limits, with a first-order response. Set the availability profile to 0 to island the microgrid.

Inputs: `bus`, `u` [W]  
Outputs: `p` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Import limit | `importmax` | 5000 | W |  |
| Export limit | `exportmax` | 5000 | W |  |
| Availability | `available` | data |  | 1 connected, 0 islanded. |
| Response time | `tau` | 0.02 | s |  |
| Import price per kWh | `price` | data |  |  |
| Export price per kWh | `feedin` | data |  |  |

### Load

`microgrid.load` · Consumes a power profile, a signal, or the power of a resistance. Below the current-limit voltage a power load draws constant current instead, and the difference is reported as unserved.

Inputs: `bus`  
Outputs: `p` [W], `demand` [W], `unserved` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Behaviour | `behaviour` | power |  | one of: power, resistance. |
| Power from | `source` | profile |  | one of: profile, signal. |
| Power | `profile` | data | W | Interval data are held between timestamps. |
| Scale | `scale` | 1 |  | Multiplies the power. Two copies at 0.5 equal one at 1. |
| Resistance | `R` | 160 | Ω |  |
| Sheddable fraction | `sheddable` | 1 |  | The share of demand a supervisor may refuse to serve. |
| Shedding order | `priority` | 1 |  | Loads with a higher number are shed first. |
| Current-limit voltage | `Vlow` | 300 | V |  |

### PV Array

`microgrid.pv_array` · A photovoltaic array at its maximum power point, computed from sunlight and air temperature with a single-diode model fitted to the module's data sheet. The defaults describe a 200 W module of 54 cells.

Inputs: `bus`  
Outputs: `p` [W], `available` [W], `curtailed` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Irradiance | `irradiance` | data | W/m² | On the plane of the modules. |
| Air temperature | `ambient` | data | °C |  |
| Modules in series | `series` | 10 |  |  |
| Parallel strings | `strings` | 1 |  |  |
| Tracking and converter efficiency | `efficiency` | 0.96 |  |  |
| Open-circuit voltage | `Voc` | 32.9 | V |  |
| Short-circuit current | `Isc` | 8.21 | A |  |
| Voltage at maximum power | `Vmp` | 26.3 | V |  |
| Current at maximum power | `Imp` | 7.61 | A |  |
| Temperature coefficient of Isc | `alpha` | 0.000387 | 1/K |  |
| Temperature coefficient of Voc | `beta` | -0.00374 | 1/K |  |
| Nominal operating cell temperature | `NOCT` | 47 | °C |  |
| Scale | `scale` | 1 |  | Multiplies the power. Two copies at 0.5 equal one at 1. |
| Can be curtailed | `curtailable` | true |  |  |
| Current-limit voltage | `Vlow` | 300 | V |  |

### PV Generator

`microgrid.pv` · Injects an available-power profile. A supervisor may curtail it when the surplus has nowhere to go.

Inputs: `bus`  
Outputs: `p` [W], `available` [W], `curtailed` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Power from | `source` | profile |  | one of: profile, signal. |
| Power | `profile` | data | W |  |
| Scale | `scale` | 1 |  | Multiplies the power. Two copies at 0.5 equal one at 1. |
| Can be curtailed | `curtailable` | true |  |  |
| Current-limit voltage | `Vlow` | 300 | V |  |

### Reversible Drive

`microgrid.drive` · A permanent-magnet machine and averaged four-quadrant converter on the bus. The current loop follows its reference until the armature voltage reaches the bus voltage. Positive external torque accelerates the shaft; the shaft boundary is either that torque or a prescribed speed.

Inputs: `bus`, `iref` [A], `shaft` [N·m]  
Outputs: `w` [rad/s], `i` [A], `p` [W], `va` [V], `torque` [N·m], `loss` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Shaft input | `boundary` | torque |  | one of: torque, speed. |
| Armature resistance | `R` | 0.5 | Ω |  |
| Armature inductance | `L` | 0.01 | H |  |
| Inertia | `J` | 0.5 | kg·m² |  |
| Viscous friction | `b` | 0.01 | N·m·s/rad |  |
| Machine constant | `k` | 1.5 | V·s/rad |  |
| Converter efficiency, motoring | `etam` | 0.95 |  |  |
| Converter efficiency, generating | `etag` | 0.95 |  |  |
| Current loop time constant | `tau` | 0.005 | s |  |
| Current limit | `Imax` | 50 | A |  |
| Initial speed | `w0` | 0 | rad/s |  |
| Initial current | `i0` | 0 | A |  |

### Signed Generator

`microgrid.generator` · A generator whose profile may turn negative, for example a wind system that motors during part of its cycle. Generation may be curtailed; motoring power is drawn from the bus.

Inputs: `bus`  
Outputs: `p` [W], `available` [W], `curtailed` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Power from | `source` | profile |  | one of: profile, signal. |
| Power | `profile` | data | W |  |
| Scale | `scale` | 1 |  | Multiplies the power. Two copies at 0.5 equal one at 1. |
| Can be curtailed | `curtailable` | true |  |  |
| Current-limit voltage | `Vlow` | 300 | V |  |

## Storage

### Battery

`microgrid.battery` · A battery with open-circuit voltage and series resistance behind an averaged bidirectional converter. Commands beyond a rating or an energy limit are refused, never silently served.

Inputs: `bus`, `u` [W]  
Outputs: `p` [W], `soc` [1], `i` [A], `v` [V], `loss` [W], `refused` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Capacity | `energy` | 5 | kWh | Energy between empty and full at open circuit. |
| Initial state of charge | `soc0` | 0.6 |  |  |
| Lowest state of charge | `socmin` | 0.1 |  |  |
| Highest state of charge | `socmax` | 0.95 |  |  |
| Open-circuit voltage | `ocv` | [180, 195, 200, 205, 220] | V | At equally spaced states of charge from empty to full. |
| Series resistance | `R` | 0.1 | Ω |  |
| Add a polarisation (RC) pair | `rc` | false |  |  |
| Polarisation resistance | `R1` | 0.05 | Ω |  |
| Polarisation capacitance | `C1` | 600 | F |  |
| Taper near limits | `taper` | 0.01 |  | Fraction of the operating range over which permitted power falls to zero, so that a limit is approached and never crossed. |
| Power rating | `Pmax` | 5000 | W | On the bus side, both directions. |
| Device current limit | `Imax` | 25 | A |  |
| Bus current limit | `Ibus` | 25 | A |  |
| Efficiency, discharging | `etad` | 0.96 |  |  |
| Efficiency, charging | `etac` | 0.96 |  |  |
| Current response time | `tau` | 0.005 | s |  |

### Battery Cell

`microgrid.battery_cell` · Open-circuit voltage and series resistance, driven by a current. Positive current discharges.

Inputs: `i` [A]  
Outputs: `v` [V], `status`, `soc` [1]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Capacity | `energy` | 5 | kWh | Energy between empty and full at open circuit. |
| Initial state of charge | `soc0` | 0.6 |  |  |
| Lowest state of charge | `socmin` | 0.1 |  |  |
| Highest state of charge | `socmax` | 0.95 |  |  |
| Open-circuit voltage | `ocv` | [180, 195, 200, 205, 220] | V | At equally spaced states of charge from empty to full. |
| Series resistance | `R` | 0.1 | Ω |  |
| Add a polarisation (RC) pair | `rc` | false |  |  |
| Polarisation resistance | `R1` | 0.05 | Ω |  |
| Polarisation capacitance | `C1` | 600 | F |  |
| Taper near limits | `taper` | 0.01 |  | Fraction of the operating range over which permitted power falls to zero, so that a limit is approached and never crossed. |

### Bidirectional Converter

`microgrid.converter` · An averaged converter between the bus and a storage cell. Wire the cell's outputs to the inputs and the current output to the cell. A Battery or Supercapacitor block is exactly this pair in one block.

Inputs: `bus`, `v` [V], `status`, `u` [W]  
Outputs: `i` [A], `p` [W], `loss` [W], `refused` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Power rating | `Pmax` | 5000 | W | On the bus side, both directions. |
| Device current limit | `Imax` | 25 | A |  |
| Bus current limit | `Ibus` | 25 | A |  |
| Efficiency, discharging | `etad` | 0.96 |  |  |
| Efficiency, charging | `etac` | 0.96 |  |  |
| Current response time | `tau` | 0.005 | s |  |
| Acts as | `speed` | slow |  | one of: slow, fast. How a supervisor treats this branch unless told otherwise. |

### Energy Store

`microgrid.store` · A store described only by its energy, power rating and one efficiency per direction. It has the same meaning in both fidelity levels.

Inputs: `bus`, `u` [W]  
Outputs: `p` [W], `soc` [1], `loss` [W], `refused` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Capacity | `energy` | 10 | kWh |  |
| Initial level | `soc0` | 0.5 |  |  |
| Lowest level | `socmin` | 0 |  |  |
| Highest level | `socmax` | 1 |  |  |
| Power rating | `Pmax` | 5000 | W |  |
| Efficiency, discharging | `etad` | 0.95 |  |  |
| Efficiency, charging | `etac` | 0.95 |  |  |
| Response time | `tau` | 0.01 | s |  |
| Taper near limits | `taper` | 0.01 |  | Fraction of the operating range over which permitted power falls to zero, so that a limit is approached and never crossed. |

### Supercapacitor

`microgrid.supercapacitor` · A supercapacitor with series resistance and optional leakage behind an averaged bidirectional converter. Stored energy follows from the internal voltage.

Inputs: `bus`, `u` [W]  
Outputs: `p` [W], `vint` [V], `i` [A], `v` [V], `loss` [W], `refused` [W]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Capacitance | `C` | 50 | F |  |
| Initial voltage | `V0` | 100 | V |  |
| Lowest voltage | `Vmin` | 60 | V |  |
| Highest voltage | `Vmax` | 120 | V |  |
| Series resistance | `R` | 0.02 | Ω |  |
| Leakage conductance | `leak` | 0 | S |  |
| Taper near limits | `taper` | 0.01 |  | Fraction of the operating range over which permitted power falls to zero, so that a limit is approached and never crossed. |
| Power rating | `Pmax` | 6000 | W | On the bus side, both directions. |
| Device current limit | `Imax` | 100 | A |  |
| Bus current limit | `Ibus` | 25 | A |  |
| Efficiency, discharging | `etad` | 0.96 |  |  |
| Efficiency, charging | `etac` | 0.96 |  |  |
| Current response time | `tau` | 0.002 | s |  |

### Supercapacitor Cell

`microgrid.supercapacitor_cell` · Capacitance, series resistance and optional leakage, driven by a current. Positive current discharges.

Inputs: `i` [A]  
Outputs: `v` [V], `status`, `vint` [V]

| Setting | Name | Default | Unit | Meaning |
|---|---|---|---|---|
| Capacitance | `C` | 50 | F |  |
| Initial voltage | `V0` | 100 | V |  |
| Lowest voltage | `Vmin` | 60 | V |  |
| Highest voltage | `Vmax` | 120 | V |  |
| Series resistance | `R` | 0.02 | Ω |  |
| Leakage conductance | `leak` | 0 | S |  |
| Taper near limits | `taper` | 0.01 |  | Fraction of the operating range over which permitted power falls to zero, so that a limit is approached and never crossed. |

## Electrical library

Blocks of the package ElectricalBlocks, which other simulators can use too. Its own [list](../lib/ElectricalBlocks/BLOCKS.md) has their settings, their ports and the sources of their equations, all under the same names. Here, an output that is called like an input of its block has the ending `_out`.

### Passive parts

| Block | Type | |
|---|---|---|
| [Resistor](../lib/ElectricalBlocks/BLOCKS.md#resistor) | `library.resistor` | Voltage and current are proportional. |
| [Capacitor](../lib/ElectricalBlocks/BLOCKS.md#capacitor) | `library.capacitor` | Stores charge. Its voltage cannot jump. |
| [Inductor](../lib/ElectricalBlocks/BLOCKS.md#inductor) | `library.inductor` | Stores magnetic flux. Its current cannot jump, so it needs a path at any time. |
| [Coupled inductors](../lib/ElectricalBlocks/BLOCKS.md#coupled-inductors) | `library.coupled_inductors` | Two windings that share a part of their flux. The dots are at a1 and a2. |
| [Ideal transformer](../lib/ElectricalBlocks/BLOCKS.md#ideal-transformer) | `library.ideal_transformer` | Changes voltage and current by a fixed ratio, without losses and without any magnetising current. Beside an inductor it becomes a real one. |
| [Gyrator](../lib/ElectricalBlocks/BLOCKS.md#gyrator) | `library.gyrator` | The voltage of each side is proportional to the current of the other. It loses nothing. A capacitor behind it acts as an inductor. |
| [Variable resistor](../lib/ElectricalBlocks/BLOCKS.md#variable-resistor) | `library.variable_resistor` | A resistor whose resistance is a signal. It may be zero, and it may change at any time. |
| [Potentiometer](../lib/ElectricalBlocks/BLOCKS.md#potentiometer) | `library.potentiometer` | A resistor with a contact, the wiper, that slides from a to b. Its place is a signal. |
| [Crystal](../lib/ElectricalBlocks/BLOCKS.md#crystal) | `library.crystal` | A quartz crystal as a resistor, a coil and a capacitor in series, with a capacitor beside them. It swings for as many periods as its quality says, so a run needs many steps. Other resonances and the influence of temperature are left out. |
| [Resistor with temperature](../lib/ElectricalBlocks/BLOCKS.md#resistor-with-temperature) | `library.temperature_resistor` | A resistor whose value depends on a temperature that is given as a setting, by a linear and a quadratic coefficient. |
| [Network from S-parameters](../lib/ElectricalBlocks/BLOCKS.md#network-from-s-parameters) | `library.scattering_network` | A linear network with several ports, such as a filter, a plug or a board, given by a sum of poles that was fitted to its S-parameters. A fit that gives energy at some frequency is refused. The energy that it stores is counted as heat. The example is two resistors of 30 Ω with a capacitor of 25 µF between them. |

### Controlled sources

| Block | Type | |
|---|---|---|
| [Voltage-controlled voltage source](../lib/ElectricalBlocks/BLOCKS.md#voltage-controlled-voltage-source) | `library.voltage_controlled_voltage_source` | The voltage from p to n follows the voltage between the control terminals, which carry no current. |
| [Voltage-controlled current source](../lib/ElectricalBlocks/BLOCKS.md#voltage-controlled-current-source) | `library.voltage_controlled_current_source` | The current from p through the source to n follows the voltage between the control terminals, which carry no current. |
| [Current-controlled voltage source](../lib/ElectricalBlocks/BLOCKS.md#current-controlled-voltage-source) | `library.current_controlled_voltage_source` | The voltage from p to n follows the current through the control terminals, which are joined like by a wire. |
| [Current-controlled current source](../lib/ElectricalBlocks/BLOCKS.md#current-controlled-current-source) | `library.current_controlled_current_source` | The current from p through the source to n follows the current through the control terminals, which are joined like by a wire. |
| [Polynomial voltage source](../lib/ElectricalBlocks/BLOCKS.md#polynomial-voltage-source) | `library.polynomial_voltage_source` | Its voltage is a polynomial of one or two voltages or currents elsewhere in the circuit. It may stand in a loop. |
| [Polynomial current source](../lib/ElectricalBlocks/BLOCKS.md#polynomial-current-source) | `library.polynomial_current_source` | Its current is a polynomial of one or two voltages or currents elsewhere in the circuit. It may stand in a loop. |

### Sources with terminals

| Block | Type | |
|---|---|---|
| [Voltage source](../lib/ElectricalBlocks/BLOCKS.md#voltage-source) | `library.voltage_source` | The voltage from p to n is the input, whatever the current. |
| [Current source](../lib/ElectricalBlocks/BLOCKS.md#current-source) | `library.current_source` | The current from p through the source to n is the input, whatever the voltage. |
| [Voltage source with a wave](../lib/ElectricalBlocks/BLOCKS.md#voltage-source-with-a-wave) | `library.wave_voltage_source` | The voltage from p to n follows a wave of its own, whatever the current: constant, damped sine, pulse, exponential, lines through points, or a sine with a swinging frequency. |
| [Current source with a wave](../lib/ElectricalBlocks/BLOCKS.md#current-source-with-a-wave) | `library.wave_current_source` | The current from p through the source to n follows a wave of its own, whatever the voltage: constant, damped sine, pulse, exponential, lines through points, or a sine with a swinging frequency. |
| [Load flow source](../lib/ElectricalBlocks/BLOCKS.md#load-flow-source) | `library.load_flow_source` | Three sines behind an impedance. Size and angle of the inner voltage follow from the values of a load flow at the terminals, and the currents begin with them. So if the rest of the circuit also begins there, nothing has to settle. Afterwards the inner voltage stays as it is. |
| [Simple generator with droop](../lib/ElectricalBlocks/BLOCKS.md#simple-generator-with-droop) | `library.droop_generator` | Three sines behind an impedance, whose frequency follows from a shaft with a governor and whose size a regulator sets. Both have droop, so several of them on one network share its load without any other connection. A machine without windings of its own: good for a micro grid or as a grid with a finite strength. |
| [Fuel cell](../lib/ElectricalBlocks/BLOCKS.md#fuel-cell) | `library.fuel_cell` | A stack of hydrogen fuel cells at a fixed temperature and pressure, with the losses of activation, resistance and gas supply, and the charge layer that holds the voltage for a moment. |
| [Solar cells](../lib/ElectricalBlocks/BLOCKS.md#solar-cells) | `library.solar_array` | The current of a module or a field of equal modules in equal light, from its voltage, the light and the temperature. A capacitor lies across the terminals. |
| [Supply rail](../lib/ElectricalBlocks/BLOCKS.md#supply-rail) | `library.supply_rail` | Holds its terminal at a constant voltage from the reference, whatever the current. It may be joined directly to a capacitor that begins at the same voltage. |
| [Three-phase voltage source](../lib/ElectricalBlocks/BLOCKS.md#three-phase-voltage-source) | `library.three_phase_voltage_source` | Three voltages against the neutral n, each behind a resistance and an inductance. Any waveform can be given, also an unbalanced one. For a grid with other values for a fault to earth, set both to 0 and put a three-phase impedance in front. |
| [Three-phase current source](../lib/ElectricalBlocks/BLOCKS.md#three-phase-current-source) | `library.three_phase_current_source` | Three currents that flow into the terminals a, b, c and out of n, whatever the voltages. The currents of a machine or a load that is a signal block fit without a change of sign. For currents that feed the network, give them a minus. |
| [Voltage-controlled oscillator](../lib/ElectricalBlocks/BLOCKS.md#voltage-controlled-oscillator) | `library.voltage_controlled_oscillator` | Its frequency is a straight line of the voltage at its input, between two limits. The phase never jumps, so a change of the voltage only changes how fast the wave goes on. The supply is left out. |

### Valves

| Block | Type | |
|---|---|---|
| [Ideal switch](../lib/ElectricalBlocks/BLOCKS.md#ideal-switch) | `library.ideal_switch` | Conducts in both directions while its gate is on and is open otherwise. |
| [Ideal diode](../lib/ElectricalBlocks/BLOCKS.md#ideal-diode) | `library.ideal_diode` | Conducts from anode to cathode and blocks the other way. |
| [Ideal thyristor](../lib/ElectricalBlocks/BLOCKS.md#ideal-thyristor) | `library.ideal_thyristor` | Conducts from anode to cathode once its gate was on, until its current ends. |
| [IGBT, MOSFET or GTO](../lib/ElectricalBlocks/BLOCKS.md#igbt-mosfet-or-gto) | `library.gated_valve` | A valve that its gate turns on and off. It conducts while the gate is on, so the gate of a GTO stays on as long as it should conduct. All of it is lossless until a voltage or a resistance is set. |
| [Thyristor with gate](../lib/ElectricalBlocks/BLOCKS.md#thyristor-with-gate) | `library.gate_thyristor` | Blocks until a current into its gate fires it, and then conducts from anode to cathode without the gate, until its current is too small. The gate behaves like a diode to the cathode. Firing by a steep or a high voltage, the recovery time and the influence of the temperature are left out. |

### Connections

| Block | Type | |
|---|---|---|
| [Open end](../lib/ElectricalBlocks/BLOCKS.md#open-end) | `library.open_end` | Marks a terminal that is left open on purpose. No current flows. |
| [Busbar for direct current](../lib/ElectricalBlocks/BLOCKS.md#busbar-for-direct-current) | `library.dc_busbar` | Joins several circuits and measures the current of each. It can have a capacitor, and a resistance at each connection. |

### Circuits as blocks

| Block | Type | |
|---|---|---|
| [Circuit](../lib/ElectricalBlocks/BLOCKS.md#circuit) | `library.circuit_block` | A circuit with ideal switches, diodes and thyristors as one block. |

### Nonlinear parts

| Block | Type | |
|---|---|---|
| [Varistor](../lib/ElectricalBlocks/BLOCKS.md#varistor) | `library.varistor` | Conducts little below its voltage and very much above it, in both directions alike. It limits overvoltages. |
| [Exponential diode](../lib/ElectricalBlocks/BLOCKS.md#exponential-diode) | `library.exponential_diode` | A diode with the exponential law of a junction, and the resistance of its material in series. It stores no charge. |
| [Resistor from a curve](../lib/ElectricalBlocks/BLOCKS.md#resistor-from-a-curve) | `library.curve_resistor` | Its current is a smooth curve through points that were measured. Beyond the last points it goes on straight. |
| [Incandescent lamp](../lib/ElectricalBlocks/BLOCKS.md#incandescent-lamp) | `library.incandescent_lamp` | A filament whose resistance grows with its temperature. Cold, it takes many times the current that it takes when it glows. |

### Pulses

| Block | Type | |
|---|---|---|
| [Pulse-width modulator](../lib/ElectricalBlocks/BLOCKS.md#pulse-width-modulator) | `library.pulse_width_modulator` | Turns a duty cycle into pulses. The duty cycle is read once in each period. |
| [Bridge modulator](../lib/ElectricalBlocks/BLOCKS.md#bridge-modulator) | `library.bridge_modulator` | Turns one reference for each phase, from -1 to 1, into the gates of a bridge. Beyond that range a leg stays at its rail. A leg with three levels has its four valves in the order from top to bottom, and the triangles of its two pairs are in phase. |
| [Modulator for modules in series](../lib/ElectricalBlocks/BLOCKS.md#modulator-for-modules-in-series) | `library.module_modulator` | Turns the reference of each chain, from -1 to 1, into the gates of all its modules. Their triangles are shifted evenly, so that the ripple of N full bridges begins at 2N times the frequency. |
| [Modulation wave](../lib/ElectricalBlocks/BLOCKS.md#modulation-wave) | `library.modulation_wave` | Adds the common mode to the references of a bridge and gives the share of a period in which each gate is on, without dead time. The pulse of an upper valve lies in the middle of the period, so it begins at (1 - duty)/2 and ends at (1 + duty)/2. |
| [Thyristor pulses](../lib/ElectricalBlocks/BLOCKS.md#thyristor-pulses) | `library.thyristor_pulses` | Fires the valves of a bridge one after the other, a sixth of a period apart. The firing angle counts from the moment at which a diode would take over, and is limited to 0 to π. |
| [Reluctance pulses](../lib/ElectricalBlocks/BLOCKS.md#reluctance-pulses) | `library.reluctance_pulses` | Turns the duty cycles of all phases of a switched reluctance machine into the gates of its asymmetric half bridges. A duty cycle is read once in each period, but a phase that is no longer active is switched off at once. |
| [Gate driver](../lib/ElectricalBlocks/BLOCKS.md#gate-driver) | `library.gate_driver` | Passes a command on to one valve or to the two valves of a half bridge, with delays, a dead time, and without pulses that are too short. A pulse that the delays shorten to nothing does not reach the gate. |

### Transforms

| Block | Type | |
|---|---|---|
| [Clarke transform](../lib/ElectricalBlocks/BLOCKS.md#clarke-transform) | `library.clarke_transform` | Three phases as a vector in standing axes and a zero component, or back. The axis alpha lies on phase a. |
| [Park transform](../lib/ElectricalBlocks/BLOCKS.md#park-transform) | `library.park_transform` | Three phases as a vector in turning axes and a zero component, or back. The d axis lies on phase a when the angle is zero, and q is a quarter turn ahead. |
| [Rotation of axes](../lib/ElectricalBlocks/BLOCKS.md#rotation-of-axes) | `library.axes_rotation` | A vector in standing axes seen from turning ones, or back. The zero component stays as it is. |
| [Symmetrical components](../lib/ElectricalBlocks/BLOCKS.md#symmetrical-components) | `library.symmetrical_components` | Phasors of three phases as positive, negative and zero sequence, all referred to phase a, or back. Phasors are given by their real and imaginary parts. |
| [Transform for five and six phases](../lib/ElectricalBlocks/BLOCKS.md#transform-for-five-and-six-phases) | `library.multiphase_transform` | Splits the phases into a first plane, which carries the fundamental, a second plane for the harmonics that do not mix with it, and zero components; or back. With the angle zero the axes stand still. |

### Measurements

| Block | Type | |
|---|---|---|
| [Moving average](../lib/ElectricalBlocks/BLOCKS.md#moving-average) | `library.moving_average` | Mean value over the last period of a frequency. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial". |
| [RMS value](../lib/ElectricalBlocks/BLOCKS.md#rms-value) | `library.rms_measurement` | Root of the mean square over the last period, with the mean value and all harmonics. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial". |
| [Harmonics](../lib/ElectricalBlocks/BLOCKS.md#harmonics) | `library.harmonic_measurement` | Amplitude and phase of chosen harmonics. Harmonic h is A cos(h w t + phase), with t from the time zero, or from the start of the run if the frequency is an input. For the order 0 the amplitude is the mean value with its sign. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial". |
| [Total harmonic distortion](../lib/ElectricalBlocks/BLOCKS.md#total-harmonic-distortion) | `library.distortion_measurement` | RMS value of all harmonics from the second on, up to any order, relative to the fundamental. The mean value does not count. 0.05 means 5 %. Without a fundamental the ratio has no limit, and the output stays at 10⁹. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial". |
| [Power over a period](../lib/ElectricalBlocks/BLOCKS.md#power-over-a-period) | `library.power_measurement` | Active power with all harmonics, reactive power of the fundamental, positive if the current lags, and apparent power from the RMS values of all phases together. The current of a neutral wire is not counted. IEEE Std 1459 counts it, so its apparent power differs if that wire is loaded. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial". |
| [Power of the instant](../lib/ElectricalBlocks/BLOCKS.md#power-of-the-instant) | `library.instantaneous_power` | Active and reactive power of three phases at every moment, without a window. With balanced sines both are constant. The reactive power is positive if the current lags. |
| [Sequences of three phases](../lib/ElectricalBlocks/BLOCKS.md#sequences-of-three-phases) | `library.sequence_measurement` | Splits the fundamental of three phases, or one harmonic, into positive, negative and zero sequence. Phases are those of phase a, counted as in the block for harmonics. The results belong to the last full period and are renewed several times in each, see "parts". Before the first period has passed they show the setting "initial". |
| [Phase-locked loop](../lib/ElectricalBlocks/BLOCKS.md#phase-locked-loop) | `library.phase_locked_loop` | Angle, frequency and amplitude of a voltage. At the start it assumes the usual frequency, the angle 0 and the amplitude 0; the outputs are right only after it has locked, some 5/(damping * natural frequency) seconds later. |
| [Phasor measurement](../lib/ElectricalBlocks/BLOCKS.md#phasor-measurement) | `library.phasor_measurement` | Phasor of the positive sequence of three phases, frequency and its rate of change, in regular reports. All values of a report belong to the same moment: 1 + periods periods of the grid before the report. Every phasor is a weighted mean over two periods, so a sudden change is smeared over this time. Harmonics and unequal phases cancel out exactly at the rated frequency. |
| [Impedance scan](../lib/ElectricalBlocks/BLOCKS.md#impedance-scan) | `library.impedance_scan` | Adds a small sine to the axis d, then to the axis q, for one frequency after the other, and finds the impedance from the voltages and currents that answer. The disturbance is meant for a three-phase current source beside the plant or a voltage source in series. The scan takes 2 * (settling + window) for each frequency. |

### Sources

| Block | Type | |
|---|---|---|
| [Three-phase sine](../lib/ElectricalBlocks/BLOCKS.md#three-phase-sine) | `library.three_phase_sine` | Three equal sines, a third of a period apart, and their angle. |
| [Programmed three-phase wave](../lib/ElectricalBlocks/BLOCKS.md#programmed-three-phase-wave) | `library.programmed_three_phase` | Three phases whose amplitude, frequency and phase go through points, in lines or steps: a voltage dip, a drifting grid, a jump of the angle. Harmonics and unequal phases can be added, also for a while only. The angle is the exact integral of the frequency. |
| [Stairs](../lib/ElectricalBlocks/BLOCKS.md#stairs) | `library.stair_generator` | A value that rises or falls in equal steps, once or again and again. For any other list of values take the programmed signal. |
| [Wave of a source](../lib/ElectricalBlocks/BLOCKS.md#wave-of-a-source) | `library.source_wave` | The waves that sources have in circuit simulators, as a signal: constant, damped sine, pulse, exponential rise and fall, lines through points, and a sine with a swinging frequency. Every corner is known in advance. |
| [Mechanical power](../lib/ElectricalBlocks/BLOCKS.md#mechanical-power) | `library.mechanical_power` | The torque with which a turbine, an engine or a brake turns power into motion, for the shaft of a machine. Negative power brakes a shaft that turns forward. |
| [Programmed signal](../lib/ElectricalBlocks/BLOCKS.md#programmed-signal) | `library.programmed_signal` | Steps, ramps, pulses, or any line through points. A pulse with slopes needs four points and a period. Before the first point the first value holds, after the last point the last one. In front of a voltage or current source it makes a programmable source. |

### Logic and time

| Block | Type | |
|---|---|---|
| [Sample and hold](../lib/ElectricalBlocks/BLOCKS.md#sample-and-hold) | `library.sample_and_hold` | Keeps the value that a signal has when the trigger comes. With "at the edge", what is on at the start does not count. For samples at regular times take a sampled block. |
| [Set-reset flip-flop](../lib/ElectricalBlocks/BLOCKS.md#set-reset-flip-flop) | `library.set_reset_flip_flop` | Goes on when "set" is on, off when "reset" is on, and otherwise stays as it is. An input that is on at the start counts. |
| [Shift register](../lib/ElectricalBlocks/BLOCKS.md#shift-register) | `library.shift_register` | When "clock" goes on, every value moves on by one place and the input takes the first. All values can be read at the same time. What is on at the start does not count as going on. While "reset" is on, nothing is taken in. |
| [Counter](../lib/ElectricalBlocks/BLOCKS.md#counter) | `library.counter` | Counts by one, up or down, each time its input goes on. What is on at the start does not count as going on. While "reset" is on, it stays at the first value. |
| [Change detector](../lib/ElectricalBlocks/BLOCKS.md#change-detector) | `library.change_detector` | Compares a signal with its value one sample before. The output is 1 for the one sample at which it has changed. At the first sample there is nothing to compare, so the output is 0. |
| [Monostable flip-flop](../lib/ElectricalBlocks/BLOCKS.md#monostable-flip-flop) | `library.monostable` | Gives a pulse of fixed length each time its input goes on, or off. What is on at the start does not count as going on. The end of the pulse is known in advance, so it is exact. |
| [On-off delay](../lib/ElectricalBlocks/BLOCKS.md#on-off-delay) | `library.on_off_delay` | The output goes on when the input has been on without a break for the first time, and off when it has been off for the second. Shorter pulses and gaps are left out. The output begins with 0; an input that is on at the start counts as going on then. |

### Filters

| Block | Type | |
|---|---|---|
| [Low-pass filter with variable time constant](../lib/ElectricalBlocks/BLOCKS.md#low-pass-filter-with-variable-time-constant) | `library.variable_low_pass` | Smooths a signal. The time constant is an input and may change at any time; the output does not jump when it does. |
| [Sampled low-pass filter with variable time constant](../lib/ElectricalBlocks/BLOCKS.md#sampled-low-pass-filter-with-variable-time-constant) | `library.sampled_low_pass` | Smooths a signal in steps. At every sample it has the value of the continuous filter whose inputs are held between the samples. |
| [Second-order filter with variable frequency](../lib/ElectricalBlocks/BLOCKS.md#second-order-filter-with-variable-frequency) | `library.variable_second_order_filter` | Low-pass, high-pass, band-pass or notch filter whose frequency is an input, for example from a phase-locked loop. In the middle of its band, or far on the side it lets through, the gain is 1. |
| [Wrapped integrator](../lib/ElectricalBlocks/BLOCKS.md#wrapped-integrator) | `library.wrapped_integrator` | Integrates a signal, for example a speed to an angle. At one end of its range it goes on at the other, so that it never grows without limit and stays exact in long runs. |
| [Sampled wrapped integrator](../lib/ElectricalBlocks/BLOCKS.md#sampled-wrapped-integrator) | `library.sampled_wrapped_integrator` | Integrates a signal in steps, for example a speed to an angle in a controller. At one end of its range it goes on at the other. The first sample shows the initial value. |

### Controllers

| Block | Type | |
|---|---|---|
| [RST controller](../lib/ElectricalBlocks/BLOCKS.md#rst-controller) | `library.rst_controller` | R output = T reference - S measured, with polynomials in the delay of one sample. Every linear controller for one output has this form. At a limit it does not wind up. The defaults are a controller with a proportional and an integral part. |
| [Smith predictor](../lib/ElectricalBlocks/BLOCKS.md#smith-predictor) | `library.smith_predictor` | A controller with a proportional and an integral part for a plant that answers only after a delay. It sees what the plant would show without the delay, from a model of the first order, so it can be as fast as without it. The plant has to be stable by itself. The delay is a whole number of samples; one that varies continuously is not possible. |
| [Adaptive controller with reference model](../lib/ElectricalBlocks/BLOCKS.md#adaptive-controller-with-reference-model) | `library.adaptive_controller` | output = gain * reference - feedback * measured + offset. The gains change until the plant follows the reference like the model. For plants that behave like the first order and whose output rises with the input. Nothing is adjusted while the output is at a limit. |
| [Sliding mode controller](../lib/ElectricalBlocks/BLOCKS.md#sliding-mode-controller) | `library.sliding_mode_controller` | output = (known + slope * rate + switching_gain * sign(s)) / plant_gain, with s = rate + slope * error, where rate is that of the error. For plants whose acceleration follows the output, such as a position. It does not need to know the disturbances, only how large they can be. |
| [Voltage controller for a DC converter](../lib/ElectricalBlocks/BLOCKS.md#voltage-controller-for-a-dc-converter) | `library.dc_converter_controller` | Finds the duty cycle for a wanted output voltage, through a loop for the current of the coil. It should read once in each period of the pulses, at their beginning, with pulses in the centre: there the current has its mean value. For a buck-boost converter the output voltage and its reference are negative. |
| [Voltage controller for a thyristor bridge](../lib/ElectricalBlocks/BLOCKS.md#voltage-controller-for-a-thyristor-bridge) | `library.thyristor_voltage_controller` | Turns the wanted mean voltage of a bridge with six pulses into the firing angle for the thyristor pulses. The drop by overlap is added in advance, and an integral part removes the rest. A negative voltage makes the bridge an inverter. |
| [Voltage controller for a cycloconverter](../lib/ElectricalBlocks/BLOCKS.md#voltage-controller-for-a-cycloconverter) | `library.cycloconverter_controller` | Makes three voltages of low frequency from a grid, with a bridge for each direction of each current. Only one bridge of a phase has pulses, so no current circulates between them. When its current has ended, the other one takes over after a pause: at once if the wanted voltage has the other sign, otherwise after a sixth of a period without a current. The wanted frequency should stay below about a third of that of the grid. |
| [Controller for a rectifier with a power factor of one](../lib/ElectricalBlocks/BLOCKS.md#controller-for-a-rectifier-with-a-power-factor-of-one) | `library.rectifier_controller` | Keeps the direct voltage of a bridge with six valves and takes sines in phase with the voltage from the grid. Power can flow back. The bridge can only raise the voltage: the direct voltage has to be above the peak value between two phases, also at the start. |
| [Controller for a solar plant](../lib/ElectricalBlocks/BLOCKS.md#controller-for-a-solar-plant) | `library.solar_plant_controller` | Searches for the voltage at which the cells give most, by small steps, and keeps going in the direction in which the power rises. The bridge feeds what arrives into the grid, with the reactive power that is asked for. In a voltage dip the reactive current has priority, the search waits, and if the grid cannot take the power, the direct voltage rises a little and the boost converter takes less. Unequal phases are not treated separately. |
| [Pitch controller](../lib/ElectricalBlocks/BLOCKS.md#pitch-controller) | `library.pitch_controller` | Turns the blades of a wind turbine so that the rotor keeps its rated speed in strong wind. In weak wind the blades stay at the smallest pitch, and the generator has to control the speed. The gains follow from natural frequency and damping, for a generator with constant torque. |
| [Power tracker](../lib/ElectricalBlocks/BLOCKS.md#power-tracker) | `library.power_tracker` | Finds the voltage at which solar cells give the most power and asks for it. A converter with a control of its input voltage has to follow within half an interval. |
| [Islanding detection](../lib/ElectricalBlocks/BLOCKS.md#islanding-detection) | `library.islanding_detection` | Tells a converter that the grid has been switched off and that it feeds an island: voltage, frequency or its rate of change pass a limit. If load and power match, that never happens by itself. An angle for the current that grows with the error of the frequency makes it happen, while a strong grid does not notice. |
| [Grid-forming controller](../lib/ElectricalBlocks/BLOCKS.md#grid-forming-controller) | `library.grid_forming_controller` | Sets the voltage of a converter like a generator does: its frequency falls with the active power, with the inertia of a rotor that is not there, and its voltage falls with the reactive power. It needs no other source and no phase-locked loop. The voltage is set directly, so a coil has to follow the converter. The current is not limited: a short circuit needs a protection. |

### Machines with signals

| Block | Type | |
|---|---|---|
| [Wind turbine](../lib/ElectricalBlocks/BLOCKS.md#wind-turbine) | `library.wind_turbine` | Torque and power of the rotor of a wind turbine. The power coefficient depends on the tip speed ratio and on the pitch of the blades; its best value is 0.438 at a ratio of 6.3 without pitch. A formula for turbines in general, not for a certain one. Below a ratio of 1 it does not hold, and the torque stays as it is there. |
| [Induction machine](../lib/ElectricalBlocks/BLOCKS.md#induction-machine) | `library.induction_machine` | An asynchronous machine with a cage or a wound rotor. Its main flux can saturate, along a curve that was measured or calculated. Iron loss, placed beside the flux linkage of the rotor, and a temperature of the stator winding are options. The crowding of the current in deep rotor bars is left out. |
| [Permanent-magnet machine](../lib/ElectricalBlocks/BLOCKS.md#permanent-magnet-machine) | `library.permanent_magnet_machine` | A synchronous machine with magnets in the rotor and sinusoidal flux. Different inductances in d and q describe buried magnets. Iron loss and a temperature of the copper are options. Saturation is left out; the machine from tables has it. |
| [Synchronous reluctance machine](../lib/ElectricalBlocks/BLOCKS.md#synchronous-reluctance-machine) | `library.synchronous_reluctance_machine` | A synchronous machine without magnets or a winding in the rotor. Its torque comes from the difference between the inductances in d and q. Iron loss and a temperature of the copper are options. Saturation, which matters in real ones, is left out; the machine from tables has it. |
| [Machine with magnets and field winding](../lib/ElectricalBlocks/BLOCKS.md#machine-with-magnets-and-field-winding) | `library.hybrid_excitation_machine` | A synchronous machine whose field winding strengthens or weakens the flux of its magnets. All quantities of the field winding are its own, not referred to the stator. Iron loss and a temperature of the copper are options, saturation is left out. |
| [Permanent-magnet machine from tables](../lib/ElectricalBlocks/BLOCKS.md#permanent-magnet-machine-from-tables) | `library.permanent_magnet_table_machine` | A permanent-magnet or reluctance machine whose flux linkages were calculated or measured, with saturation, cross-coupling and, with several angles, the ripple of the torque. A table that no machine can have is refused, with the place. Beyond the table it goes on with the smallest inductance in it. Between two points of the table everything is smooth; at the points the inductance can jump a little, the less the closer they are. |
| [Synchronous machine](../lib/ElectricalBlocks/BLOCKS.md#synchronous-machine) | `library.synchronous_machine` | A synchronous machine with a field winding, for generators and large drives. It has one stator winding with three phases, or two of them for six phases. Damper windings, saturation of the main flux, iron loss and a temperature of the stator winding are options. The quantities of the field winding are its own, not referred to the stator. |
| [Synchronous machine from tables](../lib/ElectricalBlocks/BLOCKS.md#synchronous-machine-from-tables) | `library.synchronous_table_machine` | A synchronous machine with a field winding whose flux linkages were calculated or measured over the currents d, q and field, with saturation and cross-coupling of all three. Tables that no machine can have are refused, with the place. Beyond the table it goes on with the smallest inductances in it. Between two points of the table everything is smooth; at the points the inductance can jump a little, the less the closer they are. The change with the angle and damper windings are left out. |
| [Induction machine from tables](../lib/ElectricalBlocks/BLOCKS.md#induction-machine-from-tables) | `library.induction_table_machine` | An asynchronous machine with a cage or a wound rotor whose main flux and rotor leakage flux were calculated or measured. Both can saturate and weaken each other, as in machines with closed or skewed slots of the rotor. The tables count the sizes of the currents, so the machine is right at every slip and in every transient. The leakage of the stator is constant. Beyond the tables only a constant inductance is left. Between two points of the table everything is smooth; at the points the inductance can jump a little, the less the closer they are. The crowding of the current in deep rotor bars is left out. |
| [Brushless DC machine](../lib/ElectricalBlocks/BLOCKS.md#brushless-dc-machine) | `library.brushless_machine` | A machine with magnets whose induced voltage is a trapezoid, fed in six steps. Saturation and iron loss are left out. |
| [Switched reluctance machine](../lib/ElectricalBlocks/BLOCKS.md#switched-reluctance-machine) | `library.switched_reluctance_machine` | A machine with teeth on stator and rotor, whose phases are fed one after the other. Its flux saturates and comes from a formula or a table. The phases do not influence each other; iron loss is left out. |

### Shafts and loads

| Block | Type | |
|---|---|---|
| [Shaft](../lib/ElectricalBlocks/BLOCKS.md#shaft) | `library.shaft` | A stiff turning mass with friction. It adds the torques of its machines and gives angle and speed. The angle counts on over many turns. |

### Machine measurements

| Block | Type | |
|---|---|---|
| [Machine measurement](../lib/ElectricalBlocks/BLOCKS.md#machine-measurement) | `library.machine_measurement` | Power at the terminals and on the shaft, and voltages and currents in the axes d and q of the rotor. All values are those of the instant. For windings in delta, d and q belong to the terminals, not to the windings. |
| [Slip measurement](../lib/ElectricalBlocks/BLOCKS.md#slip-measurement) | `library.slip_measurement` | Slip of an induction machine from the speed at which its rotor flux turns, also while voltage and speed change. Not for a rotor that is fed by a source of its own. |
| [Incremental encoder](../lib/ElectricalBlocks/BLOCKS.md#incremental-encoder) | `library.incremental_encoder` | Two channels, a and b, with a number of pulses in each turn. When the shaft turns forward, a leads b by a quarter of a pulse. The index is on for one quarter of a pulse in each turn. |
| [Quadrature decoder](../lib/ElectricalBlocks/BLOCKS.md#quadrature-decoder) | `library.quadrature_decoder` | Counts all four edges of each pulse of an incremental encoder, up or down. The angle counts from where the shaft stood at the start until the index comes, and is right from then on. The speed is the way between the last edges of two samples by the exact time between them, so it is good at high and at low speed. |
| [Hall sensors](../lib/ElectricalBlocks/BLOCKS.md#hall-sensors) | `library.hall_sensors` | Three switches that are on while a north pole of the rotor is nearer than a quarter of an electrical turn. Together they tell in which sixth of an electrical turn the rotor stands. |
| [Hall decoder](../lib/ElectricalBlocks/BLOCKS.md#hall-decoder) | `library.hall_decoder` | Angle and speed of a shaft from three Hall sensors. The speed is a sixth of an electrical turn by the time that it took. Until two edges in the same direction have been seen, the angle is the middle of the present sixth. The angle is right within one pair of poles, but which pair it is stays unknown. |
| [Inductive position sensor](../lib/ElectricalBlocks/BLOCKS.md#inductive-position-sensor) | `library.inductive_position_sensor` | Sine and cosine of the angle of a shaft, without the high frequency that carries them inside the sensor. Unequal amplitudes, offsets and a wrong distance of the coils can be set. The resolver converter turns the signals into an angle. |
| [Resolver](../lib/ElectricalBlocks/BLOCKS.md#resolver) | `library.resolver` | A turning transformer. Its primary winding is fed with a high frequency, and the voltages of the two secondary windings follow the sine and the cosine of the angle. A turning shaft adds a small voltage a quarter period later. |
| [Resolver converter](../lib/ElectricalBlocks/BLOCKS.md#resolver-converter) | `library.resolver_converter` | Angle and speed of a shaft from the sine and cosine signals of a resolver or another sensor. At a constant speed there is no lag; with a resolver, the high frequency leaves an error of about damping * natural_frequency * speed / (2 (2π excitation_frequency)^2), mostly some millionths of a turn. With more than one period in a turn, it does not know which period it is in and takes the one nearest to its first angle. |
| [Servo pulse decoder](../lib/ElectricalBlocks/BLOCKS.md#servo-pulse-decoder) | `library.servo_pulse_decoder` | Turns the length of each pulse into the wanted angle of a servo. The angle changes when a pulse ends and stays until the next one ends. With a DC motor, a gear, a sensor and a controller this makes a complete servo. |

### Machine control

| Block | Type | |
|---|---|---|
| [Current controller](../lib/ElectricalBlocks/BLOCKS.md#current-controller) | `library.current_controller` | Two regulators for the currents d and q of a machine, with the voltages that couple them. For an induction machine use the leakage inductance seen from the stator, a flux input of rotor flux times mutual by rotor inductance, and the angle and speed of the flux. |
| [Voltage limiter](../lib/ElectricalBlocks/BLOCKS.md#voltage-limiter) | `library.voltage_limiter` | Shortens a voltage vector d, q that is longer than the inverter can give. Either its direction is kept, or one of its two parts. |
| [Current references](../lib/ElectricalBlocks/BLOCKS.md#current-references) | `library.current_reference` | Currents d and q for a wanted torque: most torque per ampere at low speed, a weaker field where the voltage runs out, and most torque per volt beyond. It relies on the data of the machine and does not correct them. |
| [Speed controller](../lib/ElectricalBlocks/BLOCKS.md#speed-controller) | `library.speed_controller` | A sampled regulator with a proportional and an integral part and a limit on the torque. |
| [Control of a synchronous machine](../lib/ElectricalBlocks/BLOCKS.md#control-of-a-synchronous-machine) | `library.synchronous_control` | Field-oriented control of a permanent-magnet or reluctance machine. It follows a torque with the least current and weakens the field where the voltage runs out. |
| [Torque estimator](../lib/ElectricalBlocks/BLOCKS.md#torque-estimator) | `library.torque_estimator` | The torque of a permanent-magnet or reluctance machine from its measured currents. |
| [Rotor flux observer](../lib/ElectricalBlocks/BLOCKS.md#rotor-flux-observer) | `library.rotor_flux_observer` | Size, angle and speed of the rotor flux of an induction machine, and its torque, from the measured currents and speed. It needs no voltage and works from standstill on. A wrong rotor resistance, as in a warm rotor, turns the angle. |
| [Control of an induction machine](../lib/ElectricalBlocks/BLOCKS.md#control-of-an-induction-machine) | `library.induction_control` | Field-oriented control along the rotor flux. It follows a torque and weakens the field where the voltage runs out. It relies on the data of the machine and leaves saturation out. |
| [Voltage and frequency control](../lib/ElectricalBlocks/BLOCKS.md#voltage-and-frequency-control) | `library.scalar_control` | Feeds a machine with a voltage in proportion to its frequency. The shaft of an induction machine stays behind the wanted speed by the slip. A negative speed turns the field backwards. |
| [Six-step commutation](../lib/ElectricalBlocks/BLOCKS.md#six-step-commutation) | `library.six_step_commutation` | Connects two of the three phases of a brushless machine to the supply, those whose induced voltage is at its flat top. The third is off. A pulse input sets how much of the supply is used. |
| [Hysteresis current control](../lib/ElectricalBlocks/BLOCKS.md#hysteresis-current-control) | `library.hysteresis_control` | Switches each leg of an inverter so that the current of its phase stays near its reference. The frequency of the pulses follows by itself. In a star without neutral the phases disturb each other, and a current can go up to twice as far. |
| [Current controller with field winding](../lib/ElectricalBlocks/BLOCKS.md#current-controller-with-field-winding) | `library.field_current_controller` | Regulators for the currents d and q and the field current of a synchronous machine. The field and the d axis share a flux, so both are regulated together: a step of one current does not disturb the other. |
| [Current references with field winding](../lib/ElectricalBlocks/BLOCKS.md#current-references-with-field-winding) | `library.field_current_reference` | Currents d and q and the field current for a wanted torque, with the least heat in the windings. The field current changes slowly, so d and q are chosen for the field current that there is, and the torque is right meanwhile, too. |
| [Control of a machine with field winding](../lib/ElectricalBlocks/BLOCKS.md#control-of-a-machine-with-field-winding) | `library.field_winding_control` | Field-oriented control of a synchronous machine with a field winding, with or without magnets. It follows a torque with the least heat in the windings and weakens the field where the voltage runs out. |
| [Brushless current controller](../lib/ElectricalBlocks/BLOCKS.md#brushless-current-controller) | `library.brushless_current_controller` | Regulates the current that flows through the two active phases of a brushless machine. Its outputs go to a pulse-width modulator and to the six-step commutation. To brake a turning machine with a controlled current, the pulses have to interrupt both valves. |
| [DC current controller](../lib/ElectricalBlocks/BLOCKS.md#dc-current-controller) | `library.dc_current_controller` | Regulates the current of a DC machine through a chopper or a full bridge. The voltage that the speed induces is known in advance and added. |
| [DC voltage controller](../lib/ElectricalBlocks/BLOCKS.md#dc-voltage-controller) | `library.dc_voltage_controller` | Asks for the current that keeps the voltage of a capacitor, such as the one between two converters. A current controller has to provide it. The current of the load is added at once, if it is measured. |
| [Direct torque control](../lib/ElectricalBlocks/BLOCKS.md#direct-torque-control) | `library.direct_torque_control` | Switches the valves of an inverter directly so that torque and stator flux of an induction machine stay within bands. The torque reacts at once, but it has a ripple that depends on the sampling frequency. |
| [Direct torque control with space vectors](../lib/ElectricalBlocks/BLOCKS.md#direct-torque-control-with-space-vectors) | `library.direct_torque_vector_control` | Controls torque and stator flux of an induction machine through a modulator, with pulses of a constant frequency and little ripple. It has no regulators to tune and relies on the data of the machine. |
| [Control of an induction motor for one phase](../lib/ElectricalBlocks/BLOCKS.md#control-of-an-induction-motor-for-one-phase) | `library.single_phase_induction_control` | Field-oriented control of a motor with a main and an auxiliary winding, each at a full bridge. The torque is steady although the windings differ, because the currents are controlled so that the rotor sees a machine with two equal phases. |
| [Direct torque control for one phase](../lib/ElectricalBlocks/BLOCKS.md#direct-torque-control-for-one-phase) | `library.single_phase_torque_control` | Switches two full bridges directly so that torque and stator flux of a motor with a main and an auxiliary winding stay within bands. The ripple depends on the sampling frequency. |
| [Reluctance commutation](../lib/ElectricalBlocks/BLOCKS.md#reluctance-commutation) | `library.reluctance_commutation` | Turns the phases of a switched reluctance machine on and off at given angles. To brake, it uses the mirrored angles behind the aligned position. |
| [Reluctance hysteresis control](../lib/ElectricalBlocks/BLOCKS.md#reluctance-hysteresis-control) | `library.reluctance_hysteresis_control` | Switches the asymmetric half bridge of each active phase of a switched reluctance machine so that its current stays near the reference. A phase that is no longer active is switched off with both valves, and its current ends quickly. |
| [Reluctance current controller](../lib/ElectricalBlocks/BLOCKS.md#reluctance-current-controller) | `library.reluctance_current_controller` | A sampled regulator for each phase of a switched reluctance machine. It gives duty cycles for the pulses of the asymmetric half bridges. The regulator of a phase that is not active starts anew. |
| [Stepper driver logic](../lib/ElectricalBlocks/BLOCKS.md#stepper-driver-logic) | `library.stepper_driver` | Counts step pulses up or down and switches the valves so that the currents of a stepper motor turn its field by one step for each pulse. Two windings: a full bridge for each. Four windings: one valve from each outer end to the lower rail, with the taps at the upper one. The stepper motor driver has the valves inside. |

### Motors

| Block | Type | |
|---|---|---|
| [DC motor](../lib/ElectricalBlocks/BLOCKS.md#dc-motor) | `library.dc_motor` | A motor with a commutator, with magnets or a separate, shunt, series or compound field. With a series field it also runs on alternating current, as a universal motor. A series motor without a load runs away. Saturation, iron loss and the voltage of the brushes are left out. |
| [Induction motor](../lib/ElectricalBlocks/BLOCKS.md#induction-motor) | `library.induction_motor` | An asynchronous machine for circuits, with a cage or a wound rotor. The slip rings of a wound rotor are signals, not terminals. Saturation, iron loss and deep rotor bars are left out; the induction machine with signals has a saturation curve. |
| [Permanent-magnet motor](../lib/ElectricalBlocks/BLOCKS.md#permanent-magnet-motor) | `library.permanent_magnet_motor` | A synchronous machine for circuits, with magnets on the surface of the rotor and sinusoidal flux. One to six phases, or two stars of three. A single phase has no torque in some positions and does not start by itself. Saturation and iron loss are left out. |
| [Brushless DC motor](../lib/ElectricalBlocks/BLOCKS.md#brushless-dc-motor) | `library.brushless_motor` | A machine for circuits with magnets and a trapezoidal induced voltage, fed in six steps. While a phase is off, its terminal shows the induced voltage. Saturation and iron loss are left out. |
| [Induction motor for one phase](../lib/ElectricalBlocks/BLOCKS.md#induction-motor-for-one-phase) | `library.single_phase_induction_motor` | An asynchronous motor with a main and an auxiliary winding, a cage, capacitors and a centrifugal switch. Without the auxiliary winding it has no torque at rest. Saturation and iron loss are left out. |
| [Stepper motor](../lib/ElectricalBlocks/BLOCKS.md#stepper-motor) | `library.stepper_motor` | A motor whose rotor goes from step to step. With a constant current in both windings it holds its position. Two windings need a full bridge each, four halves only one valve each. When such a valve opens, the current goes over to the other half, but the energy of the leakage flux needs a path of its own, such as a diode to a higher voltage. Saturation and iron loss are left out. |
| [Switched reluctance motor](../lib/ElectricalBlocks/BLOCKS.md#switched-reluctance-motor) | `library.switched_reluctance_motor` | A motor for circuits with teeth on stator and rotor, whose phases are fed one after the other. Its flux saturates and comes from a formula or a table. A resistance beside the turns stands for the loss in the iron. The phases do not influence each other. |

### Bridges

| Block | Type | |
|---|---|---|
| [Reluctance bridge](../lib/ElectricalBlocks/BLOCKS.md#reluctance-bridge) | `library.reluctance_bridge` | Two valves and two diodes for each phase of a switched reluctance motor. The current of a phase keeps its direction. With both valves the phase gets the supply voltage, with one of them none, and with neither the current goes back to the supply. It takes the gates as the reluctance controllers give them. |
| [Stepper motor driver](../lib/ElectricalBlocks/BLOCKS.md#stepper-motor-driver) | `library.stepper_motor_driver` | Moves a stepper motor on by one step for each pulse, and limits its currents by switching. Two windings: a full bridge for each. Four windings: one valve from each outer end to n, with a clamp for the leakage flux; the taps of the motor are joined to the supply. |
| [Half bridge](../lib/ElectricalBlocks/BLOCKS.md#half-bridge) | `library.half_bridge` | Two valves between the rails p and n, with the output between them. Current can flow in both directions, the voltage has one sign: a chopper for two quadrants. If both gates are on, the supply is shorted. |
| [Full bridge](../lib/ElectricalBlocks/BLOCKS.md#full-bridge) | `library.full_bridge` | Four valves between the rails p and n, with the load between a and b. Voltage and current can have both signs: a chopper for four quadrants, or an inverter for one phase. |
| [Asymmetric half bridge](../lib/ElectricalBlocks/BLOCKS.md#asymmetric-half-bridge) | `library.asymmetric_bridge` | One valve leads from p to a, the other from b to n, and two diodes return the current to the supply. Current flows only from a through the load to b, the voltage can have both signs: a chopper for two quadrants. |
| [Chopper for one quadrant](../lib/ElectricalBlocks/BLOCKS.md#chopper-for-one-quadrant) | `library.one_quadrant_chopper` | One valve and one diode between the rails p and n, with the output between them. For one quadrant only, choose a GTO: the diode beside another valve lets a load with a higher voltage than the supply feed back. |

### Control pieces

| Block | Type | |
|---|---|---|
| [Lead-lag](../lib/ElectricalBlocks/BLOCKS.md#lead-lag) | `library.lead_lag` | Gain times (1 + s lead) / (1 + s lag). A limit on the state is left as soon as the input allows it, a limit on the output only when the state has come back. |
| [Washout](../lib/ElectricalBlocks/BLOCKS.md#washout) | `library.washout` | Gain times s T / (1 + s T): passes changes and forgets what stays. It starts at rest, with the output zero. |
| [Limited integrator](../lib/ElectricalBlocks/BLOCKS.md#limited-integrator) | `library.limited_integrator` | Gain divided by s. With a limit on the state it leaves the limit at the instant at which the input changes its sign. |
| [Value gate](../lib/ElectricalBlocks/BLOCKS.md#value-gate) | `library.value_gate` | Passes the highest or the lowest of several values. Limiters use it to take over from a regulator. |
| [Exciter saturation](../lib/ElectricalBlocks/BLOCKS.md#exciter-saturation) | `library.exciter_saturation` | How much more field current an exciter needs because its iron saturates, from the factor at two voltages. |

### Exciters

| Block | Type | |
|---|---|---|
| [Exciter with DC machine](../lib/ElectricalBlocks/BLOCKS.md#exciter-with-dc-machine) | `library.dc_exciter` | A direct-current machine feeds the field, and a regulator with a lag feeds the field of that machine. With an independent supply it is an exciter of type DC1C, fed from the terminals one of type DC2C, after the descriptions in its sources. |
| [Exciter with DC machine and PID regulator](../lib/ElectricalBlocks/BLOCKS.md#exciter-with-dc-machine-and-pid-regulator) | `library.dc_exciter_pid` | A direct-current machine with a newer digital regulator. In its form of 2016 it is an exciter of type DC4C: a rectifier with a source of its own stands between regulator and machine. In that of 2005 it is one of type DC4B. |
| [Exciter with alternator and diodes](../lib/ElectricalBlocks/BLOCKS.md#exciter-with-alternator-and-diodes) | `library.ac_exciter` | An alternator feeds the field through diodes, often without brushes. In its form of 2016 it is an exciter of type AC1C, which also limits voltage and current of the exciter's field. With a second stage that reads this current it is one of type AC2C, and with a feedback from the regulator one of type AC5C. In its form of 1981 it is one of type AC1. |
| [Exciter with alternator and PID regulator](../lib/ElectricalBlocks/BLOCKS.md#exciter-with-alternator-and-pid-regulator) | `library.ac_exciter_pid` | An alternator with diodes. A digital regulator with three parts drives it through a rectifier with a source of its own. An exciter of type AC8C, after the description in its source; with a constant source it is close to the older AC8B. |
| [Exciter with alternator and regulator of its field current](../lib/ElectricalBlocks/BLOCKS.md#exciter-with-alternator-and-regulator-of-its-field-current) | `library.ac_exciter_field_current` | An alternator with diodes. The voltage regulator gives the reference for an inner regulator, which reads field current and field voltage. An exciter of type AC7C, after the description in its source. |
| [Exciter with alternator that feeds its regulator](../lib/ElectricalBlocks/BLOCKS.md#exciter-with-alternator-that-feeds-its-regulator) | `library.ac_exciter_self_fed` | An alternator with diodes. The regulator takes its power from the field voltage itself, so the drive of the exciter is a product of both. An exciter of type AC3C, after the description in its source. |
| [Exciter with alternator and thyristors](../lib/ElectricalBlocks/BLOCKS.md#exciter-with-alternator-and-thyristors) | `library.ac_exciter_controlled` | An alternator with a constant voltage feeds the field through a controlled rectifier. Its ceiling does not depend on the terminals. An exciter of type AC4C, after the description in its source. |
| [Exciter with alternator and regulator fed from the terminals](../lib/ElectricalBlocks/BLOCKS.md#exciter-with-alternator-and-regulator-fed-from-the-terminals) | `library.ac_exciter_terminal_fed` | An alternator with diodes. The electronic regulator lives on the terminal voltage, so its limits fall with it, and a limiter of the exciter's field current takes away from its output. An exciter of type AC6C, after the description in its source. |
| [Exciter with alternator and power stage](../lib/ElectricalBlocks/BLOCKS.md#exciter-with-alternator-and-power-stage) | `library.ac_exciter_power_stage` | An alternator with diodes. A voltage regulator gives the reference for a regulator of the exciter's field current, which drives a thyristor bridge or a chopper. A second source may add voltage from the stator current. An exciter of type AC9C, after the description in its source; only the narrow transitions of the chopper are an addition. |
| [Exciter with alternator and three regulators](../lib/ElectricalBlocks/BLOCKS.md#exciter-with-alternator-and-three-regulators) | `library.ac_exciter_paths` | An alternator with diodes. Voltage regulator, limiters and stabiliser each have a regulator of their own, and the one in charge drives the exciter. A second source can help while the terminal voltage is low. An exciter of type AC11C, after the description in its source; only the narrow range in which the second source comes in is an addition. |
| [Static exciter](../lib/ElectricalBlocks/BLOCKS.md#static-exciter) | `library.static_exciter` | A thyristor bridge feeds the field from the terminals, so its highest voltage falls with theirs. In its form of 2016 it is an exciter of type ST1C, in that of 1981 one of type ST1. |
| [Static exciter with two regulators](../lib/ElectricalBlocks/BLOCKS.md#static-exciter-with-two-regulators) | `library.source_controlled_exciter` | A controlled rectifier behind a source made of terminal voltage and stator current. An inner regulator can hold the field voltage. In its form of 2016 it is an exciter of type ST4C, in that of 2005 one of type ST4B. |
| [Static exciter with three paths](../lib/ElectricalBlocks/BLOCKS.md#static-exciter-with-three-paths) | `library.static_exciter_paths` | A thyristor bridge at the terminals. Voltage regulator and limiters each have two stages of lead and lag of their own, and the path of the one that acts drives the bridge. An exciter of type ST5C, after the description in its source. |
| [Static exciter with limiter of the field current](../lib/ElectricalBlocks/BLOCKS.md#static-exciter-with-limiter-of-the-field-current) | `library.static_exciter_feedforward` | A controlled rectifier. The voltage regulator acts through an inner regulator of the field voltage and past it, and a limiter of the field current takes over at a gate. An exciter of type ST6C, after the descriptions in its sources. |
| [Static exciter with regulator of the field current](../lib/ElectricalBlocks/BLOCKS.md#static-exciter-with-regulator-of-the-field-current) | `library.static_exciter_field_current` | A controlled rectifier. The voltage regulator gives the reference for an inner regulator of the field current. A second source can add voltage from the stator current. An exciter of type ST8C, after the descriptions in its sources. |
| [Static exciter with compound source](../lib/ElectricalBlocks/BLOCKS.md#static-exciter-with-compound-source) | `library.static_exciter_compound` | The rectifier is fed from terminal voltage and stator current together, and the regulator controls how much of it reaches the field. The field voltage never becomes negative. An exciter of type ST2C, after the description in its source. |
| [Static exciter with loop of the field voltage](../lib/ElectricalBlocks/BLOCKS.md#static-exciter-with-loop-of-the-field-voltage) | `library.static_exciter_field_voltage` | A controlled rectifier behind a source made of terminal voltage and stator current. The voltage regulator gives the reference for a loop that holds the field voltage. An exciter of type ST3C, after the description in its source. |
| [Static exciter with limited reference](../lib/ElectricalBlocks/BLOCKS.md#static-exciter-with-limited-reference) | `library.static_exciter_reference` | A thyristor bridge at the terminals. The limiters change the reference of the voltage, which has limits of its own, and a slow feedback of the field voltage replaces an integral. An exciter of type ST7C, after the descriptions in its sources. In both, the feedback lowers the limits behind the gain; with K_L = K_H = 1 the upper one is then below many usual operating points. |
| [Static exciter with differential part](../lib/ElectricalBlocks/BLOCKS.md#static-exciter-with-differential-part) | `library.static_exciter_differential` | A controlled rectifier. Fast changes of the terminal voltage act on it directly, outside a dead band. Its integral is a feedback of its own limited output, so it never runs away. An exciter of type ST9C, after the description in its source; the change between the two integral times is sharp. |
| [Static exciter with path for the stabiliser](../lib/ElectricalBlocks/BLOCKS.md#static-exciter-with-path-for-the-stabiliser) | `library.static_exciter_stages` | A controlled rectifier. Voltage regulator, limiters and stabiliser each have two stages of lead and lag, and the stabiliser can go on working while a limiter is in charge. An exciter of type ST10C, after the description in its source. |

### Stabilisers

| Block | Type | |
|---|---|---|
| [Stabiliser with one input](../lib/ElectricalBlocks/BLOCKS.md#stabiliser-with-one-input) | `library.speed_stabiliser` | Damps the swings of a machine through its exciter: a washout, a filter against twisting of the shaft, two stages of lead and lag, and limits. Its input is speed, frequency or power, as its change or as a whole. A stabiliser of type PSS1A, after the descriptions in its sources. |
| [Stabiliser with two inputs](../lib/ElectricalBlocks/BLOCKS.md#stabiliser-with-two-inputs) | `library.dual_stabiliser` | Finds the change of speed from speed and electrical power together. So it neither sees the twisting of the shaft nor reacts to a change of the turbine power. A stabiliser of type PSS2C, after the description in its source; with three stages and without the switch it is one of type PSS2B, and with integrators one of type PSS7C. |

### Governors

| Block | Type | |
|---|---|---|
| [Governor with droop](../lib/ElectricalBlocks/BLOCKS.md#governor-with-droop) | `library.steam_governor` | The simplest governor: the valve follows the speed with a droop, and a steam turbine with a reheater follows the valve. A governor of type TGOV1, after the descriptions in its sources. |
| [Governor and steam turbine](../lib/ElectricalBlocks/BLOCKS.md#governor-and-steam-turbine) | `library.steam_turbine_governor` | A valve with limits on its speed and its way, and a steam turbine of up to four stages on one or two shafts. A governor of type IEEEG1, after the descriptions in its sources. The dead band at the valve, a loose gear, is not included. |
| [Governor and water turbine](../lib/ElectricalBlocks/BLOCKS.md#governor-and-water-turbine) | `library.hydro_governor` | A gate with limits on its speed and its way, an additional droop for fast changes, and a water turbine for small changes. When the gate opens, the power falls at first, because the water has to gain speed. A governor of type IEEEG3, after the descriptions in its sources. The load reference is a position of the gate. |
| [Load controller](../lib/ElectricalBlocks/BLOCKS.md#load-controller) | `library.load_controller` | Brings the electrical power back to its set value within minutes. It moves the load reference of a governor. A controller of type LCFB1, after the description in its source. |

### Machines for grids

| Block | Type | |
|---|---|---|
| [Classical machine](../lib/ElectricalBlocks/BLOCKS.md#classical-machine) | `library.classical_machine` | The simplest synchronous machine: a constant voltage behind a reactance, and the inertia of the shaft. Good for the first swing. It does not read the field voltage. |
| [Machine with transient windings](../lib/ElectricalBlocks/BLOCKS.md#machine-with-transient-windings) | `library.transient_machine` | A synchronous machine whose rotor has a field winding and one winding in the q axis, or the field winding alone, which is also called model 1.0. Both axes may have different transient reactances. The iron raises the field current by a factor that follows the transient voltage of the q axis. |
| [Machine with round rotor](../lib/ElectricalBlocks/BLOCKS.md#machine-with-round-rotor) | `library.round_rotor_machine` | A synchronous machine for steam and gas turbines: field and damper in the d axis, two windings in the q axis, and saturation of both axes. A machine of type GENROU, or GENROE with the power law, after the descriptions in its sources. |
| [Machine with salient poles](../lib/ElectricalBlocks/BLOCKS.md#machine-with-salient-poles) | `library.salient_pole_machine` | A synchronous machine for water turbines: field and damper in the d axis, a damper in the q axis, and saturation of the d axis. A machine of type GENSAL, or GENSAE with the power law, after the descriptions in its sources. |
| [Machine with saturated reactances](../lib/ElectricalBlocks/BLOCKS.md#machine-with-saturated-reactances) | `library.saturable_machine` | A synchronous machine with a round rotor or salient poles, in which the iron makes all reactances smaller but the leakage. A machine of type GENQEC, GENTPJ or GENTPF, after the descriptions in its sources. In the network it needs a row in the table of the saturated machines. In its stator, the speed counts as rated. |
| [Several machines with round rotor](../lib/ElectricalBlocks/BLOCKS.md#several-machines-with-round-rotor) | `library.round_rotor_machines` | Equal machines with round rotor in one block, with lists instead of single signals. Each has its own operating point and its own place in the network. What one of them does is described at the block "Machine with round rotor". |
| [Meter of a grid machine](../lib/ElectricalBlocks/BLOCKS.md#meter-of-a-grid-machine) | `library.grid_machine_meter` | Finds the values that need both the machine and the network, such as power, terminal voltage and field current. Exciters read them. It fits every machine for grid studies. |
| [Scale of a field winding](../lib/ElectricalBlocks/BLOCKS.md#scale-of-a-field-winding) | `library.field_winding_scale` | Joins the field of a machine in per unit to a circuit, such as a rectifier. In the circuit the winding is a current source: it takes the current from here and gives back the voltage at its terminals. Resistance and inductance of the winding are already in the machine. |

### Networks

| Block | Type | |
|---|---|---|
| [Network in phasors](../lib/ElectricalBlocks/BLOCKS.md#network-in-phasors) | `library.grid_network` | Lines, transformers with taps, shunts and loads, and all machines with their stators. It finds the voltages of all buses at each instant. Faults of one, two or three phases and outages begin and end at given times. The frequency counts as rated in all reactances. |

### Lines

| Block | Type | |
|---|---|---|
| [Line with travelling waves](../lib/ElectricalBlocks/BLOCKS.md#line-with-travelling-waves) | `library.travelling_wave_line` | A long line or cable for up to twelve conductors that act on each other, with the same values at all frequencies. For three phases the terminals are a1, b1, c1 and a2, b2, c2, for more it goes on with d. The waves themselves are the states, so there is no delay and no fixed step. Seen from outside the line is its characteristic impedance with a voltage behind it, so it can be joined to a source, a switch or another line directly. |
| [Overhead line that depends on the frequency](../lib/ElectricalBlocks/BLOCKS.md#overhead-line-that-depends-on-the-frequency) | `library.overhead_line` | A long overhead line from the places of its wires, with the skin effect and the return through the ground. Both raise the resistance and lower the inductance at high frequencies, so a steep wave is worn down as on a real line. The waves themselves are the states, so there is no delay and no fixed step. Seen from outside the line is its characteristic impedance with a voltage behind it, so it can be joined to a source, a switch or another line directly. It never gives energy that it did not get. |
| [Line or cable](../lib/ElectricalBlocks/BLOCKS.md#line-or-cable) | `library.sectioned_line` | A line for one phase, or a cable for direct current, from a to b with the return n. Resistance and inductance are those of both conductors together. It is made of sections and good for frequencies at which a section is much shorter than a wave. |
| [Pair of coupled lines](../lib/ElectricalBlocks/BLOCKS.md#pair-of-coupled-lines) | `library.coupled_line_pair` | Two equal conductors with a common return n. The first leads from a1 to b1, the second from a2 to b2. A current or voltage of one acts on the other. It is made of sections and good for frequencies at which a section is much shorter than a wave. |
| [Cable with plugs](../lib/ElectricalBlocks/BLOCKS.md#cable-with-plugs) | `library.wired_cable` | Joins the terminals a1, a2 and so on to b1, b2 and so on, each through a wire and two contacts. The wires do not act on each other, and there is no capacitance between them. The blocks for lines have both. |
| [Three-phase impedance](../lib/ElectricalBlocks/BLOCKS.md#three-phase-impedance) | `library.three_phase_impedance` | Resistance and inductance of three equal phases, given for balanced currents and for a current to earth. It stands for a short line or for the inside of a grid. The mutual resistance is that of the common return, a third of the difference between zero and positive sequence. It is the same at all frequencies. |
| [Three-phase line or cable](../lib/ElectricalBlocks/BLOCKS.md#three-phase-line-or-cable) | `library.three_phase_line` | A transposed line from side 1 to side 2, with earth or the screens at the terminal n. It is made of sections and good for frequencies at which a section is much shorter than a wave. The mutual resistance is that of the common return, a third of the difference between zero and positive sequence. It is the same at all frequencies. |
| [Line with several conductors](../lib/ElectricalBlocks/BLOCKS.md#line-with-several-conductors) | `library.multiconductor_line` | One to twelve conductors with a common return at n, such as phases with a neutral or two circuits on one tower. The conductors are called a, b, c, d and so on, and lead from a1 to a2, b1 to b2. They may all be different. It is made of sections and good for frequencies at which a section is much shorter than a wave. |

### Converters

| Block | Type | |
|---|---|---|
| [DC converter](../lib/ElectricalBlocks/BLOCKS.md#dc-converter) | `library.dc_converter` | A buck, boost or buck-boost converter with its coil and output capacitor. Input and output share the terminal n. The supply is not part of it. |
| [DC converter, mean values](../lib/ElectricalBlocks/BLOCKS.md#dc-converter-mean-values) | `library.average_dc_converter` | A buck, boost or buck-boost converter as it behaves on average over the pulses, for long runs and for the design of controllers. It takes the duty cycle, not gates, and shows no ripple. Gaps in the current of the coil are included. |
| [Bridge, mean values](../lib/ElectricalBlocks/BLOCKS.md#bridge-mean-values) | `library.average_bridge` | A voltage source converter as it behaves on average over the pulses, for long runs and for the design of controllers. It takes the references of the modulator, not gates. Between p and n the legs draw as much power as they give to a, b, c. Dead time and a bridge with all gates off are not described. |
| [Three-phase bridge](../lib/ElectricalBlocks/BLOCKS.md#three-phase-bridge) | `library.three_phase_bridge` | Six valves between the rails p and n: an inverter, or a rectifier that can also give energy back. The currents count into a, b, c, so an inverter that feeds a load shows them with a minus. If both gates of a leg are on, the supply is shorted. |
| [Three-phase bridge with three levels](../lib/ElectricalBlocks/BLOCKS.md#three-phase-bridge-with-three-levels) | `library.three_level_bridge` | Joins each phase to the upper rail p, the middle m or the lower rail n. For p the first two gates of a phase are on, for m the two in the middle, for n the last two. The currents count into a, b, c, so an inverter that feeds a load shows them with a minus. |
| [Vienna rectifier](../lib/ElectricalBlocks/BLOCKS.md#vienna-rectifier) | `library.vienna_rectifier` | Six diodes and one switch in each phase. While the switch is on, the phase is joined to the middle m and the current of its coil grows. When it is off, the coil drives its current through a diode into p or out of n. Power flows only into the output. |
| [Three-phase diode rectifier](../lib/ElectricalBlocks/BLOCKS.md#three-phase-diode-rectifier) | `library.diode_rectifier` | Six diodes from the phases a, b, c to the output p and n. The voltage has six pulses in each period. At voltage sources without any resistance or coil, give the diodes a small resistance. |
| [Three-phase thyristor bridge](../lib/ElectricalBlocks/BLOCKS.md#three-phase-thyristor-bridge) | `library.thyristor_bridge` | Six thyristors from the phases a, b, c to the output p and n. The current flows out of p only. With a firing angle above a quarter turn the voltage is negative, and power goes back into the grid. |
| [Arm of modules](../lib/ElectricalBlocks/BLOCKS.md#arm-of-modules) | `library.modular_arm` | Modules in series from p to n, each with a capacitor and two or four valves, and a coil. The modulator for modules in series gives the gates. Nothing here keeps the capacitors at the same voltage, that is the task of a controller. |
| [Leg of modules](../lib/ElectricalBlocks/BLOCKS.md#leg-of-modules) | `library.modular_leg` | An arm of modules from p to the phase a, and one from a to n. The gates of the upper arm come first. The modulator for modules in series gives the gates. Nothing here keeps the capacitors at the same voltage, that is the task of a controller. |
| [Modular multilevel converter](../lib/ElectricalBlocks/BLOCKS.md#modular-multilevel-converter) | `library.modular_converter` | Three legs of modules between p and n, with the phases a, b, c. The arms are in the order upper a, lower a, upper b, and so on. The modulator for modules in series gives the gates. Nothing here keeps the capacitors at the same voltage, that is the task of a controller. |
| [Three-phase rectifier, mean values](../lib/ElectricalBlocks/BLOCKS.md#three-phase-rectifier-mean-values) | `library.average_rectifier` | A bridge with six thyristors or diodes without ripple and harmonics. The direct voltage is the mean value with overlap, and the alternating currents are sines. It is good for changes much slower than a period, for a current that has no gaps, and for an overlap below a sixth of a period. Both sides are joined only by their power, so the direct side needs a point at the reference of its own. |

### Switches

| Block | Type | |
|---|---|---|
| [Switch with positions](../lib/ElectricalBlocks/BLOCKS.md#switch-with-positions) | `library.position_switch` | Joins the common terminal of each pole to one of its contacts, or to none. The poles are called a, b, c and so on, and the contacts of pole a are a1, a2 and so on. There is one gate for each position, and the block "Gates of a position" makes them from a number. |
| [Gates of a position](../lib/ElectricalBlocks/BLOCKS.md#gates-of-a-position) | `library.position_gates` | Turns on the gate whose number is nearest to the input. At 0, or beyond the last position, all gates are off. |
| [Circuit breaker](../lib/ElectricalBlocks/BLOCKS.md#circuit-breaker) | `library.breaker` | Closed while its gate is on. When the gate goes off, it opens at the next moment at which its current is zero, as the arc in a breaker ends there. The voltage of the arc is left out, so it cannot interrupt a direct current. |
| [Fault](../lib/ElectricalBlocks/BLOCKS.md#fault) | `library.fault` | Joins two points through a resistance while its gate is on. For a fault to earth, connect b to the reference. |
| [Switch controlled by a voltage](../lib/ElectricalBlocks/BLOCKS.md#switch-controlled-by-a-voltage) | `library.voltage_controlled_switch` | Closes when the voltage from control_p to control_n rises above the threshold, and opens when it falls below. The control takes no current. An ideal open switch cannot carry the current of a coil, so that needs another path. |
| [Switch controlled by a current](../lib/ElectricalBlocks/BLOCKS.md#switch-controlled-by-a-current) | `library.current_controlled_switch` | Closes when the current from control_p to control_n rises above the threshold, and opens when it falls below. Both control terminals are joined like by a wire. An ideal open switch cannot carry the current of a coil, so that needs another path. |
| [Three-phase switch](../lib/ElectricalBlocks/BLOCKS.md#three-phase-switch) | `library.three_phase_switch` | Joins side 1 and side 2 while its gate is on. It opens at once, so the current of a coil needs another path then. To open at the zero of the current, take the three-phase breaker. |
| [Three-phase breaker](../lib/ElectricalBlocks/BLOCKS.md#three-phase-breaker) | `library.three_phase_breaker` | Closed while its gate is on. When the gate goes off, each pole opens at the next zero of its own current, as the arc in a breaker ends there. The voltage of the arc is left out, so it cannot interrupt a direct current. |
| [Three-phase fault](../lib/ElectricalBlocks/BLOCKS.md#three-phase-fault) | `library.three_phase_fault` | Joins the chosen phases with each other while its gate is on, and with n if the fault reaches earth. All seven choices of phases are possible; one phase alone needs earth. |

### Transformers

| Block | Type | |
|---|---|---|
| [Transformer](../lib/ElectricalBlocks/BLOCKS.md#transformer) | `library.single_phase_transformer` | Two to six windings on one core. Winding k lies between pk and nk, and all p have the same polarity. Currents count into the p terminals. The core does not saturate. |
| [Transformer with taps](../lib/ElectricalBlocks/BLOCKS.md#transformer-with-taps) | `library.tap_changing_transformer` | The gates choose the tap of the second winding that is in use, and so its voltage. One gate is on at a time, and the current passes from one tap to the next without a gap if both gates change at once. Then the current of the first winding jumps, so a coil in front of it needs a core resistance as another path. For taps on the side of the supply, turn the block round. |
| [Three-phase transformer](../lib/ElectricalBlocks/BLOCKS.md#three-phase-transformer) | `library.three_phase_transformer` | Two windings for each phase, in star, delta or zigzag. The clock number of a vector group such as Dyn11 is a setting: if side 1 has the higher voltage, 11 is the number in that name. The shift comes from the way the windings are joined, so it is also right for unbalanced voltages and for harmonics. The core does not saturate. |
| [Earthing transformer](../lib/ElectricalBlocks/BLOCKS.md#earthing-transformer) | `library.earthing_transformer` | Gives a network without a neutral a point n that can be earthed. Each phase has two halves on two limbs. Equal currents in all phases cancel each other on every limb, so a current to earth passes easily, while balanced voltages drive only the magnetising current. |
| [Three-phase transformer with three windings](../lib/ElectricalBlocks/BLOCKS.md#three-phase-transformer-with-three-windings) | `library.three_winding_transformer` | Three windings for each phase on one core, each in star, delta or zigzag and with a clock number of its own. With a star and a delta of the same voltage it feeds two rectifiers whose ripples fill each other's gaps. The leakage inductances are those of the equivalent star, which follows from three short-circuit tests. The core does not saturate. |
| [Phase-shifting transformer](../lib/ElectricalBlocks/BLOCKS.md#phase-shifting-transformer) | `library.phase_shifting_transformer` | Side 2 is ahead of side 1 by any angle. Each of its phases has two windings in series on two limbs, and their numbers of turns make the angle, as in a zigzag with unequal halves. Several of them feed rectifiers with 18, 24 or more pulses, or drive power through one of two parallel lines. |
| [Coupled windings](../lib/ElectricalBlocks/BLOCKS.md#coupled-windings) | `library.coupled_windings` | One to twelve windings with a mutual inductance between any two. Winding k lies between pk and nk, with its dot at pk. The currents count into the p terminals. |

### Storage with terminals

| Block | Type | |
|---|---|---|
| [Battery](../lib/ElectricalBlocks/BLOCKS.md#battery) | `library.battery` | A battery whose open voltage follows a formula: it falls fast at first, then slowly, and fast again near the end. Temperature, ageing and self-discharge are left out. |
| [Supercapacitor](../lib/ElectricalBlocks/BLOCKS.md#supercapacitor) | `library.supercapacitor` | A double-layer capacitor whose charge moves on into slow branches, so its voltage changes after the current has ended. |
| [Electrolyser](../lib/ElectricalBlocks/BLOCKS.md#electrolyser) | `library.electrolyser` | A stack of cells that make hydrogen from water, at a fixed temperature and pressure, with the losses of activation and resistance, and the charge layer. |

### Storage with signals

| Block | Type | |
|---|---|---|
| [Battery from tables](../lib/ElectricalBlocks/BLOCKS.md#battery-from-tables) | `library.table_battery` | A battery whose open voltage, resistance and resistor-capacitor pairs are given at some charge levels, with straight lines in between. Temperature, ageing and self-discharge are left out. In a circuit it is a voltage source in series with a resistor, both given by its outputs. |

### Protection

| Block | Type | |
|---|---|---|
| [Fuse](../lib/ElectricalBlocks/BLOCKS.md#fuse) | `library.fuse` | Melts when the integral of its squared current reaches a limit, and stays open for ever. The voltage of the arc is left out. |
| [Relay](../lib/ElectricalBlocks/BLOCKS.md#relay) | `library.relay_switch` | A coil between p and n that moves contacts. Pole a joins its terminal a to a1 while the relay is pulled and to a2 while it rests, pole b does the same with b1 and b2, and so on. The contacts change after the times of the relay, without bouncing. If the coil lets go before the contact has moved, nothing happens. The relay is at rest at the start. |
| [Current limiter](../lib/ElectricalBlocks/BLOCKS.md#current-limiter) | `library.current_limiter` | Behaves like a small resistor until its current reaches a limit. Then the current stays at the limit, whatever the voltage is, and the limiter turns the rest of the power into heat. A coil in series that carries more at the start is refused. |

### Loads and impedances

| Block | Type | |
|---|---|---|
| [Load with constant power or current](../lib/ElectricalBlocks/BLOCKS.md#load-with-constant-power-or-current) | `library.controlled_load` | The current of a load that takes the power or the current that the input asks for. Below its lowest voltage it becomes the resistor that takes the same there. |
| [Three-phase RLC](../lib/ElectricalBlocks/BLOCKS.md#three-phase-rlc) | `library.three_phase_rlc` | Resistor, coil and capacitor of each phase between side 1 and side 2, in series or side by side. The phases do not act on each other and may differ. A phase in which all three are 0 is left open. |
| [Three-phase load](../lib/ElectricalBlocks/BLOCKS.md#three-phase-load) | `library.three_phase_load` | Resistor, coil and capacitor in each branch of a star or a delta, in series or side by side. The branches may differ. A branch in which all three are 0 is left open. |
| [Three-phase load by its power](../lib/ElectricalBlocks/BLOCKS.md#three-phase-load-by-its-power) | `library.three_phase_rated_load` | Resistor, coil and capacitor in each branch of a star or a delta. Their values follow from the powers at rated voltage and frequency and then stay, so at another voltage the power changes with its square. A branch without any power is left open. |
| [Harmonic filter](../lib/ElectricalBlocks/BLOCKS.md#harmonic-filter) | `library.harmonic_filter` | Takes harmonics out of the network and gives reactive power at the grid frequency. Capacitor, coil and resistor follow from the reactive power, the harmonic and the quality. |
| [Three-phase load that follows signals](../lib/ElectricalBlocks/BLOCKS.md#three-phase-load-that-follows-signals) | `library.three_phase_variable_load` | Takes the active and reactive power that its inputs ask for, with constant power, constant current or constant impedance. Each branch of the star or delta looks at its own voltage, so it also fits unequal phases. It reacts within about a period and is meant for the fundamental, not for harmonics. At the start it finds the voltage first and takes little. In a star without neutral, unequal powers move the common point, and the voltages of the branches can differ a lot. |

### Meters

| Block | Type | |
|---|---|---|
| [Power sensor](../lib/ElectricalBlocks/BLOCKS.md#power-sensor) | `library.power_sensor` | Measures voltage, current and power without changing the circuit. The current flows from a to b, the voltage is measured from there to n. |
| [Three-phase meter](../lib/ElectricalBlocks/BLOCKS.md#three-phase-meter) | `library.three_phase_meter` | Put into the wires, it measures the currents from side 1 to side 2, the voltages against n and those between the phases. It takes no power and changes nothing. With the block "Power over a period" or "Power of the instant" it becomes a power meter; the power from side 1 to side 2 is positive. |

### Heat

| Block | Type | |
|---|---|---|
| [Heat capacity](../lib/ElectricalBlocks/BLOCKS.md#heat-capacity) | `library.heat_capacity` | A body that stores heat and has the same temperature everywhere. |
| [Resistance to heat](../lib/ElectricalBlocks/BLOCKS.md#resistance-to-heat) | `library.heat_resistance` | The heat flow is proportional to the difference of the temperatures. The resistance is given directly, or follows from a flat wall or from a surface in air or in a liquid. |
| [Layers of a chip (Cauer)](../lib/ElectricalBlocks/BLOCKS.md#layers-of-a-chip-cauer) | `library.cauer_ladder` | The way of the heat from a chip to its case, layer by layer. Every node is a real place, so ladders can be joined to others and to a heat sink. |
| [Layers of a chip (Foster)](../lib/ElectricalBlocks/BLOCKS.md#layers-of-a-chip-foster) | `library.foster_ladder` | The way of the heat from a chip to its case, from the resistances and time constants of a data sheet. Its inner nodes are no places. All heat arrives at the case at once, so with a heat sink behind it the case warms up too early; layers (Cauer) do not have this fault. Junction and case have the same temperature at the start. |
| [Heat sink](../lib/ElectricalBlocks/BLOCKS.md#heat-sink) | `library.heat_sink` | Stores heat and gives it to the air, still or moved by a fan. The temperature of the air is an input. What the air of a closed box takes up is the output "heat_flow", for a source of heat at that box. |
| [Resistor with heat](../lib/ElectricalBlocks/BLOCKS.md#resistor-with-heat) | `library.heating_resistor` | A resistor whose loss flows out of its terminal "heat" as heat. It stores none itself; join a heat capacity for that. |
| [Source of heat](../lib/ElectricalBlocks/BLOCKS.md#source-of-heat) | `library.heat_source` | The input is the heat flow into the terminal, such as the losses of a machine that are known as a signal. |
| [Surroundings](../lib/ElectricalBlocks/BLOCKS.md#surroundings) | `library.temperature_source` | Air, water or anything else whose temperature is the input, however much heat it takes. |
| [Meter for heat](../lib/ElectricalBlocks/BLOCKS.md#meter-for-heat) | `library.heat_meter` | Measures the temperature, the heat flow from a to b, and the heat that has passed since the start. For the temperature alone, leave b at an open end. |

### Motion

| Block | Type | |
|---|---|---|
| [Housing](../lib/ElectricalBlocks/BLOCKS.md#housing) | `library.housing` | Does not turn, whatever torque acts on it. A brake, a bearing or a spring that is held at one end needs it. |
| [Inertia](../lib/ElectricalBlocks/BLOCKS.md#inertia) | `library.inertia` | A stiff body on a shaft. Its speed cannot jump. |
| [Spring of a shaft](../lib/ElectricalBlocks/BLOCKS.md#spring-of-a-shaft) | `library.torsion_spring` | A shaft or coupling that twists under its torque, with a damper beside it if wanted. |
| [Friction or damper of a shaft](../lib/ElectricalBlocks/BLOCKS.md#friction-or-damper-of-a-shaft) | `library.rotary_friction` | Friction between two things, or between one and a housing or frame: a part that grows with the speed, and a dry part that does not. Dry friction holds at rest until the load exceeds it. With "friction" 0 it is a damper. |
| [Clutch or brake](../lib/ElectricalBlocks/BLOCKS.md#clutch-or-brake) | `library.clutch` | Carries a torque by dry friction, as strong as the input presses. It slips until both sides turn alike, then it holds them together until the load exceeds what it can carry. With b at a housing it is a brake. |
| [Gear](../lib/ElectricalBlocks/BLOCKS.md#gear) | `library.gear` | Two shafts with a fixed ratio of their speeds. Its housing stands still. Inertia, friction and springs are blocks beside it. |
| [Rack, wheel or screw](../lib/ElectricalBlocks/BLOCKS.md#rack-wheel-or-screw) | `library.rack_drive` | Turns the motion of a shaft into motion in a line, and back, without losses or play. |
| [Source of torque](../lib/ElectricalBlocks/BLOCKS.md#source-of-torque) | `library.torque_source` | The input is the torque on the shaft, whatever its speed. Below 0 it is a load on a shaft that turns forward. |
| [Shaft with a given speed](../lib/ElectricalBlocks/BLOCKS.md#shaft-with-a-given-speed) | `library.speed_source` | The input is the speed, whatever torque it takes. Join it to an inertia through a spring. |
| [Meter of a shaft](../lib/ElectricalBlocks/BLOCKS.md#meter-of-a-shaft) | `library.rotation_meter` | Measures speed and torque, and sums up the angle and the work that has passed from a to b. For speed and angle alone, leave b at an open end. |
| [Mass](../lib/ElectricalBlocks/BLOCKS.md#mass) | `library.mass` | A stiff body that moves in a line. Its speed cannot jump. Its weight, if it counts, is a source of force beside it. |
| [Spring](../lib/ElectricalBlocks/BLOCKS.md#spring) | `library.linear_spring` | A spring between two things that move in a line, with a damper beside it if wanted. |
| [Friction or damper](../lib/ElectricalBlocks/BLOCKS.md#friction-or-damper) | `library.linear_friction` | Friction between two things, or between one and a housing or frame: a part that grows with the speed, and a dry part that does not. Dry friction holds at rest until the load exceeds it. With "friction" 0 it is a damper. |
| [Stop](../lib/ElectricalBlocks/BLOCKS.md#stop) | `library.linear_stop` | Limits the way of a against b between two stiff stops, and tells the position. In between it does nothing. A stop pushes like a spring with a damper and never pulls. |
| [Source of force](../lib/ElectricalBlocks/BLOCKS.md#source-of-force) | `library.force_source` | The input is the force on what is joined to it, whatever its speed. |
| [Motion with a given speed](../lib/ElectricalBlocks/BLOCKS.md#motion-with-a-given-speed) | `library.velocity_source` | The input is the speed in a line, whatever force it takes. Join it to a mass through a spring. |
| [Meter of motion in a line](../lib/ElectricalBlocks/BLOCKS.md#meter-of-motion-in-a-line) | `library.motion_meter` | Measures speed and force, and sums up the position and the work that has passed from a to b. For speed and position alone, leave b at an open end. |
| [Frame](../lib/ElectricalBlocks/BLOCKS.md#frame) | `library.frame` | Does not move, whatever force acts on it: the floor, a wall or the frame of a machine. |

### Magnetism

| Block | Type | |
|---|---|---|
| [Winding on a core](../lib/ElectricalBlocks/BLOCKS.md#winding-on-a-core) | `library.winding` | Changes current into magnetomotive force and the rate of the flux into voltage. A current into p drives flux out of the north end. Several windings on one core make a transformer. |
| [Core or air gap](../lib/ElectricalBlocks/BLOCKS.md#core-or-air-gap) | `library.reluctance` | The flux is proportional to the magnetomotive force. For iron, for an air gap and for stray flux. Saturation, hysteresis and the wider field around a gap are left out. |
| [Permanent magnet](../lib/ElectricalBlocks/BLOCKS.md#permanent-magnet) | `library.permanent_magnet` | Drives flux out of its north pole. It is a source of magnetomotive force with its own reluctance in a row. It cannot lose its magnetism. |
| [Eddy currents](../lib/ElectricalBlocks/BLOCKS.md#eddy-currents) | `library.eddy_currents` | Slows down a changing flux and turns its power into heat, like a shorted turn around the core. In a row with the core. |
| [Source of magnetomotive force](../lib/ElectricalBlocks/BLOCKS.md#source-of-magnetomotive-force) | `library.mmf_source` | The input is the magnetomotive force that drives flux out of the north end: a winding whose current is known. |
| [Source of flux](../lib/ElectricalBlocks/BLOCKS.md#source-of-flux) | `library.flux_source` | The input is the rate of the flux out of the north end: a single turn whose voltage is known. With the input 0 the flux keeps its value. |
| [Magnetic meter](../lib/ElectricalBlocks/BLOCKS.md#magnetic-meter) | `library.magnetic_meter` | Measures the flux from a to b, its rate, and the magnetomotive force against the magnetic ground. The flux is summed up from its rate, so it needs the right value at the start. |
| [Magnetic ground](../lib/ElectricalBlocks/BLOCKS.md#magnetic-ground) | `library.magnetic_ground` | The point from which magnetomotive forces are counted. Every magnetic circuit needs one, anywhere. No flux goes through it. |
| [Rotor with magnets](../lib/ElectricalBlocks/BLOCKS.md#rotor-with-magnets) | `library.magnet_rotor` | A round rotor with magnets and the air gap around it. Join a winding to each pole of the stator, the other ends of the windings to each other, and the result is a motor. The rotor has no inertia of its own. At the start the flux is the one that the magnets drive through iron without reluctance. |

### Actuators

| Block | Type | |
|---|---|---|
| [Solenoid](../lib/ElectricalBlocks/BLOCKS.md#solenoid) | `library.solenoid` | A coil that pulls its plunger home, whatever the direction of the current. The rod needs a mass, mostly a spring that pushes it out again, and a stop at the gap 0. Saturation is left out, so the force is too large near home at high currents. |
| [Actuator that turns](../lib/ElectricalBlocks/BLOCKS.md#actuator-that-turns) | `library.rotary_actuator` | A motor with its electronics, seen from outside. It gives what the input asks for, within its largest torque or force and its largest power, and takes the power for that from the supply. While it brakes, it gives power back. If the voltage is too low, it turns itself off. |
| [Actuator in a line](../lib/ElectricalBlocks/BLOCKS.md#actuator-in-a-line) | `library.linear_actuator` | An actuator that pushes and pulls, with its electronics, seen from outside. It gives what the input asks for, within its largest torque or force and its largest power, and takes the power for that from the supply. While it brakes, it gives power back. If the voltage is too low, it turns itself off. |
| [Piezo stack](../lib/ElectricalBlocks/BLOCKS.md#piezo-stack) | `library.piezo_stack` | Gets longer with the voltage and pushes a and b apart. Pressed together, it gives charge. Its mass is left out; put one at the rod. Hysteresis and creep are left out, too. |
| [Piezo bender](../lib/ElectricalBlocks/BLOCKS.md#piezo-bender) | `library.piezo_bender` | Held at one end, it bends with the voltage and moves its tip far, but with little force. The tip moves against the holder: b against a. Its mass, hysteresis and creep are left out. From the material, the capacitance is that of the plates, without the small part that bending adds or takes. |
| [Piezo actuator that turns](../lib/ElectricalBlocks/BLOCKS.md#piezo-actuator-that-turns) | `library.piezo_rotor` | Turns b against a by a small angle in proportion to the voltage, such as a tilting table. A motor that walks round in many small steps is something else. |
| [Linear motor with magnets](../lib/ElectricalBlocks/BLOCKS.md#linear-motor-with-magnets) | `library.linear_motor` | A synchronous motor with magnets that moves in a line. Its magnets lie on the surface, so its inductance does not depend on the position. Saturation, cogging and the ends of the motor are left out. |

### Sensors

| Block | Type | |
|---|---|---|
| [Thermocouple](../lib/ElectricalBlocks/BLOCKS.md#thermocouple) | `library.thermocouple` | Gives a small voltage between its hot and its cold end. It takes no heat. How slowly it follows depends on its surroundings: join a heat capacity and a resistance to heat. |
| [Peltier element](../lib/ElectricalBlocks/BLOCKS.md#peltier-element) | `library.peltier_element` | A current from p to n takes heat from the face "cold" and gives it to the face "hot", together with its loss. Backwards it pumps the other way. With two temperatures and a load it is a generator. Its values do not change with the temperature. |
| [Accelerometer](../lib/ElectricalBlocks/BLOCKS.md#accelerometer) | `library.accelerometer` | Gives a voltage in proportion to the acceleration of what it sits on. Gravity is not part of it. The supply of its electronics is left out. |
| [Gyro](../lib/ElectricalBlocks/BLOCKS.md#gyro) | `library.rate_gyro` | Gives a voltage in proportion to the speed with which it turns. It takes no torque. The supply of its electronics is left out. |
| [Proximity sensor](../lib/ElectricalBlocks/BLOCKS.md#proximity-sensor) | `library.proximity_sensor` | Switches between p and n when the target a comes near the sensor b, without touching it. It answers at once. The distance is counted from the speeds, beginning with the one at the start. |
| [Strain gauges in a bridge](../lib/ElectricalBlocks/BLOCKS.md#strain-gauges-in-a-bridge) | `library.strain_bridge` | Gives a small voltage between out_p and out_n in proportion to its supply and to the strain, which is the input. The bridge itself keeps its four equal resistors, and what the gauges change is a voltage in its output. That is right up to the square of the change. |
| [Pressure transducer](../lib/ElectricalBlocks/BLOCKS.md#pressure-transducer) | `library.pressure_transducer` | A membrane with four strain gauges in a full bridge. It gives a small voltage between out_p and out_n in proportion to its supply and to the pressure, which is the input. The bridge itself keeps its four equal resistors, and what the gauges change is a voltage in its output. That is right up to the square of the change. |

### Amplifiers

| Block | Type | |
|---|---|---|
| [Operational amplifier](../lib/ElectricalBlocks/BLOCKS.md#operational-amplifier) | `library.operational_amplifier` | Amplifies the voltage between its inputs. Gain and bandwidth are finite, and the output stays between the rails, which it can reach. Offset, slew rate and a limit of the output current are left out. If the supply is an ideal source, mark it as steady. |
| [Transconductance amplifier](../lib/ElectricalBlocks/BLOCKS.md#transconductance-amplifier) | `library.transconductance_amplifier` | Turns the voltage between its inputs into a current out of its output. The voltage of the output stays between the rails. The current itself has no limit. If the supply is an ideal source, mark it as steady. |
| [Push-pull output](../lib/ElectricalBlocks/BLOCKS.md#push-pull-output) | `library.push_pull_output` | Two transistors that take turns: one draws the output current from the rail p, the other leads it to the rail n. The output follows the input, less the base voltage. For small inputs neither conducts, which is the crossover distortion of such a stage. |
| [Multiplier](../lib/ElectricalBlocks/BLOCKS.md#multiplier) | `library.analog_multiplier` | Its output is the voltage from x_p to x_n times that from y_p to y_n, divided by a fixed voltage. Both may have either sign, and the output stays between the rails. Offset and errors of the scale are left out. If the supply is an ideal source, mark it as steady. |

### Logic circuits

| Block | Type | |
|---|---|---|
| [Comparator](../lib/ElectricalBlocks/BLOCKS.md#comparator) | `library.comparator` | Its output is high while the voltage from in_p to in_n is above the threshold. In between the two thresholds of a hysteresis it keeps its state. |
| [Logic gate](../lib/ElectricalBlocks/BLOCKS.md#logic-gate) | `library.logic_gate` | A gate with voltages at its terminals. Its inputs are compared with parts of the supply between p and n, and its output is joined to one of the rails through a resistance. With two different levels an inverter or a buffer is a Schmitt trigger. |
| [Latch or flip-flop](../lib/ElectricalBlocks/BLOCKS.md#latch-or-flip-flop) | `library.logic_memory` | Keeps one bit. Its terminals are q and its opposite q_not, and two inputs: s and r, d and enable, or d and clock. It begins at 0. If both inputs of an SR latch are high, both outputs are low, and it is reset if both fall at once. |
| [Timer](../lib/ElectricalBlocks/BLOCKS.md#timer) | `library.threshold_timer` | The output goes high when the trigger falls below one third of the supply, and low when the threshold rises above two thirds. While it is low, the terminal discharge is joined to n. The terminal control has the upper threshold, and the lower one is half of it. Join reset to p if it is not used, and mark an unused control or discharge as an open end. |

### Light

| Block | Type | |
|---|---|---|
| [Light-emitting diode](../lib/ElectricalBlocks/BLOCKS.md#light-emitting-diode) | `library.light_emitting_diode` | A diode with a forward voltage and a resistance, whose light is in proportion to its current. It needs a resistor in series. That the light rises more slowly at large currents and when warm is left out. |
| [Photodiode](../lib/ElectricalBlocks/BLOCKS.md#photodiode) | `library.photodiode` | Light sets a current free that flows from cathode to anode. Without a voltage it works as a small solar cell, with a voltage backwards as a sensor whose current is in proportion to the light. |
| [Optocoupler](../lib/ElectricalBlocks/BLOCKS.md#optocoupler) | `library.optocoupler` | Carries a signal between two circuits that are not joined. The current of the transistor follows that of the diode, until the circuit around it allows no more. The transistor blocks a voltage backwards. The capacitance between both sides is left out. |
