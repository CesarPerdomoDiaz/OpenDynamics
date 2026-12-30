# OpenDynamics Studio
## Development plan for an open-source Julia simulator

**Engineering brief · 26 December 2026 · Revision 1**  
**Initial toolboxes** — Control Systems and Microgrids & Energy Management  
**Status** — Proposed design and acceptance criteria. No implementation or performance result is implied. OpenDynamics Studio is a working name.

> The first plan, kept for the record. Since 30 December 2026 the [roadmap](002-roadmap.md) sets the direction. In particular it takes up switching converters and three-phase transients, which this plan left out.

## 1. Product decision

Build a stand-alone graphical environment where students can draw a feedback loop, run it, change a gain and explain the response. A researcher should be able to take the same saved model into Julia, reproduce the traces, replace the controller and run a parameter study without reconstructing the plant. A microgrid researcher should be able to add a battery or supercapacitor branch through the palette without editing the solver.

The most important test is the trip from **diagram to equations to reproducible experiment**. The first classroom demonstration is a feedback-controlled first-order plant. The first research demonstration is a DC bus connecting a reversible generator, a variable load and two independently controlled storage branches.

### What constitutes a usable first release

| User | Task achievable from a clean installation | Evidence |
|---|---|---|
| Student | Build a negative-feedback loop from a blank canvas, run it and overlay a second gain setting without writing code | Recorded walkthrough and automated editor test |
| Instructor | Distribute one offline model, open it on another computer, inspect equations and run an exercise with an answer key | Clean-machine test and two lab sheets |
| Control researcher | Use a sampled controller on a continuous motor, inspect stability and reproduce the run from a Julia script | Numerical reference tests and headless replay |
| Microgrid researcher | Swap storage branches and EMS policies while retaining the same demand and generation traces | Paired experiments with energy and constraint reports |
| Contributor | Install an external block through a documented Julia extension and use it in the editor and CLI | Example package built outside the main source tree |

**Core commitments.** Keep the editor, execution engine, file format, development tools needed to run it and both initial toolboxes available under open-source terms. Standard use must work offline after installation, without an account or paid service. Use original branding, examples, diagrams, icons and implementations. A permissive license such as MIT is the proposed default for newly authored code, subject to project ownership and an explicit license decision before public distribution. Respect existing repository terms.

**Scope boundary.** Version 1 focuses on a tested subset of block modeling. Defer universal Simulink file import, Stateflow parity, general switching-level power electronics, full three-phase electromagnetic transients, hard real-time deployment, distributed simulation, GPU support and automatic differentiation through arbitrary events. Keep future integration possible. Specify unsupported behavior in the interface and documentation.

## 2. What to reuse and what to build

Existing Julia projects cover substantial parts of the problem. Evaluate them with small runnable examples before picking dependencies. Prefer public APIs, compatible releases and reproducible package environments. The links in §10 are starting points for that review.

| Area | Candidate | Decision test |
|---|---|---|
| Physical equations | ModelingToolkit.jl and ModelingToolkitStandardLibrary.jl | Assemble an RC circuit, simplify it and recover labeled voltages and currents. Record initialization failures and compile latency. |
| Integration | OrdinaryDiffEq.jl, SciMLBase.jl and DiffEqCallbacks.jl | Reproduce continuous and sampled references, including coincident events and held inputs. |
| Control | ControlSystems.jl and ControlSystemsBase.jl | Verify state-space, transfer-function and frequency calculations with independent analytical cases. |
| Optimization | JuMP.jl and HiGHS.jl | Solve the two-interval dispatch fixture and report infeasibility correctly. Load only when needed. |
| Existing grid software | ElectricGrid.jl, PowerDynamics.jl, Sienna, Microgrids.jl and EMSx.jl | Compare model assumptions, signs, units, validation and extension costs. Use adapters only where semantics match. |
| Editor | Local TypeScript application with React Flow or a comparable open canvas | Prototype typed ports, branching wires, feedback routing, keyboard edits and a 500-block interaction test. |
| Delivery | Local launcher with bundled assets and persistent Julia worker, optionally a desktop shell | Prove offline start on an ordinary Windows account and a Linux installation. Evaluate PackageCompiler only after timing startup. |

Build the shared model format, block contracts, validation and scheduling, educational tools, experiment management, component adapters and editor experience. Avoid introducing two independent numerical implementations for GUI and command line. The small educational examples must never require the optimization stack to launch.

### Suggested repository organization

