# Tests in Roblox's own engine

The `engine` workflow on GitHub runs the game in Roblox's real engine, with no computer, through [Open Cloud Luau Execution](https://create.roblox.com/docs/cloud/reference/features/luau-execution). It catches what the stand-in of `tests/` cannot. It runs after a merge into `integration` that touches the game, and by hand. It is not a required check, and it does not replace the Studio check before a publish.

## What it can and cannot tell

| Catches | Cannot |
|---|---|
| A class, property, enum or font Roblox refuses | Looks, sound, feel: nothing is drawn |
| The server failing or printing errors while it starts and builds the world | Anything on a player's screen: no players, client scripts never run |
| A save Roblox's data store refuses or changes | Physics: nothing falls or collides |
| A toy, machine or tool that does not build | Models and pictures the test experience may not load (they belong to the group) |

## Run and read

- It runs by itself. By hand: Actions, engine, Run workflow, branch `integration`, or `gh api -X POST repos/FreezingShock/SmashAToy/actions/workflows/engine.yml/dispatches -f ref=integration`.
- The run's summary lists each test with its errors and warnings.
- `python3 tools/engine/run.py --dry /tmp/dry` builds the place and the task script without sending anything.
- A branch's own tests run on the stand-in only (`bash tools/test.sh engine`); the real engine runs what is in `integration`.

## Add a test

A file in `tools/engine/tests/`, `return function(t) ... end`, using `t.check(condition, message)` and `t.note(message)`, and its name with a time limit in `TESTS` of `tools/engine/run.py`. A check of one feature that also helps a Studio playtest goes in `src/shared/StudioChecks/` with the `Server` context instead: `studiochecks` runs it here with no other change.

## Limits

- One task per run, 5 minutes at most. Roblox documents 5 new tasks a minute; [users report a lower hourly cap](https://devforum.roblox.com/t/luau-execution-task-creation-has-an-undocumented-30hour-limit-per-api-key-owner-far-below-the-documented-5min/4890044). A run that hits it says so: start it again later.
- Never make a task retry by itself in a loop.

## Setup, once, by Nate

**Test place.** In Studio: File, New, Baseplate; File, Publish to Roblox As, new experience. Name `Smash a Toy TEST`, Creator: your own account, not the group. Leave it private. Nothing else goes in it: every run replaces the place.

**Key.** At [API keys](https://create.roblox.com/dashboard/credentials?activeTab=ApiKeysTab): Create API Key, `smash-a-toy-engine-test`. Access Permissions: `universe-places` with Write and `luau-execution-sessions` with Write, both with Restrict by Experience on and only `Smash a Toy TEST` picked. IP `0.0.0.0/0`.

**GitHub.** [Environments](https://github.com/FreezingShock/SmashAToy/settings/environments), `engine-test`, deployment branches: Selected, `integration`. Secret `ROBLOX_TEST_KEY`. Variables `ROBLOX_TEST_UNIVERSE_ID` and `ROBLOX_TEST_PLACE_ID`: [Creations](https://create.roblox.com/dashboard/creations), the `...` menu of the test experience, Copy Universe ID and Copy Start Place ID.

Until all three are there, a run passes and says it is not set up. Roblox switches off a key unused for 60 days. If it leaks, delete it on Roblox: it reaches the test experience only.

## Why the live game is safe

A separate experience has its own places and data stores, and the key reaches only that one. `run.py` also refuses the live ids of `tools/publish/target.json`, and the harness refuses to start inside the live game.
