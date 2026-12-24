# Claw machine

Playing the claw, the cards that move it, the prize reveal, the odds and upgrading at the machine.

**Read:** [design](../reference/design.md#claw), [traits](../reference/traits.md) for rolls. How the machines are built is the [models](models.md) card.

**Check:** `bash tools/test.sh claw claw_machines drop_upgrade cannon_upgrade delivery traits run`. Then film it and look: [previews](../guides/previews.md#claw).

## Rules

- Nate played the new machines and arrows and called them "absolutely amazing". Keep their design and feel; fix bugs and speed.
- Every chance is shown before a play is paid for, and the numbers come from `Odds.luau`. The Robux shop depends on it.
- What the claw touches is always won, and over a gap it slides to the nearest toy (`Claw.catch`). Only over the shaft is there nothing. It starts over the toys (Nate).
- After the drop there is nothing to time: five cards roll and move the claw or the toys (Nate, instead of the timing games and the brace). A press only skips.
- The cards sit in one centred row along the bottom (Nate). The claw hangs in the top middle: put nothing there.

## Lessons

- A shortcut may skip PRIZES only for a free play: a play that costs coins goes through it, where ODDS is (the guide card's PLAY, `Hud.luau`).
- A ticket is a fee of 0 (`Rules.playFee`). Suites on `tests/arcade` turn tickets off.
- Studio bloom multiplies glow: fill, light, white neon and reflectance together bleached a Galaxy toy.
- A ticket is just a fee of 0 (`Rules.playFee`). Suites on `tests/arcade` turn tickets off; `tests/tickets` turns them on.
- Studio bloom multiplies glow: overlay fill, a light inside the toy, white neon and reflectance added up and bleached a Galaxy toy that looked fine in the previews.
- The guide's arrow hangs over the ticket stand, never before it (`PlayStandModels.High`).
- Every toy machine is played from the stand beside it (Nate), with its tickets, capsules or fuses piled up for the owner only; without a ticket the claw's shows the coins. Range checks, guide and tests use the part its prompt sits on.
- What pays goes into the machine first (Nate): `Insert` is the first phase of all three games, after the payment, within the server's clock. Keep the opening free on a new look (`tests/insert`).
- Moving things stay behind a prize or below its base, or they hide it.
- Players pick the best of the visible rolls, so balance for the best of the shelf, not the average.
- A pit that keeps its toys made the game 20% longer: two plain toys swap after each win.
- Cards are random: a test sets the deck (`Economy.Drift.deck`) for the card it needs and puts it back.
- A card can move every toy: the client keeps its own list (`g.toys`) and turns it with `Drift.scramble`, the same rule as the server, so both agree on what the claw takes. The deck's rare cards are balanced per play, not per card: five are rolled.
- The server drops messages under 0.08 s apart: a test that changes a setting then sends another must step first.
- After the reveal a claw takes the toy to its place (`Delivery`). `BeltQueue.hold(true)` keeps the toy hidden in the room from the first aim on; every way out of the game must call `Delivery.stop`, or it stays hidden.
- The claw game ends at the grade, before the reveal closes: what touches the won toy waits for `seen` (`session.unseen`, `Delivery.spent`).
- The camera cuts once, then stands still (Nate: moving cameras are sickening).
- A screen that went quiet must be brought to a later step, never ignore it (`onDrift`, `DropGame.onRolls`).
- Upgrading is at the machine (Nate): the stand plays, the machine upgrades. `UpgradeCard` draws all three from `ClawPath.Machines`.
- A test of the card sets a character and the prompt's `Enabled`.

## Gaps

- The pit is not saved: rejoining refills it with new rolls. Only the room's owner sees the toys.
- The deck, the push lengths and how centred a grab must be (`Economy.Drift`, `Economy.Qte`) have not been tuned with real players. In the simulation the claw ends on the toy aimed at about a third of the time, a bit over half with every claw upgrade.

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
| `src/client/UpgradeCard.luau` | The card beside a machine that upgrades it, all three |
| `src/client/UpgradeResult.luau` | The window after a new rarity |
| `src/shared/Claw.luau` | Pure: what is in the pit, what the claw touches, aim |
| `src/shared/Drift.luau` | Pure: the cards: the deck, the pushes, the scramble, the trait for all |
| `src/shared/Odds.luau` | Pure: exact percentages for every toy, trait and size |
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
