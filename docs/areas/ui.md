# UI

HUD, menus, shop, popups.

**Owns:** `src/client/Hud.luau`, `src/client/TestLabel.luau`, `src/client/NameTags.luau`, `src/client/HudParts.luau`, `src/client/Quest.luau`, `src/shared/Goals.luau`, `src/client/Hotbar.luau`, `src/client/Ring.luau`, `src/client/ToyHud.luau`, `src/shared/HudLayout.luau`, `src/client/Ui.luau`, `src/client/Art.luau`, `src/client/Menu.luau`, `src/client/Panorama.luau`, `src/shared/Tour.luau`, `src/shared/ArtIds.luau`, `art/ui/`, `tools/ui-preview/`, `src/client/Anim.luau`, `src/client/Fx.luau`, `src/client/Particles.luau`, `src/shared/Effects.luau`, `art/particles/`, `src/client/Inventory.luau`, `src/client/ToyPreview.luau`, `src/client/init.client.luau`, `src/client/Book.luau`, `src/client/Icons.luau`, `src/shared/IconIds.luau`, `art/icons/`, `src/client/Settings.luau`, `src/shared/Settings.luau`, `src/client/Prompts.luau`, `src/client/PromptAnim.luau`, `src/shared/PromptStyles.luau`, `src/client/Actors.luau`, `src/client/Talk.luau`, `src/shared/Dialogue.luau`, `src/shared/TalkShot.luau`, `src/shared/Cast.luau`, `src/server/Npcs.luau`, `src/client/KeyCap.luau`, `src/client/Pixel.luau`, `src/shared/Notices.luau`, `src/client/Popups.luau`, `src/client/Ticket.luau`, `src/client/Tag.luau`, `src/client/Preload.luau`, `src/shared/Pictures.luau`, `src/client/CoinFly.luau`, `src/shared/CoinFlight.luau`  
**Owns, teleport:** `src/client/Teleport.luau`, `src/client/VoxelScreen.luau`, `src/shared/Warp.luau`, `src/shared/WarpArt.luau`, `src/server/Teleport.luau`  
**Owns, badges:** `src/shared/Badges.luau`  
**Owns, sound:** `src/client/SoundLab.luau`, `src/shared/Sounds.luau`, `src/shared/SoundIds.luau`, `art/sounds/`, `tools/sounds/`

**Read:** [ui](../reference/ui.md), [particles](../reference/particles.md) before adding an effect, [sounds](../reference/sounds.md) before adding or changing a sound, [icons](../reference/icons.md) before adding or using an icon, popup timings in [game-feel](../reference/game-feel.md)

**Check:** `lune run tests/run` (and `tests/coins` for the sale coins), then draw it with `tools/ui-preview` ([how](../reference/ui.md)), then look at it in Studio at desktop and phone sizes.

## Rules

- One design system. Use the fonts and colors in the reference, and one helper each for popups, buttons and numbers.
- Every screen works with mouse, touch and gamepad.
- New sounds, shakes, particles and flashes read `src/client/Settings.luau` (its header shows how).
- UI motion goes through `Anim.luau`; see [ui](../reference/ui.md#animation).

## Lessons

- `Camera.ViewportSize` leaves out a phone's notch. Anything that must fill the glass uses the `AbsoluteSize` of a ScreenGui with `ScreenInsets.None`; the teleport left a bare strip in Studio until it did.
- An animation that can be pressed again halfway is driven by one number that can turn round (`Warp`: `gone`, `share`), never by a chain of timers: every interruption then continues from where it is.
- Never key UI state by Instance in a weak table: Roblox drops entries for frames no script holds, and mid-fade ones stayed see-through (the health bar in Studio). The mock cannot show this.
- Preview floating numbers mid-flight and with the longest toy name: both health bar overlaps only showed that way.
- Prompts move in `PromptAnim.luau` (plain math, tested), not `Anim.luau`, so walking back mid-animation reverses smoothly.
- A new conversation is data only: add a tree in `src/shared/Dialogue.luau` under the character's `Cast` id, at most three answers a node. After a change, look at `tools/ui-preview/talk.sh`: it films every conversation in the real map.
- A screen that is animating shut is still in the tree: tests skip buttons with `Interactable` off.
- A new window reuses `Panels.frame`, `closeAndCoins` and `scroller`, as `Book.luau` does.
- The hotbar and bag meter are `Hotbar.luau`, the ITEMS window `Inventory.luau`; change those, not `Hud.luau`.
- An `Anim.tile` body is white until you set its transparency. On the guide card it showed as white corners behind the ticket.
- Preview from the real code first: `tools/ui-preview` showed overlaps, cut-off words and a hidden tool label in seconds, before anyone opened Studio. `render.mjs` opens every screen at once and can run out of memory: pass one name.
- A label over a drawn frame needs room: rims reach 3 px past a card, a window's cabinet 12 px (8 on phones).
- Never put `AutomaticSize` on a frame whose child is sized by scale and reaches past it (drawn rims do): Roblox grows it for ever. `Ui.pill` and `Tag.new` take their width from the content row instead (`hug` in `Ui.luau`); the mock and the previewer do not show this.
- Phones keep a 42 px tool slot and scroll the bar. Shrinking slots to fit makes them too small to tap.
- A number that something else animates is written with `Anim.set`, so a later `Ui.setCoins` rolls from what is on screen.
- Where things sit on the play screen is decided in `HudLayout.luau` only; change numbers there, and `tests/hud` checks for overlaps.
- A new picture is preloaded by itself; a new file of picture ids goes in `Pictures.luau` ([how](../reference/ui.md#preloading-pictures)).
- Grey art multiplied by yellow turns olive. For a bright face, leave it see-through in the picture and put a gradient from `Theme.Faces` behind it, as `Popups.luau` does.
- The health bar and the pop-ups share `Ticket.luau`. Preview all seven rarities after touching it: Common's light grey swallowed the white words. Tests scan `kind = "..."` as pop-up kinds, so `Tag.luau` specs use `tag =`. The claw reveal has room for only half its labels between the corner pictures: a trait or size splits them into two rows.
- A badge is recognized by its outline alone, since the icon covers the middle. Judge new shapes at 42 px with an icon on top.

## Gaps

- The fonts chosen on 2026-12-22 (`src/shared/Fonts.luau`) were seen in Studio in UPGRADES, SHOP and PRIZES, desktop and phone, except Teko (numbers), which came after. Check its size and height in the counters, badges, price buttons and odds. Also check that the phone's thumbstick and jump button leave while a window is open and come back.
- The voxel teleport, a death screen and phone frame rate (113+ fps, emulator) were checked in Studio on 2026-12-22; the notch fix, tools in hand and real avatars were not. Clothing and textured accessories have no readable color, so their cubes use skin or neon colors.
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
- Give things side by side in a list one icon each. New icons never go on an uploaded sheet: they would count as ready and draw blank.
- The book has no page for pets yet; add a set in `src/shared/Codex.luau` when pets exist. It has not been seen in Studio.
- No tutorial, and no music yet, so settings has no music volume. The pixel labels (`Tag.luau`) have not been seen in Studio.
