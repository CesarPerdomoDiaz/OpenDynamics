# Running simulations

## Settings that change results

| Setting | Meaning |
|---|---|
| Solver | *Tsit5* suits most models. *Rodas5P* is for stiff ones, where time constants differ by a factor of thousands. *RK4* and *Euler* use a fixed step. |
| Relative and absolute tolerance | Accuracy of the integration. Tighten both by 100 and compare if you doubt a result. |
| Output interval | How often results are recorded. It does not change the solution or the controllers' sample times. |
| Mode | *Dynamic* solves the differential equations. *Dispatch* balances energy over long intervals and ignores fast dynamics. |

Switches, limits and sample times are located exactly rather than stepped over. A direct loop with no dynamics in it is refused: put a real delay or lag in it. The program never adds one for you.

## From Julia

```julia
using OpenDynamics
m = loadmodel("examples/labs/lab1-solution.od.json")
setparam!(m, "gain.K", 4)
r = simulate(m)
r["plant.y"][end]        # 0.8
```

At the Julia prompt, `?` before a name shows its help, such as `?simulate`.

## From the command line

The commands below are for the source code, on Windows. On Linux and macOS write `bin/opendynamics`. In the downloaded package the start script is at the top of the folder: `.\opendynamics.cmd` or `./opendynamics`.

```powershell
.\bin\opendynamics.cmd run examples\labs\lab1-solution.od.json --set gain.K=4 --csv result.csv
```

The other commands work the same way. `opendynamics help` lists them all.

```powershell
.\bin\opendynamics.cmd verify examples\control\motor-speed.od.json
```

```powershell
.\bin\opendynamics.cmd sweep examples\control\motor-speed.od.json --over pi.Kp=0.2,0.3,0.5
```

```powershell
.\bin\opendynamics.cmd limits examples\control\motor-speed.od.json --over load.final=0,2
```

`opendynamics fit motor run7.csv --range motor.J=0.001,0.1 --match speed=motor.w` fits a model to a file.

Add `--json` for results that a script can read. The exit status is 0 when all checks pass, 3 when one fails and 4 when one cannot be judged. To judge a folder of student models against one set of requirements, see the [key of Lab 3](../../examples/labs/LAB3-KEY.md#checking-a-whole-class).
