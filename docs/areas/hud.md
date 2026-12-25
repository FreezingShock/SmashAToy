# Play screen

Everything on screen while playing: coins, menu tray, health bar, guide card, hotbar, backpack, boosts, sprint bar, pop-ups, badges and proximity prompts.

**Read:** [hud](../reference/hud.md), [prompts](../reference/prompts.md), [chat](../reference/chat.md) for the chat, [players](../reference/players.md) for anything that shows a player, and [ui](../reference/ui.md) for the shared pieces.

**Check:** `bash tools/test.sh road hud hud_grow popups goals guide_trail badges boosts coins sprint prompts run chat stages`. Then draw it on desktop, tablet and phone: [previews](../guides/previews.md#screens).

## Rules

- Coins and bag count: top right (Nate), on `CounterPlate`. Ten slots on keys 1 to 9 and 0, paging past ten (Nate).
- Pop-ups never cover the claw, prize or player.
- Keep the play screen small and calm (Nate).
- `Ui.text` raises sentences to TextSize 13: phones cannot read smaller.
- A number that something else animates is written with `Anim.set`, so a later `Ui.setCoins` rolls from what is on screen.
- Count a timer down in the client every frame.

## Lessons

- Roblox changes chat in 2027: read [chat](../reference/chat.md) before touching it.
- New particles shift the mock's dice (`tests/run`).
- Roblox changes chat in 2027: [chat](../reference/chat.md).
- An entrance moves a cell around a thing (`Anim.cell`), never the thing, which may be bumping. Hide with `Visible`: an interrupted fade stays see-through.
- Preview floats mid-flight.
- Preview all seven rarities after touching `Ticket.luau`: Common's light grey swallowed the white words.
- Text placed by drawn width: wait for scale 1, or every hit restarts it.
- A badge reads by outline alone: judge at 42 px with its icon.
- `HudLayout` units are not pixels: on a real phone 45 were 40. Give a small button `Ui.reach` with `HudLayout.reach`.
- Phones keep slots a thumb wide and page: shrunk slots are too small to tap.
- Phone pop-ups stack under the toy bar with no spare room: 28 more units push the big banner into the guide. Run `tests/popups` after changing the bar or guide card height.
- Place text by drawn width only at scale 1.
- Judge a badge by its outline, at 42 px with an icon on top.
- `HudLayout` units are not pixels: on a real phone 45 were 40. Give a small button `Ui.reach` with `HudLayout.reach`.
- Phones page rather than shrink slots.
- On phones the pop-ups stack under the toy bar with no spare room: 28 units of tag height already pushes the big banner into the guide. Run `tests/popups` after changing the bar or guide card height.
- A phone window with buttons along its foot returns `notices = kit.notices(compact, x)`, so pop-ups use its header.
- Prompts and `UpgradeCard` move in `PromptBody.luau` and `PromptAnim.luau`, not `Anim.luau`, so turning back mid-way reverses.
- The goal trail knows walls only from data. Something solid placed in code, not data, needs a box in `Walkways.luau`; `tests/guide_trail` names what it runs through.
- Move a voxel shape as one: arrowheads whose cubes hopped alone fell into loose dots (Nate).
- A goal is reached where its prompt acts.
- To `CoinFly` a 30 fps film is a slow device: step the mock at 1/60, twice a frame.
- Phones can join with a tiny window: rebuild width-sized parts (`tests/hud_grow`).
- Park unused parts apart from each other: stacked in one spot they fail `tests/flicker`.
- A goal is reached where its prompt works.
- Step `CoinFly` films at 1/60: it reads 30 fps as a slow device.
- Phones can join with a tiny window: rebuild width-sized parts (`tests/hud_grow`).
- Judge a busy smash on `dump`'s `smash*`.
- Park unused parts apart, or `tests/flicker` fails.
- A goal is reached where its prompt works.
- To `CoinFly` 30 fps is a slow device: step the mock at 1/60.
- Phones can join with a tiny window: rebuild width-sized parts (`tests/hud_grow`).
- Judge a busy smash with `dump smash*`.
- Park unused parts apart: stacked, they fail `tests/flicker`.
- A touch screen's follow camera undoes a script's turn: go Scriptable and hand back (`Guide.luau`), or lay the view on after it (`CombatCam.luau`).
- Phone top left is Roblox's: corner cards start at `HudLayout.underBar`. No words in the notch.


## Gaps

- No tutorial beyond the guide card.

## Files

| File | Job |
|---|---|
| `src/client/Walk.luau` | Stops and frees the player's feet |
| `src/client/Windows.luau` | Every window: its builder and its side button. A new window is a row here |
| `src/client/Chat.luau` | The chat: its bar, text box and messages |
| `src/shared/ChatLog.luau` | Pure: what was said, grouping, tidying, refusals |
| `src/client/Dock.luau` | The menu tray on the left |
| `src/client/Purse.luau` | The coin counter, its landing coins and "+500" tag |
| `src/client/CounterPlate.luau` | The plate and medallion the two counters share |
| `src/client/BagMeter.luau` | The bag counter under the coins |
| `src/client/Guide.luau` | Where the goal trail leads and when it shows, and SHOW ME |
| `src/client/GuideTrail.luau` | Draws the goal trail in neon voxels |
| `src/shared/TrailLooks.luau` | Pure: its colors per goal, shapes and speeds |
| `src/shared/Walkways.luau` | Pure: the way from anywhere to a goal |
| `src/client/Messages/Windows.luau` | Server messages: state, open a window, pop-up |
| `src/shared/HudLayout.luau` | Every position on the play screen. Change places here only |
| `src/client/Hud.luau` | Puts the play screen together; which window is open |
| `src/client/HudParts.luau` | Coin counter and menu tray |
| `src/client/ToyHud.luau` | The toy's health bar |
| `src/client/SmashMeter.luau` | The smash meter under it |
| `src/shared/HitsLeft.luau` | Pure: the HITS LEFT estimate |
| `src/client/Ticket.luau` | The ticket look shared by pop-ups, health bar, guide and talk |
| `src/client/Hotbar.luau` | Weapon slots; feeds the bag counter |
| `src/client/Gains.luau` | "+12" bag space and coins beside the bag meter while parts fly in |
| `src/client/Inventory.luau` | The ITEMS window: toys, bags, tools, tickets on a podium |
| `src/client/Quest.luau` | The guide card |
| `src/shared/Goals.luau` | Its words and rules |
| `src/shared/Road.luau` | Pure: the road, rarity by rarity to rebirth |
| `src/client/RoadBar.luau` | The road as one bar |
| `src/client/RoadWindow.luau` | PROGRESS, from the title or the bar |
| `src/shared/Stages.luau` | Pure: what a new player sees yet |
| `src/client/FirstView.luau` | A new player's toy dropping in, its phone view and tapping hand |
| `src/client/TapHand.luau` | The new player's tapping hand |
| `src/client/Popups.luau` | The ticket and the marquee |
| `src/shared/Notices.luau` | Every kind of pop-up, as data |
| `src/shared/Badges.luau` | Which badge shape goes behind an icon |
| `src/client/Ring.luau` | Any limit, as a ring of blocks |
| `src/client/Boosts.luau` | Running boosts, as rings |
| `src/client/CoinFly.luau` | Coins raining and flying to the counter after a sale |
| `src/client/SaleShow.luau` | A sale in the world: parts to the shop, coins back |
| `src/shared/CoinFlight.luau` | Pure: their paths and counts |
| `src/client/Prompts.luau` | Custom proximity prompts |
| `src/client/PromptBody.luau` | Its motion |
| `src/client/CardKit.luau` | A card's looks, from the SHOP's cards: starburst picture tile, full-width header, colors |
| `src/client/PromptAnim.luau` | Its curves |
| `src/shared/PromptStyles.luau` | Their look per object |
| `src/client/KeyCap.luau` | The key that clicks down |
| `src/shared/Sprint.luau` | Sprint speed, bar and refill numbers |
| `src/client/Sprint.luau` | Sprinting and its bar |
| `src/shared/PlayerTag.luau` | Who a player is: name, OWNER, rebirth, where they stand. Anything that shows a player reads it |
| `src/server/Features/People.luau` | Decides that on the server, and sends visitors to an Arcade |
| `src/client/Leaderboard.luau` | The player list |
| `src/client/PlayerCard.luau` | A player's hover card and window, with Roblox's friend and block prompts |
| `src/client/AvatarStage.luau` | A player's own avatar in 3D: waving on that card, and its head in the list |
| `src/client/PlayerPlates.luau` | The name plates over heads |
| `src/client/TestLabel.luau` | The TEST SAVE label, Studio only |
| `src/client/init.client.luau` | Starts every screen, collects Messages, runs the frame clock |
