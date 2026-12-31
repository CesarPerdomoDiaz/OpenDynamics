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

In a terminal the same call is `opendynamics call edit_model file.json`, or `-` instead of the file name to read it from standard input. The topic "shell" lists shorter commands. Other topics: "data" for measured data and profiles, "energy" for storage and dispatch over hours or days, "machines" for motors, three-phase networks and vehicles, "library" for pulses, transforms, measurements, phase-locked loops, machine control, exciters and governors, "checks" for every kind of check.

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
- Minutes of driving: use drive.motor instead of inverter, machine and controller and ev.battery on a microgrid.bus of about 5 mF.

A motor started on the grid, complete:

{"model": "start", "create": true, "edits": [
  {"op": "add_block", "id": "grid", "type": "ac.grid"},
  {"op": "add_block", "id": "motor", "type": "machine.induction", "params": {"start": "switched on"}},
  {"op": "add_block", "id": "fan", "type": "shaft.load", "params": {"T": 30}},
  {"op": "connect", "from": "grid.ac", "to": "motor.ac"},
  {"op": "connect", "from": "motor.shaft", "to": "fan.shaft"},
  {"op": "settings", "set": {"tStop": 1, "outputInterval": 0.001}}
]}

# The electrical library

Blocks whose type begins with library. come from the package ElectricalBlocks: pulse generators for bridges and thyristors, transforms between phases and turning axes, measurements over a period, phase-locked loops, controllers for machines, machines with plain signals, exciters, stabilisers and governors. find_blocks shows them with all others.

- Most have signal ports. A port may carry several values, which describe shows as "values": three phases are one port with 3, the gates of a bridge one port with 2 for each phase, upper valve first. control.mux joins single signals, control.demux takes them apart, control.matrix_gain combines them.
- An output that is called like an input of the same block has the ending _out: library.voltage_limiter has voltage and voltage_out.
- Gates are 1 and 0. The voltages of an ideal inverter with two levels are Vdc/2 times the difference of the two gates of each leg: control.matrix_gain with K = [Vdc/2, -Vdc/2, 0, 0, 0, 0; 0, 0, Vdc/2, -Vdc/2, 0, 0; 0, 0, 0, 0, Vdc/2, -Vdc/2].
- Pulses know their edges, and the solver stops exactly there. A run takes longer the more pulses it has: simulate a few hundred periods, not hours. "outputInterval" does not change the result, only what is recorded.
- Sampled controllers have the setting sampling_frequency. Between two of different frequency belongs a control.rate_transition with the sample time of the receiver.
- Three-phase values are the phases themselves, a, b and c, not the rotating coordinates of the ac. and machine. blocks. Amplitudes are peak values. In exciters and governors everything is in per unit, and "reference", "stabiliser" and "speed" are differences from the operating point.
- Others have terminals: valves, bridges, lines, transformers, breakers, sources. describe shows the kind of each: join electrical to electrical and phases to phases, in any direction and as many as you like. "phases" is a pin for a, b and c together, such as line.abc1; the single terminals line.a1, line.b1 and line.c1 exist as well. electrical.phase_splitter leads from one to the others.
- Every circuit needs one electrical.ground, and no terminal may stay open: put a library.open_end on it. electrical.ammeter and electrical.voltmeter and the other electrical blocks fit into the same circuit.
- Measured values are outputs of the blocks, internal ones too: connect "coil.current" to a scope or a controller. A direct loop arises only if the value depends at once on what the controller sets.
- Some have terminals for a shaft, for motion in a line, for heat or for magnetic flux. Join equal kinds. A shaft of the library also joins the shaft of the older blocks: shaft.gear, shaft.load, ev.vehicle and so on. Everything on one shaft has to start at the same speed; 0 at an older part means "not given".
- Leave the solver on "auto". It changes to an implicit one by itself when a circuit has very fast parts, and the run says when.
- Grids for studies with phasors: grid.bus, grid.line, grid.transformer, grid.load, grid.shunt and grid.source, and the machines library.round_rotor_machine, library.salient_pole_machine and others with their pin "bus". Join everything to buses, never to each other. Impedances are in per unit on 100 MVA. Give each machine rating, start_active_power and start_voltage, and set balances = true at one of them or add a grid.source. load_flow shows the start. Every run begins at rest: exciters and governors wired to a machine take their start values from the load flow. Wire m.terminal_voltage to e.terminal_voltage, e.field_voltage to m.field_voltage, m.speed to g.speed and g.power to m.mechanical, and m.field_current to e.field_current if the exciter has it. Faults and outages are settings of the bus, line, load or machine.
- library.circuit_block is a circuit written as text, as one block.
- linearize, "stable", phase_margin and gain_margin work with controllers of the library, but not with modulators and measurements over a period: those change at times of their own. Dispatch mode leaves library blocks out, as it does all signal blocks, and says so.

A buck converter, complete:

{"model": "buck", "create": true, "edits": [
  {"op": "add_block", "id": "vin", "type": "control.constant", "params": {"value": 24}},
  {"op": "add_block", "id": "duty", "type": "control.constant", "params": {"value": 0.4}},
  {"op": "add_block", "id": "pwm", "type": "library.pulse_width_modulator", "params": {"frequency": 100000}},
  {"op": "add_block", "id": "supply", "type": "library.voltage_source"},
  {"op": "add_block", "id": "valve", "type": "library.ideal_switch"},
  {"op": "add_block", "id": "diode", "type": "library.ideal_diode"},
  {"op": "add_block", "id": "coil", "type": "library.inductor", "params": {"inductance": 0.0001}},
  {"op": "add_block", "id": "cap", "type": "library.capacitor", "params": {"capacitance": 0.0001}},
  {"op": "add_block", "id": "load", "type": "library.resistor", "params": {"resistance": 4}},
  {"op": "add_block", "id": "earth", "type": "electrical.ground"},
  {"op": "connect", "from": "vin.y", "to": "supply.voltage"}, {"op": "connect", "from": "duty.y", "to": "pwm.duty"}, {"op": "connect", "from": "pwm.gate", "to": "valve.gate"},
  {"op": "connect", "from": "supply.p", "to": "valve.a"}, {"op": "connect", "from": "valve.b", "to": "coil.a"}, {"op": "connect", "from": "diode.cathode", "to": "coil.a"},
  {"op": "connect", "from": "coil.b", "to": "cap.p"}, {"op": "connect", "from": "coil.b", "to": "load.p"},
  {"op": "connect", "from": "supply.n", "to": "earth.p"}, {"op": "connect", "from": "diode.anode", "to": "earth.p"}, {"op": "connect", "from": "cap.n", "to": "earth.p"}, {"op": "connect", "from": "load.n", "to": "earth.p"},
  {"op": "settings", "set": {"tStop": 0.002, "outputInterval": 0.000001}}]}

