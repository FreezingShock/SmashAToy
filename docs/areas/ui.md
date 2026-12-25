# UI system and windows

Every window but the play screen: title, settings, book, preloading, icons, frames.

**Read:** [ui](../reference/ui.md), [icons](../reference/icons.md) before adding or using one. The play screen is the [hud](hud.md) card; SHOP, UPGRADES: [shop](shop.md).

**Check:** `bash tools/test.sh run title loading flight changelog art animations bags book preload shop tooltips camera` (`shop` opens windows, `tooltips` every tooltip). Then draw it at desktop and phone size: [previews](../guides/previews.md#screens).

## Rules

- One design system: fonts, colors and one helper each for buttons, pop-ups and numbers. Nothing smooth and round; corners go in steps.
- Every screen works with mouse, touch and gamepad, at desktop and phone size.
- A window wears its dock button's color: SHOP pink, UPGRADES gold, ODDS cyan, BOOK and SETTINGS violet, ITEMS orange, REWARDS mint.
- A window opened over the title shuts back to it (`Hud.open`, `Hud.closePanel`); only PLAY leaves the title (Nate).
- Never lerp a camera across the map: `Sight.plan` dips unless the way is clear (part boxes; skip Terrain).
- The loading screen (FreezingNexus, frost) stays until `Hud.setState` sets the player's `TitleReady`: 20 s at most, 45 s while the game itself has not arrived. Only parts, frames and `Enum.Font.Arcade`, never a picture or module. Its bar looks for `Shared` and `FactoryHud` by name.
- Anything new that a player can point at gets `Tooltip.attach`, with its words in `Tips.luau` ([how](../reference/tooltips.md)). Never build a second hover card.
- A collection list is `BookPage` (side buttons, one scroll, title bars, cards dark until found); a pressed card opens `BookView` beside it, never a full page (Nate).
- A line with a name and a number is a `StatRow`, in a card or a window; `StatRow.frame` is its empty frame.
- Menus never wait on pictures (Nate): draw through `Icons`, `Art` or `Preload.cover`, which have stand-ins.

## Lessons

- Square pieces hide stepped corners: `BookParts.panel` redraws them over its insides; `BookParts.corners` for outsiders.
- Fade a voxel picture with its ViewportFrame's `ImageTransparency`: one property for hundreds of cubes.
- A scene that had the camera hands it back with `Sight.giveBack`, never by setting `CameraType` alone: Roblox carries on from the scene's angle.
- Judge a camera spot by drawing it at its start, middle and end (`tools/ui-preview/world`): ray checks passed a gate's sign that filled the picture.
- Fade only what is on screen: tweening the SHOP's thousands of objects froze the closing frame.
- `Camera.ViewportSize` leaves out a phone's notch. Anything that must fill the glass uses the `AbsoluteSize` of a ScreenGui with `ScreenInsets.None`; On a normal page use `Ui.cover`: Roblox also cuts a ScreenGui at the safe area, however wide the frame, unless `ClipToDeviceSafeArea` is off, as it is on the play screen's.
- A mock player is a newcomer (0 coins): the title stays slim until a suite sells something.
- Tests press title buttons by name (`Title_book`): a badge's number joins the button's words, so `^ BOOK$` stops matching.
- Never key UI state by Instance in a weak table: Roblox drops entries for frames no script holds, and mid-fade ones stayed see-through. The mock cannot show this.
- Never put `AutomaticSize` on a frame whose child is sized by scale and reaches past it, as drawn rims do: Roblox grows it for ever. `Ui.pill` and `Tag.new` size from the content row (`hug`). The previews do not show this either.
- A label over a drawn frame needs room: rims reach 3 px past a card, a window's cabinet 12 px (8 on phones).
- An `Anim.tile` body is white until you set its transparency.
- Grey art times yellow turns olive. Leave the face see-through in the picture and put a gradient from `Theme.Faces` behind it.
- New icons never go on an uploaded sheet: they would count as ready and draw blank.
- 2026-12-24: make a long list's 3D pictures as they scroll near, two in a frame (`BookPage`).

## Changelog

Built from git history: PR titles are what players read. Versions: [changelog](../reference/changelog.md).

## Gaps

- `icons_9.png` is uploaded, not yet seen drawing.
- `Icons.luau` keeps uploaded icons' art.
- No pets page in the book until pets exist.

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
| `src/client/StatRow.luau` | The one value row (icon, name, number in a pixel frame): hover cards, UPGRADES, ITEMS |
| `src/client/Tips.luau` | What the shared tooltips say |
| `src/client/Tag.luau` | Every label: rarity, trait, size, bonus, name, badge |
| `src/client/OddsPlate.luau` | The "1 in N" plate: [Odds](../reference/ui.md#odds) |
| `src/shared/OddsRoll.luau` | Pure: how it counts up |
| `src/client/RarityDress.luau` | What a plate wears for its rarity |
| `src/client/Anim.luau` | All UI motion, and reduced motion |
| `src/client/Art.luau` | The drawn pictures |
| `src/client/Icons.luau` | Icons by name |
| `src/client/Pixel.luau` | Stepped boxes built from frames |
| `src/client/Panels.luau` | Window pieces every window is built from; the settings window |
| `src/client/Menu.luau` | Title screen |
| `src/client/Arrivals.luau` | What opens by itself on joining, one after another |
| `src/client/Sight.luau` | What is in the camera's way: PLAY's flight, and the view handed back after a scene |
| `src/first/Loading.client.luau` | The loading screen, from ReplicatedFirst |
| `src/client/TitlePages.luau` | HOW TO PLAY, the title screen's own page (PROGRESS is `RoadWindow`, on the play screen's card) |
| `src/client/Panorama.luau` | The camera tour behind it |
| `src/shared/Tour.luau` | Pure: the tour's stops |
| `src/client/Changelog.luau` | The changelog window, from the title screen |
| `src/shared/ChangelogData.luau` | Generated from git history: never edit or regenerate in a pull request |
| `tools/changelog/` | Builds it (`build.py`); `releases.json` names the major updates |
| `art/icons/updates.py` | The major updates' icons |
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
