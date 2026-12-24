# Claw machine

Playing the claw, the cards that move it, the prize reveal, the odds and upgrading at the machine.

**Read:** [design](../reference/design.md#claw), [traits](../reference/traits.md) for rolls. How the machines are built is the [models](models.md) card.

**Check:** `bash tools/test.sh claw claw_machines drop_upgrade cannon_upgrade delivery traits run pool`. Then film it and look: [previews](../guides/previews.md#claw).

## Rules

- Nate played the new machines and arrows and called them "absolutely amazing". Keep their design and feel; fix bugs and speed.
- Every chance is shown before a play is paid for, and the numbers come from `Odds.luau`. The Robux shop depends on it.
- One pool per machine (Nate): all seven rarities drop at every level (`Pool.luau`). A Divine is 1 in 10,000,000 at Common I, 1 in 100 at Divine I (Nate).
- The reveal counts up "1 in N", the chance of that exact toy, trait and size (Nate).
- Plays are at the player's own machine, or a free Common I one for someone who cannot pay.
- No steering: the player picks a toy (one tap; keys or a gamepad step) and the claw goes there (Nate). Over a gap it takes the nearest toy (`Claw.settle`); no card leaves it over the shaft (`Claw.offHole`).
- Then five cards roll and move the claw or the toys (Nate). A press only skips, from the second play on.
- The cards sit in one centred row along the bottom (Nate). The claw hangs in the top middle: put nothing there.

## Lessons

- A shortcut may skip PRIZES only for a free play: a play that costs coins goes through it, where ODDS is (the guide card's PLAY, `Hud.luau`).
- A ticket is a fee of 0 (`Rules.playFee`). Suites on `tests/arcade` turn tickets off.
- Studio bloom multiplies glow: fill, light, white neon and reflectance together bleached a Galaxy toy.
- The guide's arrow hangs over the ticket stand, never before it (`PlayStandModels.High`).
- Every toy machine is played from the stand beside it (Nate), with its tickets, capsules or fuses piled up for the owner only; without a ticket the claw's shows the coins. Range checks, guide and tests use the part its prompt sits on.
- What pays goes into the machine first (Nate): `Insert` is the first phase of all three games, after the payment, within the server's clock. Keep the opening free on a new look (`tests/insert`).
- Moving things stay behind or below a prize.
- Players pick the best of the visible rolls, so balance for the best of the shelf, not the average.
- A pit that keeps its toys made the game 20% longer: two plain toys swap after each win.
- Cards are random: a test sets the deck (`Economy.Drift.deck`) for the card it needs and puts it back.
- `Drift.play` keeps the claw off the hole (`Claw.offHole`).
- A card can move every toy: the client turns its own list with `Drift.scramble`, the server's rule.
- The server drops messages under 0.08 s apart: a test that changes a setting then sends another must step first.
- `BeltQueue.hold(true)` hides the won toy until `Delivery` brings it: every way out of the game must call `Delivery.stop`.
- The claw game ends at the grade, before the reveal closes: what touches the won toy waits for `seen` (`session.unseen`, `Delivery.spent`).
- The camera cuts once, then stands still (Nate: moving ones sicken).
- A screen that went quiet must be brought to a later step, never ignore it (`onDrift`, `DropGame.onRolls`).
- Upgrading is at the machine (Nate): the stand plays, the machine upgrades. `UpgradeCard` draws the machines (`ClawPath.Machines`) and the gear stands: [the card](../reference/upgrades-window.md#the-card-you-walk-up-to).
- A test of the card sets a character and the prompt's `Enabled`.
- The server times the cards from the pick plus `Claw.travel`. A test or film that presses waits `SkipAfter` first.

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
| `src/shared/Pool.luau` | Pure: each level's rarity odds, a toy's chance, price, pay, golden play, the toy not won yet |
| `src/client/ClawGame.luau` | The claw as played: the pick, the trip, camera, lift, fall |
| `src/shared/Pool.luau` | Pure: level odds, chance, price, pay, golden play, new toy |
| `src/client/ClawGame.luau` | The claw as played: steering, camera, lift, fall |
| `src/client/ClawHud.luau` | Its screen: clock, drop button, titles |
| `src/client/ClawMenu.luau` | PRIZES: the shelves, the odds, pay and play |
| `src/client/ClawPath.luau` | SEE EVERY STEP: the whole path, and each machine's rules |
| `src/client/Drift.luau` | The cards as they spin, stop and fly |
| `src/client/Reveal.luau` | The reveal scene |
| `src/client/ContinuePanel.luau` | "To continue" at the bottom of every reveal |
| `src/client/Delivery.luau` | A won toy's trip from the reveal to the pad or the ceiling line: the wall, the camera |
| `src/shared/Delivery.luau` | Pure: which wins get the whole trip to the room, and the shaft wall that hides the cut |
| `src/client/RevealCards.luau` | Its name ribbon and side cards |
| `src/client/RevealLight.luau` | Its own lighting, put back on close |
| `src/client/ClawUpgrade.luau` | The machine's upgrade: its parts and camera. The animation is `Morph` ([effects](effects.md)) |
| `src/client/ClawIdle.luau` | Moving parts and lights of machines nearby |
| `src/client/Machine.luau` | Finds a room's machine on the client, and says when all of it has loaded |
| `src/client/Motion.luau` | Easing for the claw's scenes |
| `src/client/Pace.luau` | Whether the device is slow, so effects go easy |
| `tools/claw/` | Films a whole claw game from the real client |
