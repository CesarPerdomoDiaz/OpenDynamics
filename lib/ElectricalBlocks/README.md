# ElectricalBlocks

Electrical blocks as plain Julia functions, for any simulator. The package needs only LinearAlgebra and Julia 1.10 or later. It is the [electrical library](../../docs/design/002-roadmap.md) of OpenDynamics Studio, which will use it in one of the next steps.

- **Blocks** have settings, inputs, outputs, states and events. `blocks()` lists them, `PulseWidthModulator(frequency = 20e3)` makes one, and `check(b)` tests what every simulator relies on. The [interface](../../docs/design/005-library-interface.md) says how they are written.
- **Circuits** with ideal switches, diodes and thyristors are described on this page.

Each library has its own folder: `signals`, `machines`, `grids`, `converters`, `threephase`, `heat` and `electronics`. The first block is there; the libraries grow side by side.

## Circuits

An open switch is truly open, a closed one may have no resistance, and the circuit is still an ordinary differential equation: one for each position of the switches.

```julia
using ElectricalBlocks

c = Circuit([source("V1", 1, 0; input = 1), switch("S1", 1, 2; gate = 1), diode("D1", 0, 2),
    inductor("L1", 2, 3, 1e-4), capacitor("C1", 3, 0, 1e-4), resistor("R1", 3, 0, 4.0)])

x, z = initialstates(c), initialmemory(c)   # coil current and capacitor voltage; the position
u, gates = [48.0], [true]
commutate!(x, z, c, u, gates)               # finds the position for these gates
derivatives!(zeros(2), c, x, z, u)          # the change of the states
branch(c, 3, x, z, u)                       # voltage and current of the diode
```

Nodes are numbers, and 0 is the reference. All units are SI.

## Use it in a simulator

Everything is a function of vectors of numbers.

| | |
|---|---|
| `x` | states: capacitor voltages and coil currents, in the order of the parts |
| `z` | memory: the position of the valves, then the largest voltage and current so far. One number holds up to 53 valves; valve `j` adds 2^(j−1) if it conducts. It changes only at events, so a simulator can hold it as states with derivative zero |
| `u` | values of the sources |
| `gates` | signals of switches and thyristors, on above one half |

| Function | |
|---|---|
| `nstates(c)`, `ninputs(c)`, `ngates(c)`, `nvalves(c)`, `nmemory(c)` | lengths of the vectors |
| `initialstates(c)`, `initialmemory(c)` | their first values |
| `derivatives!(dx, c, x, z, u)` | change of the states |
| `branch(c, k, x, z, u)`, `branches!(y, c, x, z, u)` | voltage and current of one part, or of all |
| `isclosed(c, j, z)` | does valve `j` conduct? |
| `conducts(c, j, x, z, u, gates)` | should it conduct now? If the two differ, an event is due |
| `margins!(g, c, x, z, u, gates)` | the same as numbers that fall below zero at the event, to find its time |
| `commutate!(x, z, c, u, gates; rate)` | the new position and the corrected states. `commutate` returns them and changes nothing |
| `immediate(c)` | which voltages and currents depend at once on which sources, in any position |

What the simulator has to do:

1. Call `commutate!` at the start, when an input jumps and when an event is due. Find the time of the event inside the solver step.
2. Hand over all gates at once. If one switch of a pair is handled before the other, there is a short circuit that never existed.
3. Do not step over short conduction. A diode can conduct for some microseconds near the top of a sine and be off again at the next look.

`rate`, the slope of the sources, is optional. With it a close case, such as a diode whose voltage is just zero, is decided for the next instant. Without it the valve that raised the event turns if the new position holds now, and now and then a second event follows. In 7,000 random circuits and 5,600 with thyristors this took 1 to 2 % more changes of position. The outcome was the same every time, and no state differed by more than 5·10⁻⁸ of full scale.

An implicit solver that varies all states to find their influence should leave `z` out: half a position means nothing.

A circuit is not changed by its use, so several runs can share one, also in parallel threads. It only collects the equations of the positions that occurred. States and inputs may be of any number type.

## Method

