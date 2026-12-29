# Contributing

Bug reports, questions and ideas are welcome as [issues](https://github.com/CesarPerdomoDiaz/OpenDynamics/issues). For a wrong result, attach the model file (`.od.json`) and say what you expected and why.

**New blocks** do not need a change here: write them as your own Julia package, as described in [Adding blocks](docs/EXTENDING.md). [ThermalBlocks](examples/plugins/ThermalBlocks) is a complete example.

**Changes to the program:** please open an issue first if the change is large. [Design decisions](docs/DECISIONS.md) explains why things are as they are, and [STATUS.md](STATUS.md) lists the commands that run the tests.

- A new block or solver feature needs a test against a result obtained another way: an exact solution, a textbook formula or a separately written model.
- Never loosen a limit to make a test pass. If the limit is wrong, say why.
- The editor is in `studio/`. Its built version in `studio/dist` is part of the repository, so run `npm run build` there after a change.
- Code written with an AI assistant is welcome. Check it as you would your own, and name the assistant as co-author of the commit.
