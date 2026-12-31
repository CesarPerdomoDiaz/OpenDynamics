# Machines in circuits

How a machine gets terminals, so that it can be joined to an inverter that is simulated switch by switch. Written on 30 December 2026. The easy case is tested in [test_machine.jl](../../lib/ElectricalBlocks/test/circuits/test_machine.jl), the hard one is worked out here and only its equation is tested.

## The question

The machines of the library take voltages and give currents. An inverter does not always decide the voltage: while all valves of a leg are open, in every dead time and at the start, the machine does. With a machine that only gives currents, an open leg would need an extra resistor to have a voltage at all. So the network has to know the inductance of the machine. The rest, flux, torque and rotor, stays in ordinary equations.

## The easy case: an inductance that does not depend on the angle

Each winding is a resistor, a coil and a source in series. A [behaviour](005-library-interface.md#blocks-with-a-behaviour-of-their-own) sets the source to the voltage that the rotor induces, and calculates the torque.

    v = R i + L di/dt + e

| Machine | L | e |
|---|---|---|
| magnets on the surface | L_d = L_q | speed times the slope of the magnet flux over the angle |
| brushless DC | L of a phase less that shared with the others | the same with a trapezoidal flux |
| DC machine, universal machine | L of the armature. The field winding is a second coil | speed times field flux |
| induction machine | L_s − L_m²/L_r | (L_m/L_r) dψ_r/dt. The flux ψ_r of the rotor is a state of the behaviour |
| synchronous machine with equal L″_d and L″_q | L″ | from the fluxes of field and damper windings, which are states |

**There is no circle.** e depends on angle, speed, rotor flux and at most on the currents. Currents of coils are states, so everything can be calculated in one go. The torque uses them too and drives nothing in the circuit.

**Star.** The three windings end in a node inside the block. If all valves are open, the three currents are zero, and the voltages of the terminals follow from e alone. A neutral is that node as a fourth terminal.

**Delta.** The windings lie between the terminals. A current can run in a circle through all three, and so it can with a neutral. For it the inductance is another one, L_0. Coupled coils describe both: (2L + L_0)/3 for each winding and (L_0 − L)/3 between two of them. In a star without neutral L_0 has no effect.

**The solver** notices nothing: a few more states, the same matrices for each position of the valves, no extra resistor and no fast time constant.

Tested with a permanent-magnet machine at an inverter with six valves and six diodes, in star and in delta: from rest, driven, and so fast that it charges the battery through the diodes before the first pulse. All valves are open at the start and for 2 µs at each change. The signal form of the same machine, written in d and q, gets the same voltages. The currents of both agree within 10⁻⁸ of full scale, which is what the battery can drive through the resistance of a winding, and the torque within 10⁻⁷ of its largest value.

## The hard case: an inductance that turns with the rotor

With buried magnets, in a reluctance machine and in a synchronous machine without full dampers, L_d and L_q differ. In phase quantities the inductance then changes with the angle. No constant coil can be right: at the first instant after a switch changes, the slope of the current is v/L at the present angle. The usual ways around it are a resistor beside the machine or a damper winding that does not exist. Both add a fast time constant and a false current, and are not used here.

The exact way needs little. The coils get the **smaller** of the two inductances, which is the same in all directions. What is missing acts only along one axis:

    e = … + (L_q − L_d) · q · (di_q/dt),   q = direction of the q axis in phases

Here the dots are voltages that follow from angle, speed and currents, as before. If L_d is the larger one, the axes change places.

This voltage depends on a slope, and the slope depends at once on the voltage, in a straight line: di_q/dt = a − b s. That is one equation for one number,

    s = (L_q − L_d) a / (1 + (L_q − L_d) b)

It always has a solution, because b is never negative: a voltage against the current of a passive network cannot make it grow. The matrices of the network stay as they are, for every angle. The test calculates the slopes this way for random angles and positions of the valves, and compares them with coils that have the inductances of that angle: equal within 10⁻¹⁴. The rotor stands still in it, because speed only adds to the known voltages.

**Saturation** is the same with two numbers. The behaviour knows the flux as a function of i_d, i_q and, if wanted, the angle. Its slopes at the present current are the inductances that count now, L_dd, L_qq and L_dq. The coils get a constant inductance below all of them, and two linear equations give the rest. **Switched reluctance machines** need one equation for each phase, with the slope of its own flux.

**What it means for the solver.** One to three linear equations at each evaluation, with numbers that the present matrices already give. The search for the valves that conduct has to include them, because it asks which way a current will go next: without them it would take the wrong slope. This is what nonlinear parts need as well. So machines of this kind come with the third step, values set by signals and nonlinear parts, and not before. Until then a block for them refuses L_d ≠ L_q in its form with terminals and names the signal form.

The first part of this step exists: [laws and values set by signals](005-library-interface.md#parts-with-a-law) for parts between two nodes, solved together with the search for the valves. Coils and capacitors follow, then several windings.

## What to build

1. The form with terminals has the same settings as the signal form and the same equations for torque and rotor. Its inputs are angle and speed, so it joins the same shafts.
2. First those with a constant inductance. In the induction machine the flux of the rotor stays a state of the behaviour, and only the resistance of the stator is a resistor of the circuit.
3. Every machine is compared with its signal form, in star and in delta, with all valves open at the start and with a dead time.
