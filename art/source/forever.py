"""Shapes shared by the Eternal, Paradox and Infinite toys: colour ropes, hearts, blossoms, single eyes and the
last clean-up. Bigger helpers (plinth, eyes, shading) are in fine.py."""
import math
import numpy as np
from fine import eyes
from toys_high import centres, surprise

RAINBOW = ("red", "orange", "yellow", "lime", "aqua", "azure", "purple", "pink")


def rope(v, points, radius, colours, bands=None, only=None, mx=False):
    """A thick line through `points` (voxel-corner space), coloured in bands along its length.
    `radius` is one number or one for each end; `bands` = how many colour steps fit on it."""
    v.use(*set(colours))
    pts = np.array(points, float)
    fine = []
    for a, b in zip(pts, pts[1:]):
        n = max(2, int(np.linalg.norm(b - a) * 2))
        fine += [a + (b - a) * i / n for i in range(n)]
    fine = np.array(fine + [pts[-1]])
    p = centres(v).reshape(3, -1).T
    gap = ((p[:, None, :] - fine[None]) ** 2).sum(2)
    near = gap.argmin(1)
    t = near / max(1, len(fine) - 1)
    r0, r1 = radius if isinstance(radius, (tuple, list)) else (radius, radius)
    inside = gap.min(1) <= (r0 + (r1 - r0) * t) ** 2
    band = np.minimum((t * (bands or len(colours))).astype(int), (bands or len(colours)) - 1) % len(colours)
    for i, c in enumerate(colours):
        m = (inside & (band == i)).reshape(v.g.shape)
        v._set(m | m[::-1] if mx else m, c, only)
    return v


def curve(f, steps=60, start=0.0, end=1.0):
    return [f(start + (end - start) * i / steps) for i in range(steps + 1)]


def heart(v, cx, cy, z0, z1, size, c, only=None):
    """A heart facing the front, about 2.3 x `size` wide."""
    v.use(c)
    x, y, z = centres(v)
    a, b = (x - cx) / size, (y - cy) / size
    v._set(((a * a + b * b - 1) ** 3 - a * a * b ** 3 <= 0) & (z >= z0) & (z <= z1 + 1), c, only)
    return v


def blossom(v, x, y, z, petal="neonrose", middle="honey", axis="z"):
    """Five voxels: four petals around a middle, facing the front (z) or up (y)."""
    v.use(petal, middle)
    if axis == "z":
        v.box(x - 1, y, z, x + 1, y, z, petal).box(x, y - 1, z, x, y + 1, z, petal)
    else:
        v.box(x - 1, y, z, x + 1, y, z, petal).box(x, y, z - 1, x, y, z + 1, petal)
    return v.put(x, y, z, middle)


def eye(v, x, y, w=3, h=4, iris="neoncyan", ink="ink", glint="white", flip=False):
    """One painted eye with its left bottom corner at (x, y); `flip` turns it upside down."""
    v.use(ink, glint, iris)
    v.decal(x, y, x + w - 1, y + h - 1, ink)
    low, top = (y + h - 1, y) if flip else (y, y + h - 1)
    v.decal(x, low, x + w - 1, low, iris)
    v.paint(x, top, glint)
    if w > 2:
        v.paint(x + 1, top, glint).paint(x, top + (1 if flip else -1), glint)
    return v


def face(v, x, y, iris="neoncyan", w=4, h=5, blush="blush"):
    """fine.eyes, with cheeks painted only where the head really is."""
    eyes(v, x, y, iris, w, h, blush=None)
    if blush:
        v.use(blush)
        n = v.g.shape[0]
        for i in range(x - 2, x + 1):
            for j in (y - 2, y - 1):
                for k in (i, n - 1 - i):
                    z = np.flatnonzero(v.g[k, j])
                    if len(z) and z[0] < 9:
                        v.g[k, j, z[0]] = v.keys[blush]
    return v


def cut(v, x0, y0, z0, x1, y1, z1, neck=None, c=None):
    """Clears a gap between two parts, then puts a small neck back: (x0, z0, x1, z1)."""
    v.box(x0, y0, z0, x1, y1, z1, None)
    if neck:
        v.use(c).box(neck[0], y0, neck[1], neck[2], y1, neck[3], c)
    return v


def finish(v, *candy, specks=14):
    """Call last: removes stray voxels that touch nothing, then pours the candy inside."""
    solid, seen = v.g > 0, np.zeros(v.g.shape, bool)
    for start in map(tuple, np.argwhere(solid)):
        if seen[start]:
            continue
        group, todo = [start], [start]
        seen[start] = True
        while todo:
            x, y, z = todo.pop()
            for q in ((x+1, y, z), (x-1, y, z), (x, y+1, z), (x, y-1, z), (x, y, z+1), (x, y, z-1)):
                if all(0 <= i < n for i, n in zip(q, v.g.shape)) and solid[q] and not seen[q]:
                    seen[q] = True
                    group.append(q)
                    todo.append(q)
        if len(group) <= specks:
            for q in group:
                v.g[q] = 0
    return surprise(v, *candy)
