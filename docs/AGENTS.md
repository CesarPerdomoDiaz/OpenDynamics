<!-- Written by `opendynamics guide --all`. Change src/guide.jl instead. -->
# OpenDynamics for agents

You build and judge dynamic models as block diagrams. Work in this order.

1. find_blocks: search ("sampled pid", "battery"), then describe the type you want.
2. edit_model: build the whole model in one call. Give every block a short permanent id.
3. State what the model must do as checks, before looking at results. Take the numbers from the task.
4. verify. "passed" means that the margin exceeds the numerical uncertainty in every scenario.
5. If a check fails: explain_check, or simulate the counterexample and read_signal around its time.
6. check_strength once the checks pass. It makes typical mistakes in your model and lists those your checks miss. Add checks for the ones that matter to the task.
7. "How far can this go?" is find_limits, "which values?" is tune, "which values does this measurement show?" is fit. The guide topic "search" explains them.
8. Report what was verified, in which scenarios, and what was not.

A complete first model, built with one call of edit_model:

{"model": "loop", "create": true, "edits": [
  {"op": "add_block", "id": "ref", "type": "control.step", "params": {"final": 1}},
  {"op": "add_block", "id": "err", "type": "control.sum", "params": {"signs": "+-"}},
  {"op": "add_block", "id": "gain", "type": "control.gain", "params": {"K": 9}},
  {"op": "add_block", "id": "plant", "type": "control.first_order", "params": {"K": 1, "tau": 1}},
  {"op": "connect", "from": "ref.y", "to": "err.u1"},
  {"op": "connect", "from": "plant.y", "to": "err.u2"},
  {"op": "connect", "from": "err.y", "to": "gain.u"},
  {"op": "connect", "from": "gain.y", "to": "plant.u"},
  {"op": "settings", "set": {"tStop": 5}},
  {"op": "checks", "set": {"checks": [
    {"id": "end", "kind": "final", "signal": "plant.y", "target": 0.9, "tolerance": 0.01},
    {"id": "settle", "kind": "settling", "signal": "plant.y", "target": 0.9, "tolerance": 0.018, "limit": 0.5}]}}]}

Then verify {"model": "loop"}.

In a terminal the same call is `opendynamics call edit_model file.json`, or `-` instead of the file name to read it from standard input. The topic "shell" lists shorter commands. Other topics: "data" for measured data and profiles, "energy" for storage and dispatch over hours or days, "machines" for motors, three-phase networks and vehicles, "checks" for every kind of check.

Rules that save time
- Signals and parameters are written block.port and block.parameter. Inside a subsystem: sub/block.port.
- An input takes one wire. Use a Sum block to add signals.
- A loop without any dynamics in it is refused. Put the real delay or lag of the system there; none is inserted for you.
- Never make a check pass by loosening it. If the demand itself is wrong or impossible, say so and show the numbers.
- "inconclusive" is not "passed". "invalid" means nothing was shown.
- Results belong to one revision of the model. Verify again after every change.

# Edits

Each edit is an object with "op". A list is applied in order, all or none.

- **add_block** id, type (optional: name, params, at). Add a block. `id` is permanent and is used in wires and signal names (letters, digits, _ and -; `sub/gain` adds inside the subsystem `sub`). `at` is [x, y]; leave it out to have the block placed.
- **remove_block** id. Remove a block and its wires.
- **set** param, value. Set a parameter, written `block.parameter`. A number is in the unit the block declares; {"value": 20, "unit": "ms"} converts. null restores the default.
- **connect** from, to (optional: replace). Connect the output `block.port` to the input `block.port`, or two power or electrical terminals. An input takes one wire; `replace`: true replaces the wire that is there.
- **disconnect** (optional: from, to). Remove every wire that matches `from`, `to` or both, each written `block.port`.
- **rename** id, name. Change the name shown on the diagram. The id stays.
- **move** id, at. Move a block on the diagram to [x, y].
- **settings** set. Change run settings: tStart, tStop, solver, reltol, abstol, dt, dtmax, outputInterval, seed, mode, dispatchInterval.
- **describe** (optional: name, description). Change the model's name or description.
- **checks** set. Replace the experiment stored in the model (its checks and scenarios). null removes it. Reviewers are always shown this change.
- **arrange**. Lay out the whole diagram automatically.

