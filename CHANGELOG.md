# Changelog

## Unreleased

- The goal is now an open electrical library: a [roadmap](docs/design/002-roadmap.md) in eight stages, and a [comparison](docs/design/003-coverage.md) of 435 blocks
- A [study](docs/studies/switching/README.md) of circuits with ideal switches and diodes, the basis of the first stage
- [ElectricalBlocks](lib/ElectricalBlocks/README.md), a package of its own for this and other simulators: circuits with ideal switches, diodes and thyristors, put together by names, saved as text and used as one block. A block can have a behaviour of its own, such as a fuse that melts. Gyrators and controlled sources work inside loops, varistors, exponential diodes, lamps and variable resistors need no capacitor beside them, and small circuits keep their accuracy beside large ones. Parts can have a law of their own, a curve of the current over the voltage, or a value that a signal sets: varistor, exponential diode, lamp, potentiometer, resistor from a table, and sources that are a polynomial of other values. They need no capacitor beside them and work together with ideal valves
- Circuits with ideal switches, diodes and three phases can be drawn: valves, bridges, converters, lines, transformers, breakers and faults of the package have pins on the canvas. Three phases are one thick wire. Three examples show a buck converter, an inverter and a fault behind a transformer
- Small things in the editor: a block gets wider where cut names of its ports would look the same, a measured value with a wire is always drawn, scopes come in the order of the canvas, a missing Ground can be added with a click, and the selected block can be plotted without a scope
- Grids for studies with phasors can be drawn: buses, lines, transformers, loads and machines with their controllers. The load flow stands on the diagram and is found again after each change. Every run begins at rest
- The Ground holds shafts and what moves in a line as well
- Shafts, motion in a line, heat and magnetic flux have wires on the canvas. Motors of the package drive the older gears, loads and vehicles
- Power grids can be drawn, for studies with phasors: buses, lines, transformers, loads, stiff grids and machines with their exciters, governors and stabilisers. The load flow stands on the diagram and follows every change, every run begins at rest, and faults and outages are set at the block with their times
- First steps in the editor: a button that plots the outputs of a selected block, one that adds a missing ground, and the group of each block in the search
- The solver *Automatic*, now the default, begins with an explicit solver and changes to an implicit one where a model is stiff
- A drawn circuit can be written out as a circuit file or as a Julia script that needs only the package
- The signal blocks of that package are [in the program](docs/guide/electricalLibrary.md): on the canvas, in scripts and for agents, with their settings, exact edges and energy balance. Three examples show a drive with every pulse of its inverter, a phase-locked loop and a generator with exciter and stabiliser
- The base for all electrical libraries: an [interface](docs/design/005-library-interface.md) that other simulators can use too, settings, shared conventions, a check for any block, and a [list of all blocks](lib/ElectricalBlocks/BLOCKS.md)
- Signals and control: pulses for bridges with two and three levels, Vienna rectifiers, modules in series and thyristor bridges, with exact edges; transforms for three, five and six phases; mean and RMS values, harmonics, distortion, power and sequences over a period; phase-locked loops; three-phase waves after a programme, with dips and harmonics; the usual waves of circuit simulators, such as pulses and lines through points, as signals and as sources; counters, timers and latches; filters tuned by a signal; RST, sliding-mode and adaptive controllers and a Smith predictor; controllers for DC converters, thyristor bridges, cycloconverters and rectifiers with a power factor of one; a wind turbine with its pitch controller, a tracker for the best operating point, detection of islands, and a controller with which a converter forms a grid
- Machines and drives: shaft with dry friction, induction, permanent-magnet, reluctance, hybrid and brushless machines; control of current, torque and speed, with the least current and a weaker field at high speed; direct torque control; control with a field winding, of brushless and of DC machines; encoder, Hall sensors, position sensor and resolver, and what turns their signals into angle and speed; DC, induction, permanent-magnet and brushless motors with terminals and a shaft, for circuits, with one to six phases; permanent-magnet machines whose flux linkages come from tables, a synchronous machine with a field winding and one or two stars, and iron loss and temperature as options; stepper drivers and a switched reluctance motor with terminals; synchronous machines with a field winding and induction machines whose flux linkages come from tables
- Power stations and grids: 23 types of exciters, stabilisers with one and two inputs, three governors, a load controller, and the pieces they are made of; machines for grid studies, with saturation of rotor and stator, also many at once; a network in phasors with faults of one, two and three phases, outages and the current into both ends of every line; a load flow, and a source for circuits that begins in one; long lines and cables with travelling waves, also from the places of their wires, without any delay in between; a simple generator with droop; networks with hundreds of buses in less than a second for ten seconds, and the modes in which their machines swing
- Power electronics: valves with diodes and snubbers, bridges, buck, boost and buck-boost converters, gate drivers, switches, breakers and faults, lines, and transformers with taps; batteries, supercapacitor, fuel cell, electrolyser, solar cells, fuse, relay, power sensor, and loads with constant power or current; converters and bridges described by their mean values; switches that a voltage or a current turns, a current limiter, and a cable with plugs
- Three-phase networks with a conductor for each phase: sources, loads, harmonic filters, lines, transformers in every connection, switches, breakers, faults and a meter; bridges with two and three levels, Vienna, diode and thyristor rectifiers, and converters with modules in series; transformers with three windings and with any phase shift, coupled windings and lines with any number of conductors, and loads that follow signals
- Heat, motion and magnetism as circuits: bodies, walls, ladders and heat sinks; shafts, gears, springs, racks and masses, with dry friction, clutches and stops that stick and slip at the exact moment; windings on cores with air gaps, magnets and eddy currents; solenoid, piezo actuators, linear motor, and actuators with their electronics; thermocouple, Peltier element, accelerometer, gyro, proximity sensor, strain gauges in a bridge, pressure transducer, and a rotor with magnets for windings around it
- Electronics: amplifiers with finite gain and bandwidth between their rails, a push-pull output, comparators, logic gates, latches and flip-flops; a timer, a crystal, an oscillator that follows a voltage, a multiplier, a thyristor with a gate terminal, light-emitting diode, photodiode and optocoupler; a network with several ports from a fit of its S-parameters
- Further examples with drawn circuits: a link with direct voltage whose converters have 24 modules each, a motor drive at a weak grid, a solar plant that rides through a fault, a wind turbine in a gust, two converters that keep an island alive, a stepper motor under load, a blinking light with a timer. Three power stations at nine buses show a drawn grid
- A new order of folders. The start scripts are in `bin`, the editor is in `editor`, and the guide has chapters
- A [block reference](docs/blocks.md) with the terminals and settings of every block