Three phases, their angle and their components in turning axes, complete:

{"model": "pll", "create": true, "edits": [
  {"op": "add_block", "id": "a", "type": "control.sine", "params": {"amplitude": 325, "frequency": 314.16, "phase": 0}},
  {"op": "add_block", "id": "b", "type": "control.sine", "params": {"amplitude": 325, "frequency": 314.16, "phase": -2.0944}},
  {"op": "add_block", "id": "c", "type": "control.sine", "params": {"amplitude": 325, "frequency": 314.16, "phase": 2.0944}},
  {"op": "add_block", "id": "abc", "type": "control.mux", "params": {"n": 3}},
  {"op": "add_block", "id": "loop", "type": "library.phase_locked_loop"},
  {"op": "add_block", "id": "park", "type": "library.park_transform"},
  {"op": "connect", "from": "a.y", "to": "abc.u1"}, {"op": "connect", "from": "b.y", "to": "abc.u2"}, {"op": "connect", "from": "c.y", "to": "abc.u3"},
  {"op": "connect", "from": "abc.y", "to": "loop.voltage"}, {"op": "connect", "from": "abc.y", "to": "park.phases"},
  {"op": "connect", "from": "loop.angle", "to": "park.angle"},
  {"op": "settings", "set": {"tStop": 0.3, "outputInterval": 0.0005}}]}

# In a terminal

A model is named with or without its ending: `loop` means loop.od.json in the current folder.

- opendynamics call: list the operations with their arguments. `opendynamics call verify '{"model": "loop"}'` runs one.
- opendynamics blocks WORDS: search. opendynamics describe TYPE: ports, parameters with units and defaults, equations.
- opendynamics edit MODEL edits.json --create: apply a list of edits. `-` reads them from standard input, --dry-run only shows the outcome.
- opendynamics show MODEL, check MODEL, equations MODEL, loadflow MODEL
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

- plain numbers: %, 1, V/V, pu
- absolute temperature: K
- acceleration: m/s²
- amount per time: mol/s
- angle: deg, rad
- angular velocity: deg/s, rad/s, rpm
- apparent power: MVA, VA, kVA
- area: m²
- back-EMF constant: V·s/rad
- band gap: eV
- capacitance: F, mF, nF, µF
- capacitance per length: F/m
- capacitance per voltage: F/V
- charge: Ah, C
- conductance: S
- conductance per length: S/m
- current: A, kA, mA
- current per power: A/W
- current per temperature: A/K
- density: kg/m³
- droop: W/V, kW/V
- energy: J, MJ, MWh, Wh, kJ, kWh
- energy price: 1/kWh
- flux density: T
- flux linkage: Wb
- force: N
- frequency: Hz, kHz
- frequency per voltage: Hz/V
- heat capacity: J/K
- heat transfer coefficient: W/(m²·K)
- inductance: H, mH, µH
- inductance per length: H/m
- inertia: kg·m²
- irradiance: W/m², kW/m²
- length: km, m
- linear friction: N·s/m
- loss per force squared: W/N²
- loss per torque squared: W/(N·m)²
- mass: kg
- melting integral: A²·s
- power: MW, W, kW, mW
- power per current: W/A
- pressure: Pa
- rate: 1/s
- rate of frequency: Hz/s
- reactive power: Mvar, kvar, var
- reluctance: 1/H
- resistance: MΩ, kΩ, mΩ, Ω
- resistance per length: Ω/m
- resistivity: Ω·m
- stiffness: N/m
- strain per field: m/V
- temperature: °C
- temperature coefficient: 1/K
- temperature coefficient of second order: 1/K²
- thermal conductance: W/K
- thermal conductivity: W/(m·K)
- thermal resistance: K/W
- time: d, h, min, ms, s, us
- time squared: s²
- torque: N·m
- torque constant: N·m/A
- torsional stiffness: N·m/rad
- velocity: km/h, m/s
- viscous friction: N·m·s/rad
- voltage: V, kV, mV
- voltage per acceleration: V/(m/s²)
- voltage per speed: V/(rad/s)
- voltage per temperature: V/K
- voltage per temperature squared: V/K²

# What this does not do

- The blocks drive., ac. and microgrid. are averaged: no switching ripple, balanced networks in rotating coordinates, no single-phase faults or harmonics. The blocks of the topic "library" know every pulse and every phase. No code generation, no import of Simulink files.
- Checks show that the stated equations meet the stated demands. They do not show that the equations describe a real machine.
- phase_margin and gain_margin need a continuous model. stable also works for sampled models.
- The energy-dispatch level has no dynamics: do not judge voltages or currents with it.
- Files outside the workspace cannot be read. Nothing here uses the network.
- An equilibrium that exists need not be stable. Ask for stability with a "stable" check instead of deriving it by hand; a sweep over the parameter shows where it is lost.

# Blocks

**Actuators**
- library.linear_actuator: Actuator in a line. An actuator that pushes and pulls, with its electronics, seen from outside
- library.linear_motor: Linear motor with magnets. A synchronous motor with magnets that moves in a line
- library.piezo_bender: Piezo bender. Held at one end, it bends with the voltage and moves its tip far, but with little force
- library.piezo_rotor: Piezo actuator that turns. Turns b against a by a small angle in proportion to the voltage, such as a tilting table
- library.piezo_stack: Piezo stack. Gets longer with the voltage and pushes a and b apart
- library.rotary_actuator: Actuator that turns. A motor with its electronics, seen from outside
- library.solenoid: Solenoid. A coil that pulls its plunger home, whatever the direction of the current

**Amplifiers**
- library.analog_multiplier: Multiplier. Its output is the voltage from x_p to x_n times that from y_p to y_n, divided by a fixed voltage
- library.operational_amplifier: Operational amplifier. Amplifies the voltage between its inputs
- library.push_pull_output: Push-pull output. Two transistors that take turns: one draws the output current from the rail p, the other leads it to the rail n
- library.transconductance_amplifier: Transconductance amplifier. Turns the voltage between its inputs into a current out of its output

**Bridges**
- library.asymmetric_bridge: Asymmetric half bridge. One valve leads from p to a, the other from b to n, and two diodes return the current to the supply
- library.full_bridge: Full bridge. Four valves between the rails p and n, with the load between a and b
- library.half_bridge: Half bridge. Two valves between the rails p and n, with the output between them
- library.one_quadrant_chopper: Chopper for one quadrant. One valve and one diode between the rails p and n, with the output between them
- library.reluctance_bridge: Reluctance bridge. Two valves and two diodes for each phase of a switched reluctance motor
- library.stepper_motor_driver: Stepper motor driver. Moves a stepper motor on by one step for each pulse, and limits its currents by switching

