# Play screen

How each piece on the play screen works. Shared looks (tickets, buttons, fonts, colors) are in [ui](ui.md); filming and drawing them is in [previews](../guides/previews.md). All positions are in `src/shared/HudLayout.luau`, and `tests/hud.luau` checks that nothing overlaps.

## What sits where

The top right column (below), the toy's health bar top centre, the [chat](chat.md) top left, the menu tray under it, then the guide card, tool name, bag and hotbar along the bottom. Pop-ups sit under the health bar, or at the bottom while a window is open (the shop, with `notices`, has its own spot).  The player list is bottom right ([players](players.md)).

## The top right

One column, every plate as wide as the coins: coins and gear, bag, claw tickets (time to the next), capsules (a dot per toy toward the next), fuses once the cannon is built, then a chip per kind of Core carried. All sit on `CounterPlate.luau`; a new count is a `CountRow.luau`. The bag turns gold near full, red when full. A "+500" tag says what the coins just moved by, and `Gains.luau` shows "+12" left of the bag while parts fly in.

Left of the column, `Boosts.luau` stacks a card per one-use buy (a green USE key with how many; the whole card presses) and per running boost (what it does, time left, a bar). Six to a column, two on a phone, then another. Phone rows are short, clear of the road (`tests/hud.luau`).

## The toy's health bar

`src/client/ToyHud.luau` is a ticket like the pop-ups, in the toy's rarity color (Common uses slate). `src/client/Ticket.luau` draws the shared pieces: body, seal, tear line, loud numbers; change the look there and both follow.