| Path | Responsibility |
|---|---|
| `Project.toml`, `src/`, `test/` | Julia entry point, model API, compiler, scheduler and fast tests |
| `toolboxes/Control/`, `toolboxes/Microgrids/` | Versioned block catalogs, equations, components and reference cases |
| `studio/`, `bridge/` | Editor, inspector, plotting, local messages and session lifecycle |
| `schema/`, `fixtures/`, `examples/` | Canonical format, migrations, valid and invalid models, redistributable profiles |
| `benchmarks/`, `integration/` | Reproducible timing harness, cross-layer tests and accuracy checks |
| `docs/`, `packaging/` | Labs, extension guide, design decisions, launcher and clean-install tests |

Start with one repository. Package boundaries may evolve. Pin the runnable application environment, including the frontend lockfile. Declare compatible dependency ranges for reusable packages. Test a clean resolution separately from the pinned application. Record exact Julia, package, solver, OS and compiler versions for reference results.

## 3. Shared model and execution semantics

### 3.1 One model, several views

Use a versioned, human-readable model document, provisionally JSON. Give blocks, ports, wires, subsystems and experiment configurations persistent identifiers independent of display names and screen positions. Store visual coordinates and styles separately from the mathematical graph. Make small edits produce small, deterministic diffs. Resolve profile paths relative to the project and record content digests. Provide an exportable project bundle with assets, attribution, model and run settings.

Each block declares its qualified type and version, parameter schema and units, port names and dimensions, direct feedthrough by input-output pair, state variables, initial conditions, clocks, equations or trusted implementation, events, probes and help. Each run records the model revision, parameter values, chosen initial state, input profile digests, solver settings, versions, random seed, timings, warnings and success status.

Support two explicit connection kinds.

- **Directed signals** carry values. Allow fan-out, require one producer per required input and use explicit sums or multiplexers for combination. Reject incompatible shapes, sample rates or units unless a documented conversion exists.
- **Physical terminals** form networks. Electrical connections enforce common potential and current balance. Require a reference potential for each isolated circuit. Define positive terminal current into the device. Standardize mechanical shaft signs and make conversion to measured signals explicit using sensor and actuator blocks.

The first DC microgrid may use a specialized bus with power-injection branches. Label this approximation explicitly. A bus power port, a physical electrical pin and a scalar control signal must remain distinct. A detailed component cannot silently replace an aggregate energy model.

**Editing policy.** Start with the graph as the editable source of truth. Display generated equations and readable Julia code, with links back to corresponding blocks. Permit supported programmatic edits through the same model API. Export an executable Julia script or project that reproduces the run outside the GUI. State clearly which edits can round-trip. Arbitrary Julia source import is outside version 1.

### 3.2 Execution pipeline

1. Load and migrate the document on a copy. Preserve the original and unknown block data. Open unresolved models in repair mode with actionable diagnostics.
2. Resolve qualified block types, parameters, references and units. Expand hierarchical subsystems while preserving paths for error messages and probes.
3. Build the direct-feedthrough dependency graph. An integrator or unit delay breaks instantaneous dependence. A state-space block with nonzero direct term can still close an algebraic loop. Detect strongly connected components and name the participating ports.
4. Sort acyclic calculations. Initially reject unresolved algebraic loops before simulation. Later solve well-posed linear loops and test residuals and conditioning. For unsupported nonlinear loops, show the cycle and possible remedies. Never insert an implicit delay.
5. Assemble equations and consistent initial values. Use explicit ordinary differential equations where possible and a documented implicit formulation when necessary. Keep a map from simplified variables to original probes.
6. Compile an executable numerical model, instantiate isolated run state, solve, stream plot previews and save results. Cache compiled structure by graph semantics, parameter types/shapes, structural values, solver family and environment. Moving a block must not trigger compilation. Retuning a scalar must reuse compatible code.
7. Save a reproducible result and diagnostics. Cancellation, solver failure or an infeasible controller action must be distinguishable from a successful run. Never display old traces as the current result.

### 3.3 Continuous, discrete and hybrid time

Use seconds internally. Define clock periods and offsets on an exact integer or rational time base when possible. Derive event times from tick indices. Never infer controller ticks from plot points or repeated floating-point addition. Support fixed-step and adaptive integration. Reject incompatible fixed-step settings with a suggested step size.

For the first supported hybrid subset, use this deterministic convention.

