# Map

The indoor arcade hall (spawn), each player's room (players read "Arcade", code says room/plot), and what is built in them.

**Read:** `tools/greybox/README.md`; the [layout plan](https://claude.ai/artifact/UBKriWnq4qAuRS2Txo1WbJ) and the [walkable greybox](https://claude.ai/artifact/TLmk2b8J7RzVwfDzkraTxH).

**Check:** `python3 tools/greybox/check.py`, `bash tools/test.sh map decor conveyor rise sell_stand sunlight`.

## Rooms

- One server, 6 rooms, 3 a side, every one 96×96. Bigger rooms are switched off (Nate, "for now"): `Economy.RoomExpansions.open = true` brings them back. Keep the code, `roomLevels` in the JSON and saved `data.expansion`. Read a size through `Rules.roomLevel`, never the save.
- Each lot is reserved at full size. The door wall never moves; items marked `"wall"` or `"front-right"` in the JSON move with their wall.
- Ask `World.itemCFrame(plot, id)` where something is now. Do not cache positions.
- The pad (28 studs) is in the middle and fits a Colossal toy, about 27 wide and 30 tall, under a 29×29 skylight. Keep both clear. Stations stand along the back wall; side walls stay open (Nate).
- The bank has the front-right corner, about x 22 to the side wall and z 24 to the door wall. The queue belt is left of the pad.
- One claw machine per room, upgraded at the sign.
- Everyone starts and respawns in their own room (Nate). Only the first ever arrival is in the hall (`Rules.neverPlayed`); the guide card then sends them home to a free toy.

## Entrances

- `Entrance` owns the door wall within 22 studs of each door: nothing else goes there, or within 8 studs out into the hall. Trusses and door spots stay clear too.
- Arcade colours come from `ArcadeColors.of(room)`, not `rooms[].color` (greybox only).
- Preview: `lune run tools/ui-preview/arcades /tmp/a.json && node tools/ui-preview/world.mjs /tmp/a.json /tmp/arc`.

## Hall

- Ceilings are non-colliding and tagged `Roof`. Fittings stay above y 22, shops fit under them. Hung decoration comes down to y 13, never over a shop (they reach into the truss at x -66).
- Decoration is scenery: nothing in it sells or opens, and no machine is on display (Nate). Props are catalog models (`Models/Props`), placed by `DecorLayout`; the centrepiece is at x 44. `tests/decor` keeps the belt, Arcade doors, spawn, cast and shop walks clear.
- Walls and floors get their look from `Surfaces`: thin non-colliding layers on plain parts, built-in materials only. Art goes between pilasters, y 3.5 to 12.
- The shops are 34×20 stalls west of spawn that sell from `Tools` and `Bags`. Never list items in `Shops.luau`.
- The server only sets `At` on a waiting toy; `BeltQueue` walks it there.

## Teleport

Move a player who can see it only with `Teleport.go(player, cframe)`: a voxel cover hides the move, and respawning uses it too. Pictures: `WarpArt.List`.

## Light

- Tune with `Lights.LAMPS`, keep one bloom and one colour grade, keep ceiling fill dim so attractions stand out. Lamps add together.
- Judge brightness from a Studio photo.
- Sun rays: [sunlight](../reference/sunlight.md).
- Tag optional effects `MoodLight` and the few shadow casters `ShadowLight`.
- Previews draw sun rays, no other lights.

## Approved style

Nate liked it (12-22); match it:

- Layered built-in materials: Brick, DiamondPlate skirting, Metal rails and beams, Fabric panels, tile and carpet floors.
- Visible structure: trusses, coffers, girders, columns.
- Thin neon in the area's colour, doubled paler, slow wave on uprights.
- Use `Surfaces.wall` for full-height walls and `Surfaces.lining` for shorter ones.

## Lessons

- The door wall has one pilaster each side, at x = 28.5; something hung there drops that pilaster (`Surfaces.room`).
- Corners are one piece: give `Surfaces.wall` its corner ends (`tests/corners`).
- Look from eye height (y 6 to 9).
- A re-pressable animation runs on one reversible number (`Warp`).
- Turn the camera with `Map.face`.
- Tests find fixtures by name: keep new folder names unique.
- Signs behind characters hang above the name tag (y 10+); add them to `tagClear` in `tests/characters.luau`.
- The mock must not walk the whole map each frame.
- Animate a model from each part's true place, not `PivotTo` nudges.

## Gaps

- Before publishing set max players to 6 (rooms), not 30.
- Teleport cubes ignore clothing colors.

## Files

| File | Job |
|---|---|
| `src/server/Entrance.luau` | Each Arcade's front: wall, marquee, logo |
| `src/client/Marquee.luau` | The bulbs running round each Arcade's sign |
| `src/server/Room.luau` | A room as it changes: size, stage, trophies, sign |
| `src/server/Doors.luau` | What the rooms' and shops' prompts open |
| `src/server/HallShow.luau` | Statue and leaderboard |
| `src/server/Features/Travel.luau` | Messages: my room, title tour |
| `src/shared/MapLayout.json` | Every position and size, in studs |
| `src/shared/Rooms.luau` | Pure: a room's size and where its fixtures stand |
| `src/shared/BeltPath.luau` | Pure: the hall belt's path |
| `src/shared/ArcadeColors.luau` | Each Arcade's colour |
| `src/server/World.luau` | Builds the hall and the six rooms |
| `src/server/Build.luau` | Part, sign and prompt helpers |
| `src/server/Shops.luau` | The walk-in tool and bag shops |
| `src/server/SmashPad.luau` | The main smash pad |
| `src/server/SellStand.luau` | The bank where parts are sold |
| `src/server/Stations.luau` | Worker smash stations |
| `src/server/Conveyor.luau` | The belt of toys waiting for the pad |
| `src/server/Belts.luau` | The hall's conveyor loop |
| `src/server/Ceiling.luau` | Roofs and ceiling lights |
| `src/server/Lights.luau` | Base lighting, bloom, lamp strength |
| `src/server/Surfaces.luau` | What walls and floors are made of: layers, pilasters, carpet, inlays |
| `src/client/NeonFlow.luau` | The neon's slow wave |
| `src/server/Showcase.luau` | Lamps and shafts on attractions |
| `src/server/Landmarks.luau` | The Fizz Bar and Toy Showcase |
| `src/server/Decor.luau` | Stands the props and the centrepiece in the hall and rooms |
| `src/shared/DecorLayout.luau` | Where every prop goes |
| `src/server/Teleport.luau` | The only way to move a player who can see it |
| `src/shared/Warp.luau` | Pure: the teleport's times and paths |
| `src/shared/WarpArt.luau` | The pictures its voxels make |
| `src/client/Teleport.luau` | The voxel break-up, cover and rebuild |
| `src/client/VoxelScreen.luau` | The voxel cover, for any frame |
| `src/client/Map.luau` | The map's client side |
| `src/client/Belts.luau` | The hall belt's moving slats |
| `src/shared/FloorArrow.luau` | Pure: the solid floor arrow |
| `src/client/BeltQueue.luau` | Moves the waiting toys on screen |
| `src/client/Roofs.luau` | Hides ceilings |
| `src/shared/Sunlight.luau` | Pure: leaves, gaps, rays, looks |
| `src/server/Canopy.luau` | The leaves on the skylights |
| `src/client/GodRays.luau` | Sun rays, floor light |
| `src/client/Atmosphere.luau` | Haze, colour and dust by area |
| `tools/greybox/` | The three.js greybox and layout check |
| `tools/studio-preview/` | Plugin: the map in Studio's edit view |
