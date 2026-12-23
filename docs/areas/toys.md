# Toys and traits

Designing and generating breakable toys, and the random traits and sizes they roll.

**Read:** [toy-style](../reference/toy-style.md), [modelling](../reference/modelling.md), [toy-format](../reference/toy-format.md); [traits](../reference/traits.md) for traits and sizes.

**Check:** regenerate, then `bash tools/test.sh toys models traits`. Render with `art/source/sheet.py` and look at it.

## Rules

- A new batch gets its own `art/source/toys_<batch>.py`, so parallel threads never edit one file.
- Toys are data (boxes of voxels), not meshes, so they can break and live in Git. Ids never change once shipped.
- Original designs only.

## Lessons

- Put the Core on the far side of the neck from the piece meant to fall, or it never topples.
- Read the printed `biggest drop`: a neck that looks thin can be held by one stray voxel.

- Two pieces one voxel apart still touch if they share a face anywhere: brims, ears and raised hands beside a head held up three heads at once. Keep a clear column between them.
- Pale eyes or a dark body hide the face. Put ink eyes on a mid or light color, and nothing in front of them.

## Gaps

- A full [collection cabinet](../reference/collection.md) is about 5,000 parts, built only for the room you are near. Frame rate on a phone is unknown.

## Files

| File | Job |
|---|---|
| `src/server/ToyList.luau` | Every toy that loads, by id and tier |
| `src/shared/Toys/` | Generated toy JSON. Never edit by hand |
| `art/source/toys.py` | Builds every toy; the first batch |
| `art/source/toys_common_epic.py` | 32 Common to Epic toys |
| `art/source/toys_high.py` | Legendary to Divine toys |
| `art/source/toys_high2.py` | 13 more of them |
| `art/source/voxlib.py` | Drawing helpers, palette, size limits |
| `src/shared/Traits.luau` | Traits and sizes: names, looks, rolls |
| `src/shared/ToyStyle.luau` | How a voxel box looks, with its trait |
| `src/shared/Aura.luau` | Particles and light of a trait, and the tag that asks for its outline |
| `src/shared/CardPicture.luau` | Draws a trait's or size's card |
| `src/shared/CardIds.luau` | Uploaded card sheets |
| `src/client/Auras.luau` | Animates the glow |
| `src/client/ToyModel.luau` | A toy drawn on one client from few parts |
| `src/client/ToyPreview.luau` | A toy in a ViewportFrame, for menus |
| `art/traits/` | Card art |
| `tools/traits/` | Renders traits without Studio |
