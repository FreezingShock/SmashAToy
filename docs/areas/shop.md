# Shop

Robux passes, products, bundles, deals and boosts, the SHOP window (Robux only) and the UPGRADES window (coins only).

**Owns:** `src/shared/Store.luau`, `src/shared/StoreIds.luau`, `src/shared/DealSheet.luau`, `src/server/Checkout.luau`, `src/client/Shop.luau`, `src/client/Boosts.luau`, `tests/boosts.luau`, `src/client/Upgrades.luau`, `src/client/UpgradeStage.luau`, `src/shared/UpgradeShow.luau`, `src/shared/Tiers.luau`, `src/shared/Models/TierLook.luau`, `src/shared/Models/GearModels.luau`, `tests/upgrades.luau`, `src/client/SectionWindow.luau`, `src/client/DealCard.luau`, `src/client/Prices.luau`, `src/client/Rich.luau`, `art/shop/`, `tests/shop.luau`

**Read:** [shop](../reference/shop.md); [shop-art](../reference/shop-art.md) for pictures; [ui](../reference/ui.md) for screens

**Check:** `lune run tests/shop` (about 10 s), then `lune run tests/run`

## Rules

- Nate approves anything that goes on sale, gets a price or is uploaded to Roblox.
- Never sell what does not exist: mark it `soon`.
- Recheck Roblox's rules in the reference before each launch.

## Lessons

- Count a timer down in the client every frame (`Boosts.update`): the old pills only moved when the server sent a new state, so they stood still.
- The old upgrades screen crashed on "Buyer deal" because it read a field that Economy names differently. Tests should press every card, not one per screen.
- On a phone, plates on small pictures cover the picture or the text: put the word beside the name.
- The mock hands the client the server's own tables, so keep numbers, not tables, when comparing before and after.
- The state changes many times a second while a worker earns coins. Update cards and buttons in place; a replaced button loses the press. `tests/shop.luau` checks both menus for it.
- Draw screens with `tools/ui-preview` before Studio ([how](../reference/ui.md)): it caught overlapping pop-ups, cut text and a section that no longer fit the list.

- To see UPGRADES move, film it: `lune run tools/ui-preview/upgrades <out.json>`, then `popups.mjs`. `tiers` instead of a film draws everything at every tier. It showed boxes floating around a round part and a flat disc seen edge on.

## Gaps

- UPGRADES has only run on the mock and the previewer. Check in Studio: the podium's light and neon, frame rate of the shift on a phone, if quick buying feels good, tier looks in the hand (the added pieces on moving weapons), worker outfits.
- The boost rings (badges, details card, last-minute pulse) have only run on the mock and the previewer: check them in Studio on a computer and a phone.
- Seen in Studio (2026-12-22): Deals and Passes on a computer, their pictures, and one free test purchase. Not seen: the other sections, phone size, the colored text, SHOP and UPGRADES as two windows. No real purchase has been made.
- The whole shop waits (`Store.Open`) for the list under "Before it opens" in the reference.
- Eleven passes and Lucky Fizz wait for their features.
- Prices are first guesses.
- Gamepad selection has not been tried.
