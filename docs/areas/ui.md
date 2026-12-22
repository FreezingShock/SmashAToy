# UI

HUD, menus, shop, popups.

**Owns:** `src/client/Hud.luau`, `src/client/Ui.luau`, `src/client/Fx.luau`, `src/client/Inventory.luau`, `src/client/ToyPreview.luau`, `src/client/init.client.luau`, `src/client/Book.luau`

**Read:** [ui](../reference/ui.md), popup timings in [game-feel](../reference/game-feel.md)

**Check:** `lune run tests/run`, then look at it in Studio at desktop and phone sizes.

## Rules

- One design system. Use the fonts and colors in the reference, and one helper each for popups, buttons and numbers.
- Every screen works with mouse, touch and gamepad.

## Lessons

- Screenshot anything visual before calling it done; passing tests say nothing about looks.
- A new window reuses `Panels.frame`, `closeAndCoins` and `scroller`, as `Book.luau` does.

## Gaps

- Toasts have no cap and repeats stack.
- No tutorial.
- The book has no page for pets yet; add a set in `src/shared/Codex.luau` when pets exist. It has not been seen in Studio.
