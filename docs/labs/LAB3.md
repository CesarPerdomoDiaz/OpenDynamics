# Lab 3 — Design to a specification (45 minutes)

A controller that looks good on a plot may still fail its requirements, or meet them only for the motor on your desk. Here you write the requirements down and let the program judge.

**File:** *File › Examples… › control/motor-speed*. A digital PI controller drives a DC motor to 60 rad/s. A load torque arrives at 6 s. The instructor's key is [LAB3-KEY.md](LAB3-KEY.md).

## 1. State the requirements (10 min)

Open the **Checks** tab. Remove the checks that come with the example and add these four.

| Demand | Signal | Values |
|---|---|---|
| Never above | Motor: current | 14 A |
| Overshoot | Motor: speed | target 60, at most 5 %, to 6 s |
| Settling time | Motor: speed | target 60, tolerance ± 1.2, within 3 s, from 0.5 s to 6 s |
| Never below | Motor: speed | 58 rad/s, from 6 s |

Press **Run**, look at the plots and write down which checks you expect to pass. Then press **Run the checks**.

## 2. Find the cause (10 min)

1. Select the failed check. Press **Show on a plot**, then **What moves it?**
2. Which gain should change, and in which direction?
3. Change it until all four checks pass.

## 3. The motor on the next desk (15 min)

Motors of the same type differ. Under **Variations** add `motor.J` with ± 30 %.

1. Run the checks again. Which variation is the worst, and for which check?
2. Find gains that pass in all variations. *Explore › Sweep a range* over `pi.Kp` and `pi.Ki` shows where they are.
3. Let *Explore › Search for values* find gains with the shortest settling time. Compare them with yours. Would you use them on a real motor?

## 4. Are the checks any good? (10 min)

With all checks passing, press **Try mistakes**.

1. Name one mistake that your checks do not notice, and say what would happen in practice.
2. Add a check that notices it.

Keep the model: *File › Save* stores the checks with it.
