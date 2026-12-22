# Architecture

`default.project.json` maps `src/shared` to ReplicatedStorage, `src/server` to ServerScriptService `src/client` to StarterPlayerScripts, and `assets/models` to ReplicatedStorage.Assets.

| Module | Job |
|---|---|
| `src/shared/Economy.luau` | Money, health, timing numbers |
| `src/shared/Config.luau` | Sizes, debris caps, QTE feel |
| `src/shared/Rules.luau` | Pure rules: saved data, buying, selling, grading |
| `src/shared/VoxelGrid.luau` | Pure voxel carving, merging, falling parts |
| `src/shared/Cuts.luau` | Pure: which voxels each tool takes (ball, tunnel, slice, scatter and so on) |
| `src/server/init.server.luau` | Sessions, claw machine, smashing, remote handlers |
| `src/server/World.luau` | Builds the hall (spawn, belts, shops) and the six rooms from `MapLayout.json` |
| `src/server/ToyView.luau` | Turns a voxel grid into parts and updates it |
| `src/shared/Traits.luau` | Pure: random toy traits and sizes, see `docs/reference/traits.md` |
| `src/server/Aura.luau`, `src/client/Auras.luau` | Glow, particles and shelf label of a trait; its animation |
| `src/client/TraitOdds.luau` | Odds table in the prize window |
| `src/server/Loose.luau` | Loose pieces, per-player cap, pickup |
| `src/server/Save.luau` | DataStore load and save |
| `src/server/Build.luau` | Part helper |
| `src/client/Map.luau` | Moving arrows on the hall belts |
| `src/server/Npcs.luau` | Places the characters, runs conversations and the hall parts cart |
| `src/shared/Cast.luau` | Every character and the avatar builder, workers included |
| `src/shared/Dialogue.luau` | Every conversation as data |
| `src/client/Talk.luau` | Dialogue box, 1/2/3 keys, camera |
| `src/client/Actors.luau` | Character animation from the `CastAct` attribute |
| `src/shared/MapLayout.json` | Every position and size on the arcade map |
| `src/server/ModelLoader.luau` | Spawns a catalogued model, or the asset swapped in for it |
| `src/shared/Models/Catalog.luau` | Every non-toy model, see `docs/reference/models.md` |
| `src/shared/Codex.luau` | Collection book: sets, set rewards, what to aim for next |
| `src/client/Book.luau` | The book screen (toys, tools, machines) |
| `src/shared/Rarity.luau` | The seven rarities and their colours |
| `src/client/init.client.luau` | Input, camera, claw animation |
| `src/client/Hud.luau` | HUD, tool slots, claw bar, pop-ups, which window is open |
| `src/client/Menu.luau`, `src/client/Panels.luau` | Title screen; shop and prize shelf windows |
| `src/client/Prompts.luau`, `src/client/PromptAnim.luau`, `src/shared/PromptStyles.luau` | Custom proximity prompts, their motion and per-object styles |
| `src/client/Theme.luau`, `Ui.luau`, `Icons.luau` | UI design system: colors, fonts and text effects; buttons and cards; voxel icons |
| `src/client/Fx.luau` | Effects |
| `src/shared/Workers.luau` | Hired workers: levels, prices and hiring rules |
| `src/server/Crew.luau` | What each worker does; publishes walk legs and actions |
| `src/client/WorkerView.luau` | Builds and animates the worker bots from those |
| `src/shared/Settings.luau`, `src/client/Settings.luau` | What the settings menu offers; the player's choices, saved as `data.settings` |

Flow: the client sends requests on the `ToServer` remote, the server checks them and changes state, and replies on `ToClient`. The client only draws.

Past the per-player debris cap, new voxels and their value are folded into an existing piece, so nothing is lost.

`src/shared/StudioCheck.luau` runs the checks in `src/shared/StudioChecks/` during a Studio playtest.

## Testing

`tests/run.luau` checks rules and every toy, then boots server and client on `tests/mock.luau`. `tests/traits.luau` does the same for traits and sizes. Neither one can simulate physics, rendering or real input.

## Interface

The look follows the [UI design](https://claude.ai/artifact/8snJYksyhZADdL6WU3opUi). Put new text effects in `Theme.luau`, never inline. Two layouts: 1280x720, and 844x390 when the screen is under 500 px tall, each scaled to fit. Icons are voxel pixel art drawn in ViewportFrames, so no image uploads. `PRIZES` can browse and unlock anywhere, but the server only starts a claw game within 16 studs of the machine.
