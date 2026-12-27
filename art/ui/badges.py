"""The badge shapes behind an icon (src/shared/Badges.luau says who gets which), all on one sheet.

A shape is a True/False drawing of 24 x 24 blocks: `x` and `y` run from -11.5 to 11.5 (y down) and stay
within 11, `ax` and `ay` are their distances from the middle. The icon covers the middle 15 blocks, so
a shape is told apart by its outline. Bright and dark extras go in MARKS, on the rim.
"""
import numpy as np
from PIL import Image, ImageDraw

from kit import INK, Plate, blocks, grown, shrunk

K, N, CELL, COLUMNS, SHEET = 7, 24, 170, 6, 1024
y, x = np.mgrid[:N, :N] - (N - 1) / 2
ax, ay = np.abs(x), np.abs(y)
r = np.hypot(x, y)


def box(left, right, top, bottom, cut=0):
    """From edge to edge, in blocks from the middle; `cut` blocks off each corner."""
    dx = np.minimum(x - left, right - x)
    dy = np.minimum(y - top, bottom - y)
    return (dx > 0) & (dy > 0) & (dx + dy > cut)


def round_box(cx, cy, half, corner):
    return (np.abs(x - cx) < half) & (np.abs(y - cy) < half) & (np.abs(x - cx) + np.abs(y - cy) < corner)


def polygon(points):
    # drawn large, then a block is filled when most of it is covered
    big = Image.new('L', (N * 8, N * 8))
    ImageDraw.Draw(big).polygon([((px + N / 2) * 8, (py + N / 2) * 8) for px, py in points], fill=255)
    return np.array(big).reshape(N, 8, N, 8).mean((1, 3)) > 120


