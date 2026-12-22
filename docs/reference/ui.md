# UI design system

Source of truth: the [design file](https://claude.ai/artifact/8snJYksyhZADdL6WU3opUi) (menu, side buttons and shop, desktop and phone). Nate asked for it on 2026-12-22: many good fonts, colorful text, neon glow, Roblox's newer text features. This page is the short version.

## Fonts (at most 4 on one screen)

| Use | Font | Asset id |
|---|---|---|
| Signs | Monoton | 12187374098 |
| Headings | Bungee Inline | 12187370000 |
| Buttons, prices | Luckiest Guy | |
| Hit words | Bangers | |
| Names | Fredoka One | |
| Hints, timers | Press Start 2P | |
| Sentences | Nunito | |

## Color meaning

lime play and buy · cyan equip and prizes · yellow coins and titles · pink brand and shop · orange tools · violet toy book and settings · red close and danger · grey unavailable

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
| Slide in without resizing | `Anim.slide(obj, Vector2.new(0, 40))` |
| Something changed, or "no" | `Anim.punch(obj)`, `Anim.wiggle(obj)`, `Anim.shake(obj)` |
| Ongoing attention | `Anim.breathe(obj)`, `Anim.sway(obj)`, `Anim.stop(obj)` |
| Coins and other numbers | `Ui.setCoins(label, n)` or `Anim.count(label, n, format)` |
| Less motion | Roblox's own reduced motion setting, or `Anim.setReducedMotion(on)`; the game's Reduce flashing setting stops the sign flicker (`Anim.setCalm`) |

- Scaling grows from the AnchorPoint, so centre the anchor. Layouts (lists, grids) ignore it: animate a centred child, as `Anim.tile` does.
- An object that already has a `UIScale` can only be moved or rotated (`slide`, `sway`).
