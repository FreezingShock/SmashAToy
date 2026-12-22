# Architecture

`default.project.json` maps `src/shared` to ReplicatedStorage, `src/server` to ServerScriptService and `src/client` to StarterPlayerScripts.

| Module | Job |
|---|---|
| `src/shared/Economy.luau` | Money, health, timing numbers |
| `src/shared/Config.luau` | Sizes, debris caps, QTE feel |
| `src/shared/Rules.luau` | Pure rules: saved data, buying, selling, grading |
| `src/shared/VoxelGrid.luau` | Pure voxel carving, merging, falling parts |
| `src/server/init.server.luau` | Sessions, claw machine, smashing, remote handlers |
| `src/server/World.luau` | Builds plots, machine, counter, decorations |
| `src/server/ToyView.luau` | Turns a voxel grid into parts and updates it |
| `src/server/Loose.luau` | Loose pieces, per-player cap, pickup |
| `src/server/Save.luau` | DataStore load and save |
| `src/server/Build.luau` | Part helper |
| `src/client/init.client.luau` | Input, camera, claw animation |
| `src/client/Hud.luau`, `src/client/Ui.luau` | Interface |
| `src/client/Fx.luau` | Effects |

Flow: the client sends requests on the `ToServer` remote, the server checks them and changes state, and replies on `ToClient`. The client only draws.

Past the per-player debris cap, new voxels and their value are folded into an existing piece, so nothing is lost.

## Testing

`tests/run.luau` checks rules and every toy, then boots server and client on `tests/mock.luau`. It does not simulate physics, rendering or real input.
