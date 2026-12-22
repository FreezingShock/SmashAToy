# Lessons for every area

Newest first. Format: `- date: what to do, because what happened.` A lesson about one area goes in its card under `docs/areas/`. Promotion ladder: `docs/improvement.md`.

- 2026-12-22: say where to see a change (merged, synced, seen in Studio), because Nate asked several times why new machines and prompts were not in the game.
- 2026-12-22: when something replaces an old thing, remove the old one in the same change, because the old vending machines stayed beside the new claw machines and Nate asked twice.
- 2026-12-22: wrap each step of a player leaving in `leaveStep`, because a Roblox call that errors for a player already gone stopped the cleanup and kept their room taken for good.
- 2026-12-22: never send a workspace model to a client in a remote; send the room's name and look it up with `client/Machine.luau`, because rooms stream in late, the model arrived as nil, and the claw took coins without opening.
- 2026-12-22: render a press or toggle state and look at it, because the sinking button passed its tests while its lip was hidden under its own border.
- 2026-12-22: time a slow test run by section before living with it, because a 6 minute suite was only the mock re-reading Roblox's class database, fixed by caching it.
- 2026-12-22: merge `integration` early and often, because it moved several times during a single task.
- 2026-12-22: screenshot or play anything visual before calling it done, because passing tests say nothing about look or feel.
- 2026-12-22: give parallel tasks one owner per file and one final copy, because the game briefly existed in two places.
