# Lab 2 — Instructor's key

Every value was computed with the files in `examples/labs`.

| | Battery only | Hybrid | Hybrid, no recovery |
|---|---:|---:|---:|
| Battery peak current [A] | 24.99 | 20.12 | 16.71 |
| Battery RMS current [A] | 11.48 | 10.47 | 9.36 |
| Lowest bus voltage [V] | 398.36 | 399.67 | 399.67 |
| Losses [Wh] | 2.33 | 3.44 | 3.26 |
| Battery, change in stored energy [Wh] | −49.56 | −52.83 | −48.79 |
| Supercapacitor, change in stored energy [Wh] | – | +2.17 | −1.69 |

**Part 2.** The supercapacitor reacts first. Half a second after the step the battery still gives only 1135 W of the 4500 W, while alone it gave all 4500 W at once. By 39.9 s the battery has taken over 3853 W. The dividing line is the 20 s filter in the energy management block.

**Part 3.** The hybrid system spares the battery: 20 % less peak current and 9 % less RMS current, with a stiffer bus. It is not free. Losses grow by 47 %, because some energy passes through two extra conversions. Here it even ends with *more* energy in the supercapacitor than at the start, which the battery paid for.

**Part 4.** Without recovery the peak falls to 16.7 A, but the supercapacitor ends 1.69 Wh lower. Part of the battery's relief was borrowed. If the step came every 100 s, the supercapacitor would run down a little each time until it reached its lower limit, and then the battery would have to take the whole step again.

Fair ways to compare: require both stores to end where they began, extend the run until they have recovered, or run many cycles and look at one after the pattern has settled. The wind-cycle study in `studies/awe` does the last of these.

**Points worth raising**

- *Unaccounted* in the energy balance is the check on the simulation itself. It should be far below a millionth of the energy handled.
- These are averaged converters. Switching ripple is not in the model, so bus voltage here says nothing about ripple.
