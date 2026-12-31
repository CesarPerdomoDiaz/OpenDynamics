# The guide for agents and scripts. The reference parts are written from the same tables that the program uses.

const GUIDE = Dict{String, Function}(
    "start" =>
        () -> """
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
""",
    "edits" =>
        () -> "# Edits\n\nEach edit is an object with \"op\". A list is applied in order, all or none.\n\n" *
              join(
                  ("- **$(q.op)**" * (isempty(q.needs) ? "" : " " * join(q.needs, ", ")) *
                   (isempty(q.optional) ? "" :
                    " (optional: " * join(q.optional, ", ") * ")") * ". " * q.doc
                  for q in EDITS),
                  "\n") * "\n",
    "checks" =>
        () -> """
# Checks and experiments

An experiment is an object with "checks" and, if wanted, scenarios. Store it in the model with the edit
{"op": "checks", "set": {...}}, keep it in a file NAME.od-exp.json, or pass it to verify.

Each check has "id", "kind" and the fields of its kind. Optional in all: "from" and "to" (a time window in s),
"unit" (converted to the signal's unit, so 3000 rpm and 314.2 rad/s are the same demand), "title".
"signal" is block.port or a formula of signals such as "abs(ref.y - motor.w)" or "bat.v*bat.i". Inside a subsystem write
subsystem/block.port, and for what a subsystem puts out subsystem.output: "drive2/to_v.y - line.y", "abs(span1.T - 150)".
With spaces around it a slash always divides: "span1.T / span2.T".

""" *
              join(
                  ("- **$(q.kind)**: $(q.doc)" * (isempty(q.needs) ? "" :
                    " Fields: $(join(q.needs, ", "))" *
                    (isempty(q.optional) ? "." : "; optional $(join(q.optional, ", "))."))
                  for q in CHECKKINDS),
                  "\n") *
              """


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
""",
    "search" =>
        () -> """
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
""",
    "blocks" =>
        () -> "# Blocks\n\n" *
              join(
                  ("**$c**\n" * join(
                       ("- $(dd.type): $(dd.title). $(first(split(dd.doc, ". ")))"
                       for dd in sort!([dd for dd in values(REGISTRY) if dd.category == c]; by = dd -> dd.type)),
                       "\n")
                  for c in sort!(unique(dd.category for dd in values(REGISTRY)))),
                  "\n\n") * "\n",
    "data" =>
        () -> """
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
""",
    "machines" =>
        () -> """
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
""",
    "library" =>
        () -> """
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
""",
    "energy" =>
        () -> """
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
""",
    "shell" =>
        () -> """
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
""",
    "units" =>
        () -> "# Units\n\nA plain number is in the unit the block declares. {\"value\": 20, \"unit\": \"ms\"} is converted. Wires between different units of the same quantity need a control.convert block; different quantities are refused.\n\n" *
              join(
                  ("- $(isempty(d) ? "plain numbers" : d): $(join(sort!([k for (k, v) in UNIT_TABLE if v[1] == d && !isempty(k)]), ", "))"
                  for d in sort!(unique(first.(values(UNIT_TABLE))))),
                  "\n") * "\n",
    "studio" =>
        () -> """
# Working with a person in the editor

Someone using OpenDynamics Studio can invite you with Agent › Invite an agent. Then "studio" is a model name: read_model, simulate, verify, sweep, find_limits, tune and fit work on the diagram as it is on their screen.

You cannot change it directly. propose_change offers edits with a reason. The person sees the change on the diagram with the checks before and after, and accepts all of it, part of it or none. Ask proposal_status for the decision and their note.

- Read the model first and pass its revision as base_revision. If they changed something else meanwhile, both changes are combined. If you both changed the same thing, the proposal is refused and you are told what clashed.
- Propose one thing at a time, with the measured improvement in the intent.
- Changes to the checks themselves are always pointed out to the person.
""",
    "limits" =>
        () -> """
# What this does not do

- The blocks drive., ac. and microgrid. are averaged: no switching ripple, balanced networks in rotating coordinates, no single-phase faults or harmonics. The blocks of the topic "library" know every pulse and every phase. No code generation, no import of Simulink files.
- Checks show that the stated equations meet the stated demands. They do not show that the equations describe a real machine.
- phase_margin and gain_margin need a continuous model. stable also works for sampled models.
- The energy-dispatch level has no dynamics: do not judge voltages or currents with it.
- Files outside the workspace cannot be read. Nothing here uses the network.
- An equilibrium that exists need not be stable. Ask for stability with a "stable" check instead of deriving it by hand; a sweep over the parameter shows where it is lost.
""")
function guidetext(topic)
    haskey(GUIDE, topic) ? Base.invokelatest(GUIDE[topic]) :
    fail("unknown-topic", "There is no topic \"$topic\".";
        hint = "Topics: $(join(sort!(collect(keys(GUIDE))), ", ")).")
end
"All topics as one document, checked in as docs/agents.md."
function guidedocument()
    "<!-- Written by `opendynamics guide --all`. Change src/guide.jl instead. -->\n" * join(
        (guidetext(t)
        for t in ("start", "edits", "checks", "search", "data", "energy",
            "machines", "library", "shell", "studio", "units", "limits", "blocks")),
        "\n")
end
