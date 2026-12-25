# The Arcade's looks: five stages of everything in the room

Eleven parts of a player's Arcade (floor, walls, roof, beams, signs, decorations, sell stand, smash zone, workbench, collection, worker stations) each go from Classic to Neon, Gold, Crystal and Cosmic. They are bought in the ARCADE part of UPGRADES. The Blueprint Table, a late build button, opens it from the room.

**Read:** [tycoon](tycoon.md) for what stands in a room, [economy](economy.md) before a price or bonus, [ui](../reference/ui.md) for the menu.

**Check:** `bash tools/test.sh arcade_stages builds map flicker corners upgrades badges prompts`. Then look: "The Arcade's stages" in [previews](../guides/previews.md).

## Rules

- `Stages.List` says what the parts are; the numbers are in `Economy.Arcade`. The server decides and saves (`data.arcade`, part to stage; no entry is Classic). Never rename an id.
- Everything new in the room needs all five stages. Nate approved the looks and, on December 24, the prismatic Crystal.
- The room itself never changes on the server. It carries the stages in its `Stages` attribute, and each screen repaints its parts and adds pieces (`ArcadeShow`), only while the camera is near that room.
- A look finds a part by its name under the room (`Looks.areaOf`, `Looks.paint`). Renaming a part in `World`, `Room` or a stand makes it lose its looks: `arcade_stages` counts them.
- With six players there are never six rooms of pieces: at most two rooms are within 113 studs of the camera, and a touch device or a slow one gets the nearest only (about 1,650 pieces at Cosmic). The others are only repainted, which adds no parts.
- Pieces never collide, cast no shadow, and keep clear of prompts, doors and the walkways.
- A part can only be upgraded once its thing is built. Stages survive a rebirth.
- The toy machines, the front and the golden arch stay out: they have looks of their own.
- What you buy in the window plays in the room when the window closes.
- In the winter season the first stage has a look of its own ([winter](winter.md)); its pieces have a `kind` and melt (`ArcadeMotion.melt`).

## How an upgrade plays

`ArcadeMotion.Spread`: a square of light runs from the player's feet (0.3 s, then 1.5 s across). Big slabs get a sheet in the new look that grows with the light; everything else flashes and turns as it is reached; old pieces shrink, new ones pop in; then confetti, a sound and the banner. A slow device, or Particles below half, gets the same without the light and the growing.

## Adding

- **A part to upgrade:** a row in `Stages.List`, its area in `ArcadeLooks`, its pieces, its camera in `ArcadeView.VIEWS`, what it waits for in `ArcadeShow`'s `MINDS`.
- **A decoration:** in `ArcadePieces/Decor`, with all five looks, and `thing` when it belongs to something built.

## Lessons

- Repainting a 90-stud slab at one moment looks like a cut. The sheet that follows the light fixed it.
- Never lay a sheet over something with words on it: the sign goes blank for a second. Only floor, walls, roof and smash zone have them.
- The tests' game has particles off, so a film showed the plain version until `live.luau` turned them on.
- Tiles, veins and stars are pieces, not textures: Crystal and Cosmic are about 1,650 pieces a room, so they are made a few at a time and only for near rooms.
- Voxel pictures of a wall or a roof read as a black block. The menu shows the real shapes instead.

## Gaps

- Not seen in Studio: materials, reflections, frame rate with a full Crystal or Cosmic room, phones.
- `python design/economy_sim.py --looks` (2026-12-24, simulated): the Divine machine at about 56 minutes, 54 without looks. A part costs about 1.5 minutes of play for Neon, 4 for Gold, 14 for Crystal while still Mythic (1.5 once Divine) and 7 for Cosmic. All eleven are Neon at about 42 minutes and Cosmic at about 190. The collection's and the crew's bonus are not counted. Prices and bonuses are Claude's.
- Back rooms (enchanting, workers) are parked by Nate.

## Files

| File | Job |
|---|---|
| `src/shared/ArcadeStages.luau` | Pure: the parts, their price and bonus at a stage, the save |
| `src/shared/ArcadeLooks.luau` | Pure: color and material of every part at every stage; which part belongs where |
| `src/shared/ArcadeMotion.luau` | Pure: how the light spreads and pieces grow |
| `src/shared/ArcadePieces/Kit.luau` | Pure: the pen the pieces are drawn with |
| `src/shared/ArcadePieces/Shell.luau` | Pieces of the floor, walls, roof and beams |
| `src/shared/ArcadePieces/Fixtures.luau` | Pieces of the signs, stands, smash zone and stations |
| `src/shared/ArcadePieces/Decor.luau` | Rugs, door lamps, pennants |
| `src/shared/ArcadePieces/Table.luau` | The small Arcade over the Blueprint Table |
| `src/server/BlueprintTable.luau` | The table |
| `src/client/ArcadeShow.luau` | Repaints rooms, places pieces, plays an upgrade |
| `src/client/ArcadeView.luau` | The picture in the ARCADE part of UPGRADES |
