# Shop

The SHOP window (Robux only), the UPGRADES window (coins only), passes, products, bundles, deals and receipts.

**Read:** [shop](../reference/shop.md); [shop-art](../reference/shop-art.md) for pictures; [ui](../reference/ui.md) for screens.

**Check:** `bash tools/test.sh shop upgrades run`

## Rules

- Nate approves anything that goes on sale, gets a price or is uploaded to Roblox. Nothing is on sale while `Store.Open` is false.
- Never sell what does not exist: mark it `soon`.
- Robux in SHOP, coins in UPGRADES, never mixed (Nate).
- Recheck Roblox's rules in the reference before each launch.

## Lessons

- Tests press every card, not one per screen: the old upgrades screen crashed on one deal.
- On a phone, plates on small pictures cover the picture or the text: put the word beside the name.
- The mock hands the client the server's own tables, so keep numbers, not tables, when comparing before and after.
- To see UPGRADES move, film it: `lune run tools/ui-preview/upgrades <out.json>`, then `popups.mjs`. `tiers` instead of a film draws everything at every tier. It showed boxes floating around a round part and a flat disc seen edge on.

## Gaps

- The shop waits for the list under "Before it opens" in the reference.
- Eleven passes and Lucky Fizz wait for their features. Prices are first guesses.
- No real purchase has been made, and gamepad selection has not been tried.

## Files

| File | Job |
|---|---|
| `src/client/Messages/Money.luau` | Server messages: sold, bought |
| `src/server/Features/Upgrades.luau` | Messages: buying gear, weapons and levels |
| `src/server/Features/Robux.luau` | Messages: a Robux price; joins Checkout to saves |
| `src/shared/Store.luau` | The Robux catalog and who can buy what |
| `src/shared/StoreIds.luau` | Roblox ids and picture sheets |
| `src/shared/DealSheet.luau` | Generated: where each picture is |
| `src/server/Checkout.luau` | The only place Robux turns into things |
| `src/client/Shop.luau` | The SHOP window |
| `src/client/Upgrades.luau` | The UPGRADES window |
| `src/client/UpgradeStage.luau` | The podium in UPGRADES and its animations |
| `src/shared/UpgradeShow.luau` | Pure: their math |
| `src/shared/Tiers.luau` | The six tiers |
| `src/client/SectionWindow.luau` | The window both are built on |
| `src/client/DealCard.luau` | One deal's card |
| `src/client/Prices.luau` | Live Robux prices |
| `src/client/Rich.luau` | Colored words in a sentence |
| `art/shop/` | Draws the pictures |
