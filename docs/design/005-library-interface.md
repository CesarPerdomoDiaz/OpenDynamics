# The interface of the electrical library

How a block of `lib/ElectricalBlocks` (a working title) is written, so that OpenDynamics Studio and other simulators in Julia can use it. Written on 30 December 2026. The code is in [`src/interface.jl`](../../lib/ElectricalBlocks/src/interface.jl), [`src/settings.jl`](../../lib/ElectricalBlocks/src/settings.jl) and [`src/conventions.jl`](../../lib/ElectricalBlocks/src/conventions.jl). The block to copy from is the [pulse-width modulator](../../lib/ElectricalBlocks/src/signals/pulses.jl).

## Why not our present block definition

Our blocks return Julia expressions that the compiler puts into one function. That is fast and shows every dependence, but only our engine understands it. Block-diagram simulators share a smaller common ground: inputs, outputs, states, sample times and events, given by ordinary functions. The library is written for that ground. OpenDynamics Studio and every other simulator then need one adapter each, and no block is written twice.

A simulator needs no physical wires for this. There, a whole circuit is one block with inputs and outputs.

## Signal blocks

A signal block is an immutable structure that holds its settings. It defines only the functions it needs.

| Function | Purpose | Default |
|---|---|---|
| `inports(b)`, `outports(b)` | names, sizes and units of the signals | none |
| `feedthrough(b)` | for each input: does an output depend on it at once? | yes |
| `sample_time(b)` | `nothing` for a continuous block, or the period as an exact fraction of a second | continuous |
| `initial_continuous(b)`, `initial_discrete(b)` | states at the start. A sampled block has discrete states only | none |
| `start!(x, z, b, u, t)` | states that depend on the first inputs | – |
| `outputs!(y, b, x, z, u, t)` | the outputs | – |
| `derivatives!(dx, b, x, z, u, t)` | rates of the continuous states | – |
| `update!(znext, b, x, z, u, t)` | next discrete state of a sampled block | unchanged |
| `condition_count(b)`, `conditions!(on, b, x, z, u, t)` | what the solver must watch | none |
| `event!(x, b, k, on, z, u, t)` | what changes when condition `k` changes | – |
| `largest_step(b)` | the longest step that sees every pulse | no limit |

Three more are optional. A simulator that does not know them loses comfort, not correctness:

| Function | Purpose |
|---|---|
| `next_edge(b, x, z, u, t)` | time of the next change, where a block knows it. The solver can stop there instead of searching |
| `balance(b, x, z, u, t)` | power supplied through all ports, power lost, and energy stored, for the energy balance |
| `dependence(b)` | which output depends at once on which input. A circuit shows the current of a coil and the voltage of its supply. With `feedthrough` alone, a controller that reads the first and sets the second seems to close a loop. A simulator that knows the table asks such a block twice at the same instant |

Rules:

1. The functions have no side effects and allocate no memory between events. The solver may call them often, go back and try again.
2. **All memory is in the states.** What only an event changes, such as the position of a switch, is a continuous state with rate zero. A run can then be saved, continued and repeated by any simulator. Implicit solvers change every state a little to find its influence, so a state that counts something is rounded when it is read. For the same reason one number holds the position of at most 16 switches and diodes. A circuit keeps two more numbers for each of its pieces, the largest voltage and current so far, because zero can only be judged against them.
3. An input that acts only through an event, such as a gate, has no feedthrough. A controller can then close the loop around a converter. `outputs!` and `start!` do not read such an input at all, not even to multiply it by zero, because there may be nothing in it yet.
4. A run may begin with a gate already on. What holds at the start counts as handled, so a block that has something to do there watches a condition that begins to hold just after it: `t > z[1]`, with the start in `z[1]`.
5. A simulator calls `event!` once for each condition that changed, all at the same instant. A call for which nothing is left to do changes nothing. After it, another block may have changed an input at the same instant. The simulator then looks once more, and it calls only for a condition that differs from its last look. So a condition that merely says "something is due" can stay true unseen, and the block stands still for ever. The cure is one condition for each state of the block, or two that take turns after every event, as in a circuit.
6. **Edges known in advance are never searched for.** The time of the next edge follows from the states, and the condition is that it has come. It holds until the event has been handled, so no pulse is missed, however short it is and however long the steps are.
7. Numbers keep their type where that costs nothing. States that are no numbers are handed on and cause no error: an implicit solver asks such a question when a step has gone wrong, and then takes a shorter one.

