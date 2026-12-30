# Status

Version 0.2.0, 29 December 2026. Every measured value is in [docs/ACCEPTANCE.md](docs/ACCEPTANCE.md).

| Last run | Result | Revision |
|---|---|---|
| Engine, extended, predictive and stiff suites, on Windows, Linux and macOS | 1123 checks pass | c26ec4e |
| Editor unit tests, browser tests, agent client, on Windows and Linux | 22, 22 and 9 pass | c26ec4e |
| Offline package, built and tested on Windows and Linux | 20 of 20 checks pass on each, 441 and 430 MB to download | c26ec4e |

GitHub repeats [all of this](https://github.com/CesarPerdomoDiaz/OpenDynamics/actions/workflows/ci.yml) after every change. The logs of c26ec4e show 1126 checks, because the test runner then counted itself three times. The packages of [release 0.2.0](https://github.com/CesarPerdomoDiaz/OpenDynamics/releases/tag/v0.2.0) were tested after unpacking the published files.

## What works

| | |
|---|---|
| Draw, run, compare | Continuous, sampled and event-driven models, subsystems, linear analysis, extensions |
| Check | 20 kinds of demand, with numerical uncertainty, variations, worst case, and a test of the checks themselves |
| Explore | Sweeps over one or two values, the permitted range of a value, a search for values that pass every check, and fitting to measured data |
| Agents | MCP server and JSON command line. An invited agent proposes changes to the open diagram, and the person decides |
| Toolboxes | 107 blocks for control, circuits, electrical machines, three-phase networks, drives, vehicles and DC microgrids. 27 examples and 3 labs with keys |

## Run it

```powershell
.\opendynamics.cmd
```

## Test it

```powershell
julia --project=. test/runtests.jl
```

```powershell
julia --project=bridge test/runtests.jl predictive stiff
```

```powershell
julia --project=. test/runtests.jl extended
```

```powershell
cd studio; node e2e/all.mjs; node e2e/mcp.mjs
```

```powershell
julia packaging/build.jl
```

```powershell
cd studio; node e2e/package.mjs ../build/package/OpenDynamicsStudio-0.2.0-windows-x86_64
```

The groups of `test/runtests.jl` can run side by side, for example `test/runtests.jl control document`.

After changing a block, run `julia --project=bridge bridge/catalog.jl` and `npm run build` in `studio`. After changing the guide or a kind of check, run `opendynamics guide --all > docs/AGENTS.md` and `julia --project=. schema/build.jl`.

## Known limits

- **No advantage for agents has been shown.** In a [first study](studies/agents/README.md) with small tasks the same agent was right in 8 of 8 with plain Python and in 6 of 8 with OpenDynamics. In a [second one](studies/agents2/README.md) with large existing models it was right in 9 of 10 with Python and in 10 of 10 with OpenDynamics, which is no measurable difference. Python needed fewer tokens and, in most tasks, less time. More agent attempts of this kind are not recommended.
- **Platforms:** Linux and macOS have been tested only by GitHub's automatic runs, on x86-64 Linux and Apple's ARM processors. No person has used the program there. The editor is tested in Chrome only, and not on macOS. There is no package for macOS.
- **Validation:** results are checked against exact solutions and other solvers. Only the PV module is compared with published data. Nothing is compared with measurements of our own.
- **Classroom use:** no student or instructor has used it. The durations of the labs are estimates.
- **Fitting** has been tested on synthetic data only. Its intervals assume a right model and noise that is independent from one reading to the next. It does not work in dispatch mode.
- **Checks** cover the numerical solution, not the choice of equations. `stable` is a local statement about small disturbances. Margins need a continuous model.
- **Dynamic microgrid runs** take about 250 solver steps per simulated second. The implicit solver needs fewer steps but not less time. Use dispatch mode for long horizons.
- **Models:** averaged converters, no code generation, no import of Simulink or FMI models. Continuous delays are approximations.
- **Machines and networks:** balanced three-phase only. No saturation, iron loss, temperature, harmonics or single-phase faults. The default data are plausible values, not those of a product. The control methods are standard and have not been tried on hardware.
- **Vehicles:** straight-line motion without wheel slip. The drive cycles are written from the published corner points without the pauses for changing gear; their lengths agree with the published ones within 0.05 km.
- **Large circuits** compile slowly: see the scaling table in the [benchmarks](benchmarks/README.md).
- **Licences:** one small dependency, PureKLU, is LGPL. Its source is in the package. `THIRD-PARTY.md` lists everything.

## Next

An open electrical library, in eight stages: see the [roadmap](docs/ROADMAP.md). First comes the circuit solver for switches, diodes and nonlinear parts. A [study](studies/switching/README.md) has shown that the method works; it is not in the program yet.

These need other people:

1. Let one instructor and a few students do Lab 3 without help, and watch.
2. Let someone who works on Linux or macOS use it for a day and report.
3. Test with people whether the diagram and its checks help them to find a wrong change made by an agent.
4. Compare the battery and supercapacitor models with measurements. The tool for it, *Fit to a measurement*, exists; the measurements do not.
