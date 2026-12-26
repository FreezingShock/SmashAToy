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


@icon('Traits 2', 'orange', 'Wooden')
def trait_wooden(i):
    # a log end with rings and one leaf
    i.disc(-1, -1, 10, 'brown', z=(-5, 4)).front(i.m_disc(-1, -1, 8.2), 'cream')
    for r in (6, 3):
        i.front(i.m_disc(-1, -1, r, r - 1.3), 'orange')
    i.poly([(5, 6), (6, 11), (11.8, 11.8), (11, 6), (8, 4)], 'lime', z=(0, 5)).front(i.m_line(6, 6, 10, 10, .6), 'green')


@icon('Traits 2', 'orange', 'Rusty')
def trait_rusty(i):
    # a cog eaten by rust
    for k in range(8):
        a, b = i.spin(k * 45)
        i.add((abs(a) < 2.2) & (b > 6) & (b < 11.6) & (abs(Z) < 3), 'orange')
    i.disc(0, 0, 8.6, 'orange', z=(-3, 3), hole=3)
    for x, y, r in ((-5, 4, 2.6), (5, -4, 3), (2, 6.6, 1.6), (-4, -6, 1.8)):
        i.front(i.m_disc(x, y, r), 'brown')
    i.front(i.m_disc(6, 4, 1.8) | i.m_disc(-7, -1, 1.4), 'teal')


@icon('Traits 2', 'white', 'Inked')
def trait_inked(i):
    # a pot of ink, running over
    i.rbox(-8, -11, 8, 3, 2.5, 'ink', z=(-6, 6)).box(-5, 3, 5, 6, 'ink', z=(-4, 4)).rbox(-6.4, 6, 6.4, 9, 1, 'white', z=(-5, 5))
    i.rbox(-6, -8, 6, 0, 1, 'white', z=(4, 7)).front(i.m_poly([(0, -1), (2.6, -4.6), (0, -7), (-2.6, -4.6)]), 'red')
    i.line(3, 8, 10, 11.4, 1.2, 'steel', z=(-1, 2)).line(-5, 6, -6.4, 0, 1.2, 'ink', z=(4, 7))


@icon('Traits 2', 'steel', 'Chrome')
def trait_chrome(i):
    # a polished block with the light sliding over it
    i.rbox(-9, -9, 8, 8, 2, 'steel', z=(-6, 6))
    d = X + Y
    i.paint((d > -4) & (d < 2), 'white').paint((d > 4) & (d < 6), 'white').paint(d < -10, 'grey')
    i.eyes(-.5, 0, 3.4, 2.6).front((abs(X + .5) < 2) & (abs(Y + 5) < .7), 'ink')
    for x, y, r in ((8.4, 8.4, 3.2), (-9, 9.4, 1.8)):
        i.box(x - r, y - .7, x + r, y + .7, 'cyan', z=(5, 7), neon=True).box(x - .7, y - r, x + .7, y + r, 'cyan', z=(5, 7), neon=True)


@icon('Traits 2', 'red', 'Ruby')
def trait_ruby(i):
    # round cut from above, unlike the tall emerald and the pointed diamond
    for r, z, c in ((11, 2, 'red'), (8.4, 3, 'pink'), (5.6, 4, 'red')):
        i.poly([(r * math.cos(k * math.pi / 4 + .39), r * math.sin(k * math.pi / 4 + .39)) for k in range(8)], c, z=(-z, z))
    i.front(i.m_line(-2.6, .6, .6, 3.4, .9), 'white', True)


@icon('Traits 2', 'cyan', 'Glitched')
def trait_glitched(i):
    # a toy's face torn into slipping slices
    i.rbox(-8, -9, 8, 9, 2, 'violet', z=(-5, 5)).eyes(0, 1, 3.4, 3).front((abs(X) < 3) & (abs(Y + 5) < 1), 'ink')
    for y, h, s, c in ((5, 2, 3, 'cyan'), (-1, 2, -3, 'pink'), (-6, 2, 3, 'lime')):
        j = 12 + y
        i.v[:, j:j + h], i.neon[:, j:j + h] = np.roll(i.v[:, j:j + h], s, axis=0), np.roll(i.neon[:, j:j + h], s, axis=0)
        i.paint((Y > y) & (Y < y + h) & ((X < -6) | (X > 6)), c, True)


@icon('Traits 2', 'teal', 'Aurora')
def trait_aurora(i):
    # curtains of light over a dark hill
    for k, c in enumerate(('violet', 'cyan', 'teal', 'lime')):
        w = np.sin(X * .5 + k * .8) * 1.6
        i.add((abs(X) < 11) & (Y > 5 - k * 4 + w) & (Y < 10 - k * 4 + w) & (Z > k * 1.4 - 4) & (Z < k * 1.4 - 1), c, True)
    i.poly([(-11.6, -12), (-6, -4), (-1, -9), (5, -3), (11.6, -12)], 'ink', z=(1, 6))


@icon('Traits 2', 'gold', 'Celestial')
def trait_celestial(i):
    # a winged star under a halo
    for s in (-1, 1):
        i.poly([(s * 3, -3), (s * 11.8, 6), (s * 11, 0), (s * 9, -3.4), (s * 6, -6)], 'white', z=(-3, 0))
    i.poly(i.star(0, -2, 8.6), 'gold', z=(-3, 3)).front(i.m_poly(i.star(0, -2, 5)), 'yellow', True)
    i.add(((X / 6) ** 2 + ((Y - 9.4) / 2) ** 2 <= 1) & ((X / 4.4) ** 2 + ((Y - 9.4) / .9) ** 2 > 1) & (abs(Z) < 1.5), 'yellow', True)


