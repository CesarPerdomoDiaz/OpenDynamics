# Benchmarks

Medians unless stated. The raw timings are in `results/`, and `report.py` writes the tables from them.

<!-- tables -->
<!-- end -->

## Reading them

- These are two motor workloads, one microgrid and one chain. They do not say how other models compare.
- The solvers differ slightly, so errors against the exact solution are listed beside the times.
- Handwritten Julia records two signals. OpenDynamics records every signal and integrates each energy flow as well.
- Simulink was measured without parallel workers. `parsim` was not tried, so the threaded row has no Simulink counterpart.
- Rapid Accelerator starts a separate program for each run, which is why it loses on short and medium runs.
- The computer was in ordinary use. Launches vary most, because they depend on the disk cache.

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
