# Working in Studio

Setup is in [setup](setup.md). This is the loop once a computer is ready.

## Sync

1. In the repo folder: pull the base branch, `rokit install`, `rojo serve`.
2. Call `list_roblox_studios` and confirm the open place is the dev place.
3. Connect the Rojo plugin. Edit files only: Rojo overwrites script edits made in Studio.

## Playtest

1. Press Play.
2. Read the Output window. Fix errors in files, let Rojo sync, play again.
3. Screenshot what changed. Check the phone layout with Studio's device emulator.
4. Press Stop.

## Map preview

The map is built by code, so the edit view is empty without the preview plugin. Install it once: copy `tools/studio-preview/MapPreview.lua` into `%LOCALAPPDATA%\Roblox\Plugins` and restart Studio. Copy it again when it changes. It rebuilds two seconds after a synced change, is never saved or copied into Play, and the "Map preview" toolbar button hides it.

## See every model

With Play stopped, run in the command bar:

```
require(game.ServerScriptService.Game.Lineup).build()
```

About 14,000 parts appear under `Workspace.LineUp`. `.clear()` removes them.

## Keep Nate's prompts down

Plan the commands first and group them. Read with the Studio MCP's read tools before using `execute_luau`.

## Report

Say what you saw work, what failed (exact error text) and what you could not check. Record anything Studio did differently from the mock tests in `docs/areas/studio.md`, and add a check or a mock stand-in if a test could have caught it.
