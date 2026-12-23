# Claw machine

Playing the claw, the arrows, the timing games, the prize reveal, the odds and the upgrade sign.

**Read:** [design](../reference/design.md#claw), [traits](../reference/traits.md) for rolls. How the machines are built is the [models](models.md) card.

**Check:** `bash tools/test.sh claw claw_machines delivery traits run`. Then film it and look: [previews](../guides/previews.md#claw).

## Rules

- Nate played the new machines and arrows and called them "absolutely amazing". Keep their design and feel; fix bugs and speed.
- Every chance is shown before a play is paid for, and the numbers come from `Odds.luau`. The Robux shop depends on it.
- What the claw touches is always won, and over a gap it slides to the nearest toy (`Claw.catch`). Only over the shaft is there nothing. It starts over the toys (Nate).
- Arrow cards sit in one centred row along the bottom (Nate). The claw hangs in the top middle: put nothing there.

## Lessons

- A shortcut may skip PRIZES only for a free play: a play that costs coins goes through it, where ODDS is (the guide card's PLAY, `Hud.luau`).
- A ticket is just a fee of 0 (`Rules.playFee`), so every screen that shows a price follows. Suites on `tests/arcade` turn tickets off; `tests/tickets` turns them on.
- The server judges a drag from timed points it replays, never from "done" sent by the client. Give fingers slack (`Config.Claw.DotSlack`), or the game is harder on a phone.
- Studio bloom multiplies glow: overlay fill, a light inside the toy, white neon and reflectance added up and bleached a Galaxy toy that looked fine in the previews.
- Moving things stay behind a prize or below its base, or they hide it.
- Players pick the best of the visible rolls, so balance for the best of the shelf, not the average.
- A pit that keeps its toys shows few new rolls and made the game 20% longer. Two plain toys swap after each win (`Economy.Qte.freshToys`).
- The mock picks a timing game at random. A test never assumes which one comes up.
- The server drops messages under 0.08 s apart: a test that changes a setting then sends another must step first.
- After the reveal a claw takes the toy to its place (`Delivery`). `BeltQueue.hold(true)` keeps the toy hidden in the room from the first aim on; every way out of the game must call `Delivery.stop`, or it stays hidden.
- The server ends a claw game at the grade, long before the reveal closes. Whatever may touch the won toy waits for the client's `seen` (`session.unseen`), with a time limit. The press that ends the game must not swing either (`Delivery.spent`).
- The camera cuts once, behind the shaft's wall, then stands still (Nate: moving cameras are sickening).

- The server moves a round on by itself when a screen goes quiet (a phone in the background). A message for a later step than the screen is in must bring the screen there, never be ignored: it waited forever (`onDrift`, `DropGame.onRolls`).
- The upgrade board stands among hall columns: a plinth wider than 8 studs was cut through (`tests/flicker`).

## Gaps

- Client press time is trusted within 0.6 s, so a cheat script can hit every beat and brace every arrow.
- The pit is not saved: rejoining refills it with new rolls. Only the room's owner sees the toys.
- Arrow strength, the brace window and the circle and path timing (`Economy.Drift`, `Economy.Qte`) have not been tuned with real players.

## Files

| File | Job |
|---|---|
| `src/client/Messages/Claw.luau` | Server messages: the claw game and its upgrade |
| `src/server/Features/Claw.luau` | Messages: play, drop, press; joins the claw to pad and queue |
| `src/client/Tickets.luau` | The claw ticket counter and the Core chips under the bag count |
| `src/client/Messages/Tickets.luau` | The server message for a ticket a Core dropped |
| `src/server/ClawGame.luau` | Server side: stock, fee, grab, grade, win |
| `src/server/ClawUpgrade.luau` | Buying at the sign: one step, a skip, or all you can pay for |
| `src/shared/Claw.luau` | Pure: what is in the pit, what the claw touches, aim |
| `src/shared/Drift.luau` | Pure: the arrows that push the claw |
| `src/shared/Grip.luau` | Pure: the three timing games and how a hit is judged |
| `src/shared/Odds.luau` | Pure: exact percentages for every toy, trait and size |
| `src/client/ClawGame.luau` | The claw as played: steering, camera, lift, fall |
| `src/client/ClawHud.luau` | Its screen: clock, drop button, titles |
| `src/client/ClawMenu.luau` | PRIZES: the shelves, the odds, pay and play |
| `src/client/ClawPath.luau` | The sign's window: the path, skip and upgrade all |
| `src/client/Drift.luau` | The arrow cards, their flights and the brace |
| `src/client/Grips.luau` | The timing games as drawn and pressed |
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