**Circuits as blocks**
- library.circuit_block: Circuit. A circuit with ideal switches, diodes and thyristors as one block.

**Connections**
- library.dc_busbar: Busbar for direct current. Joins several circuits and measures the current of each
- library.open_end: Open end. Marks a terminal that is left open on purpose

**Continuous**
- control.delay: Transport Delay. Delays a smooth signal
- control.derivative: Derivative. The slope of its input, smoothed by a first-order filter
- control.first_order: First-Order Plant. A plant with one time constant.
- control.integrator: Integrator. Accumulates its input over time
- control.state_space: State Space. A linear system in state-space form with any number of inputs and outputs
- control.transfer_function: Transfer Function. A rational transfer function in s, coefficients from the highest power down

**Control pieces**
- library.exciter_saturation: Exciter saturation. How much more field current an exciter needs because its iron saturates, from the factor at two voltages.
- library.lead_lag: Lead-lag. Gain times (1 + s lead) / (1 + s lag)
- library.limited_integrator: Limited integrator. Gain divided by s
- library.value_gate: Value gate. Passes the highest or the lowest of several values
- library.washout: Washout. Gain times s T / (1 + s T): passes changes and forgets what stays

**Controlled sources**
- library.current_controlled_current_source: Current-controlled current source. The current from p through the source to n follows the current through the control terminals, which are joined like by a wire.
- library.current_controlled_voltage_source: Current-controlled voltage source. The voltage from p to n follows the current through the control terminals, which are joined like by a wire.
- library.polynomial_current_source: Polynomial current source. Its current is a polynomial of one or two voltages or currents elsewhere in the circuit
- library.polynomial_voltage_source: Polynomial voltage source. Its voltage is a polynomial of one or two voltages or currents elsewhere in the circuit
- library.voltage_controlled_current_source: Voltage-controlled current source. The current from p through the source to n follows the voltage between the control terminals, which carry no current.
- library.voltage_controlled_voltage_source: Voltage-controlled voltage source. The voltage from p to n follows the voltage between the control terminals, which carry no current.

**Controllers**
- control.discrete_pid: Discrete PID. Sampled PID with the same terms as the continuous one
- control.observer: Luenberger Observer. Estimates the state of a linear plant from its input and measured output.
- control.pid: PID Controller. Continuous PID in parallel form with a filtered derivative, output limits and anti-windup
- control.state_feedback: State Feedback. u = Kr·r − K x
- library.adaptive_controller: Adaptive controller with reference model. output = gain * reference - feedback * measured + offset
- library.cycloconverter_controller: Voltage controller for a cycloconverter. Makes three voltages of low frequency from a grid, with a bridge for each direction of each current
- library.dc_converter_controller: Voltage controller for a DC converter. Finds the duty cycle for a wanted output voltage, through a loop for the current of the coil
- library.grid_forming_controller: Grid-forming controller. Sets the voltage of a converter like a generator does: its frequency falls with the active power, with the inertia of a rotor that is not there, and its voltage falls with the reactive power
- library.islanding_detection: Islanding detection. Tells a converter that the grid has been switched off and that it feeds an island: voltage, frequency or its rate of change pass a limit
- library.pitch_controller: Pitch controller. Turns the blades of a wind turbine so that the rotor keeps its rated speed in strong wind
- library.power_tracker: Power tracker. Finds the voltage at which solar cells give the most power and asks for it
- library.rectifier_controller: Controller for a rectifier with a power factor of one. Keeps the direct voltage of a bridge with six valves and takes sines in phase with the voltage from the grid
- library.rst_controller: RST controller. R output = T reference - S measured, with polynomials in the delay of one sample
- library.sliding_mode_controller: Sliding mode controller. output = (known + slope * rate + switching_gain * sign(s)) / plant_gain, with s = rate + slope * error, where rate is that of the error
- library.smith_predictor: Smith predictor. A controller with a proportional and an integral part for a plant that answers only after a delay
- library.solar_plant_controller: Controller for a solar plant. Searches for the voltage at which the cells give most, by small steps, and keeps going in the direction in which the power rises
- library.thyristor_voltage_controller: Voltage controller for a thyristor bridge. Turns the wanted mean voltage of a bridge with six pulses into the firing angle for the thyristor pulses

**Converters**
- library.average_bridge: Bridge, mean values. A voltage source converter as it behaves on average over the pulses, for long runs and for the design of controllers
- library.average_dc_converter: DC converter, mean values. A buck, boost or buck-boost converter as it behaves on average over the pulses, for long runs and for the design of controllers
- library.average_rectifier: Three-phase rectifier, mean values. A bridge with six thyristors or diodes without ripple and harmonics
- library.dc_converter: DC converter. A buck, boost or buck-boost converter with its coil and output capacitor
- library.diode_rectifier: Three-phase diode rectifier. Six diodes from the phases a, b, c to the output p and n
- library.modular_arm: Arm of modules. Modules in series from p to n, each with a capacitor and two or four valves, and a coil
- library.modular_converter: Modular multilevel converter. Three legs of modules between p and n, with the phases a, b, c
- library.modular_leg: Leg of modules. An arm of modules from p to the phase a, and one from a to n
- library.three_level_bridge: Three-phase bridge with three levels. Joins each phase to the upper rail p, the middle m or the lower rail n
- library.three_phase_bridge: Three-phase bridge. Six valves between the rails p and n: an inverter, or a rectifier that can also give energy back
- library.thyristor_bridge: Three-phase thyristor bridge. Six thyristors from the phases a, b, c to the output p and n
- library.vienna_rectifier: Vienna rectifier. Six diodes and one switch in each phase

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
- electrical.phase_splitter: Phase Splitter. Leads three phases to single pins and back
- electrical.resistor: Resistor. Linear resistor
- electrical.voltage_source: Voltage Source. Holds the voltage given by its signal input
- electrical.voltmeter: Voltage Sensor. Measures a voltage without drawing current

