# Models

Everything that is not a toy or a character: claw machines, vending machines, held weapons, props, meshes.

**Read:** [models](../reference/models.md); [blender](../guides/blender.md) only if a mesh is needed.

**Check:** `bash tools/test.sh models claw_machines claw_faces flicker stands`, then render: [previews](../guides/previews.md#models).

## Rules

- Every model goes through the catalog (`src/shared/Models/Catalog.luau`) or `ToolModels`, so there is one place to find it and swap it.
- Vending machines fit 12 wide, 8 deep, 18 tall. Front is +Z, origin is the floor centre.
- Props (decoration) are `kind = "prop"` rows made in `Models/PropList.luau` from `Models/Props/`. They carry no `ModelId` once placed, so the book ignores them.
- Clock hands are `anim.kind = "hand"` (`speed` seconds a turn): `ClawIdle` sets them from server time, UTC, at any distance.
- Keep geometry as plain data, so previews and size tests use exactly what the game builds.

## Bags

- One file for each bag in `Models/Packs/`, built with `BagKit` (its header has the space and the fields). `b.gauge` makes the bar every bag must have, `b.cap` what rides on the end of its fill.
- Put the bar's words in front of everything (`pane`), and keep caps and ornaments off them: numbers hid behind both. A word on a bag (VIP) needs a dark sign of its own above the bar; between other ornaments nobody could read it.
- A joint on a character that has an Animator loses its `Transform` every frame, and the mock tests do not do that: the bars grew from the middle in Studio. Move such pieces with `C0` (`BagFills`).
- Wrap an angle (`% 360`, `% (math.pi * 2)`) before a CFrame gets it when it grows with `GetServerTimeNow`: a CFrame keeps too few digits for a number that big, and the piece stands still. Test such a model at a time of 1.79e9, not only near 0.
- The bar is wider than the body on purpose, as in Nate's reference, so an arm swung far back just touches its end.
- Draw them on a body: [previews](../guides/previews.md#models).

## Lessons

- Two faces in one plane flicker in Studio and never in a preview. `Flush` separates anchored parts as they are built and `tests/flicker` fails on any left; call it after building parts by any new path (before welds or motors exist).
- Count what must be there in a test, not by eye: all 21 claws were drawn without prongs in the first pictures, and only `tests/claw_machines.luau` noticed.
- What sticks out sideways below 8.5 studs pushes the upgrade stand away (`ToyMachines.reach`); `stands` checks the gap.

## Gaps

- Vending machine models stand nowhere in the game (Nate, 2026-12-22). They stay in the catalog.
- Custom joysticks, claws, lights and titles have slots, but no way for players to pick them.

## Files

| File | Job |
|---|---|
| `src/shared/Models/` | The catalog, specs, claw machines, weapon models |
| `src/shared/Flush.luau` | Finds faces in one plane that would flicker and pushes them apart |
| `src/server/ModelLoader.luau` | Spawns a catalogued model, or the asset swapped in for it |
| `src/server/Uploads.luau` | Fetches models uploaded from GitHub when a server starts ([how](../guides/uploading.md#models)) |
| `src/shared/ModelIds.luau` | Uploaded models |
| `src/server/Lineup.luau` | Every model in labelled lines, for looking over in Studio |
| `assets/models/` | Studio-built replacements, `<id>.rbxm` |
| `art/meshes/` | Meshes to upload ([how](../guides/uploading.md)): `winter/`; the first claw machine, unused |
| `art/source/machines.py` | Renders the game's own model specs |
| `art/source/store.py` | Roblox page icon and thumbnail ([store page](../reference/store-page.md)) |
| `art/source/storefront.py` | The page set: four icons, ten thumbnails, with and without the title |
| `art/source/thumbs.py`, `art/source/rig.py` | Click-test thumbnails and the posable dummy in them |
| `art/blender/thumbkit/` | Recipe-driven Blender thumbnails; assets stay off the repo |
| `tools/bags/` | Renders the bags on a body, and films their bars |
| `tools/machines/` | Renders claw machines, and films upgrades |
| `src/shared/Models/UpgradeBoard.luau` | UPGRADES sign |
