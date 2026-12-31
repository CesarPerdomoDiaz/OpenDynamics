# ElectricalBlocks

Electrical blocks as plain Julia functions, for any simulator. The package needs only LinearAlgebra and Julia 1.10 or later. It is the [electrical library](../../docs/design/002-roadmap.md) of OpenDynamics Studio. All of its blocks work [in the program](../../docs/guide/electricalLibrary.md), those with terminals as drawn circuits.

- **Blocks** have settings, inputs, outputs, states and events. [All blocks](BLOCKS.md) are listed with their settings and sources, `blocks()` gives the same list, `PulseWidthModulator(frequency = 20e3)` makes one, and `check(b)` tests what every simulator relies on. The [interface](../../docs/design/005-library-interface.md) says how they are written.
- **Circuits** with ideal switches, diodes and thyristors are put together from such blocks and become one block themselves. They are described on this page.

Each library has its own folder: `signals`, `machines`, `grids`, `converters`, `threephase`, `heat` and `electronics`. The libraries grow side by side.

## Circuits

An open switch is truly open, a closed one may have no resistance, and the circuit is still an ordinary differential equation: one for each position of the switches.

```julia
using ElectricalBlocks

c = Circuit()
place!(c, "supply", VoltageSource())
place!(c, "valve", IdealSwitch())
place!(c, "freewheel", IdealDiode(0.7))
place!(c, "coil", Inductor(100e-6))
place!(c, "output", Capacitor(100e-6))
place!(c, "load", Resistor(4.0))
join!(c, "supply.p", "valve.a")
join!(c, "valve.b", "coil.a", "freewheel.cathode")
join!(c, "coil.b", "output.p", "load.p")
ground!(c, "supply.n", "freewheel.anode", "output.n", "load.n")

b = CircuitBlock(c; outputs = ("load.voltage", "coil.current"))
savecircuit("converter.circuit", c)
```

The inputs of `b` are `supply_voltage` and `valve_gate`, in the order in which the blocks were placed, and its outputs `load_voltage` and `coil_current`. All units are SI.

| Block | Terminals | Settings | Input |
|---|---|---|---|
| `Resistor` | p, n | resistance | |
| `Capacitor` | p, n | capacitance, start_voltage | |
| `Inductor` | a, b | inductance, start_current | |
| `CoupledInductors` | a1, b1, a2, b2 | inductance1, inductance2, coupling, start_current1, start_current2 | |
| `IdealTransformer` | p1, n1, p2, n2 | ratio | |
| `Gyrator` | p1, n1, p2, n2 | resistance | |
| `VoltageControlledVoltageSource`, `VoltageControlledCurrentSource`, `CurrentControlledVoltageSource`, `CurrentControlledCurrentSource` | p, n, control_p, control_n | gain | |
| `VoltageSource`, `CurrentSource` | p, n | steady | voltage or current |
| `IdealSwitch` | a, b | resistance | gate |
| `IdealDiode` | anode, cathode | forward_voltage, resistance | |
| `IdealThyristor` | anode, cathode | forward_voltage, resistance | gate |
| `VariableResistor` | p, n | usual_resistance | resistance |
| `Potentiometer` | a, b, contact | resistance, least_resistance | place |
| `Varistor` | p, n | voltage, current, exponent | |
| `ExponentialDiode` | anode, cathode | saturation_current, emission_coefficient, resistance, temperature | |
| `CurveResistor` | p, n | voltages, currents | |
| `IncandescentLamp` | p, n | voltage, power, temperature, surroundings, heat_capacity, exponent | |
| `PolynomialVoltageSource`, `PolynomialCurrentSource` | p, n, control_p, control_n, with two controls also control2_p, control2_n | control, controls, coefficients | |
| `ControlledSwitch` | a, b, control_p, control_n | control, on_level, off_level, resistance | |
| `OpenEnd` | a | | |

`OpenEnd` marks a terminal that is left open on purpose; one that is merely forgotten is refused. Voltage counts from the first terminal to the second, and current flows that way through the block. Settings are given in this order or by name, as in `IdealDiode(resistance = 0.01)`.

**Gyrator and controlled sources.** In a gyrator the voltage of each side is proportional to the current of the other: v1 = r·i2 and v2 = −r·i1. A capacitor behind it acts as an inductor, and a winding on a magnetic core is one. A controlled source follows a voltage or a current elsewhere in the circuit at the same instant, so an amplifier with feedback needs no delay. One that acts back on itself with a gain of exactly one is refused.

**Parts with a law.** The current of a varistor or an exponential diode is a curve over its voltage, and the resistance of a variable resistor is a signal. They need no capacitor beside them and work together with ideal valves. The only condition is that the current never falls while the voltage rises.

