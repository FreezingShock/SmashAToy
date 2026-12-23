# Charms

28 small collectibles, four for each rarity. A Core of a toy the player won can hold one; it stands in the cabinet in their Arcade and in the BOOK, and a full row pays coins once.

**Read:** [economy](economy.md) before changing a number; [ui](../reference/ui.md) for the page; [map](map.md) before moving the cabinet.

**Check:** `bash tools/test.sh charms book rules loose leaving decor map`. Then draw it: `ONLY=book-charms,charm-found` with `dump`, and `tools/ui-preview/charms.luau` for the cabinet and the find ([previews](../guides/previews.md)).

## Rules

- 1 in 8 Cores holds a charm (`Economy.Charms.chance`). The Core's rarity picks the row, and it is always one the player is missing. A full row's Cores hold none.
- A full row pays its coins once, claimed in the BOOK like the other sets (`Codex`, id `charms:<Rarity>:full`).
- Charms give no power, survive a rebirth, and are never sold or tied to Robux.
- Only a won toy's Core can hold one. `ToyPad` leaves `charm` off the Core when the pad's record says `keeper`.
- It is found when the Core goes into the bag, by hand, by a worker, or when it is banked as the player leaves. Nothing on the floor gives it away.
- The BOOK's "next reward" line never points at an unfinished charm row: charms are luck, not a goal.
- Found while a window is open, it is a ticket that waits for the window to close, never the banner over it.
- Saved as one map, `charms = { [id] = true }`. Never rename an id. An id the build does not know is kept.

## Adding one

Four to a row is built into the shelves and the page. A new charm replaces nothing: it needs a wider `CharmShelves.WIDTH` or a new row, and `LAYOUT` in `BookCharms`. Art is nine by nine cells of palette letters in `Charms.luau`, drawn from code on every screen, so there is nothing to upload.

## Lessons

- The beam stands behind the charm, seen from the camera. Around it, the light washed the colors out.
- A window is drawn again only when `Windows.shownBy` changes. New data on a page has to be counted there, or the page goes stale while it is open.
- On a phone a BOOK row is 28 pixels of space: one line of words, never two.

## Gaps

- The coin rewards and the chance are first guesses. In `design/economy_sim.py` they do not move the pacing: an average player fills one or two rows by the time everything is bought.
- The missing charms' lighter color on the shelves has only been seen in a preview; the first one vanished in Studio's light.

## Files

| File | Job |
|---|---|
| `src/shared/Charms.luau` | Pure: the rows, the art, what a Core holds |
| `src/shared/CharmShelves.luau` | Pure: the cabinet's sizes and places |
| `src/server/CharmFinds.luau` | A Core picked up: roll, save, tell the player |
| `src/server/CharmCabinet.luau` | The cabinet, and which charms its owner has |
| `src/client/CharmArt.luau` | A charm as a picture or as cubes |
| `src/client/CharmFind.luau` | The beam, the rising charm and its banner |
| `src/client/CharmShelf.luau` | Charms on the shelves nearby, and the prompt |
| `src/client/BookCharms.luau` | The BOOK's CHARMS page |
