# Status

Version 0.2.0, 27 December 2026. Every measured value is in [docs/ACCEPTANCE.md](docs/ACCEPTANCE.md).

| Last run | Result | Revision |
|---|---|---|
| Engine, extended, predictive and stiff suites | 833 checks pass | 99defc6, with the corrected test runner |
| Editor unit tests, browser tests, agent client | 21, 16 and 9 pass | 99defc6 |
| Offline package, built and tested | 18 of 18 checks pass, 438 MB to download | 99defc6 |

Later commits change documents, benchmark results, the acceptance report and the test runner only.

## What works

| | |
|---|---|
| Draw, run, compare | Continuous, sampled and event-driven models, subsystems, linear analysis, extensions |
| Check | 19 kinds of demand, with numerical uncertainty, variations, worst case, and a test of the checks themselves |
| Explore | Sweeps over one or two values, and a search for values that pass every check |
| Agents | MCP server and JSON command line. An invited agent proposes changes to the open diagram, and the person decides |
| Toolboxes | 80 blocks for control, electrical circuits and DC microgrids. 20 examples and 3 labs with keys |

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

- **No advantage for agents has been shown.** In a [pilot of 16 attempts](studies/agents/README.md) the same agent solved 8 of 8 tasks with plain Python and 6 of 8 with OpenDynamics, with more tokens and time. The faults it met are fixed. The pilot must be repeated with harder tasks before anything is claimed.
- **Platforms:** tested on one Windows 11 computer, in Chrome only. Linux and macOS are untested: the launcher runs in a POSIX shell on Windows, and nothing more is known. The CI configuration has never run.
- **Validation:** results are checked against exact solutions and other solvers. Only the PV module is compared with published data. Nothing is compared with measurements of our own.
- **Classroom use:** no student or instructor has used it. The durations of the labs are estimates.
- **Checks** cover the numerical solution, not the choice of equations. `stable` is a local statement about small disturbances. Margins need a continuous model.
- **Dynamic microgrid runs** take about 250 solver steps per simulated second. The implicit solver needs fewer steps but not less time. Use dispatch mode for long horizons.
- **Models:** averaged converters, no three-phase networks, no index reduction, no code generation, no import of Simulink or FMI models. Continuous delays are approximations.
- **Large circuits** compile slowly: see the scaling table in the [benchmarks](benchmarks/README.md).
- **Licences:** one small dependency, PureKLU, is LGPL. Its source is in the package. `THIRD-PARTY.md` lists everything.

## Next

1. Let one instructor and a few students do Lab 3 without help, and watch. Everything else depends on what they need.
2. Build and test the package on Linux: `julia packaging/build.jl`, then `node e2e/package.mjs`.
3. Repeat the agent study with tasks written by someone else: large existing models, changes that must not break anything, and review by people.
4. Compare the battery and supercapacitor models with measurements.
