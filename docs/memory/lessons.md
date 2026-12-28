# Lessons for every area

Newest first. Format: `- date: what to do, because what happened.` A lesson about one area goes in its card under `docs/areas/`. Promotion ladder: `docs/improvement.md`.

- 2026-12-26: hang a billboard with a world offset on an upright part, because Studio applies `StudsOffsetWorldSpace` along the adornee's axes: on the build button's lying cylinder the lift went sideways and four fixes missed. In tests, take its spot from `Mock.billboardAnchor`.
- 2026-12-22: say where to see a change (merged, synced, seen in Studio), because Nate asked several times why new machines and prompts were not in the game.
- 2026-12-22: when something replaces an old thing, remove the old one in the same change, because the old vending machines stayed beside the new claw machines and Nate asked twice.
- 2026-12-22: screenshot or film anything visual before calling it done, and look at every state (pressed, longest name, all seven rarities, a phone), because passing tests say nothing about looks and a sinking button hid its own lip.
- 2026-12-22: merge `integration` early and often, locally, because it moved several times during a single task.
- 2026-12-22: give parallel tasks one owner per file and one final copy, because the game briefly existed in two places.
- 2026-12-22: agree on folders, sizes and names with the threads that need them before building, because several tasks wanted the same ones within minutes.
- 2026-12-22: never send a workspace model to a client in a remote; send the room's name and look it up with `src/client/Machine.luau`, because rooms stream in late, the model arrived as nil, and the claw took coins without opening.
- 2026-12-22: wrap each step of a player leaving in `leaveStep`, because a Roblox call that errors for a player already gone stopped the cleanup and kept their room taken for good.
- 2026-12-22: time a slow test run by section before living with it, because a 6 minute suite was only the mock re-reading Roblox's class database.
- 2026-12-22: count what a test stand-in costs when the world grows, because the mock walked every part for each ray cast and the play-through went from 3 to 9 minutes; it now lists parts once and rules out far ones first (`tests/mock.luau`).
- `Ceiling.low` takes everything above its box out of collision: a tall wall's middle counts too, so it now skips what reaches the ground. Roblox's camera ignores transparent parts, so a scripted view must end clear at the player's own zoom or it springs into them.