`check(b)` tests these rules for any block.

A digital controller is shorter to write. A `SampledBlock` says what one sample does: `sample(b, z, u)` returns the next states and the outputs. The functions above follow from that, also the setting for the time a controller needs to calculate. The regulators of the [machine library](../../lib/ElectricalBlocks/src/machines/control.jl) are written this way.

## Conventions

- SI units and radians. A setting may ask for a frequency in hertz; its unit says so.
- Three phases are one port with [a, b, c]. The transforms keep amplitudes, so power is 3/2 (v_d i_d + v_q i_q) + 3 v₀ i₀. The d axis lies on phase a when the angle is zero, and q is a quarter turn ahead of d.
- Current and power count into a block. For a motor, torque and speed count in the same direction.
- The gates of a bridge are one port, upper valve before lower valve, phase by phase. On is 1, off is 0, and the limit is one half.

## Circuits

A block with terminals is described by parts: `terminals(b)` names its terminals, and `parts(b)` lists the circuit parts between them. Three phases are the terminals a, b and c, or a1, b1 and c1 where there are several sides. `join!(c, "grid.abc", "line.abc1")` joins them in one go, and `"line.acb1"` changes the order of two phases.

Not every terminal carries a current. `kinds(b)` says which are for heat, for a shaft, for motion in a line or for a magnetic flux, and only equal ones can be joined. The network knows no difference: speed and temperature are potentials like a voltage, torque and heat flow through parts like a current. An inertia is then a capacitor to node 0, the reference that stands still, a gear is an ideal transformer, and so is the ideal machine between a winding and its shaft. Dry friction and hard stops are diodes, with exact events.

Blocks that are made of many parts, such as converters, find help in [`src/assembly.jl`](../../lib/ElectricalBlocks/src/assembly.jl): lists of parts that grow, meters, valves with their diodes, and contacts that open at the next zero of their current.

```julia
c = Circuit()
place!(c, "supply", VoltageSource())
place!(c, "valve", IdealSwitch())
place!(c, "freewheel", IdealDiode(0.7))
place!(c, "coil", Inductor(100e-6))
place!(c, "output", Capacitor(100e-6))
place!(c, "load", Resistor(4.0))
join!(c, "supply.p", "valve.a"); join!(c, "valve.b", "coil.a", "freewheel.cathode")
join!(c, "coil.b", "output.p", "load.p"); ground!(c, "supply.n", "freewheel.anode", "output.n", "load.n")

b = CircuitBlock(c; outputs = ("load.voltage", "coil.current"))      # a signal block like any other
```

The inputs of `b` are the values of its sources and its gates, called `supply_voltage` and `valve_gate`. Names are plain words, so that every simulator can use them. What can be measured is listed by `measures(b)`; several parts under one name, such as the three phases, give one output with several values. A block may take several values through one input, such as the gates of a bridge; its parts count them one by one. In OpenDynamics Studio nobody writes this: the circuit is drawn, and the program collects the parts from the wires. A circuit can be saved as a text file that holds names and numbers, never code, so a circuit drawn in the Studio can be used as one block elsewhere.

### Blocks with a behaviour of their own

A fuse has a resistance, but it also collects heat and melts. A battery loses voltage with its charge. `behaviour(b)` gives what a block with terminals does beyond its parts: `nothing`, or a continuous signal block, written like any other.

