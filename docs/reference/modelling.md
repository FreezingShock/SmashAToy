# Making a toy that smashes well

Format and limits: `docs/reference/toy-format.md`. Generator: `art/source/toys.py` and `art/source/voxlib.py`. These points come from our own code. The [Orvale handoff](../orvale-handoff.md) has no models or modelling method.

## Build order

1. Block the silhouette with 3 or 4 big shapes (`box`, `ell`, `cyl`). It should read from the front (-Z) with one color per shape.
2. Stand it on a wide base at y=0. Anything cut off from the ground falls.
3. Use that: join a head, hat or wing with a narrow neck, so breaking the neck drops a big chunk at once.
4. Mirror with `mx=True` where the toy is symmetric.
5. Add the face and details last, one voxel proud or painted over.
6. Bury a `Gem` core low and central, so it is the reward for finishing.
7. Run the generator, then `lune run tests/run`. Look at it with `art/source/sheet.py` or in Studio.

## Budget

`src/shared/Economy.luau` targets 200, 300, 430 and 640 voxels for Common to Epic. Actual on 2026-12-22:

| Toy | Rarity | Voxels | Blocks (parts) |
|---|---|---|---|
| Biscuit Bot | Common | 206 | 30 |
| Sir Quackers | Common | 230 | 25 |
| Dozer Dino | Uncommon | 580 | 94 |
| Taco Tumbler | Uncommon | 692 | 104 |
| Moonpop Rocket | Rare | 472 | 66 |
| Spore Cottage | Rare | 632 | 96 |
| DJ Inkwell | Epic | 690 | 87 |
| Geode Dragon | Legendary | 686 | 101 |

Fewer blocks means fewer parts on screen. Large runs of one color merge up to 4 voxels a side. Speckled color does not.

A tier holds at most as many toys as the claw can reach. `tests/run.luau` fails if one can never be won.

## Big toys (Legendary to Divine)

`art/source/toys_high.py`. What it took to get them under the part limits and breaking well:

- A full `filling` added 30 to 80% more parts on toys this size. `surprise` colours only whole hidden 4x4x4 cubes, which costs almost none.
- A 4x4 neck survives a single hit. Use 2x2 or 2x3 under anything meant to fall.
- One touching voxel anywhere holds a breakaway up. Check `biggest drop` after every edit.
- Rings are expensive in parts; use them for one hero halo.
