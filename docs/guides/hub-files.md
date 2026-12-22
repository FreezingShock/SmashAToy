# Plan: stop features colliding in shared files

Status: steps 1 to 4 are done. Steps 5 and 6 are a plan: do them if those files keep causing conflicts, when few feature branches are open, and agree the timing with the integrator.

## The problem, counted on 2026-12-22

Commits that touched each file since the start, merges left out:

| File | Commits | Why everyone edits it |
|---|---|---|
| `tests/run.luau` | 64 | Checks for every feature |
| `src/server/init.server.luau` | 52 | Every remote handler and join or leave step, 1,600 lines |
| `src/client/init.client.luau` | 38 | Every message from the server |
| `src/client/Hud.luau` | 37 | Which windows exist and what opens them |
| `src/server/World.luau` | 30 | Every builder in the hall and rooms |

The docs had the same trouble (the module list 42 times, the UI card 38) until each file got one row in one card.

## The fix: each feature registers itself

A folder that the hub file loops over, one file per feature. This already works for `src/shared/StudioChecks/`, `src/shared/Attacks/` and the test suites.

| Order | Hub | Becomes |
|---|---|---|
| 1 (done) | `tests/run.luau` | One `tests/<feature>.luau` each, started from `tests/arcade.luau` |
| 2 (done) | Remote handlers in `init.server.luau` | `src/server/Features/<name>.luau` returns `handlers`, one per message, and `init`, run once. Join and leave steps stay together in `src/server/Join.luau`, because their order matters |
| 3 (done) | Messages in `init.client.luau` | `src/client/Messages/<name>.luau` returns one function per message. The weapon in hand is `Weapons.luau`, the gold trail `Guide.luau` |
| 4 (done) | Windows and tray buttons in `Hud.luau` | One row each in `src/client/Windows.luau`. The tray is `Dock.luau`, the coin counter `Purse.luau` |
| 5 | Builders in `World.luau`, entries in `MapLayout.json` | One builder module and one layout file per zone |
| 6 | `Economy.luau` | Per-feature tables. `tools/check_docs.py` and the simulation read this file, so change them together |

## How to do it

One thread, with no other code work running on those files. One hub per pull request, no behavior change, every test and a Studio pass after each. Update the Files tables as modules appear.
