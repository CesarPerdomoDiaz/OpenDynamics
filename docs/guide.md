# User guide

A model is a block diagram. Each block does one thing, such as adding two signals or turning a voltage into a current, and wires join them. From the finished diagram you can run a simulation, state what the model must do and have that checked, look for better values, and study stability.

You can draw in the editor, write Julia, or work from the command line. All three use the same files, so you can change between them at any time.

If you are new, build the model of the first chapter. After that, each chapter stands on its own.

| Chapter | What it covers |
|---|---|
| [Getting started](guide/gettingStarted.md) | Your first feedback loop, in the editor and in code |
| [The editor](guide/editor.md) | Drawing, keys, comparing runs, files |
| [Building models](guide/models.md) | Machines, three-phase networks, vehicles, your own data |
| [The electrical library](guide/electricalLibrary.md) | Circuits with switches and three phases, pulses, measurements, machine control, exciters |
| [Running simulations](guide/simulation.md) | Solvers and settings, Julia, the command line |
| [Checking and exploring](guide/checks.md) | Demands on a model, sweeps, limits, tuning, fitting to a measurement |
| [Working with an agent](guide/agents.md) | An agent that proposes changes to your open diagram |
| [New blocks](guide/newBlocks.md) | Your own blocks as a Julia package |
| [Development](guide/development.md) | Working on the program itself: folders, tests, conventions |

The [block reference](blocks.md) lists the terminals and settings of every block. The [guide for agents and scripts](agents.md) describes the command line and all operations in full. For installation, see the [README](../README.md#install).

## Examples

The editor lists them under *File › Examples…*. The [list of examples](../examples/README.md) says what each one shows. Three [labs](../examples/labs/LAB1.md) come with answers.

## What it does not do

- No code generation for hardware, no import of Simulink files, and no hydraulic, thermal or multibody parts.
- The older converters and drives are averaged and show no switching ripple. The [electrical library](guide/electricalLibrary.md) has circuits with real switches. It grows by the stages of the [roadmap](design/002-roadmap.md).
- The older three-phase networks (blue wires) are balanced: no single-phase faults, no harmonics, no zero sequence. Machines have no saturation, iron loss or temperature.
- Vehicles move straight ahead on wheels that do not slip. The drive cycles leave out the pauses for changing gear, so they are not for certification.
- Results are checked against exact solutions and other solvers, not against measurements. The one exception is the PV module model, which is compared with a published data sheet.
- The transport delay of a continuous model is an approximation. The discrete delay is exact.
