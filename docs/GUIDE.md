# User guide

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
- **Signals** plots any signal in the model. **Equations** shows the equations that were solved. **Energy** balances every flow and store.

## Settings that change results

| Setting | Meaning |
|---|---|
| Solver | *Tsit5* suits most models. *Rodas5P* is for stiff ones, where time constants differ by a factor of thousands. *RK4* and *Euler* use a fixed step. |
| Relative and absolute tolerance | Accuracy of the integration. Tighten both by 100 and compare if you doubt a result. |
| Output interval | How often results are recorded. It does not change the solution or the controllers' sample times. |
| Mode | *Dynamic* solves the differential equations. *Dispatch* balances energy over long intervals and ignores fast dynamics. |

Switches, limits and sample times are located exactly rather than stepped over. A direct loop with no dynamics in it is refused: put a real delay or lag in it. The program never adds one for you.

## Your own data

Select a **Data Profile**, **Load** or **Generator** and import a CSV with a time column and a value column. Lines starting with `#` describe it:

```
# unit: kW
# kind: power
# timezone: UTC
utc_timestamp,load
2026-01-01T00:00:00Z,1.2
```

`kind: cumulative` is for meter readings in kWh. Meter resets, repeated timestamps and missing values are reported, not repaired silently.

To cut a load profile out of the [Open Power System Data household package](https://data.open-power-system-data.org/household_data/2020-04-15/), download one of its CSV files yourself and run:

```powershell
.\opendynamics.cmd opsd household_data_15min_singleindex.csv load.csv --column DE_KN_residential1_grid_import --from 2016-06-01 --days 7
```

The new file carries the attribution its licence asks for. Keep those lines if you share it.

## Files

Models are plain JSON files (`.od.json`, described in `schema/model.schema.json`) in the `OpenDynamics` folder of your home directory. Saving keeps the previous version as `.bak`. Unsaved work is offered again after a crash. *File › Export project bundle* packs a model with its data and results.

## Without the editor

```powershell
.\opendynamics.cmd run examples\labs\lab1-solution.od.json --set gain.K=4 --csv result.csv
```

```julia
using OpenDynamics
m = loadmodel("examples/labs/lab1-solution.od.json")
setparam!(m, "gain.K", 4)
r = simulate(m)
r["plant.y"][end]        # 0.8
```

## What it does not do

- No code generation for hardware, no variable-structure or multi-physics modelling beyond the electrical and microgrid blocks, and no import of Simulink files.
- Converters are averaged: no switching ripple.
- Results are checked against exact solutions and other solvers, not against measurements.
