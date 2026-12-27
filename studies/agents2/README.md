# Second agent study: large existing models

**No measurable difference in correctness.** The same agent was right in 10 of 10 attempts with OpenDynamics and in 9 of 10 with Python. That difference is no more than chance (Fisher's exact test, p = 1). Python used about a quarter fewer tokens and was faster in the median. By the rule fixed in advance, these tasks were again too easy, and a larger study with them is not recommended.

The [protocol](PROTOCOL.md) was committed before the first attempt, with checksums of the hidden files. All answers, verdicts and costs are in [results.json](results.json).

<!-- tables -->
| Task | OpenDynamics | | | Python | | |
|---|---|---:|---:|---|---:|---:|
| | Right | Tokens | Time | Right | Tokens | Time |
| Find every deviation from a specification | 2 of 2 | 119 k / 108 k | 147 s / 178 s | 2 of 2 | 78 k / 80 k | 36 s / 40 s |
| Retune 18 gains for six cases | 2 of 2 | 109 k / 102 k | 361 s / 286 s | 1 of 2 | 90 k / 91 k | 1013 s / 553 s |
| Replace a motor, judge two settings | 2 of 2 | 110 k / 104 k | 276 s / 244 s | 2 of 2 | 83 k / 79 k | 52 s / 50 s |
| Add equipment, find its limits | 2 of 2 | 124 k / 117 k | 759 s / 919 s | 2 of 2 | 83 k / 82 k | 196 s / 170 s |
| Find the changed component from a measurement | 2 of 2 | 104 k / 106 k | 311 s / 605 s | 2 of 2 | 80 k / 79 k | 256 s / 550 s |
| **All, and median** | **10 of 10** | 109 k | 298 s | **9 of 10** | 81 k | 183 s |
<!-- end -->

Two attempts per task, listed in order. Time is wall-clock time with four attempts at once on a computer that was also busy with other work. All 20 attempts together used 1.93 million tokens.

## What can be read from it

- **Large models did not overwhelm either side.** Both audits with both tools found all five deviations in a model of 128 blocks, and no attempt changed anything it should not have. The first study could not test this. The hoped-for advantage, fewer side effects, cannot show when nobody causes any.
- **Retuning is the one task where OpenDynamics looked better:** 2 of 2 in 5 to 6 minutes, against 1 of 2 in 9 to 17 minutes. This is weak evidence. Both OpenDynamics attempts used the built-in search with the same starting number and got the same gains, so they count as one observation. The successful Python attempt found gains with a larger reserve: 4.4 % to the nearest limit against 0.6 %.
- **Python was faster in the other four tasks,** by a factor of about 4 to 5 in three of them.
- **Nobody was wrong and sure of it.** The one failed attempt declared the retuning impossible, said that it was not confirmed and saved its best settings, which miss two requirements by up to 2.4 %.

The expectation stated in the protocol was right for *product* and wrong for *charger*, where Python was four times faster. In *drift* both found the component.

## What the attempts showed about OpenDynamics

None of this was changed during the study. The first four points have since been closed; see [below](#after-the-study).

| Seen in | What happened |
|---|---|
| 4 of 10 attempts | A formula with a signal inside a subsystem, such as `drive2/to_v.y - line.y`, was refused. The message explains the way round, and all four then succeeded |
| 2 of 2 *charger* | There is no check for "varies by no more than 0.5 V". Both exported the signals and worked it out with their own scripts |
| 2 of 2 *drift* | There is no command to fit a model to measured data. Both wrote a script that started the program for each candidate |
| 2 of 2 *charger* | The largest permitted power had to be found with many separate starts of the program. These attempts took 13 and 15 minutes, against 3 with Python |
| 10 of 10 | All wrote small scripts to prepare its input or read its output |

### After the study

The four gaps were closed on 27 December 2026. No agent has worked with the result yet, so nothing is known about its effect. Called directly on the models of the study, with the program start included:

| Question | One call | Answer | Reference |
|---|---|---|---|
| Largest power of the charger | `limits`, 19 s | 14.606 kW | 14.61 kW |
| Which of 21 components has changed? | `fit --each`, 21 s | capacitance of bus 4, 0.932 ± 0.005 mF | bus 4, 0.930 mF |

Both cases are now among the tests of the engine (V12 and V15).

## Reliability of the study itself

- The records of all 20 attempts were searched. None read anything about the study or another attempt's folder. Three OpenDynamics attempts kept temporary files outside their own folder, which has no effect on the result.
- No OpenDynamics attempt was found to write its own simulation, which was forbidden. All their scripts were searched for solver code and the largest were read: they start OpenDynamics or evaluate its output.
- No attempt was stopped, repeated or left out. The grader was not changed after the first attempt began.
- The reference itself was slightly off in one task. It recorded only every fifth step and so missed the exact peak: the highest current in cable 4 is 96.99 A, not 96.95 A, and the largest power 14.61 kW, not 14.62 kW. The attempts were more exact than the reference. This is far inside the tolerance and changes no verdict.

## Is a larger study worth it?

Not in this form. With success rates near 90 to 100 %, telling 90 % from 95 % would need about 430 attempts per environment, some 80 million tokens. The answer would still concern one small language model and tasks written by the author of OpenDynamics.

Two studies now say the same: a current agent with Python can do this kind of work, and OpenDynamics gives it no measurable advantage in being right. Neither study tested what remains:

- whether a *person* finds a wrong change sooner with the diagram and the checks in front of them
- whether a checked model can still be used and trusted months later by someone else
- whether people who do not program can do this work at all

These need people, not more agents.

## Repeat it

`tasks.py` writes the workspaces from `given/`, `plan.py` the order, `grade.jl` judges them and `report.py` makes the table. `cross.jl` compares the three versions of both models, `selftest.py` and `selftest.jl` produce right and wrong submissions for the grader, and `ident.jl` shows that only one component explains the measurement. `scan.py` searches the record of an attempt. Each agent received one prompt: work only in this folder, read TASK.md, do what it says, use neither the web nor other agents.