## 0.2.0 (2026-12-29)

The first public version, meant for testing. The interface may still change.

### Models and simulation

- Block diagrams, drawn in the editor or written in Julia, with continuous, sampled and event-driven parts and subsystems
- Explicit, implicit and fixed-step solvers. Sample times, limits and switches are located exactly
- Dispatch mode for energy over days, beside the dynamic mode

### Blocks

- 107 blocks for control, circuits, electrical machines, three-phase networks, drives, vehicles and DC microgrids
- 27 examples and three labs with answers
- Blocks of your own as a Julia package

### Analysis

- 20 kinds of demand a model must meet, judged with their numerical uncertainty and over variations
- Sweeps, the permitted range of a value, a search for values, and fitting to measured data
- Linear models, stability, margins and an energy balance

### Other ways to work

- A command line, and export of a run as a Julia script
- An MCP server. An invited agent proposes changes to the open diagram, and the person decides
- Downloads for Windows and Linux that need no installation

### Known limits

- Converters are averaged, and three-phase networks are balanced. Machines have no saturation, iron loss or temperature.
- Results are compared with exact solutions and other solvers. Only the solar module is compared with published data, nothing with our own measurements.
- The engine is tested automatically on Windows, Linux and macOS, the editor in Chrome only. There is no download for macOS.
- Circuits are not part of the energy balance.
- Large circuits compile slowly, and dynamic microgrid models need about 250 solver steps per simulated second.
- Fitting has been tested with synthetic data only.