# Checks and experiments

An experiment is an object with "checks" and, if wanted, scenarios. Store it in the model with the edit
{"op": "checks", "set": {...}}, keep it in a file NAME.od-exp.json, or pass it to verify.

Each check has "id", "kind" and the fields of its kind. Optional in all: "from" and "to" (a time window in s),
"unit" (converted to the signal's unit, so 3000 rpm and 314.2 rad/s are the same demand), "title".
"signal" is block.port or a formula of signals such as "abs(ref.y - motor.w)" or "bat.v*bat.i". Inside a subsystem write
subsystem/block.port, and for what a subsystem puts out subsystem.output: "drive2/to_v.y - line.y", "abs(span1.T - 150)".
With spaces around it a slash always divides: "span1.T / span2.T".

- **maximum**: The signal never exceeds `limit`. Fields: signal, limit.
- **minimum**: The signal never falls below `limit`. Fields: signal, limit.
- **magnitude**: The absolute value of the signal never exceeds `limit`. Fields: signal, limit.
- **between**: The signal stays between `lower` and `upper`. Fields: signal, lower, upper.
- **variation**: Within the window the signal varies by at most `limit`: its largest value minus its smallest. For a signal that must be steady, start the window after it has settled. Fields: signal, limit.
- **reach**: The signal reaches `limit` or more at least once. Fields: signal, limit.
- **final**: At the end of the window the signal is `target` ± `tolerance`. Fields: signal, target, tolerance.
- **settling**: Within `limit` seconds of `from` the signal enters `target` ± `tolerance` and stays there to the end of the window. Fields: signal, target, tolerance, limit.
- **overshoot**: The signal passes `target` by at most `limit` percent of the change from its value at `from` to `target`. Fields: signal, target, limit.
- **rise**: The signal goes from 10 % to 90 % of the way to `target` within `limit` seconds. Fields: signal, target, limit.
- **rms**: The root mean square over the window is at most `limit`, or between `lower` and `upper`. Fields: signal; optional limit, lower, upper.
- **mean**: The time average over the window is at most `limit`, or between `lower` and `upper`. Fields: signal; optional limit, lower, upper.
- **integral**: The time integral over the window is at most `limit`, or between `lower` and `upper`. Fields: signal; optional limit, lower, upper.
- **reference**: The signal never differs from the recorded trace `data` ({"t": [...], "v": [...]}) by more than `limit`. Fields: signal, data, limit.
- **energy**: An entry of the energy balance over the whole run: `unserved`, `curtailed`, `loss`, `input`, `served`, `export`, `storedChange`, or `block.stored` for one store. Units of energy, for example kWh. Fields: quantity; optional limit, lower, upper.
- **energy_balance**: The part of the energy that the balance cannot account for, relative to all energy handled, is at most `limit` (1e-6 unless stated).
- **events**: At most `limit` events happen whose block or text contains `match`. Fields: limit; optional match.
- **stable**: Small disturbances die out at the operating point `at` ("steady", "initial" or a time; the end of the run unless stated). Continuous models: every pole lies left of −`limit`. Sampled models: every multiplier over one full clock cycle is below 1 − `limit`. Undecided while a limiter or controller is at its limit there.
- **phase_margin**: The loop opened at this signal has a phase margin of at least `limit` degrees. Continuous models only. Fields: signal, limit; optional at.
- **gain_margin**: The loop opened at this signal has a gain margin of at least `limit` dB. Continuous models only. Fields: signal, limit; optional at.

Other parts of an experiment
- "run": run settings used for every scenario, for example {"tStop": 20}.
- "scenarios": [{"id": "heavy", "set": {"motor.J": 0.02}}, ...]. All checks must hold in all of them. Without it there is one, "nominal".
- A parameter belongs either in scenarios or in "vary", not in both.
- "vary": {"motor.R": {"relative": 0.2}, "load.final": {"min": 0, "max": 0.1}} adds the corners of these ranges around each scenario, and "samples": 50 adds random points. "seed" makes them repeatable.
- "tunable": {"pi.Kp": [0.01, 10]}: the only parameters tune may change. verify refuses values outside.
- "objective": {"minimize": "settle"}: which check tune makes best while all pass.
- "protected": blocks that must stay as they were. Written by the instructor's tools, not by hand.

Times are times of the simulation, not since a step. "Within 3 s after the reference changes at 0.5 s" means "from": 0.5 with "limit": 3 in a settling check, or a window from 3.5 s in a between check. The simplest way to demand a settled value is settling with "from" at the moment of the change.

Choosing checks that mean something
- Give a lower and an upper bound where both matter. A limit far from the real value shows nothing.
- Check the disturbance response, not only the first step: a window from just before the load step to the end.
- Check the effort (current, voltage, power), not only the output.
- For models with energy flows add energy_balance, and compare designs at equal final stored energy.

# Searching for values

All of these use the checks and scenarios of an experiment, except fit. None of them changes the model: apply the values with edit_model and verify again.

- **explain_check**: which parameters move a checked value, and which way helps.
- **sweep**: every check over a list of values, or over a grid of several parameters. Use it for a series of parts: {"over": {"bus6.C": [220e-6, 330e-6, 470e-6]}}.
- **find_limits**: the permitted range of one parameter, to about five digits, in one call: {"model": "network", "over": {"charger.final": [0, 30000]}}. Do not bisect by hand with verify. "parts" holds the permitted ranges, "above" and "below" what fails just beyond them. Values that cannot be decided count as not permitted.
- **tune**: values of several parameters that pass every check, with ranges in "tunable" and optionally an "objective".
- **fit**: values with which the model reproduces measured data.

Fitting a model to data

{"model": "motor", "data": "run7.csv", "parameters": {"motor.J": [0.001, 0.1], "motor.b": [0.0001, 0.1]}, "signals": {"speed": "motor.w", "current": "motor.i"}, "noise": {"speed": 0.2, "current": 0.05}}

- The file has one line of names and then numbers. The first column is the time in seconds of the simulation. "speed [rpm]" states a unit, which is converted. Empty fields are missing readings.
- The model must do what the real system did: the same inputs at the same times, and the same initial values. Give what differs from the model in "set". Play a recorded input back with a control.profile block.
- "parameters" may also be a list of names, each searched from a fifth to five times its present value.
- "each": true fits one parameter at a time, all others as in the model, and ranks them in "ranking". Use it to find which single component has changed.
- "fitted": the data determine the values, and what remains looks like noise. "undetermined": other values would fit as well, so do not use them. "unexplained": the model differs from reality in some other way, so the values are the best of a wrong model.
- "uncertainty" is half of a 95 % interval. It holds if the model is right and the noise is random from reading to reading. State "noise" where you know it: without it, only a pattern in what remains can betray a wrong model.
- A good fit is no proof. Compare the fitted model with a recording it has not seen: a "reference" check does that.

# Data and profiles

Blocks that play back data (control.profile, and the power, price and weather inputs of microgrid blocks) take an object:

- Typed in: {"t": [0, 3600, 7200], "v": [500, 1300, 900]}, times in seconds. Values are held until the next time. Add "interp": "linear" for straight lines, "period": 86400 to repeat, "unit": "kW" to convert.
- From a CSV file next to the model: {"path": "meters.csv", "column": "load_kWh"}. The first column is the time: seconds, a time of day such as 07:45, or a date and time with its UTC offset.

Options for a file, as lines "# key: value" at its top or in the object. What the file declares itself wins:
- "unit": the unit of the column, W unless stated.
- "kind": "cumulative" for meter readings. Differences between readings become the power of each interval, so the energy is exact. "power" (the default) is for average power per interval.
- "sign": "negative" to reverse, "missing": "hold" or "zero" to fill gaps (an error unless stated), "timezone": "UTC" for dates without an offset.

A meter reading that falls, a repeated time or a missing value is reported, never repaired silently.

Example, a load metered in kWh:
{"op": "add_block", "id": "load", "type": "microgrid.load", "params": {"profile": {"path": "meters.csv", "column": "load_meter_kWh", "unit": "kWh", "kind": "cumulative"}}}

# Energy over hours and days

For storage, tariffs and self-consumption use the energy level: set the run setting "mode" to "dispatch" and "dispatchInterval" to the length of an interval in seconds. Each interval balances energy exactly and there are no voltages or controllers to tune. For bus voltages and currents over seconds use the default mode "dynamic".

A house with PV, battery and grid, complete:

{"model": "house", "create": true, "edits": [
  {"op": "add_block", "id": "bus", "type": "microgrid.bus"},
  {"op": "add_block", "id": "load", "type": "microgrid.load", "params": {"sheddable": 0, "profile": {"t": [0, 25200, 64800], "v": [400, 900, 2200]}}},
  {"op": "add_block", "id": "pv", "type": "microgrid.pv", "params": {"profile": {"t": [0, 28800, 61200], "v": [0, 2500, 0]}}},
  {"op": "add_block", "id": "bat", "type": "microgrid.store", "params": {"energy": 5, "soc0": 0.5, "socmin": 0.2, "socmax": 0.9, "etac": 0.95, "etad": 0.95, "Pmax": 2000}},
  {"op": "add_block", "id": "grid", "type": "microgrid.grid", "params": {"importmax": 10000, "exportmax": 10000}},
  {"op": "add_block", "id": "ems", "type": "microgrid.ems", "params": {"policy": "rule"}},
  {"op": "connect", "from": "load.bus", "to": "bus.bus"}, {"op": "connect", "from": "pv.bus", "to": "bus.bus"}, {"op": "connect", "from": "bat.bus", "to": "bus.bus"},
  {"op": "connect", "from": "grid.bus", "to": "bus.bus"}, {"op": "connect", "from": "ems.bus", "to": "bus.bus"},
  {"op": "settings", "set": {"mode": "dispatch", "dispatchInterval": 900, "tStop": 86400}}]}

- "rule" charges from any surplus and discharges for any deficit as far as the battery can, and uses the grid for the rest. "predictive" plans ahead with a forecast and prices.
- simulate returns the energy of the whole run under "energy", in joules: "input" is generation plus import, "export", "served", "loss", "storedChange", "unserved", "curtailed". "flows" there lists each device, for example the import of the grid.
- Generators and loads give power in W at the bus. Storage keeps to its capacity, its lowest and highest state of charge, its efficiencies and its power rating. Only the response time and the taper near a limit are left out.
- Compare designs at equal stored energy at the end, or state the difference.

# Machines, three-phase networks and vehicles

Terminals of the kind shaft or ac have no direction: connect any two of the same kind, and as many as you like.

- Shafts: parts joined by a wire turn together and their inertias add up. shaft.gear joins two shafts of different speed. Something on the shaft needs an inertia. Give an initial speed at one part only.
- Three-phase: every network needs an ac.grid or a drive.inverter. At the end of an ac.line or ac.transformer the voltage must be held by an ac.capacitor or a resistive ac.load.
- Signs: a machine counts power and current into itself. Positive torque accelerates. A generator therefore shows a negative p and turns faster than its field (induction) or runs ahead of it (synchronous).
- A machine on an inverter: connect inv.i to foc.i, motor.w to foc.w, bus.v to foc.vbus, foc.v to inv.v and foc.wf to inv.wf, and the torque wanted to foc.torque. Give foc the data of the machine.
- Minutes of driving: use drive.motor instead of inverter, machine and controller, ev.battery on a microgrid.bus of about 5 mF, and the solver rodas5p.

A motor started on the grid, complete:

{"model": "start", "create": true, "edits": [
  {"op": "add_block", "id": "grid", "type": "ac.grid"},
  {"op": "add_block", "id": "motor", "type": "machine.induction", "params": {"start": "switched on"}},
  {"op": "add_block", "id": "fan", "type": "shaft.load", "params": {"T": 30}},
  {"op": "connect", "from": "grid.ac", "to": "motor.ac"},
  {"op": "connect", "from": "motor.shaft", "to": "fan.shaft"},
  {"op": "settings", "set": {"tStop": 1, "outputInterval": 0.001}}
]}

# In a terminal

A model is named with or without its ending: `loop` means loop.od.json in the current folder.

- opendynamics call: list the operations with their arguments. `opendynamics call verify '{"model": "loop"}'` runs one.
- opendynamics blocks WORDS: search. opendynamics describe TYPE: ports, parameters with units and defaults, equations.
- opendynamics edit MODEL edits.json --create: apply a list of edits. `-` reads them from standard input, --dry-run only shows the outcome.
- opendynamics show MODEL, check MODEL, equations MODEL
- opendynamics run MODEL --set gain.K=4 --stop 20 --csv out.csv --signals plant.y
- opendynamics verify MODEL, strength MODEL, explain MODEL CHECK, sweep MODEL --over gain.K=1,2,4, tune MODEL --range gain.K=0.1,10
- opendynamics limits MODEL --over gain.K=0.1,50: the values for which every check passes
- opendynamics fit MODEL data.csv --range motor.J=0.001,0.1 --match speed=motor.w --noise speed=0.2, or --free motor.J,motor.b --each to rank single changes

Add --json for one JSON document on standard output. Exit status: 0 done or passed, 1 the request or the model failed, 2 wrong usage, 3 a check failed, 4 undecided or invalid.
Each start takes a few seconds. For many calls connect to the MCP server (opendynamics mcp), which answers in milliseconds.

# Working with a person in the editor

Someone using OpenDynamics Studio can invite you with Agent › Invite an agent. Then "studio" is a model name: read_model, simulate, verify, sweep, find_limits, tune and fit work on the diagram as it is on their screen.

You cannot change it directly. propose_change offers edits with a reason. The person sees the change on the diagram with the checks before and after, and accepts all of it, part of it or none. Ask proposal_status for the decision and their note.

- Read the model first and pass its revision as base_revision. If they changed something else meanwhile, both changes are combined. If you both changed the same thing, the proposal is refused and you are told what clashed.
- Propose one thing at a time, with the measured improvement in the intent.
- Changes to the checks themselves are always pointed out to the person.

# Units

A plain number is in the unit the block declares. {"value": 20, "unit": "ms"} is converted. Wires between different units of the same quantity need a control.convert block; different quantities are refused.

- plain numbers: %, 1, pu
- acceleration: m/s²
- angle: deg, rad
- angular velocity: deg/s, rad/s, rpm
- apparent power: MVA, VA, kVA
- area: m²
- back-EMF constant: V·s/rad
- capacitance: F, mF, nF, µF
- charge: Ah, C
- current: A, kA, mA
- density: kg/m³
- droop: W/V, kW/V
- energy: J, MJ, MWh, Wh, kJ, kWh
- energy price: 1/kWh
- flux linkage: Wb
- force: N
- frequency: Hz, kHz
- inductance: H, mH, µH
- inertia: kg·m²
- irradiance: W/m², kW/m²
- length: km, m
- linear friction: N·s/m
- mass: kg
- power: MW, W, kW, mW
- rate: 1/s
- reactive power: Mvar, kvar, var
- resistance: MΩ, kΩ, mΩ, Ω
- temperature: °C
- temperature coefficient: 1/K
- time: d, h, min, ms, s, us
- torque: N·m
- torque constant: N·m/A
- torsional stiffness: N·m/rad
- velocity: km/h, m/s
- viscous friction: N·m·s/rad
- voltage: V, kV, mV

# What this does not do

- Converters are averaged; there is no switching ripple. Three-phase networks are balanced and described in rotating coordinates, so there are no single-phase faults or harmonics; machines have no saturation or iron loss. No code generation, no import of Simulink files.
- Checks show that the stated equations meet the stated demands. They do not show that the equations describe a real machine.
- phase_margin and gain_margin need a continuous model. stable also works for sampled models.
- The energy-dispatch level has no dynamics: do not judge voltages or currents with it.
- Files outside the workspace cannot be read. Nothing here uses the network.
- An equilibrium that exists need not be stable. Ask for stability with a "stable" check instead of deriving it by hand; a sweep over the parameter shows where it is lost.

# Blocks

**Continuous**
- control.delay: Transport Delay. Delays a smooth signal
- control.derivative: Derivative. The slope of its input, smoothed by a first-order filter
- control.first_order: First-Order Plant. A plant with one time constant.
- control.integrator: Integrator. Accumulates its input over time
- control.state_space: State Space. A linear system in state-space form with any number of inputs and outputs
- control.transfer_function: Transfer Function. A rational transfer function in s, coefficients from the highest power down

**Controllers**
- control.discrete_pid: Discrete PID. Sampled PID with the same terms as the continuous one
- control.observer: Luenberger Observer. Estimates the state of a linear plant from its input and measured output.
- control.pid: PID Controller. Continuous PID in parallel form with a filtered derivative, output limits and anti-windup
- control.state_feedback: State Feedback. u = Kr·r − K x

**Discrete**
- control.discrete_delay: Discrete Delay. Outputs the input from n samples ago
- control.discrete_integrator: Discrete Integrator. Accumulates samples with the chosen rule.
- control.discrete_rate_limiter: Discrete Rate Limiter. Changes by at most rate times sample time in each sample.
- control.discrete_state_space: Discrete State Space. A sampled linear system.
- control.discrete_tf: Discrete Transfer Function. A rational transfer function in z, coefficients from the highest power down.
- control.rate_transition: Rate Transition. Carries data from one sample rate to another
- control.unit_delay: Unit Delay. Outputs the input from the previous sample.
- control.zoh: Sample and Hold. Samples its input at every tick and holds it until the next.

**Displays**
- control.scope: Scope. Plots its inputs in the scope panel
- control.terminator: Terminator. Marks an output as deliberately unused.

**Drives**
- drive.foc: Field-Oriented Controller. Makes a permanent-magnet or reluctance machine follow a torque with the least current
- drive.induction_foc: Induction Motor Controller. Indirect field-oriented control: makes an induction machine follow a torque through an inverter
- drive.inverter: Inverter. A three-phase inverter between a DC bus and one machine or load, averaged over the switching period
- drive.motor: Electric Drive (system level). Motor, inverter and torque control as one block, for studies over minutes and hours

**Electrical**
- electrical.ammeter: Current Sensor. Measures the current through it without a voltage drop
- electrical.capacitor: Capacitor. Linear capacitor
- electrical.current_source: Current Source. Drives the current given by its signal input out of the + pin
- electrical.ground: Ground. The reference potential
- electrical.inductor: Inductor. Linear inductor
- electrical.resistor: Resistor. Linear resistor
- electrical.voltage_source: Voltage Source. Holds the voltage given by its signal input
- electrical.voltmeter: Voltage Sensor. Measures a voltage without drawing current

**Logic**
- control.compare: Compare. 1 while the comparison of input a with input b holds, else 0
- control.logic: Logic. Combines conditions
- control.minmax: Minimum or Maximum. The smallest or largest of its inputs.
- control.switch: Switch. Passes input a while the condition is at or above the threshold, else input b

**Machines**
- machine.dc: DC Machine. A commutator machine on a shaft with magnets or a field winding
- machine.induction: Induction Machine. A squirrel-cage asynchronous machine, the most common industrial motor and the generator of simple wind turbines
- machine.pmsm: Permanent-Magnet Machine. A synchronous machine with magnets in the rotor, as in most electric cars
- machine.reluctance: Synchronous Reluctance Machine. A synchronous machine without magnets or rotor windings
- machine.synchronous: Synchronous Machine. A machine with a field winding and dampers, as in power stations and ship generators
- machine.wound_rotor: Wound-Rotor Machine. An asynchronous machine with slip rings

**Math**
- control.convert: Unit Conversion. Converts between units of the same quantity.
- control.demux: Demux. Splits a vector into parts of the given sizes.
- control.expression: Expression. Evaluates a formula in the inputs u1, u2, … and time t
- control.gain: Gain. Multiplies its input by K
- control.math: Math Function. An elementary function applied to each element.
- control.matrix_gain: Matrix Gain. Multiplies a vector by a matrix.
- control.mux: Mux. Stacks its inputs into one vector.
- control.product: Product. Multiplies (*) or divides (/) its inputs in order.
- control.selector: Selector. Picks elements of a vector by position, starting at 1.
- control.sum: Sum. Adds or subtracts its inputs

**Microgrid**
- microgrid.bus: DC Bus. A named DC bus with finite capacitance
- microgrid.ems: Energy Management. Reads every device on its bus at each sample and shares out power

**Nonlinear**
- control.deadzone: Dead Zone. Zero inside the band, offset outside it.
- control.lookup: Lookup Table. Straight lines between the given points
- control.lookup2: Lookup Table 2-D. A table in two inputs, bilinear between points and held at its edges.
- control.quantizer: Quantizer. Rounds to the nearest multiple of a step, as an encoder or converter does.
- control.rate_limiter: Rate Limiter. Follows its input no faster than the given rates
- control.relay: Relay. Switches on above one threshold and off below a lower one
- control.saturation: Saturation. Limits its input to a range

**Plants**
- control.cart_pole: Cart and Pole. A pole with a point mass at its tip, hinged on a cart that a force pushes
- control.dc_motor: DC Motor. Permanent-magnet DC machine
- control.pendulum: Inverted Pendulum. A torque-driven pendulum
- control.pmsm: PM Synchronous Machine. A permanent-magnet synchronous machine in rotor coordinates with sinusoidal flux

**Power devices**
- microgrid.drive: Reversible Drive. A permanent-magnet machine and averaged four-quadrant converter on the bus
- microgrid.generator: Signed Generator. A generator whose profile may turn negative, for example a wind system that motors during part of its cycle
- microgrid.genset: Dispatchable Generator. A generator set or fuel cell that delivers the commanded power up to its rating
- microgrid.grid: Grid Connection. Imports or exports the commanded power within its limits, with a first-order response
- microgrid.load: Load. Consumes a power profile, a signal, or the power of a resistance
- microgrid.pv: PV Generator. Injects an available-power profile
- microgrid.pv_array: PV Array. A photovoltaic array at its maximum power point, computed from sunlight and air temperature with a single-diode model fitted to the module's data sheet

**Rotation**
- shaft.flexible: Flexible Shaft. A spring and damper between two shafts, for torsional vibration
- shaft.gear: Gear. A rigid gear without play
- shaft.inertia: Inertia. A rotating mass such as a flywheel or a rotor
- shaft.load: Mechanical Load. A torque that opposes rotation: constant like a hoist, proportional to speed, or growing with its square like a fan or pump.
- shaft.sensor: Speed Sensor. Reads the speed of a shaft without loading it.
- shaft.torque: Torque Source. Puts a torque given by a signal on the shaft
- shaft.wind_turbine: Wind Turbine. A rotor in the wind

**Sources**
- control.clock: Time. The simulation time.
- control.constant: Constant. A constant value or vector.
- control.noise: Random Noise. Gaussian samples, held between ticks
- control.profile: Data Profile. Plays back recorded or synthetic data
- control.pulse: Pulse Train. Periodic rectangular pulses.
- control.ramp: Ramp. Constant until the start time, then rises with the given slope.
- control.sine: Sine. y = bias + amplitude·sin(ω t + φ).
- control.step: Step. Switches from the initial to the final value at the step time

**Storage**
- microgrid.battery: Battery. A battery with open-circuit voltage and series resistance behind an averaged bidirectional converter
- microgrid.battery_cell: Battery Cell. Open-circuit voltage and series resistance, driven by a current
- microgrid.converter: Bidirectional Converter. An averaged converter between the bus and a storage cell
- microgrid.store: Energy Store. A store described only by its energy, power rating and one efficiency per direction
- microgrid.supercapacitor: Supercapacitor. A supercapacitor with series resistance and optional leakage behind an averaged bidirectional converter
- microgrid.supercapacitor_cell: Supercapacitor Cell. Capacitance, series resistance and optional leakage, driven by a current

**Structure**
- core.inport: Input Port. A terminal on the left of the enclosing subsystem.
- core.note: Note. Text on the diagram.
- core.outport: Output Port. A terminal on the right of the enclosing subsystem.
- core.subsystem: Subsystem. Groups blocks

**Three-Phase**
- ac.capacitor: Capacitor Bank. Capacitors that supply reactive power, for example to an induction machine
- ac.converter: Grid Converter. Joins a DC bus to a three-phase grid
- ac.grid: Three-Phase Grid. A stiff public grid: balanced voltages of fixed size and frequency
- ac.line: Three-Phase Line. Resistance and inductance in series, per phase: a cable, a filter or the impedance of a weak grid
- ac.load: Three-Phase Load. A balanced load given by the power it takes at rated voltage: a resistance, a resistance with an inductance, or a load that takes the same power whatever the voltage.
- ac.transformer: Transformer. A three-phase transformer with its short-circuit impedance

**Vehicle**
- ev.battery: Traction Battery. A battery pack connected directly to the DC bus, as in an electric car: the bus follows the battery voltage
- ev.cycle: Drive Cycle. A speed to follow: the European urban cycle (195 s), the extra-urban one (400 s), or four urban and one extra-urban (1180 s)
- ev.driver: Driver. Follows a speed with the motor and the brakes
- ev.vehicle: Vehicle Body. A road vehicle moving straight ahead on its driven axle: air drag, rolling resistance, slope and friction brakes
