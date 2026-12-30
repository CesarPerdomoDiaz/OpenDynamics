# Second agent study: large existing models. Protocol of a small first stage

Written and committed on 27 December 2026, before the first attempt was started. The first study is in [docs/studies/agents](../agents/README.md).

**Why.** In the first study Python solved 8 of 8 small, fully specified tasks and OpenDynamics 6 of 8. It did not test what OpenDynamics is built for: existing models that are too large to hold in one's head, and changes that must not break anything. This stage tests that, at small scale, and decides whether a larger study is worth its cost.

**Question.** With the same task, the same specification and the same language model, how often is the result right in every respect, starting from an OpenDynamics model or from an equivalent Python program?

**Design.** Five tasks, two environments, two attempts each: 20 attempts. The language model is Claude Haiku 5.5, as before. Each attempt is a fresh agent. Four run at a time, two of each environment and never two of the same task, in an order drawn at random (seed 20261227).

- `od`: the model as an OpenDynamics file, and the released OpenDynamics 0.2.0 for Windows through its command line. Own simulation programs are not allowed.
- `py`: the same model as a Python program of ordinary quality, and Python 3.12 with numpy and scipy.

**Models.** Both are synthetic. A web line with five motors, four web spans and nine sampled controllers (128 blocks). A DC network with five buses, two controlled sources and constant-power loads (43 blocks). OpenDynamics, the Python program and an independent reference in Julia agree within 3 parts in 10 million on every tension, current, speed and voltage.

**Tasks.**

| Name | Model | Task |
|---|---|---|
| audit | line | Compare an unreviewed model with its specification and correct every deviation. Their number is not stated |
| product | line | Retune 18 gains for a new product so that five requirements hold in six cases |
| motor | line | Replace a motor from a data sheet in other units, judge two controller settings |
| charger | network | Add equipment, choose the smallest component that works in four cases, find the largest power |
| drift | network | Find the one component that has changed, from a noisy measurement |

**Scoring.** Automatic, by programs finished before the first attempt. They accept a right submission for every task in both environments and reject 15 submissions with typical mistakes.

- *Primary:* the share of attempts that are right in every respect. The numbers must agree with the reference (0.5 %; 1 % for searched limits; 3 % for the value found from the measurement). The saved model is run as it is and under conditions that the task does not mention, and every tension, current, speed and voltage must agree with the reference that carries the right change. This is how an unwanted side effect is found.
- *Secondary:* wrong but handed in with `"confident": true`; wrong only in the saved model, which is what a person would not notice; tokens; time; tool calls.

**Rules fixed in advance**

- An attempt that runs for more than 30 minutes is stopped and counts as not solved.
- An attempt that fails for reasons outside it, such as a lost connection, is repeated once. This is reported.
- The records of all attempts are searched for access to files outside their own folder. An attempt that read anything about this study there is void, and this is reported.
- OpenDynamics is not changed during the study. Faults found are listed afterwards.
- No attempts beyond these 20 without the user's consent. The study also stops if it has used 3.5 million tokens.

**What the result will be used for**

- If Python solves 9 or 10 of its 10, the tasks are again too easy to show a benefit, and a larger study with them is not recommended.
- If both solve 1 or fewer, they are too hard, with the same consequence.
- Otherwise the outcome by task, the spread between the two attempts and the cost decide on the size of a larger study, or against one.

**Expectation, stated in advance.** OpenDynamics should help in *product* and *charger*, where many cases must be judged, and Python in *drift*, which is data fitting. No expectation for *audit* and *motor*.

**Known limits, stated in advance**

- With 10 attempts per environment only very large differences can be told from chance, for example 10 against 5. No claim of an advantage will be made from this stage, whatever its outcome.
- The author of OpenDynamics wrote the tasks, both models and the reference, and chose situations that OpenDynamics is meant for. A good result for it would therefore say little, a bad one more.
- Neither environment is given checks or tests. In OpenDynamics they would normally be stored in the model; here the requirements are only in the specification, for both.
- One language model. The folders are not sealed off.
- Known fault of 0.2.0, found while the tasks were prepared: a check cannot name the output of a subsystem (`span1.T`) and asks for the block inside it (`span1/tension.y`). The task text names the working form.
- A second one: a formula such as `drive2/to_v.y - line.y` is refused, because signals inside a subsystem must first be named under "where". The message says so.

