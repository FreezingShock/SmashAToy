# Smash a Toy

Win a toy from the claw machine, smash it, collect the parts, sell them and grow your factory.

## Play it

**Quickest:** build `SmashAToy.rbxlx` with steps 1 and 2 below, open it in Roblox Studio and press **Play**.

**From source, with live sync:**

1. Install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` in the repository root.
2. `rojo build -o SmashAToy.rbxlx`, and open that file in Studio.
3. `rojo serve`, then connect with the Rojo plugin in Studio (`rojo plugin install` adds it). Full setup is in [docs/guides/setup.md](docs/guides/setup.md).

Saving needs a published place with **Game Settings > Security > Enable Studio Access to API Services** on.
Without it the game runs and says that progress will reset.

## Controls

| Action | Mouse and keyboard | Phone | Gamepad |
|---|---|---|---|
| Use the claw machine, counter, upgrades | E | tap the prompt | X |
| Drop the claw, stop the needle | Space or the red button | red button | A |
| Swing the hammer (hold to repeat) | click | tap | R2 |

## Loop

1. Play the claw machine. Stop the claw over a prize, then time Drop, Grip and Carry.
2. The toy lands on your smash pad. Hit it until only the hidden Core is left.
3. Walk over the parts. Your bag has a limit.
4. Sell at the counter, then buy Hammer, Claw, Bag and Buyer upgrades, and unlock rarer toys.

The first grab always wins. A later round with almost no hits slips and pays a small scrap bag.

## Code map

| Path | What it does |
|---|---|
| `src/shared/Economy.luau` | Prices, values, health, timing windows (tune here) |
| `src/shared/Config.luau` | Sizes, debris limits, QTE timing |
| `src/shared/Rules.luau` | Money, upgrades, saving shape and grading (pure) |
| `src/shared/VoxelGrid.luau` | Voxel carving, merging, falling parts (pure) |
| `src/shared/Cuts.luau` | Which voxels each tool takes (pure) |
| `src/shared/Toys/*.json` | One file per toy (format v1) |
| `src/server/` | World building, claw machine, smashing, loose parts, saving |
| `src/client/` | Interface, input, camera, claw animation, effects |
| `tests/` | `lune run tests/run` (needs [Lune](https://github.com/lune-org/lune), tested with 0.11.2) |
| `art/` | Toy generator and render scripts, claw machine mesh, concept renders ([art/README.md](art/README.md)) |
| `design/economy_sim.py` | Economy simulation (keeps its own copy of the numbers) |
| `docs/` | Area cards, guides, references, project memory and retros. Start at [docs/README.md](docs/README.md) |
| `tools/check_docs.py` | Checks that the docs still match the repo |

Toy files are generated: edit `art/source/toys.py`, then run `python art/source/toys.py src/shared/Toys` (needs NumPy). A new toy's `.json` goes in `src/shared/Toys`. Its rarity decides which shelf it is on.

## Tests

`lune run tests/run` checks the rules and every toy, then boots the real server and client scripts
against a small stand-in for the engine and plays the loop. It does **not** simulate physics, rendering
or real input, so those still need a play test in Studio.

## How it improves

Every task ends with a retro that updates the docs Claude reads next time. See [docs/improvement.md](docs/improvement.md).

## Known limits

- The server decides wins and cash, but trusts the client's press time within 0.6 s, so a cheat
  script could hit every beat.
- Saving (session lock, versions) is tested on the mock engine only, never against real data stores.
- Sounds are the two built-in Roblox clicks and pings.
- Toys, store and claw machine are built from plain parts. `art/meshes/claw_machine.fbx` is not wired in yet.

## Smash tools

Press TOOLS in game to unlock more ways to break toys, then switch between them on the hotbar.
Prices and feel are in `src/shared/Tools.luau`, and the held models in `src/shared/Models/ToolModels.luau`.
