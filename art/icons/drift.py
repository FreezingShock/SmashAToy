"""Art for the arrow cards that push the claw: four arrows, their gold versions, the X and the brace."""
import math

import numpy as np

from icons import icon
from voxicon import X, Y, Z

TURN = {'up': 0, 'right': -90, 'down': 180, 'left': 90}


def _turned(points, way):
    a = math.radians(TURN[way])
    return [(x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)) for x, y in points]


def _arrow(i, way, edge, body, core):
    """A flat, wide arrow with a lit arrow inside it, so the way it points reads at 40 px."""
    i.poly(_turned([(0, 11.8), (11.8, .4), (5.2, .4), (5.2, -11.6), (-5.2, -11.6), (-5.2, .4), (-11.8, .4)], way), edge, z=(-3, 1))
    i.poly(_turned([(0, 9.6), (8, 1.6), (3.6, 1.6), (3.6, -10.2), (-3.6, -10.2), (-3.6, 1.6), (-8, 1.6)], way), body, z=(0, 2), neon=True)
    i.front(i.m_poly(_turned([(0, 7.6), (5, 2.6), (1.6, 2.6), (1.6, -8.6), (-1.6, -8.6), (-1.6, 2.6), (-5, 2.6)], way)), core, True)


def _gold(way):
    def draw(i):
        _arrow(i, way, 'gold', 'yellow', 'white')
        # sparkles in two corners the arrow leaves free
        for x, y in _turned([(9, -6), (-9, -6)], way):
            i.poly(i.star(x, y, 3, .36, 4), 'white', z=(0, 3), neon=True)
    return draw


def _named(name, draw, rim, label):
    draw.__name__ = name
    icon('Drift', rim, label)(draw)


for _way, _rim, _edge, _body in (('up', 'cyan', 'blue', 'cyan'), ('down', 'pink', 'purple', 'pink'),
                                 ('left', 'lime', 'green', 'lime'), ('right', 'orange', 'red', 'orange')):
    _named(f'drift_{_way}', lambda i, w=_way, e=_edge, b=_body: _arrow(i, w, e, b, 'white'), _rim, f'Push {_way}')
for _way in TURN:
    _named(f'gold_{_way}', _gold(_way), 'yellow', f'Gold {_way}')


@icon('Drift', 'steel', 'No push')
def drift_none(i):
    for s in (-1, 1):
        i.line(-7.4, -7.4 * s, 7.4, 7.4 * s, 3.6, 'grey', z=(-4, 1))
    for s in (-1, 1):
        i.line(-7, -7 * s, 7, 7 * s, 2.2, 'steel', z=(-2, 3))
    i.disc(0, 0, 2, 'white', z=(2, 4))


@icon('Drift', 'cyan', 'Brace')
def brace(i):
    # the claw held between two shields
    for s in (-1, 1):
        r = np.hypot(X - s * 1.5, Y)
        i.add((r < 11) & (r > 8.4) & (X * s > 3.4) & (abs(Z) < 3), 'cyan', True)
    i.box(-1, 6, 1, 11.6, 'steel', z=(-1, 1)).rbox(-4, 2.6, 4, 6.4, 1, 'yellow', z=(-3, 3))
    for s in (-1, 1):
        i.line(s * 3.2, 3, s * 5.6, -1.6, 1.3, 'white', z=(-2, 2)).line(s * 5.6, -1.6, s * 2, -7, 1.3, 'white', z=(-2, 2))
    i.line(0, 2.6, 0, -4, 1.1, 'steel', z=(-3, -1))
