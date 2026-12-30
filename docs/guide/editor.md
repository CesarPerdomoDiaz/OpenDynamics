# The editor

## Draw

- **Add a block:** drag it from the palette, press `/` and type, or double-click the canvas.
- **Connect:** drag from one terminal to another. Drop an input on an existing wire to branch from it. Drop anywhere on a DC bus to join it.
- **Edit:** select a block and change its parameters on the right. Numbers accept units, such as `20 ms`.
- **Group:** select blocks and press `Ctrl G`. Double-click a subsystem to enter it, `Esc` to leave.

| Key | Action | Key | Action |
|---|---|---|---|
| `Ctrl Enter` | Run | `Ctrl Z` / `Ctrl Y` | Undo / redo |
| `Ctrl S` | Save | `Ctrl C` `X` `V` `D` | Copy, cut, paste, duplicate |
| `/` | Find a block | `F` | Flip |
| `Delete` | Remove | Arrows, with `Shift` | Move by 10, by 50 |

Problems appear on the block concerned and in the **Problems** tab before you run.

## Run and compare

- Tick **Keep** on a run to leave it on the plot. Tick **Live** to run again while you drag a slider.
- Changing a parameter or moving a block never rebuilds the model. Adding a block or a wire does, which takes a fraction of a second.
- **Signals** plots any signal in the model. **Equations** shows the equations that were solved. **Energy** balances the flows and stores of machines, drives and microgrids; circuits are not part of it yet.

## Files

Models are plain JSON files (`.od.json`, described in [model.schema.json](../schema/model.schema.json)) in the `OpenDynamics` folder of your home directory. Saving keeps the previous version as `.bak`. Unsaved work is offered again after a crash. *File › Export project bundle* packs a model with its data and results.
