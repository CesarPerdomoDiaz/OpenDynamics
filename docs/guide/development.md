# Development

For people who want to change the program itself. Blocks of your own do not need this: see [New blocks](newBlocks.md).

## Folders

| Folder | Contents |
|---|---|
| `src/` | The engine in Julia. `src/blocks/` has the block library, `src/interface.jl` what a block is made of |
| `editor/` | The editor in TypeScript. `editor/dist` is its built version, `editor/server` the small Julia server behind it, `editor/test` the browser tests |
| `lib/` | Packages of their own. The electrical library is `lib/ElectricalBlocks`; other simulators can use it |
| `ext/` | Parts that load only when their packages are present: the implicit solver, optimal dispatch, linear control design |
| `test/` | Tests, with reference recordings in `test/fixtures`, other simulators in `test/reference` and speed measurements in `test/benchmarks` |
| `examples/` | Models, labs and an example package with blocks |
| `docs/` | This guide, the [block reference](../blocks.md), [design notes](../design/001-decisions.md), [studies](../studies/README.md) and [test results](../validation.md) |
| `bin/` | Start scripts, the command line, and `bin/package`, which builds the download |

The design notes explain why things are as they are, and the [roadmap](../design/002-roadmap.md) where the project is going.

## Set up

Install [Julia 1.13](https://julialang.org/downloads/). The first start of `bin/opendynamics` installs the Julia packages. For changes to the editor, also install [Node.js 24](https://nodejs.org/) and run `npm ci` in `editor`.

## Tests

The engine. The groups can run side by side when you name them, for example `test/runtests.jl control document`:

```powershell
julia --project=. test/runtests.jl
```

```powershell
julia --project=editor/server test/runtests.jl predictive stiff
```

```powershell
julia --project=. test/runtests.jl extended
```

The electrical package, and its comparison with ngspice. After a change to its blocks, `julia --project=lib/ElectricalBlocks docs/make_library.jl` writes their [list](../../lib/ElectricalBlocks/BLOCKS.md) again. Set `JULIA_NUM_THREADS` to run its random circuits side by side, and `EVIDENCE` to the folder `build/evidence` for the [test results](../validation.md):

```powershell
julia --project=lib/ElectricalBlocks -e "using Pkg; Pkg.test()"
```

```powershell
julia --project=test/reference/ngspice test/reference/ngspice/runtests.jl
```

The editor, in the folder `editor`:

```powershell
npx tsc --noEmit; npx vitest run; node test/all.mjs; node test/mcp.mjs
```

The download, which the last command tests with an empty user folder, no Julia on the path and no network:

```powershell
julia bin/package/build.jl
```

```powershell
cd editor; node test/package.mjs ../build/package/OpenDynamicsStudio-0.2.0-windows-x86_64
```

GitHub runs all of this for every change: the engine on Windows, Linux and macOS, the editor on Linux, the download on Windows and Linux.

The download contains software under other licences; its `THIRD-PARTY.md` lists all of it. One small Julia package, PureKLU, is under the LGPL, and its source is included.

## After a change

| You changed | Run |
|---|---|
| a block or its help, also one of the electrical library, or `src/guide.jl` | `julia --project=. docs/make_blocks.jl`, then `npm run build` in `editor` |
| the editor | `npm run build` in `editor` |
| a kind of check | `julia --project=. docs/make_schema.jl` |
| a block of the [roadmap](../design/002-roadmap.md) | its line in `docs/design/coverage.csv`, then `python docs/make_coverage.py` |
| `src/` or `src/blocks/`, before running tests side by side | `julia --project=. -e "using Pkg; Pkg.precompile()"`, and the same with `--project=editor/server` |

## Conventions

- `main` always works. Work in a branch and open a pull request. It is merged after a review and when all tests pass.
- A new block or solver feature needs a test against a result obtained another way: an exact solution, a textbook formula, an open simulator or a separately written model.
- Never loosen a limit to make a test pass. If the limit is wrong, say why.
- Take equations from textbooks, standards and papers, and name the source in the help of the block. Do not copy code, texts, symbols or default values from proprietary software, and do not use such software to develop or check a block.
- Julia code is formatted with JuliaFormatter: `using JuliaFormatter; format(".")`. The editor's code is formatted with `npm run format`.
- Files hold one subject each and carry a comment at the top that says which. Block types are written `group.name` in lower case, such as `machine.pmsm`.
