"""The badge shapes behind an icon (src/shared/Badges.luau says who gets which), all on one sheet.

A shape is a True/False drawing of 24 x 24 blocks: `x` and `y` run from -11.5 to 11.5 (y down) and stay
within 11, `ax` and `ay` are their distances from the middle. The icon covers the middle 15 blocks, so
a shape is told apart by its outline. Bright and dark extras go in MARKS, on the rim.
"""
import numpy as np

from kit import INK, Plate, blocks, grown, shrunk

K, N, CELL, COLUMNS, SHEET = 8, 24, 200, 5, 1024
y, x = np.mgrid[:N, :N] - (N - 1) / 2
ax, ay = np.abs(x), np.abs(y)
r = np.hypot(x, y)


def box(left, right, top, bottom, cut=0):
    """From edge to edge, in blocks from the middle; `cut` blocks off each corner."""
    dx = np.minimum(x - left, right - x)
    dy = np.minimum(y - top, bottom - y)
    return (dx > 0) & (dy > 0) & (dx + dy > cut)


SHAPES = {
    # rarities, plain to grand
    'tile': box(-9, 9, -9, 9, 2),
    'hexagon': (ay < 9) & (ax + ay * .5 < 11.5),
    'gem': (y > -9) & (ax < 11) & (ax - y < 17) & (ax + y * .85 < 11.6) & (y < 11),
    'shield': box(-10, 10, -8, 4) | ((y > 3) & (y < 11) & (ax + (y - 3) * 1.1 < 11)) | ((ax > 6) & (ax < 11) & (y > -11) & (y < -6)) | ((ax < 2) & (y > -10) & (y < 0)),
    'crown': box(-9, 9, -6, 11, 2) | ((y > -11) & (y < 0) & (ax < 11) & (np.minimum(ax, np.abs(ax - 9)) < 1.2 + (y + 11) * .5)),
    'wings': box(-7, 7, -9, 10, 4) | ((ax < 2) & (ay < 11)) | ((y > -10) & (y < -6) & (ax < 11)) | ((y > -5) & (y < -2) & (ax < 11)) | ((y > -1) & (y < 2) & (ax < 10)) | ((y > -10) & (y < 5) & (ax < 8.5)),
    'sun': (r < 8) | ((r > 9.2) & (r < 11.8) & ((ax < 2) | (ay < 2) | (np.abs(ax - ay) < 2.5))),
    # characters, and what they deal in
    'coin': r < 10.6,
    'gear': (r < 8.8) | ((ax < 2.6) & (ay < 11)) | ((ay < 2.6) & (ax < 11)) | ((np.abs(ax - ay) < 3.2) & (ax + ay < 16.5)),
    'toolbox': box(-11, 11, -7, 10, 2) | (box(-6, 6, -11, -5, 2) & ~box(-3, 3, -9, -5)),
    'bag': box(-8, 8, -8, 11, 2) | (box(-11, 11, 1, 10, 1)) | (box(-4, 4, -11, -6, 1) & ~box(-2, 2, -10, -8)),
    'bubble': box(-11, 11, -10, 7, 3) | ((y > 5) & (y < 11) & (x > -8) & (x < -1 - (y - 6) * 1.1)),
    'flask': ((np.hypot(x * .92, y - 1.8) < 9.4) & (y < 11)) | box(-4, 4, -11, 0) | box(-6, 6, -11, -8),
    'trophy': ((y > -10) & (y < 6) & (ax < 8.2 - np.maximum(y - 1, 0) * .5)) | (box(-11, 11, -8, 1, 1) & ~((ax > 8) & (ax < 9) & (y > -6) & (y < -1))) | box(-3, 3, 4, 10) | box(-7, 7, 8, 11),
    'basket': ((y > -3) & (y < 10) & (ax < 11 - (y + 3) * .2)) | ((np.hypot(x, y + 1) < 10) & (y < 1)),
    'tag': box(-6, 11, -9, 9, 2) | ((x > -11) & (x < -3) & (ay < x + 14.5) & (ay < 9)),
    'impact': r < 8 + 3.6 * np.abs(((np.arctan2(y, x) / np.pi * 4.5 + .25) % 1) - .5) * 2,
    'crate': box(-10, 10, -10, 10) | ((ax > 6) & (ax < 11) & (ay > 6) & (ay < 11)),
    # everything else
    'rosette': (np.hypot(x, y + 2.5) < 8.9) | ((y > 3) & (y < 11) & (ax > 1 + (y - 3) * .35) & (ax < 7 + (y - 3) * .5)),
    'warning': (y > -11) & (y < 10) & (ax < 3.6 + (y + 11) * .5) & (ax < 11),
    'book': ((ax < 11) & (y > -8 - (ax > 2) * 1) & (y < 9 + (ax < 2) * 1)),
    'gift': box(-9, 9, -4, 11) | box(-11, 11, -7, -1) | ((np.hypot(ax - 4, y + 8) < 3.4) & (y < -5)),
    'house': box(-9, 9, -3, 11) | ((y > -11) & (y < 0) & (ax < 2 + (y + 11) * 1.3) & (ax < 11)) | box(5, 8, -11, -4),
    'disk': box(-10, 10, -10, 10, 1) & ~(x - y > 14.5),
    'cabinet': box(-9, 9, -11, 11) | box(-11, 11, -11, -5) | box(-11, 11, 6, 11),
}

