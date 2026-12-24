# Claw machine

Playing the claw, the cards that move it, the prize reveal, the odds and the upgrade sign.

**Read:** [design](../reference/design.md#claw), [traits](../reference/traits.md) for rolls. How the machines are built is the [models](models.md) card.

**Check:** `bash tools/test.sh claw claw_machines delivery traits run`. Then film it and look: [previews](../guides/previews.md#claw).

## Rules

- Nate played the new machines and arrows and called them "absolutely amazing". Keep their design and feel; fix bugs and speed.
- Every chance is shown before a play is paid for, and the numbers come from `Odds.luau`. The Robux shop depends on it.
- What the claw touches is always won, and over a gap it slides to the nearest toy (`Claw.catch`). Only over the shaft is there nothing. It starts over the toys (Nate).
- After the drop there is nothing to time: five cards roll and move the claw or the toys (Nate, instead of the timing games and the brace). A press only skips.
- The cards sit in one centred row along the bottom (Nate). The claw hangs in the top middle: put nothing there.

## Lessons

- A shortcut may skip PRIZES only for a free play: a play that costs coins goes through it, where ODDS is (the guide card's PLAY, `Hud.luau`).
- A ticket is just a fee of 0 (`Rules.playFee`). Suites on `tests/arcade` turn tickets off; `tests/tickets` turns them on.
- Studio bloom multiplies glow: overlay fill, a light inside the toy, white neon and reflectance added up and bleached a Galaxy toy that looked fine in the previews.
- Every toy machine is played from the stand beside it (Nate), where its tickets, capsules or fuses are piled up; without a ticket the claw's shows the coins. The prompts are `plot.prompts.claw`, `drop` and `cannon`; range checks, guide and tests use the part they sit on.
- The guide's arrow hangs over the ticket stand (`PlayStandModels.High`), never in front of it.
- Only the owner sees what lies on a stand. The slot (`CoinSlot` in `Claws/Kit`) is at one place on every machine, and `tests/tickets` checks it.
- Every toy machine is played from the stand beside it (Nate), with its tickets, capsules or fuses piled up for the owner only; without a ticket the claw's shows the coins. Range checks, guide and tests use the part its prompt sits on.
- What pays goes into the machine first (Nate): `Insert` is the first phase of all three games, after the payment, within the server's clock. Keep the opening free on a new look (`tests/insert`).
- Moving things stay behind a prize or below its base, or they hide it.
- Players pick the best of the visible rolls, so balance for the best of the shelf, not the average.
- A pit that keeps its toys made the game 20% longer. Two plain toys swap after each win (`Economy.Qte.freshToys`).
- Cards are random: a test sets the deck (`Economy.Drift.deck`) for the card it needs and puts it back.
- A card can move every toy: the client keeps its own list (`g.toys`) and turns it with `Drift.scramble`, the same rule as the server, so both agree on what the claw takes. The deck's rare cards are balanced per play, not per card: five are rolled.
- The server drops messages under 0.08 s apart: a test that changes a setting then sends another must step first.
- After the reveal a claw takes the toy to its place (`Delivery`). `BeltQueue.hold(true)` keeps the toy hidden in the room from the first aim on; every way out of the game must call `Delivery.stop`, or it stays hidden.
- The server ends a claw game at the grade, long before the reveal closes. Whatever may touch the won toy waits for the client's `seen` (`session.unseen`), with a time limit. The press that ends the game must not swing either (`Delivery.spent`).
- The camera cuts once, behind the shaft's wall, then stands still (Nate: moving cameras are sickening).
- The server moves a round on by itself when a screen goes quiet (a phone in the background). A message for a later step than the screen is in must bring the screen there, never be ignored: it waited forever (`onDrift`, `DropGame.onRolls`).
- The upgrade board stands among hall columns: a plinth wider than 8 studs was cut through (`tests/flicker`).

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
| `src/client/PlayStand.luau` | The pile on it (30 at most), and the big one over it, which `Insert` borrows |
| `src/client/Insert.luau` | The ticket, coin, capsule or fuse going into its machine, before the game |
| `src/shared/Models/Intake.luau` | Where each machine's opening is, how the thing goes in, where the camera stands |
| `src/shared/PlayStands.luau` | The three stands: names, machines, prompts |
| `src/shared/Models/PlayStandModels.luau` | Their models: one foot and floating deck, a shape for each machine, its rarity's colors and picture |
| `src/shared/Models/TicketModels.luau` | The four tickets on the podium of ITEMS |
| `src/client/Messages/Tickets.luau` | The server message for a ticket a Core dropped |
| `src/server/ClawGame.luau` | Server side: stock, fee, grab, grade, win |
| `src/server/ClawUpgrade.luau` | Buying at the sign: one step, a skip, or all you can pay for |
| `src/shared/Claw.luau` | Pure: what is in the pit, what the claw touches, aim |
| `src/shared/Drift.luau` | Pure: the cards: the deck, the pushes, the scramble, the trait for all |
| `src/shared/Odds.luau` | Pure: exact percentages for every toy, trait and size |
| `src/client/ClawGame.luau` | The claw as played: steering, camera, lift, fall |
| `src/client/ClawHud.luau` | Its screen: clock, drop button, titles |
| `src/client/ClawMenu.luau` | PRIZES: the shelves, the odds, pay and play |
| `src/client/ClawPath.luau` | The sign's window: the path, skip and upgrade all |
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
