# Play screen

How each piece on the play screen works. Shared looks (tickets, buttons, fonts, colors) are in [ui](ui.md); filming and drawing them is in [previews](../guides/previews.md). All positions are in `src/shared/HudLayout.luau`, and `tests/hud.luau` checks that nothing overlaps.

## What sits where

Coin counter, gear and bag count top right, with "+12" bag space and "+340" worth beside the bag count while parts fly in (`Gains.luau`; the meter holds back what is still in the air), the boost rings under them, the toy's health bar top centre, the menu tray left, then the guide card, tool name, bag and hotbar along the bottom. Pop-ups sit under the health bar, or at the bottom while a window is open; a window that sets `notices` (the shop, in its header) keeps its own spot for them. `HudParts.luau` draws the counter and tray. Roblox's player list is off so it does not cover the coins.

## The toy's health bar

`src/client/ToyHud.luau` is a ticket like the pop-ups, in the toy's rarity color (Common uses slate). `src/client/Ticket.luau` draws the shared pieces: body, seal, tear line, loud numbers; change the look there and both follow.

- Coming near the pad (or a toy landing on it) every piece arrives on its own: the seal spins down, the card unrolls out of it, then the toy, words, tear line, hit count, health bar (stretches, drops its blocks, fills and counts up), smash meter and labels, in about a second. Walking off or losing the toy sends them away last in, first out, in about 0.7 s, then hides the ticket. `arrive` and `depart` in `ToyHud.luau` hold the timings; each piece sits in an `Anim.cell`, so its entrance never fights its own bump, throb or scroll. Reduced motion shows and hides at once.
- Ten blocks, each a tenth. It empties when only the Core is left (`toy.core`), because that is when the toy counts as smashed.
- One row over the bar: rarity at the left, breaking power at the right, the name centered over the bar in what they leave. A name too long for that slides back and forth (`Anim.pan`); with reduced motion it shrinks to fit.
- HITS LEFT is an estimate from the weapon in hand, its level, passes and boosts (`src/shared/HitsLeft.luau`, on the server's own damage rules). It changes with the weapon and never goes up after a hit. Each cut has a share for the pieces that fall by themselves; a new cut needs its own, and `tests/breaking.luau` fails without it.
- The ticket keeps the same margin left and right of the bar, so the name, the bar, the smash meter and the labels all share the middle of the screen. Keep it that way when the stub or seal changes size.
- The smash meter (`src/client/SmashMeter.luau`) hangs on the ticket's bottom rim, in the toy's color, and shows whenever a toy is up. From 75% it turns red with a gold rim and says ALMOST FRENZY!; a frenzy throws sparks, cycles the rim and drains as a clock with the seconds beside it. `Hud.meter(share, left, calm)` feeds it every frame. "Reduce flashing" stops the flash and the rim.
- Under that, one centered row: the toys waiting (`#state.stash`), then trait and size.

## The hotbar

`src/client/Hotbar.luau`. Ten slots a page, keys 1 to 9 and 0; Q and E (or `-` and `=`), the arrows, a swipe or the D-pad turn the page, and L1 and R1 step through every tool with the page following. E stays with a proximity prompt while one is in reach (`Prompts.holds`), and neither letter works while typing, in a window, a conversation or a claw game. The gold plate walks through each slot on its way to the tool in hand. The name tag sits on the tray's edge, inside the band `HudLayout.toolName` keeps under the guide card.

## The goal trail

Small, solid neon voxel arrowheads, 8 studs apart, that march from the player's feet to the next goal, with an arrow over it. Nothing is drawn round the goal: the outline on the thing itself says where. Keep it quiet: Nate found a bigger, faster one too busy. `Hud.goal` says where and which step, `Guide.luau` decides when it shows (not in a conversation, claw game, upgrade show or title tour, nor once the player is there), `GuideTrail.luau` draws it.

- **Colors, shapes, speeds:** `src/shared/TrailLooks.luau`. Each step has a run of four colors that starts from its guide card color; the way home uses that Arcade's own.
- **Selling away from home:** Rusty's cart in the hall when it is at least 20 studs closer than the counter.
- **The way:** `src/shared/Walkways.luau` floods a 3-stud grid outward from the goal once and keeps it (about 15 ms on the test engine), so a route from anywhere takes about 1 ms. It knows the map from `MapLayout` and `DecorLayout`, not from Roblox's pathfinding.
- **What it leads to** is lit in its rarity, or else in the same colors, through [Highlighter](highlights.md) until the step is done, and the big arrow hangs over it when it is under 15 studs tall. At the smash pad the pad's deck (`Bay.Deck`) is lit on the way there, and the toy once the player arrives.
- **The SMASH ZONE sign** stays readable: the big arrow hangs lower or higher when the camera sees the sign behind it (`Walkways.offSign`). Move the sign and its numbers there move too; `tests/guide_trail` measures the real one.
- **Labels stand in the world**, so the arrow and walls cover them: no `AlwaysOnTop` on a billboard (`tests/prompts` checks). Prompt cards are the exception, and their beacons hide themselves behind a wall or the big arrow (`GuideTrail.covers`).
- **The last arrowhead stays put**, full size, 1.3 studs before the end; the marching ones shrink away behind it. They are 8 studs apart, so without it the last full arrow would be too far from the prompt. Players stop at the last arrow they see.
- **Where it ends:** right in front of the prompt, at least 5 studs inside its range, when the goal is at the edge of a fixture (claw, counter, cart); at any side of the pad. `tests/guide_trail` checks both, and that a whole arrow's width stays clear of walls and door frames.
- **Cost:** at most 210 parts, about 130 on a phone, moved in one call; nothing on the server.
- **Settings:** `guide` hides it, reduced motion holds it still, "Reduce flashing" removes the bright wave.

## The guide card

`src/client/Quest.luau` draws it: a ticket in the step's color with WIN, SMASH, GRAB, SELL, a progress bar and one button (SHOW ME turns the camera and swells and speeds up the trail, PLAY opens PRIZES at the machine, MY ARCADE when far, ITEMS when a toy waits). Five or fewer parts worth under a quarter of the bag do not hold it on GRAB once the next toy can be had; a Core always does (`Goals.luau`). Until the first win, being outside your own room makes the card and trail say "Go to your Red Arcade!" with MY ARCADE. Once the claw machine's next step can be paid for, the WIN step becomes "Upgrade your claw": the trail leads to the sign and the button says UPGRADE there. Tapping the card opens the loop and the next unlock, which is the claw machine's next step until the machine is at the top, then the cheapest thing left. All words and rules are in `src/shared/Goals.luau`; change them there (`tests/goals.luau`). The settings switch `guide` hides the card and the trail.

## Pop-ups

Both are drawn by `src/client/Popups.luau`. Every kind (color, icon, heading, sound, sparkle) is one line in `src/shared/Notices.luau`; a new message picks a kind or adds one. Name the thing it is about (`tool`, `bag`, `toy`, `worker`, `item`, `machine`, `boost`) and it shows that thing's own picture. Give coins as `amount`, never inside the sentence.

- **Ticket** (server `toast`, client `Hud.toast`): the seal stamps down, the ticket rolls out, and it rolls back up to leave. Three at once (two on phones, one beside the banner); the rest wait. A repeat counts up, and sales add their coins together.
- **Marquee** (`Hud.banner`): one at a time, under the health bar, so the player stays in view. `level` 1 to 3 sizes it; a sale works its own out from the coins already held. With a window open it becomes a ticket.
- News during the claw game waits until it ends. Times are `Config.Popups`, sizes `HudLayout.pop`, checks `tests/popups.luau`.

## Badges

The shape behind an icon is decided in `src/shared/Badges.luau` and nowhere else: each rarity has its own, plainer to grander, each character has its own, and every kind of notice and step of the guide card has one that fits. A screen says what the badge is about (`rarity`, `character`, `worker`, `step` or `kind`) and `Badges.of` answers. The setter that `Ticket.seal` returns takes a color and, if it changes, a shape.

A new shape is one drawing in `art/ui/badges.py`: 24 x 24 blocks, told apart by its outline because the icon hides the middle. Keep its window centered on the drawing (`WELLS`), or the icon sits outside it. Run `python3 art/ui/build.py badges badges_face`; both sheets are then uploaded again (they hold 36, and have 26). While either has no id every badge is the star. `tests/badges.luau` checks that nothing is missing or shared.

## Coins after a sale

A sale is one show in two places. Its size (0 to 1) comes from `CoinFlight.size`: how full the bag was, and the payout. The server sends `at` (where the parts go) and `full` with `sold`.

- **World** (`src/client/SaleShow.luau`, seen by the seller only): parts in the colors picked up last fly from the player to the counter, coins burst out of it and fly back, and coins fall round the player. Its particles are the `sale_*` effects.
- **Screen** (`Hud.sale(earned, total, size, wait)`): coins burst from the middle, rain over the whole screen, bounce, and fly into the counter, which ticks up as each lands. `src/shared/CoinFlight.luau` is the paths and limits (320 coins in the biggest sale, 170 at once; phones 150 and 80), `src/client/CoinFly.luau` draws them with reused icons under the counter.

Coins wait in a queue. When frames run slow or the limit is reached, a waiting coin hands its worth to the next one, so the show thins out and the total stays exact. Nothing holds the player. Opening a window drops the coins and shows the real total. With Reduce Motion the counter only rolls up, after one burst at the shop; with particles off there is no show.

## ITEMS

`Inventory.luau`, laid out like UPGRADES on the same `SectionWindow` and `UpgradeStage`. A kind of item is one entry in `Inventory.Sections` whose `list` turns the server's state into entries: tile, podium, rows, button. Choosing a tile only looks (`stage.turn`, a quick change of voxels); the button uses it, and once the server's state says so the voxels spell where it went (`stage.celebrate`). Words can only use the letters in `Morph`'s `FONT`.

Every entry lists all its real numbers as `rows`, as many as it has; the list scrolls. `compare` adds the difference from the one in use, green when better. A weapon that is not owned shows the level it would arrive at, as UPGRADES does. A row or tile that counts coins, bag space or damage sets `unit`, and `Amount.luau` draws the shared icon (`coin`, `bag`, `power`) beside the number. Use `Amount.new` for those numbers in any window.
