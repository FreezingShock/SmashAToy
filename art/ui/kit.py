"""The frame art: window cabinet, neon tube, cards, buttons, tickets, shelf and patterns.

Everything is built from square blocks, like the toys: corners go in steps, never curves. Pictures
are drawn at twice their size on screen. Grey ones are tinted in the game (ImageColor3 or a gradient).
"""
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

INK = (23, 16, 46)
STEPS = (3, 1, 1)  # blocks missing from each row of a corner, outside in


def stepped(w, h, block, steps=STEPS, inset=0):
    """A box with stepped corners as a True/False picture, `inset` pixels in from the edge."""
    m = np.zeros((h, w), bool)
    m[inset:h - inset, inset:w - inset] = True
    for i, n in enumerate(steps):
        a, b, c = inset + i * block, inset + (i + 1) * block, inset + n * block
        for rows in (slice(a, b), slice(h - b, h - a)):
            m[rows, :c] = m[rows, w - c:] = False
    return m


def edges(mask, n):
    """The n-pixel strips just inside a shape: (top, bottom, left, right)."""
    pad = np.pad(mask, n)
    core = slice(n, -n)
    return tuple(mask & ~s for s in (pad[:-2 * n, core], pad[2 * n:, core], pad[core, :-2 * n], pad[core, 2 * n:]))


class Plate:
    def __init__(self, w, h):
        self.px = np.zeros((h, w, 4), np.uint8)

    def fill(self, mask, color, alpha=255):
        if isinstance(color, int):
            color = (color,) * 3
        self.px[mask] = (*color, alpha)
        return self

    def bevel(self, mask, n, light, dark, sides=None):
        top, bottom, left, right = edges(mask, n)
        self.fill(right, sides or dark).fill(left, sides or light).fill(bottom, dark).fill(top, light)
        return self

    def image(self):
        return Image.fromarray(self.px, 'RGBA')


def grid(shape):
    return np.mgrid[:shape[0], :shape[1]]


# windows -------------------------------------------------------------------------

BODY, BODY_HI, BODY_LO, BODY_FACE = (66, 52, 128), (122, 104, 206), (34, 25, 76), (50, 38, 102)
FRAME, F_BLOCK, F_EDGE = 256, 10, 48  # picture size, corner block, frame width


def tube_ring(inset, width):
    outer = stepped(FRAME, FRAME, F_BLOCK, inset=inset)
    return outer & ~stepped(FRAME, FRAME, F_BLOCK, inset=inset + width)


def cabinet():
    """The moulded cabinet around every window. The middle is empty; the neon tube goes on top."""
    p, s = Plate(FRAME, FRAME), FRAME
    p.fill(stepped(s, s, F_BLOCK), INK)
    body = stepped(s, s, F_BLOCK, inset=6)
    p.fill(body, BODY).bevel(body, 5, BODY_HI, BODY_LO)
    p.fill(tube_ring(18, 20), INK)  # the groove the tube sits in
    inner = stepped(s, s, F_BLOCK, inset=F_EDGE - 8)
    p.fill(inner, INK)
    p.fill(stepped(s, s, F_BLOCK, inset=F_EDGE - 2), INK, 0)
    return p.image()


def tube():
    """The neon tube in the cabinet's groove; tinted with the screen's color."""
    p = Plate(FRAME, FRAME)
    p.fill(tube_ring(21, 14), 170).fill(tube_ring(23, 8), 255)
    return p.image()


def tube_core():
    """The white-hot middle of the tube, on top of the tint."""
    p = Plate(FRAME, FRAME)
    p.fill(tube_ring(25, 3), (255, 255, 255), 215)
    return p.image()


