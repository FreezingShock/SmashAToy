# Working in Studio

Setup is in [setup](setup.md). This is the loop once a computer is ready.

## A test pass

Follow `.claude/skills/studio-check/SKILL.md`: `bash tools/studio/sync.sh <branch>`, press Play, run `src/shared/StudioCheck.luau` on the server and the client, walk what `python3 tools/studio/queue.py` lists, report.

Edit files only: Rojo overwrites script edits made in Studio.

## Rojo can sync into the wrong game

On December 27, 2026 a `rojo serve` for this repo, left running all day on Rojo's default port, was joined by the plugin in another game's window. It put this game's code and settings into that place and renamed it. So:

- `default.project.json` lists the one place it may sync to (`servePlaceIds`). The plugin refuses any other, an unsaved `.rbxlx` included.
- It serves on port 34990, not the default 34872. Set the plugin's port to 34990 the first time you connect.
- Stop `rojo serve` when the test is over.
- A branch made before these settings has neither. Merge `integration` into it before serving from it.

If it happens: close that window without saving. If it already saved to the cloud, restore an earlier version from the version history.

## Studio has its own save

A Play in Studio never reads or writes a live save: it uses the store `SmashAToy_Studio`, which is kept from one Play to the next. What you earn there does not show in the published game, and the other way round.

A check that buys, resets or needs a known state uses a throwaway save, so Nate's Studio progress is left as it was. Before Play, run this in the edit datamodel:

```
game:GetService("ServerStorage"):SetAttribute("TestSave", "check1")
```

Output says `[Save] using the throwaway test save`, the game shows a notice, and a TEST SAVE label sits under the menu buttons (Studio only). Each name is its own save: keep a name to test rejoining, use a new one to start as a new player. Once the test session is running, set the attribute to `nil`: that session keeps the test save, and the next Play gets Nate's Studio save. Only Studio reads it, so a live server cannot be switched.

A new feature that can be checked by code adds a file to `src/shared/StudioChecks/`.

## The test kit

`StudioKit` sets up, drives and measures a playtest from Studio's Luau, so a check takes a few `execute_luau` calls instead of a walk. Each call asks permission, so put every step in one.

Before Play, in Edit: `TestSave`, the title screen and cutscenes skipped, and ready-made progress (`fresh`, `early`, `mid`, `late`, `max`, `tier1` to `tier7`):

```lua
local Kit = require(game.ReplicatedStorage.Shared.StudioKit)
return Kit.arm({ save = "kit1", skip = "menu cutscenes", preset = "mid" })
```

Press Play, then call `Kit.disarm()` in Edit. The running session keeps both. `cutscenes` covers the claw reveal, the claw upgrade animation and the teleport cover; leave it out when one of those is what you are testing.

In Play, `Kit.run` takes a list of `{ command, argument }`, plus `{ "wait", seconds }`. `{ "help" }` lists each side's commands.

```lua
-- Server: a state, then look at it
return Kit.run({ { "preset", "late" }, { "toy", { trait = "galaxy", size = "colossal" } }, { "pad" }, { "goto", "pad" }, { "state" } })
-- Server: a weapon for real, timed. Then, in a Client call while it runs: Kit.run({ { "perf", { seconds = 10 } } })
return Kit.run({ { "autosmash", { tool = "nuke", seconds = 20 } }, { "wait", 20 }, { "report" } })
-- Server: the money loop, played through
return Kit.run({ { "preset", "fresh" }, { "advance", { toys = 20 } } })
-- Client (the server has no "windows"): every window timed; or hold a camera, hide the HUD, then screen_capture
return Kit.run({ { "windows" } })
return Kit.run({ { "hud", false }, { "shot", { view = "claw", cut = 20 } } })
return Kit.run({ { "open", { name = "upgrades", tab = "weapons" } }, { "where", "upgrade" } })
-- Client: phone size, check the windows, back to the desktop. Kit.run makes the switch itself,
-- because the game's scripts cannot reach Studio's device simulator
return Kit.run({ { "phone" }, { "windows" }, { "phone", false } })
```

When the fight camera shows the wrong thing, record it (`client/CamTrace`), always on the client: start, hold left click for 10 seconds, stop, then read the lines in pages into a file. `stop` also counts where the player's body was on screen and who moved the camera last; the lines say why it reset or jumped.

```lua
return Kit.run({ { "camtrace", "start" } })
return Kit.run({ { "camtrace", "stop" } })
return Kit.run({ { "camtrace", { from = 1, count = 200 } } })
```

Camera arguments on `screen_capture` move the camera in the very moment of the picture, so outlines, which are worked out for where the camera is, show lines for the old place. Put the camera there first (`Dev shot`), wait a second, then capture without arguments. The tool can also leave the camera on `Scriptable`, which looks like a frozen camera in the game. After a capture in Play, run `workspace.CurrentCamera.CameraType = Enum.CameraType.Custom` on the client, and do not report a frozen camera until it happens without a capture before it.

