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
- Past Divine, colors decide the block count: a second tone in tilted or dithered patterns took toys over 900 blocks, flat bands did not.
- Pale eyes or a dark body hide the face (a black raven was a blob in Studio: use `dusk`, never `ink`). Put ink eyes on a mid or light color, and nothing in front of them.
- Build a figure bigger than about 5,000 voxels with `cut` between body and head as you go: a tail, sleeve or muzzle that reaches across the seam brings `biggest drop` to 0% without changing how it looks.
- Neon on a pale toy washes out: give eyes and glows a mid tone behind them, and a colored body.
- Pale neon (`neonrose`, `neonlilac`, `neonmint`) turns white in Roblox though Blender shows its color (Pearl Clam, seen in Studio). Large areas: plain plastic. Small glows: `neonpink`, `neonviolet`, `neoncyan`.
- A white glint in the corner of an eye disappears on a white or cream face: use `realms.dark_eyes`.
- On a ball-shaped head the eyes break up over the steps. Use a rounded box (`rbox`) for the face side.
- `separate piece(s)` on a plinth edge: the raised ground stops at x 3 to 26, z 3 to 22 with round corners, so keep props inside.

## Keepers

Toys a player buys once for coins and keeps. One stands on the pad while no won toy waits, and puts itself back together 60 seconds after each smash.

- They live in `KeeperToys/`, so no machine, book page or cabinet can hold one. `Keepers.module(id)` finds the voxels of either kind; use it wherever an id may be a Keeper.
- A smash pays a quarter of a plain toy of the newest rarity and nothing else: no Core, ticket, capsule, frenzy or charm. `padInfo.keeper` and `state.toy.keeper` say it is one. Any new reward for a broken toy has to check it.
- A won toy always comes first; the Keeper steps aside and comes back with what was already knocked off. Swapping a damaged one starts the wait, so it cannot be skipped.
- Workers leave them alone. A rebirth keeps them.
- A quarter sounds generous but is about a fifth of what winning earns a minute, so buying one is for fun and for gaps between plays. See [design](../reference/design.md) before raising it.

## Gaps

- Three of the four Keepers lose at most 3% at once (`biggest drop`), below the 15% the style guide asks for.

- A full [collection cabinet](../reference/collection.md) is about 5,000 parts, built only for the room you are near. Frame rate on a phone is unknown.

## Files

| File | Job |
|---|---|
| `src/server/ToyList.luau` | Every toy that loads, by id and tier, and the Keepers |
| `src/shared/Toys/` | Generated toy JSON. Never edit by hand |
| `art/source/toys.py` | Builds every toy; the first batch |
| `art/source/toys_common_epic.py` | 32 Common to Epic toys |
| `art/source/toys_high.py` | Legendary to Divine toys |
| `art/source/toys_astral.py`, `art/source/toys_primal.py`, `art/source/toys_abyssal.py` | The eight toys of each of those three |
| `art/source/realms.py` | Scenery those share: star floors, lava, ferns, kelp, coral; eyes for pale faces |
| `art/source/toys_eternal.py` | The eight Eternal toys: brass clockwork |
| `art/source/toys_paradox.py` | The eight Paradox toys |
| `art/source/toys_infinite.py` | The eight Infinite toys |
| `art/source/forever.py` | Shapes those share: color ropes, hearts, blossoms, single eyes, cuts |
| `art/source/toys_cosmic.py`, `art/source/toys_singularity.py` | The end-game pets of those two |
| `art/source/fine.py` | Drawing helpers for toys past Divine |
| `art/source/toys_high2.py` | 13 more of them |
| `art/source/keepers.py` | The Keepers |
| `src/shared/KeeperToys/` | Their generated JSON |
| `src/shared/Keepers.luau` | Pure: the list, buying, which one is out, the wait |
| `src/server/KeeperShelf.luau` | Their shelf in the Arcade and its plates |
| `src/client/KeeperShelf.luau` | The toys on it, only nearby |
| `src/client/KeeperShow.luau` | One building itself up on the pad, and the countdown over it |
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
