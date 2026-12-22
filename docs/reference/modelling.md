# Making a toy that smashes well

Format and limits: `docs/reference/toy-format.md`. Generator: `art/source/toys.py` and `art/source/voxlib.py`. These points come from our own code. The [Orvale handoff](../sources/orvale-handoff.md) has no models or modelling method.

## Build order

1. Block the silhouette with 3 or 4 big shapes (`box`, `ell`, `cyl`). It should read from the front (-Z) with one color per shape.
2. Stand it on a wide base at y=0. Anything cut off from the ground falls.
3. Use that: join a head, hat or wing with a narrow neck, so breaking the neck drops a big chunk at once.
4. Mirror with `mx=True` where the toy is symmetric.
5. Add the face and details last, one voxel proud or painted over.
6. Bury a `Gem` core low and central, so it is the reward for finishing.
7. Run the generator, then `lune run tests/models`. Look at it with `art/source/sheet.py` or in Studio.

## Budget

Look and layered interiors are covered in [toy-style.md](toy-style.md). Voxel count does not affect bag trips or smash time, so the budget that matters is blocks (parts on screen). The first eight toys, remade on 2026-12-22:

| Toy | Rarity | Voxels | Blocks | Biggest single drop |
|---|---|---|---|---|
| Biscuit Bot | Common | 963 | 162 | 43% |
| Sir Quackers | Common | 1081 | 212 | 40% |
| Taco Tumbler | Uncommon | 1549 | 209 | 31% |
| Dozer Dino | Uncommon | 1506 | 249 | 37% |
| Moonpop Rocket | Rare | 1105 | 251 | 13% |
| Spore Cottage | Rare | 1939 | 320 | 50% |
| DJ Inkwell | Epic | 2029 | 361 | 43% |
| Geode Dragon | Legendary | 2083 | 369 | 27% |

A neck only snaps reliably in play if its cross-section is about 2×2. Wider necks survive hits.

Fewer blocks means fewer parts on screen. Large runs of one color merge up to 4 voxels a side. Speckled color does not.

## Big toys (Legendary to Divine)

`art/source/toys_high.py`. What it took to get them under the part limits and breaking well:

- A full `filling` added 30 to 80% more parts on toys this size. `surprise` colours only whole hidden 4x4x4 cubes, which costs almost none.
- A 4x4 neck survives a single hit. Use 2x2 or 2x3 under anything meant to fall.
- One touching voxel anywhere holds a breakaway up. Check `biggest drop` after every edit.
- Rings are expensive in parts; use them for one hero halo.

## Common to Epic batch 2

`art/source/toys_common_epic.py` (32 toys). Helpers there: `collar` cuts a seam down to a 2x2 joint, `finish` pours a candy centre as large as the part budget allows.

- The Core holds whatever it touches. A head or body with the Core inside never falls, so put the Core below the neck.
- A prop that touches the breakaway and the base (straw, staff, lollipop, chopsticks) holds it up.

