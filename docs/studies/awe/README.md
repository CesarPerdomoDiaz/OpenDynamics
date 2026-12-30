# Synthetic cyclic-wind study

A generator inspired by airborne wind energy delivers +6 kW for 30 s and consumes 2 kW for 20 s in every 100 s cycle, on an islanded 400 V bus with a constant 1.4 kW load. **The profile is invented for this project.** It is not measured, and not derived from any existing model. The results show how these controllers behave in these equations. They are not evidence about a physical system.

Reproduce everything, about 30 s on four threads:

```
julia --project=editor/server --threads=4 docs/studies/awe/study.jl
```

[`tables.md`](tables.md) has every table and [`results.csv`](results.csv) every number, including ledger residuals and optimiser timings.

## What was compared

| Policy | Information it uses |
|---|---|
| battery only | present measurements |
| hybrid | present measurements, through a 20 s low-pass filter |
| predictive, value persists | present measurements, assumed constant for 100 s |
| predictive, last cycle repeats | past measurements, **and it is told that the period is 100 s** |
| predictive, future known | the future itself. **An offline bound, not a controller that can be built** |

The test `no policy uses the future it is not given` changes the disturbance after 215 s and checks that the first four behave identically, to the last bit, up to that moment. The bound does not, by up to 4.5 kW.

## Results over 150 cycles (15 000 s)

| Policy | Battery peak [A] | Battery RMS [A] | Battery throughput [kWh] | Supercap peak [A] | Bus [V] | Losses [kWh] |
|---|---:|---:|---:|---:|---:|---:|
| battery only | 22.2 | 15.22 | 11.50 | – | 399.8–400.5 | 0.566 |
| hybrid | 20.5 | 11.27 | 8.49 | 59.4 | 399.9–401.7 | **0.799** |
| predictive, value persists | 21.9 | 4.68 | 1.64 | 45.7 | 399.0–414.1 | 0.529 |
| predictive, last cycle repeats | 11.2 | 1.09 | 0.55 | 73.6 | 394.4–413.0 | 0.608 |
| predictive, future known (bound) | 11.2 | 1.09 | 0.55 | 73.6 | 394.4–413.0 | 0.608 |

All demand was served and nothing was curtailed. Every bus stayed inside 0.97–1.04 pu. No plan failed.

## What the results say, including what is unfavourable

- **The hybrid controller costs energy.** It lowers battery RMS current by 26 % and throughput by 26 %, but loses 41 % more energy than the battery alone, because power passes through two converters on its way in and out. Its battery peak falls by only 8 %.
- **A slower filter is not simply better.** At 40 s the hybrid battery peak falls to 15.6 A. At 80 s it is back at 21.3 A, because the supercapacitor reaches its limits and the battery must take over at once.
- **The predictive policies buy a quiet battery with a rougher bus.** The bus reaches 413–414 V, close to the 416 V edge of the reporting band, against at most 401.7 V for the others. Plans are 5 s apart and the regulator covers the jumps in between.
- **Perfect information does not mean the best result in every column.** The policy that assumes the present persists loses less energy over 150 cycles than the bound. The plan minimises a price with a finite horizon, not total losses.
- **"Last cycle repeats" matches the bound only because this disturbance is exactly periodic** and the period is given. Real wind is neither. Do not read this as a forecast skill.
- **Runs end with different stored energy.** The system is islanded and generation equals demand before losses, so all losses come out of storage. The predictive policy ends 150 cycles with the supercapacitor 0.039 kWh lower, more than half of its usable range. That energy still has to be replaced.

## Constrained case

The supercapacitor starts at 62 V, nearly empty, and 5 kW of extra load arrives from 148 s to 168 s, while the generator is about to consume.

- The battery alone reaches its 25 A limit and leaves 0.0106 kWh unserved. The other policies serve everything.
- The causal predictive policy drives the supercapacitor to its 100 A limit and the bus down to 391 V. It could not foresee the extra load. The bound, which could, needs 82 A and 394 V.

## Without losses

With unit efficiencies and no resistance, stored energy after ten cycles differs from the start by 3.6e−7 J, out of 1.8 MJ generated. The largest ledger residual of all runs is below 1e−12 of the energy handled.

## Settings and what was tuned

Bus 20 mF. Battery 5 kWh at 60 %, 5 kW, 25 A on both sides of its converter, 0.1 Ω. Supercapacitor 50 F, 60–120 V, 20 mΩ, 6 kW, 100 A on its own side and 25 A on the bus side. Converters 96 % each way, with 5 ms and 2 ms response. Supervisor every 0.1 s; plans every 5 s over 100 s. Regulator 400 W/V and 4000 W/(V·s).

Starting values from the development plan were kept. The regulator gains, the 20 s filter, the 60 s recovery time and the plan interval were chosen by hand here, and [`tables.md`](tables.md) shows the effect of changing them. No setting was adjusted after seeing the comparison. The peak-power cost has no visible effect in this case.

## Limits

Averaged converters: no switching, no ripple. No temperature, ageing or battery hysteresis. One operating point and one disturbance. Peaks are read every 0.1 s and at events; energies and RMS values are integrated by the solver.
