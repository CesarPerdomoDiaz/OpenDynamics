# Acceptance matrix

Written by `packaging/acceptance.py` from the last test runs. The report was written at revision 5fecd09; [STATUS.md](../STATUS.md) says at which revision each suite ran. Requirements are those of section 8 of the [development plan](DEVELOPMENT_PLAN.md). Raw values are in [validation/evidence.json](validation/evidence.json).

All cases are synthetic. They show that the software solves the stated equations, not that a model matches a real machine.

## Suites

| Suite | Command | Result |
|---|---|---|
| engine | `julia --project=. test/runtests.jl` | pass, 341 of 341 checks |
| predictive | `julia --project=bridge test/runtests.jl predictive stiff` | pass, 30 of 30 checks |
| extended | `julia --project=. test/runtests.jl extended` | pass, 9 of 9 checks |
| browser | `node e2e/all.mjs` in `studio` | pass, 12 of 12 tests |
| clean install, Windows | `node e2e/package.mjs <folder>` in `studio` | pass, 16 of 16 checks |

## Required cases

| ID | Requirement | Check | Measured | Limit | |
|---|---|---|---:|---:|---|
| G01 | Build the first loop in the editor, undo, save, reopen, run in the command line and as exported Julia | browser: build the first loop on a blank canvas, compare gains, save, reopen and replay |  |  | pass |
| G02 | Invalid models are explained at the block before running | browser: invalid models are explained at the block and do not run |  |  | pass |
| G03 | Subsystems, extensions, migration, interrupted save, cancellation, crash | browser: cancelling a run keeps the earlier one, and only the newest result is shown |  |  | pass |
|  |  | browser: an engine crash loses no work and the next run succeeds |  |  | pass |
|  |  | browser: saving never destroys the last good file |  |  | pass |
|  |  | browser: grouping blocks into a subsystem keeps the response |  |  | pass |
|  |  | browser: a model that needs an extension says so, and works once it is installed |  |  | pass |
| C01 | First loop, y(t) = 2(1 − e^−3t)/3 | max ¦error¦ over 0–5 s | 1.92e-10 | 1e-06 | pass |
|  |  | ¦y(1) − 0.6334752877547574¦ | 1.03e-10 | 1e-06 | pass |
|  |  | fixed-step RK4, max ¦error¦ | 1.7e-09 | 1e-06 | pass |
|  |  | ¦RK4 convergence order − 4¦ | 0.181 | 0.35 | pass |
| C02 | Gain 4: final value 0.8, no rebuild | ¦final value − 0.8¦ | 1.11e-11 | 1e-06 | pass |
|  |  | second run starts at ¦y¦ | 0 | 0 | pass |
|  |  | ¦pole + 5¦ | 7.76e-12 | 1e-06 | pass |
| C03 | Sampled integrator, x[k] = 1 − 0.9^k | ¦x(1) − 0.6513215599¦ | 0 | 1e-08 | pass |
|  |  | max ¦u[k] − 0.9^k¦ | 2.78e-16 | 1e-08 | pass |
|  |  | tick count − 11 | 0 | 0 | pass |
| C04 | Two clocks, 51 and 21 ticks | ticks of 20 ms clock − 51 | 0 | 0 | pass |
|  |  | ticks of 50 ms clock − 21 | 0 | 0 | pass |
|  |  | shared instants − 11 | 0 | 0 | pass |
| C05 | Motor against a matrix exponential | relative error of ω(20 s) against 40 rad/s | 8.02e-11 | 1e-05 | pass |
|  |  | relative error of i(20 s) against 4 A | 1.48e-09 | 1e-05 | pass |
|  |  | max transient error against exp(At) | 1.04e-07 | 1e-05 | pass |
|  |  | energy ledger residual | 6.57e-12 | 1e-06 | pass |
| C06 | Saturating PI with anti-windup | max ¦u − expected¦ | 0 | 0 | pass |
|  |  | max ¦integral¦ | 0 | 0 | pass |
| C07 | Bode, LQR, uncontrollable case | ¦¦G(j1)¦ − 1/√2¦ | 1.11e-16 | 1e-08 | pass |
|  |  | ¦∠G(j1) + 45°¦ | 0 | 1e-06 | pass |
|  |  | max ¦K − [1, √3]¦ | 1.78e-15 | 1e-10 | pass |
|  |  | Riccati residual | 1.74e-15 | 1e-10 | pass |
| P01 | RC circuit | ¦v_C(1 s) − 0.6321205588¦ | 2.85e-11 | 1e-06 | pass |
|  |  | max node current imbalance (A) | 0 | 1e-12 | pass |
|  |  | max source–loop current imbalance (A) | 0 | 1e-12 | pass |
| P02 | Stiff solver | stiff response, largest error | 1.17e-10 | 1e-06 | pass |
| M01 | Store efficiencies | energy after charging, error [kWh] | 0 | 1e-08 | pass |
|  |  | final energy, error [kWh] | 0 | 1e-08 | pass |
|  |  | total losses, error [kWh] | 0 | 1e-08 | pass |
| M02 | Cumulative meter readings | energy after resampling, error [kWh] | 0 | 1e-12 | pass |
| M03 | Lossless wind cycle | net storage change, one load [J] | 0 | 0.01 | pass |
|  |  | net storage change, duplicated [J] | 0 | 0.01 | pass |
|  |  | net storage change, split unevenly [J] | 0 | 0.01 | pass |
| M04 | Shortage: import cap and unserved energy | import, error [kWh] | 0 | 1e-09 | pass |
|  |  | unserved, error [kWh] | 0 | 1e-09 | pass |
| M05 | Bus energy | bus voltage after 2000.0 W, error [V] | 5.68e-14 | 0.0001 | pass |
|  |  | bus voltage after -2000.0 W, error [V] | 0 | 0.0001 | pass |
| M06 | Supercapacitor cell | internal voltage, error [V] | 1.85e-13 | 1e-09 | pass |
|  |  | terminal voltage, error [V] | 1.85e-13 | 1e-09 | pass |
|  |  | stored energy change, error [J] | 9.02e-10 | 1e-06 | pass |
|  |  | loss, error [J] | 0 | 1e-06 | pass |
|  |  | delivered, error [J] | 4.55e-12 | 1e-06 | pass |
| M07 | Reversible drive, both directions | motoring at 100.0 rad/s, normalised residual | 2.09e-13 | 1e-06 | pass |
|  |  | motoring at -100.0 rad/s, normalised residual | 2.09e-13 | 1e-06 | pass |
|  |  | generating at 100.0 rad/s, normalised residual | 2.32e-13 | 1e-06 | pass |
|  |  | generating at -100.0 rad/s, normalised residual | 2.32e-13 | 1e-06 | pass |
|  |  | round-trip efficiency below | 0.626 | 0.765 | pass |
| M08 | Two-slot optimal dispatch | imports against [1, 0] kW, largest error [W] | 0 | 0.001 | pass |
|  |  | cost against 1, error | 0 | 1e-06 | pass |
|  |  | final energy [J] | 0 | 1 | pass |
| M09 | Ten dynamic cycles under refinement | ledger residual | 1.9e-13 | 0.0001 | pass |
|  |  | ledger residual, tighter | 7.71e-14 | 0.0001 | pass |
|  |  | bat.irms, relative change under refinement | 3.29e-10 | 0.005 | pass |
|  |  | sc.irms, relative change under refinement | 4.18e-10 | 0.005 | pass |
|  |  | bus.vmin, relative change under refinement | 4.3e-10 | 0.005 | pass |
|  |  | bus.vmax, relative change under refinement | 7.33e-10 | 0.005 | pass |
| levels | Dispatch and dynamic models agree where both apply | stored-energy change, dispatch against dynamic, relative to throughput | 8.37e-06 | 0.001 | pass |
| X01 | Random linear networks | 120 random networks, largest error | 7.39e-11 | 1e-06 | pass |
| X02 | Random direct loops are found | wrongly classified random diagrams | 0 | 0 | pass |
| X03 | 5,000 switches | relay: largest error of 5,000 switch times [s] | 3.65e-07 | 1e-06 | pass |
| X04 | Error follows the tolerance | error at the tightest tolerance | 2.2e-12 | 1e-09 | pass |
| X05 | Order of the fixed-step solver | RK4 order differs from 4 by | 0.0904 | 0.2 | pass |
| X06 | Runs end exactly at the stop time | end time differs from the stop time by [s] | 0 | 0 | pass |
|  |  | final state against the triangle wave | 5.36e-10 | 1e-09 | pass |
| FIX | Checked-in fixtures and exported scripts | models and scripts against recorded traces | 0 | 1e-08 | pass |

