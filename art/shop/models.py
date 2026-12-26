"""The voxel models in the shop art. Each is 36 voxels wide, half again as fine as an icon,
in coordinates from -18 to 18. Look and rules: docs/reference/shop-art.md.
"""
import math
import pathlib
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent / 'icons'))
import icons  # noqa: E402  (loaded first: icons are 24 wide)
import voxicon as vi  # noqa: E402

vi.grid(36)
Icon, X, Y, Z = vi.Icon, vi.X, vi.Y, vi.Z
MODELS = {}


def model(rim):
    def wrap(fn):
        MODELS[fn.__name__.rstrip('_')] = (rim, fn)
        return fn
    return wrap


def build(name):
    """A finished model, or an approved icon when there is no model of that name."""
    if name not in MODELS:
        return icons.ICONS[name][2]
    rim, fn = MODELS[name]
    i = Icon(rim)
    fn(i)
    return i


# ---------------------------------------------------------------- parts used by several models
def coin_mark(i, x, y, r, z):
    """A coin facing the viewer with the star of the game's coins."""
    i.disc(x, y, r, 'gold', z=z).front(i.m_disc(x, y, r * .76), 'yellow')
    i.front(i.m_poly(i.star(x, y - .2, r * .72)), 'white')


def flat_coins(i, spots, thick=2):
    """Coins lying flat, as (x, y, z, radius)."""
    for n, (x, y, z, r) in enumerate(spots):
        i.tube(x, z, r, y, y + thick, 'gold' if n % 2 else 'yellow')
        i.tube(x, z, r * .5, y + thick - 1, y + thick, 'white')


def heap(i, cx, cz, rx, rz, base, height, seed=3):
    """A mound of coins: a solid dome with flat coins poking out of it."""
    d = ((X - cx) / rx) ** 2 + ((Z - cz) / rz) ** 2
    i.add((d < 1) & (Y > base) & (Y < base + height * np.sqrt(np.maximum(0, 1 - d))), 'gold')
    rng = np.random.default_rng(seed)
    for n in range(int(rx * rz / 3.2)):
        a, s = rng.uniform(0, 2 * math.pi), math.sqrt(rng.uniform(0, .9))
        x, z = cx + rx * s * math.cos(a), cz + rz * s * math.sin(a)
        y = base + height * math.sqrt(1 - s * s)
        i.tube(x, z, 2.7, y - 1, y + 1, ('yellow', 'gold', 'orange', 'yellow')[n % 4])


def smile(i, x, y, w=2.4, color='ink'):
    i.front((abs(X - x) < w) & (abs(Y - y) < .6), color)
    i.front((abs(abs(X - x) - w) < .6) & (abs(Y - y - 1) < .6), color)


def cheeks(i, x, y, gap, color='pink'):
    i.front((abs(abs(X - x) - gap) < 1.6) & (abs(Y - y) < 1.1), color)


BOLT = [(4, 10), (-5, -1), (-.6, -1), (-4, -10), (5, 1.6), (.6, 1.6)]


def bolt(cx, cy, s):
    return [(cx + x * s, cy + y * s) for x, y in BOLT]


def flames(i, cx, base, w, h, z=(-3, 3)):
    """Three nested tongues of fire."""
    for k, c in ((1, 'red'), (.72, 'orange'), (.42, 'yellow')):
        i.poly([(cx - w * k, base), (cx - w * k * .9, base + h * .45 * k), (cx - w * k * .5, base + h * .3 * k), (cx - w * k * .2, base + h * k),
                (cx + w * k * .3, base + h * .5 * k), (cx + w * k * .65, base + h * .75 * k), (cx + w * k, base + h * .3 * k), (cx + w * k * .9, base)],
               c, z=(z[0], z[1] + (1 - k) * 4), neon=True)


# ---------------------------------------------------------------- passes
@model('yellow')
def double_coins(i):
    i.disc(-5, 5, 11, 'gold', z=(-8, -3)).front(i.m_disc(-5, 5, 8.6) & (Z < 0), 'orange')
    i.disc(4, -4, 13, 'gold', z=(-2, 4)).disc(4, -4, 10.4, None, z=(3, 5)).front(i.m_disc(4, -4, 10.4), 'yellow')
    for a in ((-2.6, -7.5, 2.6, -1.5), (-2.6, -1.5, 2.6, -7.5)):  # the x
        i.line(a[0] - 1.6, a[1], a[2] - 1.6, a[3], 1.3, 'white', z=(3, 6), neon=True)
    for x1, y1, x2, y2 in ((4.5, 2.5, 6, 4.4), (6, 4.4, 9.4, 4.4), (9.4, 4.4, 10.8, 2.6), (10.8, 2.6, 10.4, -.4), (10.4, -.4, 4.8, -7.4), (4.8, -7.6, 11.4, -7.6)):
        i.line(x1, y1, x2, y2, 1.4, 'white', z=(3, 6), neon=True)


@model('pink')
def vip(i):
    # a crown on a tasselled cushion
    c = (np.abs(X / 16) ** 3 + np.abs((Y + 11) / 6) ** 2.4 + np.abs(Z / 12) ** 3) <= 1
    i.add(c, 'pink').paint(abs(Y + 11) < 1, 'yellow')
    for s in (-1, 1):
        i.ell(s * 15.4, -11, 9, 2, 2, 2, 'yellow').tube(s * 15.4, 9, 1.5, -17, -12, 'gold')
    r = X ** 2 + Z ** 2
    ring = (r < 121) & (r > 72)
    i.add(ring & (Y > -7) & (Y < -1), 'gold').paint(ring & (Y > -7) & (Y < -5.4), 'yellow').paint(ring & (Y > -2.4) & (Y < -1), 'yellow')
    ang = np.arctan2(X, Z)
    top = -1 + 11 * np.abs(np.cos(ang * 3)) ** 1.3
    i.add(ring & (Y >= -1) & (Y < top), 'gold')
    for k in range(6):
        a = k * math.pi / 3
        x, z = 10 * math.sin(a), 10 * math.cos(a)
        i.ell(x, 11.4, z, 2.4, color=('red', 'cyan', 'lime')[k % 3], neon=True)
    i.front(i.m_poly([(0, -1), (3, -4), (0, -7), (-3, -4)]), 'red', True, depth=2)
    for s in (-1, 1):
        i.front(i.m_disc(s * 6.6, -4, 1.5), 'cyan', True, depth=2)


@model('red')
def titan_arms(i):
    # a robot fist held up, knuckles to the viewer
    i.tube(0, 0, 6, -18, -9, 'steel').tube(0, 0, 8, -11, -7, 'yellow').paint((abs(Y + 14) < .9) & (Y < -11), 'grey')
    i.rbox(-11, -8, 11, 9, 4, 'red', z=(-7, 6))
    for k in range(4):
        x = -8.4 + k * 5.6
        i.rbox(x - 2.4, -1, x + 2.4, 11.4, 2.2, 'red', z=(4, 11)).front((abs(X - x) < 1.4) & (Y > 6.4) & (Y < 9), 'white')
        i.front((abs(X - x) < 2.4) & (Y > -1) & (Y < 1.4), 'yellow', depth=2)
        if k:
            i.add((abs(X - x + 2.8) < .6) & (Y > -1) & (Y < 9.4) & (Z > 3) & (Z < 9), 'ink')
    i.rbox(-14, -8, 3, -2, 2.6, 'orange', z=(3, 13)).front((X > -.6) & (X < 1.6) & (abs(Y + 5) < 1.4), 'white')
    i.disc(7, -4.6, 2.6, 'yellow', z=(5, 8), neon=True)
    for s in (-1, 1):
        i.poly([(s * 13, 11), (s * 17.6, 16), (s * 15.4, 10)], 'yellow', z=(-1, 1), neon=True).poly([(s * 14, 4), (s * 18, 5), (s * 14, 1.6)], 'yellow', z=(-1, 1), neon=True)
    i.poly([(-2, 13.6), (0, 18), (2, 13.6)], 'yellow', z=(-1, 1), neon=True)


@model('orange')
def quick_fuse(i):
    # a stopwatch bomb: round, ticking, fuse lit
    i.ell(0, -3, 0, 14, 14, 10, 'ink').disc(0, -3, 11, 'orange', z=(5, 10)).disc(0, -3, 9, None, z=(9, 11)).front(i.m_disc(0, -3, 9), 'cream')
    for k in range(12):
        a = k * math.pi / 6
        i.front(i.m_disc(7.4 * math.sin(a), -3 + 7.4 * math.cos(a), 1.1 if k % 3 == 0 else .7), 'ink')
    i.line(0, -3, 4.6, 1.6, .9, 'red', z=(9, 11), neon=True).line(0, -3, -2.6, -3, .9, 'ink', z=(9, 11)).disc(0, -3, 1.6, 'red', z=(9, 12))
    i.tube(0, 0, 3.6, 10, 13, 'steel').line(0, 13, 3, 15, 1.1, 'cream', z=(-1, 1)).line(3, 15, 8, 14, 1.1, 'cream', z=(-1, 1))
    i.poly(i.star(11, 13.4, 5.4, .42, 6), 'yellow', z=(-1, 2), neon=True).disc(11, 13.4, 2, 'white', z=(-1, 3), neon=True)
    i.front(i.m_line(-9.6, 5, -6.6, 8, 1), 'white')


