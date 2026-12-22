# Shop

Robux passes, products, bundles, deals and boosts, and the shop window.

**Owns:** `src/shared/Store.luau`, `src/shared/StoreIds.luau`, `src/shared/DealSheet.luau`, `src/server/Checkout.luau`, `src/client/Shop.luau`, `src/client/CoinShop.luau`, `src/client/DealCard.luau`, `src/client/Prices.luau`, `art/shop/`, `tests/shop.luau`

**Read:** [shop](../reference/shop.md); [shop-art](../reference/shop-art.md) for pictures; [ui](../reference/ui.md) for screens

**Check:** `lune run tests/shop` (about 10 s), then `lune run tests/run`

## Rules

- Nate approves anything that goes on sale, gets a price or is uploaded to Roblox.
- Never sell what does not exist: mark it `soon`.
- Recheck Roblox's rules in the reference before each launch.

## Lessons

- The old upgrades screen crashed on "Buyer deal" because it read a field that Economy names differently. Tests should press every card, not one per screen.
- The mock hands the client the server's own tables, so keep numbers, not tables, when comparing before and after.
- Draw screens with `tools/ui-preview` before Studio ([how](../reference/ui.md)): it caught overlapping pop-ups, cut text and a section that no longer fit the list.

## Gaps

- Not seen in Studio. No real purchase has been made; only the mock engine's.
- The six art sheets are uploaded, but not yet seen drawing in Studio. If cards are blank, the ids in `StoreIds.sheets` are Decal ids, not Image ids.
- The whole shop waits (`Store.Open`) for the list under "Before it opens" in the reference.
- Eleven passes and Lucky Fizz wait for their features.
- Prices are first guesses.
- Gamepad selection has not been tried.