def _face(i, cy, gap, size):
    i.eyes(0, cy, gap, size)


@icon('Sizes', 'teal', 'Tiny')
def size_tiny(i):
    # a speck of a toy under a magnifying glass
    i.line(3.6, -3.6, 9.6, -9.6, 2.2, 'brown', z=(-2, 2))
    i.disc(-2, 2, 10, 'steel', z=(-2, 2))
    i.disc(-2, 2, 8, 'cyan', z=(-2, 2))
    i.front((abs(np.hypot(X + 2, Y - 2) - 6.4) < .7) & (X < -3) & (Y > 3), 'white', True, depth=2)
    i.rbox(-5.5, -3, 1.5, 4, 1, 'yellow', z=(-1, 5))
    i.front((abs(abs(X + 2) - 1.5) < .6) & (abs(Y - 1.5) < 1.1), 'ink')


@icon('Sizes', 'cyan', 'Small')
def size_small(i):
    # peeking out of a teacup
    i.rbox(-5.5, -2, 4.5, 9, 2, 'yellow', z=(-4, 4))
    i.eyes(-.5, 5, 2.6, 2.4).front((abs(X + .5) < 2) & (abs(Y - 1.8) < .9), 'orange')
    i.tube(-.5, 0, 6.5, -10, 0, 'blue', r2=9).tube(-.5, 0, 9.4, 0, 1.6, 'white')
    i.disc(9, -4, 4, 'blue', z=(-1.5, 1.5), hole=2)
    i.front((abs(Y + 5) < 1.3) & (((X + 24) % 4) < 2), 'white')
    i.tube(-.5, 0, 11, -12, -10, 'white')


@icon('Sizes', 'gold', 'Large')
def size_large(i):
    # flexing
    for s in (-1, 1):
        i.line(s * 5, -3, s * 9.5, -3, 2.2, 'orange', z=(-2, 2)).line(s * 9.5, -3, s * 9.5, 4, 2, 'orange', z=(-2, 2))
        i.ell(s * 8, -1.4, 0, 3, 2.8, 2.8, 'orange').ell(s * 9.2, 6, 0, 2.8, color='orange')
    i.rbox(-6, -10, 6, 6, 2, 'yellow', z=(-4, 4))
    i.eyes(0, 1, 2.8, 2.4).front((abs(X) < 2.6) & (abs(Y + 3.5) < 1.1), 'ink')
    i.front((abs(Y - 4.4) < .7) & (abs(abs(X) - 2.8) < 2), 'ink')


@icon('Sizes', 'orange', 'Huge')
def size_huge(i):
    # head up past the clouds, a house by its foot
    i.rbox(-5, -11, 5, 11, 2, 'orange', z=(-4, 4))
    i.eyes(0, 6.5, 2.4, 2.4).front((abs(X) < 1.6) & (abs(Y - 3) < .6), 'ink')
    for x, y, r in ((-7, -2, 3.6), (-2.6, -1, 3), (6.5, -3, 3.6), (2.6, -3.6, 2.6)):
        i.ell(x, y, 4, r, r * .8, 3, 'white')
    i.box(-11.6, -11, -7, -8, 'cream', z=(1, 5)).poly([(-12, -8), (-6.6, -8), (-9.3, -5)], 'red', z=(1, 5))
    i.box(-11.6, -12, 11.6, -11, 'green', z=(-5, 6))


@icon('Sizes', 'red', 'Colossal')
def size_colossal(i):
    # a horned giant over the city
    for s in (-1, 1):
        i.poly([(s * 3, 8), (s * 7, 8), (s * 7.6, 12)], 'cream', z=(-2, 2))
    i.rbox(-7.5, -10, 7.5, 9, 2.5, 'red', z=(-5, 3))
    for s in (-1, 1):
        i.front(i.m_poly([(s * 1.2, 2.4), (s * 6, 5.4), (s * 5.6, 2), (s * 2, 1)]), 'yellow', True)
    i.front((abs(X) < 4.6) & (abs(Y + 2) < 2), 'ink').front((abs(X) < 4.6) & (abs(Y + .8) < .9) & (((X + 20) % 3) < 1.5), 'white')
    for x, h in ((-10, 9), (-5.5, 5), (5.5, 4), (10, 11)):
        i.box(x - 2.2, -12, x + 2.2, -12 + h, 'violet', z=(3, 7))
        i.front((abs(X - x) < 1.2) & (((Y + 24) % 3) < 1) & (Y < -13 + h) & (Y > -11) & (Z > 3), 'yellow', True)


@icon('Winter', 'cyan', 'Snowcapped')
def trait_snowcapped(i):
    # a gift-blue block wearing a thick cap of snow with drips and an icicle
    i.rbox(-8, -10, 8, 5, 2, 'blue', z=(-6, 6)).eyes(0, -3, 3.4, 2.8)
    i.rbox(-10, 3, 10, 9, 3, 'white', z=(-8, 8))
    for x, y, r in ((-7, 3, 2.6), (-1, 2, 2), (6, 3, 3)):
        i.disc(x, y, r, 'white', z=(5, 8))
    i.ell(1, 9, 0, 5, 3, 5, 'white')
    i.poly([(5, 0), (7.4, 0), (6.2, -6)], 'cyan', z=(6, 8), neon=True)
