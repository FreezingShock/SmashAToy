# Map

The indoor arcade hall (spawn) and each player's own room.

**Owns:** `src/server/World.luau`, `src/server/SmashPad.luau`, `src/server/Stations.luau`, `src/shared/Rooms.luau`, `src/client/Map.luau`, `src/shared/MapLayout.json`, `tools/greybox/`

**Read:** `tools/greybox/README.md`, the [layout plan](https://claude.ai/artifact/UBKriWnq4qAuRS2Txo1WbJ), the [walkable greybox](https://claude.ai/artifact/TLmk2b8J7RzVwfDzkraTxH)

**Check:** `python3 tools/greybox/check.py` (overlaps, gaps under 6 studs), `lune run tests/run`.

## Rules

- Sizes and positions come from `src/shared/MapLayout.json` (studs). Change the layout there, not in code.
- One server, 6 player rooms, 3 per side. Nate wants a big centre with vending machines, conveyor belts both directions and shops.
- Rooms start at 96×96 and are bought bigger on the Upgrades board (112, 128, then 128×152): `roomLevels` in the JSON, rules in `src/shared/Rooms.luau`, prices in `Economy.RoomExpansions`. Nate 2026-12-22 wants them big from the start with space to grow.
- Each lot is reserved at full size. The door wall never moves; back and side walls move out, and items with `"wall"` in the JSON move with them.
- Ask `World.itemCFrame(plot, id)` where a claw or machine is now; do not cache positions, rooms grow during play.

- A new player gets one free toy on their pad and spawns facing it (`Config.StarterToy`). Later visits arrive in the hall facing their own door; "My room" goes home.

## Lessons

- The smash pad (28 studs) is sized for a Colossal toy, about 27 wide and 30 tall: keep decor out of that box. Stations are 10×10, listed in `MapLayout.stations`; station 1 opens first.
- Name new folders carefully: the tests find fixtures by name anywhere under the workspace (a second "Toy" folder broke the run).

- Greybox first and walk it, then build in Roblox.
- A mock-engine dump of the world, drawn with three.js, shows layout mistakes without Studio.
- The mock test must not walk the whole map every frame: it made one run take many minutes.

- Turning the character does not turn Roblox's camera: after standing a player somewhere, send `face` (`Map.face`).

## Gaps

- Smash pad and worker stations are not played in Studio. Stations stay empty until the workers code uses `Stations.get` and `setActive`. Toys over 23 studs tall need the skylight over the pad.

- Room expansion has only run on the mock engine. Prices are placeholders until the design thread replies.
- The walkthrough greybox shows rooms at mixed levels.

- Not run in Studio: conveyor belts, camera inside rooms, streaming, frame rate on a phone (about 11,000 map parts).
- Hall machines, Room decor, Boosts, Toy exchange and Prize drum are signs that say soon. Their names are placeholders.
- Room vending machines are display only. The book counts one when the player walks up to it; `World.setUnlocked` marks covered ones so they do not count.