```julia
struct HeatOfFuse <: SignalBlock              # state 1: integral of i², state 2: 1 while it is whole
    limit::Float64
end
inports(::HeatOfFuse) = [Port("current"; unit = "A")]
outports(::HeatOfFuse) = [Port("whole"), Port("heat"; unit = "A^2*s")]
# … and its states, rate and event

parts(b::Fuse) = [Circuits.switch("", 1, 2; gate = 1, r = b.resistance)]    # gate 1 is "whole"
behaviour(b::Fuse) = HeatOfFuse(b.limit)
```

Names join the two sides, and nothing else has to be said:

- An input of the behaviour with the name of something that the block **measures** reads that value, here `current`.
- Any other input of the behaviour comes **from outside**, such as the angle of a machine. The block need not list it in `inports` again.
- `parts` counts the inputs from outside first, then the outputs of the behaviour, element by element. A source or a gate can be driven by either.
- The outputs of the behaviour can be measured like voltages and currents: `outputs = "fuse.heat"`.

In a `CircuitBlock` the states of the behaviours follow those of the network, and their conditions follow the two of the valves. So a simulator sees nothing new. Three more rules hold:

1. **Order.** All behaviours are calculated in an order in which each finds what it needs. If two wait for each other at once, or one for itself, the circuit is refused with `:circle` and the names of the measured part and of the source. A value that comes from a capacitor or a coil waits for nobody. `feedthrough` of a behaviour therefore has to be as exact as that of any block.
2. **Events.** When something changes, first the behaviour gets its event, then the valves find their position, and this repeats until both rest. The fuse melts and the diode behind it takes over the current at the same instant. `start!` of a behaviour may use the time but no input, because nothing is known in the circuit yet.
3. **Energy.** In `balance` a behaviour counts what a source that it drives takes out of the circuit as supplied to it. A battery counts that power as supplied and its charge as stored. One that passes the power on to a shaft needs no balance, and the circuit then shows this power as given away.

### Parts with a law

A varistor, a junction or a resistor that a signal sets is a part with a law. `parts` lists it, `law` says what it does:

| `Circuits.law("", a, b; usual, over, signals)` | a part between two nodes |
|---|---|
| `law(b, k, v, s) -> (current, slope)` | current of part `k` at the voltage `v`, and its slope |
| `over = :current` | the other way round: `law` gets the current and gives the voltage |
| `signals = [2]` | numbers of inputs, whose values arrive as `s`. Outputs of the behaviour count on after the inputs from outside, as for sources |
| `usual` | a typical resistance. It has no influence on the result |

1. **It never falls.** With the voltage, the current rises or stays. Then there is exactly one answer for the whole circuit. What falls, such as an arc or a load with constant power, gets a state that sets a resistance, and the falling curve follows by itself.
2. **It is defined everywhere**, also for voltages that no real part survives. A solver tries such values on its way.
3. **It takes any kind of number**, because implicit solvers send numbers that carry derivatives.
4. **It has no memory.** What a part remembers is a state of its behaviour, such as the temperature of a lamp.

`Curve(x, y)` makes a law of measured points, and serves behaviours as well. `Circuits.voltage_function` and `Circuits.current_function` are sources whose value is a function of one or two voltages or currents elsewhere. They may stand in a loop, but nothing promises that such a loop has an answer.

How machines use this is worked out in [Machines in circuits](006-machines-in-circuits.md).

Machines and converters have both forms: terminals for circuits, and a signal form with voltages as inputs and currents, torque and speed as outputs.

## Grids

Studies of power stations and grids use phasors in per unit instead of circuits. One block, `GridNetwork`, holds all lines, transformers and loads, and each machine is a block of its own. A machine gives the network a port `rotor`, which depends on its states only, and gets a port `stator` back with its voltage and current. So there is no loop between them. `GridMachineMeter` finds from both what exciters read.

A load flow gives the operating point, and the blocks then start at rest. These functions stay in `ElectricalBlocks.Grids`, because their names are too general to be exported.

