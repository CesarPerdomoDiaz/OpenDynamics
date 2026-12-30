
### 1 cycle

| Policy | Battery peak [A] | Battery RMS [A] | Battery throughput [kWh] | Supercap peak [A] | Bus min–max [V] | Outside band [s] | Losses [kWh] | Not served [kWh] | Curtailed [kWh] | Battery Δ [kWh] | Supercap Δ [kWh] |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| battery only | 21.9 | 15.14 | 0.077 | – | 399.8–400.5 | 0.0 | 0.0038 | 0.0 | 0.0 | -0.0038 | – |
| hybrid | 20.5 | 11.11 | 0.056 | 56.8 | 399.9–401.4 | 0.0 | 0.0051 | 0.0 | 0.0 | 0.0023 | -0.0074 |
| predictive, last cycle repeats | 11.2 | 0.53 | 0.0 | 45.7 | 399.0–413.0 | 0.0 | 0.0036 | 0.0 | 0.0 | 0.0002 | -0.0038 |
| predictive, value persists | 11.2 | 2.99 | 0.007 | 45.7 | 399.0–413.0 | 0.0 | 0.0035 | 0.0 | 0.0 | -0.0072 | 0.0037 |
| predictive, future known (bound) | 11.2 | 0.52 | 0.0 | 45.7 | 399.0–413.0 | 0.0 | 0.0036 | 0.0 | 0.0 | 0.0002 | -0.0038 |

### 10 cycles

| Policy | Battery peak [A] | Battery RMS [A] | Battery throughput [kWh] | Supercap peak [A] | Bus min–max [V] | Outside band [s] | Losses [kWh] | Not served [kWh] | Curtailed [kWh] | Battery Δ [kWh] | Supercap Δ [kWh] |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| battery only | 21.9 | 15.14 | 0.767 | – | 399.8–400.5 | 0.0 | 0.0377 | 0.0 | 0.0 | -0.0377 | – |
| hybrid | 20.5 | 11.18 | 0.565 | 59.4 | 399.9–401.7 | 0.0 | 0.053 | 0.0 | 0.0 | -0.0444 | -0.0086 |
| predictive, last cycle repeats | 11.2 | 0.17 | 0.0 | 65.8 | 399.0–413.0 | 0.0 | 0.0372 | 0.0 | 0.0 | 0.0002 | -0.0374 |
| predictive, value persists | 21.6 | 4.52 | 0.106 | 45.7 | 399.0–414.1 | 0.0 | 0.0353 | 0.0 | 0.0 | -0.0392 | 0.0039 |
| predictive, future known (bound) | 11.2 | 0.16 | 0.0 | 65.8 | 399.0–413.0 | 0.0 | 0.0372 | 0.0 | 0.0 | 0.0002 | -0.0374 |

### 150 cycles

| Policy | Battery peak [A] | Battery RMS [A] | Battery throughput [kWh] | Supercap peak [A] | Bus min–max [V] | Outside band [s] | Losses [kWh] | Not served [kWh] | Curtailed [kWh] | Battery Δ [kWh] | Supercap Δ [kWh] |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| battery only | 22.2 | 15.22 | 11.501 | – | 399.8–400.5 | 0.0 | 0.5661 | 0.0 | 0.0 | -0.5661 | – |
| hybrid | 20.5 | 11.27 | 8.489 | 59.4 | 399.9–401.7 | 0.0 | 0.7992 | 0.0 | 0.0 | -0.7907 | -0.0086 |
| predictive, last cycle repeats | 11.2 | 1.09 | 0.546 | 73.6 | 394.4–413.0 | 0.0 | 0.6079 | 0.0 | 0.0 | -0.5688 | -0.0391 |
| predictive, value persists | 21.9 | 4.68 | 1.639 | 45.7 | 399.0–414.1 | 0.0 | 0.5291 | 0.0 | 0.0 | -0.533 | 0.0039 |
| predictive, future known (bound) | 11.2 | 1.09 | 0.546 | 73.6 | 394.4–413.0 | 0.0 | 0.6079 | 0.0 | 0.0 | -0.5688 | -0.0391 |

### Constrained: supercapacitor starts at 62 V, 5 kW extra load from 148 s to 168 s, 10 cycles

