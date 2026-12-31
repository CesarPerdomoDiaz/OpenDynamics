# Test results

Written by `docs/make_validation.py` from the last test runs on one computer, at revision a0d9386. GitHub repeats the tests [after every change](https://github.com/CesarPerdomoDiaz/OpenDynamics/actions/workflows/ci.yml). The requirements began as section 8 of the [first plan](design/004-first-plan.md). Raw values are in [validation/evidence.json](validation/evidence.json).

Except for the PV module (B06), all cases are synthetic. They show that the software solves the stated equations, not that a model matches a real machine.

## Suites

| Suite | Command | Result |
|---|---|---|
| engine | `julia --project=. test/runtests.jl` | pass, 5893 of 5893 checks |
| predictive | `julia --project=editor/server test/runtests.jl predictive stiff` | pass, 45 of 45 checks |
| extended | `julia --project=. test/runtests.jl extended` | pass, 11 of 11 checks |
| electrical | `julia --project=lib/ElectricalBlocks -e "using Pkg; Pkg.test()"` | pass, 3085 of 3085 checks |
| browser | `node test/all.mjs` in `editor` | pass, 32 of 32 tests |
| clean install, Windows | `node test/package.mjs <folder>` in `editor` | pass, 20 of 20 checks, run on 2026-12-30 |

## Required cases

| ID | Requirement | Check | Measured | Limit | |
|---|---|---|---:|---:|---|
| G01 | Build the first loop in the editor, undo, save, reopen, run in the command line and as exported Julia | browser: build the first loop on a blank canvas, compare gains, save, reopen and replay |  |  | pass |
| G02 | Invalid models are explained at the block before running | browser: invalid models are explained at the block and do not run |  |  | pass |
| G03 | Subsystems, extensions, migration, interrupted save, cancellation, crash | browser: cancelling a run keeps the earlier one, and only the newest result is shown |  |  | pass |
|  |  | browser: an engine crash loses no work and the next run succeeds |  |  | pass |
|  |  | browser: a diagram from last time is in view again |  |  | pass |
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
| M09 | Ten dynamic cycles under refinement | ledger residual | 1.34e-13 | 0.0001 | pass |
|  |  | ledger residual, tighter | 7.71e-14 | 0.0001 | pass |
|  |  | bat.irms, relative change under refinement | 3.3e-10 | 0.005 | pass |
|  |  | sc.irms, relative change under refinement | 4.12e-10 | 0.005 | pass |
|  |  | bus.vmin, relative change under refinement | 4.3e-10 | 0.005 | pass |
|  |  | bus.vmax, relative change under refinement | 7.33e-10 | 0.005 | pass |
| levels | Dispatch and dynamic models agree where both apply | stored-energy change, dispatch against dynamic, relative to throughput | 8.37e-06 | 0.001 | pass |
|  |  | state of charge, store, dispatch against dynamic | 1.36e-07 | 0.001 | pass |
|  |  | state of charge, battery, dispatch against dynamic | 8.01e-08 | 0.001 | pass |
| X01 | Random linear networks | 120 random networks, largest error | 7.39e-11 | 1e-06 | pass |
| X02 | Random direct loops are found | wrongly classified random diagrams | 0 | 0 | pass |
| X03 | 5,000 switches | relay: largest error of 5,000 switch times [s] | 3.65e-07 | 1e-06 | pass |
| X04 | Error follows the tolerance | error at the tightest tolerance | 2.2e-12 | 1e-09 | pass |
| X05 | Order of the fixed-step solver | RK4 order differs from 4 by | 0.0904 | 0.2 | pass |
| X06 | Runs end exactly at the stop time | end time differs from the stop time by [s] | 0 | 0 | pass |
|  |  | final state against the triangle wave | 5.36e-10 | 1e-09 | pass |
| X07 | Random demands judged against exact responses | wrong verdicts on random demands | 0 | 0 | pass |
| FIX | Checked-in fixtures and exported scripts | models and scripts against recorded traces | 0 | 1e-08 | pass |
| V01 | Checks measure what the solution does between plot samples | overshoot against exp(−πζ/√(1−ζ²)) [%] | 0.000236 | 0.001 | pass |
|  |  | time of the peak against π/ω_d [s] | 0.00356 | 0.02 | pass |
|  |  | rise time against ln(9)/3 [s] | 5.71e-06 | 0.0001 | pass |
|  |  | settling time against ln(50)/3 [s] | 3e-06 | 0.0001 | pass |
|  |  | peak of 1 + 3 sin(2πt) | 5.92e-07 | 0.002 | pass |
|  |  | its RMS value against √5.5 | 0.000631 | 0.001 | pass |
|  |  | its integral over 4 s | 2.45e-08 | 0.001 | pass |
|  |  | a formula: ¦y − 1¦ | 5.92e-07 | 0.002 | pass |
| V02 | The stated uncertainty covers the true error | cases where the uncertainty was too small | 0 | 0 | pass |
| V04 | Stability and margins, continuous and sampled | sampled loop: multiplier against e^−T − K(1 − e^−T) | 8.04e-12 | 1e-05 | pass |
|  |  | sampled PI and motor: multiplier against the exact map | 1.99e-12 | 1e-05 | pass |
|  |  | gain margin against 20 log(6/K) [dB] | 5.53e-12 | 1e-06 | pass |
|  |  | phase margin seen from g.y [°] | 3.8e-11 | 0.0001 | pass |
|  |  | phase margin seen from i.y [°] | 4.95e-11 | 0.0001 | pass |
|  |  | phase margin seen from e.y [°] | 3.8e-11 | 0.0001 | pass |
| V05 | Worst case over variations | value at the counterexample against (1 − e^−10)/2 | 8.02e-14 | 1e-08 | pass |
| V06 | Which parameter moves a value | sensitivity of y(4) to K against 0.05·K/(1+K)² | 1.4e-05 | 0.0002 | pass |
| V07 | Tuning finds a known optimum | tuned damping ratio against the exact optimum | 3.25e-05 | 0.005 | pass |
| V09 | Stability of a continuous PI loop | PI loop: slowest pole against (−3 + √5)/2 | 0 | 1e-06 | pass |
| V10 | Signals inside subsystems in checks and formulas | browser: formulas of signals inside subsystems, written by choosing |  |  | pass |
| V11 | How much a signal varies | first order from 3 to 4.5 s against 2(e^−3 − e^−4.5) | 1.48e-06 | 1e-05 | pass |
|  |  | 400 + 3 sin 2πt, plotted once a second, against 6 | 1.18e-06 | 0.004 | pass |
| V12 | Limits of a parameter against exact solutions and the charger of the agent study | largest gain with a peak below 3, relative to 3/y(5) | 5e-05 | 0.0001 | pass |
|  |  | smallest gain with an end above 0.5 | 1.62e-05 | 0.0001 | pass |
|  |  | stability limit of a third-order loop against 6 | 0.0001 | 0.001 | pass |
|  |  | the same with a slower lag as a scenario against 3 | 0.0001 | 0.001 | pass |
|  |  | ends of the parts against π/54, 5π/54 and 13π/54 | 9.34e-06 | 3e-05 | pass |
|  |  | charger of the agent study: largest power against 14.61 kW | 0.004 | 0.01 | pass |
|  |  | browser: how far one value can go, and what fails beyond |  |  | pass |
| V13 | Values at the times of measured readings | irregular times against the exact response | 3.01e-10 | 1e-07 | pass |
|  |  | a sampled signal, at and between its samples | 2.96e-10 | 1e-07 | pass |
| V14 | Fitting against an independent solution of the same problem | exact data give back K = 1.7 | 5.52e-11 | 1e-06 | pass |
|  |  | exact data give back τ = 0.6 s | 1.19e-10 | 1e-06 | pass |
|  |  | noisy data: K against the separate solution | 1.52e-10 | 1e-06 | pass |
|  |  | noisy data: τ against the separate solution | 7.54e-10 | 1e-06 | pass |
|  |  | half width of the interval of K, relative | 1.58e-08 | 0.001 | pass |
|  |  | half width of the interval of τ, relative | 2.31e-07 | 0.001 | pass |
|  |  | inertia of a motor from speed in rpm and power, relative | 1.55e-15 | 1e-05 | pass |
|  |  | browser: values from a measurement, and which single value has changed |  |  | pass |
| V15 | What a fit claims: coverage of its intervals, wrong and undetermined models, the changed component of the agent study | known noise: share of intervals with the truth against 0.95 | 0.0175 | 0.045 | pass |
|  |  | estimated noise: share of intervals with the truth against 0.95 | 0.0175 | 0.045 | pass |
|  |  | share of right models called wrong | 0 | 0.02 | pass |
|  |  | changed component: distance to the truth in half intervals | 0.354 | 1.6 | pass |
| A04 | Automatic layout of 60 random diagrams and all examples | blocks drawn on top of each other or without a place | 0 | 0 | pass |
| A09 | Nonsense from an agent is explained, never fatal | calls that failed without a proper explanation | 0 | 0 | pass |
| A10 | Metered data through the operations agents use | battery and meters: import against the reference [kWh] | 1.82e-12 | 1e-06 | pass |
|  |  | export against the reference [kWh] | 0 | 1e-06 | pass |
| B01 | Switches and comparisons | switch: integral over a period against √3 | 1.44e-09 | 1e-08 | pass |
|  |  | maximum of sin and cos: integral against 2√2 | 3.87e-09 | 1e-08 | pass |
|  |  | switching instants against π/6 and 5π/6 [s] | 2.23e-13 | 1e-09 | pass |
| B02 | Tables, steps and rate limits | table, held beyond its ends | 0 | 1e-12 | pass |
|  |  | table, extended | 0 | 1e-12 | pass |
|  |  | 2-D table of u·v reproduces u·v | 1.78e-15 | 1e-12 | pass |
|  |  | rate limiter during a 1.5 s rise | 3.55e-15 | 1e-06 | pass |
|  |  | discrete rate limiter, 0.3 per sample | 1.11e-16 | 1e-12 | pass |
| B03 | Delays | Padé delay of a sine, two radians | 1.4e-09 | 1e-05 | pass |
|  |  | critical gain of a delayed loop against π/(2Td) | 4.12e-11 | 1e-06 | pass |
|  |  | discrete delay of five samples | 2.22e-16 | 1e-12 | pass |
|  |  | filtered derivative against its frequency response | 2.11e-09 | 1e-07 | pass |
| B04 | Cart and pole | energy without force or friction, relative drift | 1.73e-09 | 1e-07 | pass |
|  |  | horizontal momentum stays zero [kg·m/s] | 1.39e-09 | 1e-07 | pass |
|  |  | centre of mass stays put [m] | 4.24e-10 | 1e-07 | pass |
|  |  | unstable pole against √(g(M+m)/(M l)) | 3.72e-11 | 1e-06 | pass |
|  |  | energy balance with force and friction | 2.6e-11 | 1e-08 | pass |
| B05 | Permanent-magnet machine | locked rotor currents against 1 − exp(−Rt/L) [A] | 1.41e-10 | 1e-07 | pass |
|  |  | steady state satisfies voltage and torque equations | 1.82e-09 | 1e-05 | pass |
|  |  | energy balance from standstill | 9.06e-13 | 1e-09 | pass |
| B06 | PV module, against its published data sheet | fitted module: power at standard conditions [W] | 0 | 1e-06 | pass |
|  |  | published power at 800 W/m², 47 °C, relative | 0.00271 | 0.01 | pass |
|  |  | published voltage and current there, relative | 0.0128 | 0.02 | pass |
|  |  | maximum power against a scan of the curve | 4.62e-09 | 1e-06 | pass |
| D01 | Induction machine against its equivalent circuit | torque, power and current at four speeds, rel. error | 9.7e-09 | 1e-06 | pass |
| D02 | Induction machine against a model in phase quantities | start-up torque, largest difference [N·m] of 206 | 2.71e-07 | 0.02 | pass |
|  |  | start-up speed, largest difference [rad/s] | 1.01e-07 | 0.002 | pass |
|  |  | energy balance | 1.78e-11 | 1e-06 | pass |
| D03 | Synchronous machine: load angle, limit, no load | power at the final load angle, rel. error | 5.95e-08 | 1e-05 | pass |
|  |  | power against shaft power less copper loss, rel. error | 5.97e-08 | 1e-05 | pass |
|  |  | without resistance: mean power against the formula, rel. error | 8.22e-09 | 0.0001 | pass |
|  |  | energy balance | 6.33e-15 | 1e-06 | pass |
|  |  | current at no load and excitation 1 [A] | 3.6e-07 | 1e-06 | pass |
| D04 | Permanent-magnet machine in two formulations | speed, largest difference [rad/s] of 77 | 4.26e-14 | 1e-05 | pass |
|  |  | current q, largest difference [A] | 2.13e-14 | 1e-05 | pass |
|  |  | energy balance | 5.77e-10 | 1e-06 | pass |
|  |  | torque on a grid against the steady state, rel. error | 2.32e-07 | 1e-05 | pass |
| D05 | Torque per ampere and field weakening | current above the smallest found by search, rel. | 0 | 1e-06 | pass |
|  |  | largest torque against search, rel. error | 6.06e-09 | 1e-06 | pass |
|  |  | torque reached at low speed, rel. error | 9.41e-06 | 0.0001 | pass |
|  |  | energy balance, weak | 6.22e-07 | 1e-05 | pass |
|  |  | torque at 900 rad/s with field weakening, rel. error | 5.92e-16 | 0.001 | pass |
|  |  | voltage used of the limit | 0.95 | 0.96 | pass |
|  |  | energy balance, on | 7.2e-07 | 1e-05 | pass |
| D06 | Three-phase network against phasors, grid converter | power from the grid, rel. error | 4.82e-12 | 1e-05 | pass |
|  |  | line current, rel. error | 7.64e-11 | 1e-05 | pass |
|  |  | power of the far load, rel. error | 1.53e-10 | 1e-05 | pass |
|  |  | energy balance | 7.81e-14 | 1e-06 | pass |
|  |  | converter power, both directions, rel. error | 2.27e-16 | 1e-05 | pass |
|  |  | converter energy balance | 1.06e-12 | 1e-06 | pass |
| D07 | Gears and torsional vibration | speed through a gear, rel. error | 1.15e-16 | 1e-09 | pass |
|  |  | torsional vibration against the exact solution [rad/s] | 6.87e-09 | 1e-06 | pass |
|  |  | energy balance | 3.01e-09 | 1e-07 | pass |
| D08 | Vehicle coasting, drive cycle lengths | coasting speed, largest error [m/s] | 5.31e-11 | 1e-06 | pass |
|  |  | energy balance | 2.82e-13 | 1e-07 | pass |
|  |  | urban cycle, error of its length [km] | 2.78e-05 | 0.001 | pass |
|  |  | extra-urban cycle, error of its length [km] | 0.0411 | 0.05 | pass |
| D09 | Electric car on the urban cycle | speed error [m/s] | 0.308 | 0.5 | pass |
|  |  | energy balance | 7.01e-08 | 1e-05 | pass |
|  |  | height against slope times distance [m] | 1.33e-14 | 1e-06 | pass |
| D10 | Field-oriented induction motor | torque reached, rel. error | 0.000992 | 0.001 | pass |
|  |  | energy balance | 9.49e-09 | 1e-05 | pass |
|  |  | torque at twice the base speed, rel. error | 1.84e-05 | 0.01 | pass |
| D11 | Wound rotor, reluctance and DC machines, wind turbine | wound rotor: torque and power, rel. error | 5.42e-07 | 1e-05 | pass |
|  |  | energy balance | 1.95e-09 | 1e-05 | pass |
|  |  | reluctance machine: torque reached, rel. error | 1.01e-06 | 0.001 | pass |
|  |  | reluctance machine: d and q currents equal, rel. | 0.00448 | 0.01 | pass |
|  |  | series DC machine: torque, rel. error | 2.74e-07 | 1e-05 | pass |
|  |  | shunt DC machine: torque, rel. error | 4.08e-10 | 1e-05 | pass |
|  |  | magnets DC machine: torque, rel. error | 5.97e-07 | 1e-05 | pass |
|  |  | wind turbine: best efficiency, error against 0.48 | 1.19e-05 | 0.001 | pass |
|  |  | wind turbine: tip-speed ratio there, error against 8.1 | 1.78e-15 | 0.05 | pass |
| D13 | Synchronous machine against a model in phase quantities | load angle through a voltage dip, largest difference [rad] | 7.69e-08 | 0.0001 | pass |
|  |  | torque through a voltage dip, largest difference [N·m] of 361 | 5.97e-05 | 0.05 | pass |
| D14 | Export, linear analysis and layout of machine models | exported script, final speed, rel. error | 0 | 1e-10 | pass |
| E01 | ElectricalBlocks: buck converter | buck converter with losses, 400 periods from rest | 8.7e-14 | 1e-09 | pass |
| E02 | ElectricalBlocks: boost converter with interrupted current | boost converter whose current reaches zero, ideal parts | 1.31e-15 | 1e-08 | pass |
| E03 | ElectricalBlocks: flyback converter with an ideal transformer | flyback converter with an ideal transformer | 1.14e-14 | 1e-08 | pass |
| E04 | ElectricalBlocks: coupled coils | current slope of coupled coils | 1.22e-15 | 1e-12 | pass |
| E05 | ElectricalBlocks: three-phase inverter with 12 switches and diodes | three-phase inverter, 6 switches and 6 diodes, 10 kHz | 3.56e-15 | 1e-11 | pass |
| E06 | ElectricalBlocks: diode bridge with overlap | diode bridge with overlap, mean voltage | 2.27e-11 | 1e-09 | pass |
| E07 | ElectricalBlocks: thyristor bridge at 30° | thyristor bridge fired at 30°, mean voltage | 3e-11 | 1e-09 | pass |
| E08 | ElectricalBlocks: thyristor bridge at 75° | thyristor bridge fired at 75°, mean voltage | 3e-11 | 1e-09 | pass |
| E09 | ElectricalBlocks: thyristor bridge at 120° | thyristor bridge fired at 120°, mean voltage | 3e-11 | 1e-09 | pass |
| E10 | ElectricalBlocks: thyristor after one short pulse | thyristor with a coil, current half a radian after firing | 1.11e-16 | 1e-12 | pass |
| E11 | ElectricalBlocks: open switches in series | two open switches in series share the voltage | 0 | 1e-12 | pass |
| E12 | ElectricalBlocks: closed switches in parallel | two closed switches in parallel share the current | 0 | 1e-12 | pass |
| E13 | ElectricalBlocks: a circuit in a simulator with states and events only | buck converter in a simulator with states and events only | 2.07e-13 | 1e-09 | pass |
| E14 | ElectricalBlocks: which outputs depend at once on which sources | dependences missing in the tables of random circuits | 0 | 0 | pass |
|  |  | needless ones | 0 | 0 | pass |
| E15 | ElectricalBlocks: random circuits | 4,002 random circuits not solved or wrong | 0 | 0 | pass |
|  |  | a diode beyond its range, of full scale | 1e-09 | 1e-08 | pass |
|  |  | Kirchhoff's laws and the laws of the parts | 2.71e-15 | 1e-10 | pass |
|  |  | a state moved by a change of position | 2.98e-07 | 1e-06 | pass |
|  |  | share with a move above 3e-8 | 0.000896 | 0.002 | pass |
| E16 | ElectricalBlocks: random circuits with thyristors | 1,000 random circuits with thyristors not solved or wrong | 0 | 0 | pass |
|  |  | a diode beyond its range, of full scale | 1e-09 | 1e-08 | pass |
|  |  | Kirchhoff's laws and the laws of the parts | 1.89e-15 | 1e-10 | pass |
|  |  | a state moved by a change of position | 1e-08 | 1e-06 | pass |
|  |  | share with a move above 3e-8 | 0 | 0.002 | pass |
| E17 | ElectricalBlocks: random circuits without the slope of the sources | 703 circuits that end differently without the slope | 0 | 0 | pass |
|  |  | largest difference of a state, of full scale | 3.38e-09 | 1e-06 | pass |
| E18 | ElectricalBlocks: repeated events | second calls that change something, of 1574 | 0 | 0 | pass |
| E19 | ElectricalBlocks: blocks of several parts | bridge made of blocks with several parts | 4.61e-11 | 1e-08 | pass |
|  |  | its energy balance | 5.1e-12 | 1e-09 | pass |
| E20 | ElectricalBlocks: coupled inductors as a block | coupled inductors with a load | 2.94e-12 | 1e-08 | pass |
| E21 | ElectricalBlocks: converter and inverter as one signal block | buck converter as one block, 200 periods from rest | 1.21e-11 | 1e-09 | pass |
|  |  | its energy balance | 1.28e-10 | 1e-09 | pass |
|  |  | three-phase inverter as one block, 40 pulse periods | 4.79e-13 | 1e-09 | pass |
|  |  | its energy balance | 3.14e-13 | 1e-09 | pass |
| E22 | ElectricalBlocks: short conduction and the longest step | short conduction with a thousandth of a period, V | 2.84e-14 | 1e-06 | pass |
| E23 | ElectricalBlocks: random circuits as one signal block | random circuits as one block, largest difference | 1.82e-07 | 1e-05 | pass |
| E24 | ElectricalBlocks: random circuits with thyristors as one signal block | random circuits with thyristors as one block, largest difference | 1.86e-09 | 1e-05 | pass |
| E25 | ElectricalBlocks: converter with a modulator and in a closed loop | modulator and converter, 200 periods | 1.21e-11 | 1e-09 | pass |
|  |  | with a controller in a closed loop, 300 periods | 5.24e-11 | 1e-08 | pass |
| E26 | ElectricalBlocks: fuse, a block with a behaviour of its own | fuse at a sine, error of the moment in seconds | 3.16e-13 | 1e-09 | pass |
|  |  | energy balance | 5.39e-17 | 1e-09 | pass |
|  |  | coil current after it has melted | 6.35e-10 | 1e-08 | pass |
|  |  | its energy balance | 3.81e-11 | 1e-09 | pass |
| E27 | ElectricalBlocks: battery whose voltage falls with its charge | battery at a resistor, charge | 4.99e-12 | 1e-09 | pass |
|  |  | voltage of the load | 9.22e-12 | 1e-09 | pass |
|  |  | energy balance | 8.9e-13 | 1e-09 | pass |
| E28 | ElectricalBlocks: a behaviour that switches | a behaviour that switches, error of its edges in seconds | 5.91e-11 | 1e-09 | pass |
|  |  | energy balance | 2e-11 | 1e-09 | pass |
| E29 | ElectricalBlocks: machine at an inverter in one circuit, against its signal form | machine in a circuit, star, driven from 150 rad/s: currents, of full scale | 3.31e-09 | 2e-08 | pass |
|  |  | torque | 3.47e-08 | 1e-07 | pass |
|  |  | energy balance | 5.67e-15 | 1e-07 | pass |
|  |  | machine in a circuit, star, from rest: currents, of full scale | 7.04e-09 | 2e-08 | pass |
|  |  | torque | 3.3e-10 | 1e-07 | pass |
|  |  | energy balance | 9.49e-15 | 1e-07 | pass |
|  |  | machine in a circuit, delta, driven from 100 rad/s: currents, of full scale | 4.57e-09 | 2e-08 | pass |
|  |  | torque | 6.71e-08 | 1e-07 | pass |
|  |  | energy balance | 9.64e-16 | 1e-07 | pass |
|  |  | machine in a circuit, delta, too fast: it charges the battery before: currents, of full scale | 7.02e-09 | 2e-08 | pass |
|  |  | torque | 2.75e-08 | 1e-07 | pass |
|  |  | energy balance | 3.46e-13 | 1e-07 | pass |
|  |  | machine in a circuit, star, too fast: currents, of full scale | 3.03e-09 | 2e-08 | pass |
|  |  | torque | 2.9e-08 | 1e-07 | pass |
|  |  | energy balance | 1.8e-10 | 1e-07 | pass |
|  |  | slopes with different inductances, from one linear equation | 7.2e-15 | 1e-10 | pass |
| E30 | ElectricalBlocks: any parts between any nodes | 2,000 networks of any parts, neither calculated nor refused | 0 | 0 | pass |
|  |  | Kirchhoff's laws and the laws of the parts, every position | 2.68e-15 | 1e-09 | pass |
|  |  | 2,000 networks with active parts, neither calculated nor refused | 0 | 0 | pass |
|  |  | laws of all parts, every position | 1.22e-14 | 1e-09 | pass |
| E31 | ElectricalBlocks: amplifiers with controlled sources and feedback | inverting amplifier, gain 10.0 | 0 | 1e-12 | pass |
|  |  | inverting amplifier, gain 100000.0 | 0 | 1e-12 | pass |
|  |  | inverting amplifier, gain 1.0e12 | 0 | 1e-12 | pass |
|  |  | transistor amplifier | 6.66e-16 | 1e-12 | pass |
|  |  | transistor amplifier | 0 | 1e-12 | pass |
|  |  | integrator | 1.25e-09 | 1e-08 | pass |
| E32 | ElectricalBlocks: gyrators, as a coil and as windings on a core | converter with a gyrator and a capacitor as coil | 3.33e-16 | 1e-09 | pass |
|  |  | current at the end, of the largest | 0 | 1e-09 | pass |
|  |  | transformer with windings on a core, voltage behind a bridge | 8.88e-16 | 1e-09 | pass |
|  |  | its currents, of the largest | 1.61e-15 | 1e-08 | pass |
| E33 | ElectricalBlocks: a small circuit beside a large one | microvolts beside 10 kV, against the small circuit alone | 8.95e-10 | 1e-08 | pass |
|  |  | and the large one | 2.89e-15 | 1e-09 | pass |
|  |  | microvolts behind a transformer from 20 kV | 0 | 1e-08 | pass |
| E34 | ElectricalBlocks: values that are far apart | inductances with a ratio of 1000.0 | 5.05e-16 | 1e-09 | pass |
|  |  | inductances with a ratio of 1.0e9 | 1.86e-16 | 1e-09 | pass |
|  |  | inductances with a ratio of 1.0e12 | 1.86e-16 | 1e-09 | pass |
|  |  | inductances with a ratio of 1.0e15 | 2.52e-16 | 1e-09 | pass |
| E35 | ElectricalBlocks: random circuits with transformers and gyrators | 1,000 random circuits with transformers and gyrators not solved or wrong | 0 | 0 | pass |
|  |  | a diode beyond its range, of full scale | 2.24e-09 | 1e-08 | pass |
|  |  | Kirchhoff's laws and the laws of the parts | 2.48e-14 | 1e-10 | pass |
|  |  | a state moved by a change of position | 2.42e-08 | 1e-06 | pass |
|  |  | share with a move above 3e-8 | 0 | 0.002 | pass |
|  |  | the same circuits with other last digits not solved or wrong | 0 | 0 | pass |
|  |  | a diode beyond its range, of full scale | 2.24e-09 | 1e-08 | pass |
|  |  | Kirchhoff's laws and the laws of the parts | 2.48e-14 | 1e-10 | pass |
|  |  | a state moved by a change of position | 2.42e-08 | 1e-06 | pass |
|  |  | share with a move above 3e-8 | 0 | 0.002 | pass |
|  |  | one difficult circuit with 300 different last digits, refused | 0 | 0 | pass |
| E36 | ElectricalBlocks: several events at one instant | gate and supply change together, current of the diode | 0 | 1e-09 | pass |
|  |  | gate and supply change together, current of the diode | 0 | 1e-09 | pass |
| E37 | ElectricalBlocks: borderline cases: equal sources, a start from rest, strong amplifiers | bridge at ideal sources, start at 0.0, voltage | 1.5e-09 | 1e-08 | pass |
|  |  | bridge at ideal sources, start at 0.2, voltage | 1.64e-09 | 1e-08 | pass |
|  |  | bridge at ideal sources, start at 1.05, voltage | 1.5e-09 | 1e-08 | pass |
|  |  | voltage after coming back to rest, of the largest | 0 | 1e-08 | pass |
|  |  | voltage between two strong amplifiers | 0 | 1e-09 | pass |
| E38 | ElectricalBlocks: single parts with a law of their own | diode behind a resistor, 1 nA to 100 A | 9.35e-10 | 1e-08 | pass |
|  |  | coil in a resistor that a signal sets | 1.16e-12 | 1e-08 | pass |
|  |  | energy balance | 6.96e-13 | 1e-08 | pass |
|  |  | coil discharged by a varistor | 8.64e-14 | 1e-07 | pass |
|  |  | energy balance | 5.92e-14 | 1e-08 | pass |
|  |  | potentiometer with a load, V | 1.33e-15 | 1e-11 | pass |
| E39 | ElectricalBlocks: lamp whose resistance grows with its temperature | lamp, temperature after 20 ms | 1.23e-12 | 1e-08 | pass |
|  |  | its energy balance | 9.02e-17 | 1e-08 | pass |
| E40 | ElectricalBlocks: random circuits with laws and valves | 1,500 random circuits with laws, not solved or wrong | 0 | 0 | pass |
|  |  | laws of all parts | 1.47e-10 | 1e-08 | pass |
|  |  | the same with other last digits, not solved or wrong | 0 | 0 | pass |
|  |  | laws of all parts | 1.52e-10 | 1e-08 | pass |
| E41 | ElectricalBlocks: derivatives and dependences through laws, curves, controlled switch | derivatives through laws, against differences | 5.6e-08 | 1e-07 | pass |
|  |  | dependences through laws that are missing | 0 | 0 | pass |
|  |  | slope of a curve against differences | 5.75e-06 | 0.0001 | pass |
|  |  | switch turned by a voltage, error of its edges in seconds | 6.87e-13 | 1e-09 | pass |
|  |  | switch turned by a current, error of its edges in seconds | 6.88e-13 | 1e-09 | pass |
| N01 | ElectricalBlocks: converter against ngspice | buck converter, 25 changes of position | 8.07e-08 | 1e-05 | pass |
| N02 | ElectricalBlocks: three-phase rectifier against ngspice | diode bridge with coils and a capacitor, 24 changes | 4.51e-08 | 1e-05 | pass |
| N03 | ElectricalBlocks: random circuits against ngspice | random circuits, largest difference | 6.45e-07 | 1e-05 | pass |
| N04 | ElectricalBlocks: exponential diodes in a bridge against ngspice | rectifier bridge with a smoothing capacitor | 3.01e-08 | 1e-05 | pass |
| N05 | ElectricalBlocks: exponential diodes without a capacitor against ngspice | voltage limiter without any capacitor | 2.34e-07 | 1e-05 | pass |
| N06 | ElectricalBlocks: amplifier with a rectifier against ngspice | rectifier behind an amplifier, 7 changes | 9.48e-08 | 1e-05 | pass |
| N07 | ElectricalBlocks: random circuits with controlled sources against ngspice | random circuits with them, largest difference | 1.43e-06 | 1e-05 | pass |
| N08 | ElectricalBlocks: sources with waves against ngspice | seven waves of a voltage source, relative | 2.13e-08 | 1e-05 | pass |
|  |  | seven waves of a current source, relative | 2.13e-08 | 1e-05 | pass |
| N09 | ElectricalBlocks: varistor, polynomial sources and variable resistor against ngspice | varistor, sources that are polynomials, variable resistor | 3.31e-08 | 1e-05 | pass |
| N10 | ElectricalBlocks: exponential diode and controlled switch in a converter against ngspice | exponential diode and controlled switch in a converter, turned 10 times | 7.81e-08 | 1e-05 | pass |
| BA01 | ElectricalBlocks: pulse patterns with a missing or additional edge, of 36 | pulse patterns with a missing or additional edge, of 36 | 0 | 0 | pass |
|  |  | largest error of an edge in seconds | 4.34e-19 | 1e-12 | pass |
| BA02 | ElectricalBlocks: coil after 200 pulses against the exact solution | coil after 200 pulses against the exact solution | 7.9e-12 | 1e-09 | pass |
|  |  | its energy balance | 8.08e-13 | 1e-09 | pass |
| BA03 | ElectricalBlocks: closed loop, 400 periods against the exact recursion | closed loop, 400 periods against the exact recursion | 3.41e-12 | 1e-09 | pass |
| BA04 | ElectricalBlocks: transforms back to the start, and power in both forms | transforms back to the start, and power in both forms | 1.42e-14 | 1e-13 | pass |
| BA05 | ElectricalBlocks: sums of a sampled block, with and without delay | sums of a sampled block, with and without delay | 1.18e-15 | 1e-12 | pass |
| BA06 | ElectricalBlocks: slopes of 88 blocks with states against differences | slopes of 88 blocks with states against differences | 9.92e-06 | 1e-05 | pass |
| BA07 | ElectricalBlocks: controller around a coil whose voltage is shown as well | controller around a coil whose voltage is shown as well | 1.16e-10 | 1e-08 | pass |
| BA08 | ElectricalBlocks: two DC machines on one shaft, current and speed | two DC machines on one shaft, current and speed | 1.77e-10 | 1e-08 | pass |
|  |  | energy balance | 8.32e-12 | 1e-09 | pass |
| EL01 | ElectricalBlocks: inverting amplifier with a finite gain, also at its limit | inverting amplifier with a finite gain, also at its limit | 1.89e-09 | 1e-08 | pass |
|  |  | output current that does not come from the right rail, A | 1.34e-11 | 1e-09 | pass |
|  |  | energy balance | 2.09e-16 | 1e-09 | pass |
| EL02 | ElectricalBlocks: amplifier with a finite bandwidth, square wave, also at its limit | amplifier with a finite bandwidth, square wave, also at its limit | 7.37e-10 | 1e-08 | pass |
|  |  | energy balance | 6.52e-11 | 1e-09 | pass |
| EL03 | ElectricalBlocks: period of an oscillator with one amplifier, supply terminals | period of an oscillator with one amplifier, supply terminals | 0.000364 | 0.001 | pass |
|  |  | energy balance | 1.57e-10 | 1e-09 | pass |
|  |  | period of an oscillator with one amplifier, supply fixed | 0.000364 | 0.001 | pass |
|  |  | energy balance | 4.02e-11 | 1e-09 | pass |
| EL04 | ElectricalBlocks: amplifier with two outputs | amplifier with two outputs | 1.45e-15 | 1e-10 | pass |
|  |  | energy balance | 0 | 1e-09 | pass |
| EL05 | ElectricalBlocks: transconductance amplifier into a capacitor, until the rail | transconductance amplifier into a capacitor, until the rail | 2e-09 | 1e-08 | pass |
|  |  | energy balance | 4e-09 | 1e-08 | pass |
| EL06 | ElectricalBlocks: push-pull output between dead zone and saturation, V and A | push-pull output between dead zone and saturation, V and A | 8.88e-16 | 1e-09 | pass |
|  |  | energy balance | 7.62e-15 | 1e-09 | pass |
| EL07 | ElectricalBlocks: wrong lines in the truth tables of 14 gates | wrong lines in the truth tables of 14 gates | 0 | 0 | pass |
|  |  | voltage of the output with a load, V | 0 | 1e-12 | pass |
| EL08 | ElectricalBlocks: edges of a gate behind a resistor, s | edges of a gate behind a resistor, s | 4.08e-18 | 1e-15 | pass |
| EL09 | ElectricalBlocks: period of three inverters in a ring | period of three inverters in a ring | 4.78e-12 | 1e-09 | pass |
|  |  | energy balance | 8.72e-11 | 1e-09 | pass |
|  |  | period of a Schmitt trigger with a resistor and a capacitor | 2.04e-10 | 1e-09 | pass |
|  |  | part of the period in which it is high | 1.93e-10 | 1e-09 | pass |
| EL10 | ElectricalBlocks: period behind two flip-flops, of the clock | period behind two flip-flops, of the clock | 4.44e-15 | 1e-09 | pass |
|  |  | energy balance | 8.52e-11 | 1e-09 | pass |
| EL11 | ElectricalBlocks: moments of a comparator with two thresholds, s | moments of a comparator with two thresholds, s | 5.42e-20 | 1e-12 | pass |
| EL12 | ElectricalBlocks: timer as an oscillator, how long high and low | timer as an oscillator, how long high and low | 2.14e-10 | 1e-09 | pass |
|  |  | energy balance | 1.51e-12 | 1e-09 | pass |
|  |  | timer: ends of three pulses, s | 1.62e-15 | 1e-14 | pass |
| EL13 | ElectricalBlocks: crystal after a step, 19 periods | crystal after a step, 19 periods | 5.08e-08 | 1e-07 | pass |
|  |  | energy balance | 4.23e-10 | 1e-09 | pass |
| EL14 | ElectricalBlocks: three waves whose frequency follows a sine | three waves whose frequency follows a sine | 1.26e-14 | 1e-07 | pass |
|  |  | edges at the limits of the frequency, in periods | 1.42e-14 | 1e-09 | pass |
| EL15 | ElectricalBlocks: multiplier in all four quadrants, also at its limit | multiplier in all four quadrants, also at its limit | 1.8e-09 | 1e-08 | pass |
|  |  | output current that does not come from the right rail, A | 2.4e-11 | 1e-09 | pass |
|  |  | energy balance | 2.4e-17 | 1e-09 | pass |
|  |  | multiplier with a bandwidth, back from its limit | 9.71e-11 | 1e-08 | pass |
| EL16 | ElectricalBlocks: thyristor in front of a resistor | thyristor in front of a resistor | 2.19e-16 | 1e-09 | pass |
|  |  | moment at which it blocks, s | 1.73e-18 | 1e-11 | pass |
|  |  | energy balance | 3.59e-17 | 1e-09 | pass |
|  |  | thyristor in front of a coil, until its current ends | 7.95e-10 | 1e-08 | pass |
| EL17 | ElectricalBlocks: light of a diode, W | light of a diode, W | 3.27e-12 | 1e-10 | pass |
|  |  | energy balance | 3.67e-18 | 1e-09 | pass |
|  |  | photodiode with a voltage backwards, also saturated | 1.74e-10 | 1e-08 | pass |
|  |  | energy balance | 1.2e-11 | 1e-09 | pass |
| EL18 | ElectricalBlocks: optocoupler, into saturation and back | optocoupler, into saturation and back | 1.58e-09 | 1e-08 | pass |
|  |  | energy balance | 2.37e-14 | 1e-09 | pass |
| EL19 | ElectricalBlocks: platinum resistor at 100 °C, Ω | platinum resistor at 100 °C, Ω | 0.0045 | 0.005 | pass |
| EL20 | ElectricalBlocks: amplifier and its limit, fixed, after leaving it, 7 changes | amplifier and its limit, fixed, after leaving it, 7 changes | 2.49e-07 | 1e-05 | pass |
|  |  | amplifier and its limit, fixed, in the swing, 7 changes | 4.6e-08 | 1e-05 | pass |
|  |  | amplifier and its limit, fixed, at it, 8 changes | 1.48e-16 | 1e-05 | pass |
|  |  | amplifier and its limit, terminals, after leaving it, 9 changes | 2.31e-07 | 1e-05 | pass |
|  |  | amplifier and its limit, terminals, in the swing, 9 changes | 7.58e-08 | 1e-05 | pass |
|  |  | amplifier and its limit, terminals, at it, 11 changes | 7.4e-16 | 1e-05 | pass |
| EL21 | ElectricalBlocks: timer, optocoupler and gate, period on both sides | timer, optocoupler and gate, period on both sides | 4.05e-11 | 1e-08 | pass |
|  |  | energy balance | 1.06e-13 | 1e-09 | pass |
| EL22 | ElectricalBlocks: timer as an oscillator, voltage of its capacitor | timer as an oscillator, voltage of its capacitor | 3.21e-05 | 0.0001 | pass |
| EL23 | ElectricalBlocks: crystal near its resonance, 50 periods | crystal near its resonance, 50 periods | 2.85e-05 | 0.0001 | pass |
| EL24 | ElectricalBlocks: networks from S-parameters against their circuits | networks from S-parameters against their circuits | 2.09e-15 | 1e-07 | pass |
|  |  | energy balance | 2.86e-12 | 1e-09 | pass |
| EL25 | ElectricalBlocks: largest wave out of a fit that gives energy, against 20001 frequencies | largest wave out of a fit that gives energy, against 20001 frequencies | 3.21e-08 | 1e-06 | pass |
| EL26 | ElectricalBlocks: photodiode in fast surroundings, at rest | photodiode in fast surroundings, at rest | 1.69e-10 | 1e-08 | pass |
| EL27 | ElectricalBlocks: switches controlled by a voltage and a current | switches controlled by a voltage and a current | 1.43e-05 | 0.0001 | pass |
| GR01 | ElectricalBlocks: lead-lag, washout and integrator against the exact answer | lead-lag, washout and integrator against the exact answer | 1.58e-11 | 1e-09 | pass |
| GR02 | ElectricalBlocks: exciter with DC machine: steps of five inputs | exciter with DC machine: steps of five inputs | 2.05e-12 | 1e-09 | pass |
| GR03 | ElectricalBlocks: exciter with PID regulator: steps of reference and stabiliser | exciter with PID regulator: steps of reference and stabiliser | 5.56e-13 | 1e-09 | pass |
| GR04 | ElectricalBlocks: exciter with alternator: steps of four inputs | exciter with alternator: steps of four inputs | 2.8e-12 | 1e-09 | pass |
| GR05 | ElectricalBlocks: static exciter: steps of four inputs | static exciter: steps of four inputs | 1.87e-11 | 1e-09 | pass |
| GR06 | ElectricalBlocks: exciter with two regulators: steps of reference and stabiliser | exciter with two regulators: steps of reference and stabiliser | 4.45e-12 | 1e-09 | pass |
| GR07 | ElectricalBlocks: stabiliser, with and without its filter | stabiliser, with and without its filter | 6.58e-12 | 1e-09 | pass |
| GR08 | ElectricalBlocks: governor with droop | governor with droop | 3.1e-13 | 1e-09 | pass |
| GR09 | ElectricalBlocks: governor and steam turbine, both shafts | governor and steam turbine, both shafts | 2.6e-13 | 1e-09 | pass |
| GR10 | ElectricalBlocks: governor and water turbine | governor and water turbine | 5.9e-14 | 1e-09 | pass |
| GR11 | ElectricalBlocks: integrator with a limited state | integrator with a limited state | 2.51e-10 | 1e-09 | pass |
|  |  | events that were not needed | 0 | 0 | pass |
|  |  | lag with a limited state | 5.69e-11 | 1e-09 | pass |
|  |  | lag with a limited output, which comes back later | 1.21e-10 | 1e-09 | pass |
|  |  | washout with a limited output | 1.39e-10 | 1e-09 | pass |
|  |  | gate with three inputs | 8.88e-16 | 1e-12 | pass |
| GR12 | ElectricalBlocks: regulator that waits and is free at once | regulator that waits and is free at once | 0 | 1e-09 | pass |
|  |  | regulator that glides along its limit | 1e-06 | 1e-05 | pass |
|  |  | steps this takes | 371 | 1e+03 | pass |
|  |  | integral alone | 1.02e-10 | 1e-09 | pass |
| GR13 | ElectricalBlocks: constant ceiling | constant ceiling | 2.16e-10 | 1e-09 | pass |
|  |  | ceiling that falls with the terminal voltage | 2.17e-10 | 1e-09 | pass |
|  |  | static exciter while the terminal voltage is low | 1.78e-15 | 1e-12 | pass |
| GR14 | ElectricalBlocks: limiters at the gates, the lower value last | limiters at the gates, the lower value last | 1.96e-10 | 1e-09 | pass |
|  |  | limiter behind the inner regulator | 8.88e-16 | 1e-09 | pass |
| GR15 | ElectricalBlocks: valve with a limited speed | valve with a limited speed | 1.82e-10 | 1e-09 | pass |
|  |  | valve that is fully open | 1.55e-10 | 1e-09 | pass |
|  |  | dead band of the speed, in both forms | 1.7e-10 | 1e-09 | pass |
|  |  | valve with a bent curve | 1.67e-16 | 1e-09 | pass |
|  |  | governor with droop at its limit | 1.56e-10 | 1e-09 | pass |
|  |  | gate of a water turbine | 4.75e-12 | 1e-09 | pass |
| GR16 | ElectricalBlocks: worked example: the two numbers of the curve | worked example: the two numbers of the curve | 0.000123 | 0.001 | pass |
|  |  | output of the regulator against the printed, rounded 0.244 | 0.0015 | 0.002 | pass |
|  |  | all three curves go through their points | 2.22e-16 | 1e-14 | pass |
|  |  | loaded rectifier against the printed formulas | 0.000152 | 0.0003 | pass |
|  |  | and back to the voltage before it | 1.78e-15 | 1e-13 | pass |
| GR17 | ElectricalBlocks: alternator with saturation and loaded rectifier | alternator with saturation and loaded rectifier | 1.17e-10 | 1e-08 | pass |
|  |  | DC machine with saturation, fed from the terminals | 2.75e-11 | 1e-08 | pass |
|  |  | source of voltage and current with an inner loop | 1.94e-09 | 1e-08 | pass |
| GR18 | ElectricalBlocks: all controllers stay in their operating point | all controllers stay in their operating point | 2.44e-10 | 1e-09 | pass |
|  |  | a self-excited exciter needs no regulator at the start | 0 | 1e-15 | pass |
| GR19 | ElectricalBlocks: machine, exciter, stabiliser and governor against one linear model | machine, exciter, stabiliser and governor against one linear model | 6.7e-12 | 1e-09 | pass |
| GR20 | ElectricalBlocks: alternator, 2016: steps of five inputs | alternator, 2016: steps of five inputs | 7.76e-13 | 1e-09 | pass |
|  |  | DC machine with PID regulator, 2016: steps of three inputs | 4.55e-13 | 1e-09 | pass |
|  |  | alternator with PID regulator: steps of four inputs | 3.78e-13 | 1e-09 | pass |
|  |  | alternator with regulator of its field current: four inputs | 3.59e-12 | 1e-09 | pass |
| GR21 | ElectricalBlocks: static exciter, 2016: steps of four inputs | static exciter, 2016: steps of four inputs | 2.27e-11 | 1e-09 | pass |
|  |  | two regulators, 2016, with and without lags | 6.54e-12 | 1e-09 | pass |
|  |  | direct way past the inner regulator, with and without lags | 1.88e-11 | 1e-09 | pass |
|  |  | regulator of the field current: steps of four inputs | 9.83e-12 | 1e-09 | pass |
|  |  | three paths, each of them in charge | 1.54e-11 | 1e-09 | pass |
| GR22 | ElectricalBlocks: two regulators: output against a search by halving | two regulators: output against a search by halving | 6.66e-16 | 1e-12 | pass |
|  |  | limits that were not reached at least 20 times | 0 | 0 | pass |
|  |  | direct way: output against a search by halving | 2.22e-16 | 1e-12 | pass |
|  |  | limits that were not reached at least 20 times | 0 | 0 | pass |
| GR23 | ElectricalBlocks: field current at the highest voltage | field current at the highest voltage | 1.78e-15 | 1e-12 | pass |
|  |  | exciter at its highest field current | 3.37e-10 | 1e-09 | pass |
|  |  | limiter of the field current, static exciter | 2.22e-15 | 1e-09 | pass |
|  |  | limiter of the field current at a gate | 2.22e-15 | 1e-09 | pass |
| GR24 | ElectricalBlocks: DC machine with a source of its own | DC machine with a source of its own | 1.52e-10 | 1e-08 | pass |
|  |  | alternator with PID regulator | 1.24e-09 | 1e-08 | pass |
|  |  | regulator of the exciter's field current, fed from the source | 5.68e-10 | 1e-08 | pass |
|  |  | regulator of the exciter's field current, fed from the field voltage | 9.74e-10 | 1e-08 | pass |
|  |  | static exciter with a second source | 1.28e-09 | 1e-08 | pass |
| GR25 | ElectricalBlocks: stabiliser with two inputs: steps of both | stabiliser with two inputs: steps of both | 3.62e-12 | 1e-09 | pass |
|  |  | signal left while the power rises steadily | 1.09e-10 | 1e-07 | pass |
|  |  | switched off and on by the power | 7.27e-10 | 1e-09 | pass |
| GR26 | ElectricalBlocks: load controller: steps of three inputs | load controller: steps of three inputs | 7.85e-14 | 1e-09 | pass |
|  |  | load controller at its limits | 1.39e-17 | 1e-09 | pass |
|  |  | with a governor and its turbine | 1.55e-12 | 1e-09 | pass |
| GR30 | ElectricalBlocks: 14 buses, archive: voltages against the published ones | 14 buses, archive: voltages against the published ones | 0.00133 | 0.002 | pass |
|  |  | angles in degrees | 0.0171 | 0.02 | pass |
|  |  | active and reactive power of the generators | 0.0168 | 0.02 | pass |
|  |  | power missing at a bus, counted by branches | 6.48e-15 | 1e-11 | pass |
|  |  | 14 buses, pandapower: voltages against the published ones | 5.48e-12 | 1e-09 | pass |
|  |  | angles in degrees | 2.62e-10 | 1e-07 | pass |
|  |  | active and reactive power of the generators | 5.98e-11 | 1e-09 | pass |
|  |  | power missing at a bus, counted by branches | 6.48e-15 | 1e-11 | pass |
|  |  | 9 buses: voltages against the published ones | 4.97e-06 | 6e-06 | pass |
|  |  | angles in degrees | 4.92e-05 | 6e-05 | pass |
|  |  | active and reactive power of the generators | 5.08e-06 | 6e-06 | pass |
|  |  | power missing at a bus, counted by branches | 1.33e-14 | 1e-11 | pass |
| GR31 | ElectricalBlocks: two buses against the formula | two buses against the formula | 5.55e-17 | 1e-12 | pass |
|  |  | phase shifter of 25 degrees | 4.52e-16 | 1e-12 | pass |
|  |  | reactive power of a generator that holds its voltage | 1.94e-16 | 1e-12 | pass |
|  |  | voltage of a generator at its limit | 1.11e-16 | 1e-12 | pass |
| GR32 | ElectricalBlocks: network in eight stages: impedances and equal axes | network in eight stages: impedances and equal axes | 3.05e-15 | 1e-10 | pass |
|  |  | network in eight stages: axes that differ | 1.38e-15 | 1e-10 | pass |
|  |  | network in eight stages: axes that differ, loads with constant current and power | 4e-15 | 1e-10 | pass |
|  |  | voltage and current of each stator | 1.11e-16 | 1e-12 | pass |
|  |  | times at which the network changes | 0 | 1e-14 | pass |
|  |  | voltage of a load near and beyond what the line can carry | 9.65e-16 | 1e-10 | pass |
| GR33 | ElectricalBlocks: round rotor: at rest, both descriptions | round rotor: at rest, both descriptions | 2.66e-15 | 1e-12 | pass |
|  |  | round rotor: angle, speed and field current after a short circuit | 4.04e-12 | 1e-08 | pass |
|  |  | salient poles: at rest, both descriptions | 4.63e-15 | 1e-12 | pass |
|  |  | salient poles: angle, speed and field current after a short circuit | 8.3e-13 | 1e-08 | pass |
|  |  | two windings: at rest, both descriptions | 6.41e-17 | 1e-12 | pass |
|  |  | two windings: angle, speed and field current after a short circuit | 1.68e-11 | 1e-08 | pass |
|  |  | field alone: at rest, both descriptions | 6.41e-17 | 1e-12 | pass |
|  |  | field alone: angle, speed and field current after a short circuit | 8.97e-13 | 1e-08 | pass |
| GR34 | ElectricalBlocks: field current without load, for both given fluxes | field current without load, for both given fluxes | 2.22e-16 | 1e-14 | pass |
|  |  | round rotor with saturation, after GridKit | 1.95e-13 | 1e-08 | pass |
| GR35 | ElectricalBlocks: small swing against the linear model, relative to the swing | small swing against the linear model, relative to the swing | 1.29e-05 | 0.0001 | pass |
| GR36 | ElectricalBlocks: angle at the start against the formula | angle at the start against the formula | 1.11e-16 | 1e-14 | pass |
|  |  | longest fault: wrong judgements 0.01 % below and above it | 0 | 0 | pass |
|  |  | longest fault in a line that then opens: wrong judgements | 0 | 0 | pass |
| GR37 | ElectricalBlocks: nine buses: voltages at rest against the load flow | nine buses: voltages at rest against the load flow | 4.66e-14 | 1e-08 | pass |
|  |  | speed of the machines | 3.11e-17 | 1e-09 | pass |
|  |  | power of the machines against the load flow | 7.78e-14 | 1e-08 | pass |
| GR40 | ElectricalBlocks: worked example of MIT, currents printed with two digits | worked example of MIT, currents printed with two digits | 0.00333 | 0.005 | pass |
| GR41 | ElectricalBlocks: positive sequence of nine buses in 64 cases, against the three phases | positive sequence of nine buses in 64 cases, against the three phases | 1.57e-15 | 1e-10 | pass |
|  |  | negative sequence of nine buses in 64 cases, against the three phases | 1.88e-15 | 1e-10 | pass |
|  |  | zero sequence of nine buses in 64 cases, against the three phases | 4.5e-14 | 1e-10 | pass |
|  |  | three different faults at the same time | 3.66e-14 | 1e-10 | pass |
| GR42 | ElectricalBlocks: one phase to ground in a network without grounding | one phase to ground in a network without grounding | 0 | 1e-12 | pass |
| GR43 | ElectricalBlocks: longest fault of each kind: wrong judgements 0.01 % around it | longest fault of each kind: wrong judgements 0.01 % around it | 0 | 0 | pass |
| GR44 | ElectricalBlocks: integral at its limit, input 1, then -1.0 and 1.0 at once | integral at its limit, input 1, then -1.0 and 1.0 at once | 2.78e-17 | 1e-09 | pass |
|  |  | integral at its limit, input 1, then 1.0 and -1.0 at once | 2.22e-16 | 1e-09 | pass |
|  |  | integral at its limit, input 1, then -1.0 and -0.5 at once | 1.11e-16 | 1e-09 | pass |
|  |  | ceiling that falls onto the state and rises again at once | 0 | 1e-12 | pass |
|  |  | stabiliser, power 1, then 0.0 and 1.0 at once | 0 | 1e-12 | pass |
|  |  | stabiliser, power 1, then 0.0 and 0.1 at once | 0 | 1e-12 | pass |
| GR45 | ElectricalBlocks: alternator with a second stage: steps of five inputs | alternator with a second stage: steps of five inputs | 1.4e-12 | 1e-09 | pass |
|  |  | feedback from the regulator: steps of four inputs | 8.81e-14 | 1e-09 | pass |
|  |  | alternator and thyristors: steps of four inputs | 1.48e-11 | 1e-09 | pass |
|  |  | regulator fed from the terminals, its limiter at rest and at work | 5.07e-12 | 1e-09 | pass |
|  |  | alternator with power stage: steps of four inputs | 9.4e-13 | 1e-09 | pass |
|  |  | alternator with three regulators, places of the stabiliser | 7.57e-13 | 1e-09 | pass |
|  |  | each limiter in charge, with the stabiliser in its own path | 4.76e-13 | 1e-09 | pass |
| GR46 | ElectricalBlocks: compound source: steps of four inputs | compound source: steps of four inputs | 2.98e-12 | 1e-09 | pass |
|  |  | loop of the field voltage: steps of four inputs | 1.43e-11 | 1e-09 | pass |
|  |  | limited reference, with and without a lag of the rectifier | 1.64e-11 | 1e-09 | pass |
|  |  | differential part: steps of four inputs | 1.91e-11 | 1e-09 | pass |
|  |  | paths with two stages, places of the stabiliser | 1.95e-11 | 1e-09 | pass |
|  |  | each limiter in charge, with the stabiliser in its own path | 2.63e-11 | 1e-09 | pass |
| GR47 | ElectricalBlocks: regulator fed from the field voltage | regulator fed from the field voltage | 5.22e-11 | 1e-08 | pass |
|  |  | power stage with two sources | 1.36e-10 | 1e-08 | pass |
|  |  | three regulators, helped while the voltage is low | 8.96e-11 | 1e-08 | pass |
|  |  | compound source | 5.91e-11 | 1e-08 | pass |
|  |  | loop of the field voltage | 1.62e-09 | 1e-08 | pass |
|  |  | differential part with its dead band | 1.48e-09 | 1e-08 | pass |
|  |  | limited reference at the limit behind its gain | 3.72e-11 | 1e-08 | pass |
| GR48 | ElectricalBlocks: thyristors: limits of the error and of the field voltage | thyristors: limits of the error and of the field voltage | 4.25e-13 | 1e-09 | pass |
|  |  | regulator that feeds itself, at its limit | 1.42e-14 | 1e-09 | pass |
|  |  | limits that fall with the terminal voltage | 9.41e-14 | 1e-09 | pass |
|  |  | chopper: reversed, then without voltage | 1.55e-15 | 1e-09 | pass |
|  |  | events of a chopper between its levels | 10 | 60 | pass |
|  |  | events of a chopper between its levels | 3 | 60 | pass |
|  |  | second source that helps below a voltage | 1.19e-13 | 1e-09 | pass |
|  |  | at rest with a part of the help | 1.11e-16 | 1e-07 | pass |
|  |  | highest field voltage behind a compound source | 1.5e-13 | 1e-09 | pass |
|  |  | limits of the inner loop and of the rectifier | 1.1e-13 | 1e-09 | pass |
|  |  | another integral time while a limiter acts | 3.88e-12 | 1e-09 | pass |
|  |  | stage that is held | 1.78e-14 | 1e-09 | pass |
| GR49 | ElectricalBlocks: stabiliser with two, three and four integrators | stabiliser with two, three and four integrators | 2.49e-10 | 1e-09 | pass |
| GR50 | ElectricalBlocks: line with three conductors, at 0.1, 50 and 1000 Hz | line with three conductors, at 0.1, 50 and 1000 Hz | 1.2e-13 | 1e-09 | pass |
|  |  | a section is half a wave long, at 5 kHz | 2.34e-05 | 0.0001 | pass |
|  |  | line with one conductor | 8.49e-16 | 1e-09 | pass |
| GR51 | ElectricalBlocks: overhead line with its own impedance | overhead line with its own impedance | 2.1e-11 | 1e-09 | pass |
| GR52 | ElectricalBlocks: skin effect: continued fraction against the power series | skin effect: continued fraction against the power series | 7.53e-16 | 1e-09 | pass |
|  |  | a wire at low frequency | 3.33e-09 | 1e-06 | pass |
|  |  | a wire at a high frequency, as a plane surface | 0.00224 | 0.02 | pass |
|  |  | return through the ground, against Carson's integral | 0.0254 | 0.03 | pass |
|  |  | impedance of three wires in rational form | 0.0177 | 0.03 | pass |
|  |  | impedance of bundles with ground wires, transposed in rational form | 0.0208 | 0.03 | pass |
| GR53 | ElectricalBlocks: lattice of waves at the source, in volt of 100 | lattice of waves at the source, in volt of 100 | 0.0309 | 0.3 | pass |
|  |  | lattice of waves at the load, in volt of 100 | 0.123 | 0.3 | pass |
|  |  | on the fronts themselves | 4.9 | 6 | pass |
|  |  | energy that is not accounted for, line without losses | 2.22e-12 | 1e-06 | pass |
|  |  | energy that is not accounted for, line with frequency dependence | 1.95e-12 | 1e-06 | pass |
|  |  | step on an overhead line against its Fourier series, in volt of 100 | 0.00819 | 0.05 | pass |
| GR54 | ElectricalBlocks: short line against 60 sections, at 50 Hz | short line against 60 sections, at 50 Hz | 5.38e-10 | 1e-07 | pass |
| GR55 | ElectricalBlocks: two sources and a line stay in the load flow | two sources and a line stay in the load flow | 2.05e-13 | 1e-07 | pass |
| GR56 | ElectricalBlocks: field current of six machines against the printed 0.806 | field current of six machines against the printed 0.806 | 9.28e-05 | 0.001 | pass |
|  |  | without load, for both given fluxes | 2.22e-16 | 1e-13 | pass |
| GR57 | ElectricalBlocks: voltages, currents and saturation belong together | voltages, currents and saturation belong together | 1.14e-13 | 1e-12 | pass |
|  |  | slopes against small steps | 6.42e-07 | 1e-06 | pass |
| GR58 | ElectricalBlocks: GENQEC: at rest, also in its equivalent circuit | GENQEC: at rest, also in its equivalent circuit | 1.08e-15 | 1e-12 | pass |
|  |  | GENQEC: after a short circuit, against its equivalent circuit, K_w = 0.1 | 2.53e-12 | 1e-08 | pass |
|  |  | GENQEC: at rest, also in its equivalent circuit | 1.08e-15 | 1e-12 | pass |
|  |  | GENQEC: after a short circuit, against its equivalent circuit, K_w = 0.3 | 5.77e-09 | 1e-08 | pass |
|  |  | GENTPJ: after a short circuit, against the printed equations | 1.01e-11 | 1e-08 | pass |
|  |  | field winding alone with iron, after a short circuit | 9.25e-13 | 1e-08 | pass |
| GR59 | ElectricalBlocks: nine buses at rest with saturated machines | nine buses at rest with saturated machines | 7.16e-10 | 1e-08 | pass |
| GR60 | ElectricalBlocks: three machines in one block against three blocks | three machines in one block against three blocks | 0 | 1e-09 | pass |
| GR61 | ElectricalBlocks: a generator that begins at rest: change of its frequency in Hz | a generator that begins at rest: change of its frequency in Hz | 1.14e-13 | 1e-06 | pass |
|  |  | two generators share a load by their droop | 4.63e-10 | 1e-06 | pass |
| GR62 | ElectricalBlocks: torque from power and speed | torque from power and speed | 7.11e-15 | 1e-12 | pass |
| GR63 | ElectricalBlocks: currents into both ends of all lines, in eight stages | currents into both ends of all lines, in eight stages | 6.95e-15 | 1e-09 | pass |
|  |  | currents of all lines, with faults of one and two phases | 6.19e-15 | 1e-09 | pass |
| GR64 | ElectricalBlocks: two machines: eigenvalue against the formula | two machines: eigenvalue against the formula | 3.32e-11 | 1e-07 | pass |
|  |  | damping | 4.97e-14 | 1e-08 | pass |
|  |  | part of the lighter machine | 2.7e-12 | 1e-07 | pass |
|  |  | at rest | 3.33e-17 | 1e-12 | pass |
|  |  | one machine with its field against its linear equations | 4.88e-11 | 1e-06 | pass |
| GR65 | ElectricalBlocks: nine buses: speeds after a small change, against the linear model | nine buses: speeds after a small change, against the linear model | 5.11e-06 | 0.0001 | pass |
| GR66 | ElectricalBlocks: 118 buses, 24 machines: current that is missing at a bus, in three stages | 118 buses, 24 machines: current that is missing at a bus, in three stages | 1.8e-14 | 1e-09 | pass |
|  |  | currents of the lines from their equations | 3.18e-15 | 1e-10 | pass |
|  |  | 500 buses, 100 machines: current that is missing at a bus, in three stages | 1.93e-14 | 1e-09 | pass |
|  |  | currents of the lines from their equations | 3.8e-15 | 1e-10 | pass |
|  |  | it stays in its load flow | 2.82e-12 | 1e-07 | pass |
| HM01 | ElectricalBlocks: body behind a wall and a surface, temperature | body behind a wall and a surface, temperature | 2.63e-11 | 1e-09 | pass |
|  |  | heat flow through the meter | 1.05e-10 | 1e-08 | pass |
|  |  | difference at the surface | 1.05e-10 | 1e-08 | pass |
|  |  | heat that came in, less what is stored and what has left | 1.74e-10 | 1e-08 | pass |
|  |  | balance of the circuit | 7.41e-12 | 1e-09 | pass |
| HM02 | ElectricalBlocks: Cauer ladder, four layers, against a matrix exponential | Cauer ladder, four layers, against a matrix exponential | 9.86e-09 | 1e-07 | pass |
|  |  | heat into the case | 3.51e-11 | 1e-08 | pass |
|  |  | balance | 4.35e-13 | 1e-09 | pass |
| HM03 | ElectricalBlocks: Foster ladder against the sum of exponentials | Foster ladder against the sum of exponentials | 8.7e-11 | 1e-08 | pass |
|  |  | balance | 1.31e-12 | 1e-09 | pass |
|  |  | Foster and Cauer ladder with one impedance, pulses of power | 1.62e-09 | 1e-08 | pass |
| HM04 | ElectricalBlocks: heat sink cools in still air | heat sink cools in still air | 4.31e-11 | 1e-09 | pass |
|  |  | its heat flow | 1.29e-10 | 1e-07 | pass |
|  |  | difference at a constant loss | 2.36e-10 | 1e-08 | pass |
| HM05 | ElectricalBlocks: heat sink with a fan that goes faster | heat sink with a fan that goes faster | 8.89e-12 | 1e-09 | pass |
|  |  | its balance while the speed of the air rises | 2.25e-16 | 1e-09 | pass |
| HM06 | ElectricalBlocks: resistor at a sine warms a body, rise of the temperature | resistor at a sine warms a body, rise of the temperature | 2.77e-10 | 1e-07 | pass |
|  |  | heat that has passed the meter | 2.77e-10 | 1e-08 | pass |
|  |  | balance | 3.59e-14 | 1e-09 | pass |
| HM07 | ElectricalBlocks: drive with gear and twisting shaft, both speeds | drive with gear and twisting shaft, both speeds | 4.18e-10 | 1e-08 | pass |
|  |  | angle of the drum | 3.13e-11 | 1e-08 | pass |
|  |  | torque in the shaft | 1.21e-09 | 1e-08 | pass |
|  |  | work through the meter | 2.27e-11 | 1e-08 | pass |
|  |  | balance | 1.26e-10 | 1e-09 | pass |
| HM08 | ElectricalBlocks: pinion, rack, mass and spring, speed | pinion, rack, mass and spring, speed | 1.07e-11 | 1e-08 | pass |
|  |  | position | 4.24e-12 | 1e-08 | pass |
|  |  | balance | 4.01e-11 | 1e-09 | pass |
| HM09 | ElectricalBlocks: wheel behind a spring at a shaft that swings | wheel behind a spring at a shaft that swings | 7.28e-10 | 1e-07 | pass |
|  |  | torque that the hand needs | 6.28e-10 | 1e-07 | pass |
| HM10 | ElectricalBlocks: box on the floor, moment at which it rests, in seconds | box on the floor, moment at which it rests, in seconds | 1.53e-09 | 1e-08 | pass |
|  |  | its way | 5.78e-11 | 1e-08 | pass |
|  |  | its energy is all lost | 9.85e-12 | 1e-08 | pass |
|  |  | balance | 9.85e-12 | 1e-09 | pass |
| HM11 | ElectricalBlocks: wheel with dry friction against the shaft of the machine library | wheel with dry friction against the shaft of the machine library | 3.75e-10 | 1e-07 | pass |
|  |  | balance | 1.17e-12 | 1e-09 | pass |
| HM12 | ElectricalBlocks: box that sticks and slips, all moments in 4 jumps, in seconds | box that sticks and slips, all moments in 4 jumps, in seconds | 1.78e-10 | 1e-07 | pass |
|  |  | speed in the last of them | 1.29e-09 | 1e-06 | pass |
|  |  | balance | 5.14e-11 | 1e-09 | pass |
|  |  | wheel that sticks and slips, all moments in 4 jumps, in seconds | 1.78e-10 | 1e-07 | pass |
|  |  | speed in the last of them | 1.29e-09 | 1e-06 | pass |
|  |  | balance | 5.14e-11 | 1e-09 | pass |
| HM13 | ElectricalBlocks: box at a spring stays after half a swing, start 0.025 m | box at a spring stays after half a swing, start 0.025 m | 0 | 1e-07 | pass |
|  |  | box at a spring stays after half a swing, start 0.035 m | 1.8e-10 | 1e-07 | pass |
|  |  | box at a spring stays after half a swing, start 0.045 m | 1.93e-10 | 1e-07 | pass |
| HM14 | ElectricalBlocks: clutch, moment at which both wheels turn alike, in seconds | clutch, moment at which both wheels turn alike, in seconds | 1.11e-16 | 1e-08 | pass |
|  |  | their speed then | 4.44e-16 | 1e-09 | pass |
|  |  | moment at which it gives way, in seconds | 1.11e-16 | 1e-07 | pass |
|  |  | both speeds at the end | 8.88e-16 | 1e-07 | pass |
|  |  | balance | 6.44e-16 | 1e-09 | pass |
| HM15 | ElectricalBlocks: brake, start at 40.0 rad/s, load 0.0 N*m, moment of rest in seconds | brake, start at 40.0 rad/s, load 0.0 N*m, moment of rest in seconds | 2.5e-10 | 1e-07 | pass |
|  |  | balance | 1.6e-15 | 1e-09 | pass |
|  |  | brake, start at 0.0 rad/s, load 0.0 N*m, moment of rest in seconds | 0 | 1e-07 | pass |
|  |  | brake, start at 0.0 rad/s, load -1.0 N*m, moment of rest in seconds | 5e-11 | 1e-07 | pass |
|  |  | balance | 1.01e-17 | 1e-09 | pass |
|  |  | brake, start at -40.0 rad/s, load 0.0 N*m, moment of rest in seconds | 2.5e-10 | 1e-07 | pass |
|  |  | balance | 1.6e-15 | 1e-09 | pass |
| HM16 | ElectricalBlocks: ball between two stops, position after ten bounces | ball between two stops, position after ten bounces | 1.62e-10 | 1e-07 | pass |
|  |  | deepest point in a stop | 4.59e-08 | 0.001 | pass |
|  |  | balance | 3.13e-11 | 1e-09 | pass |
| HM17 | ElectricalBlocks: ball between two stops with a damper, speed after 4 bounces | ball between two stops with a damper, speed after 4 bounces | 2.92e-12 | 1e-07 | pass |
|  |  | balance | 1.91e-12 | 1e-09 | pass |
| HM18 | ElectricalBlocks: pressed against the upper stop, then the lower one: positions | pressed against the upper stop, then the lower one: positions | 7.87e-13 | 1e-07 | pass |
|  |  | balance | 7.93e-11 | 1e-09 | pass |
| HM19 | ElectricalBlocks: motor with gear, load, friction and heat: moment at which the load leaves | motor with gear, load, friction and heat: moment at which the load leaves | 4.75e-13 | 1e-08 | pass |
|  |  | current at the end, against separate equations | 5.62e-11 | 1e-07 | pass |
|  |  | speed at the end, against separate equations | 4.78e-13 | 1e-07 | pass |
|  |  | way at the end, against separate equations | 3.76e-13 | 1e-07 | pass |
|  |  | rise of the winding at the end, against separate equations | 2.98e-11 | 1e-07 | pass |
|  |  | rise of the sink at the end, against separate equations | 7.3e-11 | 1e-07 | pass |
|  |  | balance | 2.23e-15 | 1e-09 | pass |
| HM20 | ElectricalBlocks: box on a cart, moment at which it no longer slips, in seconds | box on a cart, moment at which it no longer slips, in seconds | 0 | 1e-07 | pass |
|  |  | moment at which both stop, in seconds | 4.44e-16 | 1e-07 | pass |
|  |  | balance | 3.37e-16 | 1e-09 | pass |
| HM21 | ElectricalBlocks: transformer on a core, voltage of the load | transformer on a core, voltage of the load | 3.58e-16 | 1e-07 | pass |
|  |  | current of the supply | 9.71e-16 | 1e-07 | pass |
|  |  | balance | 3.86e-12 | 1e-09 | pass |
|  |  | transformer on a core behind a bridge, voltage of the load | 1.89e-09 | 1e-07 | pass |
|  |  | current of the supply | 3.53e-10 | 1e-07 | pass |
|  |  | balance | 3.44e-10 | 1e-09 | pass |
| HM22 | ElectricalBlocks: coil on a core with a gap and eddy currents, flux | coil on a core with a gap and eddy currents, flux | 9.75e-11 | 1e-08 | pass |
|  |  | flux of the meter | 9.75e-11 | 1e-08 | pass |
|  |  | current | 4.62e-11 | 1e-08 | pass |
|  |  | balance | 8.09e-13 | 1e-09 | pass |
| HM23 | ElectricalBlocks: magnet and air gap at rest, flux density | magnet and air gap at rest, flux density | 2.22e-16 | 1e-12 | pass |
| HM24 | ElectricalBlocks: flux of a magnet builds up against a shorted winding | flux of a magnet builds up against a shorted winding | 9.28e-11 | 1e-08 | pass |
|  |  | current of the winding | 9.21e-11 | 1e-08 | pass |
|  |  | balance | 1.8e-11 | 1e-09 | pass |
| HM25 | ElectricalBlocks: flux from a source | flux from a source | 1.39e-10 | 1e-08 | pass |
|  |  | magnetomotive force of a sine at a core with eddy currents | 2.01e-10 | 1e-07 | pass |
| HM26 | ElectricalBlocks: solenoid that is held, current of its turns | solenoid that is held, current of its turns | 9.74e-11 | 1e-08 | pass |
|  |  | force | 1.95e-10 | 1e-08 | pass |
|  |  | balance | 2e-12 | 1e-09 | pass |
| HM27 | ElectricalBlocks: solenoid with mass and spring: gap at the end, in mm | solenoid with mass and spring: gap at the end, in mm | 9.21e-12 | 1e-07 | pass |
|  |  | speed | 4.97e-12 | 1e-07 | pass |
|  |  | balance | 3.07e-12 | 1e-09 | pass |
|  |  | force at home | 7.65e-10 | 1e-06 | pass |
| HM28 | ElectricalBlocks: piezo stack moves a mass, stroke | piezo stack moves a mass, stroke | 1.77e-12 | 1e-08 | pass |
|  |  | voltage inside | 1e-12 | 1e-08 | pass |
|  |  | balance | 5.54e-13 | 1e-09 | pass |
|  |  | stroke at rest, as in the data sheet | 2.56e-12 | 1e-07 | pass |
| HM29 | ElectricalBlocks: piezo bender in parallel, charge per force | piezo bender in parallel, charge per force | 9.86e-14 | 1e-07 | pass |
|  |  | balance | 2.12e-10 | 1e-09 | pass |
|  |  | piezo bender in series, charge per force | 1.86e-13 | 1e-07 | pass |
|  |  | balance | 1.39e-12 | 1e-09 | pass |
|  |  | piezo stack, charge per force | 2.55e-15 | 1e-07 | pass |
|  |  | balance | 7.29e-11 | 1e-09 | pass |
|  |  | piezo table, angle at rest | 1.15e-14 | 1e-07 | pass |
| HM30 | ElectricalBlocks: actuator, speed with a torque that follows | actuator, speed with a torque that follows | 6.16e-15 | 1e-08 | pass |
|  |  | balance | 7.87e-15 | 1e-09 | pass |
|  |  | torque and speed at the largest power, against separate equations | 2.66e-11 | 1e-07 | pass |
|  |  | current for it | 3.59e-08 | 1e-06 | pass |
|  |  | moment at which it is on again, in seconds | 9.57e-15 | 1e-09 | pass |
|  |  | the actuator in a line gives the same | 6.16e-15 | 1e-08 | pass |
| HM31 | ElectricalBlocks: linear motor in star against the turning machine, speed | linear motor in star against the turning machine, speed | 8.23e-12 | 1e-07 | pass |
|  |  | force | 2.33e-11 | 1e-07 | pass |
|  |  | balance | 3.19e-13 | 1e-09 | pass |
|  |  | linear motor in delta against the turning machine, speed | 5.05e-12 | 1e-07 | pass |
|  |  | force | 3.43e-11 | 1e-07 | pass |
|  |  | balance | 5.07e-14 | 1e-09 | pass |
| HM32 | ElectricalBlocks: thermocouple, voltage at a load | thermocouple, voltage at a load | 3.7e-16 | 1e-12 | pass |
| HM33 | ElectricalBlocks: Peltier element, temperature of the cold face | Peltier element, temperature of the cold face | 5.04e-11 | 1e-09 | pass |
|  |  | electric power against the two heats | 4.4e-16 | 1e-12 | pass |
|  |  | heat into the sink at the end | 2.74e-05 | 0.001 | pass |
|  |  | balance | 6.77e-12 | 1e-09 | pass |
| HM34 | ElectricalBlocks: accelerometer at a sudden acceleration | accelerometer at a sudden acceleration | 9.13e-10 | 1e-08 | pass |
|  |  | voltage at a load | 2.11e-10 | 1e-08 | pass |
|  |  | balance | 4.58e-13 | 1e-09 | pass |
| HM35 | ElectricalBlocks: gyro at a sudden rotation, voltage at a load | gyro at a sudden rotation, voltage at a load | 5.08e-11 | 1e-08 | pass |
| HM36 | ElectricalBlocks: quarter bridge of strain gauges against four resistors | quarter bridge of strain gauges against four resistors | 8.92e-06 | 2e-05 | pass |
|  |  | half bridge of strain gauges against four resistors | 5.63e-08 | 2e-05 | pass |
|  |  | full bridge of strain gauges against four resistors | 1.15e-10 | 1e-09 | pass |
|  |  | example of the lecture notes, in mV | 0.000511 | 0.005 | pass |
|  |  | pressure transducer | 3.5e-10 | 1e-09 | pass |
| HM37 | ElectricalBlocks: proximity sensor that closes, both moments, in seconds | proximity sensor that closes, both moments, in seconds | 2.25e-11 | 1e-08 | pass |
|  |  | proximity sensor that opens, both moments, in seconds | 2.25e-11 | 1e-08 | pass |
| HM38 | ElectricalBlocks: motor put together from windings and a rotor, against the machine: speed | motor put together from windings and a rotor, against the machine: speed | 9.32e-12 | 1e-07 | pass |
|  |  | torque | 1.26e-11 | 1e-07 | pass |
|  |  | current | 1.83e-11 | 1e-07 | pass |
|  |  | balance | 3.51e-13 | 1e-09 | pass |
| MD01 | ElectricalBlocks: shaft with two machines against the exact solution | shaft with two machines against the exact solution | 3.04e-11 | 1e-08 | pass |
|  |  | its energy balance | 2.46e-12 | 1e-09 | pass |
|  |  | shaft that dry friction stops and holds, exact solution | 3.55e-16 | 1e-08 | pass |
|  |  | its energy balance | 2.79e-16 | 1e-09 | pass |
| MD02 | ElectricalBlocks: induction machine with a cage, against phases | induction machine with a cage, against phases | 7.14e-10 | 1e-06 | pass |
|  |  | its energy balance | 9.59e-11 | 1e-09 | pass |
|  |  | induction machine with a saturated cage, against phases | 5.63e-11 | 1e-06 | pass |
|  |  | its energy balance | 2.75e-10 | 1e-09 | pass |
|  |  | induction machine with a wound rotor, against phases | 1.14e-09 | 1e-06 | pass |
|  |  | its energy balance | 1.03e-10 | 1e-09 | pass |
|  |  | permanent-magnet machine, no saliency, against phases | 3.67e-09 | 1e-06 | pass |
|  |  | its energy balance | 8.82e-11 | 1e-09 | pass |
|  |  | permanent-magnet machine with saliency, against phases | 3.97e-10 | 1e-06 | pass |
|  |  | its energy balance | 2.51e-10 | 1e-09 | pass |
|  |  | synchronous reluctance machine, against phases | 2.41e-09 | 1e-06 | pass |
|  |  | its energy balance | 1.42e-10 | 1e-09 | pass |
|  |  | machine with magnets and field winding, against phases | 1.12e-09 | 1e-06 | pass |
|  |  | its energy balance | 2.06e-10 | 1e-09 | pass |
|  |  | brushless DC machine, against phases | 9.09e-09 | 1e-06 | pass |
|  |  | its energy balance | 7.36e-13 | 1e-09 | pass |
| MD03 | ElectricalBlocks: torque of 6 machines against the change of the coenergy | torque of 6 machines against the change of the coenergy | 5.48e-14 | 1e-12 | pass |
| MD04 | ElectricalBlocks: current and torque at 10 points against the equivalent circuit | current and torque at 10 points against the equivalent circuit | 1.38e-08 | 1e-07 | pass |
|  |  | slip, speed of the field and rotor flux, measured | 2.23e-10 | 1e-07 | pass |
|  |  | active, reactive and mechanical power, measured | 8.87e-10 | 1e-07 | pass |
| MD05 | ElectricalBlocks: magnetising current at 5 points of the curve | magnetising current at 5 points of the curve | 1.28e-08 | 1e-07 | pass |
| MD06 | ElectricalBlocks: voltage, current and torque at 12 points | voltage, current and torque at 12 points | 1.55e-09 | 1e-07 | pass |
| MD07 | ElectricalBlocks: torque over one step against 2 k I | torque over one step against 2 k I | 2.22e-16 | 1e-12 | pass |
|  |  | first harmonic of its voltage | 1.11e-07 | 1e-06 | pass |
| MD08 | ElectricalBlocks: machine fed with 200 periods of pulses, against phases | machine fed with 200 periods of pulses, against phases | 2.36e-14 | 1e-06 | pass |
|  |  | energy balance of machine and shaft | 1.09e-14 | 1e-09 | pass |
|  |  | torque from the measured currents d and q | 6.69e-16 | 1e-12 | pass |
| MD09 | ElectricalBlocks: current after a step at rest, against 1 - exp(-bandwidth k T) | current after a step at rest, against 1 - exp(-bandwidth k T) | 6e-15 | 1e-09 | pass |
| MD10 | ElectricalBlocks: currents at high speed against the exact sampled model | currents at high speed against the exact sampled model | 1.75e-10 | 1e-08 | pass |
|  |  | with one period to calculate | 1.75e-10 | 1e-08 | pass |
|  |  | without feedforward, with priority for q | 3.52e-11 | 1e-08 | pass |
|  |  | samples at the limit after the reference is possible again | 0 | 0 | pass |
| MD11 | ElectricalBlocks: best currents at 176 points against a search | best currents at 176 points against a search | 5.49e-14 | 1e-09 | pass |
| MD12 | ElectricalBlocks: speed, load step and limit against the exact recursion | speed, load step and limit against the exact recursion | 7.35e-14 | 1e-08 | pass |
| MD13 | ElectricalBlocks: synchronous drive: mean torque, pulses against average | synchronous drive: mean torque, pulses against average | 0.000587 | 0.001 | pass |
|  |  | mean speed | 4.44e-07 | 0.001 | pass |
|  |  | the same made of single blocks | 0 | 1e-12 | pass |
|  |  | torque estimator against the machine | 5.27e-16 | 1e-12 | pass |
|  |  | synchronous drive with a weakened field: mean torque, pulses against average | 4.2e-05 | 0.001 | pass |
|  |  | mean speed | 1.55e-06 | 0.001 | pass |
|  |  | the same made of single blocks | 0 | 1e-12 | pass |
|  |  | torque estimator against the machine | 1.04e-15 | 1e-12 | pass |
| MD14 | ElectricalBlocks: rotor flux and torque at the start on the mains, 10 kHz | rotor flux and torque at the start on the mains, 10 kHz | 8.23e-05 | 0.001 | pass |
|  |  | what is left of the error at 20 kHz | 0.25 | 0.3 | pass |
| MD15 | ElectricalBlocks: induction drive: mean torque, pulses against average | induction drive: mean torque, pulses against average | 1.73e-05 | 0.001 | pass |
|  |  | mean speed | 1.77e-06 | 0.001 | pass |
|  |  | the same made of single blocks | 0 | 1e-12 | pass |
|  |  | flux that the observer finds | 0.000368 | 0.001 | pass |
|  |  | torque that is asked for | 0.000649 | 0.001 | pass |
|  |  | induction drive with least current and a weakened field: mean torque, pulses against average | 5.66e-05 | 0.001 | pass |
|  |  | mean speed | 1.04e-06 | 0.001 | pass |
|  |  | the same made of single blocks | 0 | 1e-12 | pass |
|  |  | flux that the observer finds | 0.000266 | 0.001 | pass |
|  |  | torque that is asked for | 0.000581 | 0.001 | pass |
| MD16 | ElectricalBlocks: voltages during and after the ramp, against a formula | voltages during and after the ramp, against a formula | 5.49e-11 | 1e-09 | pass |
|  |  | speed under load against the equivalent circuit | 2.87e-05 | 0.001 | pass |
| MD17 | ElectricalBlocks: wrong valves in 1440 positions | wrong valves in 1440 positions | 0 | 0 | pass |
|  |  | speed with a duty cycle of 1.0, without commutation | 0.0243 | 0.05 | pass |
|  |  | speed with a duty cycle of 0.6, without commutation | 0.0237 | 0.05 | pass |
| MD18 | ElectricalBlocks: 184 switching instants against logarithms, in seconds | 184 switching instants against logarithms, in seconds | 1.06e-13 | 1e-09 | pass |
| MD19 | ElectricalBlocks: three currents after a step at rest, against 1 - exp(-bandwidth k T) | three currents after a step at rest, against 1 - exp(-bandwidth k T) | 4.96e-14 | 1e-09 | pass |
|  |  | at high speed and with limits, against the exact sampled model | 1.05e-10 | 1e-08 | pass |
|  |  | with one period to calculate | 1.01e-10 | 1e-08 | pass |
| MD20 | ElectricalBlocks: best field current at 120 points against a search | best field current at 120 points against a search | 3.95e-13 | 1e-09 | pass |
|  |  | all three currents at 8 points against a search | 5.41e-11 | 1e-06 | pass |
| MD21 | ElectricalBlocks: drive with field winding: mean torque, pulses against average | drive with field winding: mean torque, pulses against average | 1.66e-05 | 0.001 | pass |
|  |  | mean speed | 1.19e-07 | 0.001 | pass |
|  |  | mean field current, by the largest one | 9.37e-05 | 0.001 | pass |
|  |  | the same made of single blocks | 0 | 1e-12 | pass |
|  |  | drive with field winding, field weakened: mean torque, pulses against average | 0.000257 | 0.001 | pass |
|  |  | mean speed | 2.03e-05 | 0.001 | pass |
|  |  | mean field current, by the largest one | 0.000488 | 0.001 | pass |
|  |  | the same made of single blocks | 0 | 1e-12 | pass |
| MD22 | ElectricalBlocks: current of a DC machine against the exact recursion | current of a DC machine against the exact recursion | 1.32e-14 | 1e-08 | pass |
|  |  | voltage of a capacitor against the exact recursion | 6.39e-16 | 1e-08 | pass |
| MD23 | ElectricalBlocks: brushless machine at rest against 1 - exp(-bandwidth k T) | brushless machine at rest against 1 - exp(-bandwidth k T) | 8.14e-12 | 1e-09 | pass |
|  |  | torque by twice voltage constant and reference, upper valve pulsed | 0.0421 | 0.07 | pass |
|  |  | torque by twice voltage constant and reference, both pulsed | 0.0298 | 0.07 | pass |
|  |  | torque by twice voltage constant and reference, both pulsed, braking | 0.045 | 0.07 | pass |
| MD24 | ElectricalBlocks: samples of 12000 with another valve than by hand | samples of 12000 with another valve than by hand | 0 | 0 | pass |
|  |  | torque against the exact solution | 1.21e-12 | 1e-06 | pass |
|  |  | way beyond the band by the largest change in one period | 0.881 | 1 | pass |
|  |  | the same way at twice the frequency | 0.445 | 0.7 | pass |
| MD25 | ElectricalBlocks: direct torque control with space vectors: mean torque, pulses against average | direct torque control with space vectors: mean torque, pulses against average | 3.18e-06 | 0.001 | pass |
|  |  | mean speed | 7.16e-07 | 0.001 | pass |
|  |  | torque that is asked for | 0.000478 | 0.005 | pass |
|  |  | flux of the stator that it finds | 0.00033 | 0.005 | pass |
|  |  | the same with a weakened field: mean torque, pulses against average | 4.04e-05 | 0.001 | pass |
|  |  | mean speed | 8.89e-09 | 0.001 | pass |
|  |  | torque that is asked for | 0.000497 | 0.005 | pass |
|  |  | flux of the stator that it finds | 0.00054 | 0.005 | pass |
|  |  | largest current by its limit, while the flux is built up | 0.955 | 1.02 | pass |
|  |  | part of a torque step that is missing after 2 ms | 0.0512 | 0.1 | pass |
|  |  | and after 40 ms | 7.83e-05 | 0.005 | pass |
| MD26 | ElectricalBlocks: 327 steps of an encoder that turns back, times in seconds | 327 steps of an encoder that turns back, times in seconds | 3.33e-16 | 1e-12 | pass |
|  |  | angle of the decoder, error by one step | 0.5 | 0.5 | pass |
|  |  | its speed against the exact times of the edges | 1.19e-13 | 1e-09 | pass |
|  |  | before the index, the angle within a step | 0.5 | 0.5 | pass |
| MD27 | ElectricalBlocks: three Hall sensors at the same shaft, times in seconds | three Hall sensors at the same shaft, times in seconds | 5.55e-17 | 1e-12 | pass |
|  |  | angle of the decoder, error by a sixth of a turn | 1 | 1.01 | pass |
|  |  | sensors out of place, times in seconds | 1.11e-16 | 1e-12 | pass |
|  |  | decoder at constant speeds, both directions | 3.49e-10 | 1e-09 | pass |
| MD28 | ElectricalBlocks: voltages of a turning resolver against complex numbers | voltages of a turning resolver against complex numbers | 9.75e-11 | 1e-07 | pass |
|  |  | its energy balance | 6.47e-10 | 1e-09 | pass |
|  |  | position sensor with errors against formulas of first order | 5.43e-05 | 0.001 | pass |
| MD29 | ElectricalBlocks: step of the angle against the loop of second order | step of the angle against the loop of second order | 2.22e-10 | 1e-06 | pass |
|  |  | lag while the shaft slows down and turns back | 3.89e-10 | 1e-06 | pass |
|  |  | the same with a resolver, on average | 0.000156 | 0.001 | pass |
|  |  | lag of its speed | 1.44e-09 | 1e-06 | pass |
|  |  | the same with a resolver, on average | 0.000232 | 0.02 | pass |
| MD30 | ElectricalBlocks: speed of a drive that turns back, encoder and decoder against true angle | speed of a drive that turns back, encoder and decoder against true angle | 0.00582 | 0.01 | pass |
|  |  | speed of a drive that turns back, resolver and converter against true angle | 0.00746 | 0.01 | pass |
|  |  | speed of a drive that turns back, inductive sensor and converter against true angle | 0.00774 | 0.01 | pass |
| MD31 | ElectricalBlocks: brushless drive that turns back, Hall sensors against true angle | brushless drive that turns back, Hall sensors against true angle | 0.00741 | 0.02 | pass |
| MD32 | ElectricalBlocks: DC motor, field: magnets, against one matrix equation | DC motor, field: magnets, against one matrix equation | 3e-16 | 1e-07 | pass |
|  |  | energy balance with the shaft | 1.94e-12 | 1e-09 | pass |
|  |  | DC motor, field: separate, against one matrix equation | 4.14e-16 | 1e-07 | pass |
|  |  | energy balance with the shaft | 2.89e-13 | 1e-09 | pass |
|  |  | DC motor, field: shunt, against one matrix equation | 4.61e-16 | 1e-07 | pass |
|  |  | energy balance with the shaft | 1.31e-12 | 1e-09 | pass |
|  |  | DC motor, field: series, against one matrix equation | 5.17e-16 | 1e-07 | pass |
|  |  | energy balance with the shaft | 1.22e-12 | 1e-09 | pass |
|  |  | DC motor, field: compound, against one matrix equation | 3.44e-15 | 1e-07 | pass |
|  |  | energy balance with the shaft | 3.34e-12 | 1e-09 | pass |
|  |  | DC motor, field: compound, fields against each other, against one matrix equation | 3.67e-15 | 1e-07 | pass |
|  |  | energy balance with the shaft | 4.81e-13 | 1e-09 | pass |
|  |  | DC motor at a bridge with a dead time, against the matrix equation | 1.49e-16 | 1e-06 | pass |
|  |  | energy balance with bridge and shaft | 8.38e-16 | 1e-07 | pass |
|  |  | universal motor at 50 Hz against phasors | 1.02e-08 | 1e-05 | pass |
| MD33 | ElectricalBlocks: induction motor, star, against the machine with signals | induction motor, star, against the machine with signals | 3.18e-08 | 1e-06 | pass |
|  |  | energy balance with inverter and shaft | 6.04e-16 | 1e-07 | pass |
|  |  | induction motor, delta, against the machine with signals | 1.38e-08 | 1e-06 | pass |
|  |  | energy balance with inverter and shaft | 2.86e-16 | 1e-07 | pass |
|  |  | induction motor with slip rings, against the machine with signals | 2.69e-08 | 1e-06 | pass |
|  |  | energy balance with inverter and shaft | 2.28e-15 | 1e-07 | pass |
| MD34 | ElectricalBlocks: permanent-magnet motor, star, against the machine with signals | permanent-magnet motor, star, against the machine with signals | 3.93e-07 | 1e-06 | pass |
|  |  | energy balance with inverter and shaft | 1.56e-14 | 1e-07 | pass |
|  |  | permanent-magnet motor, delta, against the machine with signals | 4.81e-08 | 1e-06 | pass |
|  |  | energy balance with inverter and shaft | 2.55e-15 | 1e-07 | pass |
|  |  | permanent-magnet motor, faster than its supply, against the machine with signals | 3.23e-08 | 1e-06 | pass |
|  |  | energy balance with inverter and shaft | 3.86e-13 | 1e-07 | pass |
| MD35 | ElectricalBlocks: brushless motor, star, against the machine with signals | brushless motor, star, against the machine with signals | 2.98e-08 | 1e-06 | pass |
|  |  | energy balance with inverter and shaft | 1.75e-15 | 1e-07 | pass |
|  |  | brushless motor, delta, against the machine with signals | 6.97e-09 | 1e-06 | pass |
|  |  | energy balance with inverter and shaft | 4.84e-16 | 1e-07 | pass |
| MD36 | ElectricalBlocks: motor with one phase, against phase quantities | motor with one phase, against phase quantities | 3.6e-11 | 1e-06 | pass |
|  |  | energy balance | 1.71e-11 | 1e-09 | pass |
|  |  | motor with two phases, against phase quantities | 6.78e-10 | 1e-06 | pass |
|  |  | energy balance | 2.37e-10 | 1e-09 | pass |
|  |  | motor with four phases, against phase quantities | 1.52e-10 | 1e-06 | pass |
|  |  | energy balance | 6.38e-11 | 1e-09 | pass |
|  |  | motor with five phases, against phase quantities | 3.07e-10 | 1e-06 | pass |
|  |  | energy balance | 6.04e-11 | 1e-09 | pass |
|  |  | motor with five phases in delta, against phase quantities | 3.55e-10 | 1e-06 | pass |
|  |  | energy balance | 1.4e-10 | 1e-09 | pass |
|  |  | motor with six phases, against phase quantities | 3.07e-10 | 1e-06 | pass |
|  |  | energy balance | 1.12e-10 | 1e-09 | pass |
|  |  | motor with two stars, against phase quantities | 5.19e-12 | 1e-06 | pass |
|  |  | energy balance | 1.7e-12 | 1e-09 | pass |
|  |  | motor with two stars with neutral, against phase quantities | 6.39e-12 | 1e-06 | pass |
|  |  | energy balance | 5.13e-13 | 1e-09 | pass |
| MD37 | ElectricalBlocks: motor for one phase, separate windings, against phase quantities | motor for one phase, separate windings, against phase quantities | 9.55e-11 | 1e-06 | pass |
|  |  | energy balance | 6.15e-11 | 1e-08 | pass |
|  |  | motor for one phase, run capacitor, against phase quantities | 7.65e-10 | 1e-06 | pass |
|  |  | energy balance | 1.53e-12 | 1e-08 | pass |
|  |  | motor for one phase, start capacitor, against phase quantities | 1.45e-08 | 1e-06 | pass |
|  |  | energy balance | 5.2e-11 | 1e-08 | pass |
|  |  | speed at which the centrifugal switch opens | 2.22e-16 | 1e-09 | pass |
|  |  | current of the auxiliary winding after that | 0 | 1e-09 | pass |
|  |  | main winding alone, against two fields that turn against each other | 7.56e-07 | 0.0001 | pass |
| MD38 | ElectricalBlocks: field-oriented: mean torque, pulses against average | field-oriented: mean torque, pulses against average | 6.05e-05 | 0.002 | pass |
|  |  | mean speed | 7.39e-06 | 0.001 | pass |
|  |  | torque that is asked for, average | 0.00118 | 0.01 | pass |
|  |  | largest distance of the torque from its mean, average, in N*m | 0.000763 | 0.05 | pass |
|  |  | direct: distance from the mean by the width of that range | 0.739 | 1 | pass |
|  |  | mean torque against the field-oriented one | 0.000337 | 0.01 | pass |
| MD39 | ElectricalBlocks: reluctance machine, formula, against a form with currents as states | reluctance machine, formula, against a form with currents as states | 1.36e-11 | 1e-06 | pass |
|  |  | energy balance | 1.23e-12 | 1e-08 | pass |
|  |  | reluctance machine, table, against a form with currents as states | 8.5e-09 | 1e-06 | pass |
|  |  | energy balance | 1.99e-11 | 1e-08 | pass |
|  |  | reluctance machine, five phases, against a form with currents as states | 2.87e-11 | 1e-06 | pass |
|  |  | energy balance | 3.15e-12 | 1e-08 | pass |
| MD40 | ElectricalBlocks: commutation at exact angles, in seconds | commutation at exact angles, in seconds | 1.74e-10 | 1e-09 | pass |
|  |  | current beyond its band, one valve and both | 5.19e-13 | 1e-09 | pass |
|  |  | regulator at a coil against 1 - exp(-bandwidth k T) | 9.84e-16 | 1e-09 | pass |
|  |  | pulses of all phases against single modulators | 0 | 0 | pass |
|  |  | energy balance | 1.03e-09 | 1e-06 | pass |
| MD41 | ElectricalBlocks: stepper motor with two windings against phase quantities | stepper motor with two windings against phase quantities | 1.03e-09 | 1e-06 | pass |
|  |  | energy balance | 2.34e-11 | 1e-08 | pass |
|  |  | stepper motor with four halves against phase quantities | 8.12e-14 | 1e-06 | pass |
|  |  | energy balance | 2.85e-13 | 1e-08 | pass |
| MD42 | ElectricalBlocks: micro steps forward and back: distance from the exact place, in steps | micro steps forward and back: distance from the exact place, in steps | 6.65e-05 | 0.03 | pass |
|  |  | full steps under load forward and back: distance from the exact place, in steps | 0.000264 | 0.03 | pass |
|  |  | four halves, half steps forward and back: distance from the exact place, in steps | 0.000143 | 0.03 | pass |
|  |  | wrong places in the sequences of full and half steps | 0 | 0 | pass |
| MD43 | ElectricalBlocks: wanted angle of a servo from its pulses, in rad | wanted angle of a servo from its pulses, in rad | 4.6e-14 | 1e-12 | pass |
|  |  | angle at which it stands under load, in rad | 0.00288 | 0.005 | pass |
|  |  | moment at which missing pulses are noticed, in seconds | 1.11e-16 | 1e-12 | pass |
| MD44 | ElectricalBlocks: smooth curve: distance from its points | smooth curve: distance from its points | 1.11e-16 | 1e-15 | pass |
|  |  | its slope and its area against differences | 2.17e-10 | 1e-06 | pass |
| MD45 | ElectricalBlocks: flux between the points of the default table, every 40 A | flux between the points of the default table, every 40 A | 0.00223 | 0.01 | pass |
|  |  | with points every 10 A | 7.57e-05 | 0.0001 | pass |
|  |  | flux and back to the currents at 500 points | 3.09e-13 | 1e-11 | pass |
|  |  | currents and torque against the change of the energy | 3.17e-08 | 1e-06 | pass |
| MD46 | ElectricalBlocks: machine from tables, with ripple, all currents q, against phases | machine from tables, with ripple, all currents q, against phases | 6.41e-10 | 1e-06 | pass |
|  |  | its energy balance | 2.8e-11 | 1e-09 | pass |
|  |  | machine from tables, with ripple, half a table, against phases | 4.13e-10 | 1e-06 | pass |
|  |  | its energy balance | 1.8e-11 | 1e-09 | pass |
|  |  | table of straight lines against constant inductances | 1.39e-14 | 1e-06 | pass |
| MD47 | ElectricalBlocks: torque of its own table at the points of the table | torque of its own table at the points of the table | 2.34e-13 | 1e-11 | pass |
|  |  | a run with it: energy balance | 3.21e-11 | 1e-09 | pass |
| MD48 | ElectricalBlocks: induction machine, smooth curve, against phases | induction machine, smooth curve, against phases | 4.42e-10 | 1e-06 | pass |
|  |  | energy balance | 7.48e-11 | 1e-09 | pass |
|  |  | synchronous machine with field and dampers, against phases | 5.24e-09 | 1e-06 | pass |
|  |  | energy balance | 9.47e-12 | 1e-09 | pass |
|  |  | saturated, with and without dampers, against phases | 4.18e-09 | 1e-06 | pass |
|  |  | energy balance | 3.67e-11 | 1e-09 | pass |
|  |  | with two stars, against phases | 1.84e-09 | 1e-06 | pass |
|  |  | energy balance | 1.24e-11 | 1e-09 | pass |
|  |  | with two stars, saturated, against phases | 2.04e-09 | 1e-06 | pass |
|  |  | energy balance | 5.88e-12 | 1e-09 | pass |
| MD49 | ElectricalBlocks: currents and torque of synchronous machines with iron loss | currents and torque of synchronous machines with iron loss | 2.33e-15 | 1e-11 | pass |
|  |  | copper loss, iron loss and their sum | 8.44e-15 | 1e-11 | pass |
|  |  | currents and torque of an induction machine with iron loss | 8.57e-10 | 1e-07 | pass |
|  |  | copper loss, iron loss and their sum | 5.93e-09 | 1e-07 | pass |
| MD50 | ElectricalBlocks: 6 warm machines against machines with more resistance | 6 warm machines against machines with more resistance | 0 | 1e-13 | pass |
| MD51 | ElectricalBlocks: stepper motor driver, two windings, micro steps, against single bridges | stepper motor driver, two windings, micro steps, against single bridges | 0 | 1e-05 | pass |
|  |  | energy balance | 1.19e-10 | 1e-06 | pass |
|  |  | stepper motor driver, four halves, half steps, against single bridges | 5.57e-08 | 1e-05 | pass |
|  |  | energy balance | 7.21e-10 | 1e-06 | pass |
| MD52 | ElectricalBlocks: reluctance motor at its bridge, 3 phases, one valve, against signals | reluctance motor at its bridge, 3 phases, one valve, against signals | 2.49e-08 | 1e-06 | pass |
|  |  | energy balance | 3.04e-11 | 1e-08 | pass |
|  |  | reluctance motor at its bridge, 4 phases, both valves, against signals | 2.49e-08 | 1e-06 | pass |
|  |  | energy balance | 2.71e-11 | 1e-08 | pass |
|  |  | flux with 200 Ω for the iron against none, while fed | 0.0023 | 0.005 | pass |
|  |  | and at the end of each current | 0.0222 | 0.1 | pass |
| MD53 | ElectricalBlocks: three flux linkages and back to the currents at 400 points | three flux linkages and back to the currents at 400 points | 5.45e-15 | 1e-11 | pass |
|  |  | currents against the change of the energy, also beyond the table | 1.74e-06 | 1e-05 | pass |
| MD54 | ElectricalBlocks: synchronous machine from tables, smallest table, against phases | synchronous machine from tables, smallest table, against phases | 7.55e-10 | 1e-06 | pass |
|  |  | its energy balance | 6.76e-12 | 1e-09 | pass |
|  |  | synchronous machine from tables, all currents, with magnets, against phases | 6.05e-10 | 1e-06 | pass |
|  |  | its energy balance | 9.86e-13 | 1e-09 | pass |
| MD55 | ElectricalBlocks: currents of flux linkages that are turned together | currents of flux linkages that are turned together | 8.39e-15 | 1e-09 | pass |
|  |  | currents against the change of the energy, also beyond the table | 7.32e-10 | 1e-05 | pass |
| MD56 | ElectricalBlocks: induction machine from tables, cage, against phases | induction machine from tables, cage, against phases | 6.03e-10 | 1e-06 | pass |
|  |  | its energy balance | 5.3e-11 | 1e-09 | pass |
|  |  | induction machine from tables, slip rings, against phases | 3.79e-09 | 1e-06 | pass |
|  |  | its energy balance | 2.64e-11 | 1e-09 | pass |
|  |  | table of straight lines against constant inductances | 1.74e-15 | 1e-09 | pass |
| PE01 | ElectricalBlocks: voltage and current of a MOSFET, an IGBT and a GTO, A | voltage and current of a MOSFET, an IGBT and a GTO, A | 1.78e-15 | 1e-12 | pass |
|  |  | their energy balance | 5.76e-17 | 1e-09 | pass |
| PE02 | ElectricalBlocks: valve with a snubber after it has opened | valve with a snubber after it has opened | 5.36e-11 | 1e-08 | pass |
|  |  | its energy balance | 1.84e-12 | 1e-09 | pass |
| PE03 | ElectricalBlocks: half bridge with dead time, 50 periods | half bridge with dead time, 50 periods | 3.8e-09 | 1e-08 | pass |
|  |  | energy balance | 2.95e-11 | 1e-09 | pass |
| PE04 | ElectricalBlocks: full bridge with dead time in all four quadrants, 50 periods | full bridge with dead time in all four quadrants, 50 periods | 2.56e-09 | 1e-08 | pass |
|  |  | energy balance | 1.58e-11 | 1e-09 | pass |
| PE05 | ElectricalBlocks: asymmetric half bridge, 50 periods | asymmetric half bridge, 50 periods | 1.45e-12 | 1e-08 | pass |
|  |  | energy balance | 1.37e-11 | 1e-09 | pass |
| PE06 | ElectricalBlocks: chopper for one quadrant with interrupted current, 50 periods | chopper for one quadrant with interrupted current, 50 periods | 9.96e-11 | 1e-08 | pass |
|  |  | energy balance | 4.09e-11 | 1e-09 | pass |
| PE07 | ElectricalBlocks: half and full bridge with a current controller, 200 periods | half and full bridge with a current controller, 200 periods | 9e-12 | 1e-08 | pass |
|  |  | energy balance | 4.84e-13 | 1e-09 | pass |
|  |  | chopper and asymmetric half bridge with a controller, 200 periods | 4.55e-14 | 1e-08 | pass |
| PE08 | ElectricalBlocks: buck, boost and buck-boost, continuous current, 150 periods | buck, boost and buck-boost, continuous current, 150 periods | 7.09e-11 | 1e-08 | pass |
|  |  | energy balance | 1.29e-10 | 1e-09 | pass |
|  |  | buck, boost and buck-boost, interrupted current, 150 periods | 1.45e-10 | 1e-08 | pass |
|  |  | energy balance | 2.12e-10 | 1e-09 | pass |
| PE09 | ElectricalBlocks: voltage ratio against the formula, continuous current | voltage ratio against the formula, continuous current | 0.00187 | 0.01 | pass |
|  |  | ripple of the current against the formula | 5.92e-06 | 0.01 | pass |
|  |  | voltage ratio against the formula, interrupted current | 3.11e-06 | 0.01 | pass |
|  |  | ripple of the current against the formula | 7.38e-07 | 0.01 | pass |
| PE10 | ElectricalBlocks: both directions with MOSFETs and dead time | both directions with MOSFETs and dead time | 9.03e-11 | 1e-08 | pass |
|  |  | energy balance | 2.29e-10 | 1e-09 | pass |
|  |  | both directions with IGBTs and dead time | 1.3e-07 | 1e-06 | pass |
|  |  | energy balance | 2.08e-10 | 1e-09 | pass |
|  |  | both directions with IGBTs and dead time, coil and capacitor ideal | 6.65e-10 | 1e-08 | pass |
|  |  | energy balance | 2.11e-10 | 1e-09 | pass |
| PE11 | ElectricalBlocks: six converters with a voltage controller, 250 periods | six converters with a voltage controller, 250 periods | 3.62e-11 | 1e-07 | pass |
|  |  | energy balance | 1.15e-10 | 1e-09 | pass |
| PE12 | ElectricalBlocks: two poles turn a load round | two poles turn a load round | 4.96e-08 | 1e-06 | pass |
|  |  | energy balance | 6.96e-33 | 1e-09 | pass |
|  |  | one pole with five positions, A | 3.55e-15 | 1e-12 | pass |
| PE13 | ElectricalBlocks: breaker: time of opening, s | breaker: time of opening, s | 1.36e-11 | 1e-09 | pass |
|  |  | current until then | 9.96e-10 | 1e-08 | pass |
|  |  | energy balance | 6.85e-12 | 1e-09 | pass |
| PE14 | ElectricalBlocks: current after a fault that has cleared | current after a fault that has cleared | 7.64e-13 | 1e-08 | pass |
|  |  | time at which it ends, s | 9.17e-12 | 1e-09 | pass |
|  |  | energy balance | 3.47e-12 | 1e-09 | pass |
| PE15 | ElectricalBlocks: line of 1, 2 and 7 sections against the two-ports in a chain | line of 1, 2 and 7 sections against the two-ports in a chain | 1.14e-12 | 1e-09 | pass |
| PE16 | ElectricalBlocks: part of the error that is left with twice as many sections | part of the error that is left with twice as many sections | 0.25 | 0.27 | pass |
| PE17 | ElectricalBlocks: pair of lines against single lines | pair of lines against single lines | 1.27e-15 | 1e-09 | pass |
|  |  | energy balance of lines behind a breaker | 5.88e-12 | 1e-09 | pass |
| PE18 | ElectricalBlocks: three windings, open, shorted and loaded | three windings, open, shorted and loaded | 2.07e-13 | 1e-09 | pass |
|  |  | with a terminal in the middle | 4.18e-15 | 1e-09 | pass |
| PE19 | ElectricalBlocks: rectified voltage at every instant | rectified voltage at every instant | 8.89e-16 | 1e-09 | pass |
|  |  | energy balance | 2.16e-11 | 1e-09 | pass |
| PE20 | ElectricalBlocks: current after two changes of the tap | current after two changes of the tap | 4.06e-10 | 1e-08 | pass |
|  |  | energy balance | 1.49e-11 | 1e-09 | pass |
| PE21 | ElectricalBlocks: edges of the gate driver, s | edges of the gate driver, s | 0 | 1e-12 | pass |
| PE22 | ElectricalBlocks: values of ramps, steps, pulses and jumps | values of ramps, steps, pulses and jumps | 1.29e-14 | 1e-10 | pass |
|  |  | time of every corner, s | 0 | 1e-12 | pass |
| PE23 | ElectricalBlocks: pulses with slopes from a voltage and a current source | pulses with slopes from a voltage and a current source | 6.66e-16 | 1e-09 | pass |
|  |  | energy balance | 1.94e-16 | 1e-09 | pass |
| PE24 | ElectricalBlocks: battery with a constant current against its formula | battery with a constant current against its formula | 1.08e-11 | 1e-09 | pass |
|  |  | chemical and electrical energy and heat | 5.16e-13 | 1e-09 | pass |
| PE25 | ElectricalBlocks: moment at which the battery is empty or full | moment at which the battery is empty or full | 3.41e-15 | 1e-09 | pass |
|  |  | energy balance beyond it | 8.5e-11 | 1e-09 | pass |
| PE26 | ElectricalBlocks: battery from tables, two pairs | battery from tables, two pairs | 1.17e-12 | 1e-09 | pass |
|  |  | energy balance | 1.9e-10 | 1e-09 | pass |
|  |  | against the formula, 400 levels | 2.67e-12 | 1e-05 | pass |
| PE27 | ElectricalBlocks: battery, coil and resistor in a circuit | battery, coil and resistor in a circuit | 2.39e-10 | 1e-08 | pass |
|  |  | energy balance of battery and circuit | 2.68e-14 | 1e-09 | pass |
| PE28 | ElectricalBlocks: supercapacitor with three branches, charge, rest and discharge | supercapacitor with three branches, charge, rest and discharge | 3.98e-11 | 1e-09 | pass |
|  |  | energy balance | 1.62e-11 | 1e-09 | pass |
|  |  | one branch against its charge | 1.3e-12 | 1e-09 | pass |
|  |  | against its branches as parts of a circuit | 1.33e-15 | 1e-09 | pass |
|  |  | energy balance in the circuit | 5.34e-11 | 1e-09 | pass |
| PE29 | ElectricalBlocks: lasting voltage of fuel cell and electrolyser | lasting voltage of fuel cell and electrolyser | 5.49e-11 | 1e-09 | pass |
|  |  | hydrogen against the law of Faraday | 8.48e-10 | 1e-06 | pass |
|  |  | voltage during a step of the current | 6e-12 | 1e-08 | pass |
|  |  | chemical and electrical energy and heat | 2.41e-11 | 1e-09 | pass |
| PE30 | ElectricalBlocks: both cells in a circuit | both cells in a circuit | 5.83e-11 | 1e-08 | pass |
|  |  | energy balance | 8.46e-13 | 1e-09 | pass |
| PE31 | ElectricalBlocks: 120 published points of 12 modules | 120 published points of 12 modules | 3.63e-13 | 1e-11 | pass |
| PE32 | ElectricalBlocks: light from 1 to 1300 W/m², 230 to 360 K, up to 400 V | light from 1 to 1300 W/m², 230 to 360 K, up to 400 V | 1.1e-14 | 1e-09 | pass |
| PE33 | ElectricalBlocks: solar field with its capacitor and a resistor in a circuit | solar field with its capacitor and a resistor in a circuit | 8.83e-11 | 1e-08 | pass |
|  |  | light, electrical power and heat | 2.15e-12 | 1e-09 | pass |
| PE34 | ElectricalBlocks: time after which a fuse melts | time after which a fuse melts | 6.96e-10 | 1e-08 | pass |
|  |  | in a circuit with a sine | 5.21e-12 | 1e-09 | pass |
|  |  | energy balance | 2.92e-18 | 1e-09 | pass |
|  |  | end of the current, s | 9.79e-13 | 1e-09 | pass |
|  |  | at once, with a coil and a diode | 6.38e-10 | 1e-08 | pass |
| PE35 | ElectricalBlocks: contacts of a relay with its coil in a circuit, s | contacts of a relay with its coil in a circuit, s | 3.05e-12 | 1e-10 | pass |
|  |  | energy balance | 4e-14 | 1e-09 | pass |
|  |  | opening at the next zero, s | 3.05e-12 | 1e-09 | pass |
| PE36 | ElectricalBlocks: loads that discharge a capacitor | loads that discharge a capacitor | 1.17e-10 | 1e-09 | pass |
|  |  | energy balance | 3.7e-11 | 1e-09 | pass |
| PE37 | ElectricalBlocks: load with a time constant behind a resistor | load with a time constant behind a resistor | 1.51e-10 | 1e-08 | pass |
|  |  | energy balance | 1.21e-18 | 1e-09 | pass |
| PE38 | ElectricalBlocks: voltage ratio with and without gaps against the formulas | voltage ratio with and without gaps against the formulas | 8.75e-08 | 1e-06 | pass |
|  |  | energy balance without gaps | 1.93e-12 | 1e-09 | pass |
| PE39 | ElectricalBlocks: two valves, start from rest, against the exact solution | two valves, start from rest, against the exact solution | 5.61e-10 | 1e-08 | pass |
|  |  | a diode and gaps, against the same equations by hand | 4.46e-12 | 1e-08 | pass |
|  |  | energy balance with two valves | 8.94e-11 | 1e-09 | pass |
| PE40 | ElectricalBlocks: voltage of nine converters after a jump of the duty cycle | voltage of nine converters after a jump of the duty cycle | 0.0165 | 0.03 | pass |
|  |  | full bridge with 20 kHz against its mean values | 0.00619 | 0.01 | pass |
| PE41 | ElectricalBlocks: bridge for three phases, currents and supply | bridge for three phases, currents and supply | 9.1e-11 | 1e-08 | pass |
|  |  | energy balance | 9.9e-12 | 1e-09 | pass |
|  |  | one leg behind a supply with a resistance | 2.19e-11 | 1e-08 | pass |
|  |  | energy balance | 2.88e-12 | 1e-09 | pass |
| PE42 | ElectricalBlocks: power and energy of a lagging load | power and energy of a lagging load | 5.78e-11 | 1e-08 | pass |
|  |  | energy balance | 6.5e-12 | 1e-09 | pass |
| PE43 | ElectricalBlocks: gate driver and relay that miss a change, of 28 | gate driver and relay that miss a change, of 28 | 0 | 0 | pass |
| PE44 | ElectricalBlocks: busbar between two rails, voltage and currents | busbar between two rails, voltage and currents | 5.2e-10 | 1e-09 | pass |
|  |  | energy balance | 2.23e-12 | 1e-09 | pass |
| PE45 | ElectricalBlocks: moments of the controlled switches, s | moments of the controlled switches, s | 5.42e-20 | 1e-12 | pass |
|  |  | voltage of the load | 0 | 1e-12 | pass |
|  |  | energy balance | 5.58e-17 | 1e-09 | pass |
| PE46 | ElectricalBlocks: current limiter in front of a resistor | current limiter in front of a resistor | 1.9e-09 | 1e-08 | pass |
|  |  | energy balance | 6.95e-18 | 1e-09 | pass |
|  |  | current limiter in front of a coil | 1.9e-09 | 1e-08 | pass |
|  |  | energy balance | 1.48e-10 | 1e-09 | pass |
| PE47 | ElectricalBlocks: cable with three wires | cable with three wires | 1.96e-10 | 1e-08 | pass |
|  |  | energy balance | 4.26e-12 | 1e-09 | pass |
| SC01 | ElectricalBlocks: two levels, 1 to 6 phases: largest error of an edge in s | two levels, 1 to 6 phases: largest error of an edge in s | 1.08e-19 | 1e-12 | pass |
|  |  | three levels, 1 to 6 phases: largest error of an edge in s | 1.08e-19 | 1e-12 | pass |
|  |  | Vienna rectifier, 1 to 6 phases: largest error of an edge in s | 1.08e-19 | 1e-12 | pass |
| SC02 | ElectricalBlocks: modules in series: largest error of an edge in s | modules in series: largest error of an edge in s | 8.67e-19 | 1e-12 | pass |
| SC03 | ElectricalBlocks: natural sampling: largest error of an edge in s | natural sampling: largest error of an edge in s | 4.34e-18 | 1e-12 | pass |
| SC04 | ElectricalBlocks: sampling natural: 130 harmonics against the published series | sampling natural: 130 harmonics against the published series | 4.74e-15 | 1e-10 | pass |
|  |  | sampling once: 130 harmonics against the published series | 1.61e-14 | 1e-10 | pass |
|  |  | sampling twice: 130 harmonics against the published series | 1.45e-14 | 1e-10 | pass |
| SC05 | ElectricalBlocks: three full bridges in series: 250 harmonics against the series | three full bridges in series: 250 harmonics against the series | 1.75e-15 | 1e-10 | pass |
|  |  | largest harmonic from the 2nd to the 60th | 1.37e-15 | 1e-10 | pass |
| SC06 | ElectricalBlocks: largest wave at the limit of linear modulation, 3 and 5 phases | largest wave at the limit of linear modulation, 3 and 5 phases | 2.22e-16 | 1e-12 | pass |
|  |  | what the phases of a star get, difference between them | 1.11e-16 | 1e-14 | pass |
| SC07 | ElectricalBlocks: two levels: shares of time against sectors and vectors | two levels: shares of time against sectors and vectors | 4.86e-16 | 1e-13 | pass |
|  |  | three levels: shares of time against the nearest vectors | 4.44e-16 | 1e-12 | pass |
|  |  | first against last state of each half period | 4.44e-16 | 1e-12 | pass |
| SC08 | ElectricalBlocks: Vienna rectifier: average voltage against the wave | Vienna rectifier: average voltage against the wave | 1.11e-16 | 1e-14 | pass |
| SC09 | ElectricalBlocks: time on of every gate against the modulation wave | time on of every gate against the modulation wave | 3.33e-16 | 1e-11 | pass |
| SC10 | ElectricalBlocks: currents after 200 periods against the recursion by hand | currents after 200 periods against the recursion by hand | 6.03e-15 | 1e-09 | pass |
|  |  | energy balance of the coils | 1.29e-15 | 1e-09 | pass |
| SC11 | ElectricalBlocks: largest error of a pulse in rad, 6 and 12 pulses | largest error of a pulse in rad, 6 and 12 pulses | 7.11e-15 | 1e-12 | pass |
| SC12 | ElectricalBlocks: mean voltage of two bridges against 3√3/π V cos α | mean voltage of two bridges against 3√3/π V cos α | 3.29e-10 | 1e-08 | pass |
| SC13 | ElectricalBlocks: after a jump of the firing angle: largest error in s | after a jump of the firing angle: largest error in s | 2.78e-17 | 1e-12 | pass |
| SC14 | ElectricalBlocks: transforms that return to the start | transforms that return to the start | 2.53e-14 | 1e-13 | pass |
|  |  | power, with the scale that keeps it | 5.91e-14 | 1e-13 | pass |
| SC15 | ElectricalBlocks: transforms against matrices from the literature | transforms against matrices from the literature | 2.72e-15 | 1e-14 | pass |
| SC16 | ElectricalBlocks: harmonics of five and six phases in their planes | harmonics of five and six phases in their planes | 3.22e-15 | 1e-13 | pass |
| SC17 | ElectricalBlocks: mean value of sine, square and triangle | mean value of sine, square and triangle | 3.57e-09 | 1e-08 | pass |
|  |  | RMS values | 8.12e-10 | 1e-08 | pass |
|  |  | distortion of square and triangle | 4.84e-10 | 1e-07 | pass |
|  |  | distortion of a pure sine | 0 | 0.0001 | pass |
|  |  | distortion of 1 % | 6.17e-10 | 1e-06 | pass |
| SC18 | ElectricalBlocks: mean value of a parabola over the last period, at every moment | mean value of a parabola over the last period, at every moment | 1.73e-18 | 1e-11 | pass |
|  |  | the same with a frequency that changes | 5.55e-17 | 1e-09 | pass |
| SC19 | ElectricalBlocks: amplitudes and phases of five harmonics | amplitudes and phases of five harmonics | 2.94e-10 | 1e-07 | pass |
| SC20 | ElectricalBlocks: active, reactive, apparent power of unequal phases | active, reactive, apparent power of unequal phases | 5.67e-11 | 1e-08 | pass |
| SC21 | ElectricalBlocks: power of the instant against another form, in W | power of the instant against another form, in W | 9.55e-12 | 1e-10 | pass |
|  |  | its mean value against the active power | 1.13e-16 | 1e-09 | pass |
| SC22 | ElectricalBlocks: positive, negative and zero sequence | positive, negative and zero sequence | 1.6e-11 | 1e-08 | pass |
| SC23 | ElectricalBlocks: sampling natural: harmonics of a bridge, measured against the series | sampling natural: harmonics of a bridge, measured against the series | 1e-10 | 1e-08 | pass |
|  |  | distortion of a leg | 1.27e-14 | 1e-08 | pass |
|  |  | RMS value between two legs | 2.22e-16 | 1e-08 | pass |
|  |  | sampling once: harmonics of a bridge, measured against the series | 8.94e-11 | 1e-08 | pass |
|  |  | distortion of a leg | 1.22e-14 | 1e-08 | pass |
|  |  | RMS value between two legs | 2.22e-16 | 1e-08 | pass |
| SC24 | ElectricalBlocks: small jumps of phase and frequency against the linear model | small jumps of phase and frequency against the linear model | 3.95e-06 | 0.001 | pass |
| SC25 | ElectricalBlocks: with the filter: small jumps against the linear model | with the filter: small jumps against the linear model | 1.06e-05 | 0.001 | pass |
| SC26 | ElectricalBlocks: one phase: angle after a jump against another form, in rad | one phase: angle after a jump against another form, in rad | 4.03e-10 | 1e-06 | pass |
|  |  | small jumps against the averaged linear model, relative | 0.229 | 0.25 | pass |
|  |  | error of angle, frequency and amplitude at the end | 4.43e-08 | 1e-06 | pass |
| SC27 | ElectricalBlocks: one phase missing: angle, frequency and amplitude | one phase missing: angle, frequency and amplitude | 3.87e-09 | 1e-06 | pass |
| SC28 | ElectricalBlocks: ripple of the angle from unequal phases and harmonics, relative | ripple of the angle from unequal phases and harmonics, relative | 0.00335 | 0.02 | pass |
|  |  | what the filter leaves of unequal phases, in rad | 4.81e-10 | 1e-08 | pass |
| SC29 | ElectricalBlocks: RMS value at a frequency that a loop has found | RMS value at a frequency that a loop has found | 2.97e-11 | 1e-08 | pass |
|  |  | distortion | 4.33e-10 | 1e-08 | pass |
|  |  | firing angle of a thyristor in rad | 1.87e-09 | 1e-08 | pass |
| SC30 | ElectricalBlocks: programmed three-phase wave against phasors | programmed three-phase wave against phasors | 7.11e-15 | 1e-11 | pass |
|  |  | points of the programme that a run has missed | 0 | 0 | pass |
| SC31 | ElectricalBlocks: sequences found in the programmed wave | sequences found in the programmed wave | 4.85e-12 | 1e-08 | pass |
|  |  | and in three sines in the other order | 1.92e-14 | 1e-08 | pass |
| SC32 | ElectricalBlocks: stairs: largest error of a step in s | stairs: largest error of a step in s | 0 | 1e-12 | pass |
|  |  | wrong values | 0 | 0 | pass |
| SC33 | ElectricalBlocks: counters, registers, latches, holds: wrong values | counters, registers, latches, holds: wrong values | 0 | 0 | pass |
| SC34 | ElectricalBlocks: pulses of fixed length and delays: largest error of an edge in s | pulses of fixed length and delays: largest error of an edge in s | 0 | 1e-12 | pass |
| SC35 | ElectricalBlocks: short pulses that a counter has lost, of 200 | short pulses that a counter has lost, of 200 | 0 | 0 | pass |
|  |  | changes that a sampled detector has not seen, of 400 | 0 | 0 | pass |
| SC36 | ElectricalBlocks: low-pass filter while its time constant grows | low-pass filter while its time constant grows | 1.07e-10 | 1e-08 | pass |
|  |  | sampled against continuous with held inputs | 1.69e-10 | 1e-09 | pass |
| SC37 | ElectricalBlocks: four kinds of filters: gain and phase at three frequencies | four kinds of filters: gain and phase at three frequencies | 1.88e-10 | 1e-06 | pass |
|  |  | a step while the frequency rises | 1.73e-10 | 1e-08 | pass |
| SC38 | ElectricalBlocks: wrapped integrator against the exact integral | wrapped integrator against the exact integral | 6.73e-10 | 1e-08 | pass |
|  |  | how far it leaves its range | 0 | 1e-08 | pass |
|  |  | sampled, three rules against their exact sums | 3.55e-15 | 1e-11 | pass |
| SC39 | ElectricalBlocks: RST controller: a step against the poles it was designed for | RST controller: a step against the poles it was designed for | 6.57e-11 | 1e-09 | pass |
|  |  | what is left of a constant disturbance | 4.56e-11 | 1e-09 | pass |
|  |  | with limits, against equation 66 with lists | 2.22e-16 | 1e-12 | pass |
| SC40 | ElectricalBlocks: Smith predictor: the plant against itself without delay | Smith predictor: the plant against itself without delay | 5.8e-14 | 1e-09 | pass |
|  |  | what is left of a constant disturbance | 4.38e-12 | 1e-09 | pass |
| SC41 | ElectricalBlocks: adaptive controller at 1 kHz against continuous time | adaptive controller at 1 kHz against continuous time | 0.00651 | 0.02 | pass |
|  |  | carried on to endless sampling | 6.25e-05 | 0.0001 | pass |
|  |  | gains after 300 s against those that fit exactly | 3.02e-14 | 1e-06 | pass |
|  |  | error at the samples of the last 4 s, relative to the first | 1.96e-06 | 1e-05 | pass |
| SC42 | ElectricalBlocks: time until the line is reached, in s | time until the line is reached, in s | 7.69e-06 | 0.0001 | pass |
|  |  | error on the line against exp(-slope t) | 3.72e-05 | 0.001 | pass |
|  |  | distance at rest in the boundary layer | 1.22e-15 | 1e-09 | pass |
|  |  | error at rest | 7.49e-11 | 1e-09 | pass |
| SC43 | ElectricalBlocks: buck, boost, buck-boost: voltage at the end, relative | buck, boost, buck-boost: voltage at the end, relative | 0.000889 | 0.001 | pass |
|  |  | start and change of the load against averaged equations | 0.0156 | 0.03 | pass |
|  |  | largest current with its ripple, relative to the limit | 0.549 | 1.15 | pass |
|  |  | with gaps in the current at a small load: voltage at the end, relative | 0.000212 | 0.005 | pass |
|  |  | highest voltage, relative | 1 | 1.05 | pass |
|  |  | samples without a gap, of 201 | 0 | 0 | pass |
| SC44 | ElectricalBlocks: thyristor bridge, formula alone: mean voltage, relative | thyristor bridge, formula alone: mean voltage, relative | 0.000299 | 0.005 | pass |
|  |  | with the integral part | 3.77e-05 | 0.0005 | pass |
| SC45 | ElectricalBlocks: cycloconverter: first harmonic of three voltages of 10 Hz, relative | cycloconverter: first harmonic of three voltages of 10 Hz, relative | 0.0218 | 0.03 | pass |
|  |  | moments at which both bridges of a phase had pulses | 0 | 0 | pass |
|  |  | largest current of the grid less that of the load, relative | 1.56e-15 | 0.001 | pass |
| SC46 | ElectricalBlocks: rectifier: direct voltage before and after a step of the load, relative | rectifier: direct voltage before and after a step of the load, relative | 0.000854 | 0.001 | pass |
|  |  | power from the grid against the balance, relative | 5.12e-05 | 0.005 | pass |
|  |  | reactive power, relative to the active one | 0.00246 | 0.005 | pass |
|  |  | one less the power factor | 0.000562 | 0.005 | pass |
|  |  | dip of the voltage against the linear model, relative to the dip | 0.127 | 0.2 | pass |
| SC47 | ElectricalBlocks: logic after three changes of its input at one instant: wrong answers | logic after three changes of its input at one instant: wrong answers | 0 | 0 | pass |
|  |  | modulator and thyristor pulses likewise: largest error of an edge in s | 3.47e-18 | 1e-12 | pass |
| SC48 | ElectricalBlocks: phasor in a dirty grid of the rated frequency | phasor in a dirty grid of the rated frequency | 3.55e-14 | 1e-11 | pass |
|  |  | between 45 and 55 Hz | 4.26e-14 | 1e-11 | pass |
|  |  | ramp of the frequency: error of the vector | 0.000209 | 0.001 | pass |
|  |  | ramp of the frequency: error of the frequency in Hz | 1.18e-07 | 1e-05 | pass |
|  |  | ramp of the frequency: error of its rate in Hz/s | 1.23e-07 | 0.001 | pass |
| SC49 | ElectricalBlocks: modulation of 2 Hz, against the definition for each phase | modulation of 2 Hz, against the definition for each phase | 1.31e-14 | 1e-11 | pass |
|  |  | against the signal itself | 0.000698 | 0.01 | pass |
|  |  | step of the angle: wrong phasors more than two periods away | 0 | 0 | pass |
|  |  | in a run with a programmed wave of 50.8 Hz | 2.22e-16 | 1e-09 | pass |
| SC50 | ElectricalBlocks: impedance in d and q at three frequencies, relative | impedance in d and q at three frequencies, relative | 1.01e-08 | 1e-06 | pass |
|  |  | by sequences | 1.86e-08 | 1e-06 | pass |
|  |  | forward sequence against one phase at f + 50 Hz | 1.86e-08 | 1e-06 | pass |
| SC51 | ElectricalBlocks: solar plant: power missing from the best, full light, relative | solar plant: power missing from the best, full light, relative | 0.000327 | 0.005 | pass |
|  |  | after the light has fallen to 45 % | 0.000554 | 0.005 | pass |
|  |  | reactive power that was asked for, relative | 8.17e-06 | 0.005 | pass |
|  |  | power of the cells less that of the grid and the losses, relative | 0.00018 | 0.02 | pass |
| SC52 | ElectricalBlocks: in a dip to one half: reactive current against 2 (1 - V) I, relative | in a dip to one half: reactive current against 2 (1 - V) I, relative | 0.0026 | 0.05 | pass |
|  |  | largest current at the samples, relative to its limit | 1 | 1.1 | pass |
|  |  | largest direct voltage, relative to its reference | 1.07 | 1.11 | pass |
|  |  | power missing 50 ms after the dip, relative to the best | 0.0152 | 0.02 | pass |
| SC53 | ElectricalBlocks: seven waves against their formulas | seven waves against their formulas | 2.66e-14 | 1e-11 | pass |
|  |  | corners that a run has missed | 0 | 0 | pass |
| SC54 | ElectricalBlocks: a capacitor charged by each wave, voltage and current source | a capacitor charged by each wave, voltage and current source | 6.24e-10 | 1e-08 | pass |
|  |  | energy balance | 6.2e-11 | 1e-09 | pass |
| SC55 | ElectricalBlocks: wind turbine: power coefficient, and its best value by hand | wind turbine: power coefficient, and its best value by hand | 2.22e-16 | 1e-12 | pass |
|  |  | speed and pitch held in strong wind | 2.21e-12 | 1e-05 | pass |
|  |  | answer to a step of the load against the linear loop, relative | 0.00293 | 0.05 | pass |
|  |  | slope the default controller expects, against the default turbine | 0.186 | 0.2 | pass |
|  |  | gust with the defaults: highest speed above the rated one | 0.072 | 0.1 | pass |
|  |  | gust with the defaults: speed from 10 s after it | 0.000672 | 0.01 | pass |
|  |  | gust with the defaults: pitch at the end, rad | 2.86e-06 | 0.002 | pass |
| SC56 | ElectricalBlocks: perturb and observe: power missing from the best, relative | perturb and observe: power missing from the best, relative | 0.00028 | 0.002 | pass |
|  |  | incremental conductance: power missing from the best, relative | 2.87e-08 | 0.002 | pass |
|  |  | steps after it has come to rest | 0 | 0 | pass |
| SC57 | ElectricalBlocks: an island whose load matches: limits alone, 1 for a message | an island whose load matches: limits alone, 1 for a message | 0 | 0 | pass |
|  |  | with a frequency that drives itself away: time to the message in s | 0.204 | 1 | pass |
|  |  | message while the grid is there, 1 for yes | 0 | 0 | pass |
|  |  | a constant angle: frequency of the island against the load, in Hz | 4.84e-09 | 0.001 | pass |
| SC58 | ElectricalBlocks: frequency at a constant power against a rotor, in Hz | frequency at a constant power against a rotor, in Hz | 1.42e-14 | 1e-10 | pass |
|  |  | two converters: ratio of their powers less 2 | 1.17e-05 | 0.001 | pass |
|  |  | their frequencies against the droop, in Hz | 2.66e-06 | 0.001 | pass |
|  |  | power at a strong grid after a swing, relative | 0.000143 | 0.02 | pass |
|  |  | the swing against a rotor behind the same impedance, relative to the step | 0.0341 | 0.1 | pass |
| TP01 | ElectricalBlocks: uneven loads, series and parallel, in star and delta | uneven loads, series and parallel, in star and delta | 1.32e-15 | 1e-09 | pass |
|  |  | fed by currents | 8.3e-16 | 1e-09 | pass |
| TP02 | ElectricalBlocks: power of rated loads in star and delta | power of rated loads in star and delta | 1.09e-11 | 1e-09 | pass |
| TP03 | ElectricalBlocks: filters: reactive power at the grid frequency | filters: reactive power at the grid frequency | 5.11e-15 | 1e-09 | pass |
|  |  | reactance at the tuned harmonic, of the resistance | 5.09e-14 | 1e-09 | pass |
|  |  | elements of the C-type against the published equations | 6.79e-14 | 1e-09 | pass |
| TP04 | ElectricalBlocks: mutual resistance and inductance against sequences | mutual resistance and inductance against sequences | 1.54e-15 | 1e-09 | pass |
| TP05 | ElectricalBlocks: line with uneven loads against its two-ports | line with uneven loads against its two-ports | 4.21e-13 | 1e-09 | pass |
|  |  | positive, negative and zero sequence alone | 8.82e-13 | 1e-09 | pass |
| TP06 | ElectricalBlocks: unbalanced load in all connections and clock numbers | unbalanced load in all connections and clock numbers | 3.84e-13 | 1e-09 | pass |
|  |  | ratio and shift of the voltages without load | 4.03e-08 | 1e-06 | pass |
| TP07 | ElectricalBlocks: Dyn11 and YNzn11 with uneven loads against winding equations | Dyn11 and YNzn11 with uneven loads against winding equations | 9.61e-15 | 1e-09 | pass |
| TP08 | ElectricalBlocks: earthing transformer: sequences, and a fault to earth | earthing transformer: sequences, and a fault to earth | 3.36e-12 | 1e-09 | pass |
| TP09 | ElectricalBlocks: breaker: times of opening, s | breaker: times of opening, s | 7.11e-11 | 1e-09 | pass |
|  |  | currents before, between and after | 1.18e-08 | 1e-07 | pass |
|  |  | energy balance | 1.16e-11 | 1e-09 | pass |
| TP10 | ElectricalBlocks: faults against the formulas of symmetrical components | faults against the formulas of symmetrical components | 1.6e-08 | 1e-07 | pass |
| TP11 | ElectricalBlocks: a load between two grids, poles together and one by one, A | a load between two grids, poles together and one by one, A | 8.88e-16 | 1e-09 | pass |
|  |  | energy balance | 3.85e-17 | 1e-09 | pass |
| TP12 | ElectricalBlocks: openings that are missing or too many | openings that are missing or too many | 0 | 0 | pass |
|  |  | fault, breaker, transformer and line against matrix exponentials | 1.05e-08 | 1e-07 | pass |
|  |  | times at which poles and fault open, s | 1.57e-09 | 1e-08 | pass |
|  |  | energy balance | 1.32e-12 | 1e-09 | pass |
| TP13 | ElectricalBlocks: machine behind a transformer, both sequences | machine behind a transformer, both sequences | 1.6e-09 | 1e-07 | pass |
|  |  | energy balance | 6.43e-13 | 1e-09 | pass |
| TP14 | ElectricalBlocks: rectifier: mean voltage with overlap | rectifier: mean voltage with overlap | 3.03e-11 | 1e-07 | pass |
|  |  | power through the meter | 8.09e-13 | 1e-07 | pass |
|  |  | energy balance | 6.56e-11 | 1e-09 | pass |
| TP15 | ElectricalBlocks: bridge with two levels: currents of each leg | bridge with two levels: currents of each leg | 3.71e-09 | 1e-07 | pass |
|  |  | energy balance | 1.73e-12 | 1e-09 | pass |
|  |  | with GTOs, one direction each | 7.12e-11 | 1e-07 | pass |
| TP16 | ElectricalBlocks: bridges with three levels: currents of each leg | bridges with three levels: currents of each leg | 4.46e-11 | 1e-07 | pass |
|  |  | energy balance | 2.71e-12 | 1e-09 | pass |
|  |  | Vienna rectifier: currents of each leg | 1.1e-11 | 1e-07 | pass |
|  |  | energy balance | 1.34e-12 | 1e-09 | pass |
| TP17 | ElectricalBlocks: mean voltages with two and with three levels | mean voltages with two and with three levels | 7.83e-12 | 1e-09 | pass |
|  |  | harmonics of the bridge against Bessel functions | 1.62e-11 | 1e-06 | pass |
| TP18 | ElectricalBlocks: mean voltage with firing angle and overlap | mean voltage with firing angle and overlap | 6.31e-10 | 1e-07 | pass |
|  |  | harmonics 1, 3, 5, 7, 11 of the current | 2.54e-09 | 1e-06 | pass |
|  |  | its lag is the firing angle, rad | 7.77e-16 | 1e-06 | pass |
|  |  | current of an inverter with thyristors and snubbers | 2.54e-09 | 1e-06 | pass |
|  |  | energy balance | 4.74e-14 | 1e-09 | pass |
| TP19 | ElectricalBlocks: drive: speed and currents at a bridge and at ideal legs | drive: speed and currents at a bridge and at ideal legs | 0 | 1e-07 | pass |
|  |  | energy balance | 4.92e-16 | 1e-09 | pass |
| TP20 | ElectricalBlocks: arm of modules against valve by valve, with blocked modules | arm of modules against valve by valve, with blocked modules | 3.01e-08 | 1e-06 | pass |
|  |  | energy balance | 1.07e-13 | 1e-09 | pass |
| TP21 | ElectricalBlocks: module with both gates on | module with both gates on | 1.21e-10 | 1e-07 | pass |
|  |  | energy balance | 1.4e-11 | 1e-09 | pass |
|  |  | module that runs empty: the current stays | 1.74e-11 | 1e-07 | pass |
| TP22 | ElectricalBlocks: converter with 24 modules: arms and capacitors | converter with 24 modules: arms and capacitors | 1.93e-07 | 1e-06 | pass |
|  |  | energy balance | 3.13e-13 | 1e-09 | pass |
|  |  | leg of full bridges against two arms | 0 | 1e-06 | pass |
|  |  | energy balance | 2.21e-12 | 1e-09 | pass |
| TP23 | ElectricalBlocks: averaged converter against a matrix exponential | averaged converter against a matrix exponential | 1.03e-09 | 1e-08 | pass |
|  |  | energy balance | 1.19e-11 | 1e-09 | pass |
|  |  | distance from a bridge with pulses, of the largest ripple | 0.23 | 1 | pass |
| TP24 | ElectricalBlocks: averaged rectifier: voltage, currents, power factor | averaged rectifier: voltage, currents, power factor | 2.79e-10 | 1e-07 | pass |
|  |  | energy balance | 3.02e-13 | 1e-09 | pass |
|  |  | mean voltage of the averages and of a bridge with valves | 3.1e-10 | 1e-06 | pass |
|  |  | fundamental of the currents, in size and angle | 0.000171 | 0.01 | pass |
| TP25 | ElectricalBlocks: three windings with uneven voltages against sequences | three windings with uneven voltages against sequences | 3.46e-14 | 1e-09 | pass |
| TP26 | ElectricalBlocks: harmonics 5, 7, 11, 13 of twelve pulses | harmonics 5, 7, 11, 13 of twelve pulses | 6.02e-09 | 1e-06 | pass |
|  |  | energy balance | 4.06e-14 | 1e-09 | pass |
| TP27 | ElectricalBlocks: transformer with any shift against sequences | transformer with any shift against sequences | 7.17e-14 | 1e-09 | pass |
| TP28 | ElectricalBlocks: four coupled windings against their matrix | four coupled windings against their matrix | 3.16e-16 | 1e-09 | pass |
| TP29 | ElectricalBlocks: five different conductors against a chain of matrices | five different conductors against a chain of matrices | 1.58e-12 | 1e-09 | pass |
| TP30 | ElectricalBlocks: power, current, impedance, low voltage: against phasors | power, current, impedance, low voltage: against phasors | 3.49e-09 | 1e-07 | pass |
|  |  | energy balance | 2.83e-13 | 1e-09 | pass |
| TP31 | ElectricalBlocks: step of the demand against matrix exponentials | step of the demand against matrix exponentials | 4.69e-11 | 1e-07 | pass |
|  |  | energy balance | 7.83e-13 | 1e-09 | pass |
| GD01 | The electrical library in the program: load flow of the drawing against the package | load flow of the drawing against the package | 4.44e-16 | 1e-12 | pass |
|  |  |   against the published voltages | 4.97e-06 | 6e-06 | pass |
| GD02 | The electrical library in the program: voltages before the fault against the load flow | voltages before the fault against the load flow | 4e-15 | 1e-09 | pass |
|  |  |   speed of the machines | 7.68e-17 | 1e-09 | pass |
|  |  |   power into both ends of lines and transformers [MW] | 3.84e-12 | 1e-07 | pass |
| GD03 | The electrical library in the program: voltages through short circuit and open line, drawn and written | voltages through short circuit and open line, drawn and written | 8.51e-11 | 1e-09 | pass |
|  |  |   speed of the machines | 1.7e-12 | 1e-09 | pass |
| GD04 | The electrical library in the program: voltages at rest | voltages at rest | 2.22e-16 | 1e-09 | pass |
|  |  | power of the machine on its rating | 8.88e-16 | 1e-09 | pass |
|  |  | 5 kinds of machines at rest, voltage and speed | 8.33e-18 | 1e-09 | pass |
| GD05 | The electrical library in the program: faults of all kinds in the middle of a line, against a bus there | faults of all kinds in the middle of a line, against a bus there | 4e-15 | 1e-08 | pass |
|  |  | active power into both ends of a line without resistance [MW] | 7.11e-15 | 1e-10 | pass |
|  |  | speed after the line has opened, against P t / 2 H | 3.47e-18 | 1e-09 | pass |
|  |  | voltage right after a load has gone off, against the formula | 0 | 1e-09 | pass |
| LB01 | The electrical library in the program: 143 blocks against the package, worst: SwitchedReluctanceMachine | 143 blocks against the package, worst: SwitchedReluctanceMachine | 8.07e-09 | 1e-07 | pass |
| LB02 | The electrical library in the program: drive with 10 kHz pulses against the package | drive with 10 kHz pulses against the package | 7.7e-14 | 1e-06 | pass |
|  |  | energy balance of machine and shaft | 4.48e-16 | 1e-08 | pass |
| LB03 | The electrical library in the program: phase-locked loop and measurements against the package | phase-locked loop and measurements against the package | 2.23e-10 | 1e-06 | pass |
|  |  | frequency of the loop [Hz] against 49 | 0.00311 | 0.01 | pass |
|  |  | RMS value [V] against 325/√2 | 0.016 | 0.05 | pass |
| LB04 | The electrical library in the program: exciter, stabiliser and governor at their limits against the package | exciter, stabiliser and governor at their limits against the package | 4.53e-10 | 1e-07 | pass |
| LB05 | The electrical library in the program: edges of short pulses [s] | edges of short pulses [s] | 0 | 1e-12 | pass |
|  |  | integral of the pulses | 7.59e-19 | 1e-15 | pass |
| LB06 | The electrical library in the program: buck converter as a block against the package | buck converter as a block against the package | 6.5e-12 | 1e-06 | pass |
|  |  | energy balance of the converter | 2.48e-14 | 1e-08 | pass |
| LB07 | The electrical library in the program: lead-lag: linear model against 2(1 + 0.3s)/(1 + 0.1s) | lead-lag: linear model against 2(1 + 0.3s)/(1 + 0.1s) | 1.78e-15 | 1e-06 | pass |
| LB08 | The electrical library in the program: a run in two parts against one | a run in two parts against one | 0 | 1e-09 | pass |
| LB09 | The electrical library in the program: a time constant found from a recording | a time constant found from a recording | 4.72e-16 | 1e-06 | pass |
| LB10 | The electrical library in the program: example in the guide: voltage of the converter against 0.4 · 24 V | example in the guide: voltage of the converter against 0.4 · 24 V | 0.352 | 0.5 | pass |
|  |  | example in the guide: d against 325 V | 0.000919 | 0.1 | pass |
| LB11 | The electrical library in the program: exciter at its limit: Rodas5P against Tsit5 | exciter at its limit: Rodas5P against Tsit5 | 1.39e-08 | 1e-06 | pass |
|  |  | converter with pulses: Rodas5P against Tsit5 | 3.84e-12 | 1e-06 | pass |
| LB20 | The electrical library in the program: 162 blocks with terminals against the package, worst: VoltageControlledOscillator | 162 blocks with terminals against the package, worst: VoltageControlledOscillator | 9.36e-09 | 1e-07 | pass |
| LB21 | The electrical library in the program: 20 random networks, all voltages and currents | 20 random networks, all voltages and currents | 1.56e-10 | 1e-07 | pass |
|  |  | sensors and a source of current | 0 | 1e-12 | pass |
| LB22 | The electrical library in the program: current of a coil under control against 50/60 A | current of a coil under control against 50/60 A | 1.25e-09 | 1e-06 | pass |
| LB23 | The electrical library in the program: a circuit from its file against the drawing, voltage and current | a circuit from its file against the drawing, voltage and current | 2.2e-10 | 1e-08 | pass |
| LB30 | The electrical library in the program: gear and wheel against one inertia in the motor | gear and wheel against one inertia in the motor | 1.28e-11 | 1e-08 | pass |
| LB31 | The electrical library in the program: steady speed with a fan [rad/s] against 39.886 | steady speed with a fan [rad/s] against 39.886 | 2.83e-11 | 1e-06 | pass |
|  |  | energy balance of circuit and fan | 1.14e-13 | 1e-08 | pass |
| LB32 | The electrical library in the program: speed and current against equations by hand | speed and current against equations by hand | 2.36e-11 | 1e-06 | pass |
|  |  | energy balance from supply to slope | 4.12e-13 | 1e-08 | pass |
| LB33 | The electrical library in the program: speed of the vehicle [m/s] through the start | speed of the vehicle [m/s] through the start | 7.76e-10 | 1e-06 | pass |
|  |  | torque of the motor [N·m] through the start | 6.12e-07 | 0.001 | pass |
|  |  | energy balance from grid to road | 2.12e-11 | 1e-08 | pass |
| LB34 | The electrical library in the program: twist of a spring at a wall | twist of a spring at a wall | 3.89e-15 | 1e-08 | pass |
| LB40 | The electrical library in the program: arms of the converter carry a third of the direct current | arms of the converter carry a third of the direct current | 0.0337 | 0.08 | pass |
|  |  |   voltage of a station at 50 Hz, in size and angle | 0.00365 | 0.03 | pass |
| LB41 | The electrical library in the program: current of the motor for its torque | current of the motor for its torque | 0.0064 | 0.02 | pass |
|  |  |   power from the grid | 0.00159 | 0.02 | pass |
| LB42 | The electrical library in the program: the search finds the best point of the cells | the search finds the best point of the cells | 0.000315 | 0.01 | pass |
|  |  |   reactive power in the dip | 0.000547 | 0.02 | pass |

## Agents

The official Model Context Protocol client for JavaScript, connected to a real server process.

| Check | Detail | |
|---|---|---|
| the official client connects | 15.7 s | pass |
| it accepts the tool list | 18 tools | pass |
| it reads the guide | 15.7 s | pass |
| the example of the guide builds | 16.2 s | pass |
| and passes its checks | 16.5 s | pass |
| a mistake comes back as advice | Did you mean K? Parameters: K, unit. | pass |
| verifications follow each other quickly | 15.6 ms each | pass |
| twenty requests at once get their own answers |  | pass |
| the guide is also a resource | 10 topics | pass |

Checks of exact counts, messages and files (ticks, diagnostic codes, migration, atomic save) have no single number. They are part of the suites above.

## Clean install

An empty user profile, a folder name with spaces and accents, no Julia, Node or Git on the path, and all outside addresses blocked by a dead proxy.

| Check | Detail | |
|---|---|---|
| command line starts | 5.6 s  | pass |
| lab 1 runs headlessly | 5.9 s  | pass |
| an example passes its own checks | 7.4 s  | pass |
| the largest load of an example is found | 0.084272 N m, 8.0 s  | pass |
| a model is fitted to a recorded file | τ = 1 s, 8.1 s  | pass |
| the agent server answers with nothing else on its output | 5.4 s | pass |
| nothing was compiled again |  | pass |
| editor opens | 2.4 s | pass |
| first result on screen | 5.5 s | pass |
| lab 1 final value 2/3 | 0.6666664627312215 | pass |
| headless result equals the editor | 0.6666664627312215 | pass |
| gain 4 without a rebuild | 0.7999999999888884 | pass |
| saved in the user folder | …\build\clean install é/user/OpenDynamics/mi práctica 1.od.json | pass |
| saved model runs headlessly | 5.5 s | pass |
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
| Windows, Linux and macOS | The engine suites run on all three on GitHub, the editor on Linux, the download on Windows and Linux. Nobody has used the program by hand on Linux or macOS yet |
