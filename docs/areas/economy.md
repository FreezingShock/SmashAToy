# Economy and saves

Coins, prices, payouts, upgrades' numbers, bags' sizes, the collection book's rewards, and everything saved with the player.

**Read:** [design](../reference/design.md), [funnels](../reference/funnels.md) for the analytics steps; skill `change-save` before touching saved data.

**Check:** `bash tools/test.sh rules bags upgrades run tickets progress state_delta` (saves are checked in `rules`, `run` and `progress`), `python design/economy_sim.py` (`--keepers` with Keepers) after any number, `python3 tools/check_docs.py` for drift.

## Money

- `Economy.luau` is the truth. `design/economy_sim.py` keeps a copy; change both, run it, and put the new pacing in [design](../reference/design.md).
- A whole toy pays `Economy.Worth` times its value (the Core's bonus). Use it wherever a toy's worth is shown.
- The first two toys have their own pacing (`shared/Starter`), whatever Commons are tuned to: the free one about 7 hits (`Economy.Start.first`), the first Common won from the claw about 5 (`Economy.Start.prize`; it died in 2). "First won" is read from `data.won` (one win ever), not saved.
- `Economy.Start` is what a new player gets. `tests/mock.luau` zeroes it for every suite; `tests/start.luau` covers it.
- New payments go through `saleBonus(session)`, so boosts and passes count.
- `Economy.Income` is a minute's hand earnings by rarity; prices, rewards and workers' pay follow it, so change it only on purpose.
- A chance past Divine depends on the rebirths: ask `Pool.beyond(info, rebirths)`, never `info.oneIn`. More toys, or a new chance, change any "1 in N" an ad uses (a toy's own chance is its rarity's divided by eight).
- A play costs about a tenth of a typical sale; a machine step 1 to 20 minutes of the level before.
- Judge pacing with walking and every coin sink counted.
- Scale per-item bonuses to the item count: one sized for 8 toys stacked to +344% with 50.
- After adding a toy, price, weapon or unlock, check the player can get it and that nothing advertises what does not exist.

## Saves

- A new ProfileStore profile is `{}`, not nil. Test a new player through a join with `Economy.Start` intact.
- How to add a field or a version: [saves](../guides/saves.md). A plain new field needs only `Rules.newData`.
- The screen gets only the keys of the state that changed (`shared/StateDelta`), so a client must not change a state table in place. A test that fires a made-up "state" marks it `whole`.
- Studio plays on its own store (`Config.Save.StudioStore`), never the live one: a Studio test once upgraded Nate's live save to a format the published game could not read.
- `session.data` is the stored table. Change it and the next autosave has it; never replace it.
- Refer to things by string id and keep ids you do not know. A new store name in `Config.Save.Store` starts every player over.

## Bags and stored toys

- Bag n of the 17 is level n-1 of the `bag` upgrade. Read capacity with `Rules.stat(data, economy, "bag")`, which follows the bag worn (`data.bag`, 0 = biggest). Never lower one: a save only knows how many bags were bought.
- The three special bags (`Bags.Special`, numbers from 101: VIP, members, the `unlimited_bag` pass) are lent, not saved: `Gear.lendBags` asks ten times a second and `Rules.lend` keeps it. VIP's and the members' hold a share more than the best bag bought. An endless bag has a room of 1e9, so read `state.endless` before showing a share or "of N", and `state.load` for a full load.
- `bagVoxels` collects crumbs (399.9999999): show `math.floor(n + 1e-6)`.
- `Bags.List` is for buying, `Bags.All` and `Bags.get(number)` for anything that may be worn.
- `data.stash` holds the toys waiting (up to `Rules.StashMax`), the same record as `data.pad`, and is the queue on the ceiling line, front first (`ToyPad.sendNext` moves one there): an empty pad takes `stash[1]` after `Config.Conveyor.Wait`, a new win joins the back. Picking one in ITEMS (`placeToy`) swaps it with the toy on the pad; there is no putting a toy away.
- Every toy has a number while its player is on (`ToyPad.number`), the same on the pad and in the queue. Clients ask by it, never by position: the queue moves by itself, and a late press moved the wrong toy.
- Move whole records, and change record and pad in one step, never across a wait, or a rejoin loses or doubles a toy.

## Gaps

- The simulation leaves out double hits and worker levels, and guesses frenzies. Walking times are guesses: time a fresh save and correct `WALK` and `HUMAN`.
- Not built: the Prize Drum spin (earned tokens only), pets, player levels and skills.
- Saving across two real servers has not been tried.
- Past Divine (`Economy.Beyond`) are toys, not machine levels: take a won toy's numbers from `Economy.toy(tier)`, never `Economy.ToyTiers[tier]`.
- Such a toy's rarity number is 8 to 15 and `data.tier` stops at 7: cap it at `#Economy.ToyTiers` before asking whether a machine is good enough. The rebirth vault did not, and would have kept it for good.

## Files

| File | Job |
|---|---|
| `src/shared/Starter.luau` | Pure: the hits of the free first toy and the first prize |
| `src/shared/Economy.luau` | Money, health, odds and timing windows: tune here |
| `src/shared/Config.luau` | Sizes, caps, feel and layout numbers |
| `src/shared/Rules.luau` | Pure: saved data, buying, selling, grading |
| `src/shared/Bags.luau` | The 17 bags for coins and the three special ones |
| `src/shared/Codex.luau` | Collection book: sets, rewards, what to aim for |
| `src/shared/Rarity.luau` | The seven machine rarities, the eight past Divine, and their colors |
| `src/server/init.server.luau` | Starts the server, collects the Features, runs the clock. Rarely needs an edit |
| `src/server/Sessions.luau` | Who is playing, the session's fields, `send` and `toast` |
| `src/server/Join.luau` | Arriving and leaving: save, room, session |
| `src/server/Snapshot.luau` | The state the screen draws from |
| `src/shared/StateDelta.luau` | Only what changed in that state is sent; the screen puts it back together |
| `src/server/Sales.luau` | What a sale pays: use `Sales.saleBonus` |
| `src/server/Buying.luau` | Shared by everything that costs coins |
| `src/server/Gear.luau` | Weapons in the backpack, the bag worn |
| `src/server/Features/Inventory.luau` | Messages: the bag worn, which toy is on the pad |
| `src/server/Features/Book.luau` | Messages: set rewards; machines found |
| `src/server/Save.luau` | Opens and closes a save: load, refuse, release |
| `src/server/Vendor/` | ProfileStore, unmodified. Replace whole, never edit |
| `src/server/BagView.luau` | The bag on a player's back, and what its bar says |
| `src/client/BagFills.luau` | Plays those bags: the bar running, what turns and pulses |
| `src/server/Tickets.luau` | The ticket timer, and a Core going into the bag |
| `src/shared/FunnelSteps.luau` | Pure: the analytics funnels and their steps ([funnels](../reference/funnels.md)) |
| `src/server/Funnels.luau` | Sends the funnel steps; how far each player got is saved |
| `src/server/Features/Funnels.luau` | Messages: PLAY pressed, what the shop screen is doing |
| `design/` | The pacing simulation, with its own copy of the numbers |
