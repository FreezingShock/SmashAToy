"""Legendary, Mythic and Divine toys, in the Toybox Chunk style (docs/reference/toy-style.md).

The Core sits inside each toy's main body. The game holds the Core in place, so the body stays up
until the end and the big props around it are what fall."""
import math
import numpy as np
from voxlib import Vox


def centres(v):
    return np.indices(v.g.shape) + 0.5


def tube(v, points, radius, c, mx=False, only=None):
    """Rounded limb through `points` (voxel-corner space). `radius` is one number or one per point."""
    v.use(c)
    p = centres(v)
    radii = radius if isinstance(radius, (list, tuple)) else [radius] * len(points)
    mask = np.zeros(v.g.shape, bool)
    for (a, b), (ra, rb) in zip(zip(points, points[1:]), zip(radii, radii[1:])):
        a, b = np.array(a, float), np.array(b, float)
        d = b - a
        rel = p - a[:, None, None, None]
        t = np.clip((rel * d[:, None, None, None]).sum(0) / max(d @ d, 1e-9), 0, 1)
        off = rel - t[None] * d[:, None, None, None]
        mask |= (off ** 2).sum(0) <= (ra + (rb - ra) * t) ** 2
    v._set(mask | mask[::-1] if mx else mask, c, only)
    return v


