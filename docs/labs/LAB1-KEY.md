# Lab 1 — Instructor's key

Every value was computed with the files in `examples/labs`.

**Prediction.** At rest y = K·(1 − y), so y = K/(1 + K). The error is 1/(1 + K). The whole response is y(t) = K/(1+K)·(1 − e^−(1+K)t).

| K | Final output | Error | Time constant 1/(1+K) |
|---:|---:|---:|---:|
| 2 | 0.66667 | 0.33333 | 0.333 s |
| 4 | 0.80000 | 0.20000 | 0.200 s |
| 9 | 0.90000 | 0.10000 | 0.100 s |

A larger K shrinks the error and speeds up the loop, but no finite K removes the error: with zero error the controller would output zero, and the plant would not stay at 1.

**Integral action.** The integral keeps growing until the error is zero, so the final value is 1.

| With limits ±1.2 | Peak output | Actuator leaves its limit |
|---|---:|---:|
| Anti-windup *conditional* | 1.024 at 2.33 s | 1.39 s |
| Anti-windup *none* | 1.188 at 4.64 s | 4.62 s |

Without anti-windup the integral keeps growing while the actuator is already at its limit. The output has to stay above the reference for a while to empty it again, and that is the overshoot.

**Points worth raising**

- The limit makes the loop nonlinear. The formula in part 2 no longer applies while the actuator is at 1.2.
- *Conditional* means that integration stops while the output is beyond a limit and the error pushes further out. The switch at the limit is spread over 0.1 % of the range; the equations panel says so.
- Common mistake: feedback wired to **+**. The loop is then unstable for K > 1, and the output grows until the end of the run.
