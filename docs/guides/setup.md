# Roblox workflow: VS Code, Rojo, Studio MCP, Blender

For setting up a new computer. Checked against online sources on December 21, 2026. The Windows desktop is already set up (Rokit, Rojo, Studio MCP; seen working 2026-12-22). The Mac and Blender steps have not been run. Day to day, use [studio](studio.md) instead.

## The setup to use

| Job | Tool | Where the truth lives |
|---|---|---|
| Write code | VS Code + Claude Code | `.luau` files in Git |
| Put code into Studio | Rojo | files |
| Let Claude see and test the game | Studio's built-in MCP server | nothing is stored here |
| Breakable toys | Luau data that builds Parts | files |
| Machines and props | Luau part specs ([models](../reference/models.md)); Blender only for a mesh | files |
| Map and screens | Code: `src/shared/MapLayout.json`, `src/client/` | files |

```
VS Code + Claude Code --edits--> src/*.luau --Rojo--> Studio (dev place) --playtest
                 \---- Studio MCP: inspect, playtest, read console ----/
Blender --FBX--> Studio File > Import --> asset ID used by the code
```

The one rule that prevents lost work: **code changes go through files.** If Claude edits a Rojo-synced script inside Studio, the next sync overwrites it. The starter settings block the MCP script editor (`multi_edit`) for this reason.

## What each tool can and can't do

