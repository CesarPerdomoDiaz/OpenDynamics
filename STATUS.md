# Status

Version 0.2.0, 29 December 2026. Every measured value is in [docs/ACCEPTANCE.md](docs/ACCEPTANCE.md).

| Last run | Result | Revision |
|---|---|---|
| Engine, extended, predictive and stiff suites | 1128 checks pass | 182dbf0 |
| Editor unit tests, browser tests, agent client | 22, 22 and 9 pass | 182dbf0 |
| Offline package, built and tested | 20 of 20 checks pass, 442 MB to download | c04517d |

**The package is older than the program:** it has no machines, drives or vehicles and the previous editor layout. Build it again before giving it to anyone.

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
- **Platforms:** tested on one Windows 11 computer, in Chrome only. Linux and macOS are untested: the launcher runs in a POSIX shell on Windows, and nothing more is known. The CI configuration has never run.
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

1. Let one instructor and a few students do Lab 3 without help, and watch. Everything else depends on what they need.
2. Build and test the package on Linux: `julia packaging/build.jl`, then `node e2e/package.mjs`.
3. Test with people whether the diagram and its checks help them to find a wrong change made by an agent.
4. Compare the battery and supercapacitor models with measurements. The tool for it, *Fit to a measurement*, now exists; the measurements do not.