1. Integrate to the next scheduled boundary or localized continuous event, using the previous held actuator signals. Save the left limit when requested.
2. Resolve continuous guards and resets in declared priority order. Apply timestamped exogenous inputs with right-continuous semantics. Resolve resulting instantaneous dependencies before sampling.
3. At a shared tick, all due controllers read a consistent snapshot of plant measurements and prior discrete states. Evaluate ordered feedthrough where declared. Compute next states in temporary storage and commit together. Define explicit rate transitions for data crossing sample rates.
4. Apply held outputs, re-establish algebraic consistency, process newly enabled events and log the right limit. Bound same-time iteration and diagnose chattering. A controller initializes and samples at time zero unless configured otherwise.
5. Keep output sampling independent of internal solver steps. Record actual event counts and times. Ensure trial solver evaluations never mutate controller memory or consume random samples.

For a zero-offset period of 0.1 s over [0,1] there are 11 logged sample instants and 10 completed hold intervals. A terminal tick may update controller logs. It adds no time-integrated energy.

### 3.4 Local execution and extensibility

Use a narrow, versioned protocol for validation, compilation, run, cancellation, progress, trace retrieval and export. Include model revision and run ID in every result. Keep the numerical worker alive across edits. Prefer process-local communication or a loopback-only service restricted to the launched session. Avoid per-step calls across the GUI boundary.

Load model files as data. Do not execute arbitrary strings from model documents, evaluate parameter text as Julia, auto-install packages on open or fetch remote assets. Allow custom Julia blocks only through deliberately installed, trusted packages with explicit activation. Validate bundle paths and sizes before extraction. Include an offline example of a third-party block with tests for missing dependency, version mismatch and clean uninstall.

## 4. The classroom interface

The initial layout uses a searchable left palette, a zoomable central canvas, a parameter inspector and dockable scopes. Keep Run, Stop, time horizon and simulation status visible. Support keyboard navigation, undo/redo, copy/paste, autosave recovery, snap-to-grid, clean orthogonal connections, branch placement and readable feedback paths. Distinguish junctions from crossings visually. Show units by the values and avoid relying on color alone.

A user should be able to select a scope signal and locate its source, or select a block and see its equations, states and parameters. Display compilation and execution separately. Preserve prior traces only when selected for comparison. Support time cursors, linked zoom, units, run labels and CSV export at the recorded resolution. Decimate only the displayed trace and preserve extrema.

**First lab, 20-minute target.** Start from a blank canvas. Add a step, signed sum, proportional gain, first-order plant and scope. Feed the plant output back into the negative port. Predict steady-state error, run, change the gain, overlay responses and compare with the generated equation. Replace the gain with a PI controller and explain the influence of saturation. Supply a completed model, a starter model and an instructor answer key.

**Second lab, 35-minute target.** Begin with a battery-only DC bus. Add a supercapacitor branch, choose an EMS policy, introduce a load step and compare peak battery current, bus deviation and remaining storage energy. Explain why an apparent improvement obtained by draining the supercapacitor may disappear under equal terminal-energy conditions.

These durations are usability targets. Record measured completion time and points of confusion if a supervised teaching trial becomes possible. Automated tests alone cannot establish classroom usability.

## 5. Toolbox 1 — Control Systems

### Delivery order

| Increment | Components and operations | Required example |
|---|---|---|
| C1 · First loop | Step, constant, signed sum, gain, integrator, first-order plant, scope, signal log | Negative feedback with an analytical solution |
| C2 · Linear systems | Sine, ramp, product, saturation, transfer functions, continuous and discrete state space, vector split/merge | Compare equivalent mass-spring-damper realizations |
| C3 · Digital control | Sample and hold, unit delay, discrete integrator, rate transition, discrete transfer function, clocks | Sampled control of an integrator |
| C4 · Practical controllers | Continuous and discrete PI/PID, derivative filtering, anti-windup, actuator limits, disturbances and reproducible noise | DC motor speed regulation under a shaft load step |
| C5 · Analysis | Operating point, linearization for the supported smooth subset, poles, zeros, step response, Bode, Nyquist, root locus, margins, controllability and observability | Compare computed and analytical dynamics at an operating point |
| C6 · State feedback | Full-state feedback, LQR and Luenberger observer with explicit state ordering | Stabilize an inverted pendulum near upright, then expose saturation limits |

Define the conventions for derivative on error or measurement, setpoint weights, gain units, filter time constant, integration rule, saturation order and reset. Show the discrete equations in block help. Reject improper transfer functions where the realization would require unsupported ideal differentiation. For linearization, report operating-point residuals. Disable or warn about analyses at discontinuities, active constraints and unsupported multirate points.

For the motor, use the standard armature and shaft equations with a reversible sign convention.

```text
L di/dt = v − R i − ke ω
J dω/dt = kt i − b ω − τload
```

