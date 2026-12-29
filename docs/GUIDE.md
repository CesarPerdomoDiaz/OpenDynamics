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

## Machines, three-phase networks and vehicles

Wires have the colour of what they carry: dark for signals, **blue** for three-phase, **green** for shafts, orange for the DC bus, violet for circuits. Blue and green wires have no direction. Join as many terminals as you like.

- **Shaft:** parts on one green wire turn together, and their inertias add up. A **Gear** joins shafts of different speed.
- **Three-phase:** a network needs a **Three-Phase Grid** or an **Inverter**. At the far end of a line or transformer, a **Capacitor Bank** or a resistive load has to hold the voltage. The program tells you if it is missing.
- **Signs:** a machine counts power into itself, so a generator shows negative power. Driven faster than its field, an induction machine generates.
- **Motor control:** Inverter, machine and **Field-Oriented Controller** show currents and voltages. For minutes of driving, the **Electric Drive** block is one part with a loss formula and runs much faster. Choose the solver Rodas5P for models with a traction battery.

Start from an example under `machines` or `vehicle`. *Wind turbine with an induction generator*, *Electric car on the urban cycle* and *Full acceleration with a permanent-magnet motor* show most of it.

## Run and compare

- Tick **Keep** on a run to leave it on the plot. Tick **Live** to run again while you drag a slider.
- Changing a parameter or moving a block never rebuilds the model. Adding a block or a wire does, which takes a fraction of a second.
- **Signals** plots any signal in the model. **Equations** shows the equations that were solved. **Energy** balances every flow and store.

## State what the model must do

A run that finishes says nothing about whether the model is right. In the **Checks** tab you write down demands, such as "the current never exceeds 14 A" or "the speed settles within 3 s", and press **Run the checks**.

| Result | Meaning |
|---|---|
| Passed | The demand is met by more than the numerical uncertainty, in every variation |
| Failed | It is broken by more than the uncertainty |
| Cannot be decided | The margin is smaller than the uncertainty. Tighten the tolerances, or question a design that depends on it |
| Not judged | A signal is missing, the run stopped early, or the time window lies outside the run |

Each check is run twice, the second time with a hundredth of the tolerance, and also looks between plot samples. The uncertainty covers the numerical solution only. It does not say how well the equations describe a real machine.

- **Variations** repeat all checks with other parameter values: every combination of the extremes for up to five parameters, plus random samples if you ask for them.
- **Show on a plot** runs the worst case. **What moves it?** lists the parameters that change the value most, and which way helps.
- **Try mistakes** reverses signs, drops limits and slips units in a copy of your model, one at a time, and lists the mistakes your checks do not notice.
- Checks are saved with the model.
- **Varies by at most** demands that a signal is steady: its largest value minus its smallest, in a window. Let the window start after the signal has settled.
- **Formula of signals…** in the signal list checks a calculation, such as `ref.y - motor.w`. Signals inside a subsystem are written `drive2/to_v.y`, and what a subsystem puts out `span1.T`. A slash with spaces around it always divides.

## Explore

Nothing here changes your diagram until you apply a result.

- **Sweep a range** varies one value and draws each check as a curve, or two values and shows where every check passes.
- **Find the limits** answers "how far can this go?" It gives the range of one value in which every check passes in every variation, and names the check that fails first beyond it. A value at its limit has no reserve. The range is sampled first, so an exception narrower than the distance between two samples can go unseen.
- **Search for values** looks for settings that pass everything and make one check as small as possible. It then judges them again on variations it has not seen.
- **Fit to a measurement** finds values with which the model reproduces recorded data.

### Fit to a measurement

Choose a CSV file. Its first line names the columns, its first column is the time in seconds of the simulation. A unit in brackets, as in `speed [rpm]`, is converted. Say which signal each column shows, add the values that may change and press **Fit**. The model has to be driven as the real system was: the same inputs at the same times. A recorded input can be played back with a *Data Profile* block.

| The result says | It means |
|---|---|
| The model explains the data | The values are determined, and what remains looks like noise |
| The data do not determine these values | Other values would fit just as well. The notes name them. Do not use the values |
| The best values found do not explain the data | The model differs from reality in some other way. The values are the best of a wrong model |

- The ± is a 95 % interval. It holds if the model is right and the noise is random from one reading to the next.
- State the noise of the measurement if you know it. Without it, only a pattern in what remains can show that the model is wrong.
- **Change only one at a time** fits each value alone and ranks them. Use it to find which single component has changed.
- A good fit is no proof. Compare the fitted model with a recording it has not seen.

## Work with an agent

*Agent › Invite an agent* lets an AI agent on your computer read the diagram you have open. It works with any program that supports MCP, the Model Context Protocol. The dialog shows the setting to add.

- The agent proposes changes and cannot make them. A proposal shows on the diagram, with your checks before and after.
- You accept all of it, part of it, or none, and can leave a note. Accepting is one step for `Ctrl Z`.
- If you changed something else in the meantime, both changes are kept. If you both changed the same thing, you are told and nothing is overwritten.
- A proposal that changes your checks is marked as such and judged by your original ones.

OpenDynamics itself sends nothing over the network. The agent program may send what it reads to its own provider, so check its terms before sharing confidential models.

Agents can also work on files alone, without the editor. [AGENTS.md](AGENTS.md) is written for them.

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

The other commands work the same way. `opendynamics help` lists them all.

```powershell
.\opendynamics.cmd verify examples\control\motor-speed.od.json
```

```powershell
.\opendynamics.cmd sweep examples\control\motor-speed.od.json --over pi.Kp=0.2,0.3,0.5
```

```powershell
.\opendynamics.cmd limits examples\control\motor-speed.od.json --over load.final=0,2
```

`opendynamics fit motor run7.csv --range motor.J=0.001,0.1 --match speed=motor.w` fits a model to a file.

Add `--json` for results that a script can read. The exit status is 0 when all checks pass, 3 when one fails and 4 when one cannot be judged. To judge a folder of student models against one set of requirements, see the [key of Lab 3](labs/LAB3-KEY.md#checking-a-whole-class).

## What it does not do

- No code generation for hardware, no import of Simulink files, and no hydraulic, thermal or multibody parts.
- Converters are averaged: no switching ripple.
- Three-phase networks are balanced: no single-phase faults, no harmonics, no zero sequence. Machines have no saturation, iron loss or temperature.
- Vehicles move straight ahead on wheels that do not slip. The drive cycles leave out the pauses for changing gear, so they are not for certification.
- Results are checked against exact solutions and other solvers, not against measurements. The one exception is the PV module model, which is compared with a published data sheet.
- The transport delay of a continuous model is an approximation. The discrete delay is exact.
