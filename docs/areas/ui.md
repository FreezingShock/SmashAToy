# UI

HUD, menus, shop, popups.

**Owns:** `src/client/Hud.luau`, `src/client/Ui.luau`, `src/client/Art.luau`, `src/client/Menu.luau`, `src/client/Panorama.luau`, `src/shared/Tour.luau`, `src/shared/ArtIds.luau`, `art/ui/`, `tools/ui-preview/`, `src/client/Anim.luau`, `src/client/Fx.luau`, `src/client/Inventory.luau`, `src/client/ToyPreview.luau`, `src/client/init.client.luau`, `src/client/Book.luau`, `src/client/Icons.luau`, `src/shared/IconIds.luau`, `art/icons/`, `src/client/Settings.luau`, `src/shared/Settings.luau`

**Read:** [ui](../reference/ui.md), [icons](../reference/icons.md) before adding or using an icon, popup timings in [game-feel](../reference/game-feel.md)

**Check:** `lune run tests/run`, then draw it with `tools/ui-preview` ([how](../reference/ui.md)), then look at it in Studio at desktop and phone sizes.

## Rules

- One design system. Use the fonts and colors in the reference, and one helper each for popups, buttons and numbers.
- Every screen works with mouse, touch and gamepad.
- New sounds, shakes, particles and flashes read `src/client/Settings.luau` (its header shows how).
- UI motion goes through `Anim.luau`; see [ui](../reference/ui.md#animation).

## Lessons

- Screenshot anything visual before calling it done; passing tests say nothing about looks.
- A screen that is animating shut is still in the tree: tests skip buttons with `Interactable` off.
- Check icons at 28 px and on colored buttons, not only large on dark.
- A new window reuses `Panels.frame`, `closeAndCoins` and `scroller`, as `Book.luau` does.

- Preview from the real code first: `tools/ui-preview` showed overlaps, cut-off words and a hidden tool label in seconds, before anyone opened Studio.
- A label over a drawn frame needs room: rims reach 3 px past a card, a window's cabinet 12 px (8 on phones).
- A frame that grows with its text (`AutomaticSize`) keeps its drawn plate and its row in separate children: a list or padding in the same frame moves or squeezes the plate.
- Phones keep a 42 px tool slot and scroll the bar. Shrinking slots to fit makes them too small to tap.

## Gaps

- `bar`, `notch`, `tag`, `badge` and `ribbon` still need uploading; plain shapes show until then.
- The other frame art and logo are uploaded (`src/shared/ArtIds.luau`). The drawn look and the title tour have not been seen in Studio.
- Icon sheets 1 to 5 are uploaded (ids in `IconIds.luau`); the HUD and shop were checked in Studio with the first four. Sheet 6 (one icon per bag) waits for its upload.
- Give things that sit side by side in a list one icon each. Bags sharing one picture could only be told apart by reading. New icons never go on an uploaded sheet: they would count as ready and draw blank.
- No tutorial.
- The book has no page for pets yet; add a set in `src/shared/Codex.luau` when pets exist. It has not been seen in Studio.
- No music yet, so settings has no music volume.
