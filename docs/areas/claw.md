# Claw machine

Playing the claw, the prize reveal, the odds and upgrading at the machine.

**Read:** [design](../reference/design.md#claw), [traits](../reference/traits.md) for rolls. How the machines are built is the [models](models.md) card.

**Check:** `bash tools/test.sh claw first_hand_over landing claw_machines drop_upgrade cannon_upgrade delivery traits run pool win_facts`. Then [film it](../guides/previews.md#claw).

## Rules

- First play ever (Nate): the lit toy is won (`Drift.steady`); simple card, dice; no odds, clock, BACK, skip; ends at the pad.
- Nate loves the new machines: keep the look and feel; fix bugs and speed.
- A player's first play ever shows the lit toy, GRAB! and a tapping hand: no odds, clock or BACK, and the server waits two minutes (Nate).
- Nate loves the machines: keep their look and feel.
- Every chance is shown before a play is paid for, from `Odds.luau`. The Robux shop depends on it.
- One pool per machine (Nate): every level drops all seven rarities (`Pool.luau`). A Divine is 1 in 10,000,000 at Common I, 1 in 100 at Divine I.
- The reveal counts up "1 in N", that toy's chance, while its cards slide in row by row (Nate).
- Side cards (Nate): Smash Value, Core Value and the set always, "Your best" only when true, a Common fewer (`RevealCards.specs`).
- Plays are at the player's own machine, or a free Common I one for someone who cannot pay.
- A paid play is charged at GRAB, after every toy's chance shows (`Landing`); BACK or time out buys nothing.
- No steering (Nate): the player picks a toy and the claw goes there. Over a gap it takes the nearest (`Claw.settle`); no die leaves it over the shaft (`Claw.offHole`).
- While picking, a toy's trait is on its chance plate, not its own sign: they overlapped. The plate's rim is its rarity.
- Then the [dice](dice.md) roll.

## Lessons

- A ticket is a fee of 0; `tests/arcade` suites turn tickets off.
- Play at the machine, upgrade at the small stand beside it (Nate), all three alike. A stand keeps `ToyMachines.Gap` from its machine; the space to the next machine takes 4.4 studs at most.
- The guide's arrow hangs before the machine for a play (`PLAY_ARROW` in `Guide`; machines reach the ceiling), over the stand for an upgrade.
- What pays goes into the machine first (Nate): `Insert` is the first phase of all three games, after payment, within the server's clock. Keep the opening free (`tests/insert`). A press on PLAY makes the floating one hop at once (`Plays.press`), since the server takes a moment; that same model then goes in, with the camera on it.
- Players pick the best visible roll: balance for that, not the average.
- A full pit cost 20% speed: two plain toys swap after a win.
- The server drops messages under 0.08 s apart: tests step between settings.
- `BeltQueue.hold(true)` hides the won toy: every way out calls `Delivery.stop`.
- The claw game ends at the grade: the won toy waits for `seen` (`session.unseen`, `Delivery.spent`).
- A win goes up its chute only when the pad is taken; an empty pad gets it from the claw (Nate).
- The camera cuts once, then stands (Nate: moving ones sicken), except up a chute.
- With the Toy Line built a win goes to the line, never straight to the pad.
- Take a quiet screen to a step (`onDrift`, `onRolls`).
- PLAY starts a free or ticket play, else opens ODDS (`Hud.playMachine`): a paid play needs its chances first.
- ODDS has three pages (Nate): RARITIES (all first, adding up to 100%), TRAITS with sizes, DICE.
- Set phase "done" before `Reveal.show`: a press mid-count starts a second one.

## Gaps

- The pit is not saved. Only the owner sees the toys.
- `Economy.Qte` is not tuned with real players.

## Files

| File | Job |
|---|---|
| `src/client/Messages/Claw.luau` | Server messages: the claw game and its upgrade |
| `src/server/Features/Claw.luau` | Messages: play, drop, skip; joins the claw to pad and queue |
| `src/client/Tickets.luau` | The column of counts under the bag: claw tickets, and the Core chips |
| `src/server/PlayPrompts.luau` | PLAY and ODDS at each machine, and what a play costs |
| `src/client/Plays.luau` | The ticket, coin, capsule or fuse floating at its opening, which `Insert` borrows |
| `src/server/UpgradeStand.luau` | The stand beside each machine: its prompt, the next step and its price |
| `src/client/UpgradeStand.luau` | Its arrow, and its landing after an upgrade |
| `src/client/Insert.luau` | What pays going into its machine, before the game |
| `src/shared/Models/Intake.luau` | Where each opening is, how the thing goes in, the camera |
| `src/shared/ToyMachines.luau` | The three machines: names, stands, what pays, the next step |
| `src/shared/Models/UpgradeStandModels.luau` | The stands' models, in the machine's look and stage |
| `src/shared/Models/TicketModels.luau` | The four tickets on the podium of ITEMS |
| `src/client/Messages/Tickets.luau` | The server message for a ticket a Core dropped |
| `src/server/ClawGame.luau` | Server side: stock, fee, grab, grade, win |
| `src/server/ClawUpgrade.luau` | The claw's steps: one, a skip, or all you can pay for |
| `src/client/UpgradeCard.luau` | The [card](../reference/upgrades-window.md#the-card-you-walk-up-to) beside a machine or gear stand that upgrades it |
| `src/client/UpgradeResult.luau` | The window after a new rarity: before, arrow, after, and the numbers that changed |
| `src/shared/Claw.luau` | Pure: what is in the pit, stepping between toys, the trip, the grade |
| `src/shared/Odds.luau` | Pure: exact percentages for every toy, trait and size |
| `src/shared/Pool.luau` | Pure: rarity odds, a toy's chance, price, pay, Lucky Play |
| `src/client/ClawGame.luau` | The claw as played: the pick, the trip, camera, lift, fall |
| `src/client/ClawHud.luau` | Its screen: clock, GRAB, BACK, keys, titles |
| `src/client/ClawCard.luau` | The picked toy's card at the left |
| `src/client/ClawOdds.luau` | The dice panel, the plate over every toy, the star specials |
| `src/client/ClawMenu.luau` | The claw's ODDS window |
| `src/client/OddsWindow.luau` | The ODDS window of all three machines |
| `src/client/ClawPath.luau` | SEE EVERY STEP: the whole path, and each machine's rules |
| `src/client/Reveal.luau` | The reveal scene |
| `src/client/ContinuePanel.luau` | "To continue" at the bottom of every reveal |
| `src/client/Delivery.luau` | A won toy's trip from the reveal to the pad or line |
| `src/shared/Delivery.luau` | Pure: which wins get the whole trip, and the wall hiding the cut |
| `src/client/RevealCards.luau` | Its name ribbon and side cards |
| `src/shared/WinFacts.luau` | Pure: what they say |
| `src/client/RevealLight.luau` | Its own lighting, put back on close |
| `src/client/ClawUpgrade.luau` | The upgrade's parts and camera; `Morph` animates ([effects](effects.md)) |
| `src/client/ClawIdle.luau` | Moving parts and lights of machines nearby |
| `src/client/Machine.luau` | Finds a room's machine on the client, and says when all of it has loaded |
| `src/client/Motion.luau` | Easing for the claw's scenes |
| `src/client/Pace.luau` | Whether the device is slow, so effects go easy |
| `tools/claw/` | Films a whole claw game from the real client |
