# UI

HUD, menus, shop, popups.

**Owns:** `src/client/Hud.luau`, `src/client/Ui.luau`, `src/client/Fx.luau`, `src/client/init.client.luau`

**Read:** [ui](../reference/ui.md), popup timings in [game-feel](../reference/game-feel.md)

**Check:** `lune run tests/run`, then look at it in Studio at desktop and phone sizes.

## Rules

- One design system. Use the fonts and colors in the reference, and one helper each for popups, buttons and numbers.
- Every screen works with mouse, touch and gamepad.

## Lessons

- Screenshot anything visual before calling it done; passing tests say nothing about looks.

## Gaps

- Toasts have no cap and repeats stack.
- No toy book or tutorial.