| Policy | Battery peak [A] | Battery RMS [A] | Battery throughput [kWh] | Supercap peak [A] | Bus min–max [V] | Outside band [s] | Losses [kWh] | Not served [kWh] | Curtailed [kWh] | Battery Δ [kWh] | Supercap Δ [kWh] |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| battery only | 25.0 | 15.49 | 0.784 | – | 397.3–400.5 | 0.0 | 0.0387 | 0.0106 | 0.0 | -0.0558 | – |
| hybrid | 24.4 | 11.87 | 0.59 | 78.3 | 397.5–402.3 | 0.0 | 0.0564 | 0.0 | 0.0 | -0.1184 | 0.0342 |
| predictive, last cycle repeats | 17.8 | 3.0 | 0.071 | 100.0 | 391.4–400.2 | 0.0 | 0.0427 | 0.0 | 0.0 | -0.0741 | 0.0037 |
| predictive, value persists | 25.0 | 5.7 | 0.143 | 69.6 | 398.6–414.1 | 0.0 | 0.0374 | 0.0 | 0.0 | -0.1118 | 0.0466 |
| predictive, future known (bound) | 12.5 | 2.21 | 0.071 | 82.1 | 394.4–400.2 | 0.0 | 0.0429 | 0.0 | 0.0 | -0.0743 | 0.0037 |

### No losses, 10 cycles

| Policy | Battery peak [A] | Battery RMS [A] | Battery throughput [kWh] | Supercap peak [A] | Bus min–max [V] | Outside band [s] | Losses [kWh] | Not served [kWh] | Curtailed [kWh] | Battery Δ [kWh] | Supercap Δ [kWh] |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| hybrid, no losses | 21.7 | 11.22 | 0.564 | 62.0 | 399.9–401.7 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0071 | -0.0071 |

### Tuning, 10 cycles

| Policy | Battery peak [A] | Battery RMS [A] | Battery throughput [kWh] | Supercap peak [A] | Bus min–max [V] | Outside band [s] | Losses [kWh] | Not served [kWh] | Curtailed [kWh] | Battery Δ [kWh] | Supercap Δ [kWh] |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| filter 2 s | 22.2 | 14.97 | 0.754 | 60.3 | 399.9–400.1 | 0.0 | 0.0414 | 0.0 | 0.0 | -0.0414 | -0.0 |
| filter 5 s | 22.9 | 14.58 | 0.731 | 61.2 | 398.4–400.6 | 0.0 | 0.0455 | 0.0 | 0.0 | -0.0444 | -0.001 |
| filter 10 s | 23.1 | 13.56 | 0.679 | 59.4 | 398.4–401.6 | 0.0 | 0.05 | 0.0 | 0.0 | -0.0463 | -0.0036 |
| filter 20 s | 20.5 | 11.18 | 0.565 | 59.4 | 399.9–401.7 | 0.0 | 0.053 | 0.0 | 0.0 | -0.0444 | -0.0086 |
| filter 40 s | 15.6 | 8.2 | 0.416 | 61.6 | 399.9–401.7 | 0.0 | 0.05 | 0.0 | 0.0 | -0.0376 | -0.0124 |
| filter 80 s | 21.3 | 6.08 | 0.306 | 63.1 | 399.7–407.3 | 0.0 | 0.0455 | 0.0 | 0.0 | -0.0318 | -0.0137 |
| recovery 30 s | 23.2 | 13.15 | 0.661 | 58.0 | 398.4–401.7 | 0.0 | 0.0551 | 0.0 | 0.0 | -0.0498 | -0.0053 |
| recovery 120 s | 18.3 | 9.91 | 0.502 | 61.0 | 399.9–401.6 | 0.0 | 0.0506 | 0.0 | 0.0 | -0.0392 | -0.0114 |
| recovery 300 s | 16.7 | 9.08 | 0.46 | 63.8 | 399.9–401.6 | 0.0 | 0.0487 | 0.0 | 0.0 | -0.0323 | -0.0164 |
| predictive, peak cost 0 | 11.2 | 0.16 | 0.0 | 65.8 | 399.0–413.0 | 0.0 | 0.0372 | 0.0 | 0.0 | 0.0002 | -0.0374 |
| predictive, peak cost 0.01 | 11.2 | 0.17 | 0.0 | 65.8 | 399.0–413.0 | 0.0 | 0.0372 | 0.0 | 0.0 | 0.0002 | -0.0374 |
| predictive, peak cost 0.2 | 11.2 | 0.17 | 0.0 | 65.8 | 399.0–413.0 | 0.0 | 0.0372 | 0.0 | 0.0 | 0.0002 | -0.0374 |