**Exciters**
- library.ac_exciter: Exciter with alternator and diodes. An alternator feeds the field through diodes, often without brushes
- library.ac_exciter_controlled: Exciter with alternator and thyristors. An alternator with a constant voltage feeds the field through a controlled rectifier
- library.ac_exciter_field_current: Exciter with alternator and regulator of its field current. An alternator with diodes
- library.ac_exciter_paths: Exciter with alternator and three regulators. An alternator with diodes
- library.ac_exciter_pid: Exciter with alternator and PID regulator. An alternator with diodes
- library.ac_exciter_power_stage: Exciter with alternator and power stage. An alternator with diodes
- library.ac_exciter_self_fed: Exciter with alternator that feeds its regulator. An alternator with diodes
- library.ac_exciter_terminal_fed: Exciter with alternator and regulator fed from the terminals. An alternator with diodes
- library.dc_exciter: Exciter with DC machine. A direct-current machine feeds the field, and a regulator with a lag feeds the field of that machine
- library.dc_exciter_pid: Exciter with DC machine and PID regulator. A direct-current machine with a newer digital regulator
- library.source_controlled_exciter: Static exciter with two regulators. A controlled rectifier behind a source made of terminal voltage and stator current
- library.static_exciter: Static exciter. A thyristor bridge feeds the field from the terminals, so its highest voltage falls with theirs
- library.static_exciter_compound: Static exciter with compound source. The rectifier is fed from terminal voltage and stator current together, and the regulator controls how much of it reaches the field
- library.static_exciter_differential: Static exciter with differential part. A controlled rectifier
- library.static_exciter_feedforward: Static exciter with limiter of the field current. A controlled rectifier
- library.static_exciter_field_current: Static exciter with regulator of the field current. A controlled rectifier
- library.static_exciter_field_voltage: Static exciter with loop of the field voltage. A controlled rectifier behind a source made of terminal voltage and stator current
- library.static_exciter_paths: Static exciter with three paths. A thyristor bridge at the terminals
- library.static_exciter_reference: Static exciter with limited reference. A thyristor bridge at the terminals
- library.static_exciter_stages: Static exciter with path for the stabiliser. A controlled rectifier

**Filters**
- library.sampled_low_pass: Sampled low-pass filter with variable time constant. Smooths a signal in steps
- library.sampled_wrapped_integrator: Sampled wrapped integrator. Integrates a signal in steps, for example a speed to an angle in a controller
- library.variable_low_pass: Low-pass filter with variable time constant. Smooths a signal
- library.variable_second_order_filter: Second-order filter with variable frequency. Low-pass, high-pass, band-pass or notch filter whose frequency is an input, for example from a phase-locked loop
- library.wrapped_integrator: Wrapped integrator. Integrates a signal, for example a speed to an angle

**Governors**
- library.hydro_governor: Governor and water turbine. A gate with limits on its speed and its way, an additional droop for fast changes, and a water turbine for small changes
- library.load_controller: Load controller. Brings the electrical power back to its set value within minutes
- library.steam_governor: Governor with droop. The simplest governor: the valve follows the speed with a droop, and a steam turbine with a reheater follows the valve
- library.steam_turbine_governor: Governor and steam turbine. A valve with limits on its speed and its way, and a steam turbine of up to four stages on one or two shafts

**Grids with phasors**
- grid.bus: Bus. A place in a grid with one voltage
- grid.line: Line. A line or cable between two buses, with half of its charging at each end
- grid.load: Grid Load. What a town or a plant takes
- grid.settings: Grid Settings. What holds for all grids with phasors in the model
- grid.shunt: Shunt. A capacitor bank or a reactor at a bus
- grid.source: Stiff Grid. The rest of a large grid: a voltage that nothing changes
- grid.transformer: Grid Transformer. A transformer between two buses, with a tap and a phase shift on side a.

**Heat**
- library.cauer_ladder: Layers of a chip (Cauer). The way of the heat from a chip to its case, layer by layer
- library.foster_ladder: Layers of a chip (Foster). The way of the heat from a chip to its case, from the resistances and time constants of a data sheet
- library.heat_capacity: Heat capacity. A body that stores heat and has the same temperature everywhere.
- library.heat_meter: Meter for heat. Measures the temperature, the heat flow from a to b, and the heat that has passed since the start
- library.heat_resistance: Resistance to heat. The heat flow is proportional to the difference of the temperatures
- library.heat_sink: Heat sink. Stores heat and gives it to the air, still or moved by a fan
- library.heat_source: Source of heat. The input is the heat flow into the terminal, such as the losses of a machine that are known as a signal.
- library.heating_resistor: Resistor with heat. A resistor whose loss flows out of its terminal "heat" as heat
- library.temperature_source: Surroundings. Air, water or anything else whose temperature is the input, however much heat it takes.

**Light**
- library.light_emitting_diode: Light-emitting diode. A diode with a forward voltage and a resistance, whose light is in proportion to its current
- library.optocoupler: Optocoupler. Carries a signal between two circuits that are not joined
- library.photodiode: Photodiode. Light sets a current free that flows from cathode to anode

**Lines**
- library.coupled_line_pair: Pair of coupled lines. Two equal conductors with a common return n
- library.multiconductor_line: Line with several conductors. One to twelve conductors with a common return at n, such as phases with a neutral or two circuits on one tower
- library.overhead_line: Overhead line that depends on the frequency. A long overhead line from the places of its wires, with the skin effect and the return through the ground
- library.sectioned_line: Line or cable. A line for one phase, or a cable for direct current, from a to b with the return n
- library.three_phase_impedance: Three-phase impedance. Resistance and inductance of three equal phases, given for balanced currents and for a current to earth
- library.three_phase_line: Three-phase line or cable. A transposed line from side 1 to side 2, with earth or the screens at the terminal n
- library.travelling_wave_line: Line with travelling waves. A long line or cable for up to twelve conductors that act on each other, with the same values at all frequencies
- library.wired_cable: Cable with plugs. Joins the terminals a1, a2 and so on to b1, b2 and so on, each through a wire and two contacts

**Loads and impedances**
- library.controlled_load: Load with constant power or current. The current of a load that takes the power or the current that the input asks for
- library.harmonic_filter: Harmonic filter. Takes harmonics out of the network and gives reactive power at the grid frequency
- library.three_phase_load: Three-phase load. Resistor, coil and capacitor in each branch of a star or a delta, in series or side by side
- library.three_phase_rated_load: Three-phase load by its power. Resistor, coil and capacitor in each branch of a star or a delta
- library.three_phase_rlc: Three-phase RLC. Resistor, coil and capacitor of each phase between side 1 and side 2, in series or side by side
- library.three_phase_variable_load: Three-phase load that follows signals. Takes the active and reactive power that its inputs ask for, with constant power, constant current or constant impedance

**Logic**
- control.compare: Compare. 1 while the comparison of input a with input b holds, else 0
- control.logic: Logic. Combines conditions
- control.minmax: Minimum or Maximum. The smallest or largest of its inputs.
- control.switch: Switch. Passes input a while the condition is at or above the threshold, else input b

