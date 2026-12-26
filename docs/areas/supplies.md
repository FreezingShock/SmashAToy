# Supplies

Claw tickets, capsules, fuses and worker tickets for coins, so [workers](workers.md) have something to play with. One place (Nate, 2026-12-25): the SUPPLIES tab of ITEMS. The coins, tickets, capsules and fuses in the top right open it on their own supply, and the SUPPLIES button in WORKERS opens it with an X that goes back.

**Check:** `bash tools/test.sh supplies`. Draw it: `ONLY=supplies,workers lune run tools/ui-preview/dump /tmp/ui.json` ([previews](../guides/previews.md)).

## Rules

- Nate (2026-12-25): any coins buy them, with the odds shown. Never sold for Robux.
- Coins can be bought with Robux, so these are [paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items): every supply keeps an ODDS button that works before buying, and a player with `ArePaidRandomItemsRestricted` spends only coins they earned (`Supplies.spendable`).
- A capsule follows Toy Drop's level, not the claw's (Nate). A full shelf every 10 minutes, saved, so rejoining fills nothing. Nobody can buy past a few held: cheap ones bought at a low level are free plays at a high one.
- Numbers in `Economy.Supplies`. A worker ticket stays well above what letting the worker go pays.

## Files

| File | Job |
|---|---|
| `src/shared/Supplies.luau` | Pure: what it sells, prices, stock, buying |
| `src/server/Features/Supplies.luau` | Message: buying one |
| `src/client/Inventory.luau` (`supplyEntries`) | The tab: shelf, BUY, PLAY, ODDS |
