---
name: build-screen
description: Build or change any game screen, window, button, HUD element, prompt or popup. Use before editing anything in src/client.
---
# Build a screen

First load `freezingnexus:ui`, or `freezingnexus:prompts` for text in the world with the Skill tool, when it is listed.

A new screen or a big change starts with [looks](../../../docs/guides/looks.md): agree on a mock-up before the code. Then read `docs/reference/ui.md` and the card that owns it: `docs/areas/hud.md` for the play screen, `docs/areas/ui.md` for windows.

1. Put a new screen in its own file in `src/client/`; a window gets one row in `src/client/Windows.luau`, and a message that opens it goes in `src/client/Messages/Windows.luau`.
2. Reuse `Panels.frame`, `closeAndCoins`, `scroller`, `Ui.button`, `Icons.new` and `Anim`. Read settings from `src/client/Settings.luau`.
3. Mouse, touch and gamepad; desktop and phone sizes.
4. `bash tools/test.sh run` and the suites your card names, then draw it and look: `docs/guides/previews.md`. Run its "Any screen size" check on your window: it lists what spills or is too small to tap. Even gaps, nothing touching an edge, one loudest thing.
5. Add its file in `docs/studio/` ([how](../../../docs/studio/README.md)): how to open it, at both sizes. A browser or mock render is a preview, not proof: label it so.

## Lessons

- A new button, counter or tile gets `Tooltip.attach` when it is made ([how](../../../docs/reference/tooltips.md)).
- Check icons at 28 px on colored buttons.
- Many threads edit the HUD: merge the base before handoff and keep the other branch's layout.
- The state changes many times a second while a worker works: update widgets in place, as `Inventory.luau` does. A button destroyed between press and release never fires.

## Improve this skill

Fix any step here that was wrong, slow or missing, and a lesson that no longer holds, in the same branch ([how](../../../docs/improvement.md#improving-a-skill)).
