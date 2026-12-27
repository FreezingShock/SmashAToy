# The save format

Everything saved with a player is `Rules.Data` in `src/shared/Rules.luau`, stored by ProfileStore under `Config.Save.Store`. `data.version` says which format a save is in.

Studio never opens that store: every Play there uses `Config.Save.StudioStore` or a named [test save](studio.md#studio-has-its-own-save). So testing a build with a newer format cannot leave a live save the published game refuses. Friends, gifts and purchases made in Studio land in the Studio save too.

On 2026-12-22 the store name changed to `SmashAToy_Progress` and the format restarted at version 1, to drop all progress from before (Nate). Never change the store name again to get past a format change: it wipes every player.

Every number in a save is held to `0 ... Rules.MOST` (1e303, the top of `shared/Numbers`), and nothing that is not a number gets in: `Rules.earn` and `Rules.refund` stop at the top. Past 2^53 (9qd) a balance keeps about 16 figures.

## Add a field

1. Add it to the `Data` type and to `Rules.newData()` with its default.

That is all for a plain field. A save without it gets the default, a saved value is kept when its type matches, and fields this build does not know are carried along.

A field that needs more than a type check (a range, a list of records, a default of `nil`): handle it in `Rules.sanitize` and add its name to `CHECKED` above that function.

## Change a field

For a rename, a new shape or a new meaning:

1. Raise `Rules.VERSION` by one.
2. Add `MIGRATIONS[old]`, which turns a save at version `old` into `old + 1`, in place. Change only the saved table it is given.
3. Never edit or delete a step that has shipped: a player can be any number of versions behind. If another branch took your number first, move your step to the next one and rerun every save test on it.
4. Add a case to a suite such as `tests/progress.luau`, with a save as it looked before. `tests/saves.luau` holds the helpers for it.

## When the server is closing

`Join`'s `onClosing` sets `session.closing`, then returns a claw fee and banks the floor. The write lands a moment later and takes whatever is in the data then, so nothing may change a save once `closing` is set. Client messages and the clock already skip such a session; a new timer, proximity prompt or delayed hit that changes coins, parts or a toy must check it itself. `tests/progress.luau` covers this with a slow write (`Mock.writeDelay`).

## What `Rules.load` does

- An empty table (a new profile) is a new player.
- A newer version than this build returns nil: the player is turned away and the data is not touched.
- Otherwise each step runs in order, then `sanitize`.