- Coming near the pad (or a toy landing on it) every piece arrives on its own: the seal spins down, the card unrolls out of it, then the toy, words, tear line, hit count, health bar (stretches, drops its blocks, fills and counts up), smash meter and labels, in about a second. Walking off or losing the toy sends them away last in, first out, in about 0.7 s, then hides the ticket. Timings are `arrive` and `depart` in `ToyHud.luau`; each piece has its own `Anim.cell`, so its entrance fights nothing. Reduced motion shows and hides at once.
- Ten blocks, each a tenth. It empties when only the Core is left (`toy.core`), because that is when the toy counts as smashed.
- One row over the bar: rarity at the left, breaking power at the right, the name centered over the bar in what they leave. A name too long for that slides back and forth (`Anim.pan`); with reduced motion it shrinks to fit.
- A toy breaking is said on this ticket, not in a pop-up (`smashed`, from the server's `core` message through `Hud.smashed`): SMASHED! stamps onto the full bar, the line over it says what to do, the stub shows the Core (a check for a Keeper), and confetti bursts from the bar's ends. With nothing waiting it stays 2.4 s and leaves. The next toy may land at once: SMASHED! holds the card for 0.85 s, or less if that toy is hit, then the card turns into that toy's and its bar fills up (`LEAST`, `HOLD`). Far from the pad (a friend finished it) the ticket comes in to say it.
- HITS LEFT is an estimate from the weapon in hand, its level, passes and boosts (`src/shared/HitsLeft.luau`, on the server's own damage rules). It never goes up after a hit. Each cut has a share for the pieces that fall by themselves; a new cut needs its own, and `tests/breaking.luau` fails without it.
- The ticket keeps the same margin left and right of the bar, so the name, the bar, the smash meter and the labels all share the middle of the screen. Keep it so.
- The smash meter (`src/client/SmashMeter.luau`) hangs on the ticket's bottom rim, in the toy's color, and shows whenever a toy is up. From 75% it turns red with a gold rim and says ALMOST FRENZY!. A frenzy has no pop-up: FRENZY! stamps in with sparks (sound in `Messages/Smash`), then SMASH FASTER! (EVERYONE FASTER! with company) over a draining clock, a blink for the last 3 s, then FRENZY OVER. `Hud.meter` feeds it every frame; "Reduce flashing" stops the flashing.
- Under that, one centered row: the toys waiting (`#state.stash`), then trait and size.

## The hotbar

`src/client/Hotbar.luau`. Ten slots a page, keys 1 to 9 and 0; Q and E (or `-` and `=`), the arrows, a swipe or the D-pad turn the page, and L1 and R1 step through every tool with the page following. E stays with a proximity prompt while one is in reach (`Prompts.holds`), and neither letter works while typing, in a window, a conversation or a claw game. The gold plate walks through each slot on its way to the tool in hand. The name tag sits on the tray's edge, inside the band `HudLayout.toolName` keeps under the guide card.

## The goal trail

[Its own page](goal-trail.md): colors, the way it takes, where it ends and what it costs.

## The guide card

`src/client/Quest.luau` draws it: a small ticket in the step's color: words, progress, one button (SHOW ME turns the camera and swells and speeds up the trail, PLAY opens the ODDS window at the machine, MY ARCADE when far, ITEMS when a toy waits). Parts fly to whoever smashed (`server/Pickup`): fetch only for an empty bag or a left Core. After a new player's first sale it goes to the claw, whatever is left (`Goals.luau`). Until the first win, outside your room the card and trail say "Go to your Red Arcade!" with MY ARCADE. When a ticket pays the next play, the card reads FREE PLAY, 3 TICKETS. Once the claw's next step (or a build button) is affordable, after the first claw win, the card is on UPGRADE: the trail leads there and the button says UPGRADE at the sign. Short of it, the WIN card's bar counts the coins TO UPGRADE. Tapping the card opens the loop and the next unlock: the claw's next step, then the cheapest thing left. The strip on top of the card shows WIN, SMASH, SELL, UPGRADE, each a picture and its name (current yellow, done checked). From the first upgrade the road takes its place (Nate): a panel, wider than the card, with what is next in large letters ("NEXT: RARE III MACHINE" and its price, green and "UPGRADE" once affordable) over the bar (`RoadBar.luau`, `shared/Road.luau`): an equal increment for each claw rarity and rebirth last, its picture centered over its name, a block per machine stage, where you are in a cream rim. The ROAD button beside the card (V, or R3) shows and hides it with an animation; the choice is the `road` setting, saved with the player. A press on the panel opens PROGRESS (`RoadWindow.luau`): the bar, rarity cards, rebirth, those past Divine and the collection bars. The drawer hides both. First round: SMASH, SELL, WIN, UPGRADE. `client/FirstView` taps each new step. Menu buttons, the sprint bar and the player list come over 4 claw plays (`Stages.button`). The counter sells on walking up (`Sales.walkUp`). Words: `src/shared/Goals.luau`. The `guide` setting hides card and trail.

## Pop-ups

Both are drawn by `src/client/Popups.luau`. Every kind (color, icon, heading, sound, sparkle) is one line in `src/shared/Notices.luau`; a new message picks a kind or adds one. Name the thing it is about (`tool`, `bag`, `toy`, `worker`, `item`, `machine`, `boost`) and it shows that thing's own picture. Give coins as `amount`, never inside the sentence.

- **Ticket** (server `toast`, client `Hud.toast`): the seal stamps down, the ticket rolls out, and it rolls back up to leave. Two at once (one beside the banner); the rest wait. A repeat counts up, and sales add their coins together.
- **Marquee** (`Hud.banner`): one at a time, under the health bar, so the player stays in view. `level` 1 to 3 sizes it; a sale works its own out from the coins already held. With a window open it becomes a ticket.
- Until a new player's first sale there is one ticket at a time, none beside the banner, and kinds marked `sold` in `Notices` (finds: charms, worker tickets, book news) wait for the sale, so nothing covers the first smash. After it too, finds are said one at a time, never a find ticket beside a find on the marquee.
- News during the claw game waits until it ends. Times are `Config.Popups`, sizes `HudLayout.pop`, checks `tests/popups.luau`.

## Badges

The shape behind an icon is decided in `src/shared/Badges.luau` and nowhere else: each rarity has its own, plainer to grander, each character has its own, and every kind of notice and step of the guide card has one that fits. A screen says what the badge is about (`rarity`, `character`, `worker`, `step` or `kind`) and `Badges.of` answers. The setter that `Ticket.seal` returns takes a color and, if it changes, a shape.

A new shape is one 24 x 24 drawing in `art/ui/badges.py`, told apart by its outline (the icon hides the middle). Keep its window centered on the drawing (`WELLS`), or the icon sits outside it. Run `python3 art/ui/build.py badges badges_face`; both sheets are then uploaded again (they hold 36, and have 26). While either has no id every badge is the star (`tests/badges.luau`).

## Coins after a sale

A sale is one show in two places. Its size (0 to 1) comes from `CoinFlight.size`: how full the bag was, and the payout. The server sends `at` (where the parts go) and `full` with `sold`.

- **World** (`src/client/SaleShow.luau`, seen by the seller only): parts in the colors picked up last fly from the player to the counter, coins burst out of it and fly back, and coins fall round the player. Its particles are the `sale_*` effects.
- **Screen** (`Hud.sale(earned, total, size, wait)`): coins burst from the middle, rain over the whole screen, bounce, and fly into the counter, which ticks up as each lands. `src/shared/CoinFlight.luau` is the paths and limits (320 coins in the biggest sale, 170 at once; phones 150 and 80), `src/client/CoinFly.luau` draws them with reused icons under the counter.

Coins wait in a queue. When frames run slow or the limit is reached, a waiting coin hands its worth to the next one, so the show thins out and the total stays exact. Nothing holds the player. Opening a window drops the coins and shows the real total. With Reduce Motion the counter only rolls up, after one burst at the shop; with particles off there is no show.

## ITEMS

`Inventory.luau`, laid out like UPGRADES on the same `SectionWindow` and `UpgradeStage`. A kind of item is one entry in `Inventory.Sections` whose `list` turns the server's state into entries: tile, podium, rows, button. Choosing a tile only looks (`stage.turn`, a quick change of voxels); the button uses it, and once the server's state says so the voxels spell where it went (`stage.celebrate`). Words can only use the letters in `Morph`'s `FONT`.

Every entry lists all its real numbers as `rows`, as many as it has; the list scrolls. `compare` adds the difference from the one in use, green when better. A weapon that is not owned shows the level it would arrive at, as UPGRADES does. A row or tile that counts coins, bag space or damage sets `unit`, and `Amount.luau` draws the shared icon (`coin`, `bag`, `power`) beside the number. Use `Amount.new` for those numbers in any window.
