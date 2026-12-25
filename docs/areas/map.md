# Map

The indoor arcade hall (spawn), each player's room (players read "Arcade", code says room/plot), and what is built in them.

**Read:** [style and light](../reference/map-style.md) first; `tools/greybox/README.md`; the [layout plan](https://claude.ai/artifact/UBKriWnq4qAuRS2Txo1WbJ) and the [walkable greybox](https://claude.ai/artifact/TLmk2b8J7RzVwfDzkraTxH).

**Check:** `python3 tools/greybox/check.py`, `bash tools/test.sh map belts collection decor gear_stands conveyor queue_line rise sell_stand sunlight roofs`.

## Rooms

- One server, 6 rooms, 3 a side, every one 96×96. Bigger rooms are switched off (Nate, "for now"): `Economy.RoomExpansions.open = true` brings them back. Keep the code, JSON `roomLevels` and saved `data.expansion`. Read a size through `Rules.roomLevel`, never the save.
- Each lot is reserved at full size. The door wall never moves; items marked `"wall"` or `"front-right"` in the JSON move with their wall.
- Ask `World.itemCFrame(plot, id)` where something is now. Never cache it.
- The pad (28 studs) is in the middle and fits a Colossal toy, about 27 wide and 30 tall, under a 29×29 skylight. Keep both clear. Walls (Nate): left (Nate), from the door end: Keepers, claw, Toy Drop dead centre, Cannon, each stand beside its machine, 3 studs behind for chutes; back, workers (x -34 to 38, 11 deep, is theirs); right, collection; door wall, the Workbench and UPGRADES left of the door, Bags and the buyer deal right of it. Order unconfirmed (voice call). `MapLayout.wallSigns` are the big picture signs.
- The bank has the front-right corner, about x 22 to the side wall and z 24 to the door wall. The waiting toys hang left of the pad.
- One claw per room; each toy machine is upgraded at the small stand beside it. Gear stands (JSON kind `gear`): [gear](../reference/upgrades-window.md).
- Toy collection (right wall): [the cabinet](../reference/collection.md).
- Everyone starts, respawns and teleports into a room centred, facing straight in from the door (Nate; `Layout.spawn`). The first ever arrival stands a step from the pad, facing the free toy (`Plot.starterCFrame`), also centred.
- Across the belt from each door: a giant idling statue of the owner (Nate). Its spot (`statuePedestals`) stays clear.

## Lessons

- Before skipping an unseen part's move, test where it is and where it is going (`tests/belts`).
- Before touching a door front, the hall or a teleport, read [the hall](../reference/hall.md).
- A thing on the door wall (yaw 180) at x = ±28.5 drops the pilaster there (`Surfaces.room`).
- Corners are one piece: give `Surfaces.wall` its corner ends (`tests/corners`).
- Re-pressable animations: one reversible number (`Warp`).
- Turn cameras with `Map.face`: a phone's follow camera undoes a plain turn.
- Keep folder names unique: tests find them by name.
- Low overhead things catch the camera: `Ceiling.low`.
- Keep animated avatars out of `Factories`: `Flush.separate` would pull joints apart.
- Hang signs behind characters above their name tag (y 10+) and list them in `tagClear` (`tests/characters`).
- Keep the mock from walking the map each frame.
- Animate each part from its true place, not `PivotTo` nudges.
- A swinging model needs a `PrimaryPart` at its hinge.

## Draw cost

`ablate`, Nate's PC, 2026-12-23: 9.4 ms a frame, 7.4 with the world hidden; no real phone yet. Within noise: back-facing signs, small-part and character shadows, humanoid states, lamps, particles, beams, neon, decor. Sun shadows .75 ms. A sign is about a draw call.

## Gaps

- Before publishing: max 6 players, not 30.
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
| `src/server/Statues.luau` | Each owner's statue across the belt |
| `src/server/Features/Travel.luau` | Messages: my room, title tour |
| `src/shared/MapLayout.json` | Every position and size, in studs |
| `src/shared/Rooms.luau` | Pure: a room's size and where its fixtures stand |
| `src/shared/BeltPath.luau` | Pure: the hall belt's path |
| `src/shared/ArcadeColors.luau` | Each Arcade's colour |
| `src/server/World.luau` | Builds the hall and the six rooms |
| `src/server/SpawnPad.luau` | The hall's spawn pad |
| `src/client/SpawnPad.luau` | It moving |
| `src/shared/SpawnPad.luau` | Pure: its voxels |
| `src/server/Build.luau` | Part, sign and prompt helpers |
| `src/server/SmashPad.luau` | The main smash pad |
| `src/server/SellStand.luau` | The bank where parts are sold |
| `src/server/WallSigns.luau` | The big signs over places |
| `src/server/Stations.luau` | The workers' smash zones ([workers](workers.md)) |
| `src/server/Conveyor.luau` | The waiting toys' ceiling line |
| `src/server/PixelSign.luau` | A lit sign with stepped corners, a title and a plate |
| `src/shared/QueueLine.luau` | Pure: its path, places and times |
| `src/shared/Chute.luau` | Pure: the machines' chutes into the rail |
| `src/server/Belts.luau` | The hall's conveyor loop |
| `src/server/Ceiling.luau` | Roofs and ceiling lights |
| `src/server/Lights.luau` | Base lighting, bloom, lamps |
| `src/server/Surfaces.luau` | What walls and floors are made of |
| `src/client/NeonFlow.luau` | The neon's slow wave |
| `src/server/Showcase.luau` | Lamps and shafts on attractions |
| `src/server/Landmarks.luau` | The Fizz Bar and Toy Showcase |
| `src/server/Decor.luau` | Stands the props and the centrepiece in the hall and rooms |
| `src/shared/DecorLayout.luau` | Where every prop goes |
| `src/server/Teleport.luau` | The only way to move a seen player |
| `src/shared/Warp.luau` | Pure: the teleport's times and paths |
| `src/shared/WarpArt.luau` | The pictures its voxels make |
| `src/client/Teleport.luau` | The voxel break-up and rebuild |
| `src/client/VoxelScreen.luau` | The voxel cover, for any frame |
| `src/client/Map.luau` | The map's client side |
| `src/client/Belts.luau` | The hall belt's moving slats |
| `src/shared/FloorArrow.luau` | Pure: the solid floor arrow |
| `src/client/BeltQueue.luau` | Moves its toys and arm |
| `src/client/ChutePod.luau` | A chute trip's effects |
| `src/client/LineClaw.luau` | Its claw |
| `src/client/Roofs.luau` | Ceilings, low roofs |
| `tests/roofs.luau` | Its checks |
| `src/shared/Sunlight.luau` | Pure: leaves, gaps, rays, looks |
| `src/client/GodRays.luau` | Sun rays |
| `src/client/Atmosphere.luau` | Haze, colour and dust by area |
| `tools/greybox/` | The three.js greybox and layout check |
| `tools/studio-preview/` | Plugin: the map in Studio's edit view |
