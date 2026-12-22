# UI

HUD, menus, shop, popups.

**Owns:** `src/client/Hud.luau`, `src/client/Ui.luau`, `src/client/Fx.luau`, `src/client/Inventory.luau`, `src/client/ToyPreview.luau`, `src/client/init.client.luau`, `src/client/Book.luau`, `src/client/Icons.luau`, `src/shared/IconIds.luau`, `art/icons/`, `src/client/Settings.luau`, `src/shared/Settings.luau`, `src/client/Prompts.luau`, `src/client/PromptAnim.luau`, `src/shared/PromptStyles.luau`, `src/client/Actors.luau`, `src/client/Talk.luau`, `src/shared/Dialogue.luau`, `src/shared/Cast.luau`, `src/server/Npcs.luau`

**Read:** [ui](../reference/ui.md), [icons](../reference/icons.md) before adding or using an icon, popup timings in [game-feel](../reference/game-feel.md)

**Check:** `lune run tests/run`, then look at it in Studio at desktop and phone sizes.

## Rules

- One design system. Use the fonts and colors in the reference, and one helper each for popups, buttons and numbers.
- Every screen works with mouse, touch and gamepad.
- New sounds, shakes, particles and flashes read `src/client/Settings.luau` (its header shows how).

## Lessons

- A new conversation is data only: add a tree in `src/shared/Dialogue.luau` under the character's `Cast` id, at most three answers a node.
- Screenshot anything visual before calling it done; passing tests say nothing about looks.
- Check icons at 28 px and on colored buttons, not only large on dark.
- A new window reuses `Panels.frame`, `closeAndCoins` and `scroller`, as `Book.luau` does.

## Gaps

- Characters and dialogue have not been seen in Studio: camera framing, sizes on a phone, animation and the two stacked prompts at a counter.
- Icon sheets 1 to 5 are uploaded (ids in `IconIds.luau`); the HUD and shop were checked in Studio with the first four. Sheet 6 (one icon per bag) waits for its upload.
- Give things that sit side by side in a list one icon each. Bags sharing one picture could only be told apart by reading. New icons never go on an uploaded sheet: they would count as ready and draw blank.
- Toasts have no cap and repeats stack.
- No tutorial.
- The book has no page for pets yet; add a set in `src/shared/Codex.luau` when pets exist. It has not been seen in Studio.
- No music yet, so settings has no music volume.
