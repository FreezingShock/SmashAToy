# Winter

The snow, ice, lights and Christmas set pieces of the winter season, in the hall and the base Arcades.

**Read:** the [hall plan](https://claude.ai/artifact/3oJx7c8xYnjrKpnF6WTXtz) and the [Arcade plan](https://claude.ai/artifact/C1vu6Ev7MuR7KfwMUMRQz3); [the Arcade's looks](arcade_looks.md) for an Arcade; [style and light](../reference/map-style.md); for the tree, plants and furniture [winter props](../reference/winter-props.md).

**Check:** `bash tools/test.sh winter_kit winter_shell winter_clip winter_arcade winter_decor decor arcade_stages flicker map` (`winter_shell all` and `winter_arcade all` list every flickering face); look at it with `lune run tools/winter/hall /tmp/h.json` (or `tools/winter/kit`), then `node tools/ui-preview/world.mjs /tmp/h.json /tmp/h`; an Arcade with `lune run tools/arcade/export <folder> winter` and `node tools/arcade/shoot.mjs <folder> <out> room:1,door:1`.

## Rules

- The Snowcapped toy trait is part of the season: [traits](../reference/traits.md#season-traits).
- `Winter.enabled` is the one switch. Off must be exactly the usual hall, so delete nothing old: choose with `if Winter.enabled`, read when something is built, never at the top of a file.
- Shapes come from `WinterKit`: pure lists of pieces in the caller's space. The hall makes parts of them with `WinterShell.place`; the Arcade looks draw them on the client.
- Icicles always grow out of snow (Nate, 2026-12-24): `WinterKit.icicles` lays a lip over each bunch. Leave it on.
- Colors come from `Winter`. Bulbs wear the tag `WinterTwinkle` and an attribute `Phase`.
- Snow never hides the belt, a floor arrow or a door's runner. Nothing collides.
- The hall's winter parts have a limit for each group, in `tests/winter_shell`. Raise one only by lowering another.
- The two walk-in shops dress themselves (`server/ShopWinter`, map card); `WinterHall` leaves them alone.
- Meshes: `winter_flake` and `winter_icicles_1` to `_3` (`tools/winter/meshes.py`) are [uploaded](../guides/uploading.md#models). One mesh then replaces a whole flake or bunch; until all three bunches are there, icicles stay parts. `WinterKit.imported` is what is there.
- The hall's snow, ice and lights are about 6,200 parts, 4,100 with the four meshes in.
- In an Arcade winter is the look of the Classic stage, drawn on each screen: buying a stage for a part melts that part's winter and no other's. The entrance is the hall's and stays snowy.
- An Arcade's snow keeps off the way in, the smash pad, rugs, buttons and places to stand (`KEEP`, `SPOTS` in `ArcadePieces/Winter`). Something new on the floor there needs a line in it, with its id from `shared/Builds`: until its outline is on the floor, the spot is plain floor and only its button is kept clear.
- An Arcade's floor has little snow (Nate asked for less): banks by the walls and loose patches, about a quarter of an empty room. `lune run tools/arcade/export <out> winter new` draws a new player's room, `new pad` the smash zone alone.
- The toy machines' snow is measured from the machine that stands there (`tops`): only free, flat cells, so a new look needs nothing. It hides with a claw machine's roof while you play. The Mythic cannon has almost none, because clouds fill its top.
- At most 1,850 pieces in an Arcade, about 900 with the meshes; phones and slow devices skip the `fine` ones. An entrance has at most 200.
- No two faces in one plane: `tests/winter_kit` tries every shape with 12 seeds.
- Where a prop stands is `DecorLayoutWinter`. Ask `DecorLayout.center()` and `.hallItems()`, never `MapLayout.hallItems`, for a stall or the centrepiece: winter moves the Big Smash to x 92 and puts the two stalls away.
- At most 12 new point lights: only `winter_lamp_lit`, the tree's star and the cocoa cart cast any.

## Lessons

- A bough or leaf drawn as one flat slab looks like a plank. Taper it in two or three lengths, and let snow lie broken along the top.
- The season is on, so every suite runs in the snow. One that needs the usual hall sets `Winter.enabled = false` itself, before the game starts; `tests/winter_decor` and both halves of `tests/decor` cover the rest.
- Snow round an Arcade's things: print a map of the floor from `tools/arcade/export` first. Rectangles guessed from the layout file missed a third of what stands there.
- For icicles that look dense at the same count, use a small `gap` and a high `bunch`: tight clusters with bare stretches between.
- A layer that ends exactly at the wall plane flickers with every skirting and pilaster along it (924 faces once). Stop a few hundredths inside the wall instead.
- Taller layers cost nothing: the part count follows the outline, not the height. For thicker snow raise `WinterHall.Levels`.
- No snow reaches into anything on a floor (Nate asked): `tests/winter_clip` measures it. The hall's snow is laid last, round every part that really stands there (`WinterKit.headroom`). An Arcade's comes from `KEEP` and `SPOTS`, so new things there need a line. Parts of the building it may bury are in `WinterHall.isBuilding`.
- `Concourse` missing from that list once cleared the whole plaza, and every test passed: look at a picture.
- Hanging snowflakes (`WinterFlake`) fade while the camera is within 11 studs: at 5 studs across, one filled the screen by the shops in Studio.
- Mock players have "Reduce flashing" on, so a test of moving lights sets `calm` to 0 first.
- To see both halves of a job, merge the other branch in a throwaway `git worktree`.

## Files

| File | Job |
|---|---|
| `src/shared/Winter.luau` | Pure: the switch and the colors |
| `src/shared/SkyIds.luau` | Uploaded skies |
| `src/shared/WinterKit.luau` | Pure: snow caps, drifts, floor snow, icicles, fairy lights, snowflake lanterns |
| `src/shared/WinterHall.luau` | Pure: where the hall's snow, ice, icicles and lights go; `ground()` says how deep the snow is at a spot |
| `src/client/WinterFx.luau` | Falling snow, twinkling bulbs; leaves out tiny pieces on phones |
| `src/shared/ArcadePieces/Winter.luau` | Pure: a Classic Arcade's winter, a function for each part that can be upgraded |
| `src/shared/WinterMesh.luau` | Which winter meshes are imported, and copies of them |
| `src/server/WinterEntrance.luau` | Snow, icicles, lights and fir trees on the way into each Arcade |
| `src/server/WinterShell.luau` | Lays winter over the hall; makes parts of kit pieces |
| `src/shared/DecorLayoutWinter.luau` | Pure: where every winter prop stands |
| `src/shared/Models/WinterProps.luau` | The winter props, from `Props/Winter*`, `Props/Frost` and `Props/Santa` |
| `src/shared/Models/WinterMeshes.luau` | Made by the bake: each mesh's place and size |
| `src/server/WinterMesh.luau` | A prop as its meshes, once they are imported |
| `src/server/WinterWear.luau` | Scarves and Santa hats on the statues; the cast and workers: [characters](characters.md) |
| `tools/winter/` | Previews of the kit, props and hall; the mesh bake; `meshes.py` models the snowflake and icicle bunches |
- Roblox imports the winter FBX turned half way round. It shows only on one-sided things (benches sat backwards), and no test or preview can see it: `server/WinterMesh` turns each mesh back.
