# Claw machine

Playing the claw, the cards that move it, the prize reveal, the odds and upgrading at the machine.

**Read:** [design](../reference/design.md#claw), [traits](../reference/traits.md) for rolls. How the machines are built is the [models](models.md) card.

**Check:** `bash tools/test.sh claw landing claw_machines drop_upgrade cannon_upgrade delivery traits run pool win_facts`. Then film it: [previews](../guides/previews.md#claw).

## Rules

- Nate loves the new machines and arrows: keep their look and feel; fix bugs and speed.
- Every chance is shown before a play is paid for, from `Odds.luau`. The Robux shop depends on it.
- One pool per machine (Nate): all seven rarities drop at every level (`Pool.luau`). A Divine is 1 in 10,000,000 at Common I, 1 in 100 at Divine I.
- The reveal counts up "1 in N", that toy's chance, while its cards slide in row by row (Nate).
- Side cards (Nate): Smash Value, Core Value and the set always, "Your best" only when true, a Common fewer (`RevealCards.specs`).
- Plays are at the player's own machine, or a free Common I one for someone who cannot pay.
- A paid play is charged at GRAB, after every toy's chance shows (`Landing`); BACK or time out buys nothing.
- No steering (Nate): the player picks a toy and the claw goes there. Over a gap it takes the nearest (`Claw.settle`); no card leaves it over the shaft (`Claw.offHole`).
- Then five cards roll and move the claw or the toys (Nate): nothing to time. A press only skips, from the second play on.
- The cards sit in one centred row along the bottom (Nate). Put nothing in the top middle: the claw hangs there.

## Lessons

- Only a free play may skip the ODDS screen: a paid one goes through it.
- A ticket is a fee of 0 (`Rules.playFee`). `tests/arcade` suites turn tickets off.
- Studio bloom multiplies glow: stacked glows bleached a Galaxy toy.
- Every toy machine is played from the stand beside it (Nate), with its tickets, capsules or fuses piled up for the owner only. Code uses the part its prompt sits on.
- The guide's arrow hangs over the ticket stand (`PlayStandModels.High`). Moving things stay behind or below a prize.
- What pays goes into the machine first (Nate): `Insert` is the first phase of all three games, after payment, within the server's clock. Keep the opening free on a new look (`tests/insert`).
- Players pick the best visible roll: balance for that.
- A full pit made the game 20% longer: two plain toys swap after a win.
- Cards are random: a test sets the deck (`Economy.Drift.deck`) and puts it back.
- A card can move every toy: the client uses the server's `Drift.scramble`.
- The server drops messages under 0.08 s apart: a test that sends two settings must step between.
- `BeltQueue.hold(true)` hides the won toy: every way out calls `Delivery.stop`.
- The claw game ends at the grade, before the reveal closes: the won toy waits for `seen` (`session.unseen`, `Delivery.spent`).
- The camera cuts once, then stands still (Nate: moving ones sicken).
- Bring a quiet screen to a later step (`onDrift`, `DropGame.onRolls`).
- Upgrading is at the machine (Nate): the stand plays, the machine upgrades. `UpgradeCard` draws `ClawPath.Machines` and the gear stands: [the card](../reference/upgrades-window.md#the-card-you-walk-up-to).
- A paid play needs the chances one press away: the guide card's PLAY starts a free or ticket play, else opens ODDS (`Hud.playStand`).
- Every toy machine is played from the stand beside it (Nate): PLAY (E) says what it spends, ODDS (F, D-pad down) opens the window; the pile on it shows the owner's tickets.
- A ticket is a fee of 0 (`Rules.playFee`). Suites on `tests/arcade` turn tickets off.
- Studio bloom multiplies glow: fill, light, neon and reflectance stacked bleached a Galaxy toy.
- The guide's arrow hangs over the ticket stand (`PlayStandModels.High`).
- Every toy machine is played from the stand beside it (Nate). Range checks, guide and tests use the part its prompt sits on.
- What pays goes into the machine first (Nate): `Insert` starts all three games, within the server's clock. Keep the opening free on a new look (`tests/insert`).
- Moving things stay behind or below a prize.
- Balance for the best toy on the shelf, not the average: players pick it.
- A pit that keeps its toys made the game 20% longer: two plain toys swap after each win.
- Cards are random: a test sets `Economy.Drift.deck` and puts it back. A card can move every toy, so the client uses the server's `Drift.scramble`.
- The server drops messages under 0.08 s apart: a test that changes a setting then sends another must step first.
- `BeltQueue.hold(true)` hides the won toy until `Delivery` brings it: every way out of the game must call `Delivery.stop`.
- The game ends at the grade: what touches the won toy waits for `seen` (`session.unseen`, `Delivery.spent`).
- The camera cuts once, then stands still (Nate: moving ones sicken).
- A quiet screen is brought to a later step, never ignores it.
- Upgrading is at the machine (Nate): the stand plays, the machine upgrades. `UpgradeCard` draws the machines (`ClawPath.Machines`) and the gear stands: [the card](../reference/upgrades-window.md#the-card-you-walk-up-to).
- The server times the cards from the pick plus `Claw.travel`. A test or film that presses waits `SkipAfter` first.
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
| `src/shared/Drift.luau` | Pure: the cards' deck, pushes and scramble |
| `src/shared/Odds.luau` | Pure: exact percentages for every toy, trait and size |
| `src/shared/Landing.luau` | Pure: where a pick ends, in percent. New card: add it to `Landing.deck` |
| `src/shared/Pool.luau` | Pure: rarity odds, a toy's chance, price, pay, Lucky Play |
| `src/client/ClawGame.luau` | The claw as played: the pick, the trip, camera, lift, fall |
| `src/client/ClawHud.luau` | Its screen: clock, drop button, titles |
| `src/client/ClawMenu.luau` | The claw's ODDS window |
| `src/client/OddsWindow.luau` | The ODDS window of all three machines |
| `src/client/ClawPath.luau` | SEE EVERY STEP: the whole path, and each machine's rules |
| `src/client/Drift.luau` | The cards as they spin, stop and fly |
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
