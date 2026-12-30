# The electrical library

At the end of the block library, under *Electrical library*, are blocks for power electronics, machines and power stations: pulse generators, three-phase waves, transforms, measurements, filters, timers and counters, controllers for converters and machines, batteries and solar cells, exciters, governors, and a network with its generators. They come from the package [ElectricalBlocks](../../lib/ElectricalBlocks/README.md), which can also be used without the editor. Its [list](../../lib/ElectricalBlocks/BLOCKS.md) says for each block what its settings mean and where its equations come from.

All of these blocks have signals as inputs and outputs. Blocks with terminals, such as valves and lines, follow later.

![The editor with the electrical library on the left, an exciter on the diagram and its settings on the right](../images/electrical-library.png)

## Start from an example

| Example | Shows |
|---|---|
| *A drive with every pulse of its inverter* | A speed controller, a current controller and a space-vector modulator turn a motor. The currents show their real ripple |
| *Following a weak grid* | A phase-locked loop keeps its angle while one phase loses most of its voltage |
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

## A circuit as one block

The block **Circuit** holds a whole circuit with ideal switches and diodes, written as text:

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

Under *Outputs*, name the values you need, such as `load.voltage, coil.current`. The block then has an input for each source and each gate. Drawing such circuits comes with the next step of the [roadmap](../design/002-roadmap.md).

## What works with these blocks

| | |
|---|---|
| Checks, variations, sweeps, limits, search and fitting | Yes |
| Energy balance | Yes: machines, shafts and circuits report what goes in, what is lost and what is stored |
| Units | Checked on every wire, like all others |
| Linear models, stability and margins | Yes for controllers, transforms and machines. A block with pulses, or one that measures over a period, changes at times of its own, and the program says that such a model has no linear form |
| Dispatch mode | No: it leaves these blocks out, like all signal blocks, and lists them |
| Export as Julia, command line, agents | Yes |