With its valves in given positions a circuit is linear. Nodal analysis turns it into `x' = A x + B u` the first time a position occurs. What an ideal circuit leaves open is read from its structure: a coil without a path keeps its current at zero, and otherwise the limit of equal small leakages counts.

Which diodes conduct is found by replacing every coil and capacitor by one implicit step of 10⁻⁹ s and exchanging diodes until each has the right sign. This is a linear complementarity problem, which has one solution for passive parts. If the position found does not hold at the present instant, the circuit settles faster than that, and the step is shortened, down to 10⁻¹⁷ s.

A thyristor takes part in the search like a diode if its gate is on or if it conducts already. Otherwise it stays open. Without a gate pulse it goes off when its current has ended, also when that only fades away: below 10⁻⁹ of the largest current so far.

Sources: M. K. Çamlıbel, W. P. M. H. Heemels, J. M. Schumacher, *On linear passive complementarity systems*, European Journal of Control 8 (2002). C.-W. Ho, A. E. Ruehli, P. A. Brennan, *The modified nodal approach to network analysis*, IEEE Transactions on Circuits and Systems 22 (1975).

## What it refuses

A `Refusal` names the parts and proposes a change.

| Code | Example |
|---|---|
| `:jump` | The current of L1 would have to jump from 5.0 A to 0.0 A when S1 changes. 0.0125 J would have nowhere to go. |
| `:conflict` | V1, V2 and S1 form a loop without any resistance, and their voltages do not add up to zero. |
| `:moving` | V1 and C1 fix a stored voltage to a source that changes in time. |
| `:floating` | Nothing joins R2 and T1 to the reference, so their potentials are undetermined. |
| `:value` | R1 has the value 0.0, which such a part cannot have. |
| `:undecided` | No position was found in which every diode is right. This has not happened in the random circuits below. |

## Results

| Check | Compared with | Largest error |
|---|---|--:|
| Buck, boost and flyback converter, three-phase inverter | exact solutions | 4·10⁻¹¹ |
| Diode and thyristor bridge with overlap, fired at 30°, 75° and 120° | textbook formula | 3·10⁻¹¹ |
| Thyristor with a coil after one short pulse | exact solution | 2·10⁻¹⁵ |
| Buck converter in a small simulator that knows only states and events | exact solution | 2·10⁻¹³ |
| Buck converter, three-phase rectifier, and 40 random circuits with 478 changes of position | ngspice | 7·10⁻⁷ |
| 4,002 random circuits, and 1,000 with thyristors | laws of all parts, diodes right after every step | 4·10⁻⁹ |

Of the 4,002 circuits, 3,347 ran and 379 were refused because a stored value would have to jump. Each of these jumps also happens in the same circuit with 1 µΩ and 1 GΩ instead of ideal valves. Another 276 have a node or a piece that nothing joins to the reference.

In an inverter with 6 switches and 6 diodes, the derivatives take 0.04 µs and a change of position about 7 µs. The equations of a new position take 0.1 to 0.2 ms, once.

## Limits

- **Linear parts only.** Smooth laws, saturation and controlled sources come later. For active parts it is not proven that the search ends.
- **Zero has a width.** A diode counts as wrong when it is beyond 10⁻⁹ of the largest voltage or current *so far*. After an inrush of 30,000 A this is 30 µA, which can shift a small capacitor by millionths of full scale.
- **Small jumps are allowed**, up to a millionth of the same values, because a solver drifts by rounding. In 4 of the 4,144 random circuits that ran, one was larger than 3·10⁻⁸.
- **A source that changes in time** may not fix a capacitor voltage or a coil current directly. Inputs that are constant between events can be declared with `steady`.
- **`immediate` is exact for up to 12 valves**, counting a switch and its diode as one. Beyond that it can name dependences that never occur, which a simulator may take for an algebraic loop.

## Test it

```powershell
julia --project=lib/ElectricalBlocks -e "using Pkg; Pkg.test()"
```

```powershell
julia --project=test/reference/ngspice -e "using Pkg; Pkg.instantiate()"
```

```powershell
julia --project=test/reference/ngspice test/reference/ngspice/runtests.jl
```
