# Rebirth

Starting over for Stars, the tree of upgrades they buy, and the room under the smash zone where that happens.

**Read:** [design](../reference/design.md) for pacing; skill `change-save` before touching what is saved.

**Check:** `bash tools/test.sh rebirth rebirth_show rules saves run`, a film of the trip (`docs/guides/previews.md`), `python design/economy_sim.py --rebirths` after any number (minutes to each rebirth), `python3 tools/check_docs.py`.

## Rules

- Nothing paid for with Robux is ever lost, and nothing resets unless the player chooses to rebirth.
- `Rules.rebirth` is one step without a wait, so no save holds half of it. It asks `Prestige.ready`: the Divine machine and `Prestige.goal` coins earned this run.
- Goes: coins, bag, claw machine, weapons and levels, gear, worker levels (they stay hired). Stays: the book, stored toys, tickets, boosts, settings, `earned`, and what Robux paid for.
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

## The trip

- The console by the pad opens the REBIRTH window; its button asks twice. The server resets the save, then sends `below`; after a first rebirth SPEND STARS goes down without a reset.
- `client/Rebirth` runs one step at a time: open, shaft, fall, arrive, tree, leave, rise, home. A click hurries a step, never skips the server. Reduce Motion fades through black instead.
- The room (`Cosmos`) exists only on that player's screen, far from the map, and is built a few parts per frame during the dive. Nothing of it is on the server.
- Both light changes go through `RevealLight` (scene `space`) and `Atmosphere.hold`. Never write to `Lighting` here: leaving, dying and rejoining have to put back exactly what was there.
- While someone is below, `session.below` is set: the body waits anchored in its Arcade, `Rebirth.allows` turns away every other message, and the pad takes no new toy. Add a new way to act there only through `allows`.
- On the way up the room and the hatch meet at a cut. Both openings are the same size there and `BELOW` studs away, so the square of light does not jump. Keep them alike.

## Lessons

- A preview of the hole showed it filled: large floor slabs run under the pad. `Hatch` cuts every flat layer it finds, so a new floor under the pad needs nothing, but film the opening after moving the pad.
- Reflective dark materials show the sun in a black room. The walls are black neon, which takes no light at all.

- The simulation caught goals that grew far faster than income: the eighth run took five hours. Run it before believing a table of numbers.
- `Arcade.load` gives a private copy whose `Economy.Start` differs from the one `Rules` reads. A suite that compares the two uses `Mock.require`.

## Gaps

- Glow, fog and frame rate are judged from previews only; Studio has not seen the trip.
- The trip has sounds borrowed from the claw and the upgrade show, none of its own.
- The simulation plays the upgrades that change sales, damage, the first machine, its price and kept weapons; the others are left out.

## Files

| File | Job |
|---|---|
| `src/shared/Prestige.luau` | Pure: goals, Stars, the tree |
| `src/server/Features/Rebirth.luau` | Messages: rebirth, going down, buying an upgrade, coming back |
| `src/server/RebirthStand.luau` | The console by the pad |
| `src/client/Messages/Rebirth.luau` | What the screen does with the server's answers |
| `src/client/Rebirth.luau` | The trip, step by step |
| `src/client/Hatch.luau` | The pad splitting open, the shaft under it |
| `src/client/Cosmos.luau` | The space room: galaxy, towers, toys, stars, its camera |
| `src/client/RebirthTree.luau` | The upgrade tree over the room |
| `src/client/RebirthCard.luau` | "REBIRTH 3" and what it paid |
| `src/client/RebirthWindow.luau` | The console's window |
| `tests/rebirth_show.luau` | The whole trip, also skipped, dying and leaving halfway |
| `tools/ui-preview/cosmos.luau`, `tools/ui-preview/rebirth.luau`, `tools/ui-preview/sky.luau` | Previews: the room, the trip, their lamps |
| `src/server/Refit.luau` | Puts the room, tools and crew in step with a save that changed at once |
