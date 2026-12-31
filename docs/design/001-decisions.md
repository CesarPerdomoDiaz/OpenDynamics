# Design decisions

Each entry says what was decided, why, and what would change it.

**1. One engine, generated from the diagram.** Blocks return Julia expressions, and the compiler puts them into one function set per model. Parameters stay in a vector, so changing a gain does not compile anything. *Alternative:* interpreting blocks one by one is simpler but slower and hides direct loops.

**2. ModelingToolkit is a cross-check, not the engine.** This was decided by measurement. The same chains of blocks and RLC ladders were built in both ([table](../../test/benchmarks/README.md#growing-diagrams-and-modelingtoolkit)). Errors against the exact solution agree. From diagram to first result OpenDynamics is faster for small diagrams (0.1 s against 1.1 s for ten stages) and about equal for large ones. Per run the two are about equal on the chains, and ModelingToolkit is 1.6 to 2.5 times faster on the ladders. ModelingToolkit takes 15 s to load on this loaded computer, OpenDynamics 3 s. A classroom would feel that difference, so the engine stays. The review proposed to switch if ModelingToolkit reached a first plot within 6 s; it does not. *Not compared:* sampled controllers with limits, simultaneous events, and maintenance effort. *Revisit* when two real models need index reduction or acausal parts beyond circuits and power buses. The first candidate would be large circuits, where our compile time grows fastest.

**3. The run loop is compiled at install time.** Function wrappers separate it from each model's generated functions. A new diagram compiles only its own equations.

**4. The solver owns time.** Sample times, source steps and limits are integration boundaries in exact rational arithmetic, or zero crossings located inside a step. Plot samples never drive a controller.

**5. Anti-windup has a thin transition band.** Freezing the integral with a hard switch makes a continuous controller chatter at its limit. Integration now fades over 0.1 % of the limit range outside the limits. The sampled controller keeps the exact switch. The equation panel states this.

**6. Energy is accounted for by integration.** Every flow is an extra state solved with the model, so the energy balance is as accurate as the solution and independent of the plot. *Limit:* circuits have no such accounts yet; stage 1 of the [roadmap](002-roadmap.md) adds them.

**7. Policies see only what they may.** Rule, hybrid and periodic or persistent forecasts are tested to be unaffected by a future change. The perfect forecast is labelled as a bound.

**8. Two processes.** A small server owns the browser connection, and the numerical worker can crash and restart without losing the diagram. The server listens on this computer only and requires a random token.

**9. Models are data.** A file cannot name Julia code. Extensions are programs the user installs deliberately, and opening a model never installs one.

**10. No proprietary libraries.** Intel MKL is optional in the solver packages, proprietary and 400 MB. It is switched off, and OpenBLAS is used.

**11. The package is a relocatable folder, not a compiled image.** The application lives inside its own Julia depot, so compiled code stays valid wherever the folder is put. A system image would start faster but must be rebuilt for every change and processor type.

**12. A check needs more margin than the solution has error.** Every check is run a second time with a hundredth of the tolerance, and it looks inside the solver's steps instead of at plot samples. The difference is its uncertainty. A margin smaller than that is reported as undecided. On 15 second-order systems with known overshoot the true error was inside the stated uncertainty every time. *Limit:* this covers the numerical solution, not the choice of equations.

**13. Nothing passes by default.** A missing signal, a run that stopped, a window outside the run and an experiment without checks are all *invalid*. A misspelt field is an error, because a limit that is silently ignored would look like a pass.

**14. Checks are tested by making mistakes.** `check_strength` applies typical modelling errors to a copy of the model and lists the ones the checks miss. This is mutation testing, an established method in software; the choice of mistakes is ours. A high score does not prove that the checks are complete.

**15. People, scripts and agents share one set of operations.** The command line, the MCP server and the editor's shared session call the same functions, and the guide for agents is written from the same tables. There is no second language to learn or keep in step. The MCP layer is about 150 lines, so replacing it would cost little.

**16. An agent proposes; the person decides.** The editor owns the open diagram. The agent has its own key, may call three methods, and loses access when the invitation ends. Proposals are typed edits against a known version. Edits to different things are combined, edits to the same thing are refused. A proposal that changes the checks is judged by the original ones.

**17. Diagrams made without looking are laid out by the program.** An agent cannot see that two blocks overlap. In a published study of agents building Simulink models, experts rated layouts of otherwise good models as severely disordered ([SimuVerity](https://arxiv.org/abs/2610.02304)). New blocks therefore get a free place, and a new diagram is laid out as a whole.

**18. Continuous delays are Padé approximations.** The engine keeps no history of the solution. The block says so, and the sampled delay is exact.

**19. A formula that can be read two ways is refused.** Signals inside subsystems contain a slash, `drive2/to_v.y`, which is also the sign for division. The longest name that exists is taken as a signal. If the same text could also be a calculation, the program says so instead of choosing. Spaces around the slash always mean division.

**20. A limit is a value that was itself judged.** The search for the permitted range of a parameter samples the range first, then narrows down every place where the verdict changes. The value it returns has passed all checks with refined integration, and a value just beyond it has not. Undecided counts as not passed, so a limit can lie slightly inside the true one. *Limit:* an exception between two samples can go unseen, and the result says how many were taken.

**21. A fit says when its values mean nothing.** Any search returns numbers. Three things are therefore reported with them: a 95 % interval, whether other values would fit as well, and whether the model explains the data at all. In 200 repetitions with known noise and two parameters, 387 of 400 intervals held the true value, against 380 expected. *Limits:* the intervals assume a right model and noise that is independent from one reading to the next. The method is ordinary weighted least squares (Levenberg-Marquardt from several starts), not a statistical package.

**22. One part sets the voltage or speed, the others react.** A shaft or a three-phase node could be handed to a solver for implicit equations. Instead the compiler looks at what is connected: parts on a shaft share one speed and add their inertias, through gears too, and a node takes its voltage from a source, a capacitor or a resistance. The result is a set of ordinary equations with no hidden delay and no added parasitic elements, and a drawing for which that is impossible is refused with the reason. *Limit:* networks in which only inductors meet need a capacitor or a resistive load there.

**23. Three-phase quantities in rotating coordinates.** Balanced voltages and currents are constant in steady state, so a solver can take long steps, while start-up currents, voltage dips and torque swings are still exact. Two test programs written in phase quantities, with inductances that depend on the rotor angle, agree with the induction and the synchronous machine through a start and a voltage dip (D02, D13). *Limit:* unbalanced faults and harmonics cannot be described.

**24. The window follows habits, not a product.** People who know block-diagram tools expect a toolbar, a library on the left, names under the blocks and wires coloured by domain. The arrangement follows that. Name, logo, icons and drawings are our own.

**25. A circuit with switches becomes ordinary equations, one set for each position.** Open means open and closed may mean no resistance. What such a circuit leaves undetermined is read from its structure instead of being hidden by small resistances and leakages. This was decided by a [study](../studies/switching/README.md): converters agree with their exact solutions within 10⁻⁹, and of 2,794 random circuits the method was not tuned on, all but 5 were solved or refused with a reason. The package [ElectricalBlocks](../../lib/ElectricalBlocks/README.md) solves these 5 as well. With small resistances and leakages instead, the explicit solver gave up and the implicit one took about twice as long. *Limit:* a source that changes in time may not fix a capacitor voltage or a coil current directly. *Revisit* if circuits with hundreds of switches become common.

**26. Few circuit parts in the engine, many blocks made of them.** The engine solves about fifteen kinds of part. A thyristor bridge or a relay is a list of such parts with its own symbol and help. *Alternative:* equations for every block, as for signal blocks, would put the difficult questions of switching into each of several hundred blocks.

**27. The electrical library is a package of its own with a plain interface.** Its blocks are structures and functions for inputs, outputs, states and events, not the expressions that our compiler uses. The library is meant to be useful beyond this program, and these functions are what block-diagram simulators have in common. *Alternative:* translating our present block definition for each simulator would tie the library to our compiler and to Julia 1.13. *Cost:* dependences are known for each input and not for each output, unless a block says more, and a call replaces code that our compiler could merge. *Revisit* if the calls cost more than a tenth of a run. The [interface](005-library-interface.md) is described separately.

**28. The electrical library is checked with open references only.** Exact solutions first, then published cases, then open simulators: ngspice for circuits, PowerSimulationsDynamics for power stations. Anyone can repeat such a check, in our automatic tests as well. These simulators serve the tests only and are not part of the download. Proprietary simulators are not used to develop or check the library.

**29. One adapter for all blocks of the electrical library.** `src/library.jl` makes a block of the program from what the package says about its own: settings, ports, texts, states, events. Nothing is written twice, and a new block of the package appears by itself. The generated code calls the functions of the package with parts of its own state vectors, so everything a block remembers can be saved, continued and repeated. The numbers of a block are not part of the generated text: changing a setting compiles nothing. *Cost:* the program sees what a block depends on for each input, not for each output. *Alternative:* expressions for each block, as for our own ones, would have meant writing the library a second time.

**30. What happens at one instant has one order.** Sources change first. Then the sampled blocks that are due find their outputs, then the blocks of the library handle their events. If an event has changed something, the due outputs are found again, until nothing changes. Only then do the sampled blocks take their next states. So a modulator whose period begins with a sample uses the new value of its controller, and a controller sees the measurement that ends at its sample. The simulator in the tests of the package does the same, and both agree. Edges that a block knows in advance are ends of solver steps. Until such an instant has come, blocks see a time just before it, so nothing happens early by rounding.

**31. A drawn circuit is one block of the package.** The program collects the parts that hang together, gives them names and hands over the joints. Everything about voltages, currents and switches happens in the package, as in any other simulator, and so do the reasons it gives when a circuit cannot work. All measured values are outputs. The program asks the block once for each set of inputs that becomes known, so a controller that reads the current of a coil and sets a voltage closes no direct loop. Older elements can stand in the same circuit. An island with older elements only still uses the linear solver, until the package is shown to be as fast there. *Alternative:* a second description of each part in the program would have to agree with the package for ever.

**32. Three phases are one wire, and the single ones stay reachable.** A pin `abc` stands for the terminals a, b and c, and a thick wire joins equal phases. A thick and a thin wire cannot be joined, because that would connect three phases with each other. The package allows it for a star point; on the canvas a Phase Splitter shows what happens.
