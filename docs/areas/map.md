# Map

The indoor arcade hall (spawn), each player's room (players read "Arcade", code says room/plot), and what is built in them.

**Read:** [style and light](../reference/map-style.md) first; `tools/greybox/README.md`; the [layout plan](https://claude.ai/artifact/UBKriWnq4qAuRS2Txo1WbJ) and the [walkable greybox](https://claude.ai/artifact/TLmk2b8J7RzVwfDzkraTxH).

**Check:** `python3 tools/greybox/check.py`, `bash tools/test.sh map collection decor gear_stands conveyor queue_line rise sell_stand sunlight`.

## Rooms

- One server, 6 rooms, 3 a side, every one 96×96. Bigger rooms are switched off (Nate, "for now"): `Economy.RoomExpansions.open = true` brings them back. Keep the code, JSON `roomLevels` and saved `data.expansion`. Read a size through `Rules.roomLevel`, never the save.
- Each lot is reserved at full size. The door wall never moves; items marked `"wall"` or `"front-right"` in the JSON move with their wall.
- Ask `World.itemCFrame(plot, id)` where something is now. Never cache it.
- The pad (28 studs) is in the middle and fits a Colossal toy, about 27 wide and 30 tall, under a 29×29 skylight. Keep both clear. Walls (Nate): left, toy machines with their boards; back, workers (x -34 to 38, 11 deep, is theirs); right, collection; door wall, gear and UPGRADES. Back left corner: the Toy Cannon; nothing else may stand there at any room stage.
- The bank has the front-right corner, about x 22 to the side wall and z 24 to the door wall. The waiting toys hang left of the pad.
- One claw machine per room, upgraded at the sign. Gear stands (JSON kind `gear`): [shop](../reference/shop.md#gear-in-the-arcade).
- Toy collection (right wall): [the cabinet](../reference/collection.md).
- Everyone starts, respawns and teleports into a room centred, facing straight in from the door (Nate; `Layout.spawn`). The first ever arrival stands a step from the pad, facing the free toy (`Plot.starterCFrame`), also centred.
- Across the belt from each door stands a pedestal in the Arcade's colour with a giant idling statue of its owner (Nate). The spot (`statuePedestals` in the JSON) stays clear.
- Everyone starts and respawns in their own room (Nate). The first ever arrival stands a step from the pad, facing the free toy (`Plot.starterCFrame`).

## Lessons

- Before touching a door front, the hall or a teleport, read [the hall](../reference/hall.md).
- A thing on the door wall (yaw 180) at x = ±28.5 drops the pilaster there (`Surfaces.room`).
- Corners are one piece: give `Surfaces.wall` its corner ends (`tests/corners`).
- Re-pressable animations run on one reversible number (`Warp`).
- Turn cameras: `Map.face`. It takes the camera Scriptable, because a phone's follow camera undoes a turn set on it.
- Keep folder names unique: tests find them by name.
- Keep animated avatars out of `Factories`: `Flush.separate` nudges its parts and would pull joints apart.
- Hang signs behind characters above their name tag (y 10+) and list them in `tagClear` (`tests/characters`).
- Keep the mock from walking the whole map each frame.
- Animate each part from its true place, not `PivotTo` nudges.
- A swinging model needs a `PrimaryPart` at its hinge.

## Draw cost limits

Measured with `ablate` on Nate's PC, 2026-12-23 (a frame is about 9.4 ms, about 7.4 ms with the whole world hidden). No real phone yet.

- No saving beyond the noise: signs facing away (Roblox already skips them), shadows of small parts or of characters, character state machines, lamps, lamp shadows, particles, beams, neon, decor.
- Sun shadows cost about 0.75 ms, the most of anything. Turning them off changes the look, so it is Nate's choice.
- Signs are about one draw call each (hall: 680 draws, 258 with no signs). Leaving out signs past 150 studs saved about 190 draws and at most 0.44 ms (phone preview, hall), and blank boards would show.

## Gaps

- Before publishing set max players to 6, not 30.
- Teleport skips clothes.

## Files

| File | Job |
|---|---|
| `src/server/Entrance.luau` | Each Arcade's front: wall, marquee, logo |
| `src/client/Marquee.luau` | The bulbs running round each Arcade's sign |
| `src/server/Room.luau` | A room as it changes: size, stage, collection, sign |
| `src/client/CollectionArrows.luau` | Arrows |
| `src/server/Doors.luau` | What prompts open |
| `src/server/Cabinet.luau` | Collection shelves |
| `src/client/Collection.luau` | Their toys and prompts |
| `src/shared/Collection.luau` | Pure: places, prices |
| `src/server/HallShow.luau` | Statue and leaderboard |
| `src/server/Statues.luau` | A pedestal across the belt from each Arcade, with a giant idling statue of its owner |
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
| `src/server/Stations.luau` | The workers' four small smash zones; what happens in them is in [workers](workers.md) |
| `src/server/Conveyor.luau` | The waiting toys' ceiling line |
| `src/server/PixelSign.luau` | A lit sign with stepped corners, a title and a plate |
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