A circuit file is text. It holds names and numbers, never code, so opening one is harmless:

```
circuit 1
supply = VoltageSource steady=false
valve = IdealSwitch resistance=0.0
join supply.p valve.a
ground supply.n
```

**The longest step.** A simulator looks at the diodes at the end of each of its steps. One that conducts for a shorter time in between is missed, as at the top of a sine. `CircuitBlock(c; largest_step = 3e-4)` limits the steps. A sixtieth of a period is mostly enough, a thousandth finds nearly everything.

## What a simulator calls

The functions are described in the [interface](../../docs/design/005-library-interface.md) and in `src/interface.jl`. They are not exported, because a simulator may have its own of the same name: write `ElectricalBlocks.derivatives!`.

| Function | For a circuit |
|---|---|
| `inports(b)`, `outports(b)` | names, sizes, units and help |
| `feedthrough(b)` | true for a source that an output depends on at once. Always false for gates, so a controller can close the loop |
| `initial_continuous(b)`, `initial_discrete(b)`, `start!(x, z, b, u, t)` | the states at the start |
| `outputs!(y, b, x, z, u, t)`, `derivatives!(dx, b, x, z, u, t)` | outputs and rates |
| `condition_count(b)`, `conditions!(on, b, x, z, u, t)` | two that take turns: the valves have to find a new position. Those of the behaviours follow |
| `event!(x, b, k, on, z, u, t)` | the new position of all valves. A repeated call changes nothing |
| `largest_step(b)` | the longest step |
| `balance(b, x, z, u, t)` | power of the sources, heat, and energy in capacitors and inductors |
| `settings(b)`, `setting_values(b)`, `build(CircuitBlock, values)`, `about(b)` | settings there and back, and what an editor shows |

`u` and `y` hold one array for each port, and the array of a single number has no dimension: `u[1][]`. The states are the capacitor voltages and coil currents in the order of the blocks, then the memory of the valves and one number that says which of the two conditions has its turn. Between events nothing is allocated.

## A block of your own

A block with terminals is a structure with its settings and a few functions. `parts` lists what is between its terminals, with the numbers of the terminals as nodes and higher numbers for nodes inside. An input may hold several values, such as the two gates of a leg; `parts` counts them one by one. In the same way `measures` can name several parts for one output. A text for the user can follow, such as "Current out of the terminal out". After `publish!`, circuit files can name the block, and `check(b)` tests it in a small circuit. The test file [test_circuit.jl](test/circuits/test_circuit.jl) has a complete example, a leg of two switches, two diodes and an inductor.

