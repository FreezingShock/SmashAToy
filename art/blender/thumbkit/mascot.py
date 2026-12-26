"""The icon's own hamster: the game's Horizon Hamster in a rainbow coat, redrawn so it reads at 64 px.

Big round ears, fat cream cheeks, a pink nose, two front teeth and raised paws; the rainbow stays off the face.
Only for icons and ads. The game's toys are made by art/source/toys.py."""
import colorsys

CELL = 1.35  # a voxel's size: chunky, like the game's toys
CREAM, PINK, INK, WHITE = (255, 214, 158), (255, 128, 168), (24, 18, 42), (255, 255, 255)


EAR = (".####.", "##pp##", "#pppp#", "#pppp#", "#pppp#", "######")  # drawn by hand: a ball this small comes out square


def ball(x, y, z, rx, ry, rz):
    return lambda p: ((p[0] - x) / rx) ** 2 + ((p[1] - y) / ry) ** 2 + ((p[2] - z) / rz) ** 2 <= 1


def coat(x, z):
    """Red on the left to violet on the right, in soft steps."""
    t = min(1, max(0, (x - z * .12 + 15) / 27))
    r, g, b = colorsys.hsv_to_rgb(.98 * (t < .04) + t ** 1.25 * .8 * (t >= .04), .84, 1)
    return round(r * 255), round(g * 255), round(b * 255)


def voxels():
    """{(x, y, z): color}; x to the right, y away from the viewer, z up, the face at y < 0."""
    shapes = [  # later ones paint over earlier ones
        (ball(0, 2, 5, 11.5, 8, 9), "coat"), (ball(0, -1.5, 4, 7.5, 6.6, 7.5), CREAM),
        (ball(0, 0, 16, 13.6, 8.5, 11), "coat"),
        *[(ball(s * 7.6, -3.7, 10.4, 6.4, 6, 4.6), CREAM) for s in (-1, 1)],
        (ball(0, -5, 11, 5, 5.2, 4.4), CREAM),
        *[(ball(s * 9.5, -8.6, 4.6, 2.7, 2.6, 2.7), PINK) for s in (-1, 1)],
    ]
    cells = {}
    for i in range(-14, 14):
        for j in range(-11, 10):
            for k in range(-4, 25):
                p = ((i + .5) * CELL, (j + .5) * CELL, (k + .5) * CELL)
                for inside, color in shapes:
                    if inside(p):
                        cells[i, j, k] = coat(p[0], p[2]) if color == "coat" else color
    for row, line in enumerate(EAR):
        for column, mark in enumerate(line):
            for i in (4 + column, -5 - column) if mark != "." else ():
                for j in (-3, -2, -1):
                    k = 22 - row
                    cells[i, j, k] = PINK if mark == "p" and j == -3 else coat((i + .5) * CELL, (k + .5) * CELL)
    return cells


def build():
    """Adds it at the origin, its face toward the viewer."""
    from render import box, mat
    cells = voxels()
    for (i, j, k), color in cells.items():
        around = [(i + 1, j, k), (i - 1, j, k), (i, j + 1, k), (i, j - 1, k), (i, j, k + 1), (i, j, k - 1)]
        if not all(n in cells for n in around):
            box((i * CELL, j * CELL, k * CELL), (CELL,) * 3, mat(color), bevel=.12, gap=.03)

    def slab(x, y, z, sx, sz, deep, rgb, bevel=.45):
        return box((x - sx / 2, y - deep, z - sz / 2), (sx, deep, sz), mat(rgb), bevel=bevel)

    for s in (-1, 1):
        x, z, y = s * 5.7, 17.6, -7.6
        slab(x, y, z, 6.4, 7.6, 1.6, INK, .9)
        slab(x, y - 1.4, z, 5.7, 6.9, .6, WHITE, .8)
        slab(x + .1, y - 1.9, z - .2, 4.4, 5.6, .5, INK, .7)
        slab(x - .8, y - 2.3, z + 1.1, 1.9, 1.9, .3, WHITE, .3)
        slab(x + 1.1, y - 2.3, z - 1.7, .95, .95, .3, WHITE, .15)
    slab(0, -9.4, 13.1, 3.2, 2, 1.4, PINK, .6)
    slab(0, -9.2, 8.4, 5.6, 6.2, 1.1, INK, 1.2)
    slab(0, -10.1, 6.6, 3.8, 1.9, .4, (255, 84, 120), .7)
    for s in (-1, 1):  # the front teeth
        slab(s * .98, -10.1, 10.2, 1.8, 2.5, .6, WHITE, .3)
