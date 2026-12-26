# OpenDynamics Studio

Draw a control system or a microgrid as a block diagram, run it, and compare the results. Free and open source, solved in Julia, and usable offline.

Two toolboxes are included: **Control Systems** and **Microgrids & Energy Management**.

## Start

**From a package:** unpack it and double-click `opendynamics.cmd` on Windows, or run `./opendynamics` on Linux. Nothing else is needed.

**From this repository:** install [Julia 1.13](https://julialang.org/downloads/), then

```powershell
.\opendynamics.cmd
```

The first start downloads and compiles the Julia packages, which takes several minutes. Later starts take seconds. The editor opens in your browser; close the tab to finish.

## Learn

| | |
|---|---|
| [Lab 1](docs/labs/LAB1.md) | A first feedback loop, 20 minutes ([key](docs/labs/LAB1-KEY.md)) |
| [Lab 2](docs/labs/LAB2.md) | Sharing a load step between a battery and a supercapacitor, 35 minutes ([key](docs/labs/LAB2-KEY.md)) |
| [User guide](docs/GUIDE.md) | Editor, settings, data, command line and limits |
| [Adding blocks](docs/EXTENDING.md) | Write and install an extension |
| [Wind study](studies/awe/README.md) | Five ways to buffer a cyclic source, with the unfavourable results kept |

## Check

| | |
|---|---|
| [STATUS.md](STATUS.md) | What works, what does not, and how to reproduce it |
| [Acceptance matrix](docs/ACCEPTANCE.md) | Every required test with expected and measured values |
| [Benchmarks](benchmarks/README.md) | Timings, method and raw data, including matched Simulink runs |
| [Design decisions](docs/DECISIONS.md) | What was chosen and why |

MIT licence. Not affiliated with MathWorks; Simulink is their trademark.
