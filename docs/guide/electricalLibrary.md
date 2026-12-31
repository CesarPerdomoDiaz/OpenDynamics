# The electrical library

At the end of the block library, under *Electrical library*, are blocks for power electronics, machines and power stations: pulse generators, three-phase waves, transforms, measurements, filters, timers and counters, controllers for converters and machines, batteries and solar cells, amplifiers and logic, shafts, heat sinks and magnetic circuits, exciters, governors, and a network with its generators. They come from the package [ElectricalBlocks](../../lib/ElectricalBlocks/README.md), which can also be used without the editor. Its [list](../../lib/ElectricalBlocks/BLOCKS.md) says for each block what its settings mean and where its equations come from.

Some have signals as inputs and outputs, such as a controller. Others have terminals and are drawn as [circuits](#circuits), such as a transistor, a transformer or a breaker.

![The editor with the electrical library on the left, an exciter on the diagram and its settings on the right](../images/electrical-library.png)

## Start from an example

| Example | Shows |
|---|---|
| *A drive with every pulse of its inverter* | A speed controller, a current controller and a space-vector modulator turn a motor. The currents show their real ripple |
| *Following a weak grid* | A phase-locked loop keeps its angle while one phase loses most of its voltage |
| *A buck converter with a switch and a diode* | The smallest converter, with the ripple of its current |
| *An inverter made of three half bridges* | Six transistors with their diodes, a dead time, and a load in star |
| *A short circuit behind a transformer* | Cable, transformer, breaker and an earth fault in one phase |
| *A motor drive at a weak grid* | Six diodes, a capacitor and an inverter feed a motor. The more it is loaded, the more the voltage of the neighbours is distorted |
| *Power through a link with direct voltage* | Two grids exchange 4 MW through converters with modules in series, and the power turns round |
| *A solar plant rides through a fault* | The controller finds the best point of the cells and supports the grid while its voltage is low |
| *Three power stations and nine buses* | A grid with phasors: load flow, a short circuit, and stations that swing against each other |
| *A generator that stops swinging* | An exciter reaches its limit, and a stabiliser damps the swings |

They are under *File › Examples…*, in the folder `electrical`.

![A motor whose inverter is switched ten thousand times per second, and the currents of its three phases](../images/pulsed-drive.png)

## Several values on one wire

Three phases travel on one wire, and so do the six gates of an inverter. Such a wire is drawn thicker. The terminals of the block, listed at the bottom of its settings, say how many values each one has.

- **Mux** joins single signals into one wire, and **Demux** takes them apart.
- **Matrix Gain** calculates one set of values from another. The first example uses it as an ideal inverter: gates in, voltages out.
- In a list of signals and in checks, the values have numbers: `motor.current[1]` is the current of phase a.

The order is always the same: phases a, b, c, and for gates the upper valve before the lower one, phase by phase.

## Pulses

A modulator knows when its next edge comes, and the solver stops exactly there. No pulse is missed, however short it is, and the output interval does not matter for the result. It only decides what is recorded.

Both sides of each jump are recorded, up to 20,000 switchings in a run. After that, only the output instants are, and the run says so.

A run takes longer the more pulses it has. Simulate the tenth of a second you are interested in, not a minute.

## Controllers at two speeds

A digital controller reads its inputs at regular instants. Its setting *Sampling frequency* says how often. If a slow controller feeds a fast one, put a **Rate Transition** between them, with the sample time of the receiver. The program asks for it if it is missing.

*Calculation delay* gives the controller one period to calculate, as a real one needs. It is off unless you switch it on.

## Exciters and governors

Everything here is in per unit. The reference, the stabiliser signal and the speed are differences from the operating point, which the settings *Start …* describe. With zero at these inputs the generator stays where it is.

![A generator with exciter, stabiliser and governor, and how its swings fade](../images/exciter.png)

## Circuits

![A grid with cable, transformer, breaker and load. Phase a touches earth, and the breaker opens](../images/grid-with-fault.png)

Join terminals with wires, as many as you like. What hangs together is calculated as one circuit, with ideal switches and diodes that open and close at the exact instant. Each circuit with voltages needs a **Ground** at one place.

- **Three phases are one thick wire.** It joins a to a, b to b and c to c. To reach a single phase, select the block and tick it under *Single phases*, or use a **Phase Splitter**. Crossing two wires between two splitters changes the order of the phases.
- **Measured values** are ticked under *Measurements on the block* and can then be wired to a scope or a controller. All of them are recorded in any case and stand under *Signals*. The older **Voltage Sensor** and **Current Sensor** fit into these circuits as well.
- **Sources and switches** take their value from a signal: a *Three-phase sine* for a grid, a modulator for a transistor, a step for a breaker.
- **An Open End** marks a terminal that is left open on purpose. Any other open terminal is a mistake, and the program says which.

Wires have the colour of what they carry, and only equal ones can be joined.

| Colour | Carries |
|---|---|
| Violet, thick for three phases | Voltage and current |
| Green | Speed and torque of a shaft |
| Ochre | Speed and force of something that moves in a line |
| Red | Temperature and heat |
| Pink | Magnetic flux |

The blue three-phase wires of the older machine blocks describe a balanced network in another way. They cannot be joined with these.

A circuit with very fast parts, such as a cable with capacitance or a transformer with core losses, needs a solver for stiff models. The solver *Automatic* finds that out by itself and changes over. *Run details* says when.

The relative tolerance of a new model is 10⁻⁸. For circuits with pulses and voltages of hundreds of volts, 10⁻⁶ is mostly enough and faster. Run both once and compare.

### Shafts, motion and heat

![A breaker connects an induction motor to the grid. Its shaft turns a gear and a trolley](../images/motor-on-the-grid.png)

Terminals for shafts, for motion in a line, for heat and for magnetic flux are wired like electrical ones. A motor with both kinds of terminals joins the electrical and the mechanical side, and the program calculates both as one circuit.

**The older parts fit onto these shafts.** Join a motor of the library with a *Gear*, a *Vehicle Body*, a *Wind Turbine* or a *Mechanical Load* as you would join the older machines. The older parts that turn together become one body with the sum of their inertias and torques.

The example *An induction motor starts a loaded trolley* shows it.

**A wall.** The *Ground* holds a shaft or something that moves in a line. A brake is a clutch with one side at the Ground, and a spring can end there.

What is on one shaft has to start at one speed. An older part with the initial speed 0 follows the others. A part of the library starts exactly at the speed it says, also at 0, and the program reports a contradiction.

### A circuit as text

The block **Circuit** holds a whole circuit written as text. The package uses the same text, so a circuit can come from there.

```
circuit 1
supply = VoltageSource
valve = IdealSwitch
freewheel = IdealDiode forward_voltage=0.7
coil = Inductor inductance=0.0001
output = Capacitor capacitance=0.0001
load = Resistor resistance=4.0
join supply.p valve.a
join valve.b coil.a freewheel.cathode
join coil.b output.p load.p
ground supply.n freewheel.anode output.n load.n
```

Under *Outputs*, name the values you need, such as `load.voltage, coil.current`. The block then has an input for each source and each gate.

**From a drawing to text.** *File › Export circuit as text* writes a drawn circuit in this form, and *Export circuit as Julia script* writes a script that needs only the package. With several circuits in a model, select a block of the one you mean. On the command line it is `opendynamics circuit model.od.json converter.circuit`, or a file name with `.jl` for the script. The first lines say which signal of the drawing belongs to which input. Older sources, sensors and resistors are written as blocks of the package. Older shaft parts cannot be written.

## Grids with phasors

![Three power stations, nine buses and their load flow](../images/nine-bus-grid.png)

A grid with many machines swings within seconds. For that, sizes and angles of the voltages are enough, and a run of ten seconds takes a moment. The blocks are in the group *Grids with phasors*, and the machines under *Machines for grids*. The example *Three power stations and nine buses* shows all of them.

1. Put a **Bus** where parts of the grid meet. Lines, transformers, loads and machines are joined to buses, never to each other.
2. Set the impedances in per unit. The base is 100 MVA. A block **Grid Settings** changes it.
3. Give each machine its rating, its start active power and its start voltage. One machine, or a **Stiff Grid**, has to balance the rest.

**The load flow is always there.** The program finds it again after each change and shows it at the blocks: voltage and angle at the buses, power at the lines, and an arrow for its direction. The button *Load flow* hides and shows it. If there is no solution, the program names the bus where most power is missing.

**Every run begins at rest.** Machines get what the load flow asks of them. Exciters, governors and stabilisers get the start values that hold the machine there, so their own start values do not count. A machine without an exciter or a governor keeps its field voltage or its power.

**Measured values** of a machine, such as its terminal voltage and field current, are ticked under *Measurements on the block* and wired to the exciter. An input such as *reference* or *stabiliser* counts as zero if nothing is wired to it.

**Short circuits, open lines and lost loads** are settings of the bus, line, load or machine, with the time when they begin and end. Faults of one or two phases need the values for the zero and the negative sequence. The program says which are missing.

A power station fits well into a subsystem with a port of the kind *grid*.

These grids cannot be joined with the circuits above. They know no waveforms and no harmonics.

## What works with these blocks

| | |
|---|---|
| Checks, variations, sweeps, limits, search and fitting | Yes |
| Energy balance | Yes: machines, shafts and circuits report what goes in, what is lost and what is stored |
| Units | Checked on every wire, like all others |
| Linear models, stability and margins | Yes for controllers, transforms and machines. A block with pulses, or one that measures over a period, changes at times of its own, and the program says that such a model has no linear form |
| Dispatch mode | No: it leaves these blocks out, like all signal blocks, and lists them |
| Export as Julia, command line, agents | Yes |
