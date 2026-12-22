"""Toy trait and size icons: trait_<id> and size_<id>, ids from src/shared/Traits.luau."""
import math

import numpy as np

from icons import icon
from voxicon import X, Y, Z


@icon('Traits', 'lime', 'Poisonous')
def trait_poisonous(i):
    i.ell(0, -4, 0, 8.6, 7.6, 7, 'lime').tube(0, 0, 3, 2, 6, 'green').tube(0, 0, 4, 5, 7, 'steel')
    for x, y, r in ((-3, 9, 1.8), (2.6, 10, 1.4), (6, 6.4, 1.7)):
        i.ell(x, y, 0, r, color='lime', neon=True)
    skull = i.m_disc(0, -2.6, 4.4) | ((abs(X) < 2.6) & (Y > -9) & (Y < -4))
    i.front(skull, 'white', depth=3)
    i.front((abs(abs(X) - 2) < 1.1) & (abs(Y + 3) < 1.1), 'ink', depth=3).front((Y < -7) & (Y > -9) & (abs(abs(X) - 1) < .6), 'ink', depth=3)


@icon('Traits', 'green', 'Zombified')
def trait_zombified(i):
    # a hand reaching out of the ground
    i.ell(0, -10, 0, 10, 3, 6, 'brown').rbox(-3.4, -10, 3.4, -3, 1, 'green').rbox(-6, -4, 6, 4, 1.5, 'green')
    for x, top in ((-4.8, 9), (-1.6, 11.6), (1.6, 10.6), (4.8, 7)):
        i.rbox(x - 1.4, 2, x + 1.4, top, 1, 'green', z=(-2, 2))
        i.front((abs(X - x) < 1) & (Y < top) & (Y > top - 2), 'cream')
    i.line(6, -2, 9.6, 3, 1.6, 'green', z=(-2, 2))
    i.front(i.m_disc(-2, 0, 1.9), 'purple').front(i.m_line(1, -2, 4, 1, .7), 'lime', True).front((abs(Y + 6) < 1) & (X > 0), 'cream')


@icon('Traits', 'cyan', 'Frozen')
def trait_frozen(i):
    # snowflake
    for k in range(6):
        a, b = i.spin(k * 60)
        i.add((abs(a) < 1.3) & (b > 0) & (b < 11.6) & (abs(Z) < 2), 'cyan')
        i.add((abs(abs(a) - (b - 5.4)) < 1.3) & (b > 5) & (b < 9.4) & (abs(Z) < 2), 'cyan')
    i.poly(i.star(0, 0, 4.6, .87, 6), 'white', z=(-3, 3), neon=True)


@icon('Traits', 'pink', 'Candied')
def trait_candied(i):
    # wrapped swirl candy
    for s in (-1, 1):
        i.poly([(s * 5, 0), (s * 11.8, 6), (s * 10, 0), (s * 11.8, -6)], 'pink', z=(-2, 2))
        i.front((abs(X - s * 9) < .8), 'white')
    i.ell(0, 0, 0, 7.4, color='white')
    a = (np.arctan2(Y, X) / math.pi * 2 + np.hypot(X, Y) * .16) % 1 < .5
    i.paint(a & (X ** 2 + Y ** 2 < 56), 'pink')


@icon('Traits', 'orange', 'Fiery')
def trait_fiery(i):
    i.poly([(0, 12), (4, 6), (5, 8), (9, 1), (8.4, -6), (4, -11), (-4, -11), (-8.4, -6), (-8.6, 0), (-6, 5), (-4, 2)], 'red')
    i.poly([(1, 6), (5, -1), (5, -6), (2.6, -10), (-2.6, -10), (-5, -6), (-4.6, -1), (-2, 1)], 'orange', z=(-3, 4), neon=True)
    i.poly([(0, 0), (2.6, -5), (1.6, -9), (-1.6, -9), (-2.6, -5)], 'yellow', z=(-3, 5), neon=True)


@icon('Traits', 'yellow', 'Electric')
def trait_electric(i):
    i.poly([(4, 12), (-7, -1.4), (-1, -1.4), (-4, -12), (7.4, 2), (1.4, 2), (7, 12)], 'yellow', neon=True)
    i.front(i.m_line(3, 9, -3, 1.6, .8), 'white', True)


@icon('Traits', 'violet', 'Shadow')
def trait_shadow(i):
    # a wisp with glowing eyes
    i.ell(0, 1, 0, 8, 8, 5, 'ink').poly([(-8, 1), (8, 1), (8.4, -10), (4.6, -6), (1.6, -11.4), (-2, -6.4), (-5, -11), (-8.4, -5)], 'ink')
    i.poly([(2, 8), (7, 12), (5.6, 5)], 'ink').paint(Y < -4, 'violet')
    for s in (-1, 1):
        i.front(i.m_poly([(s * 1.4, .4), (s * 5.6, 3.6), (s * 5.4, 0), (s * 3, -1.4)]), 'pink', True, depth=3)


@icon('Traits', 'gold', 'Golden')
def trait_golden(i):
    # two gold bars and a third on top
    for x, y in ((-6, -9), (6, -9), (0, -1)):
        for k in range(7):
            g = k * .35
            i.add((abs(X - x) < 5.8 - g) & (abs(Z) < 6 - g) & (Y > y + k) & (Y < y + k + 1), 'gold')
        i.front((abs(X - x) < 3) & (Y > y + 2) & (Y < y + 5), 'yellow')
    i.box(6, 9, 11, 10, 'white', z=(0, 2), neon=True).box(8, 7, 9, 12, 'white', z=(0, 2), neon=True)


