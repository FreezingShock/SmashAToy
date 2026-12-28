"""Every icon in the game. Add one with @icon(group, rim, label), then run build.py.

rim is the neon color around the icon and follows the UI color meanings:
lime play/buy, cyan prizes, yellow coins, pink brand/shop, orange tools,
violet toy book/settings, red danger, steel neutral.
"""
import math

import numpy as np

from voxicon import Icon, X, Y, Z

ICONS = {}  # name: (group, label, Icon)


def icon(group, rim, label):
    def wrap(fn):
        i = Icon(rim)
        fn(i)
        ICONS[fn.__name__.rstrip('_')] = (group, label, i)
        return fn
    return wrap


# ---------------------------------------------------------------- money
@icon('Money', 'yellow', 'Coins')
def coin(i):
    i.disc(0, 0, 11, 'gold').disc(0, 0, 8.4, None, z=(1, 3)).front(i.m_disc(0, 0, 8.4), 'yellow')
    i.front(i.m_poly(i.star(0, -.4, 8.4)), 'orange').poly(i.star(0, -.4, 7), 'white', z=(1, 2))


@icon('Money', 'lime', 'Sell instantly')
def sell_instantly(i):
    # a coin struck by a bolt, with speed lines: sold the moment you arrive
    i.disc(2.4, 0, 9.4, 'gold').disc(2.4, 0, 7, None, z=(1, 3)).front(i.m_disc(2.4, 0, 7), 'yellow')
    i.poly([(5.6, 11.6), (-4.6, -1), (1, -1), (-2.4, -11.6), (9, 2.4), (3.2, 2.4)], 'lime', z=(2, 6), neon=True)
    for x1, y, c in ((-11.6, 5, 'cyan'), (-11.6, -.5, 'white'), (-11.6, -6, 'cyan')):
        i.box(x1, y - 1.2, -7, y + 1.2, c, z=(-1.5, 1.5))


@icon('Money', 'yellow', 'Coin pile')
def coins(i):
    for cx, cz, h in ((-5.5, -2, 5), (5.5, -2, 8), (0, 4, 3)):
        for n in range(h):
            i.tube(cx, cz, 5.4, -10 + n * 2, -8 + n * 2, 'yellow' if n % 2 else 'gold')


@icon('Money', 'yellow', 'Money bag')
def coin_bag(i):
    i.ell(0, -3.5, 0, 10, 8, 7, 'orange').tube(0, 0, 3.5, 3, 6, 'yellow').tube(0, 0, 3, 6, 10, 'orange', r2=6)
    i.front(i.m_disc(0, -3, 5.2), 'gold', depth=2).front(i.m_poly(i.star(0, -3.2, 4.4)), 'white', depth=2)


def _ticket(i, base, dark, mark):
    a, b = i.spin(-18)
    i.add((abs(a) < 11.6) & (abs(b) < 6.4) & (abs(Z) < 2), base)
    for s in (-1, 1):
        i.add(((a - s * 11.6) ** 2 + b ** 2 < 7) & (abs(Z) < 2), None)
    i.front((abs(a) < 9.6) & (abs(b) < 4.6) & ((abs(b) > 3.5) | (abs(a) > 8.4)) & (abs(a) < 9.6), dark)
    i.front((abs(a + 5) < .6) & ((b + 20) % 2.6 < 1.4), dark)
    i.front(i.m_poly(i.star(1.8, .8, 5, turn=-.3)), mark, True)


@icon('Money', 'pink', 'Tickets')
def ticket(i):
    _ticket(i, 'pink', 'purple', 'yellow')


@icon('Money', 'yellow', 'Golden ticket')
def ticket_gold(i):
    _ticket(i, 'yellow', 'orange', 'white')


@icon('Money', 'cyan', 'Arcade token')
def token(i):
    i.poly([(0, 11.8), (10.4, 6), (10.4, -6), (0, -11.8), (-10.4, -6), (-10.4, 6)], 'cyan')
    i.poly([(0, 9), (8, 4.6), (8, -4.6), (0, -9), (-8, -4.6), (-8, 4.6)], None, z=(1, 3)).front(i.m_poly([(0, 9), (8, 4.6), (8, -4.6), (0, -9), (-8, -4.6), (-8, 4.6)]), 'blue')
    i.poly([(3, 8), (-6, -1.4), (-1, -1.4), (-3, -8), (6, 1.4), (1, 1.4)], 'yellow', z=(1, 3), neon=True)


@icon('Money', 'cyan', 'Gem')
def gem(i):
    for z, g in ((2, 0), (3, 1.2), (4, 2.4)):
        i.poly([(-7 + g, 8 - g), (7 - g, 8 - g), (11 - g, 2.5), (0, -10 + g * 1.6), (-11 + g, 2.5)], 'cyan', z=(-z, z))
    i.front((Y > 2.5) & (Y < 9), 'teal', depth=3).front((Y > 2.5) & (abs(X) < 3.6), 'white')
    i.front((Y < 2.5) & (abs(X) > (Y + 10) * .32), 'blue').front((Y > 2) & (Y < 3), 'white', True)


@icon('Money', 'lime', 'Scrap parts')
def scrap(i):
    i.rbox(-10, -10, 0, -1, 1, 'lime', z=(-3, 3)).rbox(1, -10, 10, -3, 1, 'pink', z=(-2, 4))
    i.rbox(-5, 0, 4, 8, 1, 'cyan', z=(-4, 2)).rbox(6, -1, 11, 4, 0, 'yellow', z=(-1, 3))
    i.disc(-5, -5.5, 2.4, 'white', z=(2, 4)).disc(0, 4, 2.2, 'white', z=(1, 3)).disc(5.5, -6.5, 2, 'white', z=(3, 5))


@icon('Money', 'violet', 'Toy core')
def core(i):
    i.box(-9, -9, 9, 9, 'ink', z=(-7, 7))
    i.add((abs(X) < 6) & (abs(Y) < 6) & (Z > 5), None).add((abs(X) < 6) & (abs(Z) < 4.5) & (Y > 7), None)
    i.add((X > 7) & (abs(Y) < 6) & (abs(Z) < 4.5), None)
    i.ell(0, 0, 0, 7.6, color='pink', neon=True).front(i.m_disc(-1.5, 1.8, 2.4), 'white', True, depth=3)
    i.paint((abs(X) > 7) & (abs(Y) > 7) & (abs(Z) > 5), 'violet', True)


# ---------------------------------------------------------------- shards: more crystals each tier
R7 = ['Common', 'Uncommon', 'Rare', 'Epic', 'Legendary', 'Mythic', 'Divine']
# rim, main, second color of each rarity (kept near src/shared/Rarity.luau)
RC = {'Common': ('white', 'white', 'steel'), 'Uncommon': ('lime', 'lime', 'green'), 'Rare': ('blue', 'blue', 'cyan'),
      'Epic': ('purple', 'purple', 'violet'), 'Legendary': ('gold', 'gold', 'yellow'), 'Mythic': ('pink', 'pink', 'white'),
      'Divine': ('cyan', 'cyan', 'white')}


def _shard(name, build):
    rim, a, b = RC[name]
    i = Icon(rim)
    build(i, a, b)
    ICONS['shard_' + name.lower()] = ('Shards', name + ' shard', i)


def _s1(i, a, b):
    i.crystal(-1, -10, 20, 6, a, 3)
    i.front(i.m_line(-3, -7, -1.5, 5, .9), b)


def _s2(i, a, b):
    i.crystal(4.5, -10, 13, 4.6, b, 3, cz=-1).crystal(-3, -10, 20, 5.4, a, -1, cz=1)
    i.front(i.m_line(-5, -6, -4.6, 4, .8), 'white')


def _s3(i, a, b):
    i.crystal(-5, -10, 13, 4.2, b, -4).crystal(5, -10, 15, 4.2, b, 4).crystal(0, -10, 21, 5, a, 0, cz=2)
    i.front(i.m_line(-1.6, -6, -1.6, 5, .8), 'white')


def _s4(i, a, b):
    # double pointed gem with lightning trapped inside
    d = abs(X) + abs(Z) * 1.3
    i.add((d < 7.6) & (d < (11.6 - abs(Y)) * 1.25), a).front(X < -3, b)
    i.front(i.m_poly([(3, 9), (-4, -.6), (-.6, -.6), (-3, -9), (4, 1.4), (.6, 1.4)]), 'yellow', True, depth=2)


