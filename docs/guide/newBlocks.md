# Adding your own blocks

An extension is an ordinary Julia package with a `register()` function. The editor, the command line and exported scripts then know its blocks. Nothing in OpenDynamics Studio has to change.

`examples/plugins/ThermalBlocks` is a complete example: a heated room and a thermostat, with tests.

## Install, list, remove

```powershell
.\bin\opendynamics.cmd plugin add examples\plugins\ThermalBlocks
```

Restart the studio afterwards. `plugin list` and `plugin remove ThermalBlocks` do what they say.

**An extension is a program and runs with your permissions. Install only what you trust.** Opening a model never installs or runs one: a model that needs a missing extension opens, names it, and keeps its data unchanged when saved.

## The package

`Project.toml` must state the block interface it was written for:

```toml
[opendynamics]
api = "1"
```

A package for another interface version is refused with a message, and so is one that fails to load. Neither affects the other blocks.

## A block

A block is data plus small functions that return Julia **expressions**. The compiler puts the expressions of all blocks into one function for the whole model.

```julia
register_block!(BlockDef(; type="thermal.room", title="Room", category="Thermal", symbol="text:°C",
    params = [param(:C, 5.0e5; label="Heat capacity"), param(:UA, 100.0; label="Heat loss"), param(:T0, 15.0; label="Initial temperature")],
    ports  = prm -> ([port(:q; label="heat", unit="W"), port(:outside; optional=true, default=5.0)],   # inputs
                     [port(:T; label="temperature"), port(:loss; unit="W", probe=true)]),              # outputs
    nx     = b -> 1,                                   # one continuous state
    x0     = b -> [b.prm[:T0]],
    out    = (b, q) -> Any[q === :T ? x(b) : :($(p(b, :UA)) * ($(x(b)) - $(u(b, :outside))))],
    deriv  = b -> Any[:(($(u(b, :q)) - $(y(b, :loss))) / $(p(b, :C)))],
    meters = b -> [Meter("heating", :input, u(b, :q)), Meter("heat loss", :loss, y(b, :loss))],
    stores = b -> Pair{String,Any}["thermal" => :($(p(b, :C)) * $(x(b)))],
    equations = b -> ["C·dT/dt = q − UA·(T − T_outside)"]))
```

| Accessor | Stands for |
|---|---|
| `u(b, :port, i)` | input `i` of a port |
| `y(b, :port, i)` | this block's own output |
| `x(b, i)` | continuous state |
| `OpenDynamics.d(b, i)` | discrete state |
| `p(b, :name, i)` | parameter; stays editable without recompiling |
| `b.prm[:name]` | parameter value at build time; mark the parameter `structural=true` if you use it to choose equations |

| Field | Use it for |
|---|---|
| `clock`, `nd`, `d0`, `update` | sampled blocks: `clock = prm -> (period, offset)`; `out` is computed first, then `update` |
| `guards` | zero crossings to locate exactly, such as a limit being reached |
| `validate` | messages for values that make no sense together |
| `meters`, `stores` | the energy balance; roles are `:input :served :export :loss`, and `:unserved :curtailed :info` outside it |

## Rules that keep models correct

- Call only `+ - * / ^ < <= > >= == ifelse min max abs` by name inside an expression. Insert any other function by value: `:($(sin)($(u(b, :a))))`.
- Whether an output depends directly on an input is read from the expression. There is nothing to declare, and algebraic loops through your block are found.
- `out` and `deriv` may be called many times per step, in any order. Keep them free of side effects. Memory belongs in states.
- Port names must be unique within a block, and type names need your own prefix. Built-in blocks cannot be replaced.

## Test it

`examples/plugins/ThermalBlocks/test/runtests.jl` compares the room with its exact solution:

```powershell
julia --project=. examples/plugins/ThermalBlocks/test/runtests.jl
```
