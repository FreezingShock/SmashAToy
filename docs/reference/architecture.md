# Architecture

What each file does is in the **Files** table of its area card (`docs/areas/`), one owner per file. This page is how they fit together.

## Where code runs

`default.project.json` maps the folders:

| Folder | In Roblox | Holds |
|---|---|---|
| `src/shared/` | ReplicatedStorage.Shared | Numbers, data and pure rules both sides use |
| `src/server/` | ServerScriptService.Game | Every decision: wins, cash, breaks, purchases, saves |
| `src/client/` | StarterPlayerScripts.Client | Drawing, input, camera, sound |
| `assets/models/` | ReplicatedStorage.Assets | Studio-built models swapped in by id |

## How a request travels

1. The client sends a request on the `ToServer` remote and may act at once on screen.
2. `src/server/init.server.luau` passes it to the handler of that name in `src/server/Features/`, which checks type, range, distance and cooldown, then changes the player's session (`src/server/Sessions.luau`). A new message is a new handler there; a new file in that folder is picked up by itself.
3. It answers on `ToClient`, and the function of that name in `src/client/Messages/` hands it to the screen that draws it. A new file in that folder is picked up by itself.

The client only draws. Never send a workspace model in a remote: rooms stream in late and it arrives as nil. Send the room's name and look it up with `src/client/Machine.luau`.

## The pattern to copy

Most features have the same three pieces. Build new ones this way, because the middle one can be tested and filmed without Studio.

| Piece | Example |
|---|---|
| Data: one line or one file per thing | `src/shared/Tools.luau`, `src/shared/Dialogue.luau`, `src/shared/Notices.luau` |
| Pure rules or math, no services or Instances | `src/shared/Drift.luau`, `src/shared/CoinFlight.luau`, `src/shared/Warp.luau` |
| A thin module that plays it | `src/client/Drift.luau`, `src/client/CoinFly.luau`, `src/client/Teleport.luau` |

## One place for each thing

| Need | Use |
|---|---|
| A price, value or chance | `src/shared/Economy.luau` |
| A size, cap or duration | `src/shared/Config.luau` |
| How tough a toy is | `Breaking.power` |
| A color, font or text effect | `src/client/Theme.luau` |
| A button, window or bar | `src/client/Ui.luau`, `src/client/Panels.luau` |
| UI motion | `src/client/Anim.luau` |
| A position on the play screen | `src/shared/HudLayout.luau` |
| A position on the map | `src/shared/MapLayout.json` |
| A sound, a particle | `Fx.play`, `Particles.play` |
| A pop-up | `Hud.toast`, `Hud.banner`, kinds in `src/shared/Notices.luau` |
| A proximity prompt | `Build.prompt` |
| A character | `src/shared/Cast.luau` |
| Moving a player | `Teleport.go` |

## Testing

Every `tests/*.luau` is a suite. `tests/arcade.luau` boots the real server and client on `tests/mock.luau` with one player, and hands a suite what it needs to walk, click, play and rejoin; `tests/run.luau` plays the full loop with it; every tool is in `tests/arsenal_*.luau` and save trouble in `tests/outages.luau`, so that each stays short. None can simulate physics, rendering or real input: [previews](../guides/previews.md) show the look, and only [Studio](../studio-status.md) proves it. During a playtest, `src/shared/StudioCheck.luau` runs the checks in `src/shared/StudioChecks/`.
