# UI system and windows

The shared look, and every window that is not the play screen: title, settings, the book, preloading, icons and drawn frames.

**Read:** [ui](../reference/ui.md), [icons](../reference/icons.md) before adding or using one. The play screen is the [hud](hud.md) card; SHOP and UPGRADES are [shop](shop.md).

**Check:** `lune run tests/run`, `tests/preload`, `tests/shop` (it opens every window). Then draw it at desktop and phone size: [previews](../guides/previews.md#screens).

## Rules

- One design system: fonts, colors and one helper each for buttons, pop-ups and numbers. Nothing smooth and round; corners go in steps.
- Every screen works with mouse, touch and gamepad, at desktop and phone size.
- A new window reuses `Panels.frame`, `closeAndCoins` and `scroller`, as `Book.luau` does, in its own file.
- Update widgets in place. The state changes many times a second while a worker earns, and a button replaced between press and release never fires.
- Menus never wait on pictures (Nate): draw through `Icons`, `Art` or `Preload.cover`, which have stand-ins.

## Lessons

- Never key UI state by Instance in a weak table: Roblox drops entries for frames no script holds, and mid-fade ones stayed see-through. The mock cannot show this.
- Never put `AutomaticSize` on a frame whose child is sized by scale and reaches past it, as drawn rims do: Roblox grows it for ever. `Ui.pill` and `Ui.plate` size from the content row (`hug`). The previews do not show this either.
- A label over a drawn frame needs room: rims reach 3 px past a card, a window's cabinet 12 px (8 on phones).
- An `Anim.tile` body is white until you set its transparency.
- Grey art times yellow turns olive. Leave the face see-through in the picture and put a gradient from `Theme.Faces` behind it.
- A screen that is animating shut is still in the tree: tests skip buttons with `Interactable` off.
- Check icons at 28 px and on colored buttons. Things side by side in a list need one icon each.
- New icons never go on an uploaded sheet: they would count as ready and draw blank.

## Gaps

- No page for pets in the book; add a set in `src/shared/Codex.luau` when pets exist.
- `Icons.luau` still carries pixel art for icons whose sheets are now uploaded.

## Files

| File | Job |
|---|---|
| `src/shared/Fonts.luau` | The font for each use, chosen by Nate. The only place that names a font |
| `src/client/Theme.luau` | Colors and text effects: the only place for them |
| `src/client/Ui.luau` | Labels, buttons, windows, bars, plates |
| `src/client/Anim.luau` | All UI motion, and reduced motion |
| `src/client/Art.luau` | The drawn pictures |
| `src/client/Icons.luau` | Icons by name |
| `src/client/Pixel.luau` | Stepped boxes built from frames |
| `src/client/Panels.luau` | Window pieces every window is built from; the settings window |
| `src/client/Menu.luau` | Title screen |
| `src/client/Panorama.luau` | The camera tour behind it |
| `src/shared/Tour.luau` | Pure: the tour's stops |
| `src/client/Book.luau` | The collection book |
| `src/client/Settings.luau` | The player's choices, for any client script |
| `src/shared/Settings.luau` | What the settings menu offers |
| `src/client/Preload.luau` | Loads and keeps every picture |
| `src/shared/Pictures.luau` | Every picture, in the order players need it |
| `src/shared/ArtIds.luau` | Uploaded frame art |
| `src/shared/ArtSheet.luau` | Generated: slices of the frame art |
| `src/shared/IconIds.luau` | Uploaded icon sheets |
| `src/shared/IconSheet.luau` | Generated: where each icon is |
| `src/shared/IconPicture.luau` | An icon's picture, for screens and signs |
| `art/ui/` | Draws frames, figures and badges |
| `art/icons/` | Draws the icon set |
| `tools/ui-preview/` | Draws the game's real screens without Studio |
- The fonts chosen on 2026-12-22 (`src/shared/Fonts.luau`) have only been drawn in the previewer. In Studio check how Londrina, Rubik and Silkscreen sit in buttons, odds chips and phone counters: Roblox sizes fonts its own way.
- The voxel teleport and respawn have only run on the mock engine and in a film: check the hidden body, tools in hand, real avatars, and phone frame rate in Studio. Clothing and textured accessories have no readable color, so their cubes use skin or neon colors.
- The badge shapes and the pop-ups have not been seen in Studio with their uploaded pictures.
- The guide card (`Quest.luau`) has not been seen in Studio: SHOW ME turning the camera, the stamp, the drawer and a phone.
- The ticket health bar (hits left, toys waiting) has not been seen in Studio, nor has the see-through fix in `Anim.fade`.
- The sale's flying coins have only run on the mock and the previewer: check the pace, the sounds and a phone in Studio.
- The preloader has not been seen in Studio: whether pictures really stay loaded, how long each window waits on a fresh join, and memory on a phone.
- The play-screen layout and its `wallet`, `dock`, `coinpile` and `chevron` pictures have not been seen in Studio.
- The reworked conversations were seen in Studio with Rusty, Pip and Gus. Still to check: Penny, Max, Tilly and Nova, a phone, a controller and the two stacked prompts at a counter.
- The two menus (SHOP, UPGRADES), the six-button tray and the title's UPGRADES picture have not been seen in Studio.
- The frame art and logo are uploaded (`src/shared/ArtIds.luau`). The title was seen in Studio at its first three stops; the other stops, Reduce Motion, the return from PLAY and the drawn HUD have not been.
- All eight icon sheets are uploaded (ids in `IconIds.luau`); the HUD and shop were checked in Studio with the first four.
- Give things that sit side by side in a list one icon each. Bags sharing one picture could only be told apart by reading. New icons never go on an uploaded sheet: they would count as ready and draw blank.
- The book has no page for pets yet; add a set in `src/shared/Codex.luau` when pets exist. It has not been seen in Studio.
- No tutorial, and no music yet, so settings has no music volume.
