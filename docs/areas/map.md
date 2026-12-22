# Map

The indoor arcade hall (spawn), each player's room (players read "Arcade", code says room/plot), and what is built in them.

**Read:** `tools/greybox/README.md`; the [layout plan](https://claude.ai/artifact/UBKriWnq4qAuRS2Txo1WbJ) and the [walkable greybox](https://claude.ai/artifact/TLmk2b8J7RzVwfDzkraTxH).

**Check:** `python3 tools/greybox/check.py`, `bash tools/test.sh map decor gear_stands conveyor rise sell_stand sunlight`.
**Check:** `python3 tools/greybox/check.py`, `bash tools/test.sh map collection decor conveyor rise sell_stand sunlight`.
**Check:** `python3 tools/greybox/check.py`, `bash tools/test.sh map decor conveyor queue_line rise sell_stand sunlight`.

## Rooms

- One server, 6 rooms, 3 a side, every one 96×96. Bigger rooms are switched off (Nate, "for now"): `Economy.RoomExpansions.open = true` brings them back. Keep the code, JSON `roomLevels` and saved `data.expansion`. Read a size through `Rules.roomLevel`, never the save.
- Each lot is reserved at full size. The door wall never moves; items marked `"wall"` or `"front-right"` in the JSON move with their wall.
- Ask `World.itemCFrame(plot, id)` where something is now. Never cache it.
- The pad (28 studs) is in the middle and fits a Colossal toy, about 27 wide and 30 tall, under a 29×29 skylight. Keep both clear. Stations stand along the back wall; side walls stay open to walk along (Nate).
- The bank has the front-right corner, about x 22 to the side wall and z 24 to the door wall. The queue belt is left of the pad.
- One claw machine per room, upgraded at the sign. Gear stands (JSON kind `gear`): [shop](../reference/shop.md#gear-in-the-arcade).
- Toy collection (right wall): [the cabinet](../reference/collection.md).
- The pad (28 studs) is in the middle and fits a Colossal toy, about 27 wide and 30 tall, under a 29×29 skylight. Keep both clear. Stations stand along the back wall; side walls stay open (Nate).
- The bank has the front-right corner, about x 22 to the side wall and z 24 to the door wall. The waiting toys hang left of the pad.
- One claw machine per room, upgraded at the sign.
- Everyone starts and respawns in their own room (Nate). Only the first ever arrival is in the hall (`Rules.neverPlayed`); the guide card then sends them home to a free toy.

## Entrances

- `Entrance` owns the door wall within 22 studs of each door: nothing else goes there, or within 8 studs out into the hall. Trusses and door spots stay clear too.
- Arcade colours come from `ArcadeColors.of(room)`, not `rooms[].color` (greybox only).
- Preview: `tools/ui-preview/arcades`, then `world.mjs` ([previews](../guides/previews.md)).

## Hall

- Ceilings are non-colliding, tagged `Roof`. Fittings stay above y 22. Hung decoration comes down to y 13, never over a shop (they reach into the truss at x -66).
- Decoration is scenery: nothing in it sells or opens, and no machine is on display (Nate). Props are catalog models (`Models/Props`), placed by `DecorLayout`; the centrepiece is at x 44. `tests/decor` keeps the belt, Arcade doors, spawn, cast and shop walks clear.
- Walls and floors get their look from `Surfaces`: thin non-colliding layers on plain parts, built-in materials only. Art goes between pilasters, y 3.5 to 12.
- The shops are 34×20 stalls west of spawn that sell from `Tools` and `Bags`. Never list items in `Shops.luau`.
- Waiting toys: [the ceiling line](../reference/ceiling-line.md).

## Teleport

Move a player who can see it only with `Teleport.go(player, cframe)`: a voxel cover hides the move, and respawning uses it too. Pictures: `WarpArt.List`.

## Light

- Tune with `Lights.LAMPS`, keep one bloom and one colour grade, keep ceiling fill dim so attractions stand out. Lamps add together.
- Sun rays: [sunlight](../reference/sunlight.md).
- Tag optional effects `MoodLight` and the few shadow casters `ShadowLight`.
- Previews draw no light but sun rays: judge brightness in Studio photos.

## Approved style

Nate liked it; match it: [map style](../reference/map-style.md).

## Lessons

- A thing on the door wall at x = ±28.5 drops the pilaster there (`Surfaces.room`).
- Corners are one piece: give `Surfaces.wall` its corner ends (`tests/corners`).
- Re-pressable animations run on one reversible number (`Warp`).
- Turn cameras: `Map.face`.
- Keep folder names unique: tests find them by name.
- Hang signs behind characters above their name tag (y 10+) and list them in `tagClear` (`tests/characters`).
- Animate each part from its true place.
- Keep the mock from walking the whole map each frame.
- Animate each part from its true place, not `PivotTo` nudges.
- A swinging model needs a `PrimaryPart` at its hinge.

## Gaps

- Before publishing set max players to 6, not 30.
- Teleport skips clothes.

## Files

| File | Job |
|---|---|
| `src/server/Entrance.luau` | Each Arcade's front: wall, marquee, logo |
| `src/client/Marquee.luau` | The bulbs running round each Arcade's sign |
| `src/server/Room.luau` | A room as it changes: size, stage, collection, sign |
| `src/server/Cabinet.luau` | Collection shelves |
| `src/client/Collection.luau` | Their toys and prompts |
| `src/shared/Collection.luau` | Pure: places, prices |
| `src/server/Doors.luau` | What the rooms' and shops' prompts open |
| `src/server/Room.luau` | A room as it changes |
| `src/server/Doors.luau` | What prompts open |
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
| `src/server/Conveyor.luau` | The waiting toys' ceiling line |
| `src/shared/QueueLine.luau` | Pure: its path, places and times |
| `src/server/Belts.luau` | The hall's conveyor loop |
| `src/server/Ceiling.luau` | Roofs and ceiling lights |
| `src/server/Lights.luau` | Base lighting, bloom, lamp strength |
| `src/server/Surfaces.luau` | What walls and floors are made of |
| `src/client/NeonFlow.luau` | The neon's slow wave |
| `src/server/Showcase.luau` | Lamps and shafts on attractions |
| `src/server/Landmarks.luau` | The Fizz Bar and Toy Showcase |
| `src/server/Decor.luau` | Stands the props and the centrepiece in the hall and rooms |
| `src/shared/DecorLayout.luau` | Where every prop goes |
| `src/server/Teleport.luau` | The only way to move a player who can see it |
| `src/shared/Warp.luau` | Pure: the teleport's times and paths |
| `src/shared/WarpArt.luau` | The pictures its voxels make |
| `src/client/Teleport.luau` | The voxel break-up and rebuild |
| `src/client/VoxelScreen.luau` | The voxel cover, for any frame |
| `src/client/Map.luau` | The map's client side |
| `src/client/Belts.luau` | The hall belt's moving slats |
| `src/shared/FloorArrow.luau` | Pure: the solid floor arrow |
| `src/client/BeltQueue.luau` | Moves its toys, arm and hatch |
| `src/client/LineClaw.luau` | Its claw |
| `src/client/Roofs.luau` | Hides ceilings |
| `src/shared/Sunlight.luau` | Pure: leaves, gaps, rays, looks |
| `src/server/Canopy.luau` | The leaves on the skylights |
| `src/client/GodRays.luau` | Sun rays |
| `src/client/Atmosphere.luau` | Haze, colour and dust by area |
| `tools/greybox/` | The three.js greybox and layout check |
| `tools/studio-preview/` | Plugin: the map in Studio's edit view |