**Logic and time**
- library.change_detector: Change detector. Compares a signal with its value one sample before
- library.counter: Counter. Counts by one, up or down, each time its input goes on
- library.monostable: Monostable flip-flop. Gives a pulse of fixed length each time its input goes on, or off
- library.on_off_delay: On-off delay. The output goes on when the input has been on without a break for the first time, and off when it has been off for the second
- library.sample_and_hold: Sample and hold. Keeps the value that a signal has when the trigger comes
- library.set_reset_flip_flop: Set-reset flip-flop. Goes on when "set" is on, off when "reset" is on, and otherwise stays as it is
- library.shift_register: Shift register. When "clock" goes on, every value moves on by one place and the input takes the first

**Logic circuits**
- library.comparator: Comparator. Its output is high while the voltage from in_p to in_n is above the threshold
- library.logic_gate: Logic gate. A gate with voltages at its terminals
- library.logic_memory: Latch or flip-flop. Keeps one bit
- library.threshold_timer: Timer. The output goes high when the trigger falls below one third of the supply, and low when the threshold rises above two thirds

**Machine control**
- library.brushless_current_controller: Brushless current controller. Regulates the current that flows through the two active phases of a brushless machine
- library.current_controller: Current controller. Two regulators for the currents d and q of a machine, with the voltages that couple them
- library.current_reference: Current references. Currents d and q for a wanted torque: most torque per ampere at low speed, a weaker field where the voltage runs out, and most torque per volt beyond
- library.dc_current_controller: DC current controller. Regulates the current of a DC machine through a chopper or a full bridge
- library.dc_voltage_controller: DC voltage controller. Asks for the current that keeps the voltage of a capacitor, such as the one between two converters
- library.direct_torque_control: Direct torque control. Switches the valves of an inverter directly so that torque and stator flux of an induction machine stay within bands
- library.direct_torque_vector_control: Direct torque control with space vectors. Controls torque and stator flux of an induction machine through a modulator, with pulses of a constant frequency and little ripple
- library.field_current_controller: Current controller with field winding. Regulators for the currents d and q and the field current of a synchronous machine
- library.field_current_reference: Current references with field winding. Currents d and q and the field current for a wanted torque, with the least heat in the windings
- library.field_winding_control: Control of a machine with field winding. Field-oriented control of a synchronous machine with a field winding, with or without magnets
- library.hysteresis_control: Hysteresis current control. Switches each leg of an inverter so that the current of its phase stays near its reference
- library.induction_control: Control of an induction machine. Field-oriented control along the rotor flux
- library.reluctance_commutation: Reluctance commutation. Turns the phases of a switched reluctance machine on and off at given angles
- library.reluctance_current_controller: Reluctance current controller. A sampled regulator for each phase of a switched reluctance machine
- library.reluctance_hysteresis_control: Reluctance hysteresis control. Switches the asymmetric half bridge of each active phase of a switched reluctance machine so that its current stays near the reference
- library.rotor_flux_observer: Rotor flux observer. Size, angle and speed of the rotor flux of an induction machine, and its torque, from the measured currents and speed
- library.scalar_control: Voltage and frequency control. Feeds a machine with a voltage in proportion to its frequency
- library.single_phase_induction_control: Control of an induction motor for one phase. Field-oriented control of a motor with a main and an auxiliary winding, each at a full bridge
- library.single_phase_torque_control: Direct torque control for one phase. Switches two full bridges directly so that torque and stator flux of a motor with a main and an auxiliary winding stay within bands
- library.six_step_commutation: Six-step commutation. Connects two of the three phases of a brushless machine to the supply, those whose induced voltage is at its flat top
- library.speed_controller: Speed controller. A sampled regulator with a proportional and an integral part and a limit on the torque.
- library.stepper_driver: Stepper driver logic. Counts step pulses up or down and switches the valves so that the currents of a stepper motor turn its field by one step for each pulse
- library.synchronous_control: Control of a synchronous machine. Field-oriented control of a permanent-magnet or reluctance machine
- library.torque_estimator: Torque estimator. The torque of a permanent-magnet or reluctance machine from its measured currents.
- library.voltage_limiter: Voltage limiter. Shortens a voltage vector d, q that is longer than the inverter can give

**Machine measurements**
- library.hall_decoder: Hall decoder. Angle and speed of a shaft from three Hall sensors
- library.hall_sensors: Hall sensors. Three switches that are on while a north pole of the rotor is nearer than a quarter of an electrical turn
- library.incremental_encoder: Incremental encoder. Two channels, a and b, with a number of pulses in each turn
- library.inductive_position_sensor: Inductive position sensor. Sine and cosine of the angle of a shaft, without the high frequency that carries them inside the sensor
- library.machine_measurement: Machine measurement. Power at the terminals and on the shaft, and voltages and currents in the axes d and q of the rotor
- library.quadrature_decoder: Quadrature decoder. Counts all four edges of each pulse of an incremental encoder, up or down
- library.resolver: Resolver. A turning transformer
- library.resolver_converter: Resolver converter. Angle and speed of a shaft from the sine and cosine signals of a resolver or another sensor
- library.servo_pulse_decoder: Servo pulse decoder. Turns the length of each pulse into the wanted angle of a servo
- library.slip_measurement: Slip measurement. Slip of an induction machine from the speed at which its rotor flux turns, also while voltage and speed change

**Machines**
- machine.dc: DC Machine. A commutator machine on a shaft with magnets or a field winding
- machine.induction: Induction Machine. A squirrel-cage asynchronous machine, the most common industrial motor and the generator of simple wind turbines
- machine.pmsm: Permanent-Magnet Machine. A synchronous machine with magnets in the rotor, as in most electric cars
- machine.reluctance: Synchronous Reluctance Machine. A synchronous machine without magnets or rotor windings
- machine.synchronous: Synchronous Machine. A machine with a field winding and dampers, as in power stations and ship generators
- machine.wound_rotor: Wound-Rotor Machine. An asynchronous machine with slip rings

**Machines for grids**
- library.classical_machine: Classical machine. The simplest synchronous machine: a constant voltage behind a reactance, and the inertia of the shaft
- library.field_winding_scale: Scale of a field winding. Joins the field of a machine in per unit to a circuit, such as a rectifier
- library.grid_machine_meter: Meter of a grid machine. Finds the values that need both the machine and the network, such as power, terminal voltage and field current
- library.round_rotor_machine: Machine with round rotor. A synchronous machine for steam and gas turbines: field and damper in the d axis, two windings in the q axis, and saturation of both axes
- library.round_rotor_machines: Several machines with round rotor. Equal machines with round rotor in one block, with lists instead of single signals
- library.salient_pole_machine: Machine with salient poles. A synchronous machine for water turbines: field and damper in the d axis, a damper in the q axis, and saturation of the d axis
- library.saturable_machine: Machine with saturated reactances. A synchronous machine with a round rotor or salient poles, in which the iron makes all reactances smaller but the leakage
- library.transient_machine: Machine with transient windings. A synchronous machine whose rotor has a field winding and one winding in the q axis, or the field winding alone, which is also called model 1.0