def _s5(i, a, b):
    # crown of crystals on a gold band
    for x, h, l in ((-7, 12, -3), (7, 12, 3), (-3.8, 15, -1.5), (3.8, 15, 1.5)):
        i.crystal(x, -7, h, 3, b, l)
    i.crystal(0, -7, 18, 3.8, a, cz=2, neon=True)
    i.rbox(-9, -11, 9, -6, 2, 'orange', z=(-4, 5)).front(i.m_disc(0, -8.5, 1.6), 'red', True, depth=2)
    i.front(i.m_disc(-6, -8.5, 1), 'cyan', True).front(i.m_disc(6, -8.5, 1), 'cyan', True)


def _s6(i, a, b):
    # heart shaped shard with horns of crystal
    i.disc(-4.4, 2.5, 5.4, a, z=(-3, 4)).disc(4.4, 2.5, 5.4, a, z=(-3, 4))
    i.poly([(-9.6, 1.5), (9.6, 1.5), (0, -11)], a, z=(-3, 4))
    i.front(i.m_poly([(0, 4), (5, 0), (0, -7), (-5, 0)]), 'white').front(i.m_poly([(0, 2.6), (3.6, 0), (0, -5), (-3.6, 0)]), 'purple').front(i.m_line(-6.5, 4.5, -4.5, 5.6, .9), b, True)
    i.crystal(-7, 5, 7, 2.2, 'violet', -3).crystal(7, 5, 7, 2.2, 'violet', 3)


def _s7(i, a, b):
    # star crystal with a ring
    i.poly(i.star(0, 0, 11.6, .38, 4), a, z=(-3, 3), neon=True).poly(i.star(0, 0, 6.5, .5, 4), b, z=(-4, 5), neon=True)
    u, v = i.spin(20)
    d = (u / 11.5) ** 2 + (v / 4) ** 2
    i.add((d < 1) & (d > .55) & (abs(Z - 4 + v * 0) < 1.1) & (v < .5), 'gold', True)
    i.add((d < 1) & (d > .55) & (abs(Z + 4) < 1.1) & (v > 0), 'gold', True)


for _n, _f in zip(R7, (_s1, _s2, _s3, _s4, _s5, _s6, _s7)):
    _shard(_n, _f)


# ---------------------------------------------------------------- eggs: pattern and topper tell the tier, not only color
def _egg(i, color, s=1.0, cy=0):
    y = (Y - cy) / s
    i.add(((X ** 2 + Z ** 2) / (s * (8.6 - .2 * y)) ** 2 + (y / 11) ** 2) <= 1, color)


U = X + Z * .5  # wraps patterns around the shell


@icon('Eggs', 'white', 'Common egg')
def egg_common(i):
    _egg(i, 'cream')
    for x, y, r in ((-4, 3, 2.3), (3, 6, 1.6), (4, -1.5, 2.6), (-2.5, -5, 2), (8, 3, 1.6), (0, 1, 1)):
        i.paint((U - x - 2.5) ** 2 + (Y - y) ** 2 < r * r, 'brown')


@icon('Eggs', 'lime', 'Uncommon egg')
def egg_uncommon(i):
    _egg(i, 'lime')
    i.paint(abs(Y - 4) < 1.5, 'green').paint(abs(Y + 4) < 1.5, 'green').paint(abs(Y) < 1.5, 'yellow', True)


@icon('Eggs', 'blue', 'Rare egg')
def egg_rare(i):
    _egg(i, 'blue')
    zig = abs((U + 40) % 6 - 3)
    i.paint(abs(Y - zig * 1.2 + 1.5) < 1.7, 'cyan', True).paint(Y > 7, 'cyan').paint(Y < -7.5, 'cyan')


