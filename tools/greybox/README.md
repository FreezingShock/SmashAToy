# Arcade map greybox (three.js)

A walkable preview of the arcade hall and player rooms before it is built in Roblox.
All sizes are in studs and live in `src/shared/MapLayout.json`, which Rojo also turns into a
ModuleScript, so the Roblox version can build from the same numbers.

- `python3 tools/greybox/check.py` checks for overlaps and gaps under 6 studs.
- `python3 tools/greybox/build.py out.html` puts the layout into the page. Open `out.html`
  in a browser (it loads three.js from jsDelivr).

Controls: WASD and drag on a computer (M for the map), left thumb to move and right thumb to
look on a phone. Menu has room teleports, a timed claw, smash, sell, upgrade loop and toggles.

Room machine boxes use the real model sizes; hall machines are 12 x 8 x 18 placeholders. Item positions are room-local with the door on +Z.
