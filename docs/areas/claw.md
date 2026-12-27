# Claw machine

Playing the claw, the prize reveal, the odds and upgrading at the machine.

**Read:** [design](../reference/design.md#claw), [traits](../reference/traits.md) for rolls. How the machines are built is the [models](models.md) card.

**Check:** `bash tools/test.sh claw claw_held first_hand_over landing claw_machines drop_upgrade cannon_upgrade delivery traits run pool win_facts`. Then [film it](../guides/previews.md#claw).

## Rules

- First play ever (Nate): the lit toy is won (`Drift.steady`); GRAB!, hand; no odds, clock, skip. All after GRAB is every player's.
- Every chance is shown before a play is paid for, from `Odds.luau`. The Robux shop depends on it.
- One pool per machine (Nate): every level drops all seven rarities (`Pool.luau`). A Divine is 1 in 10,000,000 at Common I, 1 in 100 at Divine I.
- A reveal counts up "1 in N", that toy's chance, while its cards slide in row by row (Nate): Smash Value, Core Value and the set always, "Your best" only when true (`RevealCards.specs`).
- Who cannot pay gets a free Common I play.
- A paid play is charged at GRAB, after every toy's chance shows at its feet (`Claw.call`); BACK or time out buys nothing.
- No steering (Nate): the player picks a toy, a light decides. The pick wins 40% with the first dice, 60% with the best (Nate); the light walks from it to neighbors only (Nate, `Claw.wander`), so near toys are likelier.
- After GRAB nothing needs a press, and every beat is seen (Nate): light, claw, dice into the toy, the reveal, the hole. One press hurries them, a second goes to the reveal.
- One reveal for every play (Nate): held out before the claw after the last die, like the chamber's, with three cards (`ClawReveal`). The toy has the middle, name and labels over it; dice notes (`DiceNotes`), counter and cards keep to the sides (Nate). The hole is just the way out. The chamber (`Reveal`) serves the other machines and workers.
- A die's size or trait shows on the held toy as it lands (Nate, `ClawHeld`).
- Phone: drag anywhere to pick (Nate).
- Then the [dice](dice.md) roll.

## Lessons

- A ticket is a fee of 0; `tests/arcade` suites turn tickets off.
- Play at the machine, upgrade at the stand beside it (Nate). A stand keeps `ToyMachines.Gap` from its machine; the space to the next machine takes 4.4 studs at most.
- The guide's arrow hangs before the machine for a play (`PLAY_ARROW` in `Guide`), over the stand for an upgrade.
- What pays goes into the machine first (Nate): `Insert` is the first phase of all three games, after payment, within the server's clock. Keep the opening free (`tests/insert`). A press on PLAY makes the floating one hop at once (`Plays.press`): the server takes a moment.
- `BeltQueue.hold(true)` hides the won toy, which waits for `seen` (`session.unseen`): every way out calls `Delivery.stop`.
- A win goes up its chute only when the pad is taken; an empty pad gets it from the claw (Nate).
- The camera cuts once, then stands (Nate: moving ones sicken), except up a chute.
- PLAY starts a free or ticket play, else opens ODDS (`Hud.playMachine`).
- ODDS has three pages (Nate): RARITIES, TRAITS, DICE. Every number has a hover card.
- Set phase "done" before `Reveal.show`: a press mid-count starts a second one.

## Gaps

- The pit is not saved.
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
| `src/client/UpgradeStand.luau` | Its arrow and landing |
| `src/client/Insert.luau` | What pays going into its machine, before the game |
| `src/shared/Models/Intake.luau` | Where each opening is, how the thing goes in, the camera |
| `src/shared/ToyMachines.luau` | The three machines: names, stands, what pays, the next step |
| `src/shared/Models/UpgradeStandModels.luau` | The stands' models, in the machine's look and stage |
| `src/shared/Models/TicketModels.luau` | The four tickets on the podium of ITEMS |
| `src/client/Messages/Tickets.luau` | The server message for a ticket a Core dropped |
| `src/server/ClawGame.luau` | Server side: stock, fee, grab, grade, win |
| `src/server/ClawUpgrade.luau` | The claw's steps: one, a skip, or all you can pay for |
| `src/client/UpgradeCard.luau` | The [card](../reference/upgrades-window.md#the-card-you-walk-up-to) beside a machine or gear stand that upgrades it |
| `src/client/UpgradeResult.luau` | The window after a new rarity: before and after |
| `src/shared/Claw.luau` | Pure: what is in the pit, where the light stops and its way there |
| `src/shared/Odds.luau` | Pure: exact percentages for every toy, trait and size |
| `src/shared/Pool.luau` | Pure: rarity odds, a toy's chance, price, pay, Lucky Play |
| `src/client/ClawGame.luau` | The claw as played: pick, light, slam, dice, drop, camera |
| `src/client/ClawHud.luau` | Its screen: clock, GRAB, BACK, keys, titles |
| `src/client/ClawPick.luau` | The pick's panel, medals, thumb stick |
| `src/client/ClawTally.luau` | The climbing price, with the labels the dice gave |
| `src/client/ClawHeld.luau` | The toy in the claw's hand: grip, and what a die changes |
| `src/client/ClawReveal.luau` | The reveal in the claw's hand |
| `src/client/ClawStage.luau` | The backdrop of the held toy and its reveal |
| `src/client/ClawMenu.luau` | The claw's ODDS window |
| `src/client/OddsWindow.luau` | Every ODDS window |
| `src/client/MachineShow.luau` | Your machine, in it |
| `src/client/ClawPath.luau` | SEE EVERY STEP: path and rules |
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
| `src/client/Pace.luau` | Whether the device is slow |
| `tools/claw/` | Films a claw game from the real client; `times` times its stages |