A block can also have a `behaviour`: a signal block with states and events of its own that reads what the block measures and sets its sources and gates. The [interface](../../docs/design/005-library-interface.md#blocks-with-a-behaviour-of-their-own) describes it. [test_behaviour.jl](test/circuits/test_behaviour.jl) has a fuse and a battery, [test_machine.jl](test/circuits/test_machine.jl) a machine.

A part can have a **law**: `law(b, k, v, s)` gives the current of part `k` at the voltage `v` and its slope, or the voltage at a current. `s` holds signals, so a value can come from outside or from a behaviour:

```julia
parts(b::MyDiode) = [Circuits.law("", 1, 2; usual = 2.6)]
law(b::MyDiode, k, v, s) = (1e-14 * expm1(v / 0.026), 1e-14 / 0.026 * exp(v / 0.026))
```

`usual` is a resistance of about the right size and decides only how fast the answer is found. `check(b)` tests the slope, and that the law never falls. Tables become laws with `Curve(x, y)`, a smooth curve through points that rises wherever they rise.

## The network beneath

The module `ElectricalBlocks.Circuits` does the work. It can be used alone, with numbers as nodes, 0 for the reference:

```julia
using ElectricalBlocks.Circuits

c = Network([source("V1", 1, 0; input = 1), switch("S1", 1, 2; gate = 1), diode("D1", 0, 2),
    inductor("L1", 2, 3, 1e-4), capacitor("C1", 3, 0, 1e-4), resistor("R1", 3, 0, 4.0)])

x, z = initialstates(c), initialmemory(c)   # coil current and capacitor voltage; the position
u, gates = [48.0], [true]
commutate!(x, z, c, u, gates)               # finds the position for these gates
derivatives!(zeros(2), c, x, z, u)          # the change of the states
branch(c, 3, x, z, u)                       # voltage and current of the diode
```

Everything is a function of vectors of numbers.

| | |
|---|---|
| `x` | states: capacitor voltages and coil currents, in the order of the parts |
| `z` | memory: the position of the valves, then the largest voltage and current so far in each piece of the circuit. One number holds 16 valves: the first adds 1 if it conducts, the second 2, the third 4. It changes only at events, so a simulator can hold it as states with derivative zero |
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
| `immediate(c; rows, effort)` | which voltages and currents depend at once on which sources, in any position. In large circuits with gyrators or controlled sources more may count as dependent. `effort` limits the work, by itself to some ten seconds. What is still in doubt then counts as dependent |

What has to be done, by `CircuitBlock` or by a simulator that uses the network directly:

1. Call `commutate!` at the start, when an input jumps and when an event is due. Find the time of the event inside the solver step.
2. Hand over all gates at once. If one switch of a pair is handled before the other, there is a short circuit that never existed.
3. Do not step over short conduction. A diode can conduct for some microseconds near the top of a sine and be off again at the next look.

`rate`, the slope of the sources, is optional. With it a close case, such as a diode whose voltage is just zero, is decided for the next instant. Without it the valve that raised the event turns if the new position holds now, and now and then a second event follows. In 7,000 random circuits and 5,600 with thyristors this took 1 to 2 % more changes of position. The outcome was the same every time, and no state differed by more than 5·10⁻⁸ of full scale.

A solver may vary `z` like any other state to find slopes, by up to 7 millionths of its value: rounding absorbs that. A call of `commutate!` without a reason changes nothing.

A circuit is not changed by its use, so several runs can share one, also in parallel threads. It only collects the equations of the positions that occurred. States and inputs may be of any number type.

## Method

With its valves in given positions a circuit is linear. Nodal analysis turns it into `x' = A x + B u` the first time a position occurs. What an ideal circuit leaves open is read from its structure: a coil without a path keeps its current at zero, and otherwise the limit of equal small leakages counts. Equal ideal transformers in parallel therefore share the current equally.

Zero is judged against the largest voltage and current so far, separately for each piece: what still hangs together when the reference, transformers, gyrators and controlled sources are taken away. So a sensor with microvolts keeps its accuracy beside a converter with 10 kV, also behind a transformer.

If the values of the parts are so far apart that rounding would leave fewer than nine digits, the equations of that position are calculated again with 77 digits.

Which diodes conduct is found by replacing every coil and capacitor by one implicit step of 10⁻⁹ s and exchanging diodes until each has the right sign. This is a linear complementarity problem, which has one solution for passive parts. If the position found does not hold at the present instant, the circuit settles faster than that, and the step is shortened, down to 10⁻¹⁷ s.

**Laws** are seen through waves, `a = v + r·i` and `b = v − r·i`. For a law that never falls, `b` follows from `a` with a slope between −1 and 1, however steep the law is. The matrices of a position stay constant and give `a = S b + c`, where a passive circuit makes no wave longer. So there is one answer, found by Newton's method, typically in three to eight steps. The resistance `r` is chosen for each position as the one that the law sees. Then a single law needs one step. Should Newton's method not end, a search along each step and then a shortened `S` lead to the answer. The result depends on states and inputs only, so a run can be repeated to the last digit.

A thyristor takes part in the search like a diode if its gate is on or if it conducts already. Otherwise it stays open. Without a gate pulse it goes off when its current has ended, also when that only fades away: below 10⁻⁹ of the largest current so far.

Sources: M. K. Çamlıbel, W. P. M. H. Heemels, J. M. Schumacher, *On linear passive complementarity systems*, European Journal of Control 8 (2002). C.-W. Ho, A. E. Ruehli, P. A. Brennan, *The modified nodal approach to network analysis*, IEEE Transactions on Circuits and Systems 22 (1975).

## What it refuses

A `Refusal` names the parts and proposes a change.

| Code | Example |
|---|---|
| `:jump` | The current of L1 would have to jump from 5.0 A to 0.0 A when S1 changes. 0.0125 J would have nowhere to go. |
| `:conflict` | V1 and V2 set the same voltage, and nothing decides between them. Or V1, V2 and S1 form a loop without any resistance, and their voltages do not add up to zero. |
| `:moving` | V1 fixes the voltage of C1, which may change in time. |
| `:circle` | The behaviour of echo needs the voltage of echo.inside to calculate its outputs, and that depends at once on echo.source, which it sets. Or E1 and E2 act back on themselves with a gain of exactly one, so nothing decides the voltages and currents there. |
| `:law` | D does not let the current pass that a coil or a current source drives through it, so its voltage would have no limit. Or: the current of X falls, where it has to rise. |
| `:floating` | Nothing joins R2 and T1 to the reference, so their potentials are undetermined. |
| `:open` | The terminal spare.p is not connected. |
| `:value` | R1 has the value 0.0, which such a part cannot have. |
| `:undecided` | No position was found in which every diode is right. This has not happened in the random circuits below. |

What no position of the valves can cure, such as two voltage sources side by side, is refused when the circuit is made. The rest is refused when it happens.

## Results

| Check | Compared with | Largest error |
|---|---|--:|
| Buck, boost and flyback converter, three-phase inverter | exact solutions | 4·10⁻¹¹ |
| Diode and thyristor bridge with overlap, fired at 30°, 75° and 120° | textbook formula | 3·10⁻¹¹ |
| Thyristor with a coil after one short pulse | exact solution | 2·10⁻¹⁵ |
| Buck converter in a small simulator that knows only states and events | exact solution | 2·10⁻¹³ |
| Buck converter, three-phase rectifier, and 40 random circuits with 478 changes of position | ngspice | 7·10⁻⁷ |
| Converter and three-phase inverter as one block, also with a modulator and in a closed loop | exact solutions | 5·10⁻¹¹ |
| Energy balance of these and of a bridge with coils | | 1·10⁻¹⁰ |
| 107 random circuits and 98 with thyristors as one block, with an implicit solver that is told no slopes | exact propagation | 2·10⁻⁷ |
| 4,002 random circuits, and 1,000 with thyristors | laws of all parts, diodes right after every step | 4·10⁻⁹ |
| Every position of 2,000 networks of any parts between any nodes: 1,051 calculated, 949 refused with the names of the parts | laws of all parts | 3·10⁻¹⁵ |
| Every position of 2,000 networks with gyrators and controlled sources: 656 calculated, 1,344 refused with the names of the parts | laws of all parts | 1·10⁻¹⁴ |
| 1,000 random circuits with transformers and gyrators: 628 ran, 372 refused with a reason | laws of all parts, diodes right after every step | 2·10⁻⁹ |
| Amplifiers with a gain up to 10¹², transformer with windings on a magnetic core | formulas, and an electric circuit | 2·10⁻¹⁵ |
| A circuit with 20 µV beside a converter with 10 kV | the same circuit alone | 9·10⁻¹⁰ |
| Inductances with a ratio of 10³ to 10¹⁵ in one transformer | calculation with 77 digits | 5·10⁻¹⁶ |
| Rectifier behind an amplifier, and 23 random circuits with controlled sources, transformers and gyrators | ngspice | 1·10⁻⁶ |
| Diode, varistor and variable resistor alone, lamp that gets warm | exact solutions, and the heat balance calculated apart | 9·10⁻¹⁰ |
| Every law and Kirchhoff's laws in 1,500 random circuits with valves and up to six laws | the laws of all parts | 1·10⁻¹⁰ |
| Rectifier and limiter with exponential diodes, varistor with polynomial sources, converter with a controlled switch | ngspice | 4·10⁻⁷ |
| Fuse and battery, blocks with a behaviour of their own | exact solutions | 6·10⁻¹⁰ |
| Machine with magnets at an inverter in one circuit, in star and delta, with dead time | the signal form of the machine | 1·10⁻⁸ of full scale |

Of the 4,002 circuits, 3,347 ran and 379 were refused because a stored value would have to jump. Each of these jumps also happens in the same circuit with 1 µΩ and 10 MΩ instead of ideal valves. Another 276 have a node or a piece that nothing joins to the reference.

One evaluation takes 0.5 µs longer with one law, 3 µs with four and 37 µs with forty diodes that all conduct.

In an inverter with 6 switches and 6 diodes, the derivatives take 0.04 µs and a change of position about 7 µs. The equations of a new position take 0.1 to 0.2 ms, once.

## Limits

- **Laws that rise.** A current that falls while the voltage rises, as in a tunnel diode, would allow several answers and is refused. An arc or a load with constant power is described by a state instead, which sets a resistance.
- **Coils and capacitors are linear.** Saturation and values set by a signal come next.
- **With controlled sources there may be no answer, or several.** For passive circuits exactly one position of the valves is right. A source that gives power can break this. The search then ends with `:undecided`, or finds one of the answers. An amplifier can also make a diode switch without end.
- **Zero has a width.** A diode counts as wrong when it is beyond 10⁻⁹ of the largest voltage or current *so far* in its piece of the circuit. After an inrush of 30,000 A this is 30 µA, which can shift a small capacitor by millionths of full scale. What the voltage could drive through the smallest resistor counts as a current too.
- **Small jumps are allowed**, up to a millionth of the same values, because a solver drifts by rounding. In 4 of the 4,144 random circuits that ran, one was larger than 3·10⁻⁸.
- **A source that changes in time** may not fix a capacitor voltage or a coil current directly. Inputs that are constant between events can be declared with `steady`.
- **`immediate` counts every position of the valves**, also those that diodes never take. In a three-level converter with resistances in the valves, the current of a valve therefore counts as dependent on the supply, because two diodes could short it. Voltages and currents of the load do not.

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
