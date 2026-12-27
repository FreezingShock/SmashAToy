# Toy style: "Toybox Chunk"

Every toy looks like a chunky collectible figure from one toy line. Helpers are in `art/source/voxlib.py`.

## Look

1. **Plinth.** `v.plinth()` at y=0: dark rounded base with a rim in the rarity color (glowing from Legendary). Build from y=1.
2. **Chibi shape.** One oversized hero feature (usually the head) takes about 40% of the height. It must read from the front (-Z) as a silhouette.
3. **Soft bulk.** Use `rbox` and `ell` for bodies and heads. Sharp boxes are for props only.
4. **Face.** Creatures, and objects with a personality, use `v.face(x, y, mouth=...)`: 2×3 ink eyes, one white glint, blush cheeks. Painted flat, never stuck on. Robots may use a screen with neon eyes.
5. **Color.** Named colors from `PALETTE` only (`v.use("red", ...)`). One main hue, one support, one or two accents, ink for contrast. Break up big flat areas with a belly, stripe, trim or decal.
6. **Detail.** At least three small story details (buttons, stitches, laces, bolts, sprinkles) and one signature prop.
7. **Original.** No other company's characters, logos or brick styling.

## Breaking

1. **Three layers:** shell, then `v.filling(a, b)` (call it last) in candy-bright bands that fit the joke, then the Gem core.
2. **Breakaways:** at least two big pieces (head, hat, prop, wing) joined by a neck of 1 to 4 voxels, so cutting it drops the whole piece. The generator prints `biggest drop`; aim for 15% or more. Keep the grid to 22 wide, 24 tall and 20 deep: a deeper Colossal toy stands in the smash pad's bollards (`tests/map.luau`).
3. **Core:** one Gem color, 2×2×2 to 3×3×3, low and central. The game holds the Core in place, so anything touching it never falls. Keep it away from necks.

## Rarity ladder

| Rarity | Adds | Typical voxels |
|---|---|---|
| Common | One joke, one prop | 350–600 |
| Uncommon | A second prop or a vehicle | 450–800 |
| Rare | Glass or neon accents, a small scene | 600–1100 |
| Epic | Neon, three breakaways | 900–1400 |
| Legendary | Gold trim, wings or a crown | 1100–1800 |
| Mythic | Floating-looking parts on thin posts | 1400–2200 |
| Divine | A halo or orbit, white, gold and aqua glow | 1700–2600 |
| Past Divine | Its own standard, below | 5000–8000 |

## Past Divine

The end-game pets (Nate: "way more detailed than the rest", still voxels, unique, themed to the rarity). Eight toys a rarity.

1. **Fine voxels.** A 30×32×27 grid, about 2.5 times a Divine toy's voxels, at the same size in the world. `art/source/fine.py` has the shared pieces: `base` (a two-step plinth, themed), `eyes`, `shade`, `spots`, `sprite`.
2. **An animal or toy with a job** that only fits its rarity. Its theme is a thing it wears, rides or eats, never just a color.
3. **Shaded:** two or three tones a surface, in flat horizontal bands. Tilted or dithered patterns cost hundreds of blocks.
4. **Falls big.** The Core sits low in the plinth and the animal stands on a 2×3 neck above it, so one cut can drop 60 to 70%.
5. **Look at it from the front and the back** at card size before it ships.

## Where toys live

Each batch is its own module, `art/source/toys_<batch>.py`, holding toy functions and an `ALL` list. `art/source/toys.py` builds them all; pass ids after the output folder to build only those. The function name equals the toy id, and ids never change once shipped.

```python
from voxlib import Vox

def jam_golem():
    v = Vox("jam_golem", "Jam Golem", "Common", 12, 14, 10).plinth()
    v.use("red", "cream", "gempink")
    v.rbox(3, 1, 3, 8, 5, 7, "red")
    v.box(5, 6, 4, 6, 6, 5, "cream")          # neck: cut it and the head drops
    v.rbox(2, 7, 2, 9, 13, 8, "red", r=2.5)
    v.face(3, 9, mouth="ink")
    v.box(5, 2, 4, 6, 3, 5, "gempink")
    return v.filling("cream", "red")

ALL = [jam_golem]
```