Use a synthetic reference motor with R = 2 Ω, L = 0.1 H, J = 0.01 kg·m², b = 0.01 N·m·s/rad and numerically equal SI constants ke = kt = 0.1. At steady 12 V with zero external torque the speed is 40 rad/s and current is 4 A. The component must expose shaft torque, speed, current and loss power. Reuse this plant in the microgrid drive example.

**Later extensions.** Add Kalman filtering, constrained MPC, robust control and identification through optional adapters after the linear and sampled foundations pass. A simple dispatch optimizer in Toolbox 2 is part of version 1. A general nonlinear MPC suite is separate.

## 6. Toolbox 2 — Microgrids & Energy Management

### 6.1 Two explicit fidelity levels

| Level | Suitable questions | Equations and limitations |
|---|---|---|
| Energy dispatch | How much energy is imported, stored, curtailed or unserved over a day? | Discrete energy balance, charge and discharge efficiencies, converter ratings and storage limits. No instantaneous bus-voltage predictions. |
| Averaged DC dynamics | How does the bus respond to a load step or a reversible generator? How do storage branches share power? | Continuous bus capacitance, averaged converters with finite bandwidth, current limits, internal losses and storage dynamics. No switching ripple estimates. |

Share topology, profile definitions and policy interfaces where the two levels match. Require an explicit mapping between levels and list discarded states. Unsupported reductions must fail visibly. Compare integrated energies only in regimes where both approximations are appropriate.

### 6.2 Minimum component catalog

| Component | Required behavior for the first release |
|---|---|
| DC bus and branches | Named bus with finite capacitance, voltage probe, branch meters, limits and a balance report. Allow multiple instances of each branch type. |
| Load and data source | Constant power, resistance, step, measured profile, deterministic synthetic profile and explicit curtailment or shedding. Define undervoltage behavior. |
| Generation | PV power profile with curtailment, signed generator profile with motoring intervals, grid import/export with bounds and islanding. |
| Battery | Energy model plus an open-circuit voltage and series-resistance model. Support charge/discharge limits, SoC bounds, initial state and energy accounting. Add one RC pair after the base model passes. |
| Supercapacitor | Capacitance, equivalent series resistance, terminal and internal voltage, usable energy, current limit, optional leakage and voltage envelope. |
| Converter | Bidirectional averaged power interface, efficiency by direction, response time, power/current caps, actual versus requested power and saturation flags. |
| Reversible drive | Motor/generator with a shaft input and averaged converter. Use a prescribed torque or speed boundary consistent with the chosen mechanical equations. |
| EMS | Common sampled measurement and command interface, policy selection, traceable constraints, infeasibility reporting and fallback. |

**Branch workflow.** Drag a storage branch onto the canvas, connect it to the bus, select or add a converter and set ratings. Expose both a packaged subsystem and its internal blocks. Discover devices by stable IDs and capabilities. The EMS must work with zero, one or several batteries and supercapacitors. Removing a controlled branch must expose dangling policy assignments before the next run.

### 6.3 Physical accounting

Use positive power for injection into the DC bus. A load has negative bus power and a charging store absorbs power. Meter powers at named boundaries. Use SI units internally with explicit W/kW, J/Wh/kWh and seconds/hours conversions. In dynamic mode, for an ideal bus with only the listed branch powers,

```text
Ebus = ½ Cbus Vbus²
dEbus/dt = Σ Pbranch,bus
```

At low voltage, enforce a documented current limit, load transition or protective shutdown. Report physical infeasibility before the state becomes invalid. A numerical epsilon hiding a constant-power singularity is insufficient.

For a simple energy store, define nonnegative charge and discharge commands at the bus boundary. With Δt in seconds and E in joules,

```text
E[k+1] = E[k] + Δt (ηcharge Pcharge − Pdischarge / ηdischarge)
Pbus = Pdischarge − Pcharge
```

Use this lumped efficiency only for losses within that boundary. In detailed mode, account separately for each converter and internal loss. For a battery with positive discharge current, dSoC/dt = −I/(3600 QAh) under unity coulombic efficiency. For variable open-circuit voltage, compute stored-energy changes by integrating voltage over transferred charge. Include energy in RC states where applicable.

For a supercapacitor with positive discharge current, C dVint/dt = −I without leakage, Vterminal = Vint − R I and Eusable = ½ C (Vint² − Vmin²). Measure dissipation as I²R. Use **internal** voltage for stored energy. Apply current and voltage limits to realized commands. Return unmet power to the balance and expose the reason for clipping.

