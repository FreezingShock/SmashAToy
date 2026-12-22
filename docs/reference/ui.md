# UI design system

Source of truth: the [design file](https://claude.ai/artifact/8snJYksyhZADdL6WU3opUi) (menu, side buttons and shop, desktop and phone). Nate asked for it on 2026-12-22: many good fonts, colorful text, neon glow, Roblox's newer text features. This page is the short version.

## The look: arcade cabinet

Everything is cut from square blocks, like the toys: corners go in steps, never curves.

| Piece | Use | Notes |
|---|---|---|
| Window | `Panels.frame`, or `Ui.window` without a header | thick cabinet, neon tube and corner brackets in the screen's color, bulbs, arcade carpet |
| Card | `Ui.card(props, color)` returns the card and a setter for its rim | any item, toy, row or pop-up |
| Rim only | `Ui.rim(frame, color)` returns the setter | for a frame you already have; the frame needs `Ui.round(9, frame)` |
| Button | `Ui.button`, `Ui.sideButton` | the color and dark lip come from `Theme.Faces` |
| Bar, coins | `Ui.bar`, `Ui.coins` | block-cut bar in a metal frame, gold-rimmed wallet |
| Label | `Tag.new(parent, spec, textSize)` | pixel tag for every rarity, trait, size, bonus, name and badge; see [Labels](#labels) |
| One-line plate | `Ui.pill(props, height, color)` returns the plate and its row | coins, the next step |
| Small news | `Hud.toast(message, tone, { kind = ... })` | a prize ticket; see [Pop-ups](#pop-ups) |
| Limit | `Ring.new(parent, size, color)` returns `root` and `set(share)` | a ring of blocks that empties clockwise: what is left of a whole. Boost badges (`Boosts.luau`); use it for cooldowns and caps |
| Big moment | `Hud.banner({ kind = ... })` | a marquee with bulbs; see [Pop-ups](#pop-ups) |
| Badge behind an icon | `Ticket.seal(parent, face, size, Badges.of({ ... }))` | the shape says what it is; see [Badges](#badges) |
| Bag picture | `Icons.bag(index)` | the bag's own icon, or the plain bag until it has one |
| Picture | `Art.new(name, props)`, `Art.tile(name, props)` | check `Art.ready(name)` and draw something plain when it says no |

Ready but not placed yet: `stage` (inside of a prize cabinet), `shelf` (lit board), `ticket` (list button). Grey pictures are tinted with `ImageColor3`.

**Adding a picture.** Frames are functions in `art/ui/kit.py`, voxel figures in `art/ui/scenes.py`. Run `python3 art/ui/build.py [name]` (needs numpy and Pillow), add the name to `src/shared/ArtIds.luau` as 0, and use it through `Art`.

**Uploading.** Import `art/ui/out/*.png` in Studio's Asset Manager, then put each Image id (not the Decal id) in `ArtIds.luau`. Nothing else changes.

**Previewing without Studio.** Real screens, drawn from the game's own code on the test engine:

```
npm i @fontsource/{monoton,bungee-inline,luckiest-guy,londrina-solid,teko,bangers,silkscreen,nunito,lora,fredoka-one} three esbuild   # once, outside the repo
export UI_FONTS=<that folder>/node_modules
lune run tools/ui-preview/dump /tmp/ui.json            # add "plain" for the look before the upload
node tools/ui-preview/render.mjs /tmp/ui.json /tmp/ui [screen,screen]
lune run tools/ui-preview/world /tmp/world.json        # the arcade, and the title's camera stops
node tools/ui-preview/world.mjs /tmp/world.json /tmp/tour
```

It is close to Roblox, not exact: check text fit and glow in Studio.

## Preloading pictures

`src/client/Preload.luau` loads every picture in the background from the moment the title screen starts, in the order of `src/shared/Pictures.luau`: title, play screen, UPGRADES, ITEMS, SHOP, PRIZES, claw, BOOK, then the rest. Opening a window early moves its pictures to the front. PLAY never waits for it.

**Adding a picture**
- A new name or sheet in `IconIds`, `ArtIds`, `CardIds`, `ParticleIds` or `StoreIds.sheets`: nothing to do, it loads last. Name it in `Pictures.Groups` to load it with its screen.
- A new file of ids: add it to `sources` in `Pictures.luau`. `tests/preload.luau` fails on any picture id in the code that the list lacks.
- Draw it with `Icons.new`, `Icons.card` (traits and sizes), `Art.new` or `DealCard.art`: they show a stand-in while it loads. For your own ImageLabel call `Preload.cover(label, draw)`; `draw(label)` returns something finished-looking, never a blank box.
- A 3D preview: `ToyPreview.warm(id, trait)`, or `Preload.model(key, build)` for your own, makes its blocks ahead of time.

Roblox frees the texture of a picture nothing shows, even after `PreloadAsync` (staff, [DevForum](https://devforum.roblox.com/t/contentprovider-doesnt-preload-imagelabels/4039525), February 2026), so each one stays on screen as a 2 pixel dot at 0.99 transparency. All of them together are at most about 82 MB of texture; keep new sheets at 1024 px or less.

See the stand-ins with `lune run tools/ui-preview/dump /tmp/ui.json loading`. In Studio, `StudioCheck.run("Client")` lists `Seconds_<group>` since joining, `Wait_<window>` for each window opened, and pictures still blank on screen.

## HUD layout

`src/shared/HudLayout.luau` says where the toy health bar, hotbar and bag sit on desktop, tablet and phone; change positions there, and `tests/hud.luau` checks that nothing overlaps. `tools/ui-preview` draws the health bar as `hud-busy` and `hud-tablet`.

**The toy's health bar** (`src/client/ToyHud.luau`) is a ticket like the pop-ups, in the toy's rarity color (Common uses slate). `src/client/Ticket.luau` draws the shared pieces: body, seal, tear line, loud numbers; change the look there and both follow.

- Ten blocks, each a tenth. It empties when only the Core is left (`toy.core`), because that is when the toy counts as smashed.
- HITS LEFT is the voxels left divided by what the player's last hit took off (`toy.lastHit`, hanging pieces included; workers' hits don't count). It reads `?` until the first hit on a toy.
- Under it: `Hud.meter(share, text, color)` for the smash meter, the toys waiting (`#state.stash`), then trait and size.

## Labels

`src/client/Tag.luau` draws every label: a block-cut tag with an icon, a word and, when there is one, a number in a dark socket. Rarity tags wear one gem per step of the ladder.

- Kinds (color, icon, sparkle) are one line each in `KINDS`; a new label picks one or adds one. `Tag.rarity(name)`, `Tag.trait(id)` and `Tag.size(id)` fill in a toy's own.
- A tag only says something that happened. The claw's reveal shows rarity, trait, size, double roll, machine bonus and new, first of its rarity or first win.
- Don't draw a label of your own with `Ui.box` and text.

## Pop-ups

Both are drawn by `src/client/Popups.luau`. Every kind (color, icon, heading, sound, sparkle) is one line in `src/shared/Notices.luau`; a new message picks a kind or adds one. Name the thing it is about (`tool`, `bag`, `toy`, `worker`, `item`, `machine`, `boost`) and it shows that thing's own picture. Give coins as `amount`, never inside the sentence.

- **Ticket** (server `toast`, client `Hud.toast`): the seal stamps down, the ticket rolls out, and it rolls back up to leave. Three at once (two on phones, one beside the banner); the rest wait. A repeat counts up, and sales add their coins together.
- **Marquee** (`Hud.banner`): one at a time, under the health bar, so the player stays in view. `level` 1 to 3 sizes it; a sale works its own out from the coins already held. With a window open it becomes a ticket.
- News during the claw game waits until it ends. Times are `Config.Popups`, sizes `HudLayout.pop`, checks `tests/popups.luau`.

Film them without Studio: `lune run tools/ui-preview/popups /tmp/pop.json [phone]`, then `node tools/ui-preview/popups.mjs /tmp/pop.json /tmp/pop` (a list such as `huge-sale+45` gives stills).

## Badges

The shape behind an icon is decided in `src/shared/Badges.luau` and nowhere else: each rarity has its own, plainer to grander, each character has its own, and every kind of notice and step of the guide card has one that fits. A screen says what the badge is about (`rarity`, `character`, `worker`, `step` or `kind`) and `Badges.of` answers. The setter that `Ticket.seal` returns takes a color and, if it changes, a shape.

A new shape is one drawing in `art/ui/badges.py`: 24 x 24 blocks, told apart by its outline because the icon hides the middle. Keep its window centered on the drawing (`WELLS`), or the icon sits outside it. Run `python3 art/ui/build.py badges badges_face`; both sheets are then uploaded again (they hold 36, and have 26). While either has no id every badge is the star. `tests/badges.luau` checks that nothing is missing or shared. To see them all: `lune run tools/ui-preview/badges /tmp/b.json`, then `node tools/ui-preview/render.mjs /tmp/b.json /tmp/b`.

## The play screen

`src/shared/HudLayout.luau` holds every position: coin counter, gear and bag count top right, the boost rings under them, the toy's health bar top centre, the menu tray left, then the guide card, tool name, bag and hotbar along the bottom. Pop-ups sit under the health bar, or at the bottom while a window is open. `HudParts.luau` draws the counter and tray. Roblox's player list is off so it does not cover the coins.

## The hotbar

`src/client/Hotbar.luau`. Ten slots a page, keys 1 to 9 and 0; `-` and `=`, the arrows, a swipe or the D-pad turn the page, and L1 and R1 step through every tool with the page following. The gold plate walks through each slot on its way to the tool in hand. The name tag sits on the tray's edge, inside the band `HudLayout.toolName` keeps under the guide card. `tools/ui-preview` draws the second page as `hud-page2`.

## The guide card

`src/client/Quest.luau` draws it: a ticket in the step's color with WIN, SMASH, GRAB, SELL, a progress bar and one button (SHOW ME turns the camera and swells the trail, PLAY opens PRIZES at the machine, MY ROOM when far, ITEMS when a toy waits). Tapping the card opens the loop and the next unlock. All words and rules are in `src/shared/Goals.luau`; change them there (`tests/goals.luau`). The settings switch `guide` hides the card and the trail.

## Coins after a sale

`Hud.sale(earned, total)` throws coins from the middle of the screen into the counter, which ticks up as each lands. `src/shared/CoinFlight.luau` is the paths and counts (40 at most, 22 on phones, half that on slow frames), `src/client/CoinFly.luau` draws them with reused icons under the counter. With Reduce Motion or particles off the counter only rolls up. Opening a window drops the coins and shows the real total.

## Voxel teleport

`Teleport.go(player, cframe)` in `src/server/Teleport.luau` is the only way to move a player who can see it: MY ROOM, the guide card and characters all use it. The client breaks the body into cubes and closes a voxel cover above every menu that makes a picture (`src/client/Teleport.luau`), the server moves the player behind it once the place has loaded, and both run backwards. Dying and coming back uses the same cover; the respawn takes `Warp.Respawn` seconds. Pressing again is safe at any moment. Times and paths are in `src/shared/Warp.luau`, checks in `tests/teleport.luau`. Reduced motion, or Particles off, gives a plain fade.

The pictures are `src/shared/WarpArt.luau`: mostly a random toy saying something on a trip (every toy in `Shared/Toys` takes part by itself), mostly a joke death screen after dying, never the same twice running. Add one as rows of letters in `WarpArt.List`; its header says how. The closed picture stays `Warp.Look` seconds, and pressing again skips that wait.

`src/client/VoxelScreen.luau` is the cover on its own, for any frame (its header shows how).

Film it: `lune run tools/ui-preview/teleport /tmp/tp [phone|desktop] [seed]`, draw the play screen with `render.mjs`, then `node tools/ui-preview/teleport.mjs /tmp/tp`.

## Conversations

`src/client/Talk.luau` draws a ticket (`Ticket.luau`) along the bottom with the speaker's seal and name, the answers as `Ui.button`s above its right end, and a small Leave button that fills up as the player walks off. The character stands left of the middle, clear of all of it.

- **Lines and answers** are data in `src/shared/Dialogue.luau`; its header has the rules: 90 letters a line, 19 a button, `*stars*` for one gold word, an icon of the thing the answer is about, no goodbye answers. `tests/run.luau` checks them.
- **Answer colors**: yellow sells, lime goes or upgrades, orange tools, cyan bags, violet talk, grey back.
- **Camera angles** are `src/shared/TalkShot.luau`: `hello`, `tell`, `close`, `wide`. A node picks one with `shot`. If a wall or prop is in the way it films from the other side, then moves in.
- **Speaker's seal and color**: `icon` and `color` in `src/shared/Cast.luau`.

See every conversation over the real map, desktop and phone: `bash tools/ui-preview/talk.sh /tmp/talk [penny,gus]` (setup as in Previewing).

## Title screen

`Menu.luau` draws it and `Panorama.luau` flies the camera behind it. The stops are in `src/shared/Tour.luau`, worked out from `MapLayout.json` and the player's room, so they follow the map; a test keeps them indoors and out of the machines. The server loads the map around the next stop (`tour`). Reduced motion holds one still view.

## Fonts

Nate chose the font for each use on 2026-12-22, after seeing mock-ups. It lives in `src/shared/Fonts.luau` only; screens read it as `Theme.Fonts`, signs in the world directly. Never name a font anywhere else.

| Use | Role | Font | Asset id |
|---|---|---|---|
| Window titles | `sign` | Monoton | 12187374098 |
| Headers | `heading` | Bungee Inline | 12187370000 |
| Coins, prices, counts, percentages, timers | `value` | Teko Bold | 12187376174 |
| Buttons, side labels | `button` | Londrina Solid Heavy | 113086061264643 |
| Hit words | `hit` | Bangers | |
| Item names, world signs | `name` | Fredoka One | |
| Small hints | `hint` | Silkscreen | 12187371840 |
| Sentences | `body` | Nunito Bold | |
| Character talk | `talk` | Lora SemiBold | 12187366657 |

`Ui.button` switches to `value` by itself when its text is only a number or price. Teko is small for its TextSize, so `Ui.text` and `Ui.value(label, size)` enlarge it (`Theme.Value`): write the size you would give any other font, and pass a TextScaled number's limit through `Ui.valueSize`. A number gets `value`, never `hint`: Silkscreen's 4 looks like a 9 when small. To compare fonts, add a set to `tools/ui-preview/fonts.json` and give its name to `dump`, `talk` or `popups` as the last argument.

## Color meaning

lime play and buy · cyan equip and prizes · yellow coins, titles and upgrades · pink brand and shop · orange tools · violet toy book and settings · red close and danger · grey unavailable

Colored words in a sentence: `src/client/Rich.luau`, with RichText on. `Rich.tone(hue)` is a name in its item's color, `Rich.marks(text, color)` picks out the numbers and words like "double", `Rich.paint` does one word. In the shop: coins gold, time blue, gains green, tools orange, old prices red.

Rarity colors come from `src/shared/Rarity.luau`. Put a rarity name on a solid plate: Rare and Epic text is too dark on a loose background.

## Roblox limits (checked 2026-12-22)

- `UIShadow` with Mode = Text gives a real text glow. Outlines cast no glow.
- Shadow color is ignored when RichText is on.
- Stay under 100 shadows and 300 strokes on screen.
- There is no letter spacing.

Sources: Roblox DevForum threads 4934553 and 4846594 (gradients).

## Animation

All UI motion lives in `src/client/Anim.luau`. Call it; don't make UI tweens of your own. World motion (claw, effects) is not covered.

Free, with nothing to call:
- `Ui.button` and `Ui.sideButton`: hover, press, release, gamepad selection.
- `Ui.window`: pops in when made and whenever `Visible` turns on.
- `Ui.bar`: glides to its new fill.

| Need | Call |
|---|---|
| Clickable card, chip or slot | `Anim.tile(props, feel)` returns the button and a centred body for the visuals |
| Your own button shape | `Anim.button(button, body, feel)` |
| Open or close something | `Anim.open(obj)`, `Anim.close(obj)` (destroys), `Anim.show(obj)`, `Anim.hide(obj)` |
| Items arriving in turn | `Anim.stagger(list)`, only for new content, not every redraw |
| Stamp down, spin away | `Anim.stamp(obj, from, turn)`, `Anim.unstamp(obj)` |
| Roll a strip out or up, switch a sign off | `Anim.roll(obj, width)`, `Anim.switchOff(obj, done)` |
| Glide to a new place | `Anim.moveTo(obj, position)` |
| Slide in without resizing | `Anim.slide(obj, Vector2.new(0, 40))` |
| Something changed, or "no" | `Anim.punch(obj)`, `Anim.wiggle(obj)`, `Anim.shake(obj)` |
| Ongoing attention | `Anim.breathe(obj)`, `Anim.sway(obj)`, `Anim.stop(obj)` |
| Coins and other numbers | `Ui.setCoins(label, n)` or `Anim.count(label, n, format)` |
| Less motion | Roblox's own reduced motion setting, or `Anim.setReducedMotion(on)`; the game's Reduce flashing setting stops the sign flicker (`Anim.setCalm`) |

- Never rebuild a button because the coins changed: a worker changes them many times a second, and a press on a button that is replaced in between is lost. Update it in place (`setFace`, `label.Text`), or guard the rebuild with `Panels.changes()`. `tests/shop.luau` opens every window and fails if coins replace a button; add a new window to its list.
- Scaling grows from the AnchorPoint, so centre the anchor. Layouts (lists, grids) ignore it: animate a centred child, as `Anim.tile` does.
- An object that already has a `UIScale` can only be moved or rotated (`slide`, `sway`).