Performance runs need weak weapons, or the toy is gone before there is anything to measure (a top rocket ends a Colossal Divine toy in under a second). After a preset, lower the weapon first: `{ "set", { tools = { rocket = 1 } } }`, then `autosmash`.

To see what each kind of thing in the world costs to draw, stand still and call the client with `Kit.run({ { "ablate" } })`. It switches one kind off at a time on this screen, twice over, in about two minutes (`client/Ablate`).

In Edit, `Kit.render({ kind = "toy", id = "...", trait = "golden", turn = 30 })` stands one toy, tool or model on its own and frames it; `Kit.render()` removes it.

It is all dead outside Studio, and without a test save only looking works. Each line is printed as it runs, so a script cut off by Stop still left its results in Output. New command: a function in `commands` in `src/server/Dev.luau` or `src/client/DevClient.luau`.

## Play without passes

Whoever made the passes owns them all, so their Play runs with every perk on, and Roblox won't sell them one. Before Play, in Edit: `Kit.arm({ save = "kit1", preset = "fresh", passes = false })`, or on the normal Studio save only:

```lua
game:GetService("ServerStorage"):SetAttribute("NoPasses", true) -- nil turns it off again
```

Every pass then counts as not owned until it is bought in that visit. Buying one skips Roblox's window and runs everything after it: reveal, perk, YOURS. Nothing of it is saved, and a live server ignores the setting. Use it whenever you judge how fast a new player gets on.

## See Roblox Plus prices

`Kit.arm({ plus = true })`, or in Edit `game.ReplicatedStorage:SetAttribute("PlusTest", true)` (nil turns it off). In that Play you count as a Roblox Plus member and every price is a made-up 10% lower, with the normal one crossed out. Studio only; the real numbers always come from Roblox.

## See the shop as a live player

A Studio Play can "buy" finished items that have no id yet, and shows passes that are off sale. `Kit.arm({ passes = false, live = true })` leaves both out, as the live game does.

## Map preview

The map is built by code, so the edit view is empty without the preview plugin. Install it once: copy `tools/studio-preview/MapPreview.lua` into `%LOCALAPPDATA%\Roblox\Plugins` and restart Studio. Copy it again when it changes. It rebuilds two seconds after a synced change, is never saved or copied into Play, and the "Map preview" toolbar button hides it.

The day and night sky in the edit view is a second plugin: `rojo build tools/studio-preview/sky.project.json --plugin SkyPreview.rbxm`, then Plugins > Day sky. Pick a time, drag the slider or run the whole day; closing the window takes it away. It leaves Lighting alone, so walls keep the edit view's light. A place without the sky's code uses the copies in the plugin, but its glass roof still hides the sky from inside.

## See every model

With Play stopped, run in the command bar:

```
require(game.ServerScriptService.Game.Lineup).build()
```

About 14,000 parts appear under `Workspace.LineUp`. `.clear()` removes them.

## More than one Studio

What needs Studio is smaller than it looks. Without it: the suites, pictures and film ([previews](previews.md)), `rojo build`. Only Studio shows light and glow, physics, real input, frame rate and Roblox's own windows.

Two threads can use Studio at once, on paper. Roblox: one client can connect to "multiple running instances of Studio at the same time", and [every call names its window by `studio_id`](https://create.roblox.com/docs/studio/mcp). Rojo takes another port with `rojo serve --port`. The two lanes:

| Lane | Place | Code gets in by | For |
|---|---|---|---|
| Release | The dev place | `sync.sh integration`, Rojo on the project's port | The pass a build needs before publishing, saves, frame rate |
| Look | `rojo build -o build/look.rbxlx` in a second git worktree, opened with `open_place` | The file itself, no Rojo | One branch's looks and windows. It has no place id, so progress resets on every Play |

**Not tried yet**, so the rule is still one Studio thread:

1. Two Plays running at once on Nate's PC, and the memory left.
2. Mouse, keys and `screen_capture` in the window that is not in front. A minimized window captures black.
3. Whether Rojo's plugin stays with its own window.

Even if all three work: one lane at a time measures frame rate, and no Blender render beside it, which halves Studio's. Call `list_roblox_studios` before each batch, because ids change when a place closes. Both lanes stop while Nate uses the PC, and that is the longer wait today.

## Permission prompts

`.claude/settings.json` asks before `execute_luau`, `insert_asset`, `upload_image`, `open_place`, `http_get` and `subagent`. An ask rule wins over an allow rule, so "don't ask again" [does not silence these](https://code.claude.com/docs/en/permissions). Only a change Nate approves to that file does. Other Studio tools (play, screenshot, input) can be allowed from their prompt.

So spend as few calls as possible: one `execute_luau` per datamodel, not one per question.

## Report

Say what you saw work, what failed (exact error text) and what you could not check. Record anything Studio did differently from the mock tests in `docs/areas/studio.md`, and add a check or a mock stand-in if a test could have caught it.
