# Getting started

Your first model is a feedback loop: a controller compares a wanted value with a measured one and drives a plant until they agree, almost. It takes about ten minutes.

## In the editor

Start OpenDynamics Studio as the [README](../../README.md#install) describes. The editor opens in your browser with an empty diagram.

1. Drag **Step**, **Sum**, **Gain**, **First-Order Plant** and **Scope** from the library on the left. Or press `/` and type a name.
2. Connect Step → Sum (+) → Gain → First-Order Plant → Scope by dragging from terminal to terminal.
3. Connect the output of the plant to the **−** input of the Sum. This closes the loop.
4. Select the Gain and set *Gain K* to 4 on the right. Set *Stop at* in the toolbar to 5 s.
5. Press **Run**, or `Ctrl Enter`.

The output rises to 0.8 and stays there. A gain alone always leaves an error, here 1/(1 + 4). Tick **Keep** next to the run, set the gain to 9 and run again: the error is smaller and the response faster.

[Lab 1](../../examples/labs/LAB1.md) goes on from here. It removes the error with a PI controller and shows what a limited actuator does.

## In Julia

The same model as a script. Start Julia with `julia --project=.` in the project folder.

```julia
using OpenDynamics

m = Model("first loop")
add_block!(m, "ref", "control.step")
add_block!(m, "error", "control.sum"; signs="+-")
add_block!(m, "gain", "control.gain"; K=4)
add_block!(m, "plant", "control.first_order")
connect!(m, "ref.y" => "error.u1")
connect!(m, "plant.y" => "error.u2")
connect!(m, "error.y" => "gain.u")
connect!(m, "gain.y" => "plant.u")

r = simulate(m; tStop=5)
r["plant.y"][end]                        # 0.8

savemodel("first-loop.od.json", m)       # a readable text file that the editor opens
```

`simulate` returns the time in `r.t` and every signal by its name, block and terminal joined by a dot. The names of blocks and terminals are in the [block reference](../blocks.md).

## Next

- [The editor](editor.md) explains keys, comparing runs and files.
- [Checking and exploring](checks.md) shows how to state what a model must do, so that the program can judge it.
- The [examples](../../examples/README.md) range from a pendulum to an electric car.
