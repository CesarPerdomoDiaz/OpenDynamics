**An early test version.** Expect rough edges, and check results before you rely on them. [What works and what does not](https://github.com/CesarPerdomoDiaz/OpenDynamics/blob/main/STATUS.md)

Draw machines, drives, electric vehicles, microgrids and control systems as block diagrams, run them, and have them checked. These packages contain everything: no installation, no Julia and no network needed.

| Your computer | Download | Start |
|---|---|---|
| Windows 10 or 11 | `OpenDynamicsStudio-0.2.0-windows-x86_64.zip` | Unpack it, then double-click `opendynamics.cmd` |
| Linux, 64-bit Intel or AMD | `OpenDynamicsStudio-0.2.0-linux-x86_64.tar.gz` | `tar -xf` the file, then run `./opendynamics` in the folder |
| macOS | no package yet | [Start from the code](https://github.com/CesarPerdomoDiaz/OpenDynamics#start) |

The editor opens in your web browser. Choose **File › Examples…** to begin. To finish, close the tab.

- **Unpack first:** do not start it from inside the zip file. It needs about 2 GB of space.
- **Windows may warn** that the publisher is unknown, because the program is not signed. The `.sha256` files let you check that your download is complete and unchanged.
- **Tested:** each package passed 20 checks on a clean system without Julia or a network. The editor has been tested in Chrome only.
- **Problems or ideas?** Please open an [issue](https://github.com/CesarPerdomoDiaz/OpenDynamics/issues).

`julia-…-full.tar.gz` is not needed to use the program. It is the source code of Julia and its libraries, offered because some of them are under the GPL or LGPL. All licences are listed in `THIRD-PARTY.md` inside the packages.

Made by CesarPerdomoDiaz with Claude, Anthropic's AI assistant, as co-author. MIT licence.
