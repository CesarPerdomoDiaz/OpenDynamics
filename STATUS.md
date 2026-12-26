# Status

Version 0.1.0, last updated 26 December 2026. Every measured value is in [docs/ACCEPTANCE.md](docs/ACCEPTANCE.md).

| Last run | Revision | Changed since then |
|---|---|---|
| Engine, extended, predictive and stiff suites | 41ec965 | Editor, benchmarks and documents. No engine code |
| Browser tests | 760dc6b | Documents, report script and one file permission |
| Offline package, built and tested | f3fc904 | Documents, report script and one file permission |
| Editor unit tests and type check | 5fecd09 | Documents and report script |

## Milestones

| | | |
|---|---|---|
| M0–M3 | First loop, sampled control, subsystems, analysis, extensions | Complete on Windows |
| M4–M5 | Energy dispatch, averaged microgrid, predictive policies, wind study | Complete on Windows |
| M6 | Labs, recovery, benchmarks, offline package | Complete on Windows. **Linux is not tested**, so the gate is open |
| M7 | Release candidate | Package, licence list, migration and validation report exist. Open until Linux and macOS are tested |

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
cd studio; node e2e/all.mjs
```

```powershell
julia packaging/build.jl
```

```powershell
cd studio; node e2e/package.mjs ../build/package/OpenDynamicsStudio-0.1.0-windows-x86_64
```

After changing a block, run `julia --project=bridge bridge/catalog.jl` and `npm run build` in `studio`.

## Known limits

- **Platforms:** tested on one Windows 11 computer, in Chrome only. The clean-install test uses an empty user profile on that same computer, not a second one. The CI configuration has never run.
- **Package size:** about 1.8 GB unpacked. Julia itself is 1.1 GB of it.
- **Validation:** all cases are synthetic. Nothing has been compared with measurements.
- **Classroom use:** the labs were checked for correct numbers, not tried with students. The 20 and 35 minutes are estimates.
- **Speed:** about 8 times slower than handwritten Julia of the same accuracy for small repeated runs.
- **Dynamic microgrid runs** take about 250 solver steps per simulated second, because the bus regulator is fast. Use dispatch mode for long horizons.
- **Models:** averaged converters only; no index reduction, no code generation for hardware, and no Simulink import.
- **Continuous PI and PID controllers** fade integration over 0.1 % of the limit range at saturation. Sampled ones switch exactly.
- **Licences:** one small dependency, PureKLU, is LGPL. Its source is in the package. `THIRD-PARTY.md` lists everything.

## Next

1. Build and test the package on Linux: `julia packaging/build.jl`, then `node e2e/package.mjs`.
2. Try both labs with students and time them.
3. Reduce the steps needed for the bus dynamics.
4. Offer parameter sweeps in the editor. The engine already runs them quickly from a script.