Every run reports a signed energy ledger. Account for external inputs, served consumption, exports, converter and device losses, and all stored-energy changes including bus and shaft energy where relevant. Report curtailed and unserved energy separately. Integrate actual applied flows using solver states or sufficiently accurate quadrature, never scope pixels. Independently recompute the ledger from exported probes for reference cases.

### 6.4 Controllers to compare

1. **Rule-based dispatch.** Serve demand, absorb surplus, then export or curtail. During deficits respect minimum energy, grid limits and explicit load shedding. Document priorities and tie breaking.
2. **Hybrid storage controller.** Assign the low-frequency net demand to the battery and the remaining fast component to the supercapacitor. Include voltage feedback, supercapacitor energy recovery, saturation redistribution and anti-windup. Show both device and converter limits. Use a sampled supervisory layer and a faster local bus regulator in the dynamic model.
3. **Predictive dispatch.** Use a small rolling-horizon optimization with explicit forecasts, tariff, losses, energy constraints, terminal target, cycling penalty and grid limits. Exclude simultaneous charging and discharging or prove the relaxation valid for that scenario. Apply only the first action, then recompute. Log solve status and runtime. On an infeasible or late solve, flag the condition and invoke a documented feasible fallback or explicit unmet demand.

Give each policy the same timestamped measurement snapshot, available capabilities and past history. Separate forecasts from realized future samples. Label perfect-foresight results as an offline bound. Ensure policy state is reset between experiments. Do not rank controllers using different available information without disclosing it.

### 6.5 Reproducible AWE-inspired case

Use a **synthetic engineering fixture** independent of any UC3M model or measurements. Store the profile generator with the project. Its simplicity makes time alignment and energy accounting testable.

| Time in each 100 s cycle | Signed generator power | Constant demand |
|---|---:|---:|
| [0, 15) s | 0 kW | 1.4 kW |
| [15, 45) s | +6 kW | 1.4 kW |
| [45, 65) s | 0 kW | 1.4 kW |
| [65, 85) s | −2 kW | 1.4 kW |
| [85, 100) s | 0 kW | 1.4 kW |

One cycle generates 180 kJ gross and consumes 40 kJ in retrieval. Net production and demand both equal 140 kJ before losses. A lossy islanded model must draw down stored energy or shed demand. Holding the initial total stored energy indefinitely without another source would indicate an accounting error.

**Starting parameters for exploration.** Use a 400 V bus with 20 mF, a 5 kWh battery initially at 60% with a 5 kW branch, and a 50 F supercapacitor initially at 100 V with 60–120 V limits, 20 mΩ series resistance and a 6 kW branch. Document converter current limits on both sides, efficiency, bandwidth, controller clocks and initial power balance. These values are illustrative. Tune the regulator and state every modification. Include a separate ideal-lossless case with instantaneous balance for the conservation test.

Run one cycle for debugging, ten for regression and 150 for an extended experiment. Compare battery only, hybrid storage, and predictive supervision with identical disturbances and controller information. Add a constrained case with a low initial supercapacitor voltage and a sudden additional load. Compare peak and RMS battery current, absolute battery throughput, DC-bus extrema, time outside the declared band, maximum supercapacitor current, curtailed and unmet energy, losses and terminal stored energy. Use 0.97–1.04 per unit as an illustrative reporting band only. State whether a controller can meet it. Do not force a favorable ranking.

**Profile support.** Accept timestamped CSV with unit, timezone, sign, missing-value policy and interpolation metadata. Default to zero-order hold for interval powers. Convert cumulative kWh meters by differencing and dividing by elapsed hours before converting to watts. Flag resets, gaps, duplicated timestamps and daylight-saving ambiguity. Separate synthetic high-frequency disturbances from the original observations. Provide a small locally generated profile and an optional importer for Open Power System Data. Record licenses and attribution for redistributed samples.

## 7. Milestones and acceptance gates

Treat these as dependency gates. The agent may change the implementation order when experiments justify it. Keep a working application at each gate. Record a runnable command, evidence, remaining gaps and a short decision note before marking a gate complete. A gate can be partially implemented while waiting for an unavailable platform test.