def cap():
    """A block bracket that holds each corner of the cabinet; tinted, and turned for each corner."""
    s, b = 128, F_BLOCK
    big = stepped(s * 2, s * 2, b)[:s, :s]
    y, x = grid((s, s))
    arm = (x < 104) & (y < 104) & ((x < 58) | (y < 58)) & ~((x > 84) & (y > 38)) & ~((y > 84) & (x > 38))
    p, m = Plate(s, s), big & arm
    p.fill(m, INK)
    pad = np.pad(m, 6)
    m = np.logical_and.reduce([pad[6 + dy:6 + dy + s, 6 + dx:6 + dx + s] for dy in (-6, 0, 6) for dx in (-6, 0, 6)])
    p.fill(m, 214).bevel(m, 6, 255, 132)
    # the bolt: a square head with a cross slot
    p.fill((x >= 26) & (x < 54) & (y >= 26) & (y < 54), INK)
    p.fill((x >= 30) & (x < 50) & (y >= 30) & (y < 50), 255)
    p.fill((x >= 30) & (x < 50) & (y >= 44) & (y < 50), 160)
    p.fill((x >= 38) & (x < 42) & (y >= 33) & (y < 47) | (y >= 38) & (y < 42) & (x >= 33) & (x < 47), INK)
    return p.image()


