"""The claw machine's own art: grade medals, the three timing games, and a machine for each rarity."""
import math

import numpy as np

from icons import icon
from voxicon import X, Y, Z


def _medal(i, ring, face, ribbon, tails):
    for s in (-1, 1):
        i.poly([(s * 1, -3), (s * 7.4, -3), (s * 9, -11.6), (s * 5.6, -9.6), (s * 3.2, -11.8)], tails, z=(-3, -1))
        i.poly([(s * 2, -3), (s * 5, -3), (s * 6, -10), (s * 4.4, -9.4), (s * 3.4, -10.4)], ribbon, z=(-2, 0))
    # a scalloped edge, like a bottle cap
    a = np.arctan2(Y - 2.4, X)
    r = np.hypot(X, Y - 2.4)
    i.add((r < 8.8 + .8 * np.cos(a * 12)) & (Z > -2) & (Z < 2), ring)
    i.disc(0, 2.4, 6.9, None, z=(1, 2)).front(i.m_disc(0, 2.4, 6.9), face)


@icon('Claw', 'yellow', 'Mint grab')
def grade_mint(i):
    _medal(i, 'gold', 'orange', 'pink', 'purple')
    i.poly(i.star(0, 2, 6.4), 'white', z=(1, 3), neon=True)
    # crown
    i.poly([(-5, 9.6), (-6, 12), (-2.6, 11), (0, 12), (2.6, 11), (6, 12), (5, 9.6)], 'yellow', z=(-2, 3))


@icon('Claw', 'cyan', 'Clean grab')
def grade_clean(i):
    _medal(i, 'cyan', 'blue', 'white', 'cyan')
    i.add((i.m_line(-3.6, 2, -1, -.8, 1.3) | i.m_line(-1, -.8, 4, 5.4, 1.3)) & (Z > 1) & (Z < 3), 'white', True)


@icon('Claw', 'lime', 'Got it')
def grade_win(i):
    _medal(i, 'lime', 'green', 'yellow', 'orange')
    # the toy smile
    i.eyes(0, 4, 3, 2)
    i.front((np.hypot(X, Y - 2.4) < 5) & (np.hypot(X, Y - 2.4) > 3.2) & (Y < .6), 'white', True, depth=2)


@icon('Claw', 'yellow', 'Worth')
def worth(i):
    # a price tag sitting on coins
    for cx, cz, h in ((-6.4, 0, 3), (6.4, 0, 4)):
        for n in range(h):
            i.tube(cx, cz, 5, -11 + n * 2, -9 + n * 2, 'yellow' if n % 2 else 'gold')
    a, b = i.spin(20, 0, 2)
    i.add((abs(a) < 6.4) & (b > -8) & (b < 6 - np.maximum(0, abs(a) - 2)) & (Z > 1) & (Z < 5), 'lime')
    i.front((a ** 2 + (b - 4) ** 2 < 2.4), 'ink', depth=3)
    i.front(i.m_poly([(x * math.cos(.35) - y * math.sin(.35), x * math.sin(.35) + y * math.cos(.35) + 1) for x, y in i.star(0, -2.4, 4.6)]), 'white', True)


@icon('Claw', 'lime', 'Bonus forever')
def bonus(i):
    # an up arrow riding an endless loop
    for s in (-1, 1):
        d = np.hypot((X - s * 5.4) / 1.05, Y + 6)
        i.add((d < 5.4) & (d > 2.4) & (abs(Z) < 2), 'cyan' if s < 0 else 'violet')
    i.poly([(0, 12), (8, 4), (3.6, 4), (3.6, -5), (-3.6, -5), (-3.6, 4), (-8, 4)], 'lime', z=(0, 4))
    i.front((abs(X) < 1.2) & (Y > -4) & (Y < 7.5), 'white', True)


