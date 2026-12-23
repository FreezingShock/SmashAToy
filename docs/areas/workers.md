# Workers

Rolling, keeping and upgrading workers, and what they do in the Arcade. Other characters: [characters](characters.md).

**Read:** `src/shared/Workers.luau` (kinds, traits, stats), `src/shared/WorkerRoll.luau` (one ride's rules)

**Check:** `bash tools/test.sh roster chute_play crew crew_jobs workers`. Film a ride: `lune run tools/claw/film /tmp/ride.json chute`, then `tools/claw/render.mjs` ([previews](../guides/previews.md)).

## Rules

- Workers are real Roblox R6 rigs with catalog clothes and Roblox's own animations (Nate, twice). `WorkerRig` is the only builder; never draw one from our own parts, and never show Nate one that is not dressed.
- Worker tickets are found by playing and never sold for Robux. The odds are in the Chute's menu, and every ride ends with a worker.
- The server rolls one floor at a time (`WorkerChute`), so no client can look ahead. Leaving or skipping finishes the ride; there is no refund.
- The tenth ride in a row below Rare is sure to reach it, and the tenth Core without a ticket is sure to have one.
- Four work at once; the rest wait on the bench. Room for 20, up to 60 for coins.
- A stat is kind x level x stars x trait. Add an effect as a stat, so the card and hover card show it by themselves.
- A trait has an effect in `Workers.Traits` and a look, the `worker_<id>` particles in `src/shared/Effects.luau`.
- A weapon lent to a worker cannot be used by the player meanwhile (`WorkerJobs.lent`).
- A worker visibly acts within seconds (Nate: "the workers do nothing").

## Lessons

- Clothes arrive a moment after the body. Ask for them early (`ChuteGame.onDone` builds the winner once before the dive), and leave room for hats instead of measuring the model.
- Scaling a dressed body to 1 and back lost its head in Studio: scale the clothes to the body (`WorkerRig` does).
- In the reveal somebody who spins shows their back half the time: `Reveal` sways an actor and spins a toy.
- `Reveal` and `RevealCards.present` take any prize: pass an `actor` and `cards`. Do not copy them.
- The film draws workers undressed and without the pictures on the doors. Judge both in Studio.

## Files

| File | Job |
|---|---|
| `src/shared/Workers.luau` | Kinds, rarities, traits, stats, prices, the saved list and its migration |
| `src/shared/WorkerRoll.luau` | A ride's rules and exact odds |
| `src/shared/WorkerJobs.luau` | Jobs, and which weapon is lent to whom |
| `src/shared/WorkerLooks.luau` | Catalog clothes of each kind |
| `src/shared/ZoneLift.luau` | The small smash zones' claw, as timing |
| `src/server/WorkerChute.luau` | Runs a ride |
| `src/server/Features/Roster.luau` | Messages: ride, equip, train, lock, let go, more room |
| `src/server/Features/Workers.luau` | Messages: jobs and weapons |
| `src/server/Crew.luau` | What each worker does; publishes walk legs and actions |
| `src/server/WorkerFight.luau` | A worker's attacks |
| `src/server/StationWork.luau` | What a worker breaks in its small smash zone |
| `src/client/ChuteMenu.luau` | The machine's menu and odds |
| `src/client/ChuteGame.luau` | The ride: floors, wind, fan, dive |
| `src/client/ChuteHud.luau` | The ride's screen |
| `src/client/WorkerReveal.luau` | The cards of a new worker |
| `src/client/WorkerActor.luau` | A worker in the tower and the reveal |
| `src/client/WorkersWindow.luau` | WORKERS: the four at work, the bench, one worker's card |
| `src/client/WorkerCard.luau` | Portrait, stars and hover card, shared by the menus |
| `src/client/WorkerRig.luau` | Builds the R6 body and dresses it; `bare` for a shape |
| `src/client/WorkerAnim.luau` | Roblox's R6 animations |
| `src/client/WorkerAura.luau` | What a trait looks like |
| `src/client/WorkerView.luau` | Workers in the Arcade |
| `src/client/ZoneClaws.luau` | Draws the small zones' claws |
| `src/client/Messages/Workers.luau` | Server messages about workers in the Arcade |
