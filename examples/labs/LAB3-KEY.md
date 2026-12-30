# Lab 3 — Instructor's key

Every value was computed with `control/motor-speed` as supplied (Kp = 0.3, Ki = 0.8, sampled every 10 ms).

**Part 1.** One check fails.

| Check | Value | Verdict |
|---|---:|---|
| Current | 10.53 A | passes |
| Overshoot | 6.45 % | **fails** |
| Settling | 2.509 s | passes |
| Lowest speed under load | 58.82 rad/s | passes |

**Part 2.** The overshoot comes from the integral, which charges while the motor accelerates. More Kp or less Ki helps. Less Ki alone is a trap: with Ki = 0.5 the overshoot is fine but settling fails in part 3. Kp = 0.5, Ki = 0.8 passes everything.

**Part 3.** Worst values over inertia ± 30 %:

| Kp, Ki | Current | Overshoot | Settling | |
|---|---:|---:|---:|---|
| 0.3, 0.8 | 11.10 A | 7.69 % | 2.98 s | fails |
| 0.3, 0.5 | 9.64 A | 2.67 % | 3.24 s | fails |
| 0.5, 0.8 | 11.32 A | 0.84 % | 2.41 s | passes |
| 0.5, 1.0 | 11.32 A | 2.77 % | 2.43 s | passes |

The heaviest rotor is usually the worst, but not always: with Kp = 0.5, Ki = 0.8 the lightest one settles last.

The search finds gains near Kp = 2, Ki = 15 that settle in about 1.2 s. The exact values depend on the search. They keep the voltage at its limit for much of the start and would amplify measurement noise, which this model does not contain. A search optimises exactly what the checks say, and nothing else. That is the point worth discussing.

**Part 4.** With Kp = 0.5, Ki = 0.8 these four checks notice only 5 of 14 typical mistakes. Among those they miss:

- *The load step never happens*, or happens at the wrong time. "Never below 58" also passes when nothing pulls the speed down. Without load the motor draws 6.0 A at 60 rad/s, with it 6.5 A. A check that the current **reaches** 6.3 A after 6 s shows that the load is there.
- *The output limit is missing.* A check on the magnitude of the controller output, at most 24 V, notices it.
- *The controller samples five times slower.* The results hardly change here, so no check is needed. A missed mistake is a question, not automatically a fault.

**Going further.** Set the sample time to 0.7 s, then 0.8 s, with a *Disturbances die out* check. The loop is stable at 0.7 s and unstable at 0.8 s; the exact limit without the voltage limit is 0.7393 s.

## Checking a whole class

Keep the requirements in a file and judge all submissions at once:

```powershell
.\bin\opendynamics.cmd lock examples\control\motor-speed.od.json lab3.od-exp.json motor load ref
```

```powershell
.\bin\opendynamics.cmd batch lab3.od-exp.json submissions
```

`lab3.od-exp.json` contains `{"checks": [...]}` as described in the [guide for agents and scripts](../../docs/agents.md). `lock` records the motor, the load and the reference in it. A submission that changed one of them is reported as *invalid* instead of passing with an easier motor. Look at each finding before you grade: a failed check can also come from a different but sensible design.
