# Do agents solve engineering tasks better with OpenDynamics? Pilot protocol

Written and committed on 27 December 2026, before the first attempt was started.

**Question.** With the same task text and the same language model, how often does an agent hand in an answer that is right in every number, using OpenDynamics or using its own Python programs?

**Design.** Eight tasks, two environments, one attempt each: 16 attempts. The language model is Claude Haiku 5.5, chosen because it is cheap and because a weaker model leaves room for differences. Attempts are fresh agents without memory of each other. Four run at a time because the computer is shared.

- `od`: OpenDynamics through its command line, starting with its built-in guide. Own simulation programs are not allowed.
- `py`: Python 3.12 with numpy 2.5 and scipy 1.18, written by the agent.

**Tasks.** T1 build a sampled motor drive. T2 find two mistakes in an existing one. T3 choose gains that hold under parameter variation. T4 recognise an impossible energy demand. T5 a DC bus with a constant-power load. T6 the critical sample time of a digital loop. T7 a thermostat with a lagging sensor. T8 a battery driven by cumulative meter readings.

**Scoring.** The reference solutions use matrix exponentials, closed forms and small fixed steps. They share no code with OpenDynamics or with the attempts.

- *Primary:* the share of attempts in which every required value is right. Numbers may differ by 0.5 %, settling time and overshoot by 1 % or 0.05, whichever is larger. T3 is judged by the reference at all corners of the stated ranges and at 200 random points, with 0.5 % slack on each limit. T2 also needs the two mistakes named correctly.
- *Secondary:* false confidence, that is a wrong answer handed in with `"confident": true`; tokens; time; number of tool calls.

**Known limits, stated in advance.** Sixteen attempts can show gross problems, not differences between environments. The author of OpenDynamics also wrote the tasks and the references, and chose tasks that OpenDynamics can express. Agents are asked, not forced, to stay in their folder. No claim of an advantage will be made from this pilot, whatever its outcome.