Checks of exact counts, messages and files (ticks, diagnostic codes, migration, atomic save) have no single number. They are part of the suites above.

## Clean install

An empty user profile, a folder name with spaces and accents, no Julia, Node or Git on the path, and all outside addresses blocked by a dead proxy.

| Check | Detail | |
|---|---|---|
| command line starts | 2.8 s  | pass |
| lab 1 runs headlessly | 3.1 s  | pass |
| nothing was compiled again |  | pass |
| editor opens | 2.0 s | pass |
| first result on screen | 3.9 s | pass |
| lab 1 final value 2/3 | 0.6666664627312215 | pass |
| headless result equals the editor | 0.6666664627312215 | pass |
| gain 4 without a rebuild | 0.7999999999888884 | pass |
| saved in the user folder | C:\Users\user\Desktop\OpenDynamics\build\clean install é/user/OpenDynamics/mi práctica 1. | pass |
| saved model runs headlessly | 3.2 s | pass |
| lab 2 battery peak 20.12 A | 20.116880635967807 | pass |
| lab 2 energy balance | 1.0682101193541852e-13 | pass |
| bundle exports and unpacks | lab2-solution.od-bundle  | pass |
| unpacked model is ready to run | ready to run | pass |
| optimiser works offline | {"count":96,"failed":0,"first":[{"exclusive":true,"objective":1.5504478947368423 | pass |
| no request left the computer |  | pass |

## Platforms

| Platform | Status |
|---|---|
| Windows 11, x86-64 | Tested as listed above |
| Linux | **Not tested.** Launcher and packaging script are written. The one Linux environment on the test computer belongs to other work and was left alone |
| macOS | **Not tested.** |
