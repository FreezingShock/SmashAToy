# Map

The indoor arcade hall (spawn), each player's room, and what is built in them.

**Read:** `tools/greybox/README.md`; the [layout plan](https://claude.ai/artifact/UBKriWnq4qAuRS2Txo1WbJ) and the [walkable greybox](https://claude.ai/artifact/TLmk2b8J7RzVwfDzkraTxH).

**Check:** `python3 tools/greybox/check.py` (overlaps, gaps under 6 studs), `bash tools/test.sh map conveyor rise sell_stand`.
**Check:** `python3 tools/greybox/check.py` (overlaps, gaps under 6 studs), `bash tools/test.sh map decor conveyor sell_stand`.

## Rooms

- One server, 6 rooms, 3 a side, every one 96×96. Bigger rooms are switched off (Nate, "for now"): `Economy.RoomExpansions.open = true` brings them back. Keep the code, `roomLevels` in the JSON and saved `data.expansion`. Read a size through `Rules.roomLevel`, never the save.
- Each lot is reserved at full size. The door wall never moves; items marked `"wall"` or `"front-right"` in the JSON move with their wall.
- Ask `World.itemCFrame(plot, id)` where something is now. Do not cache positions.
- The pad (28 studs) is in the middle and fits a Colossal toy, about 27 wide and 30 tall, under a 29×29 skylight. Keep both clear. Stations stand along the back wall; side walls stay open (Nate).
- The bank has the front-right corner, about x 22 to the side wall and z 24 to the door wall. The queue belt is left of the pad.
- One claw machine per room, upgraded at the sign.
- A new player gets one free toy on their pad and spawns facing it (`Config.StarterToy`). Later visits arrive in the hall facing their own door.

## Hall

- Ceilings are non-colliding and tagged `Roof`. Fittings stay above y 22, shops fit under them. Hung decoration comes down to y 13, never over a shop (they reach into the truss at x -66).
- Decoration is scenery: nothing in it sells or opens, and no machine is on display (Nate). Props are catalog models (`Models/Props`), placed by `DecorLayout`; the centrepiece is at x 44. `tests/decor` keeps the belt, Arcade doors, spawn, cast and shop walks clear.
- Walls and floors get their look from `Surfaces`: thin non-colliding layers on plain parts, built-in materials only. Hall pilasters stand 23, 44 and 64 studs from each door's centre, room pilasters every 24; art goes between them from y 3.5 to 12. The 22 studs each side of a door belong to the entrance.
- The shops are 34×20 stalls west of spawn that sell from `Tools` and `Bags`. Never list items in `Shops.luau`.
- The server never moves a waiting toy it built: it sets `At`, and `BeltQueue` walks it there, so animation never fights replication.

## Teleport

`Teleport.go(player, cframe)` is the only way to move a player who can see it: MY ROOM, the guide card and characters use it. The client breaks the body into cubes and closes a voxel cover above every menu, the server moves the player behind it once the place has loaded, and both run backwards. Respawning uses the same cover and takes `Warp.Respawn` seconds. Pressing again is safe at any moment. Reduced motion, or Particles off, gives a plain fade. The cover makes a picture from `WarpArt.List`: a random toy on a trip, a joke death screen on respawn; its header says how to add one. Checks: `tests/teleport.luau`.

## Light

- Tune with `Lights.LAMPS`, keep one bloom and one colour grade, keep ceiling fill dim so attractions stand out. Lamps add together.
- Judge brightness only from a Studio photo. A render does not show blowout.
- Tag optional effects `MoodLight` and the few shadow casters `ShadowLight`, so the settings work.
- The title-screen renderer draws no materials or lights, so textures are only visible in Studio.

## Approved style

Nate liked the first shell pass ("using the materials, and making beams", 12-22). Match it in new map work:

- Built-in materials in layers: Brick field, DiamondPlate skirting, Metal rails, pilasters and beams, Fabric panels, CeramicTiles and Carpet floors.
- Beams that show structure: trusses, coffers, girders, corner columns.
- Thin neon in the Arcade's or area's colour, doubled with a paler line, with a slow wave on upright tubes.
- Use `Surfaces.wall` for full-height walls and `Surfaces.lining` for shorter ones.

## Lessons

- Look from a player's eye height (y 6 to 9), not only from above: planter trees filled the whole screen until their crowns were raised.
- An animation that can be pressed again halfway is driven by one number that can turn round (`Warp`), never by a chain of timers.
- Turning the character does not turn Roblox's camera: send `face` (`Map.face`).
- Name new folders carefully: tests find fixtures by name, and a second "Toy" folder broke the run.
- A sign behind a character hangs above their name tag (10 studs up or more): tags draw over signs. `tagClear` in `tests/characters.luau` checks it; add new ones there.
- Move a whole model on screen by setting each part from its true place, never by nudging with `PivotTo` deltas: a part that arrives or is rebuilt half way gets only the upward half and hangs in the air (the new toy did, `tests/rise`).
- The mock must not walk the whole map every frame: one run took many minutes.

## Gaps

- Max players is 30 in the place but there are 6 rooms: set it to 6 in Game Settings before publishing.
- Clothing and textured accessories have no readable color, so their teleport cubes use skin or neon colors.

## Files

| File | Job |
|---|---|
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
| `src/client/NeonFlow.luau` | The slow wave of light along the neon |
| `src/server/Showcase.luau` | Lamps and shafts on attractions |
| `src/server/Landmarks.luau` | The Fizz Bar and Toy Showcase |
| `src/server/Decor.luau` | Stands the props and the centrepiece in the hall and rooms |
| `src/shared/DecorLayout.luau` | Where every prop goes |
| `src/server/Teleport.luau` | The only way to move a player who can see it |
| `src/shared/Warp.luau` | Pure: the teleport's times and paths |
| `src/shared/WarpArt.luau` | The pictures its voxels make |
| `src/client/Teleport.luau` | The voxel break-up, cover and rebuild |
| `src/client/VoxelScreen.luau` | The voxel cover on its own, for any frame |
| `src/client/Map.luau` | Client side of the map, and `Map.face` |
| `src/client/Belts.luau` | The hall belt's moving slats |
| `src/client/BeltQueue.luau` | Moves the waiting toys on screen |
| `src/client/Roofs.luau` | Hides ceilings from a camera above them |
| `src/client/Atmosphere.luau` | Haze, colour and dust by area |
| `tools/greybox/` | The three.js greybox and layout check |
| `tools/studio-preview/` | Studio plugin that shows the map in the edit view |
