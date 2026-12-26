# Lab 2 — Sharing a load step between two stores (35 minutes)

**Files:** *File › Examples…* has `Lab 2 starter: battery-only DC bus` and `Lab 2 solution: hybrid storage`. The instructor's key is [LAB2-KEY.md](LAB2-KEY.md).

The orange bar is a 400 V DC bus. Anything connected to it exchanges power with it. Positive power flows **into** the bus.

## 1. Battery alone (8 min)

1. Open the starter and run it. The load steps from 1 kW to 4.5 kW at 20 s and back at 40 s.
2. In the **Energy** tab, note the battery's peak and RMS current, the lowest bus voltage, the losses and the change in stored energy.
3. Tick **Keep**.

## 2. Add a supercapacitor (10 min)

1. Drag a **Supercapacitor** below the bus. Drag from its square terminal to anywhere on the bus.
2. Select **Energy management**. Set the policy to **hybrid**. Under *Storage roles*, *auto* already makes the battery slow and the supercapacitor fast.
3. Plot the supercapacitor's *bus power* from the **Signals** tab, next to the battery's.
4. Run. Which store reacts first? Which one carries the load at 39 s?

## 3. Compare (7 min)

Fill in this table from the *Comparison* in the **Energy** tab.

| | Battery only | Hybrid |
|---|---|---|
| Battery peak current | | |
| Battery RMS current | | |
| Lowest bus voltage | | |
| Losses | | |
| Change in stored energy, battery | | |
| Change in stored energy, supercapacitor | | |

Which is better? For what?

## 4. An improvement that is not one (10 min)

1. Keep the hybrid run. Set *Recovery time* to `1e6` s, so the supercapacitor is never recharged on purpose. Run.
2. The battery's peak current falls again. Look at the supercapacitor's change in stored energy before you celebrate.
3. What would happen if the same load step came every 100 s?
4. How would you make the comparison fair?
