# Rebirth

Starting over for Stars, the tree of upgrades they buy, and the room under the smash zone where that happens.

**Read:** [design](../reference/design.md) for pacing; skill `change-save` before touching what is saved.

**Check:** `bash tools/test.sh rebirth rules saves run`, `python design/economy_sim.py --rebirths` after any number (minutes to each rebirth), `python3 tools/check_docs.py`.

## Rules

- Nothing paid for with Robux is ever lost, and nothing resets unless the player chooses to rebirth.
- `Rules.rebirth` is one step without a wait, so no save holds half of it. It asks `Prestige.ready`: the Divine machine and `Prestige.goal` coins earned this run.
- Goes: coins, bag, all three toy machines (the cannon is covered again), weapons and levels, gear, worker levels (they stay hired). Stays: the book, stored toys, tickets, capsules, fuses, boosts, settings, `earned`, and what Robux paid for.
- A new thing saved with the player is kept by default. If a rebirth should take it, add it to `Rules.rebirth` and to `tests/rebirth.luau`.

## Saved fields

- `rebirths`, `stars`, `tree`: how often, what is left to spend, upgrades owned by id.
- `run`: coins earned by playing since the last rebirth; only `Rules.earn` adds to it. A save from before starts at `earned`.
- `kept`: weapons that came through `Rules.give`; the server adds those of older purchases.
- `paidCoins`: how many of `coins` were bought. Earned ones are spent first.
- `vault`: toys rarer than this run's machine. `ToyPad.feed` puts them back in line once the machine can play for them.

## The tree

- `Prestige.Tree` has 25 upgrades, each with its own `perk`. The game asks `Prestige.perk(data, "name")`, which is 0 until it is owned; the screen can ask the same of its `state`.
- Gear numbers change inside `Rules.stat` (through `Rules.lifted`), so ask that and never `Economy.Upgrades` for what a player has.
- `tests/rebirth.luau` fails for a perk nobody reads. A new upgrade: a row, the place that reads it, a test.
- Rebirths and Big Bang add up in `Prestige.sales`, inside `Sales.saleBonus`.

## Lessons

- The simulation caught goals that grew far faster than income: the eighth run took five hours. Run it before believing a table of numbers.
- `Arcade.load` gives a private copy whose `Economy.Start` differs from the one `Rules` reads. A suite that compares the two uses `Mock.require`.

## Gaps

- The way in and the room are not in the game yet: the server answers `rebirth` and `star`, and no button sends them yet.
- The simulation plays the upgrades that change sales, damage, the first machine, its price and kept weapons; the others are left out.

## Files

| File | Job |
|---|---|
| `src/shared/Prestige.luau` | Pure: goals, Stars, the tree |
| `src/server/Features/Rebirth.luau` | Messages: rebirth, and buying an upgrade |
| `src/client/Messages/Rebirth.luau` | What the screen does with the server's answers |
| `src/server/Refit.luau` | Puts the room, tools and crew in step with a save that changed at once |
