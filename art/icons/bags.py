"""One icon per parts bag: bag_<n>, n is the place in src/shared/Bags.luau.

Each has its own outline and keeps the bag's color and trim from that list.
"""
import numpy as np

from icons import icon
from voxicon import X, Y, Z


@icon('Bags', 'orange', 'Paper Sack')
def bag_1(i):
    # tall, zigzag top, one corner folded
    i.box(-7, -11.9, 7, 8, 'cream', z=(-4, 4))
    i.add((Y > 5) & (Y > 5 + abs((X + 7) % 4.7 - 2.35) * 1.5), None).box(-5.6, 4, 5.6, 12, None, z=(-2.6, 2.6))
    i.paint((X > 3) & (Z < 3), 'brown').front(abs(Y - 2) < .6, 'brown').front((abs(X + 5) < .6) & (Y < 2), 'brown')
    i.eyes(0, -3, 2.6, 2).front((abs(X) < 2.1) & (abs(Y + 6.5) < .6), 'ink')
    i.ell(1, 7, 0, 2.6, 4, 2.4, 'lime', True)


@icon('Bags', 'red', 'Lunchbox')
def bag_2(i):
    # wide, low, domed lid
    i.box(-11, -9, 11, 1, 'red', z=(-4.5, 4.5))
    i.add((np.maximum(abs(X) - 7, 0) ** 2 + (Y - 1) ** 2 <= 20) & (Y > 1) & (abs(Z) < 4.5), 'red')
    i.disc(0, 5, 4.4, 'steel', z=(-1.5, 1.5), hole=2.6).add((abs(Y - 1) < 1) & (abs(X) < 11.4) & (abs(Z) < 5), 'yellow')
    for s in (-1, 1):
        i.box(s * 7 - 1.5, -2, s * 7 + 1.5, 3, 'steel', z=(3, 6))
    i.poly(i.star(0, -4.4, 4.8, .5), 'yellow', z=(3, 6), neon=True)


@icon('Bags', 'cyan', 'School Pack')
def bag_3(i):
    # round top, pocket, side bottle
    i.disc(0, 8.6, 3.2, 'yellow', z=(-1.5, 1.5), hole=1.6)
    i.rbox(-8, -11, 8, 9, 6, 'blue', z=(-4, 4)).rbox(-6, -10, 6, -1.6, 2, 'yellow', z=(3, 6))
    i.front(abs(Y + 4) < .6, 'orange').box(1.6, -7, 3.4, -3, 'white', z=(5, 7))
    i.front((abs(np.hypot(X, Y - 1) - 5.6) < .7) & (Y > 1), 'cyan', True)
    i.tube(10, 0, 1.9, -10, -2, 'lime').tube(10, 0, 1.2, -2, 0, 'white')


@icon('Bags', 'red', 'Magnet Satchel')
def bag_4(i):
    # shoulder strap and a big horseshoe magnet
    i.disc(0, 2, 10, 'steel', z=(-1.5, 1.5), hole=8).add((Y < 0) & (abs(Z) < 2), None)
    i.rbox(-11, -11, 11, 2, 2, 'red', z=(-4, 3))
    i.add(i.m_disc(0, -4, 6, 2.6) & (Y < -3.6) & (Z > 2) & (Z < 6), 'white')
    for s in (-1, 1):
        i.box(s * 4.3 - 1.7, -4, s * 4.3 + 1.7, 0, 'white', z=(2, 6)).box(s * 4.3 - 1.7, 0, s * 4.3 + 1.7, 3, 'cyan', z=(2, 6), neon=True)
    i.box(-2, 6, 1, 9, 'yellow', z=(-1, 2)).box(2, 3.6, 4, 5.6, 'lime', z=(-1, 2))


@icon('Bags', 'orange', 'Toolbox Tote')
def bag_5(i):
    # open tray with tools sticking out and a bar handle
    i.line(-7, 0, -5, 11, 1.6, 'steel', z=(-3, 0)).disc(-5, 9.6, 3, 'steel', z=(-3, 0)).box(-6, 10, -4, 13, None)
    i.box(4, 0, 6.4, 7, 'yellow', z=(-3, 0)).box(1.6, 6, 9, 10.4, 'ink', z=(-3.4, .6))
    i.poly([(-11.6, 1), (11.6, 1), (9, -11), (-9, -11)], 'orange', z=(-4.5, 4.5))
    i.add((abs(Y - 0) < 1.4) & (abs(X) < 11.8) & (abs(Z) < 5), 'ink')
    i.rbox(-4, -8, 4, -3, 1, 'ink', z=(4, 6)).front((abs(X) < 2.6) & (abs(Y + 5.5) < 1.1), 'yellow', True)


@icon('Bags', 'lime', 'Big Duffel')
def bag_6(i):
    # sausage lying on its side
    i.add((np.maximum(abs(X) - 6, 0) ** 2 * 1.1 + (Y + 3) ** 2 + Z ** 2 <= 42), 'green')
    i.disc(0, 2.4, 6.4, 'ink', z=(1, 3), hole=4.4)
    for s in (-1, 1):
        i.paint((abs(X - s * 5.4) < 1.2), 'ink')
    i.paint((abs(Y - 2.4) < 1.1) & (abs(X) < 4) & (Z > 2), 'lime', True)
    i.front((abs(X) < 2.6) & (abs(Y + 4) < 1.6), 'cream')


