# Lab 1 — A first feedback loop (20 minutes)

You need OpenDynamics Studio and nothing else. It works offline.

**Files:** *File › Examples…* has `Lab 1 starter`, `Lab 1 solution: proportional control` and `Lab 1 solution: PI with a limited actuator`. The instructor's key is [LAB1-KEY.md](LAB1-KEY.md).

## 1. Build the loop (6 min)

Start from an empty diagram, or open the starter and skip to the feedback wire.

1. Drag **Step**, **Sum**, **Gain**, **First-Order Plant** and **Scope** from the palette. You can also press `/` and type.
2. Connect Step → Sum (+) → Gain → Plant → Scope by dragging between terminals.
3. Connect the Plant output to the **−** input of the Sum.
4. Set the gain K to 2 and *Stop at* to 5 s.

## 2. Predict, then run (5 min)

Before running, write down two numbers:

- the final value of the output,
- the error that remains.

The plant is τ·dy/dt = −y + u with τ = 1 s, and u = K·(r − y).

Press **Run** (`Ctrl Enter`). Compare the plot with your prediction. Open the **Equations** tab and find the line that closes the loop.

## 3. Change the gain (4 min)

1. Tick **Keep** next to the run, so that it stays on the plot.
2. Set K to 4 and run again. Then try 9.
3. What happens to the final error? What happens to the speed? Can any K remove the error?

Tick **Live** to drag the gain with a slider.

## 4. Add integral action and a limit (5 min)

1. Replace the gain with a **PID Controller**: Kp = 2, Ki = 6, Kd = 0. Its two inputs are the reference and the measurement, so the Sum is no longer needed.
2. Set the limits to ±1.2 and *Stop at* to 8 s. Run with anti-windup *conditional*, keep the run, then run with *none*.
3. Which one overshoots, and why? Look at the controller's *integral* and *unlimited output* in the **Signals** tab.
