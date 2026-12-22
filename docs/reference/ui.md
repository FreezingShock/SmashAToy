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
