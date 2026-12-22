# Map

The indoor arcade hall (spawn) and each player's own room.

**Owns:** `src/server/World.luau`, `src/server/Shops.luau`, `src/server/SmashPad.luau`, `src/server/SellStand.luau`, `src/server/Stations.luau`, `src/shared/Rooms.luau`, `src/client/Map.luau`, `src/client/Belts.luau`, `src/client/Roofs.luau`, `src/server/Belts.luau`, `src/server/Ceiling.luau`, `src/server/Lights.luau`, `src/server/Showcase.luau`, `src/server/Landmarks.luau`, `src/client/Atmosphere.luau`, `src/shared/BeltPath.luau`, `src/server/Conveyor.luau`, `src/client/BeltQueue.luau`, `tests/conveyor.luau`, `src/shared/MapLayout.json`, `tools/greybox/`

**Read:** `tools/greybox/README.md`, the [layout plan](https://claude.ai/artifact/UBKriWnq4qAuRS2Txo1WbJ), the [walkable greybox](https://claude.ai/artifact/TLmk2b8J7RzVwfDzkraTxH)

**Check:** `python3 tools/greybox/check.py` (overlaps, gaps under 6 studs), `lune run tests/run`.

## Rules

- Sizes and positions come from `src/shared/MapLayout.json` (studs). Change the layout there, not in code.
- The sell stand (`SellStand.luau`) has the front-right corner of each room, about x 22 to the side wall and z 24 to the door wall, and moves out with that wall (`"front-right"` in the JSON). Its `Sell` model holds the buyer, so they move together; keep decor and belts out of the corner.
- One server, 6 player rooms, 3 per side. Nate wants a big centre with vending machines, conveyor belts both directions and shops.
- Every room is 96×96. Buying a bigger one (112, 128, 128×152) is switched off (Nate 2026-12-22, "for now"): set `Economy.RoomExpansions.open = true` to bring it back. The code, `roomLevels` in the JSON and saved `data.expansion` stay; read a room's size through `Rules.roomLevel`, never the save. Set `SHOWN` in the greybox too.
- Each lot is reserved at full size. The door wall never moves; back and side walls move out, and items with `"wall"` in the JSON move with them.
- Ask `World.itemCFrame(plot, id)` where a claw or machine is now; do not cache positions, rooms grow during play.

- The hall belt is one loop (`beltLoop` in the JSON). `BeltPath` is the path the drawn arrows follow; change it with the server surfaces.
- The queue belt (`queueBelt` in the JSON, measured from the pad's middle) is left of the pad and moves with it. The server never moves a waiting toy it built: it sets `At`, and `client/BeltQueue` walks it there, so animation never fights replication.
- Ceilings are non-colliding and tagged `Roof`; the client hides them from a camera above y 22. Hall fittings stay above y 22 so shops fit under them.
- Lighting: base in `Lights`, ceiling fill in `Ceiling`, attraction lamps and shafts in `Showcase`, per-area haze and colour in `Atmosphere`. Keep ceiling fill dim so attractions stand out. Roblox adds lamps together: tune with `Lights.LAMPS`, keep one bloom and one colour grade, and judge brightness only from a Studio photo (a render does not show blowout). Tag optional effects `MoodLight` and shadow casters `ShadowLight` so the settings work; keep shadow casters few.
- Each room has a 29×29 opening over the smash pad with a skylight at y 34, for the tallest toys. Keep it clear.
- `Landmarks` builds the rarity gallery (each rarity's stage 3 claw machine) and the Fizz bar, Toy showcase, Decor lab and Gumball tower. They are scenery: nothing there sells or opens. Divine stands at the back centre framed by Mythic and Legendary; the other four are beyond the belts. Keep the lines from spawn to the walk-in shops clear (`tests/run` checks).
- A new player gets one free toy on their pad and spawns facing it (`Config.StarterToy`). Later visits arrive in the hall facing their own door; "My room" goes home.

- The tool and bag shops are 34×20 walk-in stalls west of spawn. They sell from `Tools` and `Bags`; never list items in `Shops.luau`. 14 stands each, with a `KeeperSpot` part for the shopkeeper.

## Lessons

- A sign behind a character hangs above their name tag (10 studs up or more): tags draw over signs. `tagClear` in `tests/run.luau` checks it; add new ones there.
- The smash pad (28 studs) is sized for a Colossal toy, about 27 wide and 30 tall: keep decor out of that box. Stations are 10×10, listed in `MapLayout.stations`; station 1 opens first. The pad is in the middle of the room and moves to the new middle when the room grows (`Rooms.padPosition`, `World.movePad`), with its skylight and toy, once no swing is in the air; the stations stand along the back wall and move out with it (`Stations.setLevel`). Nate 2026-12-22: leave the side walls open.
- Name new folders carefully: the tests find fixtures by name anywhere under the workspace (a second "Toy" folder broke the run).
- Keep a tall walk-in building open-fronted with low side walls, or the third-person camera has no room.

- Greybox first and walk it, then build in Roblox.
- A mock-engine dump of the world, drawn with three.js, shows layout mistakes without Studio.
- The mock test must not walk the whole map every frame: it made one run take many minutes.

- Turning the character does not turn Roblox's camera: after standing a player somewhere, send `face` (`Map.face`).

## Gaps

- Queue belt, hatch drop, pop-up and waiting label have only run on the mock engine; the label is not drawn by the preview renderer. Workers walk in straight lines and may clip the belt's front end.
- The sell stand (about 450 parts a room, 2026-12-22) has only been seen in a three.js render: check the look of the gold, the talk camera at the counter, the two prompts and phone frame rate in Studio.
- Smash pad and worker stations are not played in Studio. Stations stay empty until the workers code uses `Stations.get` and `setActive`. Toys over 23 studs tall need the skylight over the pad.
- Roofs, lamps, `Lights` and the belt loop have not been played in Studio. The camera cut-away and riding the corners need a playtest.
- Light levels, haze and shafts have only been judged in a three.js render. Tune them from Studio photos.
- Room expansion (switched off) has only run on the mock engine; its prices were placeholders.

- Not run in Studio: camera inside rooms, streaming, frame rate on a phone (about 11,000 map parts).
- Walk-in shops: camera under the roof, prompt spacing and sign text are only seen in a mock render.
- The hall gallery and landmarks are display only; making any of them usable would be a new system.
- A room has one claw machine, upgraded at the sign. No rarity machines stand along its walls (Nate 2026-12-22); that wall space is free. The book's rarity machines are found at the hall gallery.
