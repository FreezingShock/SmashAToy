---
name: build-screen
description: Build or change any game screen, window, button, HUD element, prompt or popup. Use before editing anything in src/client.
---
# Build a screen

Read `docs/areas/ui.md` and `docs/reference/ui.md`.

1. Put a new screen in its own file in `src/client/`; keep the edit to `Hud.luau` or `Panels.luau` to a few lines.
2. Reuse `Panels.frame`, `closeAndCoins`, `scroller`, `Ui.button`, `Icons.new` and `Anim`. Read settings from `src/client/Settings.luau`.
3. Mouse, touch and gamepad; desktop and phone sizes.
4. `lune run tests/run`.
5. "Studio checks": how to open it, at both sizes. A browser or mock render is a preview, not proof: label it so.

## Lessons

- Check icons at 28 px on colored buttons.
- Many threads edit the HUD: merge the base before handoff and keep the other branch's layout.
- The state changes many times a second while a worker works: update widgets in place, as `Inventory.luau` does. A button destroyed between press and release never fires.

## Improve this skill

Before you finish: if a step was wrong, slow or missing, edit this file in your branch. Add or fix one line under Lessons and delete any that no longer hold. A lesson changes how the work is done, never permissions, safety checks or Nate's rules.
