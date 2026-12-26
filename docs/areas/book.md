# The BOOK

The collection window: TOYS, TOOLS, MACHINES, CHARMS and TRAITS. Every page is side buttons, one long scroll of cards in panels, and a panel beside it that a pressed card opens.

**Read:** [ui](../reference/ui.md) for the style; [charms](charms.md) for what a charm is.

**Check:** `bash tools/test.sh book charms art run tooltips rules`. Then draw it: `ONLY=book` with `dump`, and `render.mjs` with the `book-...` screens, desktop and `-phone` ([previews](../guides/previews.md)).

## Rules

- A new page is a `BookDeck` with a description: sections, art, status, view. Never a second scroll or showcase.
- Cards wear their rarity's or section's color, dark with a ? until found. No counts in sentences and no footer lines.
- The open panel is `BookView.width` wide. A page's own part (`extra`) says how tall it is and draws from the width it is given.
- A page is built only when first turned to. Cards on screen are built with it, the rest six a frame, what a section writes itself (ODDS) as it comes into view or one a frame, pictures only when near, two a frame: all at once froze ODDS and BOOK. So a test steps before it presses a card out of sight. A machine is about 300 blocks.
- With `MemorySwitches.MemBook` on, no preview is made at join, and what the window made goes when it shuts.
- Toy sets pay by themselves (`Codex.payToys`). The rest are claimed on their section's title bar: `waiting` gives the coins and `claim` asks the server.
- NEW is `fresh["<page>:<id>"]`: it goes when the card is opened or the page is turned.

## Lessons

- `shop = true` in a `BookPage` spec gives name bands, ribbons, `dividerShow` (a part's heading drawn by its owner) and a side that shows it scrolls. Only ODDS has it so far; its chances stand in one column, all of a list in one size.
- Two cards share a row while the panel is open: a line under a card's name has 126 pixels on a desktop. Split a long one in two lines.

## Files

| File | Job |
|---|---|
| `src/client/Book.luau` | The window: tabs, what is new, coins flying |
| `src/client/BookPage.luau` | Side buttons and the scroll of cards |
| `src/client/BandCard.luau` | A card in the SHOP's look, for a page with `shop` on (ODDS) |
| `src/client/BookView.luau` | The panel a pressed card opens |
| `src/client/BookDeck.luau` | Both together, from a description |
| `src/client/BookToys.luau` | TOYS |
| `src/client/BookTools.luau` | TOOLS |
| `src/client/BookMachines.luau` | MACHINES |
| `src/client/BookTraits.luau` | TRAITS |
| `src/client/BookModels.luau` | Tools at every tier and machines at every stage |
| `src/client/BookParts.luau` | Pixel panels and benefit rows |
| `src/client/OddsShow.luau` | ODDS: its note plates and the share bar |
| `src/client/BookStage.luau` | The turning showcase |