**Machines with signals**
- library.brushless_machine: Brushless DC machine. A machine with magnets whose induced voltage is a trapezoid, fed in six steps
- library.hybrid_excitation_machine: Machine with magnets and field winding. A synchronous machine whose field winding strengthens or weakens the flux of its magnets
- library.induction_machine: Induction machine. An asynchronous machine with a cage or a wound rotor
- library.induction_table_machine: Induction machine from tables. An asynchronous machine with a cage or a wound rotor whose main flux and rotor leakage flux were calculated or measured
- library.permanent_magnet_machine: Permanent-magnet machine. A synchronous machine with magnets in the rotor and sinusoidal flux
- library.permanent_magnet_table_machine: Permanent-magnet machine from tables. A permanent-magnet or reluctance machine whose flux linkages were calculated or measured, with saturation, cross-coupling and, with several angles, the ripple of the torque
- library.switched_reluctance_machine: Switched reluctance machine. A machine with teeth on stator and rotor, whose phases are fed one after the other
- library.synchronous_machine: Synchronous machine. A synchronous machine with a field winding, for generators and large drives
- library.synchronous_reluctance_machine: Synchronous reluctance machine. A synchronous machine without magnets or a winding in the rotor
- library.synchronous_table_machine: Synchronous machine from tables. A synchronous machine with a field winding whose flux linkages were calculated or measured over the currents d, q and field, with saturation and cross-coupling of all three
- library.wind_turbine: Wind turbine. Torque and power of the rotor of a wind turbine

**Magnetism**
- library.eddy_currents: Eddy currents. Slows down a changing flux and turns its power into heat, like a shorted turn around the core
- library.flux_source: Source of flux. The input is the rate of the flux out of the north end: a single turn whose voltage is known
- library.magnet_rotor: Rotor with magnets. A round rotor with magnets and the air gap around it
- library.magnetic_ground: Magnetic ground. The point from which magnetomotive forces are counted
- library.magnetic_meter: Magnetic meter. Measures the flux from a to b, its rate, and the magnetomotive force against the magnetic ground
- library.mmf_source: Source of magnetomotive force. The input is the magnetomotive force that drives flux out of the north end: a winding whose current is known.
- library.permanent_magnet: Permanent magnet. Drives flux out of its north pole
- library.reluctance: Core or air gap. The flux is proportional to the magnetomotive force
- library.winding: Winding on a core. Changes current into magnetomotive force and the rate of the flux into voltage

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

**Measurements**
- library.distortion_measurement: Total harmonic distortion. RMS value of all harmonics from the second on, up to any order, relative to the fundamental
- library.harmonic_measurement: Harmonics. Amplitude and phase of chosen harmonics
- library.impedance_scan: Impedance scan. Adds a small sine to the axis d, then to the axis q, for one frequency after the other, and finds the impedance from the voltages and currents that answer
- library.instantaneous_power: Power of the instant. Active and reactive power of three phases at every moment, without a window
- library.moving_average: Moving average. Mean value over the last period of a frequency
- library.phase_locked_loop: Phase-locked loop. Angle, frequency and amplitude of a voltage
- library.phasor_measurement: Phasor measurement. Phasor of the positive sequence of three phases, frequency and its rate of change, in regular reports
- library.power_measurement: Power over a period. Active power with all harmonics, reactive power of the fundamental, positive if the current lags, and apparent power from the RMS values of all phases together
- library.rms_measurement: RMS value. Root of the mean square over the last period, with the mean value and all harmonics
- library.sequence_measurement: Sequences of three phases. Splits the fundamental of three phases, or one harmonic, into positive, negative and zero sequence

**Meters**
- library.power_sensor: Power sensor. Measures voltage, current and power without changing the circuit
- library.three_phase_meter: Three-phase meter. Put into the wires, it measures the currents from side 1 to side 2, the voltages against n and those between the phases

**Microgrid**
- microgrid.bus: DC Bus. A named DC bus with finite capacitance
- microgrid.ems: Energy Management. Reads every device on its bus at each sample and shares out power

**Motion**
- library.clutch: Clutch or brake. Carries a torque by dry friction, as strong as the input presses
- library.force_source: Source of force. The input is the force on what is joined to it, whatever its speed.
- library.frame: Frame. Does not move, whatever force acts on it: the floor, a wall or the frame of a machine.
- library.gear: Gear. Two shafts with a fixed ratio of their speeds
- library.housing: Housing. Does not turn, whatever torque acts on it
- library.inertia: Inertia. A stiff body on a shaft
- library.linear_friction: Friction or damper. Friction between two things, or between one and a housing or frame: a part that grows with the speed, and a dry part that does not
- library.linear_spring: Spring. A spring between two things that move in a line, with a damper beside it if wanted.
- library.linear_stop: Stop. Limits the way of a against b between two stiff stops, and tells the position
- library.mass: Mass. A stiff body that moves in a line
- library.motion_meter: Meter of motion in a line. Measures speed and force, and sums up the position and the work that has passed from a to b
- library.rack_drive: Rack, wheel or screw. Turns the motion of a shaft into motion in a line, and back, without losses or play.
- library.rotary_friction: Friction or damper of a shaft. Friction between two things, or between one and a housing or frame: a part that grows with the speed, and a dry part that does not
- library.rotation_meter: Meter of a shaft. Measures speed and torque, and sums up the angle and the work that has passed from a to b
- library.speed_source: Shaft with a given speed. The input is the speed, whatever torque it takes
- library.torque_source: Source of torque. The input is the torque on the shaft, whatever its speed
- library.torsion_spring: Spring of a shaft. A shaft or coupling that twists under its torque, with a damper beside it if wanted.
- library.velocity_source: Motion with a given speed. The input is the speed in a line, whatever force it takes

**Motors**
- library.brushless_motor: Brushless DC motor. A machine for circuits with magnets and a trapezoidal induced voltage, fed in six steps
- library.dc_motor: DC motor. A motor with a commutator, with magnets or a separate, shunt, series or compound field
- library.induction_motor: Induction motor. An asynchronous machine for circuits, with a cage or a wound rotor
- library.permanent_magnet_motor: Permanent-magnet motor. A synchronous machine for circuits, with magnets on the surface of the rotor and sinusoidal flux
- library.single_phase_induction_motor: Induction motor for one phase. An asynchronous motor with a main and an auxiliary winding, a cage, capacitors and a centrifugal switch
- library.stepper_motor: Stepper motor. A motor whose rotor goes from step to step
- library.switched_reluctance_motor: Switched reluctance motor. A motor for circuits with teeth on stator and rotor, whose phases are fed one after the other