**[Rojo](https://create.roblox.com/docs/projects/rojo)** syncs files into Studio and builds place files. It is a community tool that Roblox does not maintain. It can't import FBX files. [`rojo syncback`](https://create.roblox.com/docs/projects/rojo/syncback) (7.7+) pulls Studio content back to files, but most non-script objects come back as binary `.rbxm` files that Git can't compare.

**[Script Sync](https://devforum.roblox.com/t/full-release-studio-script-sync/4688454)** is Roblox's own file sync (full release June 2026). It is simpler and syncs only scripts and folders. Skip it here: Rojo gives you one project file that rebuilds the game's code the same way on both computers. Don't use both on the same folders.

**[Studio MCP server](https://create.roblox.com/docs/studio/mcp)** is built into Studio. It can read and edit scripts, inspect the game tree, run Luau, start playtests, read the console, take screenshots, send keyboard and mouse input, insert and generate assets, and save places. It can't publish with `save_place`. One [unanswered bug report from July](https://devforum.roblox.com/t/scriptgrep-scriptread-serve-stale-script-source-line-numbers-and-content-lag-the-live-editor-document/4739952) says its script reading tools can return old code, which is another reason to trust the files.

**[Blender Lab MCP](https://claude.com/connectors/blender)** is Blender's official server. It drives Blender through Python: inspect a scene, rename, check polygon counts, write and run modelling scripts. It needs Blender 5.1 or newer ([setup walkthrough](https://dev.classmethod.jp/en/articles/claude-blender-connector-desktop-and-code/)). It does not generate 3D models by itself.

**The other Blender server**, [MCP for Blender](https://github.com/ahujasid/mcp-for-blender) (community, formerly `blender-mcp`), works on Blender 3.0+ and adds asset downloads and AI model generation. I don't recommend it as the default: it has [several reported vulnerabilities](https://www.strayspark.studio/blog/is-blender-mcp-safe-security-guide-2026) (a vendor's write-up; I did not check each CVE record), and it [collects anonymous usage data by default](https://github.com/ahujasid/mcp-for-blender#readme).

## Security risks

**Studio MCP.** Roblox warns that a connected client can [read and modify any place you can open in Studio](https://create.roblox.com/docs/studio/mcp), not only the open one. It can also run code and upload images to your account. A free Toolbox model or web page could contain text that tries to steer the AI, or a hidden malicious script.
- Connect only clients you trust, and turn the server off when you're not using it.
- Work in a separate dev place, never the published game.
- Keep approval prompts on. The starter settings ask before running code, inserting or uploading assets, and opening places.
- Commit to Git before a long AI session.

**Blender MCP.** Blender's own docs say it runs AI-written Python [with no guard against deleting or sending out your data](https://dev.classmethod.jp/en/articles/claude-blender-connector-desktop-and-code/). That means anything your user account can touch.
- Save a copy of the `.blend` first, and close the add-on's server when done.
- Keep it on `localhost`.
- Safer alternative: have Claude write a Blender Python script into the project, read it, then run it yourself from Blender's Scripting tab.

**Rojo.** Keep `rojo serve` on its default local address. [Version 7.7.0 added protection](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.0) against websites reaching the server, so don't use older versions.

## Setup: do this on each computer

Do steps 1 to 6 on the Windows desktop first. Repeat on the MacBook when you need it.

**1. Install the apps.** [Roblox Studio](https://create.roblox.com/docs/studio/setup), [VS Code](https://code.visualstudio.com/), [Git](https://git-scm.com/downloads), and [Claude Code](https://code.claude.com/docs/en/setup) (needs a paid Claude plan):

| Windows (PowerShell) | Mac (Terminal) |
|---|---|
| `irm https://claude.ai/install.ps1 \| iex` | `curl -fsSL https://claude.ai/install.sh \| bash` |

**2. Install [Rokit](https://github.com/rojo-rbx/rokit)**, which installs the pinned tool versions. These commands run a script from the internet, so only use the ones on the official page.

Windows:
```powershell
Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression
```
Mac:
```bash
curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash
```

Close and reopen the terminal.

**3. Get the project.** Clone the repository to `C:\dev\SmashAToy` on Windows or `~/dev/SmashAToy` on Mac. Don't put it in OneDrive or iCloud.

```
git clone https://github.com/FreezingShock/SmashAToy.git
cd SmashAToy
rokit install
rojo plugin install
```

`rokit install` reads `rokit.toml`. Say yes if Rokit asks you to trust a tool. `rojo plugin install` puts the matching plugin into Studio, so don't also install the Creator Store copy. (The Windows desktop already has the Creator Store one, and it works: leave it.)

**4. Open VS Code** with `code .` (or File > Open Folder) and accept the recommended extensions. [Luau LSP](https://github.com/JohnnyMorganz/luau-lsp) gives autocomplete, StyLua formats, selene catches mistakes.

**5. Connect Rojo.** Run `rojo serve`. In Studio, open the dev place, open the Rojo plugin, set its port to 34990 and click Connect. Change a line in a file and check that it changes in Studio. The project syncs only into the place in `servePlaceIds`, so a new Baseplate is refused.

**6. Connect Studio MCP.** In Studio open Assistant, click ⋯ > Manage MCP Servers, and turn on **Enable Studio as MCP server**. Then run one command:

Windows (Command Prompt, not PowerShell, so `%LOCALAPPDATA%` expands):
```
claude mcp add --transport stdio --scope user Roblox_Studio -- cmd.exe /c %LOCALAPPDATA%\Roblox\mcp.bat
```
Mac:
```bash
claude mcp add --transport stdio --scope user Roblox_Studio -- /Applications/RobloxStudio.app/Contents/MacOS/StudioMCP
```

Keep the name `Roblox_Studio`, because the permission rules use it. Check with `claude mcp list`. If it fails, restart Studio, then Claude Code. Test it by asking: "List the open Studio instances, start a playtest, and show me the console output."

**7. Blender (later, only when you start modelling).**
1. Install Blender 5.1 or newer.
2. Install the add-on from [Blender Lab's MCP page](https://www.blender.org/lab/mcp-server/) (drag its link into Blender twice: once to add the repository, once to install).
3. Check Edit > Preferences > Add-ons > MCP shows `localhost`, port `9876`, "Server is running".
4. In Claude Desktop, go to Settings > Connectors, search "Blender", and install it.
5. For Claude Code, register the program Claude Desktop installed, using the name `blender`. On Mac:
```bash
claude mcp add --scope user blender -- "$HOME/Library/Application Support/Claude/Claude Extensions/ant.dir.gh.blender.blender-mcp/.venv/bin/blender-mcp"
```
The Windows path is not documented in anything I could read. To find it, run this in PowerShell and use the result in the same command:
```powershell
Get-ChildItem $env:APPDATA, $env:LOCALAPPDATA -Recurse -Filter blender-mcp.exe -ErrorAction SilentlyContinue | Select-Object FullName
```

## Blender to Roblox

1. In Blender, Scene tab > Units > Unit System **None**, so 1 unit = 1 stud ([Roblox's Blender page](https://create.roblox.com/docs/art/blender)). A stud is [0.28 m](https://create.roblox.com/docs/physics/units).
2. Keep each mesh [under 20,000 triangles, watertight, with no N-gons or zero thickness](https://create.roblox.com/docs/en-us/art/modeling/specifications.md).
3. Export FBX: [Apply Scalings = FBX Unit Scale, Path Mode = Copy with Embed Textures, Bake Animation off](https://create.roblox.com/docs/art/modeling/export-requirements). Roblox says Forward = Z Forward, Up = Y Up.
4. In Studio, File > Import. Keep [Scale Unit = Studs and turn **Anchored** on](https://create.roblox.com/docs/studio/importer) (it is off by default).
5. Test one lopsided model first to confirm size and facing before exporting a batch.
6. Upload each mesh once and duplicate it in Studio, so Roblox can [draw the copies together](https://create.roblox.com/docs/performance-optimization/improve).

**Breakable toys shouldn't be meshes.** Your destruction system breaks Parts apart. A toy stored as a Luau table of blocks needs no upload, lives in Git, and Claude can write and edit it directly. Use Blender for things that never break.

## Two computers

Use the GitHub repository: commit and push before you leave a computer, pull when you sit down at the other. Rokit keeps tool versions identical. Run the `claude mcp add` commands once per computer, because the paths differ.