| Gate | Deliverable | Exit condition |
|---|---|---|
| M0 · Feasibility | Audit the workspace, establish a reproducible environment, compare execution options and start a minimal canvas connected to Julia | One real Julia response reaches a plotted trace. Record cold and warm timings. Identify license and dependency risks. |
| M1 · First usable build | Blank canvas, core blocks, typed connections, inspector, play/stop, scope overlays, save/reopen, CLI and gain edits | A student can construct the first loop. G01, G02, C01 and C02 pass. Export a replayable Julia example. |
| M2 · Sampled control | Clock scheduling, saturation, PI/PID, motor, delay, solver selection and event log | C03–C06 pass including coincident ticks and anti-windup. Add an end-to-end motor lab. |
| M3 · Reusable models | Subsystems, equation view, signal inspection, linear analysis, state feedback, documented plugin API and physical RC test | C07, G03 and P01 pass. A separately installed component appears and executes from the palette. |
| M4 · Energy dispatch | Multiple storage branches, generation and load profiles, rule-based EMS, ledger and energy-mode comparison | M01–M04 pass. Users can add, duplicate and delete branches without modifying source. |
| M5 · Averaged microgrid | Dynamic bus, limits, reversible drive, hybrid storage, predictive dispatch and comparison reports | M05–M09 pass. Run the synthetic study and retain unfavorable or infeasible results. |
| M6 · Teaching beta | Two lab packs, starter projects, diagnostics, baseline benchmarks, offline installer and recovery | Clean-machine GUI and CLI replay on Windows and Linux. Record macOS status. All required tests pass on claimed platforms. |
| M7 · Release candidate | Cross-platform packaging, migrations, public APIs, benchmark bundle, license inventory, reproducible build instructions and validation report | Full supported matrix green. Document every unverified platform or capability. Prepare local artifacts without publishing. |

**First work queue.** Inspect the existing repository. Create the minimal schema, one valid feedback fixture and one invalid direct loop. Implement the headless C01 reference, wire the editor to the same runner, construct the loop through UI actions, then save and reload it. After changing the gain, confirm the trace changed and the structural cache hit. Package this small path early to expose startup and dependency problems before expanding the catalog.

## 8. Verification specification

Use independent analytical checks, hand calculations, numerical convergence and cross-implementation comparisons. A snapshot generated by the simulator itself only verifies regression. Label synthetic verification separately from comparison against physical measurements. Test discontinuities at defined left and right limits. The following are initial numerical gates for Float64 reference fixtures. If a threshold is inappropriate, retain the failure, document the conditioning or convergence evidence and justify the revision.

### Editor and control

| ID | Fixture | Expected result |
|---|---|---|
| G01 | Create C01 through UI actions, move nodes, undo/redo, save, reopen, run in CLI and replay exported Julia | Same normalized graph and signal names. Max absolute trace difference ≤ 1e−8 on a common grid for the same solver settings. |
| G02 | Missing input, unit mismatch, unknown block, two drivers, malformed file and unbroken gain loop | Each explains the offending block/port before execution. Preserve recoverable data. An integrator feedback path succeeds. |
| G03 | Nested subsystem, external block, model migration, interrupted save and cancellation during a second run | Preserve IDs and last good save. Explicitly label canceled data. No stale result replaces a newer one. |
| C01 | Unit step from t = 0, plant dy/dt = −y + u, u = 2(1 − y), y(0) = 0 | y(t) = 2(1 − exp(−3t))/3. At 1 s, y = 0.6334752877547574. Max absolute error ≤ 1e−6 over 0–5 s. |
| C02 | Repeat C01 with gain 4 and move the scope | Pole −5, final value 0.8. No structural recompile for either edit. A second run starts from y = 0. |
| C03 | dx/dt = u, x(0) = 0, u[k] = 1 − x[k], zero-order hold with period 0.1 s | x[k] = 1 − 0.9^k. At 1 s, x = 0.6513215599 within 1e−8. Verify 11 tick timestamps, including both endpoints. |
| C04 | Two clocks of 20 ms and 50 ms over 1 s, input step at 0.1 s, unit delay with zero initial output | 51 and 21 ticks, 11 shared instants. Both see the new source at 0.1 s. Each delay emits its previously stored input. Same result after reordering block IDs. |
| C05 | Reference motor in §5, constant voltage and zero load | Steady-state current and speed within 1e−5 relative error at 20 s. Compare transient with an independent matrix exponential. |
| C06 | Saturating PI with conditional integration, Kp = Ki = 1, Ts = 0.1 s, initial integral 0, limits ±1 and constant error +2 for 10 ticks, then zero | With output calculated before state update and outward integration frozen, output stays +1 for 10 ticks then becomes 0. The integral stays 0. |
| C07 | G(s) = 1/(s+1) and a controllable double integrator with LQR | At 1 rad/s magnitude is 1/√2 and phase −45°. Use Q = I and R = 1 for the double integrator in position/velocity order. Expect gain [1, √3] with u = −Kx. Verify the Riccati residual and diagnose an uncontrollable unstable case. |
| P01 | 1 V step into a 1 kΩ resistor and 1 mF capacitor initially uncharged, with ground | At 1 s the capacitor voltage is 0.6321205588 V within 1e−6. Test current balance and detect an isolated circuit lacking a reference. |