**Networks**
- library.grid_network: Network in phasors. Lines, transformers with taps, shunts and loads, and all machines with their stators

**Nonlinear**
- control.deadzone: Dead Zone. Zero inside the band, offset outside it.
- control.lookup: Lookup Table. Straight lines between the given points
- control.lookup2: Lookup Table 2-D. A table in two inputs, bilinear between points and held at its edges.
- control.quantizer: Quantizer. Rounds to the nearest multiple of a step, as an encoder or converter does.
- control.rate_limiter: Rate Limiter. Follows its input no faster than the given rates
- control.relay: Relay. Switches on above one threshold and off below a lower one
- control.saturation: Saturation. Limits its input to a range

**Nonlinear parts**
- library.curve_resistor: Resistor from a curve. Its current is a smooth curve through points that were measured
- library.exponential_diode: Exponential diode. A diode with the exponential law of a junction, and the resistance of its material in series
- library.incandescent_lamp: Incandescent lamp. A filament whose resistance grows with its temperature
- library.varistor: Varistor. Conducts little below its voltage and very much above it, in both directions alike

**Passive parts**
- library.capacitor: Capacitor. Stores charge
- library.coupled_inductors: Coupled inductors. Two windings that share a part of their flux
- library.crystal: Crystal. A quartz crystal as a resistor, a coil and a capacitor in series, with a capacitor beside them
- library.gyrator: Gyrator. The voltage of each side is proportional to the current of the other
- library.ideal_transformer: Ideal transformer. Changes voltage and current by a fixed ratio, without losses and without any magnetising current
- library.inductor: Inductor. Stores magnetic flux
- library.potentiometer: Potentiometer. A resistor with a contact, the wiper, that slides from a to b
- library.resistor: Resistor. Voltage and current are proportional.
- library.scattering_network: Network from S-parameters. A linear network with several ports, such as a filter, a plug or a board, given by a sum of poles that was fitted to its S-parameters
- library.temperature_resistor: Resistor with temperature. A resistor whose value depends on a temperature that is given as a setting, by a linear and a quadratic coefficient.
- library.variable_resistor: Variable resistor. A resistor whose resistance is a signal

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

**Protection**
- library.current_limiter: Current limiter. Behaves like a small resistor until its current reaches a limit
- library.fuse: Fuse. Melts when the integral of its squared current reaches a limit, and stays open for ever
- library.relay_switch: Relay. A coil between p and n that moves contacts

**Pulses**
- library.bridge_modulator: Bridge modulator. Turns one reference for each phase, from -1 to 1, into the gates of a bridge
- library.gate_driver: Gate driver. Passes a command on to one valve or to the two valves of a half bridge, with delays, a dead time, and without pulses that are too short
- library.modulation_wave: Modulation wave. Adds the common mode to the references of a bridge and gives the share of a period in which each gate is on, without dead time
- library.module_modulator: Modulator for modules in series. Turns the reference of each chain, from -1 to 1, into the gates of all its modules
- library.pulse_width_modulator: Pulse-width modulator. Turns a duty cycle into pulses
- library.reluctance_pulses: Reluctance pulses. Turns the duty cycles of all phases of a switched reluctance machine into the gates of its asymmetric half bridges
- library.thyristor_pulses: Thyristor pulses. Fires the valves of a bridge one after the other, a sixth of a period apart

**Rotation**
- shaft.flexible: Flexible Shaft. A spring and damper between two shafts, for torsional vibration
- shaft.gear: Gear. A rigid gear without play
- shaft.inertia: Inertia. A rotating mass such as a flywheel or a rotor
- shaft.load: Mechanical Load. A torque that opposes rotation: constant like a hoist, proportional to speed, or growing with its square like a fan or pump.
- shaft.sensor: Speed Sensor. Reads the speed of a shaft without loading it.
- shaft.torque: Torque Source. Puts a torque given by a signal on the shaft
- shaft.wind_turbine: Wind Turbine. A rotor in the wind

**Sensors**
- library.accelerometer: Accelerometer. Gives a voltage in proportion to the acceleration of what it sits on
- library.peltier_element: Peltier element. A current from p to n takes heat from the face "cold" and gives it to the face "hot", together with its loss
- library.pressure_transducer: Pressure transducer. A membrane with four strain gauges in a full bridge
- library.proximity_sensor: Proximity sensor. Switches between p and n when the target a comes near the sensor b, without touching it
- library.rate_gyro: Gyro. Gives a voltage in proportion to the speed with which it turns
- library.strain_bridge: Strain gauges in a bridge. Gives a small voltage between out_p and out_n in proportion to its supply and to the strain, which is the input
- library.thermocouple: Thermocouple. Gives a small voltage between its hot and its cold end

**Shafts and loads**
- library.shaft: Shaft. A stiff turning mass with friction

**Sources**
- control.clock: Time. The simulation time.
- control.constant: Constant. A constant value or vector.
- control.noise: Random Noise. Gaussian samples, held between ticks
- control.profile: Data Profile. Plays back recorded or synthetic data
- control.pulse: Pulse Train. Periodic rectangular pulses.
- control.ramp: Ramp. Constant until the start time, then rises with the given slope.
- control.sine: Sine. y = bias + amplitude·sin(ω t + φ).
- control.step: Step. Switches from the initial to the final value at the step time
- library.mechanical_power: Mechanical power. The torque with which a turbine, an engine or a brake turns power into motion, for the shaft of a machine
- library.programmed_signal: Programmed signal. Steps, ramps, pulses, or any line through points
- library.programmed_three_phase: Programmed three-phase wave. Three phases whose amplitude, frequency and phase go through points, in lines or steps: a voltage dip, a drifting grid, a jump of the angle
- library.source_wave: Wave of a source. The waves that sources have in circuit simulators, as a signal: constant, damped sine, pulse, exponential rise and fall, lines through points, and a sine with a swinging frequency
- library.stair_generator: Stairs. A value that rises or falls in equal steps, once or again and again
- library.three_phase_sine: Three-phase sine. Three equal sines, a third of a period apart, and their angle.

