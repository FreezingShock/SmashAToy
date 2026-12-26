"""Scenery shared by the Astral, Primal and Abyssal toys: star floors, lava and jungle, reef. Each rarity has its
own ground so a toy shows where it comes from before its label is read. Bigger helpers are in fine.py and forever.py."""
import math
import numpy as np
from voxlib import Vox
from fine import base
from toys_high import tube
from forever import eye, rope

W, H, D = 30, 32, 26


def realm(id, name, rarity, ground, deep):
    v = base(Vox(id, name, rarity, W, H, D), ground, deep)
    return v.use("white", "ink", "ivory")


def star(v, x, y, z, c, r=1, deep=1):
    """A four-pointed star facing the front, `r` voxels to each point."""
    v.use(c)
    v.box(x - r, y, z, x + r, y, z + deep - 1, c).box(x, y - r, z, x, y + r, z + deep - 1, c)
    if r > 1:
        v.box(x - r + 1, y - r + 1, z, x + r - 1, y + r - 1, z + deep - 1, c)
    return v


def big_star(v, cx, cy, z0, z1, size, c, only=None):
    """A chunky five-pointed star facing the front."""
    v.use(c)
    x, y, z = np.indices(v.g.shape) + 0.5
    a, r = np.arctan2(x - cx, y - cy), np.hypot(x - cx, y - cy)
    t = np.abs((a + math.pi / 5) % (2 * math.pi / 5) - math.pi / 5) / (math.pi / 5)
    v._set((r <= size * (1 - 0.48 * t)) & (z >= z0) & (z <= z1 + 1), c, only)
    return v


def star_floor(v, dots, lines="peri", glow="neonwhite"):
    """A constellation drawn on the ground: `dots` joined in order."""
    v.use(lines, glow)
    for (x0, z0), (x1, z1) in zip(dots, dots[1:]):
        n = max(abs(x1 - x0), abs(z1 - z0))
        for i in range(n + 1):
            v.put(round(x0 + (x1 - x0) * i / n), 2, round(z0 + (z1 - z0) * i / n), lines)
    for x, z in dots:
        v.box(x, 2, z, x, 3, z, glow)
    return v


def lava(v, ground, *paths):
    """Glowing cracks cut into the ground."""
    v.use("neonorange", "ember")
    for path in paths:
        tube(v, [(x + .5, 2.5, z + .5) for x, z in path], 1.3, "ember", only=ground)
        tube(v, [(x + .5, 2.5, z + .5) for x, z in path], 0.7, "neonorange", only="ember")
    return v


def rocks(v, places, c="basalt", top="ash"):
    v.use(c, top)
    for x, z, r, h in places:
        v.rbox(x, 3, z, x + r, 2 + h, z + r, c, r=1).box(x + 1, 2 + h, z + 1, x + r - 1, 2 + h, z + r - 1, top)
    return v


def fern(v, x, z, c="moss", tip="lime", h=4):
    """A tuft of three bent leaves."""
    v.use(c, tip)
    v.box(x, 3, z, x, 2 + h, z, c).put(x, 3 + h, z, tip)
    for s in (-1, 1):
        v.box(min(x, x + s), 3 + h // 2, z, max(x, x + s), 3 + h // 2, z, c)
        v.box(x + 2 * s, 3 + h // 2, z, x + 2 * s, 4 + h // 2, z, tip)
        v.box(x + s, 3 + h // 2, z, x + s, 3 + h // 2, z, c)
    return v


def kelp(v, x, z, h, c="jade", tip="neonmint"):
    v.use(c, tip)
    rope(v, [(x + .8 * math.sin(i * .9) + .5, 3 + i, z + .5) for i in range(0, h, 1)], (1.1, 0.8), (c,))
    top = 3 + h - 1
    for y in range(6, top, 4):
        s = 1 if y % 8 < 4 else -1
        v.box(x + min(s, 2 * s), y, z, x + max(s, 2 * s), y, z, c).put(x + 2 * s, y + 1, z, tip)
    return v


def coral(v, x, z, h, c="coral", tip="neonrose"):
    """A little branching coral."""
    v.use(c, tip)
    v.box(x, 3, z, x + 1, 2 + h, z + 1, c).box(x, 3 + h, z, x + 1, 3 + h, z + 1, tip)
    v.box(x - 2, 1 + h // 2 + 1, z, x - 1, 1 + h // 2 + 1, z + 1, c).box(x - 2, 3 + h // 2, z, x - 2, 3 + h // 2 + 1, z + 1, tip)
    v.box(x + 2, h // 2 + 3, z, x + 3, h // 2 + 3, z + 1, c).box(x + 3, h // 2 + 4, z, x + 3, h // 2 + 5, z + 1, tip)
    return v


def face_at(v, cx, y, gap=4, w=4, h=5, iris="neoncyan", blush="blush"):
    """Two eyes centred on the seam `cx`, for a head that is not in the middle of the grid."""
    x0, x1 = cx - gap // 2 - w, cx + gap // 2
    for x in (x0, x1):
        eye(v, x, y, w, h, iris)
        v.paint(x + 1, y + h - 2, "white").paint(x + w - 1, y + 1, iris)
    if blush:
        v.use(blush).decal(x0 - 1, y - 2, x0 + 1, y - 1, blush).decal(x1 + w - 2, y - 2, x1 + w, y - 1, blush)
    return v


def dark_eyes(v, x, y, iris="neonviolet", w=4, h=5):
    """Mirrored eyes for a white or cream face, where a glint in the corner would eat the eye: the glint sits inside."""
    v.use("ink", "white", iris)
    for x0 in (x, v.g.shape[0] - x - w):
        v.decal(x0, y, x0 + w - 1, y + h - 1, "ink").decal(x0 + 1, y, x0 + w - 2, y, iris)
        v.paint(x0 + 1, y + h - 2, "white")
        if w > 3:
            v.paint(x0 + 1, y + h - 3, "white").paint(x0 + 2, y + h - 2, "white")
    return v


def cone(v, axis, a, b, lo, hi, r0, r1, c, mx=False, only=None):
    """A cylinder whose radius goes from r0 at `lo` to r1 at `hi`."""
    v.use(c)
    for i in range(lo, hi + 1):
        t = (i - lo) / max(1, hi - lo)
        v.cyl(axis, a, b, i, i, r0 + (r1 - r0) * t, c, mx=mx, only=only)
    return v