@model('cyan')
def mega_magnet(i):
    a, b = i.spin(-28, -2, -3)
    d = a * a + b * b
    arc = (d < 144) & (d > 34) & (b < 0)
    legs = (abs(a) > 5.8) & (abs(a) < 12) & (b >= 0) & (b < 11)
    i.add((arc | legs) & (abs(Z) < 4.6), 'red').paint(legs & (b > 6), 'white')
    i.front(((d > 100) & (d < 122) & (b < 0) & (a < -3)), 'white')
    for x, y, r, c in ((3, 13.4, 2.6, 'lime'), (13.6, 6.6, 2.4, 'pink'), (15.4, 14.4, 2, 'cyan'), (9, 16, 1.6, 'violet')):
        i.box(x - r, y - r, x + r, y + r, c, z=(-r, r))
    i.disc(9.4, 9.6, 4, 'gold', z=(1, 4)).front(i.m_disc(9.4, 9.6, 2.8), 'yellow').front(i.m_poly(i.star(9.4, 9.4, 2.6)), 'white')
    for s in (0, 1):
        i.poly(bolt(-13 + s * 28, 10 - s * 18, .46), 'cyan', z=(-1, 1), neon=True)


@model('violet')
def unlimited_bag(i):
    # a backpack with a galaxy where the inside should be
    i.rbox(-12, -17, 12, 7, 5, 'violet', z=(-7, 6)).rbox(-14.6, -14, -11, 0, 2, 'purple', z=(-4, 4)).rbox(11, -14, 14.6, 0, 2, 'purple', z=(-4, 4))
    i.rbox(-9, -15, 9, -4, 3, 'pink', z=(5, 9)).front((abs(X) < 8) & (abs(Y + 5.6) < .7), 'yellow')
    # infinity sign on the pocket
    for s in (-1, 1):
        i.front(i.m_disc(s * 3.4, -10, 3.7, 1.9), 'cyan', True, depth=2)
    top = (X / 12) ** 2 + ((Z + .5) / 7) ** 2
    i.add((top < 1) & (Y > 4) & (Y < 8), 'ink').add((top < 1.12) & (top > .72) & (Y > 6) & (Y < 9), 'yellow')
    swirl = np.sin(np.arctan2(Z, X) * 2 + np.sqrt(top) * 6)
    i.add((top < .72) & (Y > 6) & (Y < 8), 'purple', True).paint((top < .72) & (Y > 6) & (Y < 8) & (swirl > .3), 'cyan', True)
    for x, y, z, r, c in ((-6, 13, 0, 2.2, 'lime'), (1, 16, -1, 1.8, 'red'), (7, 12.6, 1, 2.4, 'cyan'), (0, 11, 2, 1.5, 'orange')):
        i.add((abs(X - x) < r) & (abs(Y - y) < r) & (abs(Z - z) < r), c)
    i.poly(i.star(13, 14, 3.6, .4, 4), 'yellow', z=(-1, 1), neon=True).poly(i.star(-13.6, 11, 2.8, .4, 4), 'white', z=(-1, 1), neon=True)


def fine(n):
    """Draw this model n voxels wide instead of 36, for one that needs small details."""
    def wrap(fn):
        def run(i):
            global X, Y, Z
            vi.grid(n)
            X, Y, Z = vi.X, vi.Y, vi.Z
            i.__init__(i.rim)
            fn(i)
            vi.grid(36)
            X, Y, Z = vi.X, vi.Y, vi.Z
        run.__name__ = fn.__name__
        return run
    return wrap


@model('violet')
@fine(70)
def black_hole_bag(i):
    # the Infinite Black Hole as it is worn (Models/Packs/blackhole.luau), 9 voxels to a stud
    i.rbox(-18, -29, 18, 9, 9, 'purple', z=(-9, -1), neon=True).rbox(-16, -27, 16, 7, 8, 'violet', z=(-9, 2)).rbox(-13.6, -25, 13.6, 4.6, 6, 'ink', z=(-9, 3))
    # claws that hold the hole
    for s in (-1, 1):
        i.poly([(s * 7, 5), (s * 13, 5), (s * 18.6, 15), (s * 17.4, 25), (s * 14, 25), (s * 14.4, 16)], 'violet', z=(-5, 1))
        i.add(abs(X - s * 15.8) + abs(Y - 26) + abs(Z + 2) < 4, 'cyan', True)
    # the bar: rails, a purple fill, and a small black hole where the fill ends
    i.rbox(-23, -20, 23, -4, 2, 'violet', z=(-1, 6)).rbox(-23, -4, 23, -2.4, 1, 'pink', z=(-1, 5), neon=True)
    i.box(-21, -17, 21, -7, 'void', z=(5, 7)).box(-21, -17, 5, -7, 'purple', z=(5, 7), neon=True).box(-21, -9.6, 5, -8, 'pink', z=(5, 7), neon=True)
    i.disc(6, -12, 7.6, 'pink', z=(5, 8), neon=True).disc(6, -12, 6.2, 'yellow', z=(5, 9), neon=True).disc(6, -12, 4.4, 'void', z=(5, 10))
    for s in (-1, 1):
        d = abs(X - s * 24) + abs(Y + 12)
        i.add((d < 7.6) & (Z > 3) & (Z < 8), 'violet').add((d < 4.4) & (Z > 3) & (Z < 9), 'cyan', True)
        i.disc(s * 4.1, -25.4, 4.6, 'cyan', z=(1, 5), hole=2.2, neon=True)
    # the disc of light, tipped toward you
    y, z = 20, 3
    lean, r = Y - y - X * .16 + (Z - z) * .22, np.sqrt(X * X + (Z - z) ** 2 * 1.2)
    for near, far, c in ((8, 13.4, 'yellow'), (13.4, 16.8, 'glow_orange'), (16.8, 21.4, 'glow_pink'), (21.4, 25.6, 'glow_violet')):
        i.add((abs(lean) < 1.05) & (r > near) & (r <= far), c, True)
    # the hole, with a bright rim round it
    a, b = X * math.cos(vi.YAW) + (Z - z) * math.sin(vi.YAW), (Z - z) * math.cos(vi.YAW) - X * math.sin(vi.YAW)
    up, out = (Y - y) * math.cos(vi.PITCH) - b * math.sin(vi.PITCH), b * math.cos(vi.PITCH) + (Y - y) * math.sin(vi.PITCH)
    ring = np.hypot(a, up)
    i.add((ring < 13.6) & (ring > 11) & (abs(out) < 1.3), 'violet', True).add((ring <= 11.8) & (ring > 9.4) & (abs(out - .6) < 1.6), 'yellow', True)
    i.ell(0, y, z, 10, color='void')


def cube(color):
    """A loose block of a toy, on its way into the black hole."""
    def draw(i):
        i.box(-5, -5, 5, 5, color, z=(-5, 5)).front((abs(X) < 5) & (abs(Y) < 5) & (np.maximum(abs(X), abs(Y)) < 3), 'white' if color == 'white' else color, True)
    draw.__name__ = f'cube_{color}'
    model(color)(draw)


for _c in ('red', 'orange', 'yellow', 'lime', 'cyan', 'blue', 'pink', 'white'):
    cube(_c)


@model('lime')
def auto_smash(i):
    # a small robot mid-swing
    i.rbox(-9, -13, 5, -2, 2, 'cyan', z=(-5, 5)).rbox(-10.6, -2, 6.6, 9, 3, 'white', z=(-6, 6))
    i.front((X > -8.6) & (X < 4.6) & (Y > .4) & (Y < 6.8), 'ink', depth=1).front(i.m_disc(-5.6, 3.8, 1.7), 'lime', True).front(i.m_disc(1.6, 3.8, 1.7), 'lime', True)
    i.front((abs(X + 2) < 2.4) & (abs(Y - 1.4) < .6), 'lime', True)
    i.tube(-2, 0, .9, 9, 13, 'steel').ell(-2, 14, 0, 2, color='red', neon=True)
    for s in (-6.6, 2.6):
        i.rbox(s - 2.6, -17.6, s + 2.6, -13, 1, 'violet', z=(-5, 6))
    i.front(i.m_poly(i.star(-2, -7.6, 3.4)), 'yellow', True).line(-10, -4, -14.6, -9, 1.7, 'steel', z=(-2, 2)).ell(-14.6, -10, 0, 2.4, color='cyan')
    i.line(6, -4, 11, 0, 1.8, 'steel', z=(-2, 2))
    a, b = i.spin(24, 11.4, 0)
    i.add((abs(a) < 1.3) & (b > -5) & (b < 10) & (abs(Z) < 1.3), 'yellow').add((abs(a) < 6) & (b > 8.4) & (b < 15) & (abs(Z) < 3.6), 'red').add((abs(a) > 4.4) & (abs(a) < 6.8) & (b > 7.8) & (b < 15.6) & (abs(Z) < 4.2), 'white')