**Sources with terminals**
- library.current_source: Current source. The current from p through the source to n is the input, whatever the voltage.
- library.droop_generator: Simple generator with droop. Three sines behind an impedance, whose frequency follows from a shaft with a governor and whose size a regulator sets
- library.fuel_cell: Fuel cell. A stack of hydrogen fuel cells at a fixed temperature and pressure, with the losses of activation, resistance and gas supply, and the charge layer that holds the voltage for a moment.
- library.load_flow_source: Load flow source. Three sines behind an impedance
- library.solar_array: Solar cells. The current of a module or a field of equal modules in equal light, from its voltage, the light and the temperature
- library.supply_rail: Supply rail. Holds its terminal at a constant voltage from the reference, whatever the current
- library.three_phase_current_source: Three-phase current source. Three currents that flow into the terminals a, b, c and out of n, whatever the voltages
- library.three_phase_voltage_source: Three-phase voltage source. Three voltages against the neutral n, each behind a resistance and an inductance
- library.voltage_controlled_oscillator: Voltage-controlled oscillator. Its frequency is a straight line of the voltage at its input, between two limits
- library.voltage_source: Voltage source. The voltage from p to n is the input, whatever the current.
- library.wave_current_source: Current source with a wave. The current from p through the source to n follows a wave of its own, whatever the voltage: constant, damped sine, pulse, exponential, lines through points, or a sine with a swinging frequency.
- library.wave_voltage_source: Voltage source with a wave. The voltage from p to n follows a wave of its own, whatever the current: constant, damped sine, pulse, exponential, lines through points, or a sine with a swinging frequency.

**Stabilisers**
- library.dual_stabiliser: Stabiliser with two inputs. Finds the change of speed from speed and electrical power together
- library.speed_stabiliser: Stabiliser with one input. Damps the swings of a machine through its exciter: a washout, a filter against twisting of the shaft, two stages of lead and lag, and limits

**Storage**
- microgrid.battery: Battery. A battery with open-circuit voltage and series resistance behind an averaged bidirectional converter
- microgrid.battery_cell: Battery Cell. Open-circuit voltage and series resistance, driven by a current
- microgrid.converter: Bidirectional Converter. An averaged converter between the bus and a storage cell
- microgrid.store: Energy Store. A store described only by its energy, power rating and one efficiency per direction
- microgrid.supercapacitor: Supercapacitor. A supercapacitor with series resistance and optional leakage behind an averaged bidirectional converter
- microgrid.supercapacitor_cell: Supercapacitor Cell. Capacitance, series resistance and optional leakage, driven by a current

**Storage with signals**
- library.table_battery: Battery from tables. A battery whose open voltage, resistance and resistor-capacitor pairs are given at some charge levels, with straight lines in between

**Storage with terminals**
- library.battery: Battery. A battery whose open voltage follows a formula: it falls fast at first, then slowly, and fast again near the end
- library.electrolyser: Electrolyser. A stack of cells that make hydrogen from water, at a fixed temperature and pressure, with the losses of activation and resistance, and the charge layer.
- library.supercapacitor: Supercapacitor. A double-layer capacitor whose charge moves on into slow branches, so its voltage changes after the current has ended.

**Structure**
- core.inport: Input Port. A terminal on the left of the enclosing subsystem.
- core.note: Note. Text on the diagram.
- core.outport: Output Port. A terminal on the right of the enclosing subsystem.
- core.subsystem: Subsystem. Groups blocks

**Switches**
- library.breaker: Circuit breaker. Closed while its gate is on
- library.current_controlled_switch: Switch controlled by a current. Closes when the current from control_p to control_n rises above the threshold, and opens when it falls below
- library.fault: Fault. Joins two points through a resistance while its gate is on
- library.position_gates: Gates of a position. Turns on the gate whose number is nearest to the input
- library.position_switch: Switch with positions. Joins the common terminal of each pole to one of its contacts, or to none
- library.three_phase_breaker: Three-phase breaker. Closed while its gate is on
- library.three_phase_fault: Three-phase fault. Joins the chosen phases with each other while its gate is on, and with n if the fault reaches earth
- library.three_phase_switch: Three-phase switch. Joins side 1 and side 2 while its gate is on
- library.voltage_controlled_switch: Switch controlled by a voltage. Closes when the voltage from control_p to control_n rises above the threshold, and opens when it falls below

**Three-Phase**
- ac.capacitor: Capacitor Bank. Capacitors that supply reactive power, for example to an induction machine
- ac.converter: Grid Converter. Joins a DC bus to a three-phase grid
- ac.grid: Three-Phase Grid. A stiff public grid: balanced voltages of fixed size and frequency
- ac.line: Three-Phase Line. Resistance and inductance in series, per phase: a cable, a filter or the impedance of a weak grid
- ac.load: Three-Phase Load. A balanced load given by the power it takes at rated voltage: a resistance, a resistance with an inductance, or a load that takes the same power whatever the voltage.
- ac.transformer: Transformer. A three-phase transformer with its short-circuit impedance

**Transformers**
- library.coupled_windings: Coupled windings. One to twelve windings with a mutual inductance between any two
- library.earthing_transformer: Earthing transformer. Gives a network without a neutral a point n that can be earthed
- library.phase_shifting_transformer: Phase-shifting transformer. Side 2 is ahead of side 1 by any angle
- library.single_phase_transformer: Transformer. Two to six windings on one core
- library.tap_changing_transformer: Transformer with taps. The gates choose the tap of the second winding that is in use, and so its voltage
- library.three_phase_transformer: Three-phase transformer. Two windings for each phase, in star, delta or zigzag
- library.three_winding_transformer: Three-phase transformer with three windings. Three windings for each phase on one core, each in star, delta or zigzag and with a clock number of its own

**Transforms**
- library.axes_rotation: Rotation of axes. A vector in standing axes seen from turning ones, or back
- library.clarke_transform: Clarke transform. Three phases as a vector in standing axes and a zero component, or back
- library.multiphase_transform: Transform for five and six phases. Splits the phases into a first plane, which carries the fundamental, a second plane for the harmonics that do not mix with it, and zero components; or back
- library.park_transform: Park transform. Three phases as a vector in turning axes and a zero component, or back
- library.symmetrical_components: Symmetrical components. Phasors of three phases as positive, negative and zero sequence, all referred to phase a, or back

**Valves**
- library.gate_thyristor: Thyristor with gate. Blocks until a current into its gate fires it, and then conducts from anode to cathode without the gate, until its current is too small
- library.gated_valve: IGBT, MOSFET or GTO. A valve that its gate turns on and off
- library.ideal_diode: Ideal diode. Conducts from anode to cathode and blocks the other way.
- library.ideal_switch: Ideal switch. Conducts in both directions while its gate is on and is open otherwise.
- library.ideal_thyristor: Ideal thyristor. Conducts from anode to cathode once its gate was on, until its current ends.

**Vehicle**
- ev.battery: Traction Battery. A battery pack connected directly to the DC bus, as in an electric car: the bus follows the battery voltage
- ev.cycle: Drive Cycle. A speed to follow: the European urban cycle (195 s), the extra-urban one (400 s), or four urban and one extra-urban (1180 s)
- ev.driver: Driver. Follows a speed with the motor and the brakes
- ev.vehicle: Vehicle Body. A road vehicle moving straight ahead on its driven axle: air drag, rolling resistance, slope and friction brakes