@icon('Eggs', 'purple', 'Epic egg')
def egg_epic(i):
    _egg(i, 'purple')
    i.paint(((U + 40) // 4 + (Y + 42) // 4) % 2 == 0, 'violet')
    i.front(i.m_poly(i.star(0, 0, 6)), 'yellow', True, depth=2)


@icon('Eggs', 'gold', 'Legendary egg')
def egg_legendary(i):
    _egg(i, 'orange', .92, -2)
    i.paint(abs(Y + 6) < 1, 'yellow', True).front(i.m_poly(i.star(0, -1.4, 4.6)), 'yellow', True, depth=3)
    r = X ** 2 + Z ** 2
    i.add((r < 56) & (r > 14) & (Y > 3) & (Y < 6), 'yellow')
    for x, z in ((0, 6), (-6, 1), (6, 1), (0, -6)):
        i.add((abs(X - x) < 1.6) & (abs(Z - z) < 1.6) & (Y > 5) & (Y < 8.4), 'yellow').add((abs(X - x) < 1.1) & (abs(Z - z) < 1.1) & (Y > 8) & (Y < 10), 'red', True)


@icon('Eggs', 'pink', 'Mythic egg')
def egg_mythic(i):
    _egg(i, 'pink', .86, -2)
    for s in (-1, 1):
        i.line(s * 4.5, 4, s * 8.5, 7, 2, 'violet', z=(-2, 2)).line(s * 8.5, 7, s * 8, 11, 1.4, 'violet', z=(-1.5, 1.5))
    i.paint(abs(Y + 6 - abs((U + 40) % 5 - 2.5)) < 1.2, 'purple')
    i.eyes(0, 0, 3.4, 3).front((abs(X) < 1.6) & (abs(Y + 2.6) < .6), 'ink')
    i.front((abs(abs(X) - 5.6) < 1) & (abs(Y + 2) < 1), 'red')


@icon('Eggs', 'cyan', 'Divine egg')
def egg_divine(i):
    _egg(i, 'cyan', .78, -3)
    i.paint(abs(Y + 3) < 1.2, 'white', True).front(i.m_poly(i.star(0, -3, 5, .4, 4)), 'yellow', True, depth=2)
    for s in (-1, 1):
        i.poly([(s * 5, -5), (s * 11.8, 4), (s * 11, -1), (s * 10, -4), (s * 8, -7)], 'white', z=(-3, 0))
        i.poly([(s * 5, -2), (s * 10.5, 6), (s * 11.8, 3), (s * 7, -5)], 'white', z=(-2, 1))
    d = (X / 6) ** 2 + (Z / 5) ** 2
    i.add((d < 1) & (d > .4) & (Y > 8) & (Y < 10), 'yellow', True)


@icon('Eggs', 'violet', 'Mystery egg')
def egg_mystery(i):
    _egg(i, 'ink')
    i.art(['.##.', '#..#', '..#.', '.#..', '....', '.#..'], {'#': 'yellow'}, -4, 6, True, px=2)


@icon('Eggs', 'orange', 'Cracked egg')
def egg_cracked(i):
    _egg(i, 'cream')
    for x, y in ((-3, 7), (4, -6), (-5, -5), (0, -9)):
        i.paint((U - x - 2.5) ** 2 + (Y - y) ** 2 < 4, 'pink')
    i.paint(abs(Y - 1.5 - 1.5 * abs((U + 40) % 6 - 3) + 2) < 2.4, 'ink')
    i.paint(abs(Y - 1.5 - 1.5 * abs((U + 40) % 6 - 3) + 2) < 1.2, 'yellow', True)


@icon('Eggs', 'pink', 'Toy capsule')
def capsule(i):
    # open glass dome with a toy inside, on a gumball style cup
    i.tube(0, 0, 7, -11.6, -3, 'orange', r2=10).tube(0, 0, 10.8, -3, -1, 'yellow')
    i.add((X ** 2 + (Y + 1) ** 2 + Z ** 2 < 105) & (X ** 2 + (Y + 1) ** 2 + Z ** 2 > 78) & (Y > -1) & (Z < -4), 'cyan')
    i.rbox(-5.4, -1, 5.4, 7, 2, 'pink', z=(-3, 5)).box(-5, 6, -2, 9, 'pink', z=(-1, 2)).box(2, 6, 5, 9, 'pink', z=(-1, 2))
    i.eyes(0, 3.6, 2.6, 2).front((abs(X) < 1.6) & (abs(Y - .6) < .6), 'ink').front(i.m_poly(i.star(0, -7, 3.6)), 'white', depth=2)


@icon('Eggs', 'orange', 'Egg incubator')
def incubator(i):
    i.rbox(-10, -11, 10, -5, 2, 'violet', z=(-6, 6)).tube(0, 0, 6.5, -5, -3.5, 'orange', neon=True)
    y = (Y - 2)
    i.add((X ** 2 + Z ** 2) / (6 - .2 * y) ** 2 + (y / 7) ** 2 <= 1, 'cream')
    i.paint(((X + 3) ** 2 + (Y - 3) ** 2 < 4) | ((X - 2.5) ** 2 + (Y) ** 2 < 5), 'pink')
    for s in (-1, 1):
        i.box(s * 9 - 1, -5, s * 9 + 1, 9, 'steel', z=(-2, 1))
    i.rbox(-10, 9, 10, 12, 1, 'violet', z=(-4, 3)).front((abs(X) < 7) & (Y < 10.1) & (Y > 9), 'orange', True)
    i.front((abs(X + 5) < 1.5) & (abs(Y + 8) < 1.1), 'lime', True).front((abs(X - 3) < 4) & (abs(Y + 8) < .6), 'yellow', True)


# ---------------------------------------------------------------- smash tools (ids match src/shared/Tools.luau)
@icon('Tools', 'orange', 'Hammer')
def hammer(i):
    a, b = i.spin(35)
    i.add((abs(a) < 1.7) & (b > -12) & (b < 5) & (abs(Z) < 1.6), 'yellow').add((abs(a) < 2.2) & (b < -7) & (b > -12) & (abs(Z) < 2.1), 'violet')
    i.add((abs(a) < 7.4) & (b > 3) & (b < 10.4) & (abs(Z) < 4), 'red')
    i.add((abs(a) > 5.4) & (abs(a) < 8.4) & (b > 2.4) & (b < 11) & (abs(Z) < 4.6), 'white').front(i.m_poly(i.star(-3.9, 5.5, 3)), 'yellow', True)


@icon('Tools', 'orange', 'Fists')
def fists(i):
    # a red boxing glove seen knuckles up, with its white cuff
    i.disc(-.5, 2.4, 7.2, 'red', z=(-3.4, 3.4)).line(-.5, -4, -.5, 2, 5.6, 'red', z=(-3.4, 3.4))
    i.line(5.4, -3.2, 7.2, 1.6, 2.6, 'red', z=(-1.5, 4))
    i.add((abs(X + .5) < 5.6) & (Y < -4.6) & (Y > -10.4) & (abs(Z) < 3.8), 'white')
    i.front((abs(X + .5) < 5.6) & (abs(Y + 7.5) < 1), 'yellow', True)
    i.front(i.m_poly(i.star(-1.8, 3.6, 3)), 'yellow', True)


@icon('Tools', 'orange', 'Noodle nunchucks')
def nunchucks(i):
    i.line(-8, -10, -6, 4, 2.4, 'lime', z=(-2.5, 2.5)).line(8, -10, 6, 4, 2.4, 'pink', z=(-2.5, 2.5))
    for x, y, c in ((-6, 5.5, 'yellow'), (6, 5.5, 'yellow')):
        i.disc(x, y, 2.6, c, z=(-3, 3))
    for k in range(5):
        x = -4.4 + k * 2.2
        i.disc(x, 9.4 - abs(x) * .55, 1.7, 'steel' if k % 2 else 'white', z=(-1.5, 1.5))
    i.front((abs(Y + 7) < 1) | (abs(Y + 3) < 1), 'white')


@icon('Tools', 'orange', 'Slugger bat')
def bat(i):
    i.line(-8, -8, 1, 1, 1.5, 'pink', z=(-1.5, 1.5)).line(0, 0, 6, 6, 3, 'cyan', z=(-3, 3)).line(4, 4, 7.6, 7.6, 3.9, 'cyan', z=(-3.6, 3.6))
    i.disc(-8.8, -8.8, 2.6, 'yellow', z=(-2.5, 2.5)).front(i.m_line(2, 4, 6, 8.6, .9), 'white', depth=1)
    i.front(abs(X + Y - 5) < 1.6, 'yellow', True).paint(((X + Y + 40) % 4 < 1.5) & (X + Y < -4) & (X + Y > -15), 'purple')


@icon('Tools', 'orange', 'Buzz saw')
def saw(i):
    for k in range(10):
        a, b = i.spin(k * 36, -1.5, 1.5)
        i.add((b > 7) & (b < 10.6) & (a > -2.6) & (a < (10.6 - b) * .9) & (abs(Z) < 1.1), 'white')
    i.disc(-1.5, 1.5, 8.4, 'steel', z=(-1.5, 1.5)).disc(-1.5, 1.5, 4, 'red', z=(-2, 3)).disc(-1.5, 1.5, 1.6, 'yellow', z=(-2, 4), neon=True)
    i.front(i.m_line(-7, 4.5, -4, 7.5, .8), 'white').line(4.4, -4.4, 9.4, -9.4, 2.4, 'orange', z=(-2.6, 2.6)).disc(9.4, -9.4, 2.4, 'ink', z=(-2.6, 2.6))


@icon('Tools', 'red', 'Boom bundle')
def dynamite(i):
    for x, z in ((-5, -2), (5, -2), (0, 3)):
        i.tube(x, z, 4, -11, 5, 'red').tube(x, z, 2, 4, 6, 'cream')
    i.paint((Y > -5.5) & (Y < -.5), 'ink').front(i.m_poly(i.star(0, -3, 3.4)), 'yellow', True)
    i.line(0, 5, 2, 8.4, .9, 'white', z=(2, 4)).poly(i.star(4, 9.4, 4.2, .4, 4), 'yellow', z=(1, 5), neon=True)


@icon('Tools', 'orange', 'Zap rod')
def zapper(i):
    i.line(-9, -9, 1, 1, 2, 'violet', z=(-2, 2)).disc(-9, -9, 2.7, 'pink', z=(-2.7, 2.7)).line(-2, -2, 0, 0, 3.4, 'orange', z=(-3.4, 3.4))
    i.ell(4, 4, 0, 5.6, color='blue', neon=True).front(i.m_disc(1.4, 6, 1.1), 'white', True, depth=2)
    i.poly([(7, 9), (0, 3), (3, 3), (1, -2), (8, 5), (5, 5)], 'yellow', z=(5, 7), neon=True)
    for x, y in ((-4, 9), (9, -4)):
        i.box(x - 3, y - 1, x + 3, y + 1, 'yellow', z=(-1, 1), neon=True).box(x - 1, y - 3, x + 1, y + 3, 'yellow', z=(-1, 1), neon=True)


@icon('Tools', 'orange', 'Pocket rocket')
def rocket(i):
    i.tube(0, 0, 4.8, -5, 4, 'white').tube(0, 0, 4.8, 4, 11.5, 'red', r2=.6)
    for s in (-1, 1):
        i.poly([(s * 4, 0), (s * 10, -6), (s * 10, -9), (s * 4, -5.5)], 'red', z=(-1.5, 1.5))
    i.tube(0, 0, 3.4, -7, -5, 'ink').tube(0, 0, 1, -12, -7, 'orange', r2=3, neon=True).front((abs(X) < 1.1) & (Y < -7), 'yellow', True)
    i.front(i.m_disc(0, 0, 3.2), 'ink', depth=2).front(i.m_disc(0, 0, 2.2), 'cyan', True, depth=2)
    i.box(-1, -8, 1, -3, 'red', z=(4, 6))


@icon('Tools', 'red', 'Mini nuke')
def nuke(i):
    i.ell(0, 2, 0, 7.4, 9.6, 7.4, 'lime').tube(0, 0, 3, -10, -4, 'ink')
    for s in (-1, 1):
        i.poly([(s * 2, -4), (s * 8.4, -7), (s * 8.4, -12), (s * 2, -9.5)], 'orange', z=(-1.5, 1.5))
    i.box(-1.5, -12, 1.5, -6, 'orange', z=(2, 7)).paint(abs(Y - 7.6) < 1, 'ink')
    i.front(i.m_disc(0, 1.4, 4.7), 'yellow', True, depth=2)
    i.eyes(0, 2.4, 2.2, 2).front((abs(X) < 2.1) & (abs(Y + .6) < .6), 'ink')


@icon('Tools', 'orange', 'Pogo driller')
def drill(i):
    i.rbox(-10, -3, 1, 6, 2, 'lime', z=(-4, 4)).box(-7, -11, -3, -3, 'ink', z=(-2, 2)).box(-6, 6, -2, 9, 'red', z=(-2, 2))
    i.box(1, -2, 4, 5, 'steel', z=(-3.5, 3.5)).box(4, -1, 7, 4, 'yellow', z=(-2.5, 2.5)).box(7, 0, 9.5, 3, 'steel', z=(-1.5, 1.5))
    i.box(9.5, 1, 12, 2, 'yellow', z=(-1, 1)).front(i.m_line(-8, 4, -2, 4, .8), 'white')


@icon('Tools', 'cyan', 'Marble blaster')
def blaster(i):
    i.rbox(-10, -5, 6, 1, 2, 'cyan', z=(-3, 3)).box(6, -6, 9, 2, 'yellow', z=(-4, 4)).line(-6, -5, -8, -11, 2, 'ink', z=(-2, 2))
    i.disc(-3, 5, 4.6, 'white', z=(-3, 3)).front(i.m_disc(-4.4, 5.6, 1.6), 'pink', True).front(i.m_disc(-1.4, 4, 1.6), 'lime', True)
    for x, y, c in ((11, 2, 'pink'), (11, -6, 'lime')):
        i.disc(x, y, 1.6, c, z=(-1.6, 1.6), neon=True)


@icon('Tools', 'steel', 'Jumbo anvil')
def anvil(i):
    i.box(-7, 2, 9, 8, 'steel', z=(-4, 4)).poly([(-7, 7), (-12, 6), (-7, 2)], 'steel', z=(-2.5, 2.5))
    i.box(-3, -5, 5, 2, 'grey', z=(-3, 3)).rbox(-8, -11, 10, -5, 2, 'grey', z=(-4.5, 4.5))
    i.front(i.m_line(-6, 6.6, 7, 6.6, .9), 'white').front((abs(Y + 8) < .9) & (abs(X - 1) < 5), 'yellow', True)


@icon('Tools', 'pink', 'Chatter chompers')
def chompers(i):
    i.rbox(-10, -11, 10, -3, 3, 'pink', z=(-4, 4)).rbox(-10, 0, 10, 7, 3, 'pink', z=(-4, 4))
    for x in (-7, -2.4, 2.2, 6.8):
        i.box(x - 1.6, -3, x + 1.6, -.6, 'white', z=(1, 4)).box(x - 1.6, -2.4, x + 1.6, 0, 'white', z=(-4, -1))
    for s in (-1, 1):
        i.disc(s * 4, 8.6, 3, 'white', z=(0, 4)).front(i.m_disc(s * 4, 8.4, 1.3), 'ink')


@icon('Tools', 'yellow', 'Slicer disc')
def disc(i):
    for k in range(8):
        a, b = i.spin(k * 45)
        i.add((b > 8) & (b < 11.8) & (a > -2.4) & (a < (11.8 - b) * .8) & (abs(Z) < 1.2), 'yellow')
    i.disc(0, 0, 9, 'yellow', z=(-1.5, 1.5)).disc(0, 0, 6.4, 'steel', z=(-2, 2)).disc(0, 0, 3, 'cyan', z=(-2, 4), neon=True)
    i.front(i.m_line(-5, 2, -2, 5, .8), 'white')


@icon('Tools', 'violet', 'Pocket black hole')
def blackhole(i):
    for k in range(3):
        a, b = i.spin(k * 120 + 20)
        i.add((a ** 2 + b ** 2 < 130) & (a ** 2 + b ** 2 > 62) & (b > 0) & (a > -6) & (abs(Z) < 1.4), 'violet')
    i.disc(0, 0, 6.6, 'purple', z=(-1.5, 1.5)).ell(0, 0, 1, 5, color='ink').front(i.m_disc(0, 0, 2.2), 'pink', True)


# ---------------------------------------------------------------- upgrades and boosts
@icon('Upgrades', 'pink', 'Claw grip')
def claw(i):
    i.box(-1.5, 8, 1.5, 12, 'steel', z=(-1.5, 1.5)).ell(0, 5, 0, 6, 4, 5, 'pink').paint(abs(Y - 4) < 1, 'yellow', True)
    for s in (-1, 1):
        i.line(s * 4.4, 3, s * 9.4, -2.4, 1.8, 'steel', z=(-2, 2)).line(s * 9.4, -2.4, s * 5, -9.6, 1.8, 'steel', z=(-2, 2)).disc(s * 4.4, -10, 2, 'yellow', z=(-2.4, 2.4))
        i.disc(s * 9.2, -2.4, 2.4, 'white', z=(-2.6, 2.6))
    i.poly(i.star(0, -4.6, 4.4), 'yellow', z=(-1.5, 1.5), neon=True)


@icon('Upgrades', 'orange', 'Parts bag')
def bag(i):
    i.rbox(-9, -11, 9, 5, 4, 'orange', z=(-4, 4)).rbox(-6.6, -10, 6.6, -2, 2, 'yellow', z=(3, 6))
    i.disc(0, 5, 5.5, 'orange', z=(-1.5, 1.5), hole=3).add((Y > 0) & (Y < 5.4) & (Z > 0) & (abs(X) < 9.2) & (Z < 5), 'pink')
    i.rbox(-1.6, -3.6, 1.6, 1, 1, 'white', z=(4, 7)).front((abs(Y + 7) < .6) & (abs(X) < 4), 'orange')
    i.box(-7, 5, -3, 9, 'cyan', z=(-3, 1)).box(3, 5, 7.6, 8, 'lime', z=(-3, 1))


@icon('Upgrades', 'lime', 'Better deal')
def deal(i):
    i.add(i.m_poly([(-1, 11), (9.6, 11), (11, 9.6), (11, -1), (0, -11), (-11, 0)]) & (abs(Z) < 2.5), 'lime').add(i.m_disc(6.8, 6.8, 1.9), None)
    i.poly(i.star(-1, -1, 7, .5), 'yellow', z=(2, 4), neon=True)


@icon('Upgrades', 'lime', 'Upgrade')
def up(i):
    i.poly([(0, 11.5), (10.5, 2), (5, 2), (5, -4.4), (-5, -4.4), (-5, 2), (-10.5, 2)], 'lime').box(-5, -10.6, 5, -6.6, 'yellow', neon=True)
    i.front(i.m_line(-6, 4, 0, 9.4, .9), 'white')


@icon('Upgrades', 'red', 'Smash power')
def power(i):
    # boxing glove
    i.rbox(-7, -3, 9, 11, 5.5, 'red', z=(-5, 5)).rbox(-5, -8, 7, 0, 2, 'red', z=(-4, 4)).rbox(-6, -12, 8, -7, 1, 'white', z=(-5, 5))
    i.line(-8, 0, -6, 5, 2.8, 'red', z=(-1, 6)).front(i.m_line(-3.6, -2, -3, 5, .8), 'purple')
    i.front(i.m_line(-1, 8, 3, 9, .9), 'white').front(i.m_poly(i.star(3, 2.4, 4.6)), 'yellow', True).front(abs(Y + 9.5) < .6, 'orange')


@icon('Upgrades', 'cyan', 'Move speed')
def speed(i):
    i.rbox(-7, -5, 1, 7, 2, 'cyan', z=(-3.5, 3.5)).rbox(-7, -6, 11, 0, 3, 'cyan', z=(-3.5, 3.5)).box(-8, -9, 11, -6, 'white', z=(-4, 4))
    i.front((Y > 4.6) & (X < 2), 'white', depth=2)
    for k in range(3):
        i.front(i.m_line(1 + k * 2.2, 1.2 - k * .8, 3.4 + k * 2.2, -1.2 - k * .8, .7), 'yellow', True)
    i.poly([(-5, 2), (-12, 9), (-11, 4), (-12, 3), (-10, 1), (-11, -1), (-5, -2)], 'yellow', z=(3, 5), neon=True)


@icon('Upgrades', 'lime', 'Luck')
def luck(i):
    i.line(0, 0, 3, -11, 1.3, 'green', z=(-2, 1))
    for k in range(4):
        a, b = i.spin(45 + k * 90, 0, 1)
        leaf = ((abs(a) - 2.5) ** 2 + (b - 7.6) ** 2 < 9.4) | ((abs(a) < (b + .4) * .72) & (b < 7.6) & (b > 0))
        i.add(leaf & (abs(Z) < 3), 'lime').front(leaf & (abs(a) < .8) & (b > 2) & (b < 7), 'green')


@icon('Upgrades', 'red', 'Part magnet')
def magnet(i):
    i.disc(0, 1, 10, 'red', hole=4.4).add((Y < 1) & (abs(X) < 4.4), None).add((Y < 1), None)
    for s in (-1, 1):
        i.box(s * 7.2 - 2.8, -6, s * 7.2 + 2.8, 1, 'red').box(s * 7.2 - 2.8, -10, s * 7.2 + 2.8, -6, 'white')
    i.front(i.m_line(-7.6, 3, -4.6, 7.6, .9), 'white').poly([(1, 0), (-2.6, -5), (0, -5), (-1, -10), (2.6, -4), (.4, -4)], 'yellow', z=(-1, 2), neon=True)


@icon('Upgrades', 'yellow', 'Level up')
def level(i):
    i.poly([(-10, 9), (0, 11.6), (10, 9), (10, -2), (0, -11.6), (-10, -2)], 'violet').poly([(-7.6, 7), (0, 9), (7.6, 7), (7.6, -1), (0, -8.6), (-7.6, -1)], 'purple', z=(-3, 4))
    for y in (-3.6, 1.4):
        i.front(i.m_poly([(-6, y - 1), (0, y + 4.6), (6, y - 1), (6, y - 3.6), (0, y + 2), (-6, y - 3.6)]), 'yellow', True)


@icon('Upgrades', 'cyan', 'XP')
def xp(i):
    i.poly(i.star(0, 1, 13, .6), 'yellow', z=(-4, 0)).rbox(-10, -7, 10, 7, 2, 'blue', z=(-1, 4))
    i.front((abs(X) > 9) | (abs(Y) > 6), 'cyan').art(['#.#.##.', '#.#.#.#', '.#..##.', '#.#.#..', '#.#.#..'], {'#': 'white'}, -6, 5, True, px=2)


@icon('Upgrades', 'violet', 'Skill point')
def skill(i):
    # light bulb
    i.ell(0, 2.4, 0, 8.6, 8.8, 7, 'yellow').tube(0, 0, 5, -7, -3, 'yellow', r2=6).tube(0, 0, 4.4, -10, -6, 'violet').tube(0, 0, 3, -12, -10, 'steel')
    i.front(abs(Y + 8) < .6, 'white').front(i.m_poly(i.star(0, 2, 6)), 'violet', depth=3)


@icon('Upgrades', 'orange', 'Double boost')
def double(i):
    i.rbox(-11, -8, 11, 8, 4, 'orange').front((abs(X) < 9.4) & (abs(Y) < 6.4), 'red')
    i.art(['....###', '#.#...#', '.#..###', '#.#.#..', '....###'], {'#': 'yellow'}, -7, 5, True, px=2)


def _potion(i, liquid, mark):
    i.ell(0, -3, 0, 9, 8, 8, liquid).tube(0, 0, 3, 3, 8, 'white').tube(0, 0, 4, 7, 9, 'steel').tube(0, 0, 2.6, 9, 12, 'brown')
    i.paint((Y > -1) & (Y < 5) & (X ** 2 + Z ** 2 > 12), 'white').paint((Y > -1.1) & (Y < 0), 'white', True)
    i.front(i.m_line(-6.4, -4, -5.6, 0, .8), 'white')
    mark(i)


@icon('Upgrades', 'lime', 'Luck potion')
def potion_luck(i):
    _potion(i, 'lime', lambda k: k.front(k.m_disc(-1.5, -3, 1.9) | k.m_disc(1.8, -3, 1.9) | k.m_disc(-1.5, -6.2, 1.9) | k.m_disc(1.8, -6.2, 1.9), 'green', depth=2))


@icon('Upgrades', 'red', 'Power potion')
def potion_power(i):
    _potion(i, 'red', lambda k: k.front(k.m_poly(k.star(0, -5, 4.6)), 'yellow', True, depth=2))


@icon('Upgrades', 'cyan', 'Speed potion')
def potion_speed(i):
    _potion(i, 'cyan', lambda k: k.front(k.m_poly([(1.6, -.6), (-3.6, -5.6), (-.4, -5.6), (-1.6, -10), (3.6, -4.4), (.4, -4.4)]), 'yellow', True, depth=2))


# ---------------------------------------------------------------- machines and room
@icon('Machines', 'pink', 'Claw machine')
def machine(i):
    i.box(-9, -12, 9, -5, 'violet', z=(-6, 6)).box(-9, 7, 9, 12, 'pink', z=(-6, 6)).box(-9, -5, 9, 7, 'ink', z=(-6, -4))
    for x in (-8, 8):
        for z in (-5, 5):
            i.box(x - 1, -5, x + 1, 7, 'pink', z=(z - 1, z + 1))
    i.front((abs(Y - 9.5) < 1.1) & ((X + 30) % 3 < 1.6), 'yellow', True).box(-.6, 4, .6, 7, 'steel', z=(0, 2)).box(-3, 2, 3, 4, 'steel', z=(0, 3)).box(-3, 0, -2, 2, 'steel', z=(0, 3)).box(2, 0, 3, 2, 'steel', z=(0, 3))
    i.ell(-3.5, -4, 1, 3, color='lime').ell(3, -4, 2, 2.8, color='cyan').box(-1, -5, 2, -2, 'yellow', z=(1, 4))
    i.front((abs(X + 4) < 3) & (abs(Y + 9) < 1.6), 'ink').front(i.m_disc(4.5, -8.5, 1.7), 'red', True)


@icon('Machines', 'cyan', 'Vending machine')
def vending(i):
    i.rbox(-8, -12, 8, 12, 1.5, 'cyan', z=(-5, 5)).front((X > -6.4) & (X < 3) & (Y > -5) & (Y < 9), 'ink', depth=1)
    cols = ['pink', 'yellow', 'lime', 'orange', 'white', 'violet']
    for k in range(6):
        x, y = -4 + (k % 2) * 4.4, 6.6 - (k // 2) * 4.4
        i.front((abs(X - x) < 1.6) & (abs(Y - y) < 1.6), cols[k], True)
    i.front((X > 4) & (X < 7) & (Y > 3) & (Y < 7), 'yellow', True).front((X > 4) & (X < 7) & (abs(Y) < 1.1), 'white')
    i.front((X > -6) & (X < 3) & (Y > -10) & (Y < -7), 'ink', depth=2).front((abs(Y - 10.5) < 1.1), 'white')


@icon('Machines', 'orange', 'Prize drum')
def drum(i):
    i.poly([(-7, -12), (7, -12), (3, -5), (-3, -5)], 'violet', z=(-3, 3)).disc(0, 1, 10.4, 'gold', z=(-2, 2))
    cols = ['pink', 'yellow', 'cyan', 'lime', 'pink', 'yellow', 'cyan', 'lime']
    sec = ((np.arctan2(Y - 1, X) + math.pi) / (math.pi / 4)).astype(int) % 8
    for k in range(8):
        i.front((sec == k) & i.m_disc(0, 1, 8.8), cols[k])
    i.disc(0, 1, 2.6, 'white', z=(1, 4)).poly([(-2.4, 12), (2.4, 12), (0, 6.6)], 'red', z=(1, 4), neon=True)


@icon('Machines', 'yellow', 'Key')
def key(i):
    i.disc(-4.6, 4.6, 6.6, 'yellow', z=(-2, 2), hole=2.8).line(0, 0, 9, -9, 1.7, 'yellow', z=(-2, 2))
    i.line(5, -5, 8.4, -1.6, 1.4, 'gold', z=(-2, 2)).line(8, -8, 11, -5, 1.4, 'gold', z=(-2, 2)).front(i.m_line(-9, 5, -5.6, 9, .8), 'white')


@icon('Machines', 'pink', 'My room')
def room(i):
    i.box(-8.6, -11, 8.6, 2, 'cream', z=(-5, 4)).add((abs(X) * .85 + Y < 11) & (Y > 1) & (Z > -6) & (Z < 5) & (abs(X) < 11.6), 'pink')
    i.rbox(-2.6, -12, 2.6, -3, 1, 'violet', z=(0, 5)).front((abs(X - 1.4) < .6) & (abs(Y + 7) < .6), 'yellow', True)
    i.front((abs(abs(X) - 5.8) < 1.6) & (abs(Y + 3) < 2.1), 'cyan', True).front(i.m_poly(i.star(0, 4.6, 3.6)), 'yellow', True)


@icon('Machines', 'lime', 'Expand room')
def expand(i):
    i.box(-5, -5, 5, 5, 'violet', z=(-3, 3)).front((abs(X) < 3) & (abs(Y) < 3), 'yellow', True)
    for sx in (-1, 1):
        for sy in (-1, 1):
            i.poly([(sx * 11.6, sy * 11.6), (sx * 11.6, sy * 5), (sx * 5, sy * 11.6)], 'lime').line(sx * 6, sy * 6, sx * 9, sy * 9, 1.2, 'lime')


@icon('Machines', 'violet', 'Decorate')
def decorate(i):
    i.rbox(-10, 3, 7, 11, 2, 'pink', z=(-4, 4)).box(7, 6, 10.6, 8, 'steel', z=(-1, 1)).box(9, 0, 11, 8, 'steel', z=(-1, 1)).box(0, -1, 11, 1, 'steel', z=(-1, 1))
    i.box(-1, -4, 1, 1, 'steel', z=(-1, 1)).rbox(-2, -12, 2, -3, 1, 'yellow', z=(-2, 2)).front((Y > 3) & (X < -4) & (X > -7), 'cyan', True).front((Y > 3) & (X < -1) & (X > -4), 'yellow', True)


# ---------------------------------------------------------------- menus
@icon('Menu', 'lime', 'Play')
def play(i):
    i.disc(0, 0, 11.4, 'lime').poly([(-3.6, 6.4), (7, 0), (-3.6, -6.4)], 'white', z=(-2, 5))


@icon('Menu', 'pink', 'Shop')
def shop(i):
    i.box(-9, -11, 9, 3, 'cream', z=(-4, 3)).box(-10.5, 8, 10.5, 11, 'violet', z=(-4, 5))
    for k in range(7):
        c = 'pink' if k % 2 == 0 else 'white'
        i.add((X > -10.5 + k * 3) & (X < -7.5 + k * 3) & (Y > 1) & (Y < 8) & (Z > -4) & (Z < 9 - (Y - 1) * .5), c)
    i.box(-7, -11, -1, -1, 'violet', z=(2, 4)).box(1, -7, 7.4, -1, 'cyan', z=(2, 4), neon=True).front((abs(X + 2.4) < .6) & (abs(Y + 6) < .7), 'yellow', True)


@icon('Menu', 'violet', 'Toy book')
def book(i):
    i.rbox(-9, -11, 9, 11, 1.5, 'violet', z=(-4, 4)).add((X > 7) & (abs(Y) < 10) & (abs(Z) < 3), 'cream').add((X > 8), None)
    i.front((X < -6), 'purple').rbox(-3.6, -5, 5.6, 4, 2, 'yellow', z=(3, 6)).box(-3.6, 3, -1, 6, 'yellow', z=(3, 5)).box(3, 3, 5.6, 6, 'yellow', z=(3, 5))
    i.eyes(1, 0, 2.2, 1.6).front((abs(X - 1) < 1.1) & (abs(Y + 2.6) < .6), 'ink')


@icon('Menu', 'violet', 'Settings')
def gear(i):
    for k in range(8):
        a, b = i.spin(k * 45)
        i.add((abs(a) < 2.4) & (b > 6) & (b < 11.8) & (abs(Z) < 3), 'violet')
    i.disc(0, 0, 9, 'violet').add(i.m_disc(0, 0, 3.6), None).front(i.m_disc(0, 0, 5.6, 3.5), 'cyan', True)


@icon('Menu', 'orange', 'Quests')
def quests(i):
    i.rbox(-8.6, -11, 8.6, 9, 1.5, 'orange').rbox(-6.6, -9.4, 6.6, 7, .5, 'white', z=(1, 4)).rbox(-4, 6, 4, 11.4, 1, 'steel', z=(-1, 5))
    for y, done in ((3.6, 1), (-1.2, 1), (-6, 0)):
        i.front((X > -.6) & (X < 5) & (abs(Y - y) < 1), 'grey')
        i.front(i.m_line(-5.2, y, -4, y - 1.3, .8) | i.m_line(-4, y - 1.3, -2, y + 1.3, .8), 'green') if done else i.front((abs(X + 3.8) < 1.6) & (abs(Y - y) < 1.6), 'red', True)


@icon('Menu', 'yellow', 'Trophy')
def trophy(i):
    for s in (-1, 1):
        i.disc(s * 7, 5.6, 4.4, 'gold', z=(-1.5, 1.5), hole=2.2)
    i.tube(0, 0, 3, -1, 11, 'yellow', r2=8.6).tube(0, 0, 1.8, -7, -1, 'gold').tube(0, 0, 5, -9, -6, 'gold').rbox(-6.6, -12, 6.6, -9, 1, 'violet', z=(-5, 5))
    i.front(i.m_poly(i.star(0, 6, 4)), 'white', True, depth=3)


@icon('Menu', 'yellow', 'Leaderboard')
def leaderboard(i):
    i.box(-11, -11, -4, -2, 'cyan', z=(-3, 3)).box(4, -11, 11, -5, 'pink', z=(-3, 3)).box(-4, -11, 4, 3, 'yellow', z=(-4, 4))
    i.front((abs(X) < 1) & (Y > -7) & (Y < 0), 'white').front((abs(X + .8) < .8 + .7) & (abs(Y + 1.6) < .5), 'white')
    i.poly([(-4.6, 5), (-5.4, 11), (-2.4, 8.6), (0, 12), (2.4, 8.6), (5.4, 11), (4.6, 5)], 'gold', z=(-2, 2)).front((abs(X) < 1.1) & (abs(Y - 7) < 1.1), 'red', True)


@icon('Menu', 'cyan', 'Friends')
def friends(i):
    for x, z, c, y in ((5, -4, 'pink', 2), (-4, 2, 'cyan', 0)):
        i.rbox(x - 6, y - 12, x + 6, y - 3, 3, c, z=(z - 3, z + 3)).rbox(x - 4.6, y - 2.6, x + 4.6, y + 6.4, 2, 'cream', z=(z - 3.6, z + 3.6)).rbox(x - 5, y + 4, x + 5, y + 8, 2, 'violet' if c == 'cyan' else 'orange', z=(z - 4, z + 4))
    i.eyes(-4, 1, 2.2, 1.6)
    i.front((abs(X + 4) < 1.6) & (abs(Y + 1.2) < .5), 'red')


@icon('Menu', 'red', 'Gift')
def gift(i):
    i.box(-9, -11, 9, 2, 'red', z=(-7, 7)).box(-10.4, 2, 10.4, 6, 'red', z=(-8, 8)).paint((abs(X) < 2) | (abs(Z) < 2), 'yellow')
    for s in (-1, 1):
        i.add((((X - s * 4.4) / 4.6) ** 2 + ((Y - 8.6) / 3.2) ** 2 < 1) & (((X - s * 4.6) / 2) ** 2 + ((Y - 8.6) / 1.2) ** 2 > 1) & (abs(Z) < 2), 'yellow')


@icon('Menu', 'lime', 'Map')
def map_(i):
    for k, (x, c) in enumerate(((-11, 'lime'), (-3.7, 'cyan'), (3.6, 'lime'))):
        sh = (X - x) * (.35 if k % 2 else -.35) + (0 if k % 2 else 2.5)
        i.add((X > x) & (X < x + 7.4) & (Y + sh > -8) & (Y + sh < 7) & (abs(Z) < 1.6), c)
    i.front(i.m_line(-9, -5, -4, -2, .7) | i.m_line(-4, -2, 1, -5, .7), 'white')
    i.disc(4.6, 6, 4.8, 'red', z=(0, 4)).poly([(.4, 4), (8.8, 4), (4.6, -4)], 'red', z=(0, 4)).front(i.m_disc(4.6, 6, 2), 'white')


@icon('Menu', 'cyan', 'Teleport')
def teleport(i):
    # swirling portal
    i.add(((X / 9) ** 2 + (Y / 11.8) ** 2 < 1) & (abs(Z) < 3), 'violet').add(((X / 6.6) ** 2 + (Y / 9.4) ** 2 < 1) & (Z > 0), None)
    r = np.hypot(X / 6.6, Y / 9.4)
    swirl = (np.arctan2(Y / 9.4, X / 6.6) / math.pi + r * 2.2) % 1 < .5
    i.front((r < 1) & swirl, 'cyan', True).front((r < 1) & ~swirl, 'blue', True).front(r < .22, 'white', True)
    i.poly(i.star(8, 8, 3.8, .36, 4), 'yellow', z=(2, 4), neon=True).poly(i.star(-8.4, -8, 3.2, .4, 4), 'pink', z=(2, 4), neon=True)


@icon('Menu', 'yellow', 'Locked')
def lock(i):
    i.disc(0, 4, 6.6, 'steel', z=(-2, 2), hole=3.6).box(-6.6, 0, -3.6, 4, 'steel', z=(-2, 2)).box(3.6, 0, 6.6, 4, 'steel', z=(-2, 2)).add((abs(X) < 3.6) & (Y < 4), None)
    i.rbox(-9, -11, 9, 2, 2, 'yellow', z=(-4, 4)).front(i.m_disc(0, -3, 2.3) | ((abs(X) < 1.1) & (Y < -3) & (Y > -8)), 'ink', depth=1)


@icon('Menu', 'lime', 'Unlocked')
def unlock(i):
    i.disc(4, 5, 6.6, 'steel', z=(-2, 2), hole=3.6).add((Y < 5) & (X > 7), None).add((Y < 5) & (X > .4) & (X < 7.6), None).box(-2.6, 0, .4, 5, 'steel', z=(-2, 2))
    i.rbox(-10, -11, 8, 1, 2, 'lime', z=(-4, 4)).front(i.m_disc(-1, -3.4, 2.3) | ((abs(X + 1) < 1.1) & (Y < -3) & (Y > -8)), 'ink')


@icon('Menu', 'yellow', 'Favourite')
def star(i):
    i.poly(i.star(0, -.6, 12.4, .52), 'yellow').eyes(0, 0, 2.6, 2).front((abs(X) < 1.6) & (abs(Y + 3) < .6), 'ink')


@icon('Menu', 'red', 'Like')
def heart(i):
    i.disc(-5, 3.4, 5.9, 'red').disc(5, 3.4, 5.9, 'red').poly([(-10.6, 2), (10.6, 2), (0, -11)], 'red').box(-3, 1, 3, 5, 'red')
    i.front(i.m_line(-7.6, 4, -5, 6.6, 1.1), 'white')


@icon('Menu', 'orange', 'News')
def bell(i):
    i.tube(0, 0, 8.6, -7, 2, 'yellow', r2=6).ell(0, 2, 0, 6.2, 7, 6.2, 'yellow').tube(0, 0, 9.8, -9, -6, 'orange').ell(0, -9.4, 0, 2.6, color='red', neon=True).tube(0, 0, 1.6, 8, 11, 'orange')
    i.front(i.m_line(-4, -3, -3, 4, .9), 'white')


@icon('Menu', 'orange', 'Timer')
def timer(i):
    i.disc(0, -1.4, 10, 'orange').front(i.m_disc(0, -1.4, 7.6), 'white').box(-1.6, 8, 1.6, 11.6, 'orange', z=(-1.5, 1.5)).line(7, 6.6, 9, 8.6, 1.3, 'orange', z=(-1.5, 1.5))
    i.front(i.m_line(0, -1.4, 0, 3.8, .8) | i.m_line(0, -1.4, 3.6, -3, .8), 'ink').front(i.m_disc(0, -1.4, 1.5), 'red', True)


@icon('Menu', 'pink', 'Daily reward')
def daily(i):
    i.rbox(-10, -11, 10, 9, 1.5, 'white').box(-10, 4, 10, 9, 'pink', z=(-3, 4))
    for x in (-5, 5):
        i.box(x - 1.2, 7, x + 1.2, 12, 'violet', z=(0, 5))
    i.front(i.m_poly(i.star(0, -3.8, 6.4)), 'yellow', True)


@icon('Menu', 'cyan', 'Sound on')
def sound(i):
    i.box(-11, -4, -6, 4, 'white').poly([(-6, 4), (0, 9.6), (0, -9.6), (-6, -4)], 'white')
    for r in (5.4, 9.8):
        i.add(i.m_disc(1, 0, r + 1.2, r - 1.2) & (X > 2) & (abs(Y) < (X - 1) * 1.3) & (abs(Z) < 2), 'cyan', True)


@icon('Menu', 'red', 'Sound off')
def mute(i):
    i.box(-11, -4, -6, 4, 'white').poly([(-6, 4), (0, 9.6), (0, -9.6), (-6, -4)], 'white')
    i.line(4, 3.6, 10.4, -3.6, 1.5, 'red', z=(-2, 2), neon=True).line(4, -3.6, 10.4, 3.6, 1.5, 'red', z=(-2, 2), neon=True)


@icon('Menu', 'pink', 'Music')
def music(i):
    i.disc(-6, -7, 4.2, 'pink').disc(6, -5, 4.2, 'pink').box(-4.4, -7, -1.8, 8, 'pink', z=(-2, 2)).box(7.6, -5, 10.2, 10, 'pink', z=(-2, 2))
    i.poly([(-4.4, 5), (10.2, 7), (10.2, 11.6), (-4.4, 9.6)], 'pink', z=(-2, 2)).front((Y > 4) & (X > -4.4), 'yellow', True)


@icon('Menu', 'cyan', 'Search')
def search(i):
    i.line(4, -4, 9.6, -9.6, 2.3, 'orange', z=(-2.4, 2.4)).disc(-2.6, 2.6, 9, 'white', z=(-2, 2)).disc(-2.6, 2.6, 6.2, 'cyan', z=(-1, 1), neon=True).add(i.m_disc(-2.6, 2.6, 6.2) & (Z > 1), None)
    i.front(i.m_line(-6, 3.4, -3.4, 6, .9), 'white')


@icon('Menu', 'cyan', 'Photo')
def photo(i):
    i.rbox(-11, -8.6, 11, 6, 2, 'violet').rbox(-5, 5, 5, 9.4, 1, 'violet').disc(0, -1.4, 6, 'white', z=(2, 5)).disc(0, -1.4, 4.2, 'ink', z=(2, 6)).front(i.m_disc(0, -1.4, 2.8), 'cyan', True).front(i.m_disc(-1.2, -.2, 1), 'white')
    i.front((abs(X - 8) < 1.6) & (abs(Y - 3.6) < 1.1), 'yellow', True)


# ---------------------------------------------------------------- buttons
@icon('Buttons', 'lime', 'Done')
def check(i):
    i.line(-8, -.6, -2.6, -6.4, 2.7, 'lime').line(-2.6, -6.4, 8.4, 6.6, 2.7, 'lime')


@icon('Buttons', 'red', 'Close')
def close(i):
    i.line(-7.4, -7.4, 7.4, 7.4, 2.9, 'red').line(-7.4, 7.4, 7.4, -7.4, 2.9, 'red')


@icon('Buttons', 'lime', 'Add')
def plus(i):
    i.rbox(-10, -3, 10, 3, 1.5, 'lime').rbox(-3, -10, 3, 10, 1.5, 'lime')


@icon('Buttons', 'orange', 'Remove')
def minus(i):
    i.rbox(-10, -3, 10, 3, 1.5, 'orange')


@icon('Buttons', 'cyan', 'Back')
def back(i):
    i.poly([(-11.4, 0), (-1, 10), (-1, 4), (10.6, 4), (10.6, -4), (-1, -4), (-1, -10)], 'cyan')


@icon('Buttons', 'cyan', 'Next')
def next_(i):
    i.poly([(11.4, 0), (1, 10), (1, 4), (-10.6, 4), (-10.6, -4), (1, -4), (1, -10)], 'cyan')


@icon('Buttons', 'cyan', 'Info')
def info(i):
    i.disc(0, 0, 11.2, 'blue').disc(0, 5.6, 2.1, 'white', z=(-2, 5)).rbox(-1.8, -7.4, 1.8, 2.2, .5, 'white', z=(-2, 5))


@icon('Buttons', 'violet', 'Help')
def help_(i):
    i.disc(0, 0, 11.2, 'violet').art(['####', '#..#', '..##', '.##.', '....', '.##.'], {'#': 'white'}, -4, 6, px=2)


@icon('Buttons', 'orange', 'Edit')
def edit(i):
    i.line(-5, -5, 7.4, 7.4, 2.7, 'yellow', z=(-2.6, 2.6)).line(6.6, 6.6, 8.6, 8.6, 2.9, 'pink', z=(-2.8, 2.8)).poly([(-10.6, -10.6), (-8.4, -3), (-3, -8.4)], 'cream', z=(-2, 2))
    i.front((X + Y > 10) & (X + Y < 13), 'steel', depth=2).paint(X + Y < -16.4, 'ink')


@icon('Buttons', 'red', 'Delete')
def trash(i):
    i.tube(0, 0, 6.6, -11, 5, 'red', r2=8).tube(0, 0, 9.4, 5, 8, 'red').rbox(-3, 7, 3, 10.6, 1, 'steel', z=(-1.5, 1.5))
    i.front((Y < 3) & (Y > -9) & ((abs(X) < .9) | (abs(abs(X) - 4) < .9)), 'white', depth=2)


# ---------------------------------------------------------------- pets, toy maker, codex
@icon('Pets & maker', 'orange', 'Pets')
def paw(i):
    i.ell(0, -4, 0, 7.6, 6, 4, 'orange')
    for x, y in ((-8.4, 2), (-3.2, 7), (3.2, 7), (8.4, 2)):
        i.ell(x, y, 0, 2.7, 3.6, 3, 'orange')
    i.front(i.m_disc(0, -4.4, 3.6), 'pink', depth=2)


@icon('Pets & maker', 'pink', 'Pet treat')
def treat(i):
    i.line(-6, -6, 6, 6, 2.6, 'cream', z=(-2.5, 2.5))
    for a, b in ((-8.6, -5), (-5, -8.6), (8.6, 5), (5, 8.6)):
        i.disc(a, b, 3.2, 'cream', z=(-2.5, 2.5))
    i.front(i.m_line(-2, -2, 2.6, 2.6, 1.5), 'pink')
    for x, y in ((-7, -6.4), (6.6, 7)):
        i.front(i.m_disc(x, y, 1.2), 'pink')


@icon('Pets & maker', 'cyan', 'Pet')
def pet(i):
    i.rbox(-9, -10, 9, 5, 3, 'cyan', z=(-6, 6))
    for s in (-1, 1):
        i.poly([(s * 8.8, 3), (s * 8.4, 11.6), (s * 2.6, 4.6)], 'cyan', z=(-2, 2)).front(i.m_poly([(s * 7.6, 5), (s * 7.4, 9), (s * 4.8, 5)]), 'pink')
    i.eyes(0, -1, 4.4, 3).rbox(-3, -7.6, 3, -4, 1, 'white', z=(5, 7)).front((abs(X) < 1.1) & (abs(Y + 4.6) < .6), 'pink').front((abs(abs(X) - 7) < 1.1) & (abs(Y + 5) < 1), 'pink')


@icon('Pets & maker', 'lime', 'Toy maker')
def maker(i):
    i.box(-10, -11, 4, 3, 'cyan', z=(-6, 6)).front((abs(X + 3) < 4.4) & (abs(Y + 4) < 4.4), 'blue').eyes(-3, -3, 2.4, 2).front((abs(X + 3) < 1.6) & (abs(Y + 6) < .6), 'white')
    i.line(3, -3, 8, 5, 1.6, 'yellow', z=(4, 7)).disc(8.4, 7.4, 4, 'yellow', z=(4, 7)).add(i.m_line(8.4, 8, 10.4, 12, 1.5) & (Z > 3), None)


@icon('Pets & maker', 'pink', 'Colors')
def palette(i):
    i.add((((X) / 11.4) ** 2 + (Y / 9.6) ** 2 < 1) & (abs(Z) < 2), 'cream').add(i.m_disc(5, -5, 2.4), None)
    for x, y, c in ((-6.6, -1, 'red'), (-4.4, 4.6, 'yellow'), (1.4, 6, 'lime'), (6.8, 2.6, 'cyan'), (-2.6, -5.6, 'pink')):
        i.disc(x, y, 2.3, c, z=(1, 4), neon=True)


@icon('Pets & maker', 'cyan', 'Blueprint')
def blueprint(i):
    i.box(-9, -8, 9, 9, 'blue', z=(-1, 1))
    for y in (9, -9):
        i.add(((Y - y) ** 2 + Z ** 2 < 7) & (abs(X) < 10.6), 'blue').paint(((Y - y) ** 2 + Z ** 2 < 7) & (abs(X) > 9), 'white')
    i.art(['.....##.....', '.....##.....', '############', '#..........#', '#..##..##..#', '#..##..##..#', '#..........#', '#...####...#', '#..........#', '############'], {'#': 'white'}, -6, 6, True)


@icon('Pets & maker', 'lime', 'Toys')
def toys(i):
    i.rbox(-8, -10, 8, 4, 2, 'lime', z=(-5, 5)).box(-1, 4, 1, 8, 'steel', z=(-1, 1)).ell(0, 9.4, 0, 2.4, color='red', neon=True)
    i.box(-10.6, -6, 10.6, 0, 'yellow', z=(-2, 2)).front((abs(X) < 6) & (Y > -4) & (Y < 2.4), 'ink')
    i.front((abs(abs(X) - 3) < 1.2) & (abs(Y) < 1.4), 'cyan', True).front((abs(X) < 4) & (abs(Y + 7) < 1), 'white').front((abs(Y + 7) < 1) & (abs(abs(X) - 1.5) < .6), 'ink')


@icon('Pets & maker', 'yellow', 'Set complete')
def badge(i):
    for s in (-1, 1):
        i.poly([(s * 1, -2), (s * 8, -4), (s * 9, -12), (s * 5.4, -9.6), (s * 2, -12)], 'red', z=(-2, 1))
    i.poly(i.star(0, 2.6, 9.6, .84, 10), 'yellow', z=(-2, 3)).front(i.m_disc(0, 2.6, 6), 'violet').front(i.m_line(-3, 2.6, -.8, .2, 1) | i.m_line(-.8, .2, 3.4, 5, 1), 'white', True)


@icon('Pets & maker', 'white', 'Shiny')
def shiny(i):
    i.poly(i.star(-2, -1.4, 10.4, .32, 4), 'yellow', z=(-2, 2), neon=True).poly(i.star(-2, -1.4, 5, .5, 4), 'white', z=(-3, 3), neon=True)
    i.poly(i.star(7.6, 7.4, 4.6, .36, 4), 'cyan', z=(-1.5, 1.5), neon=True).poly(i.star(8, -7.6, 3.6, .4, 4), 'pink', z=(-1.5, 1.5), neon=True)


@icon('Pets & maker', 'violet', 'Rainbow')
def rainbow(i):
    for r, c in ((11.6, 'red'), (9.7, 'orange'), (7.8, 'yellow'), (5.9, 'lime'), (4, 'cyan')):
        i.add(i.m_disc(0, -4, r) & (Y > -5) & (abs(Z) < 2), c, True)
    i.add(i.m_disc(0, -4, 2.2) & (Y > -5), None)
    for s in (-1, 1):
        i.ell(s * 7.4, -6.4, 1, 4.4, 3.4, 4, 'white').ell(s * 4.6, -7, 1, 2.8, 2.6, 3, 'white')