@model('lime')
def pocket_counter(i):
    # a cash register with an antenna and wings
    i.rbox(-12, -15, 12, -7, 2, 'pink', z=(-9, 9)).front((abs(X) < 9.4) & (abs(Y + 11) < 2.4), 'purple').front((abs(X) < 2.4) & (abs(Y + 11) < .7), 'yellow', True)
    slope = Z < 9 - (Y + 7) * .8
    i.add((abs(X) < 11) & (Y > -7) & (Y < 5) & (Z > -8) & slope, 'white')
    for r in range(3):
        for c in range(4):
            x, y = -6.6 + c * 3.7, -4.6 + r * 3.2
            i.front((abs(X - x) < 1.3) & (abs(Y - y) < 1.1), ('lime', 'cyan', 'yellow', 'red')[(c + r) % 4], True, depth=2)
    i.rbox(-9, 5, 9, 13, 2, 'violet', z=(-7, -1)).front((abs(X) < 7.4) & (Y > 6.6) & (Y < 11.6), 'ink')
    i.art(['#.#.###', '#.#.#.#', '.#..#.#', '#.#.#.#', '#.#.###'], {'#': 'lime'}, -5, 11.4, True)
    for s in (-1, 1):
        i.poly([(s * 11, -4), (s * 17.6, 5), (s * 17, 0), (s * 16, -3), (s * 14, -5.6), (s * 11, -7)], 'cyan', z=(-4, -1))
        i.front((abs(X) > 14) & (abs(Y - abs(X) + 14.6) < .6), 'white')
    coin_mark(i, 0, 16, 2.6, (-5, -3))


@model('pink')
def twin_claw(i):
    # two claws that both caught something
    i.rbox(-17, 13, 17, 17, 1.4, 'violet', z=(-4, 4)).front((abs(Y - 15) < .7) & ((X + 40) % 4 < 2), 'yellow', True)
    for s, c, toy in ((-1, 'yellow', 'lime'), (1, 'pink', 'cyan')):
        cx = s * 9
        i.tube(cx, 0, 1, 8, 13, 'steel').ell(cx, 7, 0, 4.4, 3.4, 4.4, c).front(i.m_disc(cx, 7, 1.4), 'white', True, depth=2)
        for t in (-1, 1):
            i.line(cx + t * 3.4, 5.4, cx + t * 7.4, 0, 1.2, 'steel', z=(-1.6, 1.6)).line(cx + t * 7.4, 0, cx + t * 5, -7, 1.2, 'steel', z=(-1.6, 1.6)).line(cx + t * 5, -7, cx + t * 2.6, -8, 1.1, c, z=(-1.6, 1.6))
    i.rbox(-14, -11, -4, 0, 3, 'lime', z=(-4, 5)).eyes(-9, -3.4, 2.4, 2).box(-13.4, -.4, -10.6, 3, 'lime', z=(-2, 1)).box(-7.4, -.4, -4.6, 3, 'lime', z=(-2, 1))
    smile(i, -9, -7.4, 1.6)
    i.ell(9, -5.6, 0, 5.6, 5.8, 5, 'cyan').eyes(9, -4, 2.2, 2).poly([(7, -7), (11, -7), (9, -9.4)], 'orange', z=(4, 7))
    i.poly([(4, -9), (14, -9), (12, -13), (6, -13)], 'cyan', z=(-3, 3))


@model('lime')
def lucky_star(i):
    # a four-leaf clover with a face
    i.line(1, -5, 5, -17, 1.6, 'green', z=(-2, 1))
    for sx, sy in ((-1, 1), (1, 1), (-1, -1), (1, -1)):
        cx, cy = sx * 6.6, sy * 6.6 + 3
        i.disc(cx + sx * 1.6, cy - sy * 2.2, 5.4, 'lime', z=(-3, 3)).disc(cx - sx * 2.2, cy + sy * 1.6, 5.4, 'lime', z=(-3, 3))
        i.poly([(0, 3), (cx + sx * 5, cy - sy * 5), (cx - sx * 5, cy + sy * 5)], 'lime', z=(-3, 3))
        i.front(i.m_line(sx * 5, sy * 5 + 3, sx * 9.6, sy * 9.6 + 3, .8), 'green')
    i.poly(i.star(0, 2.6, 8.4), 'yellow', z=(1, 6)).eyes(0, 3, 1.9, 1.8)
    smile(i, 0, .2, 1.2)
    i.poly(i.star(13, -12, 3.6, .4, 4), 'white', z=(-1, 1), neon=True).poly(i.star(-14, -11, 2.8, .4, 4), 'yellow', z=(-1, 1), neon=True)


@model('orange')
def crew_boss(i):
    # a worker bot in a hard hat holding a clipboard
    i.rbox(-9, -8, 9, 5, 3, 'cyan', z=(-7, 7)).front((abs(X) < 7) & (Y > -5) & (Y < 3), 'ink')
    for s in (-1, 1):
        i.front(i.m_disc(s * 3.4, -.4, 1.8), 'yellow', True)
    i.front((abs(X) < 2.6) & (abs(Y + 3.4) < .6), 'yellow', True)
    dome = ((X / 11) ** 2 + ((Y - 4) / 10) ** 2 + (Z / 9) ** 2 < 1) & (Y > 4)
    i.add(dome, 'yellow')
    i.add(((X / 13) ** 2 + ((Z - 1) / 11.4) ** 2 < 1) & (Y > 3) & (Y < 5), 'orange').paint(dome & (abs(X) < 1.6), 'white')
    i.front(i.m_poly(i.star(0, 8, 2.8)) & (Y > 5), 'red', True, depth=2)
    i.rbox(-8, -17, 8, -9, 2, 'orange', z=(-5, 5)).front((abs(X) < 6.6) & (abs(abs(X) - 4) < .9) & (Y < -9), 'yellow', True)
    i.rbox(7, -16, 16.6, -3, 1, 'brown', z=(6, 8)).front((X > 8) & (X < 15.6) & (Y > -15) & (Y < -5), 'white').box(10, -4.4, 14, -2, 'steel', z=(6, 9.4))
    for k, c in enumerate(('lime', 'lime', 'red')):
        i.front((X > 9) & (X < 10.6) & (abs(Y + 7 + k * 2.6) < .8), c, True).front((X > 11.4) & (X < 14.8) & (abs(Y + 7 + k * 2.6) < .6), 'grey')