@icon('Traits', 'green', 'Emerald')
def trait_emerald(i):
    # tall step cut
    for g, z in ((0, 2), (2, 3), (4, 4)):
        i.poly([(-5 + g * .4, 11.4 - g), (5 - g * .4, 11.4 - g), (9 - g, 7.4 - g * .5), (9 - g, -7.4 + g * .5), (5 - g * .4, -11.4 + g), (-5 + g * .4, -11.4 + g),
                (-9 + g, -7.4 + g * .5), (-9 + g, 7.4 - g * .5)], ('green', 'lime', 'green')[g // 2], z=(-z, z))
    i.front(i.m_line(-2.6, 1, 1, 4.6, .8), 'white', True)


@icon('Traits', 'white', 'Diamond')
def trait_diamond(i):
    # pale brilliant cut from the side, with sparkles
    for z, g in ((2, 0), (3, 1.2), (4, 2.4)):
        i.poly([(-6 + g, 7 - g), (6 - g, 7 - g), (10.6 - g, 2), (0, -11 + g * 1.6), (-10.6 + g, 2)], 'white', z=(-z, z))
    i.front((Y < 2) & (abs(X) < (Y + 11) * .3), 'cyan', depth=3).front((Y > 2) & (abs(abs(X) - 5) < 1.6), 'cyan', depth=3)
    i.front((Y > 1) & (Y < 2), 'blue', depth=2)
    for x, y, r in ((9, 9, 2), (-9.4, 9.4, 1.4)):
        i.box(x - r, y - .6, x + r, y + .6, 'cyan', z=(0, 2), neon=True).box(x - .6, y - r, x + .6, y + r, 'cyan', z=(0, 2), neon=True)


@icon('Traits', 'pink', 'Rainbow')
def trait_rainbow(i):
    # a cube in every color, so it is not mistaken for the rainbow menu icon
    i.box(-8, -9, 8, 7, 'red', z=(-7, 7))
    for k, c in enumerate(('red', 'orange', 'yellow', 'lime', 'cyan', 'violet')):
        d = X - Y - Z * .3 + 17.1
        i.paint(d >= k * 5.7, c, True)
    i.eyes(0, 0, 3.4, 2.4).front((abs(X) < 1.6) & (abs(Y + 4) < .6), 'ink')


@icon('Traits', 'violet', 'Galaxy')
def trait_galaxy(i):
    r = np.hypot(X, Y)
    arm = (np.arctan2(Y, X) / math.pi + r * .13) % 1
    i.disc(0, 0, 11, 'ink', z=(-2, 2)).front((arm < .45), 'violet', True).front((arm < .2), 'pink', True).front(r < 3, 'white', True)
    i.ell(0, 0, 1, 3, 3, 4, 'white', True)
    for x, y in ((-7, 5), (6, -6), (5, 7), (-4, -8)):
        i.box(x - 1, y - 1, x + 1, y + 1, 'yellow', z=(1, 3), neon=True)


def _toy(i, s, cy=0):
    """The same toy block at half width s."""
    i.rbox(-s, cy - s, s, cy + s, s * .2, 'cyan', z=(-s * .7, s * .7))
    if s > 3:
        i.eyes(0, cy + s * .1, s * .42, max(1.4, s * .3)).front((abs(X) < s * .25) & (abs(Y - cy + s * .45) < max(.6, s * .08)), 'ink')
    else:
        i.front((abs(abs(X) - 1.5) < .6) & (abs(Y - cy) < 1.1), 'ink')


def _arrow(i, deg, tip, back, w, color):
    """Arrow along direction deg (0 is up); tip and back are distances from the middle."""
    t = math.radians(deg)
    s = 1 if tip > back else -1
    neck = tip - s * w
    shape = [(0, tip), (w, neck), (w * .45, neck), (w * .45, back), (-w * .45, back), (-w * .45, neck), (-w, neck)]
    i.poly([(a * math.cos(t) + b * math.sin(t), b * math.cos(t) - a * math.sin(t)) for a, b in shape], color, z=(-2, 2), neon=True)


@icon('Sizes', 'white', 'Tiny')
def size_tiny(i):
    _toy(i, 3, -8.6)
    _arrow(i, 0, -4, 11.8, 6.6, 'yellow')


@icon('Sizes', 'lime', 'Small')
def size_small(i):
    _toy(i, 4)
    for d in (45, 135, 225, 315):
        _arrow(i, d, 6, 15, 4, 'yellow')


@icon('Sizes', 'blue', 'Large')
def size_large(i):
    _toy(i, 5.6)
    for d in (45, 135, 225, 315):
        _arrow(i, d, 16.4, 8, 4.4, 'orange')


@icon('Sizes', 'gold', 'Huge')
def size_huge(i):
    _toy(i, 11.4)


@icon('Sizes', 'pink', 'Colossal')
def size_colossal(i):
    # breaking through a picture frame
    i.box(-11.6, -11.6, 11.6, 11.6, 'orange', z=(-6, -3)).box(-9, -9, 9, 9, 'ink', z=(-6, -4))
    for x, y in ((-10, 5), (10, -4), (4, 10.4)):
        i.add((abs(X - x) + abs(Y - y) < 3) & (Z < -2), None)
    i.rbox(-8, -10, 8, 8, 2, 'cyan', z=(-5, 9))
    i.eyes(0, 0, 3.6, 3).front((abs(X) < 2.6) & (abs(Y + 5) < 1.1), 'ink').front((abs(X) < 1.6) & (abs(Y + 4.6) < .6), 'white')