@icon('Bags', 'violet', 'Vacuum Pack')
def bag_7(i):
    # canister with a hose curling to a nozzle
    i.tube(-3, 0, 6.4, -10, 4, 'violet').ell(-3, 4, 0, 6.4, 5, 6.4, 'violet').paint(abs(Y + 8) < 1, 'ink')
    i.disc(4, 5, 5.6, 'steel', z=(-1.6, 1.6), hole=3).add((Y < 5) & (X > -1) & (X < 8.4) & (X > 5) & (Y > 2) & (abs(Z) < 1), 'steel')
    i.box(7, -6, 9.8, 5, 'steel', z=(-1.6, 1.6)).poly([(6.6, -5), (10, -5), (11.9, -11), (4.6, -11)], 'purple', z=(-1, 4))
    i.box(4.6, -11.9, 11.9, -10, 'cyan', z=(-1, 5), neon=True)
    i.front(i.m_disc(-3, -1, 4.2), 'ink', depth=2).front(i.m_disc(-3, -1, 3), 'cyan', True, depth=2)


@icon('Bags', 'cyan', 'Camper Pack')
def bag_8(i):
    # tall pack, bedroll across the top, pan on the side
    i.rbox(-6.4, -11.6, 6.4, 6, 2, 'teal', z=(-4, 4)).rbox(-5, -10.6, 5, -4, 1, 'orange', z=(3, 6))
    i.add(((Y - 7.6) ** 2 + Z ** 2 <= 16) & (abs(X) < 11), 'orange').paint((abs(X) > 9.4) & (Y > 3), 'cream')
    for s in (-1, 1):
        i.add((abs(X - s * 4) < 1) & ((Y - 7.6) ** 2 + Z ** 2 <= 20) & (Y > 3), 'ink').front((abs(X - s * 4) < 1) & (Y < 4) & (Y > -4), 'ink')
    i.disc(9, -6, 3.4, 'steel', z=(-1, 2)).box(8, -4, 10, 2, 'ink', z=(-1, 1))
    i.front((abs(X) < 1.6) & (abs(Y + 7) < 1.6), 'yellow', True)


@icon('Bags', 'yellow', 'Treasure Trunk')
def bag_9(i):
    # chest, lid ajar, glowing gold inside
    i.box(-10.6, -11, 10.6, -1, 'brown', z=(-5, 5)).box(-9, -1, 9, 2, 'yellow', z=(-4, 4), neon=True)
    for x, y in ((-5, 2.4), (0, 3.2), (5, 2.4)):
        i.disc(x, y, 2.4, 'yellow', z=(0, 3), neon=True)
    i.add(((Y - 4) ** 2 * .9 + (Z + 1) ** 2 <= 36) & (Y > 5) & (abs(X) < 10.6), 'brown')
    for s in (-1, 1):
        i.paint((abs(X - s * 8.4) < 1.3) & ((Y > 5) | (Y < -1)), 'gold')
    i.paint((abs(Y + 2) < 1) & (Z > 3), 'gold').paint((abs(Y - 5.6) < .8) & (Z > 2), 'gold')
    i.rbox(-2.4, -6.4, 2.4, -1, 1, 'gold', z=(4, 7)).front((abs(X) < .9) & (abs(Y + 3.8) < 1.4), 'ink')


@icon('Bags', 'orange', 'Rocket Hauler')
def bag_10(i):
    # twin tanks with flames
    for s in (-1, 1):
        i.tube(s * 6, 0, 4, -5, 5, 'white').tube(s * 6, 0, 4, 5, 11.6, 'red', r2=.6).tube(s * 6, 0, 2.6, -7, -5, 'ink')
        i.tube(s * 6, 0, .7, -12, -7, 'orange', r2=3, neon=True).front((abs(X - s * 6) < 1) & (Y < -7) & (Y > -11), 'yellow', True)
        i.paint((abs(X - s * 6) < 4.2) & (abs(Y + 3) < 1), 'red')
    i.rbox(-3.4, -5, 3.4, 5, 1, 'steel', z=(-2, 5)).front(i.m_disc(0, 1, 2.2), 'cyan', True)


@icon('Bags', 'pink', 'Galaxy Pack')
def bag_11(i):
    # round pack with a planet ring and a swirl
    i.disc(0, 9.6, 2.6, 'pink', z=(-1.5, 1.5), hole=1)
    i.ell(0, 0, 0, 8.6, 9.4, 6, 'violet').rbox(-7, -10.6, 7, -2, 3, 'violet', z=(-4, 4))
    r = np.hypot(X, Y)
    i.front(r < 6.4, 'ink', depth=2)
    arm = (np.arctan2(Y, X) / np.pi + r * .16) % 1
    i.front((r < 6) & (arm < .42), 'pink', True, depth=2).front(r < 1.9, 'white', True, depth=2)
    a, b = i.spin(-18)
    ring = ((a / 11.9) ** 2 + (Z / 9) ** 2 <= 1) & ((a / 9.6) ** 2 + (Z / 6.8) ** 2 >= 1) & (abs(b + 5) < 1)
    i.add(ring, 'cyan', True)
    i.box(-10, 6, -8, 8, 'yellow', neon=True, z=(0, 2)).box(8, 7, 10, 9, 'yellow', neon=True, z=(0, 2))
