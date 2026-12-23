# Rebirth

Starting over for Stars, the tree of upgrades they buy, and the room under the smash zone where that happens.

**Read:** [design](../reference/design.md) for pacing; skill `change-save` before touching what is saved.

**Check:** `bash tools/test.sh rebirth rebirth_show rebirth_ends rebirth_camera rules saves run`, a film of the trip (`docs/guides/previews.md`), `python design/economy_sim.py --rebirths` after any number (minutes to each rebirth), `python3 tools/check_docs.py`.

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

## The trip

- The console by the pad opens the REBIRTH window; its button asks twice (`rebirthAsk`, then `rebirth`). The server wants both, from someone at the console, then resets the save, then sends `below`; after a first rebirth SPEND STARS goes down without a reset.
- `client/Rebirth` runs one step at a time: open, shaft, fall, arrive, tree, leave, rise, home. A click hurries a step, never skips the server. Reduce Motion fades through black instead.
- The room (`Cosmos`) exists only on that player's screen, far from the map, and is built a few parts per frame during the dive, like the hatch before it (`Rebirth.Share`) and the second hatch before the way out. `Refit.later` puts the Arcade back to its start once the player cannot see it, one part of the room at a time: all at once was a freeze of 100 ms in the middle of the fall. Nothing of it is on the server.
- Both light changes go through `RevealLight` (scene `space`, with Lighting's own black fog) and `Atmosphere.hold`. Never write to `Lighting` here: leaving, dying and rejoining have to put back exactly what was there.
- While someone is below, `session.below` is set: the body waits anchored in its Arcade, `Rebirth.allows` turns away every other message, and the pad takes no new toy. Add a new way to act there only through `allows`.
- The camera is one move. Every step gives `aim` a target, and `Glide` carries the old speed and turn into it, so a new step never jerks. `tests/rebirth_camera.luau` measures each frame.
- The place changes twice, unseen: in the dark shaft, whose walls travel on into the room, and on the way up, where both openings are the same size and `BELOW` studs away. A step that ends returns at once, so the next one draws the same frame.
- Sounds go through `RebirthSound` by the name of the moment. It plays the moment's own sound once that has loaded, and a borrowed one until then.
- `Rebirth.music` tells `Music.update` to be quiet during the dive and to play the galaxy's song below. `step.leave` starts the ascension piece with the hatch; it is cut to the camera, so a skip ends it, and a changed time (`LEAVE`, `RISE`, the rebuild, the slam) means new `CUES` in `tools/music/rebirth.py`.

## Lessons

- A preview of the hole showed it filled: large floor slabs run under the pad. `Hatch` cuts every flat layer it finds, and `tests/rebirth_show.luau` fails when something covers the hole. Film the opening after changing the pad.
- Reflective dark materials show the sun in a black room. The walls are black neon, which takes no light at all.
- Studio showed what previews had not: an `Atmosphere` mixes daylight into black fog, text stops growing at 100 (scale it with a `UIScale`), and neon glows about twice as strongly. The goal trail and the camera of a new body need switching by hand.
- Stills hid a blank second in the film: the title shrank from nothing. Look at every join frame by frame, and give a `UIScale` its starting `Scale`.
- Look at who else works at the moment of a slow frame: the longest one of the fall was the server changing the Arcade upstairs, not the room being built.
- The simulation caught goals that grew far faster than income: the eighth run took five hours. Run it before believing a table of numbers.
- `Arcade.load` gives a private copy whose `Economy.Start` differs from the one `Rules` reads. A suite that compares the two uses `Mock.require`.

## Gaps

- Studio saw the whole trip on 2026-12-23. Not since: the Arcade starting over a part at a time, and the music. Never seen: a second player's view, Reduce Motion. In Studio the output names every frame of the trip over 50 ms.
- Live servers have no music here until its files are uploaded ([music](../reference/music.md)).
- The simulation plays the upgrades that change sales, damage, the first machine, its price and kept weapons; the others are left out.

## Files

| File | Job |
|---|---|
| `src/shared/Prestige.luau` | Pure: goals, Stars, the tree |
| `src/server/Features/Rebirth.luau` | Messages: rebirth, going down, buying an upgrade, coming back |
| `src/server/RebirthStand.luau` | The console by the pad |
| `src/client/Messages/Rebirth.luau` | What the screen does with the server's answers |
| `src/client/Rebirth.luau` | The trip, step by step |
| `src/client/Glide.luau` | Camera hand-over from one move to the next |
| `src/client/RebirthSound.luau` | Which sound each moment plays |
| `src/client/RebirthTitle.luau` | The big letters with the gradient |
| `src/client/Hatch.luau` | The pad splitting open, the shaft under it |
| `src/client/Cosmos.luau` | The space room: galaxy, towers, toys, stars, its camera |
| `src/client/RebirthTree.luau` | The upgrade tree over the room |
| `src/client/RebirthCard.luau` | "REBIRTH 3" and what it paid |
| `src/client/RebirthWindow.luau` | The console's window |
| `tests/rebirth_show.luau`, `rebirth_ends.luau`, `trip.luau` | The whole trip, also skipped; every early end; what both share |
| `tests/rebirth_camera.luau` | That the camera never jerks |
| `tools/ui-preview/cosmos.luau`, `tools/ui-preview/rebirth.luau`, `tools/ui-preview/sky.luau` | Previews: the room, the trip, their lamps |
| `src/server/Refit.luau` | Puts the room, tools and crew in step with a save that changed at once |