# extras on the rim: (where, brightness), 255 is the badge's light color and 120 its dark one
MARKS = {
    'gem': [((y < -6) & (np.abs(ax - 5) < .8), 130)],
    'shield': [((ax > 7) & (ax < 10) & (y > -10) & (y < -7), 255)],
    'crown': [((y > -10) & (y < -7) & (np.minimum(ax, np.abs(ax - 9)) < 1), 255), ((y > 9) & (np.floor(ax) % 4 == 1), 130)],
    'wings': [((ax > 8) & (y > -8) & (np.floor(y) % 4 == 1), 140), ((ax < 1) & (y < -8), 255), ((ax < 1) & (y > 8), 255)],
    'sun': [((r > 9), 255)],
    'coin': [((r > 9) & (np.floor(np.arctan2(y, x) / np.pi * 14) % 2 == 0), 140)],
    'gear': [((r > 9.6), 170)],
    'toolbox': [((y > -2) & (y < 1) & (ax > 9), 130)],
    'bag': [((ax > 8) & (y > 2) & (y < 4), 130)],
    'flask': [(box(-6, 6, -11, -9), 255), (box(-4, 4, -9, -8), 140)],
    'trophy': [(box(-7, 7, 9, 11), 150)],
    'basket': [((y > 1) & ((np.floor(x) + np.floor(y)) % 2 == 0), 150)],
    'tag': [((np.hypot(x + 8.5, ay) < 1.2), 40)],
    'crate': [((ax > 7) & (ax < 9) & (ay > 7) & (ay < 9), 90)],
    'book': [((ax < 1), 120), ((y > 7) & (ax > 1), 255)],
    'gift': [((ax < 2) & (y > -7), 255), ((y > -2) & (y < -1), 130)],
    'house': [((y > -2) & (y < 0) & (ax > 9), 130)],
    'disk': [(box(-4, 5, -10, -8), 120), (box(1, 3, -10, -8), 255)],
    'cabinet': [((y < -9) & (np.floor(x) % 3 == 0), 255), ((y > 9) & (ax < 3), 120)],
}


def cells():
    return {name: (i % COLUMNS * CELL + (CELL - K * N) // 2, i // COLUMNS * CELL + (CELL - K * N) // 2) for i, name in enumerate(SHAPES)}


def well(name):
    # two blocks of rim; whatever is thinner than that stays solid
    inner = shrunk(SHAPES[name], 2)
    return blocks(grown(shrunk(inner, 1), 1) & inner, K)


def sheet(draw):
    page = Plate(SHEET, SHEET)
    for name, (left, top) in cells().items():
        p = Plate(K * N, K * N)
        draw(p, name)
        page.px[top:top + K * N, left:left + K * N] = p.px
    return page.image()


def frame(p, name):
    shape = blocks(SHAPES[name], K)
    p.fill(grown(shape, 7), INK).fill(shape, 226).bevel(shape, 6, 255, 140)
    for where, shade in MARKS.get(name, []):
        p.fill(blocks(where, K) & shape, shade)
    hole = well(name)
    p.fill(hole, INK)
    inner = shrunk(hole, 6)
    rows = np.mgrid[:K * N, :K * N][0]
    p.fill(inner, 255, 0).fill(inner & (rows < K * N * .5), 255, 46)


def face(p, name):
    """What shows through the frame, on its own, so it can carry the bright gradient."""
    p.fill(shrunk(well(name), 3), 255)


def seals():
    return sheet(frame)


def seals_face():
    return sheet(face)


SHEETS = {'badges': (seals, None, 2), 'badges_face': (seals_face, None, 2)}
