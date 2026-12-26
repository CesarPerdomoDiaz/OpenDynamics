# Benchmarks

Medians unless stated. The raw timings are in `results/`, and `report.py` writes the tables from them.

<!-- tables -->
## In the editor

| Measure | Median | p95 | Runs | Target |  |
| --- | ---: | ---: | ---: | ---: | ---: |
| Launcher to canvas | 1.8 s | 3.6 s | 6 | 5 s | met |
| Launcher to first plot | 3.7 s | 6.0 s | 6 | 20 s | met |
| Gain edit to new plot, 501 samples | 15 ms | 19 ms | 50 | 100 / 250 ms | met |
| 500 blocks, whole diagram, pan | 12 ms | 18 ms | 180 | p95 33 ms | met |
| 500 blocks, whole diagram, drag a block | 6 ms | 18 ms | 779 | p95 33 ms | met |
| 500 blocks, working zoom, pan | 6 ms | 18 ms | 682 | p95 33 ms | met |
| 500 blocks, working zoom, drag a block | 6 ms | 12 ms | 682 | p95 33 ms | met |

Structural rebuilds during 50 gain edits: 0.

## 1,000 motor runs

The DC motor with 1,000 pairs of resistance and inertia, 5 s, 501 samples, relative tolerance 1e-6. Simulink runs the same equations with `ode45`.

|  | Time per run | 1,000 runs | Largest error |
| --- | ---: | ---: | ---: |
| OpenDynamics, one thread | 0.47 ms | 0.47 s | 4.4e-08 |
| OpenDynamics, 6 threads | 0.15 ms | 0.15 s | 4.4e-08 |
| Handwritten Julia, one thread | 0.053 ms | 0.053 s | 2.7e-06 |
| Handwritten Julia, one thread, matched error | 0.062 ms | 0.062 s | 4.1e-08 |
| Handwritten Julia, 6 threads | 0.015 ms | 0.015 s | 2.7e-06 |
| Simulink Normal, Fast Restart | 69 ms | 69 s (scaled from 300 runs) | 6.3e-08 |
| Simulink Normal | 118 ms | 118 s (scaled from 30 runs) | 5.7e-08 |
| Simulink Accelerator, Fast Restart | 72 ms | 72 s (scaled from 300 runs) | 6.3e-08 |
| Simulink Accelerator | 524 ms | 524 s (scaled from 30 runs) | 5.7e-08 |
| Simulink Rapid Accelerator, no up-to-date check | 1141 ms | 1141 s (scaled from 60 runs) | 6.1e-08 |

Preparation, once per model: OpenDynamics 0.34 s; Simulink Normal 1.6 s, Accelerator 9.3 s, Rapid Accelerator 42 s. Loading Simulink took 7 s more. Memory allocated per run: 253 KiB, handwritten 62 KiB.

On this workload OpenDynamics was 145 times as fast as the fastest Simulink mode, and 7.6 times as slow as handwritten code of the same accuracy. Its preparation takes as long as 5 runs of that Simulink mode, which itself needs longer to prepare.

## One long run

Most of a short Simulink run is the fixed cost of a `sim` call. Here the same motor follows a square-wave voltage for 2,000 s, with 4,000 switches and 20,001 samples.

|  | Median | p95 | Largest error |
| --- | ---: | ---: | ---: |
| OpenDynamics | 0.27 s | 0.31 s | 3.9e-08 |
| Simulink Normal, Fast Restart | 0.58 s | 0.69 s | 1.0e-07 |
| Simulink Accelerator, Fast Restart | 0.67 s | 0.82 s | 1.0e-07 |
| Simulink Rapid Accelerator, no up-to-date check | 1.99 s | 9.58 s | 1.0e-07 |

Here the advantage is 2 times, not 145.

## Microgrid

The synthetic wind cycle of 100 s with battery and supercapacitor. *Dynamic* solves bus and converter dynamics; *dispatch* only balances energy, so the two are different models.

| Mode, cycles | Time | Per simulated second | Peak memory | Energy residual | Steps accepted / rejected |
| --- | ---: | ---: | ---: | ---: | ---: |
| dynamic, 1 | 0.115 s | 1153 µs | 429 MiB | 2e-13 | 25705 / 2562 |
| dispatch, 1 | 0.0006 s | 6 µs | 438 MiB | 2e-14 | – |
| dynamic, 10 | 0.752 s | 752 µs | 457 MiB | 2e-13 | 260670 / 24789 |
| dispatch, 10 | 0.00185 s | 1.85 µs | 438 MiB | 2e-14 | – |
| dynamic, 150 | 22 s | 1469 µs | 686 MiB | 4e-13 | 3916230 / 370532 |
| dispatch, 150 | 0.0137 s | 0.912 µs | 437 MiB | 3e-15 | – |

Of the memory, 349 MiB is Julia and the program before any run.

## Larger plants

A chain of first-order stages as one sparse state-space block, 10 s.

| States | Assemble | Compile | Initialise | Solve | Error against exp(At) |
| --- | ---: | ---: | ---: | ---: | ---: |
| 10 | 0.5 ms | 0.27 s | 0.3 µs | 0.481 ms | 4e-11 |
| 100 | 99.5 ms | 0.24 s | 0.6 µs | 3.67 ms | 1e-14 |
| 1000 | 58.7 ms | 0.62 s | 18.2 µs | 321 ms | 2e-13 |

Measured on AMD Ryzen 5 5500, 15.9 GiB, Windows 11 Pro, Julia 1.13.5, MATLAB R2026a, revision 733d682.
<!-- end -->

## Reading them

- These are two motor workloads, one microgrid and one chain. They do not say how other models compare.
- The solvers differ slightly, so errors against the exact solution are listed beside the times.
- Handwritten Julia records two signals. OpenDynamics records every signal and integrates each energy flow as well.
- Simulink was measured without parallel workers. `parsim` was not tried, so the threaded row has no Simulink counterpart.
- Rapid Accelerator starts a separate program for each run, which is why it loses on short and medium runs.
- The computer was in ordinary use, with one core busy with other work. An earlier run took 0.17 s for the long run and 11.5 s for 150 cycles. Simulink was not repeated, so treat ratios as rough: about 2 to 4 times on the long run and above 100 on short ones.
- Launches vary most, because they depend on the disk cache.

## Repeat them

```powershell
julia --project=bridge --threads=6 --gcthreads=1 benchmarks/engine.jl
```

```powershell
matlab -batch "addpath('benchmarks'); simulink_sweep(pwd); simulink_long(pwd); simulink_rapid(pwd)"
```

```powershell
cd studio; node e2e/bench.mjs; cd ..; python benchmarks/report.py
```
