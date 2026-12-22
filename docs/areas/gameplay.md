# Gameplay

Claw, smashing, tools, economy and saving.

**Owns:** `src/server/init.server.luau`, `src/server/Loose.luau`, `src/server/Save.luau`, `src/server/ToolView.luau`, `src/shared/Rules.luau`, `src/shared/VoxelGrid.luau`, `src/shared/Economy.luau`, `src/shared/Config.luau`, `src/shared/Tools.luau`, `src/shared/Codex.luau`, `design/`

**Read:** [design](../reference/design.md), [architecture](../reference/architecture.md), [game-feel](../reference/game-feel.md) for feedback work, `.claude/rules/game-code.md`

**Check:** `lune run tests/run`. A price or value change also needs `python design/economy_sim.py` (see `.claude/rules/economy.md`).

## Workers

- Hand play stays the best paid: worker rates are below 100%, the Basher stops at `Workers.SmashFloor`, the Stocker only reloads toys already won, the Core is the player's, nothing runs offline. Keep these when adding a job.
- The server sends walk legs and actions, never positions every frame. Workers walk straight lines around the pad (`Crew.route`).

## Lessons

- After adding a toy, price, tool or unlock, check the player can actually get it and nothing advertises what does not exist (Orvale shipped both).
- Check the design against the code before calling a feature done: per-material breaking was designed and never built.
- Merge small voxels into blocks and keep debris caps per player, or one player's smash deletes another's parts.
- Scale per-item bonuses to the number of items: a sell bonus sized for 8 toys stacked to +344% with 50.

## Gaps

- Seven-tier pacing and prices have not been re-simulated in `design/economy_sim.py`, and it does not count toy bonuses.
- `design/economy_sim.py` models the bag in chunks, the game in bag units, so bag pacing is approximate.
- Glass shatters, rubber bounces, metal needs a stronger hammer: designed, not built.
- Prize Drum spin with earned tokens only: designed, not built.
- Vending machines have no buying, stock or odds.
- Book set rewards are coins only, sized by the design thread's sim; a machine counts once the player walks within `Config.Codex.SeeRange` of a model spawned by `ModelLoader`.
- Saving has no session lock ([ProfileStore](https://madstudioroblox.github.io/ProfileStore/) is a common library) and no version number, so there is no way to migrate it.
- A saved half-smashed toy with an unknown id is discarded on load.
- Client press time is trusted within 0.6 s, so a cheat script can hit every beat.
- Only the two built-in Roblox sounds.
- Worker prices are not in `design/economy_sim.py`; not playtested.
- The worker bots (`Models/worker_bots.luau`) are placeholders until the shared characters (`Shared.Cast`) are swapped in. Worker smash stations are not wired in.