@model('violet')
def penthouse(i):
    # a cut-away arcade room with its own neon sign
    i.box(-15, -16, 15, -13, 'violet', z=(-13, 13)).box(-15, -13, 15, 9, 'pink', z=(-13, -10)).box(-15, -13, -12, 9, 'purple', z=(-13, 13))
    i.paint((Y > -14) & (Y < -13) & (((X + 45) // 4 + (Z + 44) // 4) % 2 == 0), 'white')
    i.box(-9, -13, -2, 1, 'cyan', z=(-10, -4)).front((X > -8) & (X < -3) & (Y > -6) & (Y < -1), 'yellow', True).front((X > -8) & (X < -3) & (abs(Y + 8.6) < .7), 'white')
    i.box(1, -13, 12, -9, 'orange', z=(-8, -2)).box(1, -9, 12, -4, 'orange', z=(-9, -7)).box(1, -9, 3, -7, 'yellow', z=(-8, -2)).box(10, -9, 12, -7, 'yellow', z=(-8, -2))
    i.box(2, -2, 12, 5, 'ink', z=(-11, -9)).front(i.m_poly(i.star(7, 1.2, 3.6)) & (Z < -8), 'yellow', True)
    i.tube(7, 7, 4, -13, -11, 'lime').tube(7, 7, 1, -11, -7, 'steel').tube(7, 7, 3.4, -7, -5.6, 'white')
    i.box(-10, 10, 12, 16.4, 'ink', z=(-12, -9)).box(-7, 8.6, -5, 10.4, 'steel', z=(-12, -10)).box(7, 8.6, 9, 10.4, 'steel', z=(-12, -10))
    i.front((abs(X - 1) < 9.6) & (abs(Y - 13.2) < 2.3) & (Z < -8), 'cyan', True).front((abs(X - 1) < 8.4) & (abs(Y - 13.2) < 1.3) & (Z < -8), 'pink', True)


@model('pink')
def jukebox(i):
    arch = ((abs(X) < 12) & (Y < 5)) | ((X ** 2 + (Y - 5) ** 2 < 144) & (Y >= 5))
    i.add(arch & (Y > -16) & (abs(Z) < 6), 'violet')
    r = np.where(Y < 5, abs(X), np.sqrt(X ** 2 + (Y - 5) ** 2))
    for lo, hi, c in ((9.6, 12, 'orange'), (8, 9.6, 'pink'), (6.8, 8, 'cyan')):
        i.add(arch & (r > lo) & (r <= hi) & (Y > -12) & (Z > 4) & (Z < 8), c, True)
    i.front((r < 6.8) & (Y > 2) & (Y < 11.4), 'ink').disc(0, 6.4, 3.8, 'red', z=(4, 7)).disc(0, 6.4, 1.3, 'yellow', z=(4, 8), neon=True)
    for k in range(5):
        i.box(-5.6 + k * 2.4, -1.6, -4.2 + k * 2.4, .8, ('white', 'lime', 'yellow', 'cyan', 'white')[k], z=(4, 8), neon=True)
    i.front((abs(X) < 6) & (Y > -12) & (Y < -3) & ((Y + 40) % 2.4 < 1.2), 'yellow').rbox(-14, -18, 14, -14, 1, 'steel', z=(-7, 8))
    i.disc(-14.4, 13, 1.7, 'cyan', z=(0, 2), neon=True).box(-13.4, 13, -12.4, 17.4, 'cyan', z=(0, 2), neon=True)
    i.disc(13.4, 14, 1.7, 'yellow', z=(0, 2), neon=True).box(14.4, 14, 15.4, 18, 'yellow', z=(0, 2), neon=True)


@model('yellow')
def golden_tools(i):
    # the hammer, in gold, on a prize stand
    i.tube(0, 0, 14, -18, -14.6, 'violet').tube(0, 0, 11.4, -14.6, -11, 'purple').paint(abs(Y + 13) < .7, 'cyan', True)
    a, b = i.spin(-20, 0, 0)
    i.add((abs(a) < 2.2) & (b > -13) & (b < 6) & (abs(Z) < 2.2), 'orange').paint((abs(a) < 2.4) & (b < -3) & (b > -12) & ((b + 40) % 3 < 1.5) & (Y > -11), 'yellow')
    i.add((abs(a) < 10) & (b > 4) & (b < 14) & (abs(Z) < 5.4), 'yellow').add((abs(a) > 7.6) & (abs(a) < 12) & (b > 2.8) & (b < 15.2) & (abs(Z) < 6.4), 'gold')
    i.front((abs(a) < 1) & (b > 4) & (b < 14), 'orange').front((abs(a + 4.4) < .9) & (b > 6) & (b < 12), 'white', True)
    i.poly(i.star(-1.4, 8, 3), 'white', z=(4, 7), neon=True)
    for x, y, r in ((-14, -4, 3), (13, -5, 3.6)):
        i.poly(i.star(x, y, r, .36, 4), 'white', z=(2, 4), neon=True)


@model('pink')
def pet_pal(i):
    # a round moon-bunny pup in a basket, carrying a heart
    i.ell(0, -1, 0, 10.6, 9.6, 8, 'white')
    for s in (-1, 1):
        a, b = i.spin(-s * 14, s * 5.4, 6)
        i.add((a / 2.9) ** 2 + ((b - 5.6) / 7.4) ** 2 + ((Z + 1) / 2.4) ** 2 < 1, 'white').front(((a / 1.5) ** 2 + ((b - 5.6) / 5.2) ** 2 < 1) & (Y > 7), 'pink')
        i.ell(s * 8, -6, 5, 3, 2.6, 3, 'white')
    i.eyes(0, 1.6, 4, 3)
    cheeks(i, 0, -2, 7)
    i.front(i.m_disc(0, -.6, 1), 'pink').front((abs(X) < 2) & (abs(Y + 2.6) < .6), 'ink')
    i.front(i.m_poly(i.star(0, 6, 2.6)), 'yellow', True)
    rr = (X / 15) ** 2 + (Z / 11) ** 2
    i.add((rr < 1) & (Y > -17) & (Y < -8), 'brown').paint((rr < 1.1) & (Y < -8) & (((np.arctan2(Z, X) * 9 + 60) // 1.6 + (Y + 40) // 2.4) % 2 == 0), 'orange')
    i.add((rr < 1.14) & (rr > .7) & (Y > -9) & (Y < -6.4), 'yellow')
    i.disc(-1.7, -9, 2.4, 'red', z=(11, 14)).disc(1.7, -9, 2.4, 'red', z=(11, 14)).poly([(-4, -9.6), (4, -9.6), (0, -14)], 'red', z=(11, 14)).front(i.m_disc(-1.8, -8.4, .9), 'white', True)


@model('cyan')
def toy_lab(i):
    # half a toy, half a drawing of one, on a bench
    i.rbox(-17, -17, 17, -12, 1.4, 'violet', z=(-9, 9)).front((abs(X) < 15) & (abs(Y + 14.6) < .7), 'cyan', True)
    i.rbox(-9, -12, 9, 6, 3, 'orange', z=(-6, 6)).ell(-6, 8, 0, 3.4, color='orange').ell(6, 8, 0, 3.4, color='orange')
    right = X > .4
    keep = right & (i.v > 0) & (Y > -12)
    inner = keep.copy()
    for ax in (0, 1, 2):
        inner &= np.roll(keep, 1, ax) & np.roll(keep, -1, ax)
    i.paint(keep, 'blue')
    grid = ((X + .5) % 4 < 1) | ((Y + .5) % 4 < 1) | ((Z + .5) % 4 < 1)
    i.paint(keep & grid, 'cyan', True)
    i.eyes(0, -1, 4, 3).front((abs(X) < 2) & (abs(Y + 5.4) < .6), 'ink').front(i.m_disc(4, -1, 2.2), 'white', True)
    i.line(-14, 14, -8, 4, 1.4, 'yellow', z=(6, 9)).poly([(-9.4, 4.4), (-6.8, 5.6), (-6.4, 1.4)], 'ink', z=(6, 9)).disc(-14.6, 15, 1.9, 'pink', z=(6, 9))
    i.tube(13.6, 4, 3.4, -12, -6, 'lime', r2=1.4, neon=True).tube(13.6, 4, 1.4, -6, -3, 'white').ell(14.6, 1, 4, 1.4, color='lime', neon=True).ell(12.6, 5, 4, 1, color='lime', neon=True)


# ---------------------------------------------------------------- coins
@model('yellow')
def coins_1(i):
    # a dog-eared pocket spilling coins
    i.poly([(-12, 6), (12, 6), (12, -10), (0, -17), (-12, -10)], 'blue', z=(-3, 4)).poly([(-12, 7), (12, 7), (12, 3), (-12, 3)], 'violet', z=(-4, 6))
    i.front((abs(Y - 5) < .6) & ((X + 40) % 3 < 1.6), 'yellow').front(i.m_line(-10, 1, -10, -8.6, .6) | i.m_line(-10, -9, 0, -15, .6) | i.m_line(10, 1, 10, -8.6, .6) | i.m_line(10, -9, 0, -15, .6), 'cyan')
    i.front(i.m_poly(i.star(0, -5, 4.6)), 'pink')
    for x, y, r, z in ((-6, 11, 5, -2), (6.4, 10, 5, -1), (0, 13, 5.4, -3)):
        coin_mark(i, x, y, r, (z - 1, z + 1.6)) if y > 12 else i.disc(x, y, r, 'gold', z=(z - 1, z + 2)).front(i.m_disc(x, y, r * .7) & (Y > 7), 'yellow')


@model('yellow')
def coins_2(i):
    # a jar with a checked lid
    i.tube(0, 0, 11.4, -17, 7, 'cyan').tube(0, 0, 9, 7, 9, 'white').tube(0, 0, 10.6, 9, 14, 'red').paint((Y > 9) & (((np.arctan2(X, Z) * 6 + 60) // 1.5 + Y // 2.4) % 2 == 0), 'white')
    face = (abs(X) < 9.6) & (Z > 0)
    rng = np.random.default_rng(5)
    i.front(face & (Y < 2), 'gold')
    for n in range(26):
        x, y = rng.uniform(-8.4, 8.4), rng.uniform(-16, 1)
        i.front(i.m_disc(x, y, 2.6) & (Y < 3), 'yellow').front(i.m_disc(x, y, 1.2), 'white' if n % 3 else 'orange')
    i.front(((X + 7) ** 2 < 1.6) & (Y > -12) & (Y < 5), 'white', True)
    i.rbox(-6, -10, 6, -2, 1.4, 'cream', z=(9, 13)).front(i.m_poly(i.star(0, -6.2, 3.6)), 'orange')
    flat_coins(i, [(-14, -17, 7, 3.4), (-13, -15, 7.6, 3.4), (14, -17, 6, 3.4)])


@model('yellow')
def coins_3(i):
    # a striped popcorn bucket
    r = 9 + (Y + 17) * .16
    w = np.maximum(abs(X), abs(Z) * 1.15)
    i.add((w < r) & (Y > -17) & (Y < 5), 'red').paint((Y < 5) & (((X + 41) // 3.4) % 2 == 0) & (Z > 0), 'white').paint((Y < 5) & (((Z + 41) // 3.4) % 2 == 0) & (X > 7), 'white')
    i.add((w < r + 1) & (Y > 3) & (Y < 5.4), 'yellow')
    heap(i, 0, 0, 12.6, 11, 4, 9, 8)
    i.disc(0, -6, 6, 'violet', z=(9, 13)).front(i.m_poly(i.star(0, -6.2, 4.8)), 'yellow', True)
    coin_mark(i, -9, 14.6, 3, (3, 5))
    coin_mark(i, 11, 12, 2.8, (4, 6))


@model('yellow')
def coins_4(i):
    # a toy chest with teeth and eyes
    i.rbox(-15, -16, 15, -3, 1.4, 'brown', z=(-9, 9))
    lid = ((Y - 5) / 8) ** 2 + ((Z + 7) / 7) ** 2 < 1
    i.add((abs(X) < 15) & lid & (Z < 2), 'brown')
    heap(i, 0, 0, 13, 8, -4, 7, 11)
    for s in (-1, 1):
        i.paint((abs(X - s * 11) < 1.7) & ((Y < -3) | lid), 'yellow')
    i.paint((abs(X) > 13) & (abs(Y + 4) < 1.2) & (Z > 0), 'yellow').paint((abs(Y + 4) < 1.1) & (Z > 7.4), 'yellow')
    i.rbox(-3, -11, 3, -4, 1, 'yellow', z=(8, 11)).front(i.m_disc(0, -7, 1.3) | ((abs(X) < .7) & (Y > -10) & (Y < -7)), 'ink')
    for s in (-1, 1):
        i.ell(s * 5, 9, -.6, 3, color='white').front(i.m_disc(s * 5 + .6, 9, 1.5), 'ink').crystal(s * 9, -3.4, 6, 2, ('pink', 'cyan')[s > 0], cz=6, neon=True)


@model('yellow')
def coins_5(i):
    # a walk-in vault, door swung open
    i.rbox(-14, -16, 12, 14, 3, 'steel', z=(-10, 3)).disc(-1, -1, 11, None, z=(-6, 4)).add(i.m_disc(-1, -1, 11.4) & (Z < -4) & (Z > -7), 'violet')
    i.front(i.m_disc(-1, -1, 13, 11) & (Z > 1), 'cyan', True)
    m = i.m_disc(-1, -1, 11)
    i.add(m & (Y < -1 + 3 * np.cos(X * .3)) & (Z > -6) & (Z < 4), 'gold')
    rng = np.random.default_rng(4)
    for n in range(20):
        x, y = rng.uniform(-9, 7), rng.uniform(-10, 1)
        i.front(i.m_disc(x, y, 2.4) & m & (Y < 2), 'yellow').front(i.m_disc(x, y, 1.1) & m & (Y < 2), 'white' if n % 2 else 'orange')
    i.add(((Y + 1) ** 2 + (Z - 9) ** 2 < 110) & (X > 11) & (X < 15), 'steel').paint(((Y + 1) ** 2 + (Z - 9) ** 2 < 40) & (X > 13), 'yellow')
    for x, y in ((-12, 12), (-12, -14), (10, 12)):
        i.front(i.m_disc(x, y, 1.2), 'ink')
    flat_coins(i, [(-9, -18, 8, 3.6), (-2, -18, 10, 3.6), (-6, -16, 9, 3.6), (5, -18, 9, 3.6)])


@model('yellow')
def coins_6(i):
    # a dump truck with far too much on board
    for x in (-10, 1, 11):
        for z in (-7, 7):
            i.disc(x, -13, 4.8, 'ink', z=(z - 2, z + 2))
        i.front(i.m_disc(x, -13, 2.4) & (Z > 7), 'yellow').front(i.m_disc(x, -13, 1) & (Z > 7), 'white')
    i.box(-16, -12, 16, -8, 'violet', z=(-7, 7))
    i.rbox(5, -9, 16, 4, 2, 'cyan', z=(-8, 8)).front((X > 7) & (X < 14.4) & (Y > -3) & (Y < 2), 'white', True).paint((X > 15) & (Y > -3) & (Y < 2) & (abs(Z) < 6), 'white', True)
    i.front((X > 9) & (X < 10.8) & (Y > -2) & (Y < 1), 'ink').front((X > 12) & (X < 13.8) & (Y > -2) & (Y < 1), 'ink').paint((X > 15) & (abs(Y + 6.4) < 1.2) & (abs(abs(Z) - 5) < 1.6), 'yellow', True)
    i.poly([(-17.6, 2), (4, 2), (4, -8), (-14, -8)], 'orange', z=(-9, 9)).front((Y > .4) & (Y < 2) & (X < 4), 'yellow').front((Y < .4) & (Y > -8) & (X < 4) & ((X + 42) % 5 < 1.4), 'red')
    heap(i, -6, 0, 11, 8.6, 1, 15, 2)
    coin_mark(i, -14, 14, 2.8, (4, 6))
    coin_mark(i, 4, 12, 3, (4, 6))


# ---------------------------------------------------------------- boosts
def can(i, body, band, cx=0):
    i.tube(cx, 0, 8.6, -16, 10, body).tube(cx, 0, 7, 10, 12, 'steel', r2=6.4).tube(cx, 0, 8, -17.6, -16, 'steel').paint((abs(Y - 8) < 1.2) | (abs(Y + 14) < 1.2), band)
    i.box(cx - 1, 11.4, cx + 3.4, 13, 'white', z=(-1, 4))
    i.front((abs(X - cx + 6) < 1) & (Y > -11) & (Y < 6), 'white')


@model('yellow')
def boost_double(i):
    can(i, 'violet', 'yellow')
    coin_mark(i, 0, -3, 6.6, (7, 11))
    for x, y, r in ((-4, 15, 1.7), (1, 17, 1.3), (6, 15.4, 1.8), (-12, 9, 1.6), (12.4, 6, 1.4)):
        i.ell(x, y, 0, r, color='pink', neon=True)


@model('red')
def boost_power(i):
    # a chili pepper that lifts
    for k in range(60):
        t = k / 59
        x, y = -6 * math.sin(t * 2.2) + 4, 10 - t * 25
        x += t * t * 9
        r = 7.4 * (1 - t) ** .6 * (.72 + .5 * min(1, t * 4)) + .6
        i.ell(x, y, 0, r, r * .8, r * .9, 'red')
    i.ell(4, 11.4, 0, 6, 2.6, 5.4, 'green').line(4, 12, 7, 17.4, 1.5, 'lime', z=(-1.5, 1.5))
    i.eyes(0, 4, 2.8, 2.4)
    i.front(i.m_line(-4.4, 7.6, -1.6, 6.6, .7) | i.m_line(4.4, 7.6, 1.6, 6.6, .7), 'ink').front((abs(X) < 2) & (abs(Y + .2) < .6), 'white')
    i.front(i.m_line(-4.4, -5, -2.4, -9, .8), 'white')
    for s, y in ((-1, 0), (1, 2)):
        i.line(s * 6.4, y - 1, s * 12, y - 3, 1.6, 'red', z=(-1.6, 1.6)).line(s * 12, y - 3, s * 12.6, y + 5, 1.8, 'red', z=(-1.8, 1.8)).ell(s * 12.8, y + 6.6, 0, 2.9, color='orange')
    flames(i, -12, 11, 3.4, 6, (-1, 1))


@model('cyan')
def boost_quick(i):
    # a winged sneaker
    i.poly([(-14, -12), (15, -12), (16.6, -8), (14, -4), (6, -2), (1, 8), (-12, 8), (-14, 0)], 'cyan', z=(-5, 5))
    i.box(-15, -16, 17, -11.6, 'white', z=(-6, 6)).front((abs(Y + 13.6) < .7), 'pink', True)
    i.poly([(-13, 8), (1, 8), (1.6, 11), (-13, 11)], 'yellow', z=(-6, 6)).poly([(-10.6, 13), (-1.6, 13), (-1.6, 9.6), (-10.6, 9.6)], None, z=(-3, 3))
    i.front(i.m_poly([(8, -4), (16.6, -8), (15, -12), (6, -12)]), 'white')
    for k in range(3):
        i.line(1.6 + k * 2, 4 - k * 3, 5 + k * 2.4, 4.6 - k * 2.6, .8, 'white', z=(2, 7))
    i.poly(bolt(-5, -4, .62), 'yellow', z=(4, 7), neon=True)
    for k, (dx, dy, l) in enumerate(((0, 6, 10), (1.4, 3, 8), (2.6, 0, 6))):
        i.poly([(-12 + dx, dy - 1), (-12 + dx, dy + 2.4), (-12 + dx - l, dy + 6.4), (-12 + dx - l + 1.6, dy + 2)], 'white', z=(3 - k, 7 - k))


@model('lime')
def boost_luck(i):
    # a rainbow bottle with a star cork
    y = Y + 5
    ball = X ** 2 + y ** 2 + Z ** 2 < 132
    i.add(ball, 'white').tube(0, 0, 4.4, 5, 11, 'white').tube(0, 0, 5.6, 9.4, 11.6, 'cyan')
    for k, c in enumerate(('violet', 'blue', 'cyan', 'lime', 'yellow', 'orange', 'red')):
        i.paint(ball & (X ** 2 + Z ** 2 > -1) & (Y > -16 + k * 2.4) & (Y <= -13.6 + k * 2.4), c, True)
    i.front(i.m_line(-7.4, -2, -5, 1.6, 1), 'white', True)
    for sx, sy in ((-1, 1), (1, 1), (-1, -1), (1, -1)):
        i.disc(sx * 2.7, -6 + sy * 2.7, 2.7, 'green', z=(9, 13))
    i.front(i.m_disc(0, -6, 1.2), 'yellow', True).poly(i.star(0, 14.6, 4.4), 'yellow', z=(-2, 2), neon=True)


def clover(i, cx, cy, size, z, color):
    # four hearts, tips to the middle, so the notches and the gaps between them stay open
    for k in range(4):
        c, n = math.cos(k * math.pi / 2), math.sin(k * math.pi / 2)
        at = lambda out, side: (cx + size * (out * c - side * n), cy + size * (out * n + side * c))
        for side in (-1, 1):
            i.disc(*at(.72, side * .3), size * .3, color, z=z)
        i.poly([at(.08, 0), at(.62, -.56), at(.62, .56)], color, z=z)


@model('lime')
def lucky_potion(i):
    # a round flask of green brew with a big four-leaf clover on its label, and a clover growing out of the cork
    y = Y + 6
    ball = X ** 2 + y ** 2 + Z ** 2 < 156
    i.add(ball, 'white').tube(0, 0, 4.2, 4, 9, 'white').tube(0, 0, 5.4, 6.6, 8.8, 'orange')
    i.paint(ball & (Y <= 1 + .9 * np.sin(X * .7)), 'lime', True)
    i.disc(0, -6, 9.6, 'white', z=(8, 12.6))
    clover(i, 0, -6, 7.7, (12, 14.6), 'green')
    i.disc(0, -6, 1.2, 'yellow', z=(12, 15.6))
    clover(i, 0, 14, 5.4, (-1.6, 1.6), 'green')
    i.disc(0, 14, 1, 'yellow', z=(-1.6, 2.6))
    for x, by in ((-15, 8), (14.6, 7), (15, -15)):
        i.poly(i.star(x, by, 2.6, .4, 4), 'yellow', z=(-1, 1), neon=True)


@model('pink')
def boost_party(i):
    # a mirror ball in party shades
    i.ell(0, -2, 0, 13.6, color='violet')
    u, w = np.floor(np.arctan2(X, Z) * 5.2), np.floor((Y + 40) / 3)
    for k, c in enumerate(('pink', 'cyan', 'yellow', 'white', 'lime')):
        i.paint((u * 2 + w * 3) % 5 == k, c, k == 0)
    i.tube(0, 0, 3, 11, 13.4, 'steel').tube(0, 0, .9, 13, 18, 'steel')
    for s in (-1, 1):
        i.add(i.m_poly(i.star(s * 5.6, 0, 6.4)) & (Z > 9) & (Z < 14), 'ink').front(i.m_poly(i.star(s * 5.6, 0, 4)) & (Z > 12), 'orange', True)
    i.box(-2, -.6, 2, 1, 'ink', z=(11, 14)).front((abs(X) < 4) & (Y < -6) & (Y > -8.4 - .2 * (16 - X ** 2)), 'ink', depth=2)
    for x, y in ((-15, 11), (15.4, 10), (-15.6, -13), (15, -14)):
        i.poly(i.star(x, y, 2.6, .4, 4), 'yellow', z=(-1, 1), neon=True)


# ---------------------------------------------------------------- stars of the wide pictures
@model('pink')
def arcade_cabinet(i):
    side = [(-9, -18), (9, -18), (9, -6), (6, -3), (5, 8), (9, 11), (9, 17), (-9, 17)]
    prof = np.zeros_like(X, bool)
    n = len(side)
    for k in range(n):
        (z1, y1), (z2, y2) = side[k], side[(k + 1) % n]
        if y1 != y2:
            prof ^= (Y > min(y1, y2)) & (Y <= max(y1, y2)) & (Z < (Y - y1) * (z2 - z1) / (y2 - y1) + z1)
    i.add(prof & (abs(X) < 11), 'violet').paint(prof & (abs(X) > 9.6), 'pink')
    i.front((abs(X) < 8.6) & (Y > 11.6) & (Y < 16.4), 'yellow', True).art(['#.#.#.#.#.#', '.#.#.#.#.#.'], {'#': 'red'}, -6, 15, True)
    i.front((abs(X) < 8) & (Y > -1.4) & (Y < 8), 'ink').art(['##.....##', '##.....##', '.........', '#.......#', '##.....##', '.#######.'], {'#': 'lime'}, -5, 6, True)
    i.tube(-4, 7, 1, -5, -1, 'steel').ell(-4, 0, 7, 2, color='red', neon=True)
    for k, c in enumerate(('cyan', 'yellow', 'lime')):
        i.tube(1.4 + k * 3, 7, 1.2, -5, -3, c, neon=True)
    i.front((abs(X) < 6) & (Y > -15) & (Y < -8), 'purple').front((abs(abs(X) - 2.6) < .8) & (Y > -13) & (Y < -10), 'orange', True)


@model('orange')
def boombox(i):
    i.rbox(-17, -11, 17, 8, 2.4, 'red', z=(-5, 5)).rbox(-13, 8, 13, 15, 2, 'steel', z=(-2, 2)).rbox(-10.4, 6, 10.4, 12.4, 1, None, z=(-2, 2))
    i.rbox(-12, 5, 12, 8.6, .5, 'red', z=(-5, 5))
    for s in (-1, 1):
        i.disc(s * 10.4, -2.6, 6.2, 'ink', z=(4, 7)).disc(s * 10.4, -2.6, 4.4, None, z=(6, 8)).front(i.m_disc(s * 10.4, -2.6, 4.4), 'orange', True).front(i.m_disc(s * 10.4, -2.6, 1.8), 'yellow', True)
    i.front((abs(X) < 3.4) & (Y > -8.6) & (Y < 0), 'ink').front((abs(X) < 2) & (abs(Y + 4.4) < 2.4), 'cyan', True)
    for k, h in enumerate((2, 4, 3, 5, 2.4, 3.6)):
        i.front((X > -3.6 + k * 1.2) & (X < -2.6 + k * 1.2) & (Y > 1.4) & (Y < 1.4 + h), ('lime', 'yellow')[k % 2], True)
    for k in range(4):
        i.tube(-9 + k * 2.4, 2, .9, 8, 9.6, 'yellow')
    for s in (-1, 1):
        i.box(s * 13 - 2, -13, s * 13 + 2, -11, 'ink', z=(-3, 3))


@model('cyan')
def gadget_crate(i):
    i.box(-14, -17, 14, -1, 'brown', z=(-9, 9)).paint((Y < -1) & ((Y + 40) % 5.3 < .9), 'ink').box(-11, -4, 11, 0, None, z=(-6, 6))
    for s in (-1, 1):
        i.box(s * 12.6 - 1.7, -17.6, s * 12.6 + 1.7, -.4, 'orange', z=(-10, 10))
    i.box(-14.6, -3, 14.6, -.4, 'orange', z=(8, 10.4)).box(12, -3, 14.6, -.4, 'orange', z=(-10, 10))
    i.front(i.m_poly(bolt(0, -10, .62)), 'yellow', True, depth=2)
    for k in range(9):
        a, b = i.spin(k * 40, -6, 5)
        i.add((b > 7) & (b < 10) & (a > -2.4) & (a < (10 - b) * .9) & (abs(Z) < 1.1), 'white')
    i.disc(-6, 5, 7.6, 'steel', z=(-1.4, 1.4)).disc(-6, 5, 3.4, 'red', z=(-2, 3)).disc(-6, 5, 1.3, 'yellow', z=(-2, 4), neon=True)
    i.line(6, -4, 9, 6, 1.7, 'violet', z=(-2, 2)).disc(9, 6.6, 3, 'orange', z=(-3, 3)).ell(10.6, 12, 0, 5, color='blue', neon=True).front(i.m_disc(9, 14, 1), 'white', True, depth=2)
    i.poly(bolt(13, 13, .4), 'yellow', z=(5, 7), neon=True)


@model('lime')
def nuke_big(i):
    # the Mini Nuke, less mini, with a worried face
    a, b = i.spin(18)
    r = np.sqrt(a * a + Z * Z)
    i.add((r / 9.4) ** 2 + ((b - 1) / 13.6) ** 2 < 1, 'lime')
    i.paint((abs(b - 6.4) < 1.3), 'yellow').paint(abs(b + 5) < 1, 'green')
    for s in (-1, 1):
        i.add((a * s > 3) & (a * s < 10) & (b < -7) & (b > -16) & (abs(Z) < 1.6) & (a * s < 16 + b * .3), 'red')
    i.add((abs(a) < 1.6) & (b < -8) & (b > -16) & (Z > 2) & (Z < 9), 'red')
    f = Z > 0
    for s in (-1, 1):
        i.front(((a - s * 3.6) ** 2 + (b - 1) ** 2 < 6) & f, 'white').front(((a - s * 3.2) ** 2 + (b - .6) ** 2 < 1.7) & f, 'ink')
    i.front((abs(a) < 2.4) & (abs(b + 2.6) < .9) & f, 'ink').front((abs(a) < 1.7) & (abs(b + 2.4) < .5) & f, 'white')


@model('orange')
def blast(i):
    # a mushroom cloud made of candy floss
    for x, y, z, r, c in ((0, 9, 0, 9, 'yellow'), (-8, 7, 0, 7, 'orange'), (8, 7, 0, 7, 'orange'), (-4, 12, 3, 6, 'pink'), (5, 12, 2, 6, 'pink'), (0, 4, 5, 6, 'yellow'), (-13, 5, 2, 4.4, 'pink'), (13, 5, 1, 4.4, 'pink')):
        i.ell(x, y, z, r, r * .82, r, c, c == 'yellow')
    i.tube(0, 0, 6.4, -14, 3, 'orange', r2=4.6, neon=True).tube(0, 0, 9, -5, -2.4, 'yellow', r2=7, neon=True)
    for x, z, r in ((-9, 2, 5.4), (9, 1, 5.4), (0, 6, 6), (-15, 0, 3.4), (15, 0, 3.4)):
        i.ell(x, -14, z, r, r * .7, r, 'red' if abs(x) < 10 else 'orange')


@model('yellow')
def golden_claw_machine(i):
    i.rbox(-12, -18, 12, -7, 2, 'gold', z=(-10, 10)).rbox(-13, 11, 13, 17, 2, 'gold', z=(-11, 11)).front((abs(X) < 10) & (abs(Y - 14) < 1.7), 'pink', True).front((abs(Y - 14) < .9) & ((X + 40) % 4 < 2) & (abs(X) < 10), 'white', True)
    i.box(-11, -7, 11, 11, 'purple', z=(-9, -7))
    for sx in (-1, 1):
        for sz in (-1, 1):
            i.box(sx * 11 - 1.2, -7, sx * 11 + 1.2, 11, 'yellow', z=(sz * 9 - 1.2, sz * 9 + 1.2))
    i.tube(0, 0, .9, 6, 11, 'steel').ell(0, 5.4, 0, 3.4, 2.4, 3.4, 'cyan')
    for t in (-1, 1):
        i.line(t * 2.6, 4, t * 5.6, 0, 1, 'white', z=(-1, 1)).line(t * 5.6, 0, t * 3.4, -3.4, 1, 'white', z=(-1, 1))
    heap(i, 0, 0, 10, 8, -8, 6, 4)
    i.crystal(-6, -5, 7, 2.6, 'cyan', cz=4, neon=True).crystal(6, -5, 6, 2.4, 'pink', cz=5, neon=True)
    i.front((X > -9) & (X < -1) & (Y > -16) & (Y < -10), 'ink').tube(6, 11, 1, -9, -5, 'steel').ell(6, -4, 11, 1.9, color='red', neon=True).front((X > 3) & (X < 9) & (abs(Y + 13) < 1.2), 'cyan', True)


@model('pink')
def gift_box(i):
    i.box(-13, -18, 13, -3, 'pink', z=(-10, 10)).box(-10.6, -6, 10.6, -2, None, z=(-8, 8)).add((abs(X) < 10.6) & (abs(Z) < 8) & (Y > -7) & (Y < -4), 'yellow', True)
    i.paint((abs(X) < 2.4) & (Y < -3), 'yellow').paint((abs(Z) < 2.4) & (Y < -3) & (X > 11), 'yellow')
    # the lid has popped off, bow and all
    a, b = i.spin(-16, 0, 6)
    i.add((abs(a) < 14) & (abs(b) < 2.4) & (abs(Z) < 11), 'purple').add((abs(a) < 2.4) & (abs(b) < 2.6) & (abs(Z) < 11.6), 'yellow').add((abs(a) < 14.6) & (abs(b) < 2.6) & (abs(Z) < 2.4), 'yellow')
    for s in (-1, 1):
        w = ((a - s * 5) / 5) ** 2 + ((b - 6) / 3.6) ** 2
        i.add((w < 1) & (w > .16) & (abs(Z) < 2.4), 'yellow')
    i.add((a ** 2 + (b - 4) ** 2 + Z ** 2 < 6), 'orange')
    for x, y, z, r, c in ((-11, 1, 6, 1.2, 'cyan'), (12, 0, 6, 1.2, 'lime'), (14.6, 9, 0, 1.4, 'orange'), (-15, 13, 0, 1.4, 'white')):
        i.add((abs(X - x) < r) & (abs(Y - y) < r) & (abs(Z - z) < r), c, True)


@model('orange')
def toaster(i):
    # coins, golden brown
    for x in (-6, 6):
        coin_mark(i, x, 8.6, 6.4, (-2, 1))
    i.rbox(-15, -14, 15, 3, 5, 'cyan', z=(-8, 8)).front((abs(X) < 12.6) & (abs(Y + 11) < .8), 'white')
    i.eyes(0, -3.4, 4.4, 3).front((abs(X) < 2.4) & (abs(Y + 7) < .6), 'ink')
    cheeks(i, 0, -6.6, 7.4)
    i.box(14.6, -6, 17.6, -3, 'red', z=(-2, 2), neon=True)
    for s in (-1, 1):
        i.box(s * 11 - 2, -16.4, s * 11 + 2, -14, 'ink', z=(-6, 6))
        i.line(s * 13, 6, s * 15, 10, .9, 'yellow', z=(-1, 1), neon=True).line(s * 14.6, 3.4, s * 17, 5, .9, 'yellow', z=(-1, 1), neon=True)


@model('red')
def cannon(i):
    a, b = i.spin(-56, -3, -5)
    r = np.sqrt(a * a + Z * Z)
    i.add((r < 6.4 + np.clip(b, 0, 16) * .06) & (b > -8) & (b < 16), 'ink').add((r < 8.4) & (b > 12.6) & (b < 16.4), 'yellow').add((r < 7.4) & (b > 0) & (b < 2.4), 'yellow').ell(-10, -9, 0, 6, color='ink')
    i.add((r < 5) & (b > 15) & (b < 18), 'orange', True)
    i.disc(-3, -10, 7.4, 'pink', z=(6, 9)).disc(-3, -10, 4.6, 'purple', z=(8, 10)).disc(-3, -10, 1.8, 'yellow', z=(8, 12), neon=True)
    for k in range(6):
        i.front(i.m_line(-3, -10, -3 + 6 * math.sin(k * math.pi / 3), -10 + 6 * math.cos(k * math.pi / 3), .7) & (Z > 7), 'pink')
    i.disc(-3, -10, 7.4, 'pink', z=(-9, -6)).line(-12, -4, -15, 1, 1, 'cream', z=(-1, 1)).poly(i.star(-15.4, 4, 3.6, .4, 5), 'yellow', z=(-1, 2), neon=True)


@model('yellow')
def coin_popcorn(i):
    # movie popcorn made of coins
    r = 8 + (Y + 17) * .14
    i.add((abs(X) < r) & (abs(Z) < r) & (Y > -17) & (Y < 3), 'violet').paint((Y < 3) & (((X + 41) // 3) % 2 == 0) & (Z > 4), 'yellow')
    heap(i, 0, 0, 11, 10, 2, 10, 21)
    i.rbox(-8, -12, 8, -4, 1.4, 'red', z=(8, 12)).art(['#.#.###', '#.#...#', '.#..###', '#.#.#..', '#.#.###'], {'#': 'white'}, -4, -5, True)


@model('red')
def alarm_clock(i):
    i.disc(0, -2, 13, 'red', z=(-5, 5)).disc(0, -2, 10.4, None, z=(4, 6)).front(i.m_disc(0, -2, 10.4), 'white')
    for k in range(12):
        a = k * math.pi / 6
        i.front(i.m_disc(8.4 * math.sin(a), -2 + 8.4 * math.cos(a), 1.2 if k % 3 == 0 else .7), 'ink')
    i.line(0, -2, 0, 4.6, 1, 'ink', z=(4, 6)).line(0, -2, 4.6, -4, 1, 'red', z=(4, 6), neon=True).disc(0, -2, 1.6, 'orange', z=(4, 7))
    for s in (-1, 1):
        i.ell(s * 9, 11, 0, 5, 4, 5, 'yellow').line(s * 7, -13, s * 10, -17, 1.6, 'steel', z=(-2, 2))
        i.line(s * 15.4, 13, s * 17.6, 15, .8, 'yellow', z=(-1, 1), neon=True).line(s * 16, 9, s * 18, 9.4, .8, 'yellow', z=(-1, 1), neon=True)
    i.tube(0, 0, 1, 11, 14, 'steel').box(-3, 13, 3, 16, 'orange', z=(-2, 2))


@model('red')
def burger(i):
    # a power burger: pepper patty, extra bolts
    dome = ((X / 14) ** 2 + ((Y - 1) / 11) ** 2 + (Z / 12) ** 2 < 1)
    rr = (X / 14) ** 2 + (Z / 12) ** 2
    i.add(dome & (Y > 1), 'orange').add((rr < 1) & (Y > -15) & (Y < -9), 'orange').add((rr < 1.05) & (Y > -9) & (Y < -5), 'red')
    i.add((rr < 1.16 + .12 * np.sin(np.arctan2(Z, X) * 9)) & (Y > -5) & (Y < -3), 'lime').add((rr < 1.02) & (Y > -3) & (Y < -1), 'yellow', True).add((rr < 1) & (Y > -1) & (Y < 1.4), 'brown')
    for x, y in ((-7, 7), (-1, 10), (6, 8), (3, 5.4), (-4, 4), (9, 4)):
        i.front(i.m_disc(x, y, 1) & (Y > 2), 'cream')
    i.tube(0, 0, .8, 11, 17.6, 'white').poly([(0, 18), (0, 13), (8, 15.6)], 'pink', z=(-1, 1), neon=True)


@model('pink')
def speaker(i):
    i.rbox(-9, -17, 9, 17, 2, 'ink', z=(-7, 7)).front((abs(X) > 7) | (abs(Y) > 15), 'violet')
    i.disc(0, -6, 7.4, 'pink', z=(6, 9), neon=True).disc(0, -6, 5.4, 'purple', z=(6, 9)).disc(0, -6, 2.4, 'yellow', z=(6, 11), neon=True)
    i.disc(0, 8, 5, 'cyan', z=(6, 9), neon=True).disc(0, 8, 3.2, 'blue', z=(6, 9)).disc(0, 8, 1.3, 'white', z=(6, 10), neon=True)


@model('cyan')
def plus_badge(i):
    # the member price badge: a price tag with a plus
    i.poly([(-12, 15), (12, 15), (15, 12), (15, -8), (0, -18), (-15, -8), (-15, 12)], 'cyan', z=(-3, 3)).poly([(-10, 12.6), (10, 12.6), (12.4, 10), (12.4, -7), (0, -15), (-12.4, -7), (-12.4, 10)], 'blue', z=(2, 4))
    i.box(-2.6, -8, 2.6, 9, 'white', z=(3, 6), neon=True).box(-8.6, -2, 8.6, 3, 'white', z=(3, 6), neon=True)
    i.disc(0, 11, 1.8, 'ink', z=(2, 5))


@model('orange')
def fire(i):
    flames(i, 0, -16, 16, 32, (-4, 2))


# ---------------------------------------------------------------- used once, looks, the smallest pack
@model('orange')
def frenzy_now(i):
    # a furious hammer; deals.py sets it on fire
    a, b = i.spin(-24, 0, 0)
    i.add((abs(a) < 2.1) & (b > -18) & (b < 5) & (abs(Z) < 2.1), 'yellow').paint((abs(a) < 2.1) & (b < -13), 'violet')
    i.add((abs(a) < 11) & (b > 3) & (b < 14) & (abs(Z) < 5.4), 'red').add((abs(a) > 8.4) & (abs(a) < 13) & (b > 2) & (b < 15) & (abs(Z) < 6.2), 'white')
    for s in (-1, 1):
        i.front((abs(a - s * 3.4) < 1.5) & (abs(b - 8.8) < 2), 'white').front((abs(a - s * 3.1) < .8) & (abs(b - 8.4) < 1.2), 'ink')
        i.front((abs(a - s * 3.4) < 2.2) & (abs(b - 11.4 - abs(a) * .28 + .9) < .7), 'ink')
    i.front((abs(a) < 2.6) & (abs(b - 5.2) < .7), 'ink')
    i.poly(bolt(13.6, -6, .62), 'cyan', z=(1, 4), neon=True).poly(bolt(-13.4, -11, .5), 'cyan', z=(1, 4), neon=True)


@model('pink')
def confetti_smash(i):
    # a party popper going off
    a, b = i.spin(38, -5, -7)
    wide = 3.2 + (b + 11) * .36
    r = np.sqrt(a * a + Z * Z)
    i.add((r < wide) & (b > -11) & (b < 8), 'violet').paint((r < wide) & (np.floor((b + 12) / 3.4) % 2 == 0), 'pink')
    i.add((r < 11.4) & (r > 7.6) & (b > 7) & (b < 10), 'yellow').add((r < 7.8) & (b > 7) & (b < 8.6), 'orange', True)
    palette = ('yellow', 'cyan', 'lime', 'pink', 'orange', 'white', 'red')
    rng = np.random.default_rng(11)
    for n in range(26):
        t, d = math.radians(38 + rng.uniform(-46, 46)), rng.uniform(12, 25)
        x, y, z, s = -5 + d * math.sin(t), -7 + d * math.cos(t), rng.uniform(-6, 7), rng.uniform(.9, 1.7)
        if abs(x) < 16.5 and y < 16.5:
            i.add((abs(X - x) < s) & (abs(Y - y) < s) & (abs(Z - z) < s), palette[n % 7], n % 2 == 0)
    i.poly(i.star(12.4, 3.4, 4.2), 'yellow', z=(5, 8), neon=True).poly(i.star(1, 14, 3.6), 'cyan', z=(5, 8), neon=True)


@model('cyan')
def rainbow_claw(i):
    # one claw, every color, hugging a star
    bands = ('red', 'orange', 'yellow', 'lime', 'cyan', 'violet')
    i.rbox(-9, 14, 9, 18, 1.4, 'violet', z=(-4, 4)).front((abs(Y - 16) < .7) & ((X + 40) % 4 < 2), 'yellow', True).tube(0, 0, 1.2, 10, 14, 'steel')
    dome = (X / 9) ** 2 + ((Y - 6) / 6) ** 2 + (Z / 8) ** 2 < 1
    i.add(dome, 'white')
    for n, c in enumerate(bands):
        i.paint(dome & (Y > 11 - (n + 1) * 1.9) & (Y <= 11 - n * 1.9), c, True)
    i.eyes(0, 6, 3, 2)
    for s in (-1, 1):
        path = [(s * 7, 2.6), (s * 12, -1), (s * 14.4, -5), (s * 13.4, -9.4), (s * 10, -13), (s * 5.4, -15)]
        for n in range(5):
            i.line(*path[n], *path[n + 1], 1.9, bands[n], z=(-2.4, 2.4), neon=True)
        i.ell(s * 5, -15, 0, 2.2, color='white')
    i.poly(i.star(0, -7.6, 7), 'yellow', z=(-3, 3), neon=True).eyes(0, -7, 2, 2)
    smile(i, 0, -9.6, 1.4)


@model('yellow')
def coins_0(i):
    # a big glove, palm up, with a few coins on it
    i.rbox(-12, -10, 11, -3, 3, 'white', z=(-8, 9)).rbox(-9, -18, 5, -9, 2, 'pink', z=(-6, 6)).paint((Y < -10) & (abs(Y + 12) < 1), 'yellow')
    for k in range(4):
        i.rbox(9, -7, 16.6, -2.4, 2, 'white', z=(-8 + k * 4.4, -4.4 + k * 4.4))
    i.rbox(-15, -6, -9, 5, 2.6, 'white', z=(1, 7))
    flat_coins(i, [(-3, -3, 0, 6), (5, -3, 3, 5.4), (-2, -1, 1, 5.6), (4, -1, -2, 5), (0, 1, 1, 5.4)])
    coin_mark(i, 1, 10, 6.4, (0, 3))
    i.poly(i.star(12.6, 9, 3, .4, 4), 'white', z=(1, 3), neon=True).poly(i.star(-9.6, 14, 2.6, .4, 4), 'white', z=(1, 3), neon=True)


@model('violet')
def roll_anywhere(i):
    # a golden die with wings: a roll that comes to you
    for s in (-1, 1):
        for n, (up, out, c) in enumerate(((10, 17.5, 'white'), (4.5, 16.5, 'white'), (-1, 14.5, 'cyan'))):
            i.line(s * 6, -1 - n * 2.6, s * out, up - n * .6, 2.6 - n * .3, c, z=(-4 + n, -1 + n), neon=c != 'white')
            i.ell(s * out, up - n * .6, -2.5 + n, 2.6 - n * .3, color=c)
    a, b = i.spin(-14, 0, -2)
    die = (abs(a) < 9.4) & (abs(b) < 9.4) & (abs(Z) < 7) & ((np.maximum(abs(a) - 6.8, 0) ** 2 + np.maximum(abs(b) - 6.8, 0) ** 2) < 8)
    i.add(die, 'yellow')
    for px, py in ((-4.6, 4.6), (4.6, 4.6), (0, 0), (-4.6, -4.6), (4.6, -4.6)):
        i.front((a - px) ** 2 + (b - py) ** 2 < 4.4, 'purple')
    i.poly(i.star(-11, -13, 3.4), 'cyan', z=(3, 6), neon=True).poly(i.star(11.6, -12, 4.2), 'pink', z=(3, 6), neon=True)
    i.poly(i.star(2, 14.6, 3.6), 'white', z=(3, 6), neon=True)


@model('cyan')
def footprint(i):
    i.add((((X/7.5)**2 + ((Y-4.5)/11)**2) < 1) & (abs(Z) < 2.6), 'white')
    i.add((((X/6)**2 + ((Y+12)/5)**2) < 1) & (abs(Z) < 2.6), 'white')

@model('lime')
def sell_stand(i):
    # the game's own sell stand: a green bank counter under a marquee with a gold coin, on a walk-on pad
    for s in (-1, 1):
        i.tube(s*11.5, -4, 1.8, -8, 6, 'teal')
    i.rbox(-14, 4, 14, 9, 1.5, 'green', z=(-7, 3))
    i.box(-11.5, 5.6, 11.5, 7.4, 'white', z=(3, 5), neon=True)
    i.disc(0, 1, 8, 'steel', z=(-8, -5)).disc(0, 1, 5.4, 'white', z=(-5, -4)).disc(0, 1, 2, 'teal', z=(-4, -2))
    coin_mark(i, 0, 13, 6.2, (-4, 0))
    i.rbox(-13, -12, 13, -2, 1.5, 'green', z=(-7, 3)).rbox(-14, -3.4, 14, -.8, 1, 'yellow', z=(-7, 5))
    i.tube(0, 3, 16, -17.6, -14.6, 'lime').tube(0, 3, 12.4, -15.2, -14, 'yellow', neon=True)
    i.poly(bolt(0, -7.4, .95), 'yellow', z=(3, 6.5), neon=True)
