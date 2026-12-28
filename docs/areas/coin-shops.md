# Walk-in shops

The WEAPONS and BACKPACKS shops in the central hall, where coins buy on the spot. The Robux SHOP is [another area](shop.md).

**Read:** [hall](../reference/hall.md); [prompts](../reference/prompts.md) for the card.

**Check:** `bash tools/test.sh shops map winter_shell roofs`; look with `lune run tools/shops/world /tmp/s [winter] [coins=500]` and `lune run tools/shops/cards /tmp/c.json` (each header says how to draw it).

## Rules

- E buys; F buys as much as the coins allow (Nate asked for max buying). The BUY MAX station takes every weapon it can, cheapest first, or bags in order. All sums are in `shared/ShopBuy`, used by the card and by the server.
- Stands sit right against the side walls, so nothing on a wall's inside face (rail, brick) and no wall part may reach past a stand's back (`tests/shops`).
- A bag cannot be bought without the ones before it, so a later stand's price is all of them.
- What the card says is per player: the server's prompts are blank, `client/ShopStands` writes them.
- The four round stages hold what has no coin price (gloves, the starter sack, pass and Plus bags). Nothing is sold for Robux here.
- The building is wider than the trail and camera code assume by default: after moving or widening a shop, run `guide_trail`, `characters` (what Max's talk camera hides) and `corners`. Decor beside its ends must leave a 9 stud walk.

## Files

| File | Job |
|---|---|
| `src/server/Shops.luau` | Builds both shops |
| `src/server/ShopWinter.luau` | Their Christmas dressing, only while `Winter.enabled` |
| `src/shared/ShopBuy.luau` | Pure: what a stand offers and what BUY MAX takes |
| `src/client/ShopStands.luau` | Each player's words and prices on stands and cards |
| `tools/shops/` | Previews |
