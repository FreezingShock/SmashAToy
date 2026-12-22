# Smash a Toy

Roblox voxel destruction game: win a toy from a claw machine with timing beats, smash it, sell the parts, upgrade the factory. Luau, synced into Studio by Rojo.

State: the MVP passes mock-engine tests and **has not been run in Roblox Studio**. Do not describe anything as working in Studio until someone has played it there.

## Read before you work

| Task | Read |
|---|---|
| Any | `docs/memory/lessons.md`, `docs/memory/roadmap.md` |
| Game rules, economy, new features | `docs/reference/design.md` |
| Code changes | `docs/reference/architecture.md` |
| Toys and art | `docs/reference/toy-style.md`, `docs/reference/toy-format.md`, `docs/reference/modelling.md`, `art/README.md` |
| Smashing feel, sound, popups | `docs/reference/game-feel.md` |
| Lessons from Orvale (advice, not a spec) | `docs/orvale-handoff.md` |
| Machines and other models | `docs/reference/models.md` |
| Why something is the way it is | `docs/memory/decisions.md` |
| Setup, Studio MCP, Blender | `docs/workflow-guide.md` |
| Borrowing from the original destruction system | `docs/destruction-guide.md` (long; read only the section you need) |

## Commands

- `lune run tests/run`: rules, toys, and a full loop on a mock engine
- `python3 tools/check_docs.py`: broken paths, oversized instructions, economy drift
- `rojo build -o SmashAToy.rbxlx` / `rojo serve`
- `python art/source/toys.py src/shared/Toys`: regenerate toys (needs NumPy)

## Hard rules

- Code lives in `src/`. Edit files only, never synced scripts inside Studio.
- Toy JSON in `src/shared/Toys/` is generated. Change `art/source/toys.py`, not the JSON.
- The server decides wins, cash and breaks. Loose parts have a per-player cap.
- Toys are original designs. No LEGO-style branding or other people's characters.
- Never publish the game. Never insert Toolbox assets that contain scripts.
- Studio MCP: call `list_roblox_studios` and confirm the dev place before changing anything. After a code change, playtest, read the console, fix errors, stop.
- Nothing is sold for Robux yet. Before adding monetization, recheck Roblox's paid random item rules.

## Finishing a task

1. Run the two checks above.
2. Run `/retro` before opening or updating the pull request. It updates the docs with what this task taught.

The docs are part of the code: a change that makes a doc wrong fixes it in the same pull request.
