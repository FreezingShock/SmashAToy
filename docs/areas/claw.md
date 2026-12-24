# Claw machine

Playing the claw, the cards that move it, the prize reveal, the odds and upgrading at the machine.

**Read:** [design](../reference/design.md#claw), [traits](../reference/traits.md) for rolls. How the machines are built is the [models](models.md) card.

**Check:** `bash tools/test.sh claw landing claw_machines drop_upgrade cannon_upgrade delivery traits run pool`. Then film it and look: [previews](../guides/previews.md#claw).
**Check:** `bash tools/test.sh claw claw_machines drop_upgrade cannon_upgrade delivery traits run pool win_facts`. Then film it and look: [previews](../guides/previews.md#claw).

## Rules

- Nate played the new machines and arrows and called them "absolutely amazing". Keep their design and feel; fix bugs and speed.
- Every chance is shown before a play is paid for, and the numbers come from `Odds.luau`. The Robux shop depends on it.
- One pool per machine (Nate): all seven rarities drop at every level (`Pool.luau`). A Divine is 1 in 10,000,000 at Common I, 1 in 100 at Divine I (Nate).
- The reveal counts up "1 in N", that exact toy's chance, while its cards slide in row by row (Nate).
- Side cards (Nate): Smash Value, Core Value and the set always, "Your best" only when true, a Common fewer (`RevealCards.specs`).
- Plays are at the player's own machine, or a free Common I one for someone who cannot pay.
- A paid play is charged at GRAB, after every toy's chance shows (`Landing`); BACK or time out buys nothing.
- No steering: the player picks a toy (one tap; keys or a gamepad step) and the claw goes there (Nate). Over a gap it takes the nearest toy (`Claw.settle`); no card leaves it over the shaft (`Claw.offHole`).
- Then five cards roll and move the claw or the toys (Nate). A press only skips, from the second play on.
- What the claw touches is always won, and over a gap it slides to the nearest toy (`Claw.catch`). Only over the shaft is there nothing. It starts over the toys (Nate).
- After the drop there is nothing to time: five cards roll and move the claw or the toys (Nate). A press only skips.
- The cards sit in one centred row along the bottom (Nate). The claw hangs in the top middle: put nothing there.

## Lessons

- Only a free play may skip PRIZES: a paid one goes through it, where ODDS is.
- A ticket is a fee of 0 (`Rules.playFee`). Suites on `tests/arcade` turn tickets off.
- Studio bloom multiplies glow: stacked glows bleached a Galaxy toy.
- The guide's arrow hangs over the ticket stand (`PlayStandModels.High`).
- Every toy machine is played from the stand beside it (Nate). Range checks, guide and tests use the part its prompt sits on.
- What pays goes into the machine first (Nate): `Insert` is the first phase of all three games, after the payment, within the server's clock. Keep the opening free on a new look (`tests/insert`).
- Moving things stay behind or below a prize.
- Balance for the best toy on the shelf, not the average: players pick it.
- A pit that keeps its toys made the game 20% longer: two plain toys swap after each win.
- Cards are random: a test sets the deck (`Economy.Drift.deck`) for the card it needs and puts it back.
- A card can move every toy: the client uses the server's `Drift.scramble`.
- The server drops messages under 0.08 s apart: a test that changes a setting then sends another must step first.
- `BeltQueue.hold(true)` hides the won toy until `Delivery` brings it: every way out of the game must call `Delivery.stop`.
- The claw game ends at the grade, before the reveal closes: what touches the won toy waits for `seen` (`session.unseen`, `Delivery.spent`).
- The camera cuts once, then stands still (Nate: moving ones sicken).
- A screen that went quiet is brought to a later step, never ignores it.
- Upgrading is at the machine (Nate): the stand plays, the machine upgrades. `UpgradeCard` draws the machines (`ClawPath.Machines`) and the gear stands: [the card](../reference/upgrades-window.md#the-card-you-walk-up-to).
- The server times the cards from the pick plus `Claw.travel`. A test or film that presses waits `SkipAfter` first.
- Studio bloom multiplies glow: fill, light and white neon together bleached a Galaxy toy.
- The guide's arrow hangs over the ticket stand, never before it (`PlayStandModels.High`).
- Every toy machine is played from the stand beside it (Nate), with its tickets, capsules or fuses piled up for the owner only; without a ticket the claw's shows the coins. Code uses the part its prompt sits on.
- What pays goes into the machine first (Nate): `Insert` is the first phase of all three games, after the payment, within the server's clock. Keep the opening free on a new look (`tests/insert`).
- Players pick the best visible roll: balance for that, not the average.
- A pit that keeps its toys made the game 20% longer: two plain toys swap after each win.
- Cards are random: a test sets the deck (`Economy.Drift.deck`) for the card it needs and puts it back.
- A card can move every toy: the client turns its own list with `Drift.scramble`, the server's rule.
- The server drops messages under 0.08 s apart: a test that changes a setting then sends another must step first.
- `BeltQueue.hold(true)` hides the won toy until `Delivery` brings it: every way out of the game must call `Delivery.stop`.
- The claw game ends at the grade, before the reveal closes: what touches the won toy waits for `seen` (`session.unseen`, `Delivery.spent`).
- The camera cuts once, then stands still (Nate: moving cameras are sickening).
- Bring a screen that went quiet to a later step (`onDrift`, `DropGame.onRolls`).
- Upgrading is at the machine (Nate): the stand plays, the machine upgrades. `UpgradeCard` draws the machines (`ClawPath.Machines`) and the gear stands: [the card](../reference/upgrades-window.md#the-card-you-walk-up-to).
- Set phase "done" before `Reveal.show`, or a press mid-count starts a second one.

## Gaps

- The pit is not saved: rejoining refills it with new rolls. Only the room's owner sees the toys.
- `Economy.Drift` and `Economy.Qte` are not tuned with real players.

## Files

| File | Job |
|---|---|
| `src/client/Messages/Claw.luau` | Server messages: the claw game and its upgrade |
| `src/server/Features/Claw.luau` | Messages: play, drop, skip; joins the claw to pad and queue |
| `src/client/Tickets.luau` | The claw ticket counter and the Core chips under the bag count |
| `src/server/PlayStand.luau` | The stand beside each machine, its play prompt and the price on it |
| `src/client/PlayStand.luau` | The pile on it, and the big one that `Insert` borrows |
| `src/client/Insert.luau` | What pays going into its machine, before the game |
| `src/shared/Models/Intake.luau` | Where each opening is, how the thing goes in, the camera |
| `src/shared/PlayStands.luau` | The three stands: names, machines, prompts |
| `src/shared/Models/PlayStandModels.luau` | Their models, one shape a machine, in its rarity's look |
| `src/shared/Models/TicketModels.luau` | The four tickets on the podium of ITEMS |
| `src/client/Messages/Tickets.luau` | The server message for a ticket a Core dropped |
| `src/server/ClawGame.luau` | Server side: stock, fee, grab, grade, win |
| `src/server/ClawUpgrade.luau` | The claw's steps: one, a skip, or all you can pay for |
| `src/client/UpgradeCard.luau` | The card beside a machine or a gear stand that upgrades it |
| `src/client/UpgradeResult.luau` | The window after a new rarity |
| `src/shared/Claw.luau` | Pure: what is in the pit, stepping between toys, the trip, the grade |
| `src/shared/Drift.luau` | Pure: the cards: the deck, the pushes, the scramble, the trait for all |
| `src/shared/Odds.luau` | Pure: exact percentages for every toy, trait and size |
| `src/shared/Landing.luau` | Pure: where a pick ends, in percent. New card: add it to `Landing.deck` |
| `src/shared/Pool.luau` | Pure: each level's rarity odds, a toy's chance, price, pay, golden play, the toy not won yet |
| `src/client/ClawGame.luau` | The claw as played: the pick, the trip, camera, lift, fall |
| `src/client/ClawHud.luau` | Its screen: clock, drop button, titles |
| `src/client/ClawMenu.luau` | PRIZES: the shelves, the odds, pay and play |
| `src/client/ClawPath.luau` | SEE EVERY STEP: the whole path, and each machine's rules |
| `src/client/Drift.luau` | The cards as they spin, stop and fly |
| `src/client/Reveal.luau` | The reveal scene |
| `src/client/ContinuePanel.luau` | "To continue" at the bottom of every reveal |
| `src/client/Delivery.luau` | A won toy's trip from the reveal to the pad or the ceiling line: the wall, the camera |
| `src/shared/Delivery.luau` | Pure: which wins get the whole trip to the room, and the shaft wall that hides the cut |
| `src/client/RevealCards.luau` | Its name ribbon and side cards |
| `src/shared/WinFacts.luau` | Pure: what they say |
| `src/client/RevealLight.luau` | Its own lighting, put back on close |
| `src/client/ClawUpgrade.luau` | The machine's upgrade: its parts and camera. The animation is `Morph` ([effects](effects.md)) |
| `src/client/ClawIdle.luau` | Moving parts and lights of machines nearby |
| `src/client/Machine.luau` | Finds a room's machine on the client, and says when all of it has loaded |
| `src/client/Motion.luau` | Easing for the claw's scenes |
| `src/client/Pace.luau` | Whether the device is slow, so effects go easy |
| `tools/claw/` | Films a whole claw game from the real client |
