# Smash a Toy

Roblox voxel destruction game: win a toy from a claw machine with timing beats, smash it, sell the parts, upgrade. Luau in `src/`, synced into Studio by Rojo.

State: mock tests and the Rojo build are the only proof so far. Do not call anything working in Studio until it has been played there. Update this line when that changes.

## Start here

1. Read `docs/memory/lessons.md`.
2. Pick your area below and read **its card only**. The card lists what else to read, the files you own and the checks.
3. Branch from `integration` and point pull requests at it. Working alongside other threads? Read `docs/guides/threads.md` first.

| Area | Card |
|---|---|
| Claw, smashing, tools, economy, saving | `docs/areas/gameplay.md` |
| Toys | `docs/areas/toys.md` |
| Machines, props, Blender, meshes | `docs/areas/models.md` |
| Arcade map and player rooms | `docs/areas/map.md` |
| Screens, HUD, menus | `docs/areas/ui.md` |
| Robux shop, passes, products, deals | `docs/areas/shop.md` |
| Running and testing in Roblox Studio | `docs/areas/studio.md` |
| Merging branches, docs, repo tooling | `docs/areas/integration.md` |

Full index: `docs/README.md`.

## Commands

- `lune run tests/run`: rules, toys, and a full loop on a mock engine
- `lune run tests/traits`: toy traits and sizes
- `lune run tests/shop`: the Robux shop and purchases
- `lune run tests/claw`: the claw machine, played through its real keys
- `python3 tools/check_docs.py`: broken paths, missing index entries, oversized files, economy drift
- `rojo build -o SmashAToy.rbxlx` / `rojo serve`
- `python art/source/toys.py src/shared/Toys`: regenerate toys (needs NumPy)

## Hard rules

- Code lives in `src/`. Edit files only, never synced scripts inside Studio.
- Toy JSON in `src/shared/Toys/` is generated. Change the generator in `art/source/`, not the JSON.
- The server decides wins, cash and breaks. Loose parts have a per-player cap.
- Toys are original designs. No LEGO-style branding or other people's characters.
- Never publish the game. Never insert Toolbox assets that contain scripts.
- Studio MCP: call `list_roblox_studios` and confirm the dev place before changing anything.
- Nothing is on sale for Robux yet. Nate approves every id, price and upload; `docs/reference/shop.md` has the rules to recheck first.

## Finishing a task

1. Run the tests and the docs check.
2. Run `/retro`: it files what you learned in your area card.
3. In a multi-thread job, run `/handoff` to pass your branch to the integrator.

The docs are part of the code: a change that makes a doc wrong fixes it in the same pull request.
