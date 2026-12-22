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
| Small news | `Hud.toast(message, tone, { kind = ... })` | a prize ticket; see [Pop-ups](hud.md#pop-ups) |
| Limit | `Ring.new(parent, size, color)` returns `root` and `set(share)` | a ring of blocks that empties clockwise: what is left of a whole. Boost badges (`Boosts.luau`); use it for cooldowns and caps |
| Big moment | `Hud.banner({ kind = ... })` | a marquee with bulbs; see [Pop-ups](hud.md#pop-ups) |
| Badge behind an icon | `Ticket.seal(parent, face, size, Badges.of({ ... }))` | the shape says what it is; see [Badges](hud.md#badges) |
| Bag picture | `Icons.bag(index)` | the bag's own icon, or the plain bag until it has one |
| Picture | `Art.new(name, props)`, `Art.tile(name, props)` | check `Art.ready(name)` and draw something plain when it says no |

Ready but not placed yet: `stage` (inside of a prize cabinet), `shelf` (lit board), `ticket` (list button). Grey pictures are tinted with `ImageColor3`.

**Adding a picture.** Frames are functions in `art/ui/kit.py`, voxel figures in `art/ui/scenes.py`. Run `python3 art/ui/build.py [name]` (needs numpy and Pillow), add the name to `src/shared/ArtIds.luau` as 0, and use it through `Art`.

**Uploading.** Import `art/ui/out/*.png` in Studio's Asset Manager, then put each Image id (not the Decal id) in `ArtIds.luau`. Nothing else changes.

See any screen without Studio: [previews](../guides/previews.md#screens).

## Labels

`src/client/Tag.luau` draws every label: a block-cut tag with an icon, a word and, when there is one, a number in a dark socket. Every trait and size has its own face colors and pixel trim (`THEMES`, keyed `trait_<id>` or `size_<id>`), stamped along the edges so it never covers the words. Rarity tags stay plain: Nate wants no squares on them.

- Kinds (color, icon, sparkle) are one line each in `KINDS`; a new label picks one or adds one. `Tag.rarity(name)`, `Tag.trait(id)` and `Tag.size(id)` fill in a toy's own.
- A new trait or size needs a `THEMES` entry. The trim hangs below the tag, so leave about half the tag's height under it.
- Show a toy's trait or size as a tag wherever it appears. Over a toy in the world, `Aura.sign` makes the billboard and `Tag.sign` dresses it (`src/client/Auras.luau` calls it).
- Center a row of tags under what it belongs to.
- A tag only says something that happened. The claw's reveal shows rarity, trait, size, double roll, machine bonus and new, first of its rarity or first win.
- Don't draw a label of your own with `Ui.box` and text. Specs use `tag =`, because tests read `kind = "..."` as a pop-up kind.
- The claw reveal has room for only half its labels between the corner pictures: a trait or size splits them into two rows.

## Preloading pictures

`src/client/Preload.luau` loads every picture in the background from the moment the title screen starts, in the order of `src/shared/Pictures.luau`: title, play screen, UPGRADES, ITEMS, SHOP, PRIZES, claw, BOOK, then the rest. Opening a window early moves its pictures to the front. PLAY never waits for it.

**Adding a picture**
- A new name or sheet in `IconIds`, `ArtIds`, `CardIds`, `ParticleIds` or `StoreIds.sheets`: nothing to do, it loads last. Name it in `Pictures.Groups` to load it with its screen.
- A new file of ids: add it to `sources` in `Pictures.luau`. `tests/preload.luau` fails on any picture id in the code that the list lacks.
- Draw it with `Icons.new`, `Icons.card` (traits and sizes), `Art.new` or `DealCard.art`: they show a stand-in while it loads. For your own ImageLabel call `Preload.cover(label, draw)`; `draw(label)` returns something finished-looking, never a blank box.
- A 3D preview: `ToyPreview.warm(id, trait)`, or `Preload.model(key, build)` for your own, makes its blocks ahead of time.

Roblox frees the texture of a picture nothing shows, even after `PreloadAsync` (staff, [DevForum](https://devforum.roblox.com/t/contentprovider-doesnt-preload-imagelabels/4039525), February 2026), so each one stays on screen as a 2 pixel dot at 0.99 transparency. All of them together are at most about 82 MB of texture; keep new sheets at 1024 px or less.

In Studio, `StudioCheck.run("Client")` lists `Seconds_<group>` since joining, `Wait_<window>` for each window opened, and pictures still blank on screen.

## ITEMS

`Inventory.luau`, laid out like UPGRADES on the same `SectionWindow` and `UpgradeStage`. A kind of item is one entry in `Inventory.Sections` whose `list` turns the server's state into entries: tile, podium, rows, button. Choosing a tile only looks (`stage.turn`, a quick change of voxels); the button uses it, and once the server's state says so the voxels spell where it went (`stage.celebrate`). Words can only use the letters in `Morph`'s `FONT`.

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

## Shine

`src/client/Shine.luau` makes things worth looking at glint: `Shine.group(holder)` gives `glint`, `sparkles`, `motes` and `chase` (lights round an edge); `Shine.burst` throws blocks once. All of it is square blocks on one clock that stops when nothing shines. Set `group.lit = false` for what is out of sight. "Reduce flashing" and reduced motion make nothing at all, and a change counts at once in an open window; and the particles setting sets the number of sparkles. Keep it for deals, prices and rewards: if everything shines, nothing does.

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
| Words too long for their space | `Anim.pan(obj, from, to, seconds)` in a clipped frame |
| Ongoing attention | `Anim.breathe(obj)`, `Anim.sway(obj)`, `Anim.stop(obj)`; `Anim.shimmer(obj)` is the sway for anything with stars or rays on it |
| Coins and other numbers | `Ui.setCoins(label, n)` or `Anim.count(label, n, format)` |
| Less motion | Roblox's own reduced motion setting, or `Anim.setReducedMotion(on)`; the game's Reduce flashing setting stops the sign flicker, `shimmer` and `drift` (`Anim.setCalm`), at once in an open window |

- Never rebuild a button because the coins changed: a worker changes them many times a second, and a press on a button that is replaced in between is lost. Update it in place (`setFace`, `label.Text`), or guard the rebuild with `Panels.changes()`. `tests/shop.luau` opens every window and fails if coins replace a button; add a new window to its list.
- Scaling grows from the AnchorPoint, so centre the anchor. Layouts (lists, grids) ignore it: animate a centred child, as `Anim.tile` does.
- An object that already has a `UIScale` can only be moved or rotated (`slide`, `sway`).
