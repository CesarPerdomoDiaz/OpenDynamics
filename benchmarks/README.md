# Benchmarks

Medians unless stated. The raw timings are in `results/`, and `report.py` writes the tables from them.

<!-- tables -->
## In the editor

| Measure | Median | p95 | Runs | Target |  |
| --- | ---: | ---: | ---: | ---: | ---: |
| Launcher to canvas | 2.9 s | 3.0 s | 6 | 5 s | met |
| Launcher to first plot | 6.7 s | 6.8 s | 6 | 20 s | met |
| Gain edit to new plot, 501 samples | 24 ms | 295 ms | 50 | 100 / 250 ms | **missed** |
| 500 blocks, whole diagram, pan | 8 ms | 16 ms | 358 | p95 33 ms | met |
| 500 blocks, whole diagram, drag a block | 8 ms | 16 ms | 786 | p95 33 ms | met |
| 500 blocks, working zoom, pan | 8 ms | 8 ms | 179 | p95 33 ms | met |
| 500 blocks, working zoom, drag a block | 8 ms | 8 ms | 322 | p95 33 ms | met |

Structural rebuilds during 50 gain edits: 0.

## 1,000 motor runs

The DC motor with 1,000 pairs of resistance and inertia, 5 s, 501 samples, relative tolerance 1e-6. Simulink runs the same equations with `ode45`.

|  | Time per run | 1,000 runs | Largest error |
| --- | ---: | ---: | ---: |
| OpenDynamics, one thread | 0.87 ms | 0.87 s | 4.4e-08 |
| OpenDynamics, 6 threads | 0.24 ms | 0.24 s | 4.4e-08 |
| Handwritten Julia, one thread | 0.079 ms | 0.079 s | 2.7e-06 |
| Handwritten Julia, one thread, matched error | 0.091 ms | 0.091 s | 4.1e-08 |
| Handwritten Julia, 6 threads | 0.016 ms | 0.016 s | 2.7e-06 |
| Simulink Normal, Fast Restart | 69 ms | 69 s (scaled from 300 runs) | 6.3e-08 |
| Simulink Normal | 118 ms | 118 s (scaled from 30 runs) | 5.7e-08 |
| Simulink Accelerator, Fast Restart | 72 ms | 72 s (scaled from 300 runs) | 6.3e-08 |
| Simulink Accelerator | 524 ms | 524 s (scaled from 30 runs) | 5.7e-08 |
| Simulink Rapid Accelerator, no up-to-date check | 1141 ms | 1141 s (scaled from 60 runs) | 6.1e-08 |

Preparation, once per model: OpenDynamics 0.24 s; Simulink Normal 1.6 s, Accelerator 9.3 s, Rapid Accelerator 42 s. Loading Simulink took 7 s more. Memory allocated per run: 254 KiB, handwritten 62 KiB.

On this workload OpenDynamics was 79 times as fast as the fastest Simulink mode, and 9.6 times as slow as handwritten code of the same accuracy. Its preparation takes as long as 4 runs of that Simulink mode, which itself needs longer to prepare.

## One long run

Most of a short Simulink run is the fixed cost of a `sim` call. Here the same motor follows a square-wave voltage for 2,000 s, with 4,000 switches and 20,001 samples.

|  | Median | p95 | Largest error |
| --- | ---: | ---: | ---: |
| OpenDynamics | 0.29 s | 0.33 s | 3.9e-08 |
| Simulink Normal, Fast Restart | 0.58 s | 0.69 s | 1.0e-07 |
| Simulink Accelerator, Fast Restart | 0.67 s | 0.82 s | 1.0e-07 |
| Simulink Rapid Accelerator, no up-to-date check | 1.99 s | 9.58 s | 1.0e-07 |

Here the advantage is 2 times, not 79.

## Microgrid

The synthetic wind cycle of 100 s with battery and supercapacitor. *Dynamic* solves bus and converter dynamics; *dispatch* only balances energy, so the two are different models.

| Mode, cycles | Time | Per simulated second | Peak memory | Energy residual | Steps accepted / rejected |
| --- | ---: | ---: | ---: | ---: | ---: |
| dynamic, 1 | 0.133 s | 1331 µs | 422 MiB | 2e-13 | 25705 / 2562 |
| dispatch, 1 | 0.00122 s | 12.2 µs | 443 MiB | 2e-14 | – |
| dynamic, 10 | 1.32 s | 1320 µs | 425 MiB | 2e-13 | 260670 / 24789 |
| dispatch, 10 | 0.00393 s | 3.93 µs | 442 MiB | 2e-14 | – |
| dynamic, 150 | 20.8 s | 1385 µs | 663 MiB | 4e-13 | 3916230 / 370532 |
| dispatch, 150 | 0.0462 s | 3.08 µs | 441 MiB | 3e-15 | – |