### Microgrid and EMS

| ID | Fixture | Expected result |
|---|---|---|
| M01 | 10 kWh store at 50%, charge at 2 kW bus-side for 30 min, then discharge at 1 kW bus-side for 30 min, efficiencies 0.9 and 0.8 | Intermediate 5.9 kWh, final 5.275 kWh, total losses 0.225 kWh. Absolute error ≤ 1e−8 kWh. |
| M02 | Cumulative meter readings 10.00, 10.25 and 10.75 kWh at quarter-hour intervals | Average powers 1 and 2 kW. Preserve 0.75 kWh through energy-preserving resampling. Reject an unexplained meter reset. |
| M03 | Lossless balanced AWE cycle with unconstrained ideal buffer and sufficiently large initial energy | 180 kJ positive generation, 40 kJ retrieval and 140 kJ demand. Zero net storage change within 0.01 J. Repeat after duplicating and splitting the load. |
| M04 | 3 kW demand for 10 min, no generation, empty stores, import cap 1 kW | Import 1/6 kWh, unserved 1/3 kWh. No negative storage. Flag shortfall and identify the binding limit. |
| M05 | 20 mF bus, 400 V initially, net +2 kW for 0.1 s with no other branches active | Final voltage √180000 = 424.2640687 V within 1e−4 V. Repeat with −2 kW from 400 V to obtain 374.1657387 V. |
| M06 | Isolated 50 F supercapacitor initially 100 V, 20 mΩ, discharging at 10 A for 5 s with leakage disabled | Internal voltage 99 V, final loaded voltage 98.8 V. Stored energy falls 4,975 J, of which 10 J is loss and 4,965 J delivered. |
| M07 | Reversible motor drive with both torque signs and converter efficiency below unity | Verify both directions against electrical input, shaft work, magnetic and kinetic energy changes, and losses. No energy gain through a round trip. |
| M08 | Two 1 h slots, demand [0,1] kW, prices [1,3] per kWh, lossless empty 1 kWh store, 1 kW limits, no export, final energy zero | Optimum imports [1,0] kW, cost 1 instead of 3. Force infeasibility with zero import and mandatory service, then verify explicit fallback status. |
| M09 | Ten dynamic AWE cycles, hybrid policy, repeated with a smaller maximum solver step and a tighter tolerance | Relative ledger residual ≤ 1e−4 against absolute energy throughput, including stored-energy changes. Compare RMS current and bus extrema to within 0.5% with engineering-scale floors. Investigate event differences. |

For M07 and M09 define the normalized residual as absolute energy mismatch divided by the greater of 1 J and total absolute energy crossing the selected boundary plus absolute changes in stored energies. Avoid double-counting internal transfers. Tighten integration tolerances and independently verify the residual decreases or reaches the numerical noise floor. Traces sampled too coarsely for accurate integration must be marked accordingly.

### Continuous integration

- **On changes** run core Julia tests, schema migrations, compiler checks, toolbox unit tests, frontend type checks, editor smoke tests and small headless replays. Test rejection of unsafe document content.
- **Extended suite** run larger graphs, event stress cases, random valid and invalid topologies with fixed seeds, solver convergence checks, package resolution and installation on supported systems. Exercise the 150-cycle case outside the fast suite.
- **Release verification** install built artifacts in clean user profiles, disconnect networking, open the two labs, run/export/reopen and reproduce results. Verify non-ASCII paths, spaces, missing optional packages and safe recovery from a worker crash. Keep logs and machine-readable summaries for passed, failed, blocked and skipped cases.

## 9. Performance program

Treat speed as a falsifiable product objective. Publish no ratio without a matched baseline and numerical equivalence. Prioritize time from a student's action to a meaningful result as well as simulations per second.

| Workload | What to measure | Initial engineering target on a declared reference laptop |
|---|---|---|
| First use | From launcher to editable canvas, then to first C01 plot, including compilation | Canvas within 5 s and first result within 20 s from a prepared offline installation |
| Gain tuning | Edit to refreshed plot for C01 with 501 samples, warmed worker | Median ≤ 100 ms and p95 ≤ 250 ms over 50 edits, no structural rebuild |
| Canvas | 500 blocks and 750 routed connections | p95 frame time ≤ 33 ms during recorded pan and drag |
| Control sweep | 1,000 matched DC motor runs with identical logging | Record single-thread and equal-core throughput, allocations, compile cost and amortization point |
| Microgrid | One, ten and 150 cycles, both fidelity levels separately | Time per simulated second, peak memory, ledger residual and accepted/rejected steps |
| Numerical scaling | 10, 100 and 1,000-state sparse plants | Report compilation, initialization and solve time separately with error versus reference |

