"""Helpers for the end-game toys (Eternal to Singularity), which are built from finer voxels: up to 30 x 32 x 27
on the pad space of a 22 x 24 x 20 toy. Style: docs/reference/toy-style.md, "The end-game five"."""
import numpy as np


def base(v, ground, deep=None, r=5):
    """The collector plinth, one voxel in from the grid, with a raised ground of its own on top (y 1 and 2)."""
    w, _, d = v.g.shape
    v.plinth(1, 1, w - 2, d - 2)
    deep = deep or ground
    v.use(ground, deep)
    v.rbox(2, 1, 2, w - 3, 1, d - 3, deep, r=r)
    v.rbox(3, 2, 3, w - 4, 2, d - 4, ground, r=r)
    return v


def eyes(v, x, y, iris="neoncyan", w=4, h=5, blush="blush", ring=None):
    """Big shiny eyes painted on the front. x, y = left bottom corner of the left eye; the right one mirrors it.
    Ink, a coloured lower edge, a 2 x 2 glint high up and a small one low down (same side in both eyes)."""
    v.use("ink", "white", iris)
    last = v.g.shape[0] - 1
    for x0 in (x, last - x - w + 1):
        if ring:
            v.use(ring).decal(x0 - 1, y, x0 + w, y + h - 1, ring).decal(x0, y - 1, x0 + w - 1, y + h, ring)
        v.decal(x0, y, x0 + w - 1, y + h - 1, "ink")
        v.decal(x0 + 1, y, x0 + w - 2, y, iris)
        v.paint(x0 + w - 1, y + 1, iris)
        v.decal(x0, y + h - 2, x0 + (w > 3), y + h - 1, "white")
        v.paint(x0 + w - 2, y + 1, "white")
    if blush:
        v.use(blush)
        for i in range(x - 2, x + 1):
            for j in (y - 2, y - 1):
                if v.g[i, j].any():  # a narrow face ends before its cheeks do
                    v.paint(i, j, blush, mx=True)
    return v


def shade(v, main, low=None, high=None, share=0.3, box=None):
    """Two or three tones on one colour: the lowest `share` of it turns `low`, what faces straight up `high`.
    `box` = (x0, y0, z0, x1, y1, z1) keeps it to one part of the toy."""
    m = v.g == v.keys[main]
    if box:
        keep = np.zeros_like(m)
        keep[box[0]:box[3] + 1, box[1]:box[4] + 1, box[2]:box[5] + 1] = True
        m &= keep
    if not m.any():
        return v
    y = np.indices(v.g.shape)[1]
    lo, hi = y[m].min(), y[m].max()
    if high:
        v.use(high)
        above = np.zeros_like(m)
        above[:, :-1] = v.g[:, 1:] > 0
        v.g[m & ~above & (y > lo + (hi - lo) * 0.6)] = v.keys[high]
    if low:
        v.use(low)
        v.g[m & (y < lo + (hi - lo + 1) * share)] = v.keys[low]
    return v


def spots(v, on, colour, places, r=1.2):
    """Round spots painted on whatever is `on` near each (x, y, z)."""
    v.use(colour)
    for x, y, z in places:
        v.ell(x, y, z, r, r, r, colour, only=on)
    return v


def sprite(v, x, y, z, rows, colours, deep=1, mx=False):
    """Pixel art facing the front: `rows` from the top down, one letter a voxel, "." is nothing. (x, y) is its
    left bottom corner, `colours` = {letter: name}."""
    v.use(*colours.values())
    for j, row in enumerate(reversed(rows)):
        for i, letter in enumerate(row):
            if letter != ".":
                v.box(x + i, y + j, z, x + i, y + j, z + deep - 1, colours[letter], mx=mx)
    return v
