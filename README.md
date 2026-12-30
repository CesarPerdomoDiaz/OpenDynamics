![OpenDynamics Studio: draw machines, drives, microgrids and control systems, run them, check them](docs/images/banner.png)

[![Tests](https://github.com/CesarPerdomoDiaz/OpenDynamics/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/CesarPerdomoDiaz/OpenDynamics/actions/workflows/ci.yml)

**A free, open-source block-diagram simulator for electrical engineering, written in Julia, on its way to a complete electrical library.** Draw a system, run it, state what it must do, and have that checked. For people, and for AI agents working with them.

![An electric car on the urban drive cycle: diagram, settings, results and checks](docs/images/demo.gif)

## Where this is going: an open electrical library

Machines, power converters, grids and electronics in Julia, as broad as the commercial libraries engineers use today, with equations anyone can read and change. We measure ourselves against the block list of one of them, Simscape Electrical.

<!-- coverage:summary -->
**30 of its 435 blocks are covered today.** We have 69 more in a simpler form, and 66 can be put together from existing blocks.
<!-- /coverage:summary -->

[![Bars for each area, divided into covered, partly, buildable and missing](docs/images/coverage.svg)](docs/ELECTRICAL_COVERAGE.md)

| Stage | What it brings | |
|:-:|---|---|
| 1 | Circuits with switches, diodes and nonlinear parts | **next** |
| 2 | Pulse generators, transforms, filters and measurements | |
| 3 | Power electronics: converters, thyristors, relays, batteries and solar cells in a circuit | |
| 4 | Three phases one by one: faults, unbalance, harmonics, rectifiers and inverters | |
| 5 | Machines and drives: saturation, brushless DC, stepper and switched reluctance machines | |
| 6 | Power stations and grids: exciters, governors, load flow and long lines | |
| 7 | Heat, magnetism and motion | |
| 8 | Electronics: transistors, amplifiers and logic | |

The [roadmap](docs/ROADMAP.md) gives every block its stage and says how each is checked. For stage 1, a [study](studies/switching/README.md) has already shown that the method works. Would you like to take a few blocks? See [Contributing](CONTRIBUTING.md).

## What you can use today: three toolboxes

<table>
<tr>
<td width="58%"><img src="docs/images/drives.png" alt="Battery, inverter, permanent-magnet motor, gear and car, with the speed of the car below"></td>
<td><h3>⚡ Machines, Drives &amp; Electric Vehicles</h3>
<ul>
<li>Induction, wound-rotor, synchronous, permanent-magnet, reluctance and DC machines</li>
<li>Three-phase grid, lines, transformers, loads and capacitor banks</li>
<li>Inverters, field-oriented control and field weakening</li>
<li>Battery, gear, car, driver and European drive cycles</li>
</ul></td>
</tr>
<tr>
<td><img src="docs/images/microgrid.png" alt="A solar array, a village, a battery and a generator set on a DC bus, with their power over a day below"></td>
<td><h3>🔋 Microgrids &amp; Energy Management</h3>
<ul>
<li>Solar arrays, generators, loads and grid connections</li>
<li>Batteries and supercapacitors</li>
<li>Rule-based and predictive energy management</li>
<li>From bus voltages over seconds to energy over days</li>
</ul></td>
</tr>
<tr>
<td><img src="docs/images/control.png" alt="A sampled controller drives a motor, with the speed and its reference below"></td>
<td><h3>🎛️ Control Systems</h3>
<ul>
<li>Continuous, sampled and event-driven models</li>
<li>PID, state feedback, observers and transfer functions</li>
<li>Linear analysis and stability margins</li>
<li>Electrical circuits with resistors, inductors and capacitors</li>
</ul></td>
</tr>
</table>

## All 107 blocks

![Every block with its symbol, sorted by toolbox](docs/images/blocks.png)

Something missing? [Add your own blocks](docs/EXTENDING.md) as a Julia package.

## More than running a model

| | |
|---|---|
| ✅ **Check** | 20 kinds of demand, from overshoot to energy balance, with numerical uncertainty and variations |
| 🔍 **Explore** | Sweep values, find the permitted range, search for values that pass every check, fit to measured data |
| 📈 **Analyse** | Linear models, stability, margins and an energy balance |
| 🧾 **Reuse** | Models are readable files. Export a run as a Julia script, or work from the command line |
| 🤖 **Work with an agent** | An AI agent can propose a change. You see it on the diagram, with the checks before and after, and decide |

![An agent has proposed a change. The new blocks are outlined, and the person accepts or rejects it.](docs/images/review.png)

## Start

**Download, unpack, start.** Nothing to install, no Julia needed, works offline. This is an early test version.

| | Download | Start |
|---|---|---|
| **Windows** | [Package for Windows, 439 MB](https://github.com/CesarPerdomoDiaz/OpenDynamics/releases/download/v0.2.0/OpenDynamicsStudio-0.2.0-windows-x86_64.zip) | Unpack it, then double-click `opendynamics.cmd`. Windows may warn that the publisher is unknown |
| **Linux** | [Package for Linux, 430 MB](https://github.com/CesarPerdomoDiaz/OpenDynamics/releases/download/v0.2.0/OpenDynamicsStudio-0.2.0-linux-x86_64.tar.gz) | `tar -xf` the file, then run `./opendynamics` in the folder |

The editor opens in your browser; choose **File › Examples…** to begin. [Release notes and checksums](https://github.com/CesarPerdomoDiaz/OpenDynamics/releases/tag/v0.2.0)

**From the code**, also on macOS: install [Julia 1.13](https://julialang.org/downloads/), then

```
git clone https://github.com/CesarPerdomoDiaz/OpenDynamics.git
cd OpenDynamics
```

and run `.\opendynamics.cmd` on Windows or `./opendynamics` on Linux and macOS. The first start downloads and compiles the Julia packages, which takes several minutes. Later starts take seconds.

The engine is tested automatically on Windows, Linux and macOS, and the editor in Chrome on Windows and Linux. Nobody has used it by hand on Linux or macOS yet, so please [report](https://github.com/CesarPerdomoDiaz/OpenDynamics/issues) what you find.

## Try these examples

| Example | What you see |
|---|---|
| [Electric car on the urban cycle](examples/vehicle/electric-car.od.json) | How much energy braking brings back |
| [Full acceleration](examples/vehicle/traction-motor.od.json) | Field weakening once the voltage runs out |
| [Wind turbine with an induction generator](examples/machines/wind-generator.od.json) | Changing wind on a three-phase grid |
| [Voltage dip](examples/machines/voltage-dip.od.json) | Whether a synchronous generator stays in step |
| [A day on an island](examples/microgrid/island-day.od.json) | Sun, battery and generator supply a village |
| [Motor speed control](examples/control/motor-speed.od.json) | A sampled controller with a voltage limit |

There are 27 examples and three labs with answers: a [first feedback loop](docs/labs/LAB1.md), [battery and supercapacitor](docs/labs/LAB2.md) and [motor control to a specification](docs/labs/LAB3.md).

## How far you can trust it

This is version 0.2, a young project.

- **Checked:** 1,123 automatic checks of the engine pass on Windows, Linux and macOS. Among other things they compare it with exact solutions, textbook circuits and separately written models. [All values](docs/ACCEPTANCE.md)
- **Not yet checked:** nothing has been compared with our own measurements or tried on hardware. The default machine data are plausible values, not those of a product.
- **Not modelled yet:** switching ripple, magnetic saturation, iron loss, harmonics and unbalanced faults. They belong to stages 3 to 5 of the [roadmap](docs/ROADMAP.md).

[STATUS.md](STATUS.md) lists what works, what does not, and how to reproduce every result.

## Read more

[User guide](docs/GUIDE.md) · [Roadmap](docs/ROADMAP.md) · [For agents and scripts](docs/AGENTS.md) · [Adding blocks](docs/EXTENDING.md) · [Design decisions](docs/DECISIONS.md) · [Benchmarks](benchmarks/README.md) · [Wind study](studies/awe/README.md) · Agent studies [1](studies/agents/README.md) and [2](studies/agents2/README.md)

## Authors

Made by [CesarPerdomoDiaz](https://github.com/CesarPerdomoDiaz) with **Claude**, Anthropic's AI assistant, as co-author. Claude wrote much of the code, tests and documents under a person's direction, so check results yourself before you rely on them.

Ideas, bug reports and contributions are welcome: see [Contributing](CONTRIBUTING.md).

[MIT licence](LICENSE). The licences of the software and fonts in the built editor are in [licenses.txt](studio/dist/licenses.txt). Not affiliated with MathWorks; Simulink is their registered trademark.