def surprise(v, *names):
    """Call last. The candy inside: whole hidden 4x4x4 cubes get one colour per layer, so breaking
    a big body spills bright chunks without adding many parts."""
    v.use(*names)
    free = v.hidden() & ~np.isin(v.g, [i + 1 for i, p in enumerate(v.palette) if p["kind"] == "Gem"])
    for x in range(0, v.g.shape[0] - 3, 4):
        for y in range(0, v.g.shape[1] - 3, 4):
            for z in range(0, v.g.shape[2] - 3, 4):
                cube = (slice(x, x + 4), slice(y, y + 4), slice(z, z + 4))
                if free[cube].all():
                    n = names[(y // 4) % len(names)]
                    v.g[cube] = v.keys[n]
                    v.inner.add(v.keys[n])
    return v


def ring(v, cx, cy, cz, big, small, c, axis="y", only=None):
    """A torus: a halo (axis y) or a hoop facing the front (axis z)."""
    v.use(c)
    p = centres(v) - np.array([cx, cy, cz])[:, None, None, None]
    i = "xyz".index(axis)
    a, b = [k for k in range(3) if k != i]
    around = np.sqrt(p[a] ** 2 + p[b] ** 2) - big
    v._set(around ** 2 + p[i] ** 2 <= small ** 2, c, only)
    return v


# ---------------------------------------------------------------- Legendary

def clockwork_phoenix():
    v = Vox("clockwork_phoenix", "Clockwork Phoenix", "Legendary", 20, 22, 16).plinth(2, 2, 17, 13)
    v.use("gunmetal", "copper", "gold", "red", "orange", "amber", "cream", "crimson", "neonyellow", "steel", "ink", "white", "gemgold")
    # gear pedestal with teeth
    v.cyl("y", 10, 8, 1, 3, 4.6, "gunmetal").cyl("y", 10, 8, 2, 2, 3.0, "copper")
    for k in range(8):
        a = k * math.pi / 4
        x, z = int(10 + 5.2 * math.cos(a)), int(8 + 5.2 * math.sin(a))
        v.box(x - 1, 1, z - 1, x, 2, z, "steel")
    v.box(8, 4, 6, 11, 5, 9, "copper")
    # body and clock belly
    v.rbox(6, 5, 4, 13, 11, 11, "red", r=2.5)
    v.cyl("z", 10, 8.5, 3, 3, 3.3, "gold").cyl("z", 10, 8.5, 3, 3, 2.3, "cream")
    v.box(9, 8, 3, 9, 10, 3, "ink").box(10, 8, 3, 11, 8, 3, "ink")
    # head, beak, crest
    v.box(9, 12, 6, 10, 12, 8, "copper")
    v.rbox(5, 13, 3, 14, 19, 10, "orange", r=3)
    v.face(7, 15)
    v.box(9, 14, 1, 10, 15, 3, "gold").box(9, 13, 2, 10, 13, 2, "amber")
    v.box(9, 20, 6, 10, 20, 7, "gold")
    tube(v, [(10, 21, 6.5), (10, 21.6, 9)], 1.0, "neonyellow")
    tube(v, [(9, 20.5, 6.5), (6.5, 21.5, 7.5)], 0.8, "amber", mx=True)
    # wings: a gear hinge, then three rows of feathers sweeping up
    v.box(5, 9, 7, 5, 10, 8, "gold", mx=True)
    v.cyl("z", 3, 10, 6, 8, 2.0, "gold", mx=True).cyl("z", 3, 10, 6, 6, 0.9, "copper", mx=True)
    tube(v, [(2.6, 11, 7.5), (1.2, 17.5, 8)], [1.7, 1.0], "crimson", mx=True)
    tube(v, [(2.6, 10, 8), (0.6, 14, 8.5)], [1.7, 1.0], "orange", mx=True)
    tube(v, [(2.6, 9.5, 8.5), (0.8, 9, 9)], [1.6, 1.0], "amber", mx=True)
    v.box(1, 18, 7, 1, 19, 8, "neonyellow", mx=True).box(0, 15, 8, 0, 15, 8, "neonyellow", mx=True)
    # tail plumes
    for x, top, c in ((10, 4, "amber"), (7, 5, "orange"), (13, 5, "orange")):
        tube(v, [(10, 7.5, 11), (x, 8, 13.5), (x, top + 8, 15)], [1.6, 1.2, 1.0], c)
        v.box(min(x, 19), top + 8, 14, min(x, 19), top + 9, 15, "neonyellow")
    v.box(9, 7, 6, 10, 8, 8, "gemgold")
    return surprise(v, "amber", "orange", "crimson")


def kraken_galleon():
    v = Vox("kraken_galleon", "Kraken Treasure Galleon", "Legendary", 20, 22, 18).plinth()
    v.use("blue", "sky", "white", "purple", "lilac", "brown", "choc", "tan", "gold", "cream", "red", "ink", "neonyellow", "gemaqua")
    # choppy sea
    v.rbox(1, 1, 1, 18, 1, 16, "blue", r=3)
    for x, z in ((2, 3), (16, 2), (3, 14), (15, 14), (10, 1), (1, 9), (17, 8), (8, 16)):
        v.box(x, 2, z, x + 1, 2, z, "sky").put(x, 2, z, "white")
    # the kraken's head
    v.ell(10, 5.5, 8, 6, 5.5, 5.5, "purple", clip=(2, 10))
    v.rbox(7, 1, 4, 12, 3, 11, "purple")
    v.face(6, 5, mouth="ink")
    for x, y in ((6, 9), (13, 9), (8, 10)):
        v.paint(x, y, "lilac")
    # tentacles, each a breakaway of its own
    tube(v, [(5, 2.5, 6), (2, 2.5, 3), (1.5, 6, 2.5), (2.5, 9, 3), (4, 8.5, 3)], [1.7, 1.5, 1.2, 0.9, 0.8], "purple")
    tube(v, [(15, 2.5, 6), (18, 3, 4), (18.3, 8, 4), (18, 12, 5)], [1.7, 1.5, 1.2, 1.0], "purple")
    tube(v, [(6, 2.5, 12), (3, 3, 15), (2, 7, 15.5), (3.5, 8.5, 15)], [1.6, 1.3, 1.0, 0.8], "purple")
    tube(v, [(14, 2.5, 12), (17, 3, 15), (18, 7, 15), (16.5, 9, 14.5)], [1.6, 1.3, 1.0, 0.8], "purple")
    for x, y, z in ((2, 4, 2), (1, 6, 2), (2, 8, 2), (18, 5, 3), (18, 8, 3), (18, 10, 3)):
        if v.g[x, y, z]:
            v.put(x, y, z, "lilac")
    # treasure chest held up high
    v.rbox(17, 13, 2, 19, 15, 5, "brown", r=0.8).box(17, 14, 2, 19, 14, 2, "gold").put(18, 14, 1, "neonyellow")
    v.box(17, 16, 3, 19, 16, 4, "gold")
    # galleon on a geyser
    v.box(9, 10, 8, 10, 11, 9, "sky")
    v.rbox(5, 12, 4, 14, 13, 13, "brown", r=1.5)
    v.rbox(4, 14, 3, 15, 14, 14, "choc", r=1)
    v.box(8, 12, 2, 11, 14, 3, "brown").box(9, 14, 0, 10, 14, 2, "gold")
    v.box(5, 15, 11, 14, 16, 14, "brown").box(5, 17, 11, 14, 17, 14, "gold")
    for x in (7, 9, 11):
        v.put(x, 16, 11, "neonyellow")
    for x in (6, 9, 12):
        v.box(x, 13, 4, x + 1, 13, 4, "ink")
    # masts and sails
    v.box(9, 15, 7, 10, 21, 8, "tan")
    v.rbox(5, 16, 6, 14, 18, 6, "cream", r=1).box(5, 17, 6, 14, 17, 6, "red")
    v.rbox(6, 19, 6, 13, 20, 6, "cream", r=0.8)
    v.box(8, 20, 5, 11, 21, 5, "ink").box(9, 21, 5, 10, 21, 5, "white")
    v.box(9, 3, 7, 10, 4, 9, "gemaqua")
    return surprise(v, "lilac", "sky", "purple")


def stormforge_titan():
    v = Vox("stormforge_titan", "Stormforge Titan", "Legendary", 20, 22, 14).plinth(2, 1, 17, 12)
    v.use("navy", "blue", "steel", "gunmetal", "gold", "white", "ink", "neoncyan", "neonyellow", "red", "gemblue")
    # feet and legs
    v.rbox(4, 1, 2, 8, 3, 9, "gunmetal", r=1, mx=True).box(5, 1, 2, 7, 1, 2, "gold", mx=True)
    v.box(5, 4, 5, 7, 6, 8, "steel", mx=True).rbox(5, 5, 3, 8, 6, 8, "navy", r=1, mx=True)
    # hips and chest
    v.rbox(5, 7, 4, 14, 8, 9, "gunmetal", r=1)
    v.rbox(4, 9, 3, 15, 13, 10, "navy", r=2)
    v.box(7, 9, 3, 12, 13, 3, "gold").box(8, 10, 3, 11, 12, 3, "neoncyan").box(9, 11, 2, 10, 11, 2, "white")
    v.put(5, 12, 3, "neonyellow", mx=True)
    # helmet: the big head
    v.box(9, 14, 6, 10, 14, 7, "steel")
    v.rbox(5, 15, 3, 14, 20, 9, "blue", r=2)
    v.box(7, 16, 3, 12, 18, 3, "ink").box(8, 17, 3, 8, 18, 3, "neoncyan", mx=True).box(9, 16, 3, 10, 16, 3, "neoncyan")
    v.box(9, 21, 4, 10, 21, 9, "red")
    tube(v, [(6.5, 18, 6.5), (4.5, 20, 6), (4.5, 21.8, 5)], [1.1, 0.9, 0.7], "gold", mx=True)
    # shoulders, thin arms, huge fists
    v.rbox(1, 11, 4, 4, 14, 9, "gold", r=1.5, mx=True)
    v.box(2, 7, 6, 3, 10, 7, "steel", mx=True)
    v.rbox(0, 3, 3, 3, 7, 9, "blue", r=1.5, mx=True)
    v.box(0, 6, 3, 3, 6, 9, "gold", mx=True, only="blue")
    for x in (1, 3):
        v.put(x, 4, 2, "steel", mx=True)
    # storm engines on the back
    v.box(6, 11, 11, 7, 12, 12, "gunmetal", mx=True)
    v.cyl("y", 6, 12.6, 10, 18, 1.5, "steel", mx=True)
    v.cyl("y", 6, 12.6, 19, 19, 1.2, "gold", mx=True)
    tube(v, [(6, 20, 12.5), (5, 21.8, 12.8)], 0.9, "neoncyan", mx=True)
    v.box(9, 10, 5, 10, 11, 7, "gemblue")
    return surprise(v, "neoncyan", "gunmetal", "blue")


# ---------------------------------------------------------------- Mythic

def moon_whale():
    v = Vox("moon_whale", "Moon Whale City", "Mythic", 20, 22, 20).plinth(2, 2, 17, 17)
    v.use("sky", "blue", "navy", "cream", "white", "lilac", "pink", "teal", "amber", "gold", "neonyellow", "neoncyan", "neonpink", "gemviolet")
    # water spout holding the whale up
    v.rbox(2, 1, 2, 17, 1, 17, "sky", r=4)
    v.cyl("y", 10, 10, 2, 6, 2.4, "sky")
    for x, z in ((4, 6), (15, 7), (5, 14), (14, 14), (9, 3)):
        v.box(x, 2, z, x + 1, 3, z, "white")
    # whale
    v.ell(10, 9, 8.5, 7, 5.0, 7.2, "blue")
    v.ell(10, 7.2, 8.5, 6.6, 3.6, 7.0, "cream", only="blue", clip=(0, 7))
    for x in (6, 9, 12):
        for y in (5, 6):
            v.paint(x, y, "lilac")
    v.face(6, 8, mouth="ink")
    tube(v, [(10, 10, 14), (10, 11, 17), (10, 14, 18)], [3.0, 1.8, 1.2], "blue")
    tube(v, [(10, 14, 18), (6, 17, 18.5)], [1.4, 0.8], "sky", mx=True)
    tube(v, [(4, 8.5, 8), (1.2, 7, 10), (0.8, 5.5, 11)], [1.4, 1.1, 0.8], "sky", mx=True)
    # village riding on the spray from its blowhole
    v.box(9, 13, 8, 10, 15, 9, "sky")
    v.rbox(4, 16, 5, 15, 16, 13, "teal", r=2)
    for x0, z0, x1, z1, top, wall, roof in (
        (5, 6, 7, 8, 18, "cream", "pink"), (12, 6, 14, 8, 17, "lilac", "amber"),
        (12, 10, 14, 12, 19, "cream", "blue"), (5, 10, 7, 12, 17, "lilac", "pink"),
    ):
        v.box(x0, 17, z0, x1, top, z1, wall)
        v.box(x0 - 1, top + 1, z0, x1 + 1, top + 1, z1, roof).box(x0, top + 2, z0, x1, top + 2, z1, roof)
        v.put(x0 + 1, 17, z0, "amber").put(x0 + 1, 18, z0, "neonyellow")
    v.box(9, 17, 8, 10, 17, 9, "gold")
    # crescent moon over the town
    for x, y0, y1 in ((7, 19, 21), (8, 18, 19), (9, 18, 18), (10, 18, 18), (11, 18, 18), (12, 19, 19)):
        v.box(x, y0, 8, x, y1, 8, "neonyellow")
    v.put(8, 21, 8, "neonyellow")
    # floating lanterns on strings
    v.box(1, 11, 6, 4, 11, 6, "gold", mx=True).box(1, 12, 6, 1, 14, 6, "gold", mx=True)
    v.rbox(0, 15, 5, 2, 17, 7, "neonpink", r=1, mx=True).box(0, 18, 5, 2, 18, 7, "gold", mx=True).put(1, 19, 6, "gold", mx=True)
    v.box(9, 8, 8, 10, 9, 10, "gemviolet")
    return surprise(v, "lilac", "sky", "blue")


def volcano_tortoise():
    v = Vox("volcano_tortoise", "Volcano Tortoise", "Mythic", 20, 22, 20).plinth()
    v.use("green", "lime", "forest", "tan", "brown", "choc", "dusk", "slate", "orange", "red", "neonyellow", "cloud", "white", "cream", "gemgreen")
    # stubby legs
    v.rbox(2, 1, 6, 5, 4, 9, "green", r=1, mx=True).rbox(2, 1, 14, 5, 4, 17, "green", r=1, mx=True)
    for x in (2, 4):
        v.put(x, 1, 5, "cream", mx=True)
    # shell
    v.ell(10, 5, 13, 7.6, 6.0, 6.6, "forest", clip=(3, 10))
    v.box(2, 4, 6, 17, 4, 17, "tan", only="forest")
    for x, y, z in ((3, 7, 8), (3, 7, 14), (6, 9, 6), (13, 9, 6), (6, 9, 17), (13, 9, 17), (9, 7, 18)):
        v.ell(x + 0.5, y + 0.5, z + 0.5, 1.8, 1.8, 1.8, "lime", only="forest")
    # big friendly head on a short neck
    v.box(9, 5, 4, 10, 7, 7, "green")
    v.rbox(5, 4, 0, 14, 11, 4, "green", r=2.2)
    v.face(7, 6, mouth="choc")
    v.box(6, 12, 1, 7, 12, 2, "forest", mx=True)
    # volcano on a rock stump
    v.box(9, 11, 11, 10, 11, 13, "dusk")
    v.cyl("y", 10, 12, 12, 13, 4.6, "brown").cyl("y", 10, 12, 14, 15, 3.8, "choc").cyl("y", 10, 12, 16, 17, 3.0, "brown")
    v.cyl("y", 10, 12, 18, 18, 2.6, "choc").cyl("y", 10, 12, 18, 18, 1.7, "neonyellow")
    for x, z, low in ((9, 8, 13), (13, 10, 13), (7, 11, 12), (12, 15, 13)):
        tube(v, [(10, 18.5, 12), (x + 0.5, 17, z + 0.5), (x + 0.5, low + 0.5, z)], 0.9, "orange")
    v.ell(10, 20, 12, 1.8, 1.4, 1.8, "slate").ell(11.5, 21, 12.5, 2.6, 1.2, 2.4, "cloud")
    # palm tree and hut riding the shell
    tube(v, [(4.5, 9, 13), (2.5, 13, 13), (2.5, 16, 12.5)], 0.9, "tan")
    for dx, dz in ((-2.5, 0), (3, 0), (0, -3), (0, 3)):
        tube(v, [(2.5, 16.5, 12.5), (2.5 + dx, 15.5, 12.5 + dz)], [1.3, 0.8], "lime")
    v.box(14, 9, 10, 17, 12, 13, "cream")
    v.box(13, 13, 9, 18, 13, 14, "red").box(14, 14, 10, 17, 14, 13, "red").box(15, 15, 11, 16, 15, 12, "red")
    v.box(15, 10, 9, 16, 11, 9, "choc")
    v.box(9, 6, 12, 10, 7, 14, "gemgreen")
    return surprise(v, "neonyellow", "orange", "red")


def haunted_carousel():
    v = Vox("haunted_carousel", "Haunted Carousel", "Mythic", 20, 22, 20).plinth()
    v.use("dusk", "purple", "lilac", "orange", "amber", "gold", "white", "cloud", "ink", "lime", "forest", "neonpink", "neoncyan", "neonyellow", "gemviolet")
    v.cyl("y", 10, 10, 1, 1, 9.4, "dusk").cyl("y", 10, 10, 2, 2, 8.0, "dusk").cyl("y", 10, 10, 3, 3, 7.6, "purple")
    for k in range(6):
        a = k * math.pi / 3
        v.put(int(10 + 8.6 * math.cos(a)), 2, int(10 + 8.6 * math.sin(a)), "neonyellow")
    v.cyl("y", 10, 10, 4, 7, 3.0, "lilac").box(9, 8, 9, 10, 13, 11, "gold")
    v.cyl("y", 10, 10, 5, 5, 3.0, "gold")
    # haunted house front on the hub
    v.box(8, 4, 7, 11, 7, 7, "ink").box(8, 7, 7, 8, 7, 7, "orange", mx=True)
    # striped tent roof
    for y, r in ((13, 9.4), (14, 9.0), (15, 7.0), (16, 7.0), (17, 4.0), (18, 4.0)):
        v.cyl("y", 10, 10, y, y, r, "purple")
    p = centres(v)
    stripe = (np.floor((np.arctan2(p[2] - 10, p[0] - 10) + math.pi) / (math.pi / 4)) % 2 == 0)
    v._set(stripe & (p[1] > 13) & (v.g == v.keys["purple"]), "orange")
    v.cyl("y", 10, 10, 13, 13, 9.4, "gold")
    # ghost riders hanging from the roof on poles
    for x, z, glow in ((10, 2.5, "neoncyan"), (17.5, 10, "neonpink"), (10, 17.5, "neoncyan"), (2.5, 10, "neonpink")):
        x0, z0 = int(x - 1), int(z - 1)
        v.box(x0, 9, z0, x0, 12, z0, "gold")
        v.rbox(x0 - 1, 5, z0 - 1, x0 + 2, 9, z0 + 1, "white", r=1.6)
        v.put(x0, 8, z0 - 1, "ink").put(x0 + 1, 8, z0 - 1, "ink").put(x0, 6, z0 - 1, glow)
    # pumpkin lord on the roof
    v.box(9, 18, 9, 10, 18, 10, "forest")
    v.ell(10, 19.8, 10, 3.6, 2.4, 3.2, "orange", clip=(18, 21))
    for x in (8, 11):
        v.paint(x, 20, "neonyellow")
    for x in (8, 9, 10, 11):
        v.paint(x, 19, "ink")
    v.box(9, 21, 9, 10, 21, 10, "lime")
    v.box(9, 4, 9, 10, 5, 11, "gemviolet")
    return surprise(v, "neonpink", "lime", "amber")


def koi_pagoda():
    v = Vox("koi_pagoda", "Lantern Koi Pagoda", "Mythic", 20, 22, 18).plinth()
    v.use("teal", "sky", "cream", "red", "crimson", "gold", "brown", "white", "orange", "amber", "green", "pink", "ink", "neonyellow", "gemaqua")
    v.rbox(1, 1, 1, 18, 1, 16, "teal", r=4)
    for x, z in ((3, 3), (4, 13), (14, 3)):
        v.rbox(x, 2, z, x + 2, 2, z + 2, "green", r=1.4).put(x + 1, 3, z + 1, "pink")
    # three storeys, at the back right
    for y, half, top in ((2, 4, 5), (9, 3, 11), (15, 2, 17)):
        v.box(13 - half, y, 11 - half, 12 + half, top, 10 + half, "cream")
        for x in (13 - half, 12 + half):
            v.box(x, y, 11 - half, x, top, 11 - half, "brown")
        v.box(11, y + 1, 11 - half, 12, y + 2, 11 - half, "neonyellow")
        v.rbox(11 - half, top + 1, 9 - half, 14 + half, top + 1, 12 + half, "red", r=1.2)
        v.box(11 - half, top + 2, 11 - half, 12 + half, top + 2, 12 + half, "crimson")
        for x in (11 - half, 14 + half):
            for z in (9 - half, 12 + half):
                xi, zi = min(max(x + (1 if x < 12 else -1), 0), 19), z + (1 if z < 11 else -1)
                v.put(xi, top + 2, zi, "gold")
    v.box(12, 8, 10, 13, 8, 11, "brown").box(12, 14, 10, 13, 14, 11, "brown")
    v.box(12, 20, 10, 13, 21, 11, "gold")
    # lanterns hanging from the lowest roof
    for x, z in ((8, 6), (18, 6), (18, 15)):
        v.put(x, 6, z, "gold").box(x - 1, 3, z - 1, x, 5, z, "neonyellow" if x == 8 else "amber")
    # the great koi leaping out of the pond
    tube(v, [(4, 1.5, 12), (3, 6, 10), (4, 10, 7), (5, 13.5, 6)], [1.8, 1.7, 1.2, 2.0], "white")
    v.rbox(0, 11, 2, 6, 17, 8, "white", r=3)
    for cx, cy, cz, r in ((5, 17, 6, 2.6), (2, 8, 9, 2.2), (5, 11, 8, 2.0), (3, 4, 11, 1.9), (7, 14, 5, 1.6)):
        v.ell(cx, cy, cz, r, r, r, "orange", only="white")
    front = lambda x, y: int(np.flatnonzero(v.g[x, y])[0])
    for x in (1, 5):
        for dx in (0, 1):
            for y in (13, 14, 15):
                v.put(x + dx, y, front(x + dx, y), "ink")
        v.put(x, 15, front(x, 15), "white")
    for x in (2, 3, 4):
        v.put(x, 11, front(x, 11), "crimson")
    v.box(1, 12, 1, 1, 12, 2, "gold").box(0, 9, 1, 0, 12, 1, "gold").box(5, 12, 1, 5, 12, 2, "gold").box(6, 9, 1, 6, 12, 1, "gold")
    tube(v, [(4.5, 17.5, 6), (4.5, 20.5, 8.5)], [1.2, 0.8], "amber")
    tube(v, [(2, 9, 9), (0.8, 8, 12)], [1.2, 0.8], "amber")
    tube(v, [(5, 9, 9), (7, 7.5, 10)], [1.2, 0.8], "amber")
    v.box(12, 3, 10, 13, 4, 11, "gemaqua")
    return surprise(v, "pink", "sky", "amber")


# ---------------------------------------------------------------- Divine

def solar_lion():
    v = Vox("solar_lion", "Solar Lion", "Divine", 22, 24, 18).plinth(1, 1, 20, 16)
    v.use("white", "cloud", "cream", "gold", "amber", "orange", "ink", "choc", "neonyellow", "neoncyan", "gemgold")
    v.rbox(3, 1, 3, 18, 2, 14, "cloud", r=2.5)
    for x in (4, 8, 13, 17):
        v.put(x, 2, 3, "neoncyan")
    # sitting body
    v.rbox(6, 3, 6, 15, 9, 13, "cream", r=2.5)
    v.rbox(4, 3, 9, 7, 7, 14, "cream", r=1.8, mx=True)
    v.rbox(6, 3, 3, 9, 7, 6, "white", r=1, mx=True)
    v.box(6, 3, 2, 9, 4, 3, "white", mx=True).box(7, 3, 2, 7, 3, 2, "gold", mx=True)
    v.box(8, 8, 5, 13, 9, 5, "gold").box(10, 8, 4, 11, 9, 4, "neoncyan")
    v.box(10, 10, 8, 11, 11, 9, "cream")
    # mane: a sunburst of rays round a big head
    for k in range(12):
        if k in (5, 6, 7):
            continue
        a = math.pi / 2 + k * math.pi / 6
        tube(v, [(11 + 4.5 * math.cos(a), 16.5 + 4.0 * math.sin(a), 8),
                 (11 + 8.6 * math.cos(a), 16.5 + 6.4 * math.sin(a), 8.5)],
             [1.7, 0.7], "amber" if k % 2 else "orange")
    v.cyl("z", 11, 16.5, 6, 10, 5.4, "gold")
    v.rbox(6, 12, 2, 15, 20, 8, "cream", r=2.8)
    v.face(8, 15)
    v.rbox(9, 12, 1, 12, 14, 2, "white", r=0.8).box(10, 14, 1, 11, 14, 1, "choc").box(10, 12, 1, 11, 12, 1, "ink")
    v.rbox(5, 19, 4, 7, 21, 6, "cream", r=1, mx=True).put(6, 20, 4, "orange", mx=True)
    v.box(10, 19, 2, 11, 20, 2, "neoncyan")
    # halo above, on one thin spire
    v.box(10, 20, 8, 11, 22, 9, "gold")
    ring(v, 11, 22.5, 9, 4.8, 1.05, "neonyellow")
    v.box(7, 22, 8, 14, 22, 9, "gold", only="")
    # tail with a comet on the end
    tube(v, [(14, 4, 13), (19, 4, 15), (20, 8, 15.5), (19.5, 11, 15.5)], [1.2, 1.1, 1.0, 0.9], "cream")
    v.ell(19.5, 12.5, 15.5, 2.2, 2.4, 2.2, "orange").ell(19.5, 14.5, 15.5, 1.2, 1.4, 1.2, "neonyellow")
    # two little suns orbiting on golden arms
    tube(v, [(7, 6, 9), (3, 7, 5), (2, 9, 4)], 0.8, "gold")
    v.ell(2.2, 10.5, 4, 2.1, 2.1, 2.1, "neonyellow")
    tube(v, [(7, 4, 12), (3, 4, 15), (2.5, 6, 15)], 0.8, "gold")
    v.ell(2.5, 7.5, 15, 2.0, 2.0, 2.0, "neoncyan")
    v.box(10, 5, 9, 11, 6, 10, "gemgold")
    return surprise(v, "neonyellow", "amber", "white")


def world_tree():
    v = Vox("world_tree", "World Tree Isles", "Divine", 22, 24, 20).plinth(2, 2, 19, 17)
    v.use("brown", "tan", "choc", "green", "lime", "forest", "mint", "cream", "white", "gold", "red", "sky", "ink", "neoncyan", "neonyellow", "gemgreen")
    v.rbox(4, 1, 4, 17, 2, 15, "forest", r=4)
    # trunk with a sleepy old face, and roots
    v.rbox(7, 3, 6, 14, 11, 13, "brown", r=2.5)
    for x, z in ((3, 4), (18, 4), (3, 15), (18, 15)):
        tube(v, [(11, 5, 10), (x + 0.5, 2.5, z + 0.5)], [2.0, 0.9], "brown")
    v.face(8, 7, mouth="choc")
    v.box(7, 11, 5, 9, 11, 6, "choc", mx=True).box(9, 4, 5, 12, 5, 6, "tan")
    # canopy
    for cx, cy, cz, rx, ry, rz, c in (
        (11, 17.5, 10, 6.5, 3.6, 6, "green"), (6.5, 17, 10, 3.8, 2.8, 3.8, "forest"), (15.5, 17, 10, 3.8, 2.8, 3.8, "forest"),
        (11, 19.5, 10, 4.5, 2.6, 4.5, "lime"), (11, 17, 14, 4, 2.6, 3.5, "mint"),
    ):
        v.ell(cx, cy, cz, rx, ry, rz, c)
    v.box(10, 12, 9, 11, 14, 11, "brown")
    for x, y in ((8, 18), (13, 17), (11, 20), (6, 17), (16, 16), (10, 16)):
        v.paint(x, y, "neonyellow")
    # floating isles on vines: left has a cottage, right a waterfall shrine, back a tiny tree
    for side, vine_y in ((0, 9), (1, 10)):
        x0 = 0 if side == 0 else 17
        tube(v, [(8 if side == 0 else 14, vine_y, 8), (x0 + 2.5, vine_y - 1, 6)], 0.85, "forest")
        v.rbox(x0, vine_y - 3, 3, x0 + 4, vine_y - 2, 8, "tan", r=1.6)
        v.box(x0, vine_y - 1, 3, x0 + 4, vine_y - 1, 8, "lime")
    v.box(1, 9, 4, 3, 11, 6, "cream").box(0, 12, 3, 4, 12, 7, "red").box(1, 13, 4, 3, 13, 6, "red").put(2, 9, 4, "choc").put(2, 10, 4, "neonyellow")
    v.box(18, 10, 6, 18, 11, 6, "white").box(20, 10, 6, 20, 11, 6, "white").box(17, 12, 5, 21, 12, 7, "gold").put(19, 10, 6, "neoncyan")
    v.box(19, 3, 3, 19, 7, 3, "neoncyan")
    tube(v, [(11, 10, 13), (11, 9, 17.5)], 0.85, "forest")
    v.rbox(8, 7, 15, 13, 8, 19, "tan", r=1.6).box(8, 9, 15, 13, 9, 19, "lime")
    v.box(10, 10, 17, 11, 11, 18, "brown").ell(11, 13, 18, 2.4, 2, 1.9, "mint")
    # halo of light over the crown
    v.box(10, 21, 9, 11, 22, 10, "gold")
    ring(v, 11, 23, 10, 4.8, 0.95, "neonyellow")
    v.box(7, 23, 10, 14, 23, 10, "gold", only="")
    v.box(10, 4, 9, 11, 5, 11, "gemgreen")
    return surprise(v, "mint", "cream", "tan")


def orrery_dragon():
    v = Vox("orrery_dragon", "Orrery Dragon", "Divine", 22, 24, 20).plinth(2, 2, 19, 17)
    v.use("white", "cloud", "gold", "sky", "navy", "purple", "orange", "red", "teal", "ink", "neoncyan", "neonyellow", "neonviolet", "gemaqua")
    v.cyl("y", 11, 10, 1, 2, 7.0, "navy").cyl("y", 11, 10, 3, 3, 5.5, "gold")
    # seated white dragon
    v.rbox(7, 4, 7, 14, 10, 13, "white", r=2.5)
    v.rbox(8, 4, 6, 13, 9, 7, "sky", r=1)
    v.box(9, 6, 6, 12, 6, 6, "gold")
    v.rbox(5, 4, 5, 8, 6, 10, "white", r=1.2, mx=True).box(5, 4, 4, 7, 4, 4, "gold", mx=True)
    v.box(10, 11, 8, 11, 12, 9, "white")
    v.rbox(6, 13, 2, 15, 20, 9, "white", r=2.8)
    v.face(8, 16)
    v.rbox(8, 13, 0, 13, 15, 3, "cloud", r=1).put(9, 15, 0, "ink", mx=True)
    tube(v, [(8, 20, 7), (6, 22, 9), (6, 23.5, 11)], [1.3, 1.0, 0.7], "gold", mx=True)
    v.box(10, 18, 2, 11, 19, 2, "neoncyan")
    v.box(5, 16, 5, 5, 18, 7, "neoncyan", mx=True)
    # wings of starlight
    v.box(6, 9, 11, 7, 10, 12, "gold", mx=True)
    tube(v, [(6.5, 10, 12), (3, 15, 13), (1, 20, 13)], [1.4, 1.1, 0.8], "gold", mx=True)
    for i, (x, low) in enumerate(((1, 12), (2, 10), (3, 9), (4, 9), (5, 9))):
        high = 19 - 2 * i
        v.box(x, low, 13, x, high, 13, "neonviolet" if i % 2 else "neoncyan", mx=True)
    # tail curling to the front, holding the sun
    tube(v, [(11, 5, 13), (11, 4.5, 18), (18, 4.5, 16), (19, 5, 8), (17, 6, 4)], [1.9, 1.6, 1.4, 1.1, 1.0], "white")
    v.ell(17, 8.5, 4, 2.6, 2.6, 2.6, "neonyellow")
    ring(v, 17, 8.5, 4, 3.3, 0.75, "gold", axis="z")
    # planets on golden arms
    tube(v, [(8, 7, 8), (3, 7, 5)], 0.8, "gold")
    v.ell(3, 7.5, 4.5, 2.4, 2.4, 2.4, "teal").ell(3, 8.8, 4.5, 2.5, 0.8, 2.5, "white", only="teal")
    tube(v, [(8, 8, 13), (4, 6, 16)], 0.8, "gold")
    v.ell(3.8, 5.8, 16.2, 2.0, 2.0, 2.0, "red")
    tube(v, [(13, 11, 9), (17, 13, 8), (19, 16, 8)], 0.8, "gold")
    v.ell(19, 17.5, 8, 2.3, 2.3, 2.3, "orange")
    v.box(17, 17, 7, 21, 17, 8, "cloud", only="")
    # halo
    v.box(10, 20, 7, 11, 22, 8, "gold")
    ring(v, 11, 22.7, 7.5, 3.6, 0.95, "neonyellow")
    v.box(8, 22, 7, 13, 22, 8, "gold", only="")
    v.box(10, 6, 9, 11, 7, 11, "gemaqua")
    return surprise(v, "neoncyan", "purple", "sky")


ALL = [clockwork_phoenix, kraken_galleon, stormforge_titan,
       moon_whale, volcano_tortoise, haunted_carousel, koi_pagoda,
       solar_lion, world_tree, orrery_dragon]