def bulbs():
    """One lit and one resting marquee bulb; repeats along the top of a window."""
    p, k = Plate(112, 48), 4
    y, x = grid((48, 112))
    for i, on in enumerate((True, False)):
        cx = 28 + i * 56
        r = np.maximum(abs(x - cx + .5), abs(y - 24 + .5)) + np.minimum(abs(x - cx + .5), abs(y - 24 + .5)) * .45
        q = lambda v: (r // k * k) < v  # noqa: E731
        p.fill(q(22), INK)
        p.fill(q(16), (255, 178, 30) if on else (128, 84, 150))
        p.fill(q(12), (255, 236, 110) if on else (168, 120, 190))
        p.fill((x >= cx - 8) & (x < cx) & (y >= 14) & (y < 22), (255, 255, 255) if on else (214, 176, 232))
    return p.image()


def rays():
    """The band behind a window's sign: light rays and halftone blocks, tinted."""
    w, h = 1024, 172
    y, x = grid((h, w))
    a = np.arctan2(y + 60, x - 150.0)
    beam = (np.floor(a / math.pi * 26) % 2 == 0)
    v = np.where(beam, 120, 88).astype(float)
    v *= 1 - .55 * np.clip(np.abs(x - 190) / 900, 0, 1)
    dot = 16
    for row in range(h // dot + 1):  # blocks that grow toward the bottom edge
        size = max(0, (row / (h / dot)) ** 1.6) * 13
        cy, cx = row * dot + 8, (np.arange(w) // dot) * dot + 8 + (row % 2) * 0
        inside = (abs(y - cy) < size / 2) & (abs(x - cx) < size / 2) & (((x // dot) + row) % 2 == 0)
        v = np.where(inside, v * .62, v)
    p = Plate(w, h)
    p.px[..., :3] = v[..., None].astype(np.uint8)
    p.px[..., 3] = 255
    p.fill(y >= h - 16, INK).fill((y >= h - 12) & (y < h - 4), 255)
    return p.image()


def carpet():
    """Arcade carpet, quiet enough to sit behind text. Repeats every 256 px."""
    n, k = 64, 8
    base, ink = np.array((27, 21, 56)), []
    im = np.tile(base, (n, n, 1)).astype(int)
    a, b, c, d = (39, 30, 80), (45, 31, 88), (33, 34, 82), (52, 40, 100)

    def put(x, y, rows, color):
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch != '.':
                    im[(y + j) % n, (x + i) % n] = color if ch == '#' else d
    star = ['...#...', '...#...', '.#####.', '#######', '.#####.', '..###..', '.##.##.']
    planet = ['...####...', '..######..', '.########.', 'oooooooooo', '.########.', '..######..', '...####...']
    claw = ['....#....', '....#....', '..#####..', '.#######.', '##..#..##', '#.......#', '#.......#', '##.....##', '.##...##.']
    zig = ['##......##......', '####..####..####', '..####..####..##', '....##......##..']
    heart = ['.##.##.', '#######', '#######', '.#####.', '..###..', '...#...']
    block = ['####', '#oo#', '#oo#', '####']
    for x, y, s, col in ((4, 5, star, b), (38, 2, planet, c), (20, 18, claw, a), (46, 20, zig, b), (3, 30, zig, c), (34, 34, star, a),
                         (52, 38, heart, b), (8, 46, planet, a), (28, 51, heart, c), (45, 51, claw, c), (28, 6, block, a), (58, 12, block, c),
                         (12, 22, block, b), (24, 40, block, b), (40, 60, block, a), (0, 60, block, c)):
        put(x, y, s, col)
    random.seed(4)
    for _ in range(26):
        im[random.randrange(n), random.randrange(n)] = random.choice((a, b, c, d))
    return Image.fromarray(im.astype(np.uint8)).resize((n * k, n * k), Image.NEAREST).convert('RGBA')


# pieces --------------------------------------------------------------------------

def card():
    """The rim of a card, tinted with its rarity or meaning. The card's own color shows through."""
    s, b, p = 128, 8, Plate(128, 128)
    p.fill(stepped(s, s, b, (2, 1)), INK)
    m = stepped(s, s, b, (2, 1), inset=5)
    p.fill(m, 235).bevel(m, 3, 255, 150)
    p.fill(stepped(s, s, b, (2, 1), inset=13), INK)
    p.fill(stepped(s, s, b, (2, 1), inset=17), INK, 0)
    return p.image()


def button():
    """The button's body: ink edge, bright top, blocky shine. The color comes from a gradient,
    whose last part is the dark lip, so the picture itself stays light."""
    w, h, b = 160, 128, 8
    p = Plate(w, h)
    p.fill(stepped(w, h, b, (2, 1)), INK)
    m = stepped(w, h, b, (2, 1), inset=7)
    y, x = grid((h, w))
    p.fill(m, 244)
    top, bottom, left, right = edges(m, 5)
    p.fill(right, 214).fill(left, 255).fill(top, 255)
    # two shine blocks in the top left corner
    p.fill((x >= 22) & (x < 46) & (y >= 18) & (y < 26), 255).fill((x >= 50) & (x < 58) & (y >= 18) & (y < 26), 255)
    return p.image()


def ticket():
    """An arcade ticket for the buttons of a side list: bitten corners and a stitched edge."""
    w, h, b = 192, 128, 8
    m = np.ones((h, w), bool)
    y, x = grid((h, w))
    dx, dy = np.minimum(x, w - 1 - x) // b, np.minimum(y, h - 1 - y) // b
    m &= ~((dx < 3) & (dy < 1) | (dx < 2) & (dy < 2) | (dx < 1) & (dy < 3))
    pad = np.pad(m, 14)

    def shrink(n):
        return np.logical_and.reduce([pad[14 + i:14 + i + h, 14 + j:14 + j + w] for i in (-n, 0, n) for j in (-n, 0, n)])
    p = Plate(w, h)
    p.fill(m, INK)
    a = shrink(6)
    p.fill(a, 225).bevel(a, 4, 255, 150)
    p.fill((x >= 32) & (x < 36) & a & ~edges(a, 4)[0] & ~edges(a, 4)[1], 150)  # the tear line
    return p.image()


def shelf():
    """A shelf board with a lit front edge; stretches sideways, tinted with the rarity color."""
    w, h, p = 96, 72, Plate(96, 72)
    y, x = grid((h, w))
    p.fill(y >= 0, INK)
    p.fill((y >= 4) & (y < 22), 128).fill((y >= 4) & (y < 8), 176)  # top of the board
    p.fill((y >= 26) & (y < 66), 74).fill((y >= 26) & (y < 32), 255).fill((y >= 60) & (y < 66), 48)
    for cx in (12, w - 12):
        p.fill((abs(x - cx + .5) < 5) & (y >= 40) & (y < 50), 190)
    return p.image()


def stage():
    """The inside of a prize cabinet: mirrored back wall, spotlights and floor glow; tinted."""
    w, h = 1024, 512
    y, x = grid((h, w))
    v = 46 + 34 * (y / h)
    v += np.where((x // 64 + y // 64) % 2 == 0, 5, 0)
    for cx, lean in ((190, .28), (512, 0), (834, -.28)):
        at = cx + lean * y
        beam = np.floor((abs(x - at) - (26 + .34 * y)) / 10) < 0
        soft = np.floor((abs(x - at) - (56 + .44 * y)) / 10) < 0
        v += beam * 26 * (1 - .75 * y / h) + soft * 15 * (1 - .75 * y / h)
        v = np.where((abs(x - cx) < 36) & (y < 12), 255, v)
        v = np.where((abs(x - cx) < 44) & (y >= 12) & (y < 18), 30, v)
    p = Plate(w, h)
    p.px[..., :3] = np.clip(v, 0, 255)[..., None].astype(np.uint8)
    p.px[..., 3] = 255
    return p.image()


def burst():
    """The rays behind the title screen's picture, fading out at the edge; tinted."""
    s = 512
    y, x = grid((s, s))
    dx, dy = (x // 4 * 4) - 256.0, (y // 4 * 4) - 256.0
    r, a = np.hypot(dx, dy), np.arctan2(dy, dx)
    beam = np.floor(a / math.pi * 12) % 2 == 0
    alpha = np.where(beam, 200, 70) * np.clip(1 - r / 250, 0, 1) ** .8
    p = Plate(s, s)
    p.px[..., :3] = 255
    p.px[..., 3] = alpha.astype(np.uint8)
    return p.image()


def bar():
    """The metal frame around a progress bar; hollow, so the fill shows through."""
    w, h, b, p = 64, 40, 4, Plate(64, 40)
    p.fill(stepped(w, h, b, (2, 1)), INK)
    m = stepped(w, h, b, (2, 1), inset=3)
    p.fill(m, 150).bevel(m, 2, 235, 92)
    p.fill(stepped(w, h, b, (1,), inset=7), INK)
    p.fill(stepped(w, h, b, (1,), inset=10), INK, 0)
    return p.image()


def notch():
    """The marks that cut a progress bar into blocks. Repeats sideways."""
    p = Plate(32, 32)
    y, x = grid((32, 32))
    p.fill(x >= 28, INK, 150).fill(x < 3, (255, 255, 255), 60)
    return p.image()


def tag():
    """The plate behind a rarity or trait name, tinted with its color."""
    w, h, b, p = 96, 64, 4, Plate(96, 64)
    p.fill(stepped(w, h, b, (3, 2, 1)), INK)
    m = stepped(w, h, b, (3, 2, 1), inset=5)
    p.fill(m, 236).bevel(m, 4, 255, 176)
    return p.image()


def badge():
    """The round counter on a button, cut from blocks; tinted."""
    s, b, p = 64, 4, Plate(64, 64)
    steps = (5, 3, 2, 1, 1)
    p.fill(stepped(s, s, b, steps), INK)
    m = stepped(s, s, b, steps, inset=6)
    y, x = grid((s, s))
    p.fill(m, 232).bevel(m, 4, 255, 150)
    p.fill((x >= 18) & (x < 26) & (y >= 14) & (y < 18), 255)
    return p.image()


def ribbon():
    """The band behind big announcements: neon edges, and ends that break up into blocks; tinted."""
    w, h, k = 1024, 176, 16
    y, x = grid((h, w))
    cx, cy = x // k, y // k
    cols = w // k
    far = np.minimum(cx, cols - 1 - cx)  # blocks from the nearest end
    noise = np.random.default_rng(7).integers(0, 15, (h // k + 1, cols))[cy, cx]
    solid = noise < far
    edge = (y < 16) | (y >= h - 16)
    core = (y >= 4) & (y < 12) | (y >= h - 12) & (y < h - 4)
    p = Plate(w, h)
    p.fill(solid, 26, 235).fill(solid & ((cx + cy) % 2 == 0), 36, 235)
    p.fill(solid & edge, INK).fill(solid & core, 255)
    return p.image()


# name: (draw, slice margins in picture pixels or None, picture pixels per screen pixel)
# the play screen -----------------------------------------------------------------

GOLD, GOLD_HI, GOLD_LO, GOLD_FACE = (255, 190, 36), (255, 240, 130), (184, 98, 8), (255, 217, 62)


def wallet():
    """The gold frame of the coin counter. Hollow, so the counter's gradient shows through."""
    w, h, b = 160, 112, 8
    p = Plate(w, h)
    y, x = grid((h, w))
    p.fill(stepped(w, h, b, (3, 1, 1)), INK)
    m = stepped(w, h, b, (3, 1, 1), inset=5)
    p.fill(m, GOLD).bevel(m, 5, GOLD_HI, GOLD_LO)
    p.fill(stepped(w, h, b, (2, 1), inset=15), INK)
    p.fill(stepped(w, h, b, (2, 1), inset=19), GOLD_LO)
    p.fill(stepped(w, h, b, (2, 1), inset=22), INK, 0)
    for cx in (26, w - 26):  # a rivet near each corner
        for cy in (10, h - 10):
            p.fill((abs(x - cx + .5) < 4) & (abs(y - cy + .5) < 4), INK)
            p.fill((abs(x - cx + .5) < 2) & (abs(y - cy + .5) < 2), GOLD_HI)
    return p.image()


def dock():
    """The tray that holds the menu buttons; tinted. Dark and a little see-through inside."""
    s, b = 128, 8
    p = Plate(s, s)
    y, x = grid((s, s))
    p.fill(stepped(s, s, b), INK)
    m = stepped(s, s, b, inset=4)
    p.fill(m, 208).bevel(m, 3, 255, 120)
    p.fill(stepped(s, s, b, (2, 1), inset=10), INK)
    p.fill(stepped(s, s, b, (2, 1), inset=14), (52, 42, 96), 222)
    for cx in (20, s - 20):  # block studs in the corners
        for cy in (20, s - 20):
            p.fill((abs(x - cx + .5) < 4) & (abs(y - cy + .5) < 4), 160)
            p.fill((abs(x - cx + .5) < 4) & (abs(y - cy + .5) < 4) & (y < cy - 1), 255)
    return p.image()


def coinpile():
    """Two stacks of block coins with one standing in front: the coin counter's picture."""
    im = np.zeros((32, 32, 4), np.uint8)
    y, x = grid((32, 32))

    def put(mask, color):
        im[mask] = (*color, 255)

    def outlined(mask):
        pad = np.pad(mask, 1)
        put(pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:], INK)

    def stack(left, top, count):
        for i in range(count - 1, -1, -1):
            t = top + i * 4
            body = (x >= left) & (x < left + 13) & (y >= t) & (y < t + 5) & ~(((x == left) | (x == left + 12)) & ((y == t) | (y == t + 4)))
            outlined(body)
            put(body, GOLD)
            put(body & (y < t + 2), GOLD_HI)
            put(body & (y >= t + 3), GOLD_LO)
            put(body & (x % 3 == 0) & (y >= t + 2) & (y < t + 4), GOLD_LO)

    stack(2, 12, 4)
    stack(17, 4, 6)
    dx, dy = abs(x - 14.5), abs(y - 21.5)
    face = (dx < 6) & (dy < 6) & (dx + dy < 10)
    outlined(face)
    put(face, GOLD_LO)
    inner = (dx < 7) & (dy < 7) & (dx + dy < 10) & (y < 27)
    put(inner, GOLD_FACE)
    put(inner & (x + y < 32), GOLD_HI)
    star = np.zeros((32, 32), bool)
    star[18:25, 11:19] = [[c == '#' for c in row] for row in
                          ('...##...', '...##...', '########', '.######.', '..####..', '.######.', '.##..##.')]
    put(star, (255, 255, 255))
    put((x == 27) & (y >= 1) & (y < 4) | (y == 2) & (x >= 26) & (x < 29), (255, 255, 255))
    return Image.fromarray(im).resize((128, 128), Image.NEAREST)


def chevron():
    """A blocky arrow that points at the next step; tinted."""
    rows = ['##......', '####....', '######..', '########', '########', '######..', '####....', '##......']
    m = np.array([[c == '#' for c in row] for row in rows])
    m = np.pad(np.kron(m, np.ones((6, 6), bool)), 8)
    p = Plate(64, 64)
    pad = np.pad(m, 4)
    ink = np.logical_or.reduce([pad[4 + i:68 + i, 4 + j:68 + j] for i in (-4, 0, 4) for j in (-4, 0, 4)])
    p.fill(ink, INK).fill(m, 230).bevel(m, 3, 255, 160)
    return p.image()


# pop-ups ---------------------------------------------------------------------------

def blocks(mask, k):
    """A small True/False drawing blown up to k-pixel blocks."""
    return np.kron(mask, np.ones((k, k), bool))


def grown(mask, n):
    pad = np.pad(mask, n)
    h, w = mask.shape
    return np.logical_or.reduce([pad[n + i:n + i + h, n + j:n + j + w] for i in (-n, 0, n) for j in (-n, 0, n)])


def shrunk(mask, n):
    pad = np.pad(mask, n)
    h, w = mask.shape
    return np.logical_and.reduce([pad[n + i:n + i + h, n + j:n + j + w] for i in (-n, 0, n) for j in (-n, 0, n)])


def notice():
    """The prize ticket every pop-up is printed on, with a bite out of both ends. Tinted; the
    middle is see-through, for the color behind it. Drawn for one height, so it only stretches sideways."""
    w, h, b = 192, 128, 8
    y, x = grid((h, w))
    end, mid = np.minimum(x, w - 1 - x) // b, np.abs(y - h / 2 + .5) // b
    m = stepped(w, h, b, (2, 1)) & ~((end < 1) & (mid < 2) | (end < 2) & (mid < 1))
    p = Plate(w, h)
    p.fill(m, INK)
    rim = shrunk(m, 6)
    p.fill(rim, 255).bevel(rim, 5, 255, 178)
    face = shrunk(m, 17)
    p.fill(face, 255, 0).fill(face & (y < h * .42), 255, 34)
    p.fill(face & ~shrunk(face, 4), INK, 150)
    return p.image()


def stripes():
    """Slanted blocks that slide across a pop-up; repeats."""
    p = Plate(64, 64)
    y, x = grid((64, 64))
    p.fill(((x // 8 + y // 8) % 8) < 4, (255, 255, 255), 30)
    return p.image()


def seal():
    """The eight-pointed prize seal behind a pop-up's icon; tinted."""
    k, n = 8, 24
    y, x = np.abs(grid((n, n)) - (n - 1) / 2)
    star = blocks((np.maximum(x, y) < 8) | (x + y < 11.5), k)
    p = Plate(n * k, n * k)
    p.fill(grown(star, 7), INK)
    p.fill(star, 226).bevel(star, 6, 255, 140)
    well = blocks((np.maximum(x, y) < 6.6) & (x + y < 10), k)
    p.fill(well, INK)
    inner = shrunk(well, 6)
    yy, _ = grid(inner.shape)
    p.fill(inner, 255, 0).fill(inner & (yy < n * k * .5), 255, 46)
    return p.image()


SIGN = (1024, 208)


def marquee():
    """The sign big wins are announced on: a cabinet marquee with a track for its bulbs. Tinted; its
    face is only light rays, for the color behind it."""
    (w, h), b, p = SIGN, 8, Plate(*SIGN)
    y, x = grid((h, w))
    p.fill(stepped(w, h, b), INK)
    m = stepped(w, h, b, inset=6)
    p.fill(m, 226).bevel(m, 6, 255, 130)
    p.fill(stepped(w, h, b, inset=16), INK)
    p.fill(stepped(w, h, b, inset=20), 62)  # the bulbs' track
    p.fill(stepped(w, h, b, (2, 1), inset=36), INK)
    face = stepped(w, h, b, (2, 1), inset=40)
    a = np.arctan2(y // 4 * 4 - h * 1.5, x // 4 * 4 - w / 2)
    beam = np.floor(a / math.pi * 34) % 2 == 0
    p.fill(face, 255, 0).fill(face & beam, 255, 40)
    p.fill(face & ~shrunk(face, 5) & (y < h / 2), 255, 110)
    return p.image()


def marquee_lights(first):
    """Every other bulb of the marquee lit. The two pictures take turns."""
    (w, h), p = SIGN, Plate(*SIGN)
    y, x = grid((h, w))
    left, right, top, bottom = 28, w - 28, 28, h - 28
    across, down = 24, 4
    spots = [(left + (right - left) * i / across, top) for i in range(across)]
    spots += [(right, top + (bottom - top) * i / down) for i in range(down)]
    spots += [(right - (right - left) * i / across, bottom) for i in range(across)]
    spots += [(left, bottom - (bottom - top) * i / down) for i in range(down)]
    for i, (cx, cy) in enumerate(spots):
        cx, cy, on = round(cx / 2) * 2, round(cy / 2) * 2, (i % 2 == 0) == first
        dx, dy = np.abs(x - cx + .5), np.abs(y - cy + .5)
        if on:
            p.fill((dx < 12) & (dy < 12) & (dx + dy < 18), (255, 196, 60), 90)
        p.fill((dx < 8) & (dy < 8) & (dx + dy < 13), INK)
        p.fill((dx < 8) & (dy < 8) & (dx + dy < 12), (255, 217, 62) if on else (116, 82, 132))
        p.fill((x >= cx - 4) & (x < cx) & (y >= cy - 4) & (y < cy), (255, 255, 255) if on else (164, 126, 180))
    return p.image()


KIT = {
    'cabinet': (cabinet, (100, 100, 156, 156), 2), 'tube': (tube, (100, 100, 156, 156), 2),
    'tube_core': (tube_core, (100, 100, 156, 156), 2), 'cap': (cap, None, 2), 'bulbs': (bulbs, None, 4),
    'rays': (rays, None, 2), 'carpet': (carpet, None, 2),
    'card': (card, (40, 40, 88, 88), 2), 'button': (button, (60, 40, 100, 88), 2),
    'ticket': (ticket, (48, 40, 144, 88), 2), 'shelf': (shelf, (28, 30, 68, 40), 2),
    'bar': (bar, (14, 14, 50, 26), 2), 'notch': (notch, None, 2), 'tag': (tag, (22, 22, 74, 42), 2),
    'badge': (badge, None, 2), 'ribbon': (ribbon, None, 2),
    'stage': (stage, None, 2), 'burst': (burst, None, 1),
    'wallet': (wallet, (48, 40, 112, 72), 2), 'dock': (dock, (32, 32, 96, 96), 2),
    'coinpile': (coinpile, None, 2), 'chevron': (chevron, None, 2),
    'notice': (notice, (60, 62, 132, 66), 2), 'stripes': (stripes, None, 2), 'seal': (seal, None, 2),
    'marquee': (marquee, None, 2), 'marquee_a': (lambda: marquee_lights(True), None, 2),
    'marquee_b': (lambda: marquee_lights(False), None, 2),
}