@icon('Claw', 'violet', 'Odds')
def odds(i):
    # a chart of slices with one pulled out
    a = np.degrees(np.arctan2(Y, X)) % 360
    r = np.hypot(X, Y)
    for lo, hi, c in ((90, 210, 'cyan'), (210, 300, 'pink'), (300, 360, 'yellow')):
        i.add((r < 10) & (a >= lo) & (a < hi) & (abs(Z) < 3), c)
    x, y = X - 1.8, Y - 1.8
    i.add((np.hypot(x, y) < 10) & (x > 0) & (y > 0) & (Z > -3) & (Z < 4), 'lime', True)


@icon('Claw', 'yellow', 'Ring game')
def grip_rings(i):
    i.disc(0, 0, 11.6, 'pink', z=(-2, 1), hole=9)
    i.disc(0, 0, 7.8, 'gold', z=(-2, 2), hole=5)
    i.disc(0, 0, 3.4, 'white', z=(-2, 3), neon=True)
    for k in range(4):  # arrows closing in
        t = math.pi / 4 + k * math.pi / 2
        c, s = math.cos(t), math.sin(t)
        i.poly([(c * 5.6, s * 5.6), (c * 10.4 - s * 2.6, s * 10.4 + c * 2.6), (c * 10.4 + s * 2.6, s * 10.4 - c * 2.6)], 'cyan', z=(1, 4), neon=True)


@icon('Claw', 'cyan', 'Circle game')
def grip_dots(i):
    spots = ((-7, -6, 'pink'), (0, 6.4, 'yellow'), (7, -5, 'lime'))
    for (x1, y1, _), (x2, y2, _) in zip(spots, spots[1:]):
        i.line(x1, y1, x2, y2, 1.1, 'white', z=(-1, 1), neon=True)
    digits = ('.#.|##.|.#.|.#.|###', '##.|..#|.#.|#..|###', '##.|..#|.#.|..#|##.')
    for (x, y, c), art in zip(spots, digits):
        i.disc(x, y, 5, c, z=(-3, 3)).art(art.split('|'), {'#': 'ink'}, round(x) - 2, round(y) + 3)


@icon('Claw', 'orange', 'Path game')
def grip_path(i):
    pts = [(-10 + k * .5, 6.4 * math.sin(k / 40 * 2 * math.pi * 1.15)) for k in range(41)]
    for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
        i.line(x1, y1, x2, y2, 2.4, 'violet', z=(-2, 1))
    for k, ((x1, y1), (x2, y2)) in enumerate(zip(pts, pts[1:])):
        i.front(i.m_line(x1, y1, x2, y2, 1), 'yellow' if k < 26 else 'grey', k < 26)
    x, y = pts[26]
    i.ell(x, y, 2, 4, color='red').front(i.m_disc(x - 1.2, y + 1.4, 1.1), 'white')
    x, y = pts[0]
    i.poly(i.star(x + .6, y, 4.4, .5, 6), 'orange', z=(0, 3), neon=True)


# the machine every shelf is played on, richer with each rarity
def _machine(i, main, trim, light, prize):
    i.rbox(-7.6, -11.6, 7.6, -4, 1, main, z=(-6, 6))
    i.box(-7, -4, 7, 6.4, 'ink', z=(-6, 4))
    for s in (-1, 1):
        i.box(min(s * 7.6, s * 6), -4, max(s * 7.6, s * 6), 6.4, trim, z=(-6, 6))
    i.rbox(-7.6, 6, 7.6, 10, 1, main, z=(-6, 6))
    i.front((Y > 7) & (Y < 9) & (abs(X) < 6) & ((np.floor(X) % 3) != 0), light, True)
    # claw and prizes
    i.box(-.6, 3.4, .6, 6.4, 'steel', z=(2, 4)).box(-2.4, 2.4, 2.4, 3.6, 'white', z=(1, 5))
    for s in (-1, 1):
        i.add((i.m_line(s * 2.2, 2.4, s * 3, .6, .7) | i.m_line(s * 3, .6, s * 1.8, -1, .7)) & (Z > 2) & (Z < 4), 'white')
    for x, h, c in ((-4, 2.4, light), (0, 3.2, prize), (4, 2, trim)):
        i.rbox(x - 1.8, -4, x + 1.8, -4 + h, .6, c, z=(0, 5))
    i.front((abs(X) < .9) & (Y > -2.4) & (Y < -1.4) & (abs(X) > .3), 'ink')
    # joystick, button, hatch
    i.box(-7.6, -5.4, 7.6, -4, trim, z=(-6, 8)).ell(-3.6, -2.8, 7, 1.5, color='red').disc(3, -4.8, 1, light, z=(6, 9), neon=True)
    i.rbox(-3.4, -10.6, 3.4, -7, .8, 'ink', z=(4, 7))


