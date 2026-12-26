# Design decisions

Each entry says what was decided, why, and what would change it.

**1. One engine, generated from the diagram.** Blocks return Julia expressions, and the compiler puts them into one function set per model. Parameters stay in a vector, so changing a gain does not compile anything. *Alternative:* interpreting blocks one by one is simpler but slower and hides direct loops.

**2. ModelingToolkit is a cross-check, not the engine.** It reproduced the RC circuit (`integration/rc.jl`) to 3e-11 V, so the physics agree. But on this machine it needed 9.4 s to load and 5.0 s more for the first simplification, problem and solution, and its environment took a long time to install. A first lab would miss its 20 s target. *Revisit* when models need index reduction or acausal parts beyond circuits and power buses.

**3. The run loop is compiled at install time.** Function wrappers separate it from each model's generated functions. A new diagram compiles only its own equations.

**4. The solver owns time.** Sample times, source steps and limits are integration boundaries in exact rational arithmetic, or zero crossings located inside a step. Plot samples never drive a controller.

**5. Anti-windup has a thin transition band.** Freezing the integral with a hard switch makes a continuous controller chatter at its limit. Integration now fades over 0.1 % of the limit range outside the limits. The sampled controller keeps the exact switch. The equation panel states this.

**6. Energy is accounted for by integration.** Every flow is an extra state solved with the model, so the energy balance is as accurate as the solution and independent of the plot.

**7. Policies see only what they may.** Rule, hybrid and periodic or persistent forecasts are tested to be unaffected by a future change. The perfect forecast is labelled as a bound.

**8. Two processes.** A small server owns the browser connection, and the numerical worker can crash and restart without losing the diagram. The server listens on this computer only and requires a random token.

**9. Models are data.** A file cannot name Julia code. Extensions are programs the user installs deliberately, and opening a model never installs one.

**10. No proprietary libraries.** Intel MKL is optional in the solver packages, proprietary and 400 MB. It is switched off, and OpenBLAS is used.

**11. The package is a relocatable folder, not a compiled image.** The application lives inside its own Julia depot, so compiled code stays valid wherever the folder is put. A system image would start faster but must be rebuilt for every change and processor type.
