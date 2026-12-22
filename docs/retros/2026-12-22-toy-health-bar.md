# Toy health bar

- Built: `ToyHud.luau` and `HudLayout.luau`; the toy card moved out of `Hud.luau`.
- Learned: `tools/ui-preview` ignored the HUD root's UIScale, so every screen that is not exactly 1280x720 or 844x390 drew wrong. Fixed in `preview.js`; preview a tablet size too.
- Untested: nothing here has been seen in Studio.
