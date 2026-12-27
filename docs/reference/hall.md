# The hall, Arcade entrances and teleport

Area card: [map](../areas/map.md).

## Entrances

- `Entrance` owns the door wall within 22 studs of each door: nothing else goes there, or within 8 studs out into the hall. Trusses and door spots stay clear too.
- Arcade colours come from `ArcadeColors.of(room)`, not `rooms[].color` (greybox only).
- Preview: `tools/ui-preview/arcades`, then `world.mjs` ([previews](../guides/previews.md)).

## Hall

- Ceilings are non-colliding, tagged `Roof`. Fittings stay above y 22. Hung decoration comes down to y 13, never over a shop (they reach into the truss at x -66).
- Decoration is scenery: nothing in it sells or opens, and no machine is on display (Nate). Props are catalog models (`Models/Props`), placed by `DecorLayout`; the centrepiece is at x 44. `tests/decor` keeps the belt, Arcade doors, spawn, cast and shop walks clear.
- Walls and floors get their look from `Surfaces`: thin non-colliding layers on plain parts, built-in materials only. Art goes between pilasters, y 3.5 to 12.
- The shops are 40×20 stalls west of spawn that sell from `Tools` and `Bags`. Never list items in `Shops.luau`. Items go in price order down the left wall, across the back dais and up the right; what has no coin price stands on the round stages. A stand buys on the spot (sums in `shared/ShopBuy`), the counter still opens the buy screen.
- Waiting toys: [the ceiling line](ceiling-line.md).

## The middle

Nate picked "two big gates" (2026-12-25): the spawn pad on a low step, a runner each way (west it splits past the gate and runs along the belt to both shop fronts, Nate), a gate west to SHOPS and east to BIG SMASH (winter: THE TREE), no floor arrows. A gate's posts and its sign are separate props (`Models/Props/Gates`), so the goal trail walks under the sign. Winter's version has candy canes, snow and icicles. The two pedestals facing the pad have little pines; every empty pedestal shows the outline of a player.

## Teleport

Move a player who can see it only with `Teleport.go(player, cframe)`: a voxel cover hides the move, and respawning uses it too. Pictures: `WarpArt.List`.

## How far it loads

`Workspace.StreamingTargetRadius` stays at 1024 (tried 2026-12-25 in Studio on a copy of version 32, desktop only, phone not measured). At 256 against 1024, fps and draw calls were about the same at the pad (156/134 and 151/132), mid hall (110/763 and 106/766) and the hall's end (106/1164 and 102/1134). Part and instance counts were equal and nothing streamed out, even from the far end. Memory read lower at 256 (4.66 and 6.0 GB), but a control run back at 1024 read 4.72 GB, so the setting was not the cause. Don't try it again without a reason to expect parts to stream out.
