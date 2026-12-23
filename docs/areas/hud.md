# Play screen

Everything on screen while playing: coins, menu tray, health bar, guide card, hotbar, backpack, boosts, sprint bar, pop-ups, badges and proximity prompts.

**Read:** [hud](../reference/hud.md), [prompts](../reference/prompts.md), [chat](../reference/chat.md) for the chat, [players](../reference/players.md) for anything that shows a player, and [ui](../reference/ui.md) for the shared pieces.

**Check:** `bash tools/test.sh hud hud_grow popups goals guide_trail badges boosts coins sprint prompts run`. Then draw it on desktop, tablet and phone: [previews](../guides/previews.md#screens).
**Check:** `bash tools/test.sh hud chat popups goals guide_trail badges boosts coins sprint prompts run`. Then draw it on desktop, tablet and phone: [previews](../guides/previews.md#screens).
**Check:** `bash tools/test.sh hud stages popups goals guide_trail badges boosts coins sprint prompts run`. Then draw it on desktop, tablet and phone: [previews](../guides/previews.md#screens).

## Rules

- Coins and the bag count are top right (Nate). Ten slots on keys 1 to 9 and 0, paging past ten (Nate).
- Never cover the claw, the prize or the player with a pop-up.
- A number that something else animates is written with `Anim.set`, so a later `Ui.setCoins` rolls from what is on screen.
- Count a timer down in the client every frame. Waiting for the server's next state made it stand still.

## Lessons

- Roblox changes chat in 2027 (May, perhaps February): read [chat](../reference/chat.md) before touching it, and recheck its links.
- An entrance moves a cell around a thing (`Anim.cell`), never the thing itself, which may be bumping or scrolling. Hide with `Visible`, not a fade: an interrupted fade stays see-through.
- Preview floating numbers mid-flight and with the longest toy name: both health bar overlaps only showed that way.
- Preview all seven rarities after touching `Ticket.luau`: Common's light grey swallowed the white words.
- Text placed by its drawn width: wait until a bump or entrance ends (scale is 1), or every hit restarts it.
- A badge is recognized by its outline alone. Judge shapes at 42 px with an icon on top.
- Phones keep a 42 px slot and scroll. Slots shrunk to fit are too small to tap.
- On phones the pop-ups stack under the toy bar with no spare room: 28 units of tag height already pushes the big banner into the guide. Run `tests/popups` after any change to the bar's height.
- Prompts move in `PromptAnim.luau`, not `Anim.luau`, so walking back mid-animation reverses smoothly.
- The goal trail knows walls only from data. Something solid placed in code rather than in `MapLayout` or `DecorLayout` needs a box in `Walkways.luau`; `tests/guide_trail` names what it runs through.
- Move a voxel shape by one frame for the whole shape: arrowheads whose cubes had gaps and hops of their own fell apart into loose dots (Nate).
- A goal is reached where its prompt works, not at the nearest side of its fixture: the trail to Rusty ended behind the cart, on the moving belt.
- A film at 30 fps counts as a slow device to `CoinFly`: step the mock at 1/60, twice a frame, or half the coins are missing.
- Phones can report a tiny window while joining. Anything sized from the width at build time needs `resize` in `Hud.luau` to build it again (`tests/hud_grow`).
- Park unused parts apart from each other: stacked in one spot they fail `tests/flicker`.
- A touch screen's follow camera undoes any camera turn a script makes while it is running. Switch it off (Scriptable), turn, then hand back (`Guide.luau`, SHOW ME), or lay the view on after it as `CombatCam.luau` does, which does not stick. Desktop keeps the write, so only a phone shows it.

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
| `src/client/Purse.luau` | The coin counter, and coins landing on it |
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
| `src/client/Hotbar.luau` | Weapon slots and bag meter |
| `src/client/Gains.luau` | "+12" bag space and coins beside the bag meter while parts fly in |
| `src/client/Inventory.luau` | The ITEMS window: toys, bags and tools on the podium of UPGRADES |
| `src/client/Quest.luau` | The guide card |
| `src/shared/Goals.luau` | Its words and rules |
| `src/shared/Stages.luau` | Pure: which parts of the screen a new player has been shown yet |
| `src/client/Popups.luau` | The ticket and the marquee |
| `src/shared/Notices.luau` | Every kind of pop-up, as data |
| `src/shared/Badges.luau` | Which badge shape goes behind an icon |
| `src/client/Ring.luau` | Any limit, as a ring of blocks |
| `src/client/Boosts.luau` | Running boosts, as rings |
| `src/client/CoinFly.luau` | Coins raining and flying to the counter after a sale |
| `src/client/SaleShow.luau` | A sale in the world: parts to the shop, coins back |
| `src/shared/CoinFlight.luau` | Pure: their paths and counts |
| `src/client/Prompts.luau` | Custom proximity prompts |
| `src/client/PromptAnim.luau` | Pure: their motion |
| `src/shared/PromptStyles.luau` | Their look per object |
| `src/client/KeyCap.luau` | The key that clicks down |
| `src/shared/Sprint.luau` | Sprint speed, bar and refill numbers |
| `src/client/Sprint.luau` | Sprinting and its bar |
| `src/shared/PlayerTag.luau` | Who a player is: name, OWNER, rebirth, where they stand. Anything that shows a player reads it |
| `src/server/Features/People.luau` | Decides that on the server, and sends visitors to an Arcade |
| `src/client/Leaderboard.luau` | The player list |
| `src/client/PlayerCard.luau` | A player's hover card and window, with Roblox's friend and block prompts |
| `src/client/AvatarStage.luau` | A player's own avatar in 3D, waving, on that card |
| `src/client/PlayerPlates.luau` | The name plates over heads |
| `src/client/TestLabel.luau` | The TEST SAVE label, Studio only |
| `src/client/init.client.luau` | Starts every screen, collects Messages, runs the frame clock |