These targets are provisional. Establish the baseline at M1, retain raw data and revise targets only with evidence. Optimize for one substantial, reproducible speed advantage on a representative ensemble while maintaining interactive responsiveness.

Use the same equations, initial conditions, controller clocks, event behavior, horizon, output resolution, precision, hardware and thread budgets. For disparate solvers, compare runtime at matched achieved error. Record cold process startup, cold model compilation, first run, warm rerun, structural edits, plotting and full export separately. Use at least five independent cold launches and thirty warm measurements for small cases. Record median, p95, variability and memory. Publish environment details, scripts and raw results. Avoid performance regressions by rerunning significant changes on stable hardware.

Where a licensed Simulink installation is available, compare Normal, Accelerator and Rapid Accelerator modes with Fast Restart where supported. Include preparation costs and steady-state throughput for each. Otherwise use a handwritten Julia reference and analytical solutions, prepare the external benchmark protocol and mark the Simulink comparison unmeasured. Include failed cases. Never extrapolate a general speedup from one demonstration.

## 10. Technical references and decision points

Use these primary resources to inspect actual APIs, assess reuse and verify licenses against pinned versions. A link does not establish integration compatibility.

- [Dyad graphical editor](https://help.juliahub.com/dyad/stable/manual/gui.html), [sampled and continuous motor example](https://help.juliahub.com/dyad/stable/tutorials/dc-motor-pi.html) and [ModelingToolkitDesigner.jl](https://github.com/bradcarman/ModelingToolkitDesigner.jl) for existing workflows.
- [Community discussion on hybrid control](https://discourse.julialang.org/t/simulink-alternative-in-julia-for-control-engineering/131961) and [Scilab Xcos](https://www.scilab.org/software/xcos) for teaching needs and comparable tools.
- [ModelingToolkit](https://docs.sciml.ai/ModelingToolkit/stable/), [standard library blocks](https://docs.sciml.ai/ModelingToolkitStandardLibrary/stable/API/blocks/), [differential equation solvers](https://docs.sciml.ai/DiffEqDocs/stable/) and [DiffEqCallbacks](https://docs.sciml.ai/DiffEqCallbacks/stable/) for equation assembly, integration and clock scheduling.
- [ControlSystems.jl](https://juliacontrol.github.io/ControlSystems.jl/stable/), [JuMP](https://jump.dev/JuMP.jl/stable/) and [HiGHS](https://jump.dev/JuMP.jl/stable/packages/HiGHS/) for control and optimization.
- [ElectricGrid.jl](https://github.com/upb-lea/ElectricGrid.jl), [PowerDynamics.jl](https://juliaenergy.github.io/PowerDynamics.jl/stable/), [Sienna](https://sienna-platform.github.io/PowerSystems.jl/stable/), [Microgrids.jl](https://github.com/Microgrids-X/Microgrids.jl) and [EMSx.jl](https://github.com/adrien-le-franc/EMSx.jl) for domain comparisons.
- [Open Power System Data, Household Data, 2020-04-15](https://data.open-power-system-data.org/household_data/2020-04-15/) for open consumption data, attribution and meter interpretation.
- [React Flow custom nodes](https://reactflow.dev/learn/customization/custom-nodes), [PackageCompiler](https://julialang.github.io/PackageCompiler.jl/stable/index.html) and [Julia performance guidance](https://docs.julialang.org/en/v1/manual/performance-tips/) for delivery and profiling.
- [Simulink acceleration](https://www.mathworks.com/help/simulink/ug/performing-acceleration.html) and [Fast Restart](https://www.mathworks.com/help/simulink/ug/how-fast-restart-improves-iterative-simulations.html) for fair comparisons.

## 11. Handoff and completion

Keep a short status file with the last verified milestone, tested revision, exact launch and test commands, unresolved failures, key decisions and next reproducible task. Maintain an acceptance matrix keyed to §8. Every example must open from a clean checkout with documented setup. Bundle the tested model files, exported Julia scripts, reference traces, validation report, performance data, offline installation instructions and license notices.

Before claiming version 1 readiness, demonstrate both labs from a clean installation, rerun the numerical fixtures and identify every unsupported feature. A research-grade claim requires explicit evidence for the intended application. A purely synthetic AWE study establishes numerical behavior in the specified scenarios. Physical validation would require authorized measured data, an uncertainty analysis and independent test conditions.
