# Examples

Open them in the editor under *File › Examples…*, or run one from a terminal:

```powershell
.\bin\opendynamics.cmd verify examples\vehicle\electric-car.od.json
```

| Vehicles | Shows |
|---|---|
| [Electric car on the urban cycle](vehicle/electric-car.od.json) | How much energy braking brings back |
| [Full acceleration with a permanent-magnet motor](vehicle/traction-motor.od.json) | Battery, inverter, motor and field weakening once the voltage runs out |
| [Charging a car and feeding back](vehicle/charge-and-return.od.json) | A charger that turns round and supplies the house |

| Machines and three-phase networks | Shows |
|---|---|
| [Starting an induction motor on the grid](machines/direct-start.od.json) | Starting current and the swinging torque |
| [Speed control of an induction motor](machines/speed-control.od.json) | Field-oriented control through an inverter |
| [Wind turbine with an induction generator](machines/wind-generator.od.json) | Changing wind on a three-phase grid |
| [A synchronous generator rides through a voltage dip](machines/voltage-dip.od.json) | Whether the generator stays in step |

| Electrical library | Shows |
|---|---|
| [A buck converter with a switch and a diode](electrical/buck-converter.od.json) | The ripple of its current, and where it touches zero |
| [An inverter made of three half bridges](electrical/inverter-with-valves.od.json) | Six transistors with diodes, dead time and a load in star |
| [Three power stations and nine buses](electrical/nine-bus-grid.od.json) | A load flow on the diagram, and a short circuit that the stations survive |
| [An induction motor starts a loaded trolley](electrical/motor-on-the-grid.od.json) | A motor with terminals and a shaft, joined with the older gear and vehicle |
| [A short circuit behind a transformer](electrical/grid-with-fault.od.json) | A fault in one phase, and a breaker that opens at zero current |
| [A drive with every pulse of its inverter](electrical/pulsed-drive.od.json) | Space-vector pulses, real current ripple, two controllers |
| [A motor drive at a weak grid](electrical/drive-at-weak-grid.od.json) | Six diodes distort the voltage of the neighbours, more under load |
| [Power through a link with direct voltage](electrical/direct-voltage-link.od.json) | Two converters with 24 modules each, and a power that turns round |
| [A solar plant rides through a fault](electrical/solar-plant-with-fault.od.json) | The search for the best point, and support for the grid in a voltage dip |
| [Following a weak grid](electrical/phase-locked-loop.od.json) | A phase-locked loop and measurements while one phase drops |
| [A generator that stops swinging](electrical/exciter-and-stabiliser.od.json) | Exciter, stabiliser and governor with their limits |
| [A stepper motor turns a load by half a turn](electrical/stepper-motor.od.json) | Step pulses, the driver with its valves, and the angle under load |
| [A blinking light with a timer](electrical/timer-oscillator.od.json) | Two thresholds, a capacitor, and a period that does not depend on the supply |
| [A wind turbine in a gust](electrical/wind-turbine.od.json) | The most from weak wind, and blades that turn away in strong wind |
| [Two converters keep an island alive](electrical/island.od.json) | Two converters without a grid share a load by the frequency alone |

| Microgrids | Shows |
|---|---|
| [A day on an island](microgrid/island-day.od.json) | Sun, battery and generator set supply a village |
| [One day of energy dispatch](microgrid/one-day-dispatch.od.json) | A house with a tariff that changes with the time of day |
| [A cloud passes](microgrid/passing-cloud.od.json) | A supercapacitor bridges the drop in sunlight |
| [Wind cycle: battery only](microgrid/awe-battery-only.od.json), [hybrid storage](microgrid/awe-hybrid.od.json), [constrained](microgrid/awe-constrained.od.json), [predictive](microgrid/awe-predictive.od.json) | The same demand with four ways of storing and planning energy |
| [Reversible drive](microgrid/reversible-drive.od.json) | A machine that changes from motor to generator |
| [A storage branch taken apart](microgrid/branch-taken-apart.od.json) | What is inside the Battery block |

| Control and circuits | Shows |
|---|---|
| [Motor speed control](control/motor-speed.od.json) | A sampled controller with a voltage limit |
| [Servo drive with a PM machine](control/servo-drive.od.json) | Three controllers at two sample rates |
| [Sampled controller](control/sampled-loop.od.json) | What happens between the samples |
| [Balancing a pendulum](control/pendulum.od.json), [cart and pole](control/cart-pole.od.json) | State feedback, and where a motor limit defeats it |
| [RC circuit](control/rc-circuit.od.json) | Circuit wires, which carry voltage and current together |

| Labs, with answers | Shows |
|---|---|
| [Lab 1](labs/LAB1.md), [key](labs/LAB1-KEY.md) | A first feedback loop |
| [Lab 2](labs/LAB2.md), [key](labs/LAB2-KEY.md) | Battery and supercapacitor |
| [Lab 3](labs/LAB3.md), [key](labs/LAB3-KEY.md) | Motor control to a specification |

[ThermalBlocks](plugins/ThermalBlocks) is a small package that adds blocks to the program, explained in [New blocks](../docs/guide/newBlocks.md). `build.jl` writes all models and checks them.
