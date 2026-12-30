# The interface of the electrical library

How a block of `lib/ElectricalBlocks` (a working title) is written, so that OpenDynamics Studio and other simulators in Julia can use it. Written on 30 December 2026. Stage 1 of the [roadmap](002-roadmap.md) builds it and may refine it. Circuits as signal blocks, settings and text files exist; `powers` and `energies` do not yet.

## Why not our present block definition

Our blocks return Julia expressions that the compiler puts into one function. That is fast and shows every dependence, but only our engine understands it. Block-diagram simulators share a smaller common ground: inputs, outputs, states, sample times and events, given by ordinary functions. The library is written for that ground. OpenDynamics Studio and every other simulator then need one adapter each, and no block is written twice.

A simulator needs no physical wires for this. There, a whole circuit is one block with inputs and outputs.

## Signal blocks

A signal block is an immutable structure that holds its settings. It defines only the functions it needs.

| Function | Purpose | Default |
|---|---|---|
| `inports(b)`, `outports(b)` | names, sizes and units of the signals | none |
| `feedthrough(b)` | for each input: does an output depend on it at once? | yes |
| `sample_time(b)` | continuous, or a period kept as an exact fraction | continuous |
| `initial_continuous(b)`, `initial_discrete(b)` | states at the start | none |
| `start!(x, z, b, u, t)` | states that depend on the first inputs | – |
| `outputs!(y, b, x, z, u, t)` | the outputs | – |
| `derivatives!(dx, b, x, z, u, t)` | rates of the continuous states | – |
| `update!(znext, b, x, z, u, t)` | next discrete state of a sampled block | unchanged |
| `condition_count(b)`, `conditions!(on, b, x, z, u, t)` | what the solver must watch | none |
| `event!(x, b, k, on, z, u, t)` | what changes when condition `k` changes | – |
| `largest_step(b)` | the longest step that sees every pulse | no limit |

Two more are optional. A simulator that does not know them loses comfort, not correctness:

| Function | Purpose |
|---|---|
| `next_edge(b, x, z, u, t)` | time of the next change, where a block knows it. The solver can stop there instead of searching |
| `powers(b)`, `energies(b)` | power in, power lost and energy stored, for the energy balance |

Rules:

1. The functions have no side effects and allocate no memory between events. The solver may call them often, go back and try again.
2. **All memory is in the states.** What only an event changes, such as the position of a switch, is a continuous state with rate zero. A run can then be saved, continued and repeated by any simulator. One number holds the position of 16 switches and diodes. More would fit, but a stiff solver may vary every state by some millionths of its value to find slopes, and rounding has to absorb that. A circuit keeps two more numbers, the largest voltage and current so far, because zero can only be judged against them.
3. An input that acts only through an event, such as a gate, has no feedthrough. A controller can then close the loop around a converter.
4. `outputs!` and `start!` never read an input without feedthrough, not even to multiply it by zero. A simulator may have nothing there yet, and may say so with an error.
5. A run may begin with a gate already on.
6. `event!` changes nothing when nothing has to change. A simulator may call it several times at the same instant.
7. Numbers keep their type where that costs nothing.

## Circuits

A block with terminals is described by parts: `terminals(b)` names its terminals, and `parts(b)` lists the circuit parts between them.

```julia
c = Circuit()
add!(c, "supply", VoltageSource())
add!(c, "valve", IdealSwitch())
add!(c, "freewheel", IdealDiode(0.7))
add!(c, "coil", Inductor(100e-6))
add!(c, "output", Capacitor(100e-6))
add!(c, "load", Resistor(4.0))
join!(c, "supply.p", "valve.a"); join!(c, "valve.b", "coil.a", "freewheel.cathode")
join!(c, "coil.b", "output.p", "load.p"); ground!(c, "supply.n", "freewheel.anode", "output.n", "load.n")

b = CircuitBlock(c; outputs = ("load.voltage", "coil.current"))      # a signal block like any other
```

The inputs of `b` are the values of its sources and its gates. In OpenDynamics Studio nobody writes this: the circuit is drawn, and the program collects the parts from the wires. A circuit can be saved as a text file that holds names and numbers, never code, so a circuit drawn in the Studio can be used as one block elsewhere.

Machines and converters have both forms: terminals for circuits, and a signal form with voltages as inputs and currents, torque and speed as outputs.

## Settings and names

- Every block lists its settings with name, kind, default, unit, help, and smallest and largest value. It can be built from their values and gives them back. Editors and file formats need nothing else.
- Every block has a title, a group, one sentence of help, the source of its equations and a symbol.
- No block uses a name that a simulator already gives to a block of its own, such as `Switch`, `Relay`, `PID` or `Compare`.
- SI units and radians inside. The unit stands in the help of a setting and in the description of a signal.

## Package

- `lib/ElectricalBlocks` has its own `Project.toml` and tests and depends on LinearAlgebra only. Anything more is an extension that loads on demand.
- It supports Julia 1.10 and later, although the Studio itself needs 1.13. The automatic tests run it on both.
- Its tests contain a minimal simulator of their own, so that a block is tested without the Studio and without any other program.
- The code follows the SciML style.

## What each side does

| Library | OpenDynamics Studio | Another simulator |
|---|---|---|
| equations, events, settings, help | physical wires, editor, checks, energy ledger, exact edges | its own editor, solvers and analysis |
| circuit to one block | draws circuits and three-phase, shaft and heat networks | uses finished circuits as blocks |

The 107 present blocks stay as they are. Those that a stage reworks move into the library.
