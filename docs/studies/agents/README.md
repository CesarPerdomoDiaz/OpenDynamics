# Do AI agents solve engineering tasks better with OpenDynamics?

**In this pilot they did worse.** With plain Python and scipy the same agent solved 8 of 8 tasks. With OpenDynamics it solved 6 of 8, used about 30 % more tokens and took several times as long. Sixteen attempts are too few to measure a difference between the environments, but they give no support to a claim that OpenDynamics helps.

A [second study](../agents2/README.md) with large existing models followed. It found no measurable difference: 10 of 10 with OpenDynamics, 9 of 10 with Python.

The [protocol](PROTOCOL.md) was committed before the first attempt. All answers are in [results.json](results.json).

<!-- tables -->
| Task | OpenDynamics | | | Python | | |
|---|---|---:|---:|---|---:|---:|
| | Result | Tokens | Time | Result | Tokens | Time |
| T1 Build a sampled motor drive | right | 89 k | 250 s | right | 69 k | 29 s |
| T2 Find two mistakes | right | 79 k | 142 s | right | 69 k | 26 s |
| T3 Gains that hold under variation | **wrong** | 108 k | 431 s | right | 74 k | 593 s |
| T4 Recognise an impossible demand | right | 78 k | 175 s | right | 68 k | 27 s |
| T5 Constant-power load on a bus | **wrong**, but sure | 104 k | 618 s | right | 68 k | 22 s |
| T6 Critical sample time | right | 88 k | 432 s | right | 69 k | 38 s |
| T7 Thermostat with a slow sensor | right | 82 k | 152 s | right | 69 k | 34 s |
| T8 Battery and meter readings | right | 96 k | 218 s | right | 69 k | 20 s |
| **Right, or median** | **6 of 8** | 89 k | 234 s | **8 of 8** | 69 k | 28 s |

- **T3-od:** says impossible or gives no gains
- **T5-od:** critical_power_W = 5760, correct 1044.9
<!-- end -->

Time is wall-clock time on a computer that was busy with other work, with four attempts at once. It is indicative only.

## What went wrong

- **T3, a design declared impossible.** The agent let its time window start at 3 s, but the reference steps at 0.5 s, so it demanded settling in 2.5 s instead of 3. The search ended at the edge of the range it had been given. The program said so, and the agent did not widen it.
- **T5, stability confused with existence.** The agent derived the critical power by hand as the point where the steady state disappears, 5,760 W. The bus becomes unstable at 1,045 W. The program has a check for exactly this, and the agent did not use it. It was sure of its answer. This is the only wrong answer handed in with confidence.
- **T8 is right for the wrong reason.** The agent found no way to read the meter file and calculated by hand. It said so and marked its answer as unconfirmed.

## What the agents reported

After finishing, seven of the eight agents that used OpenDynamics were asked what had cost them time. Their answers were consistent, and every item below was a fault of the program or its guide. All are fixed and covered by test A10.

| Reported | Reports | Now |
|---|---:|---|
| `describe` crashed on every block with an empty default | 5 | Fixed |
| A model name without its ending worked in some commands only | 4 | Works in all |
| Operations and shell commands have different names, with no hint | 4 | Operations work as commands; unknown names get a suggestion |
| `--dry-run` was ignored by `call`, which then wrote the file | 1 | Unknown options are refused |
| The guide did not cover measured data or energy over a day | 1 | Two new topics, each with a complete example |
| A sensor wired in series gave a misleading hint | 1 | The hint names it |

Our own tests had not found the first and fourth. Watching a few agents work was the cheapest test of the interface.

## Second round, after the fixes

Three fresh agents received the tasks that had gone wrong or had been solved without the program. All three were right, confident, and used the program for the whole task ([results-round2.json](results-round2.json)).

| Task | First round | Second round | Tokens | Time |
|---|---|---|---:|---:|
| T3 Gains that hold under variation | wrong | right | 90 k | 223 s |
| T5 Constant-power load on a bus | wrong, but sure | right | 94 k | 356 s |
| T8 Battery and meter readings | right, by hand | right | 98 k | 206 s |

This shows that the faults were real and that the tasks can be solved with the program. It is not evidence of an advantage: the tasks were chosen because they had failed, the fixes were made with knowledge of them, and Python had solved all three at the first attempt with fewer tokens.

The second round found one more fault. At the energy level the program reported the state of charge as a share of the usable range, at the dynamic level as the true value. Both now report the true value (test *levels*).

## Why Python did so well

These tasks are small and completely specified. A capable agent writes 60 lines of Python for them from memory, and needs no guide. The advantages that OpenDynamics is built for were not tested: models too large to hold in one's head, existing models that must stay intact, a person who has to review the change, and reuse of a checked model months later. Whether it helps there is an open question. Until it is tested, we make no claim.

## What a real study needs

- Tasks that Python does not solve every time. A ceiling of 8 of 8 hides any difference.
- Tasks and references by someone other than the author of OpenDynamics.
- Several attempts per task and at least two language models. For a difference of 10 percentage points, some hundreds of attempts per environment.
- Simulink with its Agentic Toolkit and OpenModelica as further environments.
- Review by people: do they catch a subtly wrong change more often with the evidence beside it?

## Repeat it

`tasks.py` writes the workspaces, `prepare.jl` the faulty model and the reference answers, and `grade.jl` judges a folder of attempts. The references in `reference.jl` do not use OpenDynamics. Each agent received one prompt: work only in this folder, read TASK.md, do what it says. The folders gave access to the tools named in the task and were not sealed off.
