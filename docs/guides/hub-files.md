# Plan: stop features colliding in shared files

Status: a plan only. Start after the open feature branches are merged, and agree the timing with the integrator. Nate asked on 2026-12-21 to finish work in progress first.

## The problem

In the first merges into the base branch, these needed hand resolution most often: `tests/run.luau`, `src/client/Hud.luau`, `src/client/Panels.luau`, `src/server/init.server.luau`, `src/client/init.client.luau`. Each new feature edits the same lists.

## The fix: each feature registers itself

A folder that the hub file loops over, one file per feature. This already works for `src/shared/StudioChecks/` and for test suites in `tests/`.

| Order | Hub | Becomes |
|---|---|---|
| 1 (done) | `tests/run.luau` | New features add `tests/<feature>.luau` |
| 2 | Remote handlers in `init.server.luau` | `src/server/Features/<name>.luau` returns its handlers and player join or leave hooks |
| 3 | Panels and side buttons | `src/client/Screens/<name>.luau` returns its button (icon, label, order) and builder |
| 4 | Hall builders in `World.luau` and entries in `MapLayout.json` | One builder module and one layout file per zone |
| 5 | `Economy.luau` | Per-feature tables; `tools/check_docs.py` and the simulation read this file, so change them together |

## How to do it

One thread, no other code work running on those files. Move one hub per pull request, with no behavior change, and run every test and a Studio pass after each.