def halves(*rows):
    """A drawing that mirrors: its right half from the middle out, from the second row down."""
    right = np.zeros((N, N // 2), bool)
    for i, row in enumerate(rows, 1):
        right[i] = [c == '#' for c in row.ljust(N // 2, '.')]
    return np.hstack([right[:, ::-1], right])


# a comic-book bang: long and short spikes, none alike
BANG = [(-92, 11.8), (-50, 14), (-14, 11.2), (22, 12.8), (58, 13), (97, 11.4), (133, 14.2), (172, 11.6), (217, 14)]
BANG = polygon([(np.cos(np.radians(a)) * far, np.sin(np.radians(a)) * far) for (a, out), (b, _) in zip(BANG, BANG[1:] + [(268, 0)]) for a, far in ((a, out), ((a + b) / 2, 7.8))])

angle = np.arctan2(y, x)
# past Divine: a moon under a star, a flame, a clam's fan, a thrown blade, a ringed planet
CRESCENT = (np.hypot(x, y - .8) < 10.8) & (np.hypot(x, y + 5.5) > 10.2)
STAR = (np.abs(x) * 2 + np.abs(y + 7.6) < 4.6) | (np.abs(x) + np.abs(y + 7.6) * 2 < 6.5)
FLAME = polygon([(0, 11), (-7, 9), (-10.5, 3), (-9.5, -3), (-11, -8), (-6, -5), (-4.5, -9), (-3, -6.5), (1, -11.8), (3, -6), (6.5, -8.5), (7, -4), (11, -6), (9.5, 0), (10.5, 4), (7, 9)])
# a scallop: seven shallow ribs fanning from a hinge with two ears
FAN = polygon([(-3, 9)] + [(np.cos(np.radians(-196 + i * 8)) * far, 1 + np.sin(np.radians(-196 + i * 8)) * far)
              for i, far in enumerate([10, 11.2] + [11.8, 12.6, 11.8, 10.4] * 6 + [11.8, 11.2, 10])] + [(3, 9)])
HINGE = box(-7, 7, 7, 11, 1)
# four points, all leaning the same way round
BLADE = polygon([(-11.8, -11.8), (1, -8), (8, -8), (11.8, -11.8), (8, 1), (8, 8), (11.8, 11.8), (-1, 8), (-8, 8), (-11.8, 11.8), (-8, -1), (-8, -8)])
OVAL = lambda a, b: ((x * .93 - y * .36) / a) ** 2 + ((x * .36 + y * .93) / b) ** 2 < 1
RING = OVAL(13.2, 6.2) & ~OVAL(10, 3) & (ax < 11.6) & (ay < 11.6)
LOOPS = np.hypot(ax - 6.2, y)

SHAPES = {
    # rarities, plain to grand
    'tile': box(-10, 10, -10, 10) & ~((ax > 8) & (ay > 8)),
    'hexagon': (ay < 9) & (ax + ay * .5 < 11.5),
    'gem': (y > -9) & (ax < 11) & (ax - y < 17) & (ax + y * .85 < 11.6) & (y < 11),
    'shield': box(-10, 10, -8, 4) | ((y > 3) & (y < 11) & (ax + (y - 3) * 1.1 < 11)) | ((ax > 6) & (ax < 11) & (y > -11) & (y < -6)) | ((ax < 2) & (y > -10) & (y < 0)),
    'crown': box(-9, 9, -6, 11, 2) | ((y > -11) & (y < 0) & (ax < 11) & (np.minimum(ax, np.abs(ax - 9)) < 1.2 + (y + 11) * .5)),
    'wings': box(-7, 7, -9, 10, 4) | ((ax < 2) & (ay < 11)) | ((y > -10) & (y < -6) & (ax < 11)) | ((y > -5) & (y < -2) & (ax < 11)) | ((y > -1) & (y < 2) & (ax < 10)) | ((y > -10) & (y < 5) & (ax < 8.5)),
    'halo': halves(
        '####.....##.', '...##...###.', '####...####.', '......#####.', '#####.#####.', '#########...', '############', '############',
        '###########.', '#########...', '###########.', '###########.', '##########..', '########....', '#########...', '#########...',
        '########....', '#######.....', '######......', '####........', '##..........'),
    # characters, and what they deal in
    'toolbox': box(-11, 11, -8, 9, 1) | (box(-6, 6, -11, -7, 1) & ~box(-4, 4, -10, -8)),
    'bag': halves(
        '###.........', '..##........', '#######.....', '########....', *['#########...'] * 6, *['###########.'] * 9, '#########...', '#########...', '########....'),
    'bubble': box(-11, 11, -9, 8, 3) | ((y > 6) & (y < 11) & (x > -8) & (x < -1 - (y - 7) * 1.4)),
    'awning': box(-9, 9, -6, 11) | box(-11, 11, -11, -6, 1) | ((y > -7) & (y < -4) & (ax < 11) & ~((y > -5) & (np.floor(ax + 1) % 4 == 3))),
    'impact': BANG,
    'coin': r < 10.6,
    'gear': (r < 8.8) | ((ax < 2.6) & (ay < 11)) | ((ay < 2.6) & (ax < 11)) | ((np.abs(ax - ay) < 3.2) & (ax + ay < 16.5)),
    'flask': ((np.hypot(x * .92, y - 1.8) < 9.4) & (y < 11)) | box(-4, 4, -11, 0) | box(-6, 6, -11, -8),
    'trophy': ((y > -10) & (y < 6) & (ax < 8.2 - np.maximum(y - 1, 0) * .5)) | (box(-11, 11, -8, 1, 1) & ~((ax > 8) & (ax < 9) & (y > -6) & (y < -1))) | box(-3, 3, 4, 10) | box(-7, 7, 8, 11),
    'basket': ((y > -3) & (y < 10) & (ax < 11 - (y + 3) * .2)) | ((np.hypot(x, y + 1) < 10) & (y < 1)),
    'crate': box(-10, 10, -10, 10) | ((ax > 6) & (ax < 11) & (ay > 6) & (ay < 11)),
    # everything else
    'rosette': (np.hypot(x, y + 1.5) < 9.4) | ((y > 4) & (y < 11) & (ax > 1.4 + (y - 5) * .5) & (ax < 6.5 + (y - 5) * .6) & ~((y > 10) & (np.abs(ax - 7) < 1.1))),
    'screen': box(-11, 11, -8, 9, 2) | ((y < -7) & (y > -11) & (np.abs(ax - (-y - 6.5) * 1.6) < 1.3)) | ((ax > 5) & (ax < 9) & (y > 8) & (y < 11)),
    'warning': (y > -11) & (y < 10) & (ax < 3.6 + (y + 11) * .5) & (ax < 11),
    'book': ((ax < 11) & (y > -8 - (ax > 2) * 1) & (y < 9 + (ax < 2) * 1)),
    'gift': box(-9, 9, -4, 11) | box(-11, 11, -7, -1) | ((np.hypot(ax - 4, y + 8) < 3.4) & (y < -5)),
    'house': box(-9, 9, -3, 11) | ((y > -11) & (y < 0) & (ax < 2 + (y + 11) * 1.3) & (ax < 11)) | box(5, 8, -11, -4),
    'disk': box(-10, 10, -10, 10, 1) & ~(x - y > 14.5),
    'cabinet': box(-9, 9, -11, 11) | box(-11, 11, -11, -5) | box(-11, 11, 6, 11),
    # past Divine: last, so the shapes before them keep their cells
    'moon': CRESCENT | ((np.hypot(x, y - 1.5) < 8) & (y > -6)) | STAR,
    'flame': FLAME,
    'shell': FAN | HINGE,
    'alarm': (np.hypot(x, y - 1) < 9.2) | (np.hypot(ax - 7.3, y + 7) < 4) | box(-2, 2, -11, -7) | ((y > 7) & (y < 11) & (np.abs(ax - (y - 1.5)) < 1.7)),
    'blades': BLADE,
    'infinity': (((LOOPS < 5.8) & (ax < 11.6)) | (r < 7.8)) & ~((np.abs(ax - 9) + np.abs(y) < 2.2)),
    'planet': (r < 8.4) | RING,
    'vortex': (r < 8 + 3.8 * ((angle * 5 / (2 * np.pi) - r * .09) % 1) ** 1.5) & (ax < 11.6) & (ay < 11.6),
}

# extras on the rim: (where, brightness), 255 is the badge's light color and 120 its dark one
MARKS = {
    'tile': [((ax > 8) & (ay < 1.1), 120), ((ay > 8) & (ax < 1.1), 120), (box(-8, 8, -8, 8) & (ax > 6) & (ay > 6), 255)],
    'halo': [(box(-5, 5, -11, -8), 255), ((ax > 8) & (y > -11) & (y < -8), 255)],
    'moon': [(STAR, 255), ((np.hypot(x, y - 1.5) > 8) & CRESCENT, 150)],
    'flame': [((y < -4) & (ax < 12), 255), ((y > 7), 130)],
    'shell': [((y < 7) & (np.abs((np.degrees(np.arctan2(y - 9, x)) + 180) % 30 - 15) > 11.5) & (r > 7), 130), (HINGE & (y > 8), 150)],
    'alarm': [((np.hypot(ax - 7.3, y + 7) < 4) & (np.hypot(x, y - 1) > 9.2), 150), (box(-2, 2, -11, -9), 255), ((y > 9.5) & (r > 9), 120)],
    'blades': [(((x * y > 0) & (ax + ay > 15)), 255), (((x * y < 0) & (ax + ay > 15)), 120)],
    'infinity': [((LOOPS < 4) & (ax > 7), 255), ((y > 3) & (ax > 3), 140)],
    'planet': [(RING & (r > 8.4), 255), (RING & (r > 8.4) & (y > 0), 165), ((y < -5) & (ax < 4) & (r < 8.4) & ~RING, 255)],
    'vortex': [((r > 8.8), 150), ((r > 7.8) & (((angle * 5 / (2 * np.pi) - r * .09) % 1) < .2), 100)],
    'toolbox': [((y > -5) & (y < -3) & (ax > 9), 120), ((ax > 5) & (ax < 8) & (y > 7), 255), (box(-6, 6, -11, -10), 255)],
    'bag': [((ax > 8.9) & (ax < 9.9) & (y > -1), 110), ((ax > 9.9) & (y > -1) & (y < 1), 255), ((ax < 6) & (y > 7) & (y < 8), 120), ((ax < 1) & (y > 7) & (y < 9), 255), ((ax > 7) & (y > -5) & (y < -4), 120)],
    'awning': [((y < -5) & (np.floor(ax + 1) // 4 % 2 == 1), 120), ((y < -5) & (np.floor(ax + 1) // 4 % 2 == 0), 255), ((y > -6) & (y < -5), 80)],
    'rosette': [((y < 7.5) & (np.hypot(x, y + 1.5) > 7) & (np.floor(np.arctan2(y + 1.5, x) / np.pi * 8) % 2 == 0), 150), ((y > 7) & (ax > 2) & (np.hypot(x, y + 1.5) > 9.4), 185)],
    'screen': [((y > 7) & (y < 8) & (ax < 4) & (np.floor(ax) % 2 == 0), 255), ((y < -9), 255)],
    'gem': [((y < -6) & (np.abs(ax - 5) < .8), 130)],
    'shield': [((ax > 7) & (ax < 10) & (y > -10) & (y < -7), 255)],
    'crown': [((y > -10) & (y < -7) & (np.minimum(ax, np.abs(ax - 9)) < 1), 255), ((y > 9) & (np.floor(ax) % 4 == 1), 130)],
    'wings': [((ax > 8) & (y > -8) & (np.floor(y) % 4 == 1), 140), ((ax < 1) & (y < -8), 255), ((ax < 1) & (y > 8), 255)],
    'coin': [((r > 9) & (np.floor(np.arctan2(y, x) / np.pi * 14) % 2 == 0), 140)],
    'gear': [((r > 9.6), 170)],
    'flask': [(box(-6, 6, -11, -9), 255), (box(-4, 4, -9, -8), 140)],
    'trophy': [(box(-7, 7, 9, 11), 150)],
    'basket': [((y > 1) & ((np.floor(x) + np.floor(y)) % 2 == 0), 150)],
    'crate': [((ax > 7) & (ax < 9) & (ay > 7) & (ay < 9), 90)],
    'book': [((ax < 1), 120), ((y > 7) & (ax > 1), 255)],
    'gift': [((ax < 2) & (y > -7), 255), ((y > -2) & (y < -1), 130)],
    'house': [((y > -2) & (y < 0) & (ax > 9), 130)],
    'disk': [(box(-4, 5, -10, -8), 120), (box(1, 3, -10, -8), 255)],
    'cabinet': [((y < -9) & (np.floor(x) % 3 == 0), 255), ((y > 9) & (ax < 3), 120)],
}

# where the window is not simply the shape less its rim: kept in the middle, where the icon is
WELLS = {
    'tile': box(-7, 7, -7, 7), 'halo': round_box(0, 0, 6, 9), 'toolbox': box(-9, 9, -6, 7, 1), 'bag': box(-7, 7, -7, 6, 2),
    'bubble': box(-9, 9, -7, 6, 3), 'awning': box(-7, 7, -5, 9), 'impact': round_box(0, 0, 6, 9), 'rosette': round_box(0, -1, 7, 10),
    'screen': box(-9, 9, -6, 7, 1),
    'moon': round_box(0, 1.5, 6, 9), 'flame': round_box(0, 1, 7, 10), 'shell': round_box(0, -.5, 6.5, 9.5), 'alarm': round_box(0, 1, 7, 10),
    'blades': box(-6, 6, -6, 6, 2), 'infinity': round_box(0, 0, 6, 9), 'planet': round_box(0, 0, 6, 9), 'vortex': round_box(0, 0, 6.5, 9.5),
}


def cells():
    return {name: (i % COLUMNS * CELL + (CELL - K * N) // 2, i // COLUMNS * CELL + (CELL - K * N) // 2) for i, name in enumerate(SHAPES)}


def well(name):
    if name in WELLS:
        return blocks(WELLS[name], K)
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
    p.fill(grown(shape, 6), INK).fill(shape, 226).bevel(shape, 6, 255, 140)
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
