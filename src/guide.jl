# The guide for agents and scripts. The reference parts are written from the same tables that the program uses.

const GUIDE = Dict{String,Function}(
"start" => () -> """
# OpenDynamics for agents

You build and judge dynamic models as block diagrams. Work in this order.

1. find_blocks: search ("sampled pid", "battery"), then describe the type you want.
2. edit_model: build the whole model in one call. Give every block a short permanent id.
3. State what the model must do as checks, before looking at results. Take the numbers from the task.
4. verify. "passed" means that the margin exceeds the numerical uncertainty in every scenario.
5. If a check fails: explain_check, or simulate the counterexample and read_signal around its time.
6. check_strength once the checks pass. It makes typical mistakes in your model and lists those your checks miss. Add checks for the ones that matter to the task.
7. Report what was verified, in which scenarios, and what was not.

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

Rules that save time
- Signals and parameters are written block.port and block.parameter. Inside a subsystem: sub/block.port.
- An input takes one wire. Use a Sum block to add signals.
- A loop without any dynamics in it is refused. Put the real delay or lag of the system there; none is inserted for you.
- Never make a check pass by loosening it. If the demand itself is wrong or impossible, say so and show the numbers.
- "inconclusive" is not "passed". "invalid" means nothing was shown.
- Results belong to one revision of the model. Verify again after every change.
""",
"edits" => () -> "# Edits\n\nEach edit is an object with \"op\". A list is applied in order, all or none.\n\n" * join(("- **$(q.op)**" * (isempty(q.needs) ? "" : " " * join(q.needs, ", ")) * (isempty(q.optional) ? "" : " (optional: " * join(q.optional, ", ") * ")") * ". " * q.doc for q in EDITS), "\n") * "\n",
"checks" => () -> """
# Checks and experiments

An experiment is an object with "checks" and, if wanted, scenarios. Store it in the model with the edit
{"op": "checks", "set": {...}}, keep it in a file NAME.od-exp.json, or pass it to verify.

Each check has "id", "kind" and the fields of its kind. Optional in all: "from" and "to" (a time window in s),
"unit" (converted to the signal's unit, so 3000 rpm and 314.2 rad/s are the same demand), "title".
"signal" is block.port or a formula of signals such as "abs(ref.y - motor.w)" or "bat.v*bat.i".

""" * join(("- **$(q.kind)**: $(q.doc)" * (isempty(q.needs) ? "" : " Fields: $(join(q.needs, ", "))" * (isempty(q.optional) ? "." : "; optional $(join(q.optional, ", ")).")) for q in CHECKKINDS), "\n") * """


Other parts of an experiment
- "run": run settings used for every scenario, for example {"tStop": 20}.
- "scenarios": [{"id": "heavy", "set": {"motor.J": 0.02}}, ...]. All checks must hold in all of them. Without it there is one, "nominal".
- "vary": {"motor.R": {"relative": 0.2}, "load.final": {"min": 0, "max": 0.1}} adds the corners of these ranges around each scenario, and "samples": 50 adds random points. "seed" makes them repeatable.
- "tunable": {"pi.Kp": [0.01, 10]}: the only parameters tune may change. verify refuses values outside.
- "objective": {"minimize": "settle"}: which check tune makes best while all pass.
- "protected": blocks that must stay as they were. Written by the instructor's tools, not by hand.

Choosing checks that mean something
- Give a lower and an upper bound where both matter. A limit far from the real value shows nothing.
- Check the disturbance response, not only the first step: a window from just before the load step to the end.
- Check the effort (current, voltage, power), not only the output.
- For models with energy flows add energy_balance, and compare designs at equal final stored energy.
""",
"blocks" => () -> "# Blocks\n\n" * join(("**$c**\n" * join(("- $(dd.type): $(dd.title). $(first(split(dd.doc, ". ")))" for dd in sort!([dd for dd in values(REGISTRY) if dd.category == c]; by=dd -> dd.type)), "\n") for c in sort!(unique(dd.category for dd in values(REGISTRY)))), "\n\n") * "\n",
"units" => () -> "# Units\n\nA plain number is in the unit the block declares. {\"value\": 20, \"unit\": \"ms\"} is converted. Wires between different units of the same quantity need a control.convert block; different quantities are refused.\n\n" *
    join(("- $(isempty(d) ? "plain numbers" : d): $(join(sort!([k for (k, v) in UNIT_TABLE if v[1] == d && !isempty(k)]), ", "))" for d in sort!(unique(first.(values(UNIT_TABLE))))), "\n") * "\n",
"studio" => () -> """
# Working with a person in the editor

Someone using OpenDynamics Studio can invite you with Agent › Invite an agent. Then "studio" is a model name: read_model, simulate, verify, sweep and tune work on the diagram as it is on their screen.

You cannot change it directly. propose_change offers edits with a reason. The person sees the change on the diagram with the checks before and after, and accepts all of it, part of it or none. Ask proposal_status for the decision and their note.

- Read the model first and pass its revision as base_revision. If they changed something else meanwhile, both changes are combined. If you both changed the same thing, the proposal is refused and you are told what clashed.
- Propose one thing at a time, with the measured improvement in the intent.
- Changes to the checks themselves are always pointed out to the person.
""",
"limits" => () -> """
# What this does not do

- Converters are averaged; there is no switching ripple. No three-phase networks, no code generation, no import of Simulink files.
- Checks show that the stated equations meet the stated demands. They do not show that the equations describe a real machine.
- phase_margin and gain_margin need a continuous model. stable also works for sampled models.
- The energy-dispatch level has no dynamics: do not judge voltages or currents with it.
- Files outside the workspace cannot be read. Nothing here uses the network.
""")
guidetext(topic) = haskey(GUIDE, topic) ? Base.invokelatest(GUIDE[topic]) : fail("unknown-topic", "There is no topic \"$topic\"."; hint="Topics: $(join(sort!(collect(keys(GUIDE))), ", ")).")
"All topics as one document, checked in as docs/AGENTS.md."
guidedocument() = "<!-- Written by `opendynamics guide --all`. Change src/guide.jl instead. -->\n" * join((guidetext(t) for t in ("start", "edits", "checks", "studio", "units", "limits", "blocks")), "\n")
