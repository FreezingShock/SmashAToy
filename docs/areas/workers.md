# Workers

Rolling, keeping and upgrading workers, and what they do in the Arcade. Other characters: [characters](characters.md).

**Read:** `src/shared/Workers.luau` (kinds, traits, stats), `src/shared/WorkerRoll.luau` (one ride's rules)

**Check:** `bash tools/test.sh roster chute_play crew crew_jobs crew_yield workers away`. Film a ride: `lune run tools/claw/film /tmp/ride.json chute`, then `tools/claw/render.mjs` ([previews](../guides/previews.md)).

## Rules

- Workers are real Roblox R6 rigs with catalog clothes and Roblox's own animations (Nate, twice). `shared/AvatarRig` is the only builder (`WorkerRig` calls it); never draw one from our own parts, and never show Nate one that is not dressed.
- Worker tickets are found by playing and never sold for Robux. The odds are in the Chute's menu, and every ride ends with a worker.
- The server rolls one floor at a time (`WorkerChute`), so no client sees ahead. Leaving or skipping finishes the ride; there is no refund.
- The tenth ride in a row below Rare is sure to reach it, and the tenth Core without a ticket is sure to have one.
- Four work at once; the rest wait on the bench. Room for 20, up to 60 for coins.
- A ride takes about 6 seconds, fan included; a click, tap or A skips it (Nate). Commoner workers reveal quicker (`PACE` in `ChuteGame`). Whatever a door gives floats up to its label in the row at the top middle, and only then counts there. A door has the color of its label.
- A stat is kind x level x stars x trait. Add an effect as a stat, so the card and hover card show it by themselves.
- A ride takes about 6 seconds and a click, tap or A skips it (Nate). The reveal is quicker the more common the worker (`PACE` in `ChuteGame`). Whatever a door gives floats up to its label in the row at the top middle, and only then counts there. Door and label share a color.
- A stat is kind x level x stars x trait. Add an effect as a stat and both cards show it.
- A trait has an effect in `Workers.Traits` and a look, the `worker_<id>` particles in `src/shared/Effects.luau`.
- A weapon lent to a worker cannot be used by the player meanwhile.
- Clothes come from Roblox's own catalog items only (creator 1), worn through a `HumanoidDescription`, never uploaded or sold. The ids live in `WorkerLooks`; `WorkerLooks.assets()` lists them all. Scripts inside an item are removed.
- Workers fight with the player's code: `Combos`, `Attack`, `Ghost` and `Impact`. Change a weapon there and they follow. Their hits never touch the player's camera or screen, use a small number pool of their own, and sound quieter.
- The server decides every hit, coin and win. It sends walk legs, actions and one message a swing to those within `Config.Workers.Tell` studs.
- A zone's toy pays coins, not loose parts: `Config.Workers.Pay` of a minute's income at the player's rarity. `tests/crew.luau` checks a level 1 crew against playing by hand.
- A worker's go rolls the player's [dice](dice.md); a rare one shows over it.
- One worker at a time runs a machine, only on tickets, capsules or fuses the player has, never coins, and leaves at once, mid-go, when the player sits down at any machine. The ticket is only used when a go ends, so a stopped one costs nothing. No names over workers meanwhile.
- Time away is paid in full, at the crew's zone rate, for the first 2 hours (Nate, over a whole night, which skipped rarities). `WorkerPay` sums it, `Away` pays it once. Claude's choice: it counts toward no rebirth or shop deal.
- A worker off the screen is moved now and then and its fight is not posed (`Attack.watched`). Weapon pieces and accessories cast no shadow.
- A worker acts in seconds.
- No pop-up for a worker's sale or win (Nate): see `WorkerNews`.
- Workers visibly act within seconds (Nate).
- One worker at a time runs a machine, only on tickets, capsules or fuses the player has, never coins, and leaves at once, mid-go, when the player sits down at any machine. The ticket is only used when a go ends, so a stopped one costs nothing. Names over workers are off meanwhile.
- Time away is paid in full, at the rate the crew makes in its zones, for the first 2 hours (Nate chose this over a whole night). `WorkerPay` is the one sum for it, `Away` pays it once. Claude's choice: those coins count toward no rebirth and no shop deal.
- WELCOME BACK pays them on COLLECT.
- A worker off the screen is moved now and then and its fight is not posed (`Attack.watched`). Weapon pieces and accessories cast no shadow.

## Lessons

- Clothes arrive a moment after the body. Ask for them early (`ChuteGame.onDone` builds the winner once before the dive), and leave room for hats instead of measuring the model.
- Scale the clothes to the body, never the dressed body and back: that lost its head in Studio.
- In the reveal somebody who spins shows their back half the time: `Reveal` sways an actor and spins a toy.
- `Reveal` and `RevealCards.present` take any prize (`actor`, `cards`); do not copy them.
- The film draws workers undressed, doors bare: judge both in Studio.

- `Reveal` and `RevealCards.present` take any prize: pass an `actor` and `cards`. Do not copy them.
- The film draws workers undressed and without the pictures on the doors. Judge both in Studio.
- Hair made for R15 (Roblox's own from about 2020 on, ids in the billions) loads without an error and does not show on an R6 head. Use the older items, and look at every new one in Studio.
- A model that waits in ReplicatedStorage for clients to copy needs `Weld`s with their offset written in. With `WeldConstraint`s the lent weapons stayed under the floor and workers swung empty hands (`ToolView.new(info, tier, true)`).
- A hat that hides the face makes a worker read as a prop. Cover it only when the mask is the character (robot, knight, ninja).
- `CreateHumanoidModelFromDescriptionAsync` yields and can fail: show the bare body at once, dress it when the clothes arrive (`Dressed`).
- Back-wall station props clear x -33.5 to 21.5 at every level (`tests/decor.luau`).

## Files

| File | Job |
|---|---|
| `src/shared/Workers.luau` | Kinds, rarities, traits, stats, prices, the saved list and its migration |
| `src/shared/WorkerRoll.luau` | A ride's rules and exact odds |
| `src/shared/WorkerJobs.luau` | Jobs, and which weapon is lent to whom |
| `src/shared/WorkerLooks.luau` | Catalog clothes of each kind |
| `src/shared/WorkerPay.luau` | How hard and how often a worker hits, and what a crew makes while the player is away |
| `src/shared/ZoneLift.luau` | The small smash zones' claw, as timing |
| `src/server/WorkerChute.luau` | Runs a ride |
| `src/server/Features/Roster.luau` | Messages: ride, equip, train, lock, let go, more room |
| `src/server/Features/Workers.luau` | Messages: jobs and weapons |
| `src/server/Crew.luau` | What each worker does; publishes walk legs and actions |
| `src/server/Away.luau` | Greets a returner; pays the time away once |
| `src/server/WorkerFight.luau` | A worker's attacks |
| `src/server/StationWork.luau` | What a worker breaks in its small smash zone |
| `src/client/ChuteMenu.luau` | The machine's menu and odds |
| `src/client/OddsList.luau` | Its list of chances |
| `src/client/ChuteGame.luau` | The ride: floors, wind, fan, dive |
| `src/client/ChuteHud.luau` | The ride's screen |
| `src/client/WorkerReveal.luau` | The cards of a new worker |
| `src/client/WorkerActor.luau` | A worker in the tower and the reveal |
| `src/client/WorkersWindow.luau` | WORKERS: the four at work, the bench, one worker's card |
| `src/client/WorkerCard.luau` | Portrait, stars and hover card, shared by the menus |
| `src/client/WorkerRig.luau` | A worker's kind and look on `AvatarRig`; `bare` for a shape |
| `src/client/WorkerAnim.luau` | Roblox's R6 animations |
| `src/client/WorkerAura.luau` | What a trait looks like |
| `src/client/WorkerView.luau` | Workers in the Arcade |
| `src/client/WorkerNews.luau` | Coins or toy flying to the counter or ITEMS |
| `src/client/ZoneClaws.luau` | Draws the small zones' claws |
| `src/client/AwayWindow.luau` | The WELCOME BACK card |
| `src/client/Messages/Away.luau` | Queues it on joining |
| `src/shared/Welcome.luau` | Pure: who gets it, what is new |
| `src/server/Features/Welcome.luau` | Its two messages |
| `src/client/Messages/Workers.luau` | Server messages about workers in the Arcade |
