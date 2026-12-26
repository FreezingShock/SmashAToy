# Charms

28 little voxel figures, four for each rarity. A Core of a toy the player won can hold one; it pays coins, gives a small power for good, and stands in the cabinet in their Arcade and in the BOOK. A full row doubles its four powers and pays coins once.

**Read:** [economy](economy.md) before changing a number; [ui](../reference/ui.md) for the page; [map](map.md) before moving the cabinet.

**Check:** `bash tools/test.sh charms book rules rebirth loose leaving decor map`. Then draw it: `ONLY=book` and `ONLY=charm-found` with `dump` (`book-charms`, `book-charm-row`, `book-charm-unfound`), and `tools/ui-preview/charms.luau` for the cabinet and the find ([previews](../guides/previews.md)).

## Rules

- 1 in 8 Cores holds a charm (`Economy.Charms.chance`). The Core's rarity picks the row, and it is always one the player is missing. A full row's Cores hold none.
- Finding one pays `Economy.Charms.find` at once. A full row pays its coins once, claimed in the BOOK like the other sets (`Codex`, id `charms:<Rarity>:full`).
- Each gives one power, on top of the rebirth tree's: `Prestige.perk` adds both, so a charm's `perk` must be one the tree has, and the game reads it already. `Charms.Powers` names them for the screen. A full row's powers count double.
- Charms survive a rebirth, and are never sold or tied to Robux.
- Only a won toy's Core can hold one. A Keeper leaves no Core, so it gives none.
- It is found when the Core goes into the bag, by hand, by a worker, or when it is banked as the player leaves. Nothing on the floor gives it away.
- The BOOK's "next reward" line never points at an unfinished charm row: charms are luck, not a goal.
- Found while a window is open, it is a ticket that waits for the window to close, never the banner over it.
- Saved as one map, `charms = { [id] = true }`. Never rename an id. An id the build does not know is kept.

## Adding one

Four to a row is built into the shelves and the page. A new charm replaces nothing: it needs a wider `CharmShelves.WIDTH` or a new row. The figure is a function in `art/source/charms.py` (14 wide, 16 high, 12 deep, 160 boxes at most, with a face and a stand); run `python3 art/source/charms.py` to write `src/shared/CharmModels.json`. The same blocks are drawn on every screen and shelf, so there is nothing to upload.

## Lessons

- The beam stands behind the charm, seen from the camera. Around it, the light washed the colors out.
- A window is drawn again only when `Windows.shownBy` changes. New data on a page has to be counted there, or the page goes stale while it is open.
- A banner with an `amount` shows only the coins, not its `text`: the find's coins go in `sub`, or the charm's name is gone.

## Gaps

- Powers, coins and the chance are first guesses. In `design/economy_sim.py` (against `--no-charms`) nothing changes in the first half hour, Divine comes about 6 minutes sooner (56 for 62) and everything is bought about 15% sooner. What a power is worth there (`WORTH`) is by eye.
- The figures have about 100 blocks each. The cabinet's frame rate with all 28 has not been measured in Studio.
- The missing charms' lighter color on the shelves has only been seen in a preview; the first one vanished in Studio's light.

## Files

| File | Job |
|---|---|
| `src/shared/Charms.luau` | Pure: the rows, the powers, what a Core holds |
| `src/shared/CharmModels.json` | The figures, written by `art/source/charms.py` |
| `src/shared/CharmShelves.luau` | Pure: the cabinet's sizes and places |
| `src/server/CharmFinds.luau` | A Core picked up: roll, save, tell the player |
| `src/server/CharmCabinet.luau` | The cabinet, and which charms its owner has |
| `src/client/CharmArt.luau` | A charm as a picture or as cubes |
| `src/client/CharmFind.luau` | The beam, the rising charm and its banner |
| `src/client/CharmShelf.luau` | Charms on the shelves nearby, and the prompt |
| `src/client/BookCharms.luau` | The BOOK's CHARMS page, a `BookDeck` ([book](book.md)) |
