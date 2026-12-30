# Checking and exploring

## State what the model must do

A run that finishes says nothing about whether the model is right. In the **Checks** tab you write down demands, such as "the current never exceeds 14 A" or "the speed settles within 3 s", and press **Run the checks**.

| Result | Meaning |
|---|---|
| Passed | The demand is met by more than the numerical uncertainty, in every variation |
| Failed | It is broken by more than the uncertainty |
| Cannot be decided | The margin is smaller than the uncertainty. Tighten the tolerances, or question a design that depends on it |
| Not judged | A signal is missing, the run stopped early, or the time window lies outside the run |

Each check is run twice, the second time with a hundredth of the tolerance, and also looks between plot samples. The uncertainty covers the numerical solution only. It does not say how well the equations describe a real machine.

- **Variations** repeat all checks with other parameter values: every combination of the extremes for up to five parameters, plus random samples if you ask for them.
- **Show on a plot** runs the worst case. **What moves it?** lists the parameters that change the value most, and which way helps.
- **Try mistakes** reverses signs, drops limits and slips units in a copy of your model, one at a time, and lists the mistakes your checks do not notice.
- Checks are saved with the model.
- **Varies by at most** demands that a signal is steady: its largest value minus its smallest, in a window. Let the window start after the signal has settled.
- **Formula of signals…** in the signal list checks a calculation, such as `ref.y - motor.w`. Signals inside a subsystem are written `drive2/to_v.y`, and what a subsystem puts out `span1.T`. A slash with spaces around it always divides.

## Explore

Nothing here changes your diagram until you apply a result.

- **Sweep a range** varies one value and draws each check as a curve, or two values and shows where every check passes.
- **Find the limits** answers "how far can this go?" It gives the range of one value in which every check passes in every variation, and names the check that fails first beyond it. A value at its limit has no reserve. The range is sampled first, so an exception narrower than the distance between two samples can go unseen.
- **Search for values** looks for settings that pass everything and make one check as small as possible. It then judges them again on variations it has not seen.
- **Fit to a measurement** finds values with which the model reproduces recorded data.

### Fit to a measurement

Choose a CSV file. Its first line names the columns, its first column is the time in seconds of the simulation. A unit in brackets, as in `speed [rpm]`, is converted. Say which signal each column shows, add the values that may change and press **Fit**. The model has to be driven as the real system was: the same inputs at the same times. A recorded input can be played back with a *Data Profile* block.

| The result says | It means |
|---|---|
| The model explains the data | The values are determined, and what remains looks like noise |
| The data do not determine these values | Other values would fit just as well. The notes name them. Do not use the values |
| The best values found do not explain the data | The model differs from reality in some other way. The values are the best of a wrong model |

- The ± is a 95 % interval. It holds if the model is right and the noise is random from one reading to the next.
- State the noise of the measurement if you know it. Without it, only a pattern in what remains can show that the model is wrong.
- **Change only one at a time** fits each value alone and ranks them. Use it to find which single component has changed.
- A good fit is no proof. Compare the fitted model with a recording it has not seen.