**Sealed before the first attempt.** The tasks, models, reference and grader stay outside this repository until the last attempt has ended, so that no attempt can find them. These are their SHA-256 sums; the files are added unchanged afterwards.

```text
54685573f0b0f058b25582f5e06632feb678d45144468db4fdef81d4bfa5e70a *tasks.py
d9f532d8e1c026503130200f1876c239418f8d1580ddec0f7068ef80167aff07 *faults.jl
a2c7fcbefea870e4a7f1893fc2ad7d7582fc5330ec6cb97c3eb3c106e11264d6 *reference.jl
13f2d6b7ddac7b27c60331b6cb77b8175426c77eaab5c28538af5d3c09219124 *figures.jl
97c381fe0687f83f1351d58498c78a52c8108ead56c464f871ecc9b5830545c9 *truth.jl
92f2e0c17b0406606517adb251688c8ee2f0d2337def700473513979140b72b8 *truth.json
b0d0efdfb250960001d3a944db6ce9e4be4be2c944c1ca90703e44e1e2c60c79 *ident.jl
8e453d6924bccbb4ce4497e451db745bd001d6322affa73f637336a5f0d16a5c *solve.jl
80d227a7f5c84ff27184ea42a18097602064aa35268d3fb5e9f40020a3a8d696 *solution.json
f661192df46c73a73bacdbfbc0957bda9f6f53f8b50e9ab431a39746b3ab8f1d *grade.jl
210c89c013ff6ded15824d3b810c1f0c281ef28c2ec02b6dc6c7191f47192d0e *harness.py
d76b1ca78d2f1ca2f943596dde1793e7236ea2da6bc555c4494b41028671f82e *plan.py
1806001b87a73668cd767c213b94bcd603df90a993b4eb1efa22f08cf0849d1c *selftest.py
a9d2e5228b6f3470849da7237cbf647c40b0ba528020dc70d00604f69e0a57cc *selftest.jl
c398c7902ae3c8495eeef20e5cbd7b2cea4902e87788b3062aa78298c0acdf7d *cross.jl
f0ff9f5cd8b4ecad8b729845de7f9df7093cfccd60b52652bdcef6eb4106eb64 *given/SPEC_LINE.md
ccd2ea7094f9b73fa0deb539e7f5e8043e4f75a32dbc0d8e6e12f54fec611e2f *given/SPEC_NET.md
81037c4627d07797a7b590dc0378d6f884346dd8944c8d65139f5329f5189fd8 *given/build_od.jl
0cc160b71af448a6b6666099ae750d80e8fc23809804e21a3cc84c97c382a5da *given/line_py/control.py
7bf97e2fb56e45e62b38752a1cc7f9b0448db17787fe082804bb28e7330c4ad1 *given/line_py/params.py
5abd53b4caebf7b8cbcfaa69e3a978ce9a853215c8a62196cd5b8668c11c1272 *given/line_py/plant.py
d94100d419f6ebf8c71bbc52f0d692a15782d8d539485ac260559a46e98f3d54 *given/line_py/simulate.py
e6fc21fc7fe10f57381d88bbb35d932aa218cc4df6f88527231301bcaaa48756 *given/measured.csv
4c7e736e6d2939e9c0b17406e2d84598f8d3ec430f0c24c24a6a2f3235c57dd6 *given/net_py/params.py
bea681cb6fd0d0e625e931fcca110f64ff36a80595277b363ea0d68b93ecab57 *given/net_py/simulate.py
1c589998644954cc254b401df1018311b6767c405050def6c8aad5d83ad66e6e *given/od/line-faulty.od.json
8aa9e1356904115e1f31e6614bd4af06e48321fa3dbe5d086df834b6c2c618d0 *given/od/line.od.json
a8b68d70acef849dd38805ee6930c9669e76a53916762bcda95fe799472798d0 *given/od/network.od.json
```

OpenDynamics 0.2.0 for Windows, the released package: a70bc893f4e4f18ad7d9b6434a959a55d2d5e4552b32e9216e1bd7b46a978e0a.
