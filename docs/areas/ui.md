# UI

HUD, menus, shop, popups.

**Owns:** `src/client/Hud.luau`, `src/client/Ui.luau`, `src/client/Fx.luau`, `src/client/init.client.luau`, `src/client/Icons.luau`, `src/shared/IconIds.luau`, `art/icons/`

**Read:** [ui](../reference/ui.md), [icons](../reference/icons.md) before adding or using an icon, popup timings in [game-feel](../reference/game-feel.md)

**Check:** `lune run tests/run`, then look at it in Studio at desktop and phone sizes.

## Rules

- One design system. Use the fonts and colors in the reference, and one helper each for popups, buttons and numbers.
- Every screen works with mouse, touch and gamepad.

## Lessons

- Screenshot anything visual before calling it done; passing tests say nothing about looks.
- Check icons at 28 px and on colored buttons, not only large on dark.

## Gaps

- Icon sheets are not uploaded, so only the 17 pixel art icons show in the game.
- Toasts have no cap and repeats stack.
- No toy book or tutorial.
