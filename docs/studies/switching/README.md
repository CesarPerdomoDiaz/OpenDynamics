# Study: circuits with switches and diodes

30 December 2026. **Question:** can circuits with ideal switches and diodes be solved with the engine we have, exactly and fast enough, or do they need a second solver? **Answer:** they fit. This folder is the working model with which the method was chosen. The package [ElectricalBlocks](../../../lib/ElectricalBlocks/README.md) has since replaced it and [corrects it in four points](#what-the-package-corrected).

## Method

With its switches and diodes in given positions, a circuit is linear and can be reduced to `x' = A x + B u`, with capacitor voltages and coil currents as states. The matrices of a position are worked out when it first occurs and then kept.

- **Ideal means ideal.** An open switch is truly open and a closed one may have no resistance. Such a circuit can leave something undetermined: the voltage beside a coil whose switch and diode are both open, or the current between two closed switches in parallel. What is missing is read from the structure of the circuit. It is then filled in by the condition that a coil without a path keeps its current at zero, or by the limit of equal small leakages.
- **Which diodes conduct** is a question with one answer: replace every coil and capacitor by one implicit step of a billionth of a second, and exchange diodes until each current and voltage has the right sign. If the position found does not hold at the present instant either, the circuit settles faster than that, and the step is shortened.
- **When they change** is found inside a solver step, as for all events in the engine.
- **An impossible demand is refused.** If a switch interrupts a coil that has no other path, the current would have to jump. The message says by how much, and how much energy has nowhere to go.
- **Smooth laws** such as the exponential diode are solved by Newton's method in every evaluation, with the states held.

## Results

`cases.jl`, against answers obtained without this code:

| Case | Compared with | Relative error |
|---|---|--:|
| Buck converter with losses, 400 periods from rest | exact solution | 2·10⁻¹² |
| Boost converter whose current reaches zero, ideal parts | exact solution | 5·10⁻¹⁰ |
| Flyback converter with an ideal transformer | exact solution | 7·10⁻¹⁰ |
| Three-phase rectifier with overlapping diodes | textbook formula | 3·10⁻¹¹ |
| Three-phase inverter, 6 switches and 6 diodes, 10 kHz, 0.1 s | exact solution | 3·10⁻¹⁴ |
| Switch that interrupts 5 A in 1 mH | must be refused | refused, 0.0125 J named |

The inverter changed position 7,000 times and took about 80 ms. Working out one of its positions takes 0.2 ms, once for each of the 8 that occur.

**The usual alternative** is a small resistance for a closed part and a small leakage for an open one. The boost converter again:

| Parts | Solver | Difference from the ideal converter | Time |
|---|---|--:|--:|
| ideal | explicit | 5·10⁻¹⁰ | 6 ms |
| ideal | implicit | 2·10⁻¹⁰ | 10 ms |
| 1 mΩ and 1 MΩ | explicit | – | gives up |
| 1 mΩ and 1 MΩ | implicit | 2·10⁻⁴ | 13 to 15 ms |
| 0.1 mΩ and 100 MΩ | implicit | 2·10⁻⁵ | 11 ms |

Most of that difference is the effect of the added resistances, not an error of the solver. A real converter has resistances too, but they should be chosen by the user and not needed by the solver.

`random.jl`, random circuits of 7 to 21 parts, 20 ms each, with the implicit solver. The first 1,002 were used while the method was being corrected, so only the other 3,000 are a fair test:

| | First 1,002 | 3,000 new ones |
|---|--:|--:|
| Ran, every diode right at every step | 838 | 2,493 |
| Ran, one diode off by 4.5 millionths of full scale for less than a picosecond | 1 | – |
| Refused: a stored current or voltage would have to jump | 100 | 289 |
| Refused: part of the circuit is connected to nothing | 3 | 7 |
| **Not solved** | 0 | **5** |
| Not a circuit, because a node has no parts | 60 | 206 |

`smooth.jl` and `spice/compare.jl`, exponential diodes against ngspice 41:

| Circuit | This method | ngspice | Relative difference |
|---|--:|--:|--:|
| Rectifier bridge with a smoothing capacitor | 18.187 754 6 V | 18.187 755 2 V | 3·10⁻⁸ |
| Voltage limiter without any capacitor, voltage | 0.614 082 83 V | 0.614 082 75 V | 1·10⁻⁷ |
| The same, coil current | 4.171 414 8 mA | 4.171 413 9 mA | 2·10⁻⁷ |

## What is open

- **Five random circuits** switch back and forth without end: seeds 1047, 1473, 1676, 3454 and 3929. *Solved since, see below.*
- Many random circuits have time constants below a microsecond. The explicit solver then needs too many steps and the implicit one is required.
- A source that changes in time may not fix a capacitor voltage or a coil current directly. It has to be constant between events, or have a small resistance.
- Smooth diodes beside a coil need the capacitance of the diode, as in reality. That belongs to stage 8.
- The check of the random circuits is the law of the ideal diode at the end of every solver step. It does not compare the course of the solution with a second program.
- All times were taken while other programs kept the computer fully busy, as the best of several runs.

## What the package corrected

Added when the method became a package. Its test loop uses matrix exponentials instead of a solver, so the two codes also check each other. Of 3,170 circuits with states that ran in both, 3,165 agree within 10⁻⁶ of full scale, half of them within 10⁻¹⁰.

- **The five open circuits were a flaw of the search, not of the method.** An event was noticed when a current was a little below zero, and the search went on from there. A coil whose current should have stayed at zero was therefore driven back and forth across it. Now the search starts from exactly zero, where the diode really changed. In the fifth circuit a diode was judged by the next instant although it was wrong now; the search now accepts only positions that hold at both.
- **13 of the 389 refusals because of a jump were wrong.** The search looked 10⁻⁹ s ahead and saw two capacitors joined that meet only after a very fast discharge. Now it also looks closer before it refuses. In six of the 13 the supposed jump would even have gained energy.
- **3 circuits ran that should have been refused.** The allowed jump of a voltage was compared with the largest current. Two ideal capacitors with different voltages were joined, 57 mV apart in the worst case.
- **Short conduction can be missed.** Circuit 2161 has a diode that conducts for 10 µs near the top of a sine. Looking at four points in every solver step is not enough to see that. The new test loop also compares the slopes at both ends.

## What the program must take care of

- Judge zero against the largest voltages and currents of the run so far, never against one instant. At the start or at a zero crossing everything may be zero.
- The search must look closer than the event that started it, or the same event comes back for ever. Begin the search with the diode that raised the event exchanged.
- Read all gates of a circuit at once. If one switch of a pair is handled before the other, there is a short circuit that never existed.
- Put the states back on their constraints before every change. The solver drifts off by rounding.
- A position belongs to one set of parameter values. Runs in parallel with other values need their own.

## Repeat it

```powershell
julia --project=editor/server docs/studies/switching/cases.jl
```

```powershell
julia --project=editor/server docs/studies/switching/random.jl 1003 2002
```

```powershell
julia --project=editor/server docs/studies/switching/smooth.jl
```

```powershell
julia --project=docs/studies/switching/spice -e "using Pkg; Pkg.instantiate()"
```

```powershell
julia --project=docs/studies/switching/spice docs/studies/switching/spice/compare.jl
```
