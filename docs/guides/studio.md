# Working in Studio

Setup is in [setup](setup.md). This is the loop once a computer is ready.

## A test pass

Follow `.claude/skills/studio-check/SKILL.md`: `bash tools/studio/sync.sh <branch>`, press Play, run `src/shared/StudioCheck.luau` on the server and the client, walk the "Studio checks" from the merged pull requests, report.

Edit files only: Rojo overwrites script edits made in Studio.

## Test on a throwaway save

A Studio play test loads Nate's real save, so buying things spends their coins. Before Play, run this in the edit datamodel:

```
game:GetService("ServerStorage"):SetAttribute("TestSave", "check1")
```

Output says `[Save] using the throwaway test save` the game shows a notice, and a TEST SAVE label sits under the menu buttons (Studio only). Each name is its own save: keep a name to test rejoining, use a new one to start as a new player. Once the test session is running, set the attribute to `nil`: that session keeps the test save, and the next Play gets Nate's own, which is what the label tells them. Only Studio reads it, so a live server cannot be switched.

A new feature that can be checked by code adds a file to `src/shared/StudioChecks/`.

## Map preview

The map is built by code, so the edit view is empty without the preview plugin. Install it once: copy `tools/studio-preview/MapPreview.lua` into `%LOCALAPPDATA%\Roblox\Plugins` and restart Studio. Copy it again when it changes. It rebuilds two seconds after a synced change, is never saved or copied into Play, and the "Map preview" toolbar button hides it.

## See every model

With Play stopped, run in the command bar:

```
require(game.ServerScriptService.Game.Lineup).build()
```

About 14,000 parts appear under `Workspace.LineUp`. `.clear()` removes them.

## Permission prompts

`.claude/settings.json` asks before `execute_luau`, `insert_asset`, `upload_image`, `open_place`, `http_get` and `subagent`. An ask rule wins over an allow rule, so "don't ask again" [does not silence these](https://code.claude.com/docs/en/permissions). Only a change Nate approves to that file does. Other Studio tools (play, screenshot, input) can be allowed from their prompt.

So spend as few calls as possible: one `execute_luau` per datamodel, not one per question.

## Report

Say what you saw work, what failed (exact error text) and what you could not check. Record anything Studio did differently from the mock tests in `docs/areas/studio.md`, and add a check or a mock stand-in if a test could have caught it.