Of the memory, 374 MiB is Julia and the program before any run.

## Checking and tuning

The sampled motor drive of the examples with five checks, 4 threads.

| Task | Median | p95 |
|---|---:|---:|
| Judge the model (2 runs) | 22 ms | 30 ms |
| Judge it in 100 variations (200 runs) | 664 ms | 729 ms |
| Try typical mistakes on the checks | 91 ms | 102 ms |
| Sweep two gains over 13 × 13 values | 1138 ms | 1184 ms |
| Tune two gains, 400 evaluations | 1347 ms | 1482 ms |

## Larger plants

A chain of first-order stages as one sparse state-space block, 10 s.

| States | Assemble | Compile | Initialise | Solve | Error against exp(At) |
| --- | ---: | ---: | ---: | ---: | ---: |
| 10 | 0.4 ms | 0.10 s | 0.2 µs | 0.298 ms | 4e-11 |
| 100 | 110.1 ms | 0.12 s | 0.7 µs | 0.573 ms | 1e-14 |
| 1000 | 97.1 ms | 0.43 s | 22.6 µs | 3.5 ms | 2e-13 |

## Growing diagrams, and ModelingToolkit

The same systems built from single blocks or components, solved with the same method and tolerances (Tsit5, 1e-8) and compared with exact solutions. Size counts stages, or ladder sections with four elements each. *First result* is everything from the finished diagram to the first solution, in a program that is already running and has solved a small model before.

| Model | Size | OpenDynamics: first result | then per run | ModelingToolkit: first result | then per run | Largest error |
|---|---:|---:|---:|---:|---:|---:|
| Chain of stages | 10 | 0.10 s | 0.13 ms | 1.11 s | 0.19 ms | 7e-11 |
| Chain of stages | 100 | 0.50 s | 0.37 ms | 1.66 s | 0.29 ms | 2e-10 |
| Chain of stages | 300 | 1.74 s | 0.80 ms | 2.32 s | 0.68 ms | 3e-10 |
| Chain of stages | 1000 | 6.57 s | 2.18 ms | not measured |  | 4e-10 |
| RLC ladder | 5 | 0.29 s | 1.83 ms | 2.11 s | 0.74 ms | 1e-09 |
| RLC ladder | 20 | 0.60 s | 1.86 ms | 1.74 s | 1.03 ms | 2e-09 |
| RLC ladder | 60 | 2.38 s | 2.16 ms | 2.80 s | 1.37 ms | 9e-14 |

Starting the program comes on top: loading ModelingToolkit 14.5 s, OpenDynamics 2.9 s (medians of 5).

Measured on AMD Ryzen 5 5500, 15.9 GiB, Windows 11 Pro, Julia 1.13.5, MATLAB R2026a, revision 99defc6.
<!-- end -->

## Reading them

- **The computer was fully loaded while the OpenDynamics figures were taken:** other programs kept all twelve logical processors busy. Handwritten Julia ran 1.7 times slower than on the day before. Simulink was measured then, at lower load, so the comparison is unfavourable to OpenDynamics. Do not read exact ratios from it.
- **Gain edit to plot misses its p95 target here.** Nine rounds of 50 edits under this load gave p95 values from under 60 ms to about 500 ms, with the slow edits at random places. The median was 21 to 26 ms in the five rounds for which it was kept. The engine takes 1 ms per edit. With one processor busy the day before, p95 was 19 ms. This has not been repeated with the present version on a quiet computer.
- These are two motor workloads, one microgrid and two growing families. They do not say how other models compare.
- The solvers differ slightly, so errors against the exact solution are listed beside the times.
- Handwritten Julia records two signals. OpenDynamics records every signal and integrates each energy flow as well.
- Simulink was measured without parallel workers. `parsim` was not tried, so the threaded row has no Simulink counterpart.
- Rapid Accelerator starts a separate program for each run, which is why it loses on short and medium runs.
- ModelingToolkit was used as its documentation shows, without precompiled models. Precompiling a fixed model would shorten its first result, but not that of a new diagram.

## Repeat them

```powershell
julia --project=bridge --threads=6 --gcthreads=1 benchmarks/engine.jl
```

```powershell
matlab -batch "addpath('benchmarks'); simulink_sweep(pwd); simulink_long(pwd); simulink_rapid(pwd)"
```

```powershell
julia --project=. --threads=4 benchmarks/verify.jl; julia --project=. benchmarks/scaling/native.jl; julia --project=integration benchmarks/scaling/mtk.jl
```

```powershell
cd studio; node e2e/bench.mjs; cd ..; python benchmarks/report.py
```
