![OpenDynamics Studio: draw machines, drives, microgrids and control systems, run them, check them](docs/images/banner.png)

[![Tests](https://github.com/CesarPerdomoDiaz/OpenDynamics/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/CesarPerdomoDiaz/OpenDynamics/actions/workflows/ci.yml)
[![Julia 1.13](https://img.shields.io/badge/Julia-1.13-9558B2.svg)](https://julialang.org/downloads/)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-green.svg)](LICENSE)

OpenDynamics Studio is a free block-diagram simulator for electrical engineering, written in Julia. Draw machines, converters, batteries and controllers, run the model, state what it must do, and have that checked. Models can be built in the graphical editor, in Julia or from the command line, and they are saved as readable text files.

Today it covers power converters, machines and drives, electric vehicles, three-phase networks and power stations, DC microgrids, electronics, heat, motion and magnetism, and control. The goal is an open electrical library as broad as the commercial ones engineers use.

![An electric car on the urban drive cycle: diagram, settings, results and checks](docs/images/demo.gif)

## Capabilities

<table>
<tr>
<td width="58%"><img src="docs/images/drives.png" alt="Battery, inverter, permanent-magnet motor, gear and car, with the speed of the car below"></td>
<td><b>Machines, drives and electric vehicles.</b> Induction, synchronous, permanent-magnet, reluctance and DC machines. Three-phase grids, lines, transformers and loads. Inverters, field-oriented control and field weakening. Battery, gear, car and drive cycles.</td>
</tr>
<tr>
<td><img src="docs/images/pulsed-drive.png" alt="Speed controller, current controller, modulator, inverter and motor, with the rippled currents of the three phases below"></td>
<td><b>Power electronics, pulse by pulse.</b> Transistors, diodes and thyristors open and close at the exact instant. Converters, inverters and rectifiers, drawn valve by valve or as one block, with their modulators, controllers and measurements. Motors with a shaft, batteries, fuel cells and solar cells, amplifiers and logic, magnetic circuits, heat and friction.</td>
</tr>
<tr>
<td><img src="docs/images/grid-with-fault.png" alt="Grid, cable, transformer, breaker, meter and load, drawn with one thick wire for three phases, and the current of a phase that touches earth"></td>
<td><b>Networks, phase by phase.</b> Lines and cables, also long ones with travelling waves, transformers in every connection, breakers, and faults of one, two or three phases. All of this comes from the new <a href="docs/guide/electricalLibrary.md">electrical library</a>.</td>
</tr>
<tr>
<td><img src="docs/images/nine-bus-grid.png" alt="Three power stations and three loads at nine buses, with the voltage of each bus and the power of each line, and the speeds of the stations after a short circuit"></td>
<td><b>Power stations that swing against each other.</b> Grids with phasors: buses, lines, transformers, loads and machines with their exciters, governors and stabilisers. The load flow stands on the diagram and follows every change. Every run begins at rest, and faults and outages have their times.</td>
</tr>
<tr>
<td><img src="docs/images/microgrid.png" alt="A solar array, a village, a battery and a generator set on a DC bus, with their power over a day below"></td>
<td><b>Microgrids and energy management.</b> Solar arrays, generators, loads, batteries and supercapacitors on a DC bus. Supervision by rules or by optimal planning, from bus voltages over seconds to energy over days.</td>
</tr>
<tr>
<td><img src="docs/images/control.png" alt="A sampled controller drives a motor, with the speed and its reference below"></td>
<td><b>Control systems.</b> Continuous, sampled and event-driven models. PID, state feedback, observers and transfer functions. Linear models, stability margins and Bode data. Circuits of resistors, inductors and capacitors.</td>
</tr>
</table>

- **Checks.** 20 kinds of demand, from overshoot to energy balance, judged with their numerical uncertainty and over variations of the parameters.
- **Exploration.** Sweeps, the permitted range of a value, a search for values that pass every check, and fitting to measured data.
- **Exact events.** Sample times, limits and switches are located exactly. Direct loops are refused instead of being broken by a hidden delay.
- **Energy balance.** Flows, losses and storage of machines, drives, microgrids and circuits are integrated with the model and must add up. Circuits made only of the older parts are not part of it yet.
- **Agents.** A program that speaks MCP can read the open diagram and propose changes. The person sees each proposal on the diagram, with the checks before and after, and decides.

![A proposed change. The new blocks are outlined, and the person accepts or rejects it.](docs/images/review.png)

## Where it is going

The yardstick is the block list of Simscape Electrical, a commercial library.

<!-- coverage:summary -->
**360 of its 435 blocks are covered today.** We have 22 more in a simpler form, and 13 can be put together from existing blocks. Another 3 are finished in the library package and wait for their place in the program.
<!-- /coverage:summary -->

[![Bars for each area, divided into covered, partly, buildable and missing](docs/images/coverage.svg)](docs/design/003-coverage.md)

<!-- coverage:progress -->
| Stage |  | What it brings | Blocks | Covered | In a simpler form |
|:-:|---|---|--:|--:|--:|
| 1 | Circuit solver | Circuits with switches, diodes and nonlinear parts | 22 | 18 | 0 |
| 2 | Signals and control | Pulse generators, transforms, filters and measurements | 60 | 59 | 0 |
| 3 | Power electronics | Converters, thyristors, relays, batteries and solar cells in a circuit | 63 | 55 | 2 |
| 4 | Three-phase networks and converters | Three phases one by one: faults, unbalance, harmonics, rectifiers and inverters | 57 | 44 | 2 |
| 5 | Machines and drives | Saturation, brushless DC, stepper and switched reluctance machines, and their control | 63 | 52 | 10 |
| 6 | Power stations and grids | Exciters, governors, load flow and long lines | 49 | 43 | 5 |
| 7 | Heat, magnetism and motion | Heat sinks, magnetic circuits, gears and loads | 30 | 21 | 2 |
| 8 | Electronics | Transistors, amplifiers and logic | 60 | 38 | 1 |
<!-- /coverage:progress -->

The [roadmap](docs/design/002-roadmap.md) gives every block its stage and says how each is checked. A [study](docs/studies/switching/README.md) has shown that the method for stage 1 works. The library is a [package of its own](lib/ElectricalBlocks/README.md) with a [list of all blocks](lib/ElectricalBlocks/BLOCKS.md) and a [plain interface](docs/design/005-library-interface.md), so that other block-diagram simulators in Julia can use it too. All of its blocks work [in the program](docs/guide/electricalLibrary.md): controllers and measurements with signals, converters and networks as drawn circuits. Transistors, saturated cores and transformers come next.

## Install

**Download, unpack, start.** Nothing to install, no Julia needed, works offline.

| | Download | Start |
|---|---|---|
| **Windows** | [Package for Windows, 439 MB](https://github.com/CesarPerdomoDiaz/OpenDynamics/releases/download/v0.2.0/OpenDynamicsStudio-0.2.0-windows-x86_64.zip) | Unpack it, then double-click `opendynamics.cmd`. Windows may warn that the publisher is unknown |
| **Linux** | [Package for Linux, 430 MB](https://github.com/CesarPerdomoDiaz/OpenDynamics/releases/download/v0.2.0/OpenDynamicsStudio-0.2.0-linux-x86_64.tar.gz) | `tar -xf` the file, then run `./opendynamics` in the folder |

[Release notes and checksums](https://github.com/CesarPerdomoDiaz/OpenDynamics/releases/tag/v0.2.0)

**From the source**, also on macOS: install [Julia 1.13](https://julialang.org/downloads/), then

```
git clone https://github.com/CesarPerdomoDiaz/OpenDynamics.git
cd OpenDynamics
```

and run `.\bin\opendynamics.cmd` on Windows or `bin/opendynamics` on Linux and macOS. The first start downloads and compiles the Julia packages, which takes several minutes. Later starts take seconds.

## Getting started with the editor

The editor opens in your browser. Choose **File › Examples…**, open *Electric car on the urban cycle* and press **Run**. The car follows the drive cycle, and the plot shows its speed. Select a block to change its data on the right, tick **Keep** next to the run and run again to compare. **Energy** shows how much braking brings back to the battery.

There are 37 [examples](examples/README.md) and three [labs](examples/labs/LAB1.md) with answers. [Getting started](docs/guide/gettingStarted.md) builds a first model from an empty diagram.

## Getting started with scripts

Start Julia with `julia --project=.` in the project folder:

```julia
using OpenDynamics

m = loadmodel("examples/control/motor-speed.od.json")
setparam!(m, "pi.Kp", 0.5)

r = simulate(m)
r["motor.w"][end]        # the speed at the end, in rad/s

verify(m, m.extra["checks"])["status"]      # "passed": it meets the demands saved with the model
```

The same from a terminal: `bin/opendynamics verify examples/control/motor-speed.od.json`.

## Extending the library

- **Formulas.** An *Expression* block evaluates a formula such as `u1^2 + sin(u2)`.
- **Subsystems.** Group blocks into one with its own terminals.
- **New blocks.** A Julia package can add blocks with states, events and an energy balance. Nothing in the program has to change: see [New blocks](docs/guide/newBlocks.md).

## Block library

![Every block with its symbol, sorted by toolbox](docs/images/blocks.png)

The [block reference](docs/blocks.md) lists all blocks with their terminals and settings.

## Documentation

- [User guide](docs/guide.md): drawing, simulating, checking and exploring models
- [Examples](examples/README.md), [block reference](docs/blocks.md) and the [blocks of the electrical library](lib/ElectricalBlocks/BLOCKS.md)
- [Guide for agents and scripts](docs/agents.md): the command line and all operations
- Design notes: [decisions](docs/design/001-decisions.md), [roadmap](docs/design/002-roadmap.md), [interface of the library](docs/design/005-library-interface.md), [machines in circuits](docs/design/006-machines-in-circuits.md), [comparison with the yardstick](docs/design/003-coverage.md)
- [Test results](docs/validation.md), [speed measurements](test/benchmarks/README.md) and [studies](docs/studies/README.md)
- [Changelog](CHANGELOG.md)

## Status and limitations

OpenDynamics Studio is at an early stage, and names and settings may still change. Check results yourself before you rely on them.

- The machines, drives and three-phase blocks of the first version are averaged and balanced: no ripple, harmonics or faults of single phases, and no saturation, iron loss or temperature. The circuits of the electrical library know every pulse and every phase, but machines with buried magnets or without damping windings still have signals instead of terminals, and all of its parts are linear or ideal switches. Both kinds of networks cannot be joined yet.
- About 1,400 automatic checks of the program and 2,700 of the electrical library compare both with exact solutions, textbook circuits, separately written models and other open simulators, on Windows, Linux and macOS. Only the solar cells and the load flow are compared with published data, and nothing with our own measurements.
- The default machine data are plausible values, not those of a product. The control methods have not been tried on hardware.
- The editor is tested automatically in Chrome, on Windows and Linux. Nobody has used the program by hand on Linux or macOS yet, and there is no download for macOS.
- In two small [studies](docs/studies/README.md), agents did not solve modelling tasks better with this program than with plain Python.

## Contributing

Bug reports, questions and ideas are welcome as [issues](https://github.com/CesarPerdomoDiaz/OpenDynamics/issues). For a wrong result, attach the model file (`.od.json`) and say what you expected and why.

To take on blocks of the [roadmap](docs/design/002-roadmap.md), say in an issue which ones. Stages 2, 5 and 6 are worked on beside stage 1, because their first blocks need no circuit. Please open an issue before a large change to the program itself.

```
julia --project=. -e "using Pkg; Pkg.instantiate()"
julia --project=. test/runtests.jl
```

[Development](docs/guide/development.md) explains the folders, all tests and the conventions. The most important one: every new block is compared with a result obtained another way.

## Author and licence

OpenDynamics Studio is developed by [CesarPerdomoDiaz](https://github.com/CesarPerdomoDiaz) and released under the [MIT licence](LICENSE). The licences of the software and fonts in the built editor are in [licenses.txt](editor/dist/licenses.txt).

It is an independent project, not connected with MathWorks. Simulink and Simscape are trademarks of The MathWorks, Inc.