```julia
using ElectricalBlocks
using ElectricalBlocks: Grids

flow = Grids.load_flow(; buses = 3,
    #        from to  r     x     charging ratio shift
    lines = [1    2   0.01  0.1   0.02     1     0
             2    3   0.01  0.1   0.02     1     0],
    generators = [1 0.0 1.02      # bus, active power, voltage; the first one takes what is missing
                  3 0.6 1.01],
    loads = [2 1.0 0.3])          # bus, active and reactive power

machine = RoundRotorMachine(; Grids.terminal(flow, 2)...)      # generator 2, at bus 3
point = Grids.operating_point(machine)
exciter = Grids.at_rest(StaticExciter, point; gain = 150.0)
governor = Grids.at_rest(SteamGovernor, point)

# Generator 1 is a stiff bus. A short circuit of one phase at bus 2 lasts from 1.0 s to 1.1 s.
network = GridNetwork(flow, [nothing, machine];
    bus_faults = [2 1.0 1.1 0 0], bus_fault_kinds = ["one phase to ground"],
    zero_lines = [0.03 0.3 0.01; 0.03 0.3 0.01], sequence_machines = [0 0.2 0 0.1])
```

`load_flow` refuses a load flow without a solution and names the bus where most power is missing. `terminal(flow, k; rating)` says what generator `k` gives, on the rating of its machine. `operating_point` returns field voltage, power and terminal values, and `at_rest` hands on those that a type of block has as settings.

## Settings and names

- Every block lists its settings with name, kind, default, unit, help, and smallest and largest value. It can be built from their values, `PulseWidthModulator(frequency = 20e3)`, and gives them back. A wrong name or value is refused with a sentence that says what is allowed. Editors and file formats need nothing else.
- Every block has a title, a group, one or two sentences of help, the source of its equations and a symbol.
- The choices of a setting are words as they stand in a menu, such as "space vector" or "at zero". The names of settings, ports, measured values and symbols are plain words, joined by `_`.
- What a measured value counts, and in which direction, is said in its text, wherever the part it belongs to is not simply the one between the terminals.
- `blocks()` lists all blocks, library by library.
- No block uses a name that a simulator already gives to a block of its own, such as `Switch`, `Relay`, `PID` or `Compare`.
- SI units and radians inside. The unit stands in the help of a setting and in the description of a signal.

## Package

- `lib/ElectricalBlocks` has its own `Project.toml` and tests and depends on LinearAlgebra only. Anything more is an extension that loads on demand.
- It supports Julia 1.10 and later, although the Studio itself needs 1.13. The automatic tests run it on both.
- Each library has a folder in `src` and one in `test`: `signals`, `machines`, `grids`, `converters`, `threephase`, `heat`, `electronics`. They share only the base, so they can grow side by side. `Pkg.test(test_args = ["signals"])` tests one of them.
- `test/host.jl` is a small simulator that works as real ones do. Blocks are tested in it, without the Studio and without any other program.
- The code follows the SciML style.

## In OpenDynamics Studio

[`src/library.jl`](../../src/library.jl) is the adapter. `BridgeModulator` is there `library.bridge_modulator`, with the same settings, ports and texts. Three things are different, because the program works in another way:

- A wire names only a port, not whether it is an input or an output. An output that is called like an input of its block has the ending `_out`.
- A model file cannot hold infinity. A setting whose default is infinite shows 0, which means no limit.
- Two sampled blocks of different frequency need a *Rate Transition* between them, like all sampled blocks of the program.

Blocks with terminals become blocks with pins. [`src/drawn.jl`](../../src/drawn.jl) makes one `CircuitBlock` of each group of joined ones.

What happens at one instant, and in which order, is decision 30 in the [design decisions](001-decisions.md).

## What each side does

| Library | OpenDynamics Studio | Another simulator |
|---|---|---|
| equations, events, settings, help | physical wires, editor, checks, energy ledger, exact edges | its own editor, solvers and analysis |
| circuit to one block | draws circuits and three-phase, shaft and heat networks | uses finished circuits as blocks |

The 107 present blocks stay as they are. Those that a stage reworks move into the library.