@icon('Claw', 'steel', 'Common machine')
def claw_common(i):
    _machine(i, 'steel', 'grey', 'white', 'orange')


@icon('Claw', 'green', 'Uncommon machine')
def claw_uncommon(i):
    _machine(i, 'green', 'lime', 'yellow', 'pink')
    for s in (-1, 1):
        i.add((((X - s * 3) / 3) ** 2 + ((Y - 10.6) / 1.4) ** 2 < 1) & (abs(Z) < 3), 'lime')


@icon('Claw', 'blue', 'Rare machine')
def claw_rare(i):
    _machine(i, 'blue', 'cyan', 'white', 'yellow')
    i.crystal(0, 9.6, 2.6, 2.6, 'cyan', neon=True)
    for s in (-1, 1):
        i.crystal(s * 5, 9.6, 2, 1.8, 'cyan')


@icon('Claw', 'purple', 'Epic machine')
def claw_epic(i):
    _machine(i, 'purple', 'violet', 'pink', 'lime')
    i.poly([(1, 12), (-3, 9.6), (-.4, 9.6), (-1.6, 7), (3, 10), (.6, 10)], 'yellow', z=(5, 8), neon=True)
    for s in (-1, 1):
        i.poly([(s * 7.6, 6), (s * 10.6, 11), (s * 5, 10)], 'pink', z=(-2, 2))


@icon('Claw', 'yellow', 'Legendary machine')
def claw_legendary(i):
    _machine(i, 'gold', 'orange', 'white', 'red')
    i.poly([(-6, 9.6), (-7, 12), (-3.4, 10.8), (0, 12), (3.4, 10.8), (7, 12), (6, 9.6)], 'yellow', z=(-4, 4))
    i.disc(0, 8, 1.6, 'red', z=(5, 8), neon=True)


@icon('Claw', 'pink', 'Mythic machine')
def claw_mythic(i):
    _machine(i, 'pink', 'purple', 'white', 'cyan')
    for s in (-1, 1):  # horns
        i.add((i.m_line(s * 5, 9, s * 8.4, 9.6, 1.4) | i.m_line(s * 8.4, 9.6, s * 9.4, 12, 1)) & (abs(Z) < 2), 'violet')
    i.add((((abs(X) - 1.4) ** 2 + (Y - 9) ** 2 < 2.6) | ((abs(X) < 2.6 - (9 - Y)) & (Y < 9) & (Y > 6))) & (Z > 5) & (Z < 8), 'white', True)


@icon('Claw', 'cyan', 'Divine machine')
def claw_divine(i):
    _machine(i, 'white', 'cyan', 'yellow', 'violet')
    for s in (-1, 1):  # wings
        for k in range(3):
            i.add(i.m_line(s * 7, 1 + k * 2, s * (11.4 - k * .8), 3.6 + k * 2.6, 1.3) & (abs(Z + 2) < 1.6), 'white' if k % 2 == 0 else 'cyan')
    r = np.hypot(X / 1.0, Z / .8)
    i.add((r < 5) & (r > 3.2) & (Y > 10.6) & (Y < 12), 'yellow', True)
