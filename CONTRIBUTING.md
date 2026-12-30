# Contributing

Bug reports, questions and ideas are welcome as [issues](https://github.com/CesarPerdomoDiaz/OpenDynamics/issues). For a wrong result, attach the model file (`.od.json`) and say what you expected and why.

**New blocks** do not need a change here: write them as your own Julia package, as described in [Adding blocks](docs/EXTENDING.md). [ThermalBlocks](examples/plugins/ThermalBlocks) is a complete example.

**Where the project is going:** the [roadmap](docs/ROADMAP.md) lists every block of the planned electrical library and the stage it belongs to. Stages 2 and 6 can be worked on at any time. Say in an issue which blocks you take.

**Changes to the program:** please open an issue first if the change is large. [Design decisions](docs/DECISIONS.md) explains why things are as they are, and [STATUS.md](STATUS.md) lists the commands that run the tests.

- A new block or solver feature needs a test against a result obtained another way: an exact solution, a textbook formula or a separately written model.
- `main` always works. Work in a branch and open a pull request; it is merged after a review and when all tests pass on Windows, Linux and macOS.
- Take equations from textbooks, standards and papers, and name the source in the help of the block. Do not copy code, texts, symbols or default values from proprietary software, and do not use such software to develop or check a block.
- After finishing a block of the roadmap, update its line in `docs/electrical-coverage.csv` and run `python packaging/coverage.py`.
- Never loosen a limit to make a test pass. If the limit is wrong, say why.
- The editor is in `studio/`. Its built version in `studio/dist` is part of the repository, so run `npm run build` there after a change.
- Code written with an AI assistant is welcome. Check it as you would your own, and name the assistant as co-author of the commit.
