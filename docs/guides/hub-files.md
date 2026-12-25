# Plan: stop features colliding in shared files

Status: steps 1 to 4 are done. Steps 5 and 6 are a plan: do them if those files keep causing conflicts, when few feature branches are open, and agree the timing with the integrator.

## The problem

A file every feature edits collides on every merge. The first five were split on 2026-12-22. `src/client/Hud.luau`, `src/server/World.luau` and `src/shared/Economy.luau` are still edited often: count with `git log --no-merges --name-only --format= -- src tests docs | sort | uniq -c | sort -rn | head`.

## The fix: each feature registers itself

A folder that the hub file loops over, one file per feature. This already works for `src/shared/StudioChecks/`, `src/shared/Attacks/` and the test suites.

| Step | Hub | Becomes |
|---|---|---|
| 1 (done) | `tests/run.luau` | One `tests/<feature>.luau` each, started from `tests/arcade.luau` |
| 2 (done) | Remote handlers in `init.server.luau` | `src/server/Features/<name>.luau` returns `handlers`, one per message, and `init`, run once. Join and leave steps stay together in `src/server/Join.luau`, because their order matters |
| 3 (done) | Messages in `init.client.luau` | `src/client/Messages/<name>.luau` returns one function per message. The weapon in hand is `Weapons.luau`, the gold trail `Guide.luau` |
| 4 (done) | Windows and tray buttons in `Hud.luau` | One row each in `src/client/Windows.luau`. The tray is `Dock.luau`, the coin counter `Purse.luau` |
| 4b (done) | Rows in `docs/studio-status.md` | One `docs/studio/<feature>.md` each, listed by `tools/studio/queue.py` |
| 5 | Builders in `World.luau`, entries in `MapLayout.json` | One builder module and one layout file per zone |
| 6 | `Economy.luau` | Per-feature tables. `tools/check_docs.py` and the simulation read this file, so change them together |

## How to do it

One thread, with no other code work running on those files. One hub per pull request, no behavior change, every test and a Studio pass after each. Update the Files tables as modules appear.
