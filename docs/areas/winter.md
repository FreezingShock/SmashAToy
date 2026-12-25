# Winter

The snow, ice, lights and Christmas set pieces of the winter season, in the hall and the base Arcades.

**Read:** the [hall plan](https://claude.ai/artifact/3oJx7c8xYnjrKpnF6WTXtz); [style and light](../reference/map-style.md); for the tree, plants and furniture [winter props](../reference/winter-props.md).

**Check:** `bash tools/test.sh winter_kit winter_decor decor flicker map`; look at it with `lune run tools/winter/kit /tmp/k.json`, then `node tools/ui-preview/world.mjs /tmp/k.json /tmp/k`.

## Rules

- `Winter.enabled` is the one switch. Off must be exactly the usual hall, so delete nothing old: choose with `if Winter.enabled`, read when something is built, never at the top of a file.
- Shapes come from `WinterKit`: pure lists of pieces in the caller's space. The hall makes parts of them with `WinterShell.place`; the Arcade looks draw them on the client.
- Colors come from `Winter`. Bulbs wear the tag `WinterTwinkle` and an attribute `Phase`.
- Snow never hides the belt, a floor arrow or a door's runner. Nothing collides.
- No two faces in one plane: `tests/winter_kit` tries every shape with 12 seeds.
- Where a prop stands is `DecorLayoutWinter`. Ask `DecorLayout.center()` and `.hallItems()`, never `MapLayout.hallItems`, for a stall or the centrepiece: winter moves the Big Smash to x 92 and puts the two stalls away.
- At most 12 new point lights: only `winter_lamp_lit`, the tree's star and the cocoa cart cast any.

## Lessons

- A bough or leaf drawn as one flat slab looks like a plank. Taper it in two or three lengths, and let snow lie broken along the top.
- Turning `Winter.enabled` on by hand and running the other suites finds tests that expect the usual hall; `tests/winter_decor` and both halves of `tests/decor` cover the rest.

## Files

| File | Job |
|---|---|
| `src/shared/Winter.luau` | Pure: the switch and the colors |
| `src/shared/WinterKit.luau` | Pure: snow caps, drifts, floor snow, icicles, fairy lights, snowflake lanterns |
| `src/server/WinterShell.luau` | Lays winter over the hall; makes parts of kit pieces |
| `src/shared/DecorLayoutWinter.luau` | Pure: where every winter prop stands |
| `src/shared/Models/WinterProps.luau` | The winter props, from `Props/Winter*`, `Props/Frost` and `Props/Santa` |
| `src/shared/Models/WinterMeshes.luau` | Made by the bake: each mesh's place and size |
| `src/server/WinterMesh.luau` | A prop as its meshes, once they are imported |
| `src/server/WinterWear.luau` | Scarves and Santa hats on the cast and the statues |
| `tools/winter/` | Previews of the kit, props and hall; the mesh bake |
