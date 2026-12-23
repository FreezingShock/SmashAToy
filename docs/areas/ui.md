# UI system and windows

The shared look, and every window that is not the play screen: title, settings, the book, preloading, icons and drawn frames.

**Read:** [ui](../reference/ui.md), [icons](../reference/icons.md) before adding or using one. The play screen is the [hud](hud.md) card; SHOP and UPGRADES are [shop](shop.md).

**Check:** `bash tools/test.sh run title loading changelog art animations bags book preload shop tooltips` (`shop` opens every window; `tooltips` draws every tooltip). Then draw it at desktop and phone size: [previews](../guides/previews.md#screens).
**Check:** `bash tools/test.sh run art animations bags book changelog preload shop` (`shop` opens every window). Then draw it at desktop and phone size: [previews](../guides/previews.md#screens).

## Rules

- One design system: fonts, colors and one helper each for buttons, pop-ups and numbers. Nothing smooth and round; corners go in steps.
- Every screen works with mouse, touch and gamepad, at desktop and phone size.
- A window wears its dock button's color: SHOP pink, UPGRADES gold, PRIZES cyan, BOOK and SETTINGS violet, ITEMS orange.
- A window opened over the title shuts back to it (`Hud.open`, `Hud.closePanel`); only PLAY leaves the title (Nate).
- The loading screen stays until `Hud.setState` sets the player's `TitleReady` (20 s at most). It can use nothing from the game at start.
- A new window reuses `Panels.frame`, `closeAndCoins` and `scroller`, as `Book.luau` does, in its own file.
- Anything new that a player can point at gets `Tooltip.attach`, with its words in `Tips.luau` ([how](../reference/tooltips.md)). Never build a second hover card.
- Update widgets in place. The state changes many times a second while a worker earns, and a button replaced between press and release never fires.
- Menus never wait on pictures (Nate): draw through `Icons`, `Art` or `Preload.cover`, which have stand-ins.

## Lessons

- `Camera.ViewportSize` leaves out a phone's notch. Anything that must fill the glass uses the `AbsoluteSize` of a ScreenGui with `ScreenInsets.None`; the teleport left a bare strip in Studio until it did. On a normal page use `Ui.cover`: Roblox also cuts a ScreenGui at the safe area, however wide the frame, unless `ClipToDeviceSafeArea` is off, as it is on the play screen's.
- A mock player is a newcomer (0 coins), so the title is slim until a suite sells something.
- Tests press title buttons by name (`Title_book`): a badge's number joins the button's words, so `^ BOOK$` stops matching.
- `Camera.ViewportSize` leaves out a phone's notch. Anything that must fill the glass uses the `AbsoluteSize` of a ScreenGui with `ScreenInsets.None`; the teleport left a bare strip in Studio until it did.
- Never key UI state by Instance in a weak table: Roblox drops entries for frames no script holds, and mid-fade ones stayed see-through. The mock cannot show this.
- Never put `AutomaticSize` on a frame whose child is sized by scale and reaches past it, as drawn rims do: Roblox grows it for ever. `Ui.pill` and `Tag.new` size from the content row (`hug`). The previews do not show this either.
- A label over a drawn frame needs room: rims reach 3 px past a card, a window's cabinet 12 px (8 on phones).
- An `Anim.tile` body is white until you set its transparency.
- Grey art times yellow turns olive. Leave the face see-through in the picture and put a gradient from `Theme.Faces` behind it.
- A screen that is animating shut is still in the tree: tests skip buttons with `Interactable` off.
- Check icons at 28 px and on colored buttons. Things side by side in a list need one icon each.
- New icons never go on an uploaded sheet: they would count as ready and draw blank.

## Changelog

- One game change merged into `integration` = one version; nobody writes entries. `tools/studio/sync.sh` rebuilds the list before every Studio test, so pull requests leave the data file alone and never conflict on it.
- A major update (second number) is a pull request titled `Major: <name>`, or a row in `tools/changelog/releases.json`. `hide` there keeps internal work out of the list.
- The pull request title is what players read: write it for them.

- The history needs a full clone: `build.py` leaves the list alone in a shallow one, as in a fresh cloud container (`git fetch --unshallow`).

## Gaps

- `icons_9.png` (the update icons) is uploaded but not yet seen drawing: it may still be in Roblox's moderation, and pixel stand-ins show until it loads.
- No page for pets in the book; add a set in `src/shared/Codex.luau` when pets exist.
- `Icons.luau` still carries pixel art for icons whose sheets are now uploaded.

## Files

| File | Job |
|---|---|
| `src/server/Features/Choices.luau` | Messages: settings, sound picks |
| `src/shared/Fonts.luau` | The font for each use, chosen by Nate. The only place that names a font |
| `src/client/Theme.luau` | Colors and text effects: the only place for them |
| `src/client/Ui.luau` | Labels, buttons, windows, bars, plates |
| `src/client/Amount.luau` | A number with its icon: coins, bag space, damage |
| `src/client/Tooltip.luau` | The one tooltip: hover, hold, tap, selection, and where the card goes |
| `src/client/TooltipCard.luau` | How a tooltip looks and moves |
| `src/client/Tips.luau` | What the shared tooltips say |
| `src/client/Tag.luau` | Every label: rarity, trait, size, bonus, name, badge |
| `src/client/Anim.luau` | All UI motion, and reduced motion |
| `src/client/Art.luau` | The drawn pictures |
| `src/client/Icons.luau` | Icons by name |
| `src/client/Pixel.luau` | Stepped boxes built from frames |
| `src/client/Panels.luau` | Window pieces every window is built from; the settings window |
| `src/client/Menu.luau` | Title screen |
| `src/first/Loading.client.luau` | The loading screen, from ReplicatedFirst |
| `src/client/TitlePages.luau` | HOW TO PLAY and PROGRESS, the title screen's own pages |
| `src/client/Panorama.luau` | The camera tour behind it |
| `src/shared/Tour.luau` | Pure: the tour's stops |
| `src/client/Changelog.luau` | The changelog window, from the title screen |
| `src/shared/ChangelogData.luau` | Generated from git history: never edit or regenerate in a pull request |
| `tools/changelog/` | Builds it (`build.py`); `releases.json` names the major updates |
| `art/icons/updates.py` | The major updates' icons |
| `src/client/Book.luau` | The collection book |
| `src/client/BookParts.luau` | The book's pixel panels and benefit rows |
| `src/client/BookStage.luau` | The book's turning showcase |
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
