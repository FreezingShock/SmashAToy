"""One icon for each major update in the changelog, v0.1.0 to v0.10.0 (src/client/Changelog.luau)."""
from icons import icon
from voxicon import X, Y

GROUP = 'Updates'


@icon(GROUP, 'pink', 'Prize toys')
def update_1(i):
    i.rbox(-8, -10, 8, 3, 2, 'pink', z=(-6, 6)).eyes(0, -2, 4, 3).front((abs(X) < 3) & (abs(Y + 7) < .8), 'white')
    i.box(-1, 3, 1, 7, 'steel', z=(-1, 1)).ell(0, 8.6, 0, 3, color='cyan', neon=True)


@icon(GROUP, 'violet', 'The arcade opens')
def update_2(i):
    i.rbox(-8, -11, 8, 11, 2, 'violet', z=(-5, 4)).box(-8, 7, 8, 11, 'yellow', z=(-5, 6))
    i.front((abs(X) < 6) & (Y > -1) & (Y < 6), 'ink').front(i.m_poly(i.star(0, 2.6, 3.4)), 'cyan', True)
    i.box(-9, -5, 9, -2, 'pink', z=(2, 8)).ell(-4, -1, 6, 1.6, color='red', neon=True).ell(3, -2, 7, 1.4, color='lime', neon=True)


@icon(GROUP, 'cyan', 'Shop and claw makeover')
def update_3(i):
    i.box(-1.5, 6, 1.5, 12, 'steel', z=(-1.5, 1.5)).rbox(-6, 3, 6, 7, 1, 'yellow', z=(-3, 3))
    for s in (-1, 1):
        i.line(s * 4, 4, s * 9, -2, 1.6, 'steel', z=(-2, 2)).line(s * 9, -2, s * 6, -8, 1.5, 'steel', z=(-2, 2))
    i.ell(0, -5.6, 0, 5.4, color='pink').eyes(0, -5, 2.2, 2)


@icon(GROUP, 'orange', 'Smash it for real')
def update_4(i):
    i.poly(i.star(0, 0, 12, .5, 8), 'orange', z=(-2, 1)).poly(i.star(0, 0, 8.6, .55, 8), 'yellow', z=(-1, 2), neon=True)
    i.line(-6, -7, 2, 1, 1.7, 'brown', z=(3, 6)).line(-.5, 6, 6.5, -1, 3.4, 'red', z=(2, 8))


@icon(GROUP, 'pink', 'A whole new look')
def update_5(i):
    i.line(-8, -9, 1, 0, 2.2, 'cyan', z=(-2, 2)).line(1, 0, 4, 3, 2.8, 'steel', z=(-2.5, 2.5))
    i.poly([(2, 5), (6, 1), (11.5, 8), (10, 11), (8, 11.5)], 'pink', z=(-3, 3))
    i.poly(i.star(-6.5, 6.5, 4.6, .36, 4), 'yellow', z=(-1.5, 1.5), neon=True)


@icon(GROUP, 'lime', 'Arrows and combos')
def update_6(i):
    for x, c in ((-11.2, 'cyan'), (-4.4, 'lime'), (2.4, 'yellow')):  # the grid ends at 12: keep the last tip inside it
        i.poly([(x, 9.6), (x + 3.6, 9.6), (x + 8.8, 0), (x + 3.6, -9.6), (x, -9.6), (x + 5.2, 0)], c, z=(-2.5, 2.5), neon=True)


@icon(GROUP, 'cyan', 'Seventh major update')
def update_7(i):
    i.ell(0, 1, 0, 5.4, 10.6, 5, 'white').front(i.m_disc(0, 3, 3), 'blue').front(i.m_disc(-.8, 4, 1.2), 'white', True)
    for s in (-1, 1):
        i.poly([(s * 4, -1), (s * 10, -8), (s * 4, -7)], 'pink', z=(-1.5, 1.5))
    i.poly([(-3, -8), (3, -8), (0, -12)], 'orange', z=(-2, 2), neon=True)


@icon(GROUP, 'yellow', 'Eighth major update')
def update_8(i):
    i.poly([(-11, -7), (-11, 8), (-5, 1), (0, 10), (5, 1), (11, 8), (11, -7)], 'yellow', z=(-3, 3))
    i.box(-11, -10, 11, -6, 'orange', z=(-4, 4))
    for x, c in ((-6, 'cyan'), (0, 'red'), (6, 'lime')):
        i.front(i.m_disc(x, -4, 1.8), c, True, depth=2)


@icon(GROUP, 'blue', 'Ninth major update')
def update_9(i):
    i.poly([(-6, 9), (6, 9), (11, 3), (0, -11), (-11, 3)], 'blue', z=(-4, 4))
    i.front((Y > 3) & (abs(X) < 5), 'cyan').front(i.m_poly([(-4, 3), (4, 3), (0, -8)]), 'cyan').front(i.m_line(-5, 6, -2, 8, .8), 'white', True)


@icon(GROUP, 'gold', 'Tenth major update')
def update_10(i):
    i.poly([(-7, 10), (7, 10), (5, 1), (2, -2), (-2, -2), (-5, 1)], 'gold', z=(-4, 4))
    for s in (-1, 1):
        i.line(s * 6, 8, s * 10, 7, 1.2, 'yellow', z=(-1.5, 1.5)).line(s * 10, 7, s * 5, 2, 1.2, 'yellow', z=(-1.5, 1.5))
    i.box(-1.5, -7, 1.5, -2, 'orange', z=(-1.5, 1.5)).box(-6, -11, 6, -7, 'violet', z=(-4, 4))
    i.front(i.m_poly(i.star(0, 4.6, 3.6)), 'white', True)
