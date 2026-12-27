# Coating line: specification

A plastic web runs over five driven rollers: 1 infeed, 2 coater, 3 dryer, 4 cooler, 5 outfeed. Between neighbouring rollers lie four web spans; span s runs from roller s to roller s+1. All quantities are in SI units.

## Rollers and motors, j = 1 … 5

Each roller has a permanent-magnet DC motor on its shaft. J is the inertia of roller and motor together.

- L·di/dt = u − R·i − k·ω
- J·dω/dt = k·i − b·ω + r·(T_after − T_before)
- web speed at the roller: v = r·ω

T_before is the tension of the span that arrives at the roller, T_after that of the span that leaves it. For roller 1, T_before is the unwinder tension T0. For roller 5, T_after is the winder tension Tw. All currents and speeds are zero at t = 0.

| roller | r (m) | J (kg m²) | b (N m s/rad) | k (V s/rad) | R (Ω) | L (H) |
|---|---|---|---|---|---|---|
| 1 infeed | 0.10 | 0.15 | 0.05 | 1.2 | 0.8 | 0.008 |
| 2 coater | 0.12 | 0.30 | 0.06 | 1.2 | 0.8 | 0.008 |
| 3 dryer | 0.15 | 0.60 | 0.10 | 1.5 | 0.6 | 0.006 |
| 4 cooler | 0.12 | 0.30 | 0.06 | 1.2 | 0.8 | 0.008 |
| 5 outfeed | 0.10 | 0.15 | 0.05 | 1.2 | 0.8 | 0.008 |

## Web spans, s = 1 … 4

- len·dT_s/dt = EA·(v_{s+1} − v_s) + v_s·T_{s−1} − v_{s+1}·T_s

with T_{s−1} the tension of the previous span (T0 for span 1). EA = 30000 N for every span. Lengths: 1.5, 4.0, 3.0, 1.5 m. Each tension starts at its set value. A load cell measures each tension with a first-order lag: 0.05·dTf/dt = T − Tf, Tf starts at the set value.

Unwinder tension T0 = 80 N, constant. Winder tension Tw = 110 N, from t = 9 s on 140 N.

## Speed controllers, one per roller

Sample time 5 ms, first sample at t = 0, output held between samples. e = ω_ref − ω, u = Kp·e + I, limited to ±60 V. After the output is computed, I increases by Ki·Ts·e, except while the unlimited output is beyond a limit and e pushes it further out. I starts at 0.

| roller | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Kp (V s/rad) | 4 | 6 | 8 | 6 | 4 |
| Ki (V/rad) | 40 | 50 | 60 | 50 | 40 |

ω_ref of roller j is (v_line + trim_1 + … + trim_{j−1}) / r_j. Roller 1 follows v_line alone. v_line is 0 until 1 s, rises along a straight line to 2 m/s at 5 s and stays there.

## Tension controllers, one per span

Sample time 20 ms, first sample at t = 0, held between samples, same rules as above. e = T_set − Tf, output trim_s in m/s, limited to ±0.05 m/s. At a common instant the tension controllers act before the speed controllers.

| span | 1 | 2 | 3 | 4 |
|---|---|---|---|---|
| T_set (N) | 100 | 60 | 90 | 120 |
| Kp (m/s per N) | 0.0004 | 0.0008 | 0.0006 | 0.0004 |
| Ki (m/s per N s) | 0.0008 | 0.0012 | 0.0010 | 0.0008 |

## Run and requirements

The run lasts 14 s.

- **R1** From t = 1 s to the end, the tensions stay within 12.5, 7.5, 10 and 26 N of their set values (spans 1 to 4).
- **R2** From t = 10.5 s to the end, every tension is within 4 N of its set value.
- **R3** During the whole run the absolute motor currents stay at or below 3.0, 7.5, 4.0, 3.9 and 3.2 A (rollers 1 to 5).
- **R4** From t = 1 s to the end, the web speed at the coater (roller 2) differs from v_line by at most 0.02 m/s.
- **R5** No tension ever falls below 40 N.

"Tension" always means the true tension T, not the filtered measurement.
