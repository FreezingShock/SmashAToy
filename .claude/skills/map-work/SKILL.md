---
name: map-work
description: Change the map. Use for the arcade hall, player rooms, shops, belts, lights or anything placed in the world.
---
# Map work

First load `freezingnexus:models`, and `freezingnexus:performance` for anything heavy with the Skill tool, when it is listed.

A new room, shop or theme starts with [looks](../../../docs/guides/looks.md). Read `docs/areas/map.md` and `tools/greybox/README.md`.

1. Change positions and sizes in `src/shared/MapLayout.json`, not in code. Put new builders in a new module, not more of `src/server/World.luau`.
2. `python3 tools/greybox/check.py`, then `bash tools/test.sh map conveyor sell_stand`.
3. Ask the integrator for the map merge order and tell the threads that build on your sizes early.
4. If the layout format changed, check `tools/studio-preview/MapPreview.lua` still draws it.

## Lessons

- Rooms go first: other map work sits on their sizes.
- Check the view from spawn: a machine or a tall sign easily hides what stands behind it, so put what players should want in front.
- Standing a player somewhere does not turn the camera; send `face`.

## Improve this skill

Fix any step here that was wrong, slow or missing, and a lesson that no longer holds, in the same branch ([how](../../../docs/improvement.md#improving-a-skill)).
