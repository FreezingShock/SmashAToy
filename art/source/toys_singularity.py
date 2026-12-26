"""The eight Singularity toys, the rarest in the game: everything here is bent, lit or eaten by a black hole.

Built like toys_cosmic.py on the finer end-game grid (art/source/fine.py). Black and burning gold are the
rarity's colors; the hamster alone is a rainbow, as on the game's icon."""
import math

from fine import base, eyes, spots, sprite
from toys_high import centres, ring, surprise, tube
from voxlib import Vox

FIRE = ("rust", "neonorange", "neonyellow", "neonwhite")


def rift(v, cracks=((4, 8, 9, 5), (25, 6, 20, 10), (5, 22, 10, 19), (24, 22, 19, 19))):
    """Scorched dark ground with light burning up through the cracks."""
    base(v, "ash", "void")
    v.use(*FIRE)
    for x0, z0, x1, z1 in cracks:
        tube(v, [(x0, 2.5, z0), ((x0 + x1) / 2 + 1, 2.5, (z0 + z1) / 2 - .5), (x1, 2.5, z1)], .75, "neonorange", only="ash")
        v.put(x0, 2, z0, "neonyellow").put(x1, 2, z1, "neonyellow")
    return v


def hole(v, x, y, z, r, deep=2, glow=1.6):
    """A black hole facing the front: a dead black disc in a ring that burns from white to dark orange."""
    v.use("void", *FIRE)
    for w, c in ((glow * 1.5, "rust"), (glow, "neonorange"), (glow * .55, "neonyellow"), (glow * .2, "neonwhite")):
        v.cyl("z", x, y, z, z + deep - 1, r + w, c)
    v.cyl("z", x, y, z, z + deep - 1, r, "void")
    return v


def horizon_hamster():
    v = rift(Vox("horizon_hamster", "Horizon Hamster", "Singularity", 30, 32, 27), ((4, 8, 9, 5), (24, 5, 20, 8)))
    v.use("cream", "pink", "neonpink", "neonviolet", "ink", "white", "gold", "blush", "gemgold")
    # the event horizon it sits in front of, on a heavy golden claw
    hole(v, 15, 17.5, 21, 11.6, 2, 2.6)
    v.box(11, 3, 21, 18, 4, 24, "gold").box(9, 3, 21, 10, 7, 24, "gold", mx=True)
    # the hamster of the game's icon: round body, wide head, fat cheeks, all of the coat "red" for now
    v.use("red")
    v.rbox(7, 3, 5, 22, 13, 16, "red", r=3.6)
    v.box(10, 3, 5, 19, 12, 6, "cream", only="red")
    v.box(14, 14, 10, 15, 15, 12, "red")
    v.g[:, 14, :][v.g[:, 14, :] == v.keys["red"]] = 0
    v.box(14, 13, 10, 15, 15, 12, "red")
    head = Vox("head", "head", "Singularity", 30, 32, 27)
    head.keys, head.palette = v.keys, v.palette
    head.ell(15, 21, 10.6, 11, 8, 6.8, "red")
    head.ell(8.8, 17.4, 7.4, 5.4, 3.6, 4.6, "cream", mx=True).ell(15, 17.8, 6.8, 4.6, 3.6, 4.4, "cream")
    head.g[:, :15] = 0
    # round ears, drawn flat, pink inside
    for j, row in enumerate(reversed((".####.", "######", "##pp##", "#pppp#", "#pppp#", "##pp##", "######"))):
        for i, mark in enumerate(row):
            if mark != ".":
                head.box(4 + i, 25 + j, 9, 4 + i, 25 + j, 11, "red", mx=True)
                if mark == "p":
                    head.box(4 + i, 25 + j, 9, 4 + i, 25 + j, 9, "pink", mx=True)
    v.g = head.g * (head.g > 0) + v.g * (head.g == 0)
    # the rainbow, in ten steps from left to right
    coat = ("red", "orange", "amber", "yellow", "lime", "green", "teal", "sky", "blue", "purple")
    v.use(*coat)
    p = centres(v)
    step = ((p[0] - 3.6) / 2.3).astype(int).clip(0, 9)
    fur = v.g == v.keys["red"]
    for i, c in enumerate(coat):
        v.g[fur & (step == i)] = v.keys[c]
    # its huge square eyes: a white rim, ink, a big glint and a small one
    for x0 in (7, 17):
        v.box(x0, 19, 3, x0 + 5, 25, 4, "white").box(x0 + 1, 20, 3, x0 + 4, 24, 3, "ink")
        v.box(x0 + 1, 23, 3, x0 + 2, 24, 3, "white").put(x0 + 4, 20, 3, "white")
    # button nose, open mouth, two front teeth
    v.box(13, 18, 1, 16, 19, 2, "neonpink")
    v.box(12, 13, 2, 17, 17, 4, "ink").box(13, 16, 1, 16, 17, 2, "white").box(13, 14, 2, 16, 14, 2, "neonpink")
    v.decal(5, 17, 7, 18, "blush", mx=True)
    # paws holding a star that is coming apart, toes
    v.ell(8.6, 9, 4.6, 2.2, 2.0, 2.2, "pink", mx=True)
    v.rbox(7, 3, 2, 11, 4, 6, "pink", r=1.2, mx=True)
    sprite(v, 11, 6, 2, ["...yy...", "..yyyy..", "yyywwyyy", ".yywwyy.", "..yyyy..", ".yy..yy."], {"y": "neonyellow", "w": "neonwhite"}, 3)
    # crumbs of light spiralling in
    for x, y, z, c in ((3, 9, 17, "neonviolet"), (26, 9, 17, "neonpink"), (4, 6, 6, "neonyellow"), (25, 6, 6, "neonyellow")):
        v.box(x, 3, z, x, y - 1, z, "gold").box(x - 1, y, z - 1, x + 1, y + 2, z + 1, c)
    v.box(14, 5, 10, 16, 7, 12, "gemgold")
    return surprise(v, "neonviolet", "orange", "neonyellow")


def eclipse_wolf():
    v = rift(Vox("eclipse_wolf", "Eclipse Wolf", "Singularity", 30, 32, 27))
    v.use("void", "midnight", "ink", "ash", "slate", "silver", "white", "cloud", "gold", "neonred", "gemgold")
    # a total eclipse behind it: black sun, burning corona with flares, on a rock spire
    hole(v, 15, 19, 22, 8.6, 2, 2.2)
    for k in range(12):
        a = math.pi * k / 6
        for t, c in ((11.4, "neonorange"), (12.6, "neonyellow" if k % 2 else "neonorange")):
            x, y = 15 + t * math.cos(a), 19 + t * math.sin(a)
            if k % 2 == 0 or t < 12:
                v.box(int(x - .5), int(y - .5), 22, int(x + .5), int(y + .5), 23, c)
    v.rbox(11, 3, 20, 18, 9, 25, "slate", r=1.5)
    # sitting wolf: strong chest, silver ruff, haunches, paws with claws
    v.rbox(8, 3, 10, 21, 13, 20, "ink", r=3.5)
    v.rbox(6, 3, 12, 9, 9, 19, "midnight", r=1.8, mx=True)
    v.rbox(8, 3, 6, 11, 11, 10, "ink", r=1.4, mx=True).rbox(7, 3, 4, 11, 5, 9, "slate", r=1.2, mx=True)
    for x in (7, 9, 11):
        v.put(x, 3, 4, "white", mx=True)
    v.ell(15, 11, 9.4, 5.2, 4.2, 3.2, "silver", clip=(5, 14))
    v.ell(15, 10.4, 7.4, 3.2, 3.4, 2, "cloud", clip=(5, 14))
    v.box(13, 9, 5, 16, 11, 6, "neonorange").box(14, 8, 5, 15, 12, 5, "neonyellow")
    v.box(12, 11, 6, 12, 13, 6, "gold", mx=True)
    # cracks of sunlight in its coat
    for a, b in (((8, 11, 12), (8, 5, 16)), ((9, 13, 14), (12, 14, 18)), ((6.4, 8, 14), (6.4, 4, 17))):
        tube(v, [a, b], .7, "neonorange", mx=True, only="ink").use("neonorange")
        tube(v, [a, b], .7, "neonorange", mx=True, only="midnight")
    # tail sweeping round, its tip alight
    tube(v, [(20, 5, 19), (25, 5.4, 17), (26.4, 8, 13), (25.6, 11, 11)], [2.2, 2.3, 2.0, 1.2], "ink")
    v.ell(25.6, 12.4, 10.6, 1.9, 2.2, 1.9, "neonorange").ell(25.6, 13.6, 10.6, 1.1, 1.6, 1.1, "neonyellow")
    # head: broad cheeks, long muzzle, tall ears lit inside
    v.box(14, 13, 11, 15, 16, 13, "ink")
    v.rbox(6, 16, 7, 23, 26, 17, "ink", r=3.6)
    v.box(4, 17, 10, 6, 21, 13, "silver", mx=True).box(3, 17, 11, 4, 19, 12, "white", mx=True)
    v.ell(15, 18, 7.6, 7.2, 3.6, 2.2, "silver", only="ink")
    v.rbox(11, 16, 3, 18, 20, 8, "silver", r=1.5).box(11, 16, 4, 18, 16, 8, "white")
    v.box(13, 19, 2, 16, 20, 4, "void").put(14, 20, 2, "white")
    v.box(12, 17, 3, 17, 17, 3, "void").put(12, 16, 3, "white", mx=True)
    v.use("neonyellow", "neonorange")
    for x0 in (7, 19):  # eyes like the corona
        v.decal(x0, 20, x0 + 3, 23, "neonorange").decal(x0 + 1, 21, x0 + 2, 23, "void").paint(x0, 23, "neonyellow").paint(x0 + 1, 23, "white")
    v.box(7, 24, 6, 10, 24, 7, "silver", mx=True)
    v.box(14, 22, 6, 15, 26, 7, "neonorange").put(13, 24, 6, "neonyellow", mx=True)
    for x0, x1, y in ((6, 11, 26), (6, 11, 27), (6, 10, 28), (6, 9, 29), (6, 8, 30), (6, 7, 31)):
        v.box(x0, y, 10, x1, y, 13, "ink", mx=True)
    v.box(7, 26, 10, 9, 28, 10, "neonorange", mx=True).box(7, 29, 10, 7, 29, 10, "neonyellow", mx=True)
    v.box(14, 5, 13, 16, 7, 15, "gemgold")
    return surprise(v, "neonorange", "silver", "neonyellow")


def gravity_pangolin():
    v = rift(Vox("gravity_pangolin", "Gravity Pangolin", "Singularity", 30, 32, 27))
    v.use("cocoa", "choc", "brown", "tan", "peach", "cream", "ink", "white", "slate", "gunmetal", "gold", "bronze", "neonorange", "neonyellow", "neonviolet",
          "crimson", "gemgold")
    # a crater the ball has rolled into
    v.cyl("y", 15, 14, 3, 3, 9, "slate").cyl("y", 15, 14, 3, 3, 7, "void")
    v.box(14, 3, 13, 15, 5, 15, "gunmetal")
    # the ball: plates in rows, every seam glowing
    v.ell(15, 15.6, 14.6, 10.4, 10.6, 10.2, "cocoa")
    p = centres(v)
    x, y, z = p[0] - 15, p[1] - 15.6, p[2] - 14.6
    lat = (y + 12) / 4
    row = lat.astype(int)
    ball = v.g == v.keys["cocoa"]
    v.g[ball & (row % 2 == 0)] = v.keys["choc"]
    v.g[ball & (lat - row < .24)] = v.keys["neonorange"]
    v.g[ball & (lat - row < .24) & (row > 4)] = v.keys["neonyellow"]
    # a ring of light and rubble in orbit round it, tilted
    n = (y * .94 - x * .34)
    away = ((x * x + y * y + z * z) - n * n).clip(0) ** .5
    v._set((abs(n) < .75) & (away > 10.4) & (away < 12.6) & (z > -5), "neonyellow", "")
    v._set((abs(n) < .75) & (away > 11.8) & (away < 13.6) & (z > -5), "neonorange", "")
    # face and paws peeking out of the front, under the brow plates
    v.rbox(9, 9, 2, 20, 17, 8, "tan", r=2.6)
    v.rbox(11, 9, 0, 18, 12, 4, "peach", r=1.4)
    v.box(13, 11, 0, 16, 12, 1, "ink").put(14, 12, 0, "white")
    v.box(14, 10, 0, 15, 10, 0, "crimson")
    eyes(v, 9, 13, "neonorange", h=4, blush=None)
    v.decal(9, 11, 9, 12, "crimson", mx=True)
    v.ell(15, 16.4, 9, 7.4, 3.6, 8, "cocoa", clip=(17, 22))
    v.box(6, 17, 0, 23, 17, 5, "gold", only="cocoa")
    v.box(6, 12, 5, 8, 14, 7, "tan", mx=True)
    v.rbox(6, 5, 1, 10, 8, 6, "tan", r=1.4, mx=True)
    for a in (6, 8, 10):
        v.box(a, 5, 0, a, 6, 1, "white", mx=True)
    # tail plates curling over the top, a tiny black hole at the tip
    tube(v, [(15, 24, 19), (15, 27, 16), (15, 27.6, 12)], [2.8, 2.2, 1.4], "choc")
    v.box(12, 24, 17, 17, 29, 17, "neonorange", only="choc")
    v.box(14, 27, 9, 15, 28, 11, "gold")
    v.cyl("z", 15, 27.8, 7, 9, 3.9, "neonorange").cyl("z", 15, 27.8, 7, 9, 3.2, "neonyellow").cyl("z", 15, 27.8, 7, 9, 2.4, "void")
    for a, b, h in ((4, 22, 5), (25, 22, 6)):
        v.box(a, 3, b, a, h, b, "gold")
        v.rbox(a - 1, h + 1, b - 1, a + 1, h + 3, b + 1, "neonviolet", r=.8)
    v.box(14, 1, 13, 16, 3, 15, "gemgold")
    return surprise(v, "neonorange", "gold", "neonviolet")


def quasar_raven():
    v = rift(Vox("quasar_raven", "Quasar Raven", "Singularity", 30, 32, 27))
    v.use("void", "midnight", "cobalt", "purple", "plum", "neonviolet", "neonblue", "neonwhite", "neoncyan", "gold", "bronze", "ash", "slate", "white", "ink", "gemviolet")
    # its perch: a quasar, a bright disc with a jet of light up and down
    v.cyl("y", 15, 14, 3, 5, 1.6, "neonblue").cyl("y", 15, 14, 3, 3, 3.2, "neonviolet")
    for r, c in ((9.4, "rust"), (8.2, "neonorange"), (6.4, "neonyellow"), (4.2, "neonwhite")):
        v.cyl("y", 15, 14, 6, 6, r, c)
    v.cyl("y", 15, 14, 7, 7, 3.4, "void")
    # golden talons, sleek body, shaggy throat
    v.box(11, 7, 9, 12, 8, 14, "gold", mx=True).box(10, 7, 8, 10, 7, 9, "gold", mx=True).box(13, 7, 8, 13, 7, 9, "gold", mx=True)
    v.ell(15, 13, 14, 6.6, 6.2, 6.6, "ink")
    v.ell(15, 12.4, 9.4, 4.4, 4.6, 2.6, "midnight", only="ink")
    for x, y in ((12, 14), (15, 13), (13, 11), (16, 10), (11, 12), (17, 12), (18, 14), (14, 9)):
        v.paint(x, y, "neonviolet")
    # tail feathers
    for x, l in ((15, 25), (12.4, 24), (17.6, 24)):
        tube(v, [(x, 10, 18), (15 + (x - 15) * 2, 8.4, l)], [1.6, 1.2], "midnight")
        v.box(int(15 + (x - 15) * 2) - 1, 7, l - 1, int(15 + (x - 15) * 2), 9, l, "neonviolet", only="midnight")
    # wings raised, three layers of feathers each with a lit tip, on 2 x 3 shoulders
    v.box(7, 14, 13, 9, 15, 15, "ink", mx=True)
    v.rbox(4, 11, 12, 7, 19, 16, "ink", r=1.4, mx=True)
    for x, y0, y1, z0, c, t in ((3, 12, 23, 13, "midnight", "neonblue"), (2, 14, 26, 15, "cobalt", "neonviolet"), (1, 16, 28, 17, "purple", "neonorange"), (0, 18, 29, 19, "plum", "neonyellow")):
        v.box(x, y0, z0, x + 3, y1, z0 + 3, c, mx=True).box(x, y1 + 1, z0, x + 2, y1 + 2, z0 + 2, t, mx=True)
        v.box(x, y0, z0, x, y0 + 1, z0 + 3, t, mx=True)
    v.box(5, 14, 11, 6, 17, 11, "neonviolet", mx=True)
    # head, big shining beak, crest of flame
    v.box(14, 18, 12, 15, 20, 14, "ink")
    v.rbox(8, 20, 7, 21, 28, 17, "ink", r=3.2)
    v.box(8, 26, 7, 21, 28, 17, "midnight", only="ink")
    v.use("neonorange", "neonyellow")
    for x0 in (8, 18):
        v.decal(x0, 22, x0 + 3, 25, "neonorange").decal(x0 + 1, 22, x0 + 2, 24, "void").paint(x0, 25, "neonyellow").paint(x0 + 1, 24, "white")
    v.box(12, 22, 4, 17, 24, 7, "gold").box(13, 21, 2, 16, 24, 4, "gold").box(14, 20, 1, 15, 23, 2, "gold")
    v.box(12, 21, 3, 17, 21, 7, "bronze").box(13, 24, 5, 14, 24, 5, "bronze")
    for x, z, h, c in ((14, 9, 30, "neonorange"), (14, 12, 31, "neonyellow"), (12, 12, 29, "neonviolet"), (17, 12, 29, "neonviolet"), (14, 15, 30, "neonorange")):
        v.box(x, 28, z, x + 1 if x == 14 else x, h, z + 1, c)
    # a stolen trinket: a ringed planet on a chain
    v.box(14, 17, 8, 15, 18, 9, "gold").box(14, 15, 5, 15, 17, 7, "neoncyan").box(12, 16, 6, 17, 16, 6, "gold", only="")
    # lights caught in the disc
    for k in range(6):
        a = math.pi * (k + .5) / 3
        v.put(int(15 + 8.4 * math.cos(a)), 7, int(14 + 8.4 * math.sin(a)), ("neoncyan", "neonwhite")[k % 2])
    v.box(14, 1, 13, 16, 3, 15, "gemviolet")
    return surprise(v, "neonviolet", "neonblue", "neonorange")


def gobble_hole():
    v = rift(Vox("gobble_hole", "Gobble Hole", "Singularity", 30, 32, 27))
    v.use("void", "ink", "plum", "purple", "neonviolet", "neonpink", "white", "ivory", "pink", "neonred", "crimson", "gold", "azure", "aqua", "amber", "honey",
          "neoncyan", "forest", "gemviolet")
    # stubby feet and a plush round body that is mostly mouth
    v.rbox(8, 3, 9, 12, 5, 15, "plum", r=1.6, mx=True).box(8, 3, 8, 8, 3, 9, "ivory", mx=True).box(10, 3, 8, 10, 3, 9, "ivory", mx=True).box(12, 3, 8, 12, 3, 9, "ivory", mx=True)
    v.ell(15, 14.6, 14, 10.4, 9.6, 8.4, "ink", clip=(7, 30)).box(14, 4, 12, 15, 6, 14, "plum")
    v.ell(15, 20, 14.6, 9.6, 6, 8.2, "plum", only="ink")
    v.box(4, 5, 5, 25, 7, 23, "purple", only="ink")
    # stitches down the seam: it is a toy, after all
    for y in range(6, 24, 3):
        for z in (6, 22):
            v.box(4, y, 14, 25, y, 14, "neonviolet", only="ink").box(4, y, 14, 25, y, 14, "neonviolet", only="plum")
    # the mouth: a black hole with teeth, fire swirling round the lips, a long tongue
    for r, c in ((7.8, "rust"), (7.1, "neonorange"), (6.3, "neonyellow"), (5.6, "void")):
        q = centres(v)
        m = ((q[0] - 15) ** 2 + ((q[1] - 11.4) * 1.18) ** 2 <= r * r) & (q[2] < 13) & (v.g > 0) & (q[1] > 6 - .5)
        front = m & (v.g > 0)
        for i, j in {(int(a), int(b)) for a, b in zip(*front.any(axis=2).nonzero())}:
            v.paint(i, j, c)
    for x in (11, 13, 16, 18):
        z = int(v.g[x, 15].nonzero()[0][0])
        v.box(x, 14, z - 1, x, 15, z, "ivory").put(x, 15, z - 1, "ivory")
    for x in (12, 17):
        z = int(v.g[x, 7].nonzero()[0][0])
        v.box(x, 7, z - 1, x, 8, z, "ivory")
    z = int(v.g[15, 9].nonzero()[0][0])
    tube(v, [(15, 9.5, z + .5), (15, 9, 3), (16, 7, 2.4)], [1.9, 1.7, 1.5], "neonpink")
    v.box(15, 6, 0, 15, 10, 1, "crimson", only="neonpink")
    # a planet on the end of the tongue, one bite gone
    v.ell(15.6, 6.4, 2.6, 2.6, 2.5, 2.4, "azure", clip=(4, 8)).box(13, 6, 0, 15, 6, 4, "aqua", only="azure").box(16, 7, 0, 18, 8, 2, None, only="azure")
    # two eyes on stalks looking different ways, one in the middle of the brow
    for x, y, look in ((8, 26, 0), (22, 26, 1)):
        tube(v, [(x + (1.5 if x < 15 else -1.5), 21, 13), (x, 24, 11)], 1.3, "plum")
        v.ell(x, y + .4, 10.6, 3.2, 3.2, 3.2, "white")
        v.box(int(x) - 1 + look, y - 1, 7, int(x) + look, y + 1, 7, "ink").put(int(x) - 1 + look, y + 1, 7, "neoncyan")
    v.ell(15, 24, 8.6, 3.3, 3, 3, "white").ell(15, 23.6, 6.6, 1.9, 1.9, 1.6, "neonorange", only="white").box(14, 23, 5, 15, 24, 5, "ink", only="neonorange").box(14, 23, 5, 15, 24, 5, "ink", only="white")
    v.box(11, 27, 8, 18, 27, 11, "plum")
    # horns
    tube(v, [(11.6, 24, 15), (10.6, 28, 15), (12, 30.6, 15)], [1.5, 1.2, .8], "gold", mx=True)
    # little arms grabbing at snacks: a moon and a rocket
    tube(v, [(5.5, 13, 12), (2.8, 12, 9), (3, 13.6, 6.4)], [1.7, 1.4, 1.3], "plum")
    v.ell(3, 16, 5.6, 2.5, 2.3, 2.3, "honey").box(1, 16, 3, 2, 16, 3, "amber", only="honey")
    tube(v, [(24.5, 13, 12), (27.2, 12, 9), (27, 13.6, 6.4)], [1.7, 1.4, 1.3], "plum")
    v.box(26, 15, 5, 28, 18, 7, "white").box(26, 19, 5, 28, 19, 7, "neonred").box(27, 20, 6, 27, 21, 6, "neonred").put(27, 17, 5, "neoncyan").box(25, 15, 6, 25, 16, 6, "neonred").box(29, 15, 6, 29, 16, 6, "neonred")
    # tail with a barbed tip
    tube(v, [(15, 8, 21), (19, 5.4, 24), (23.5, 7, 23)], [1.5, 1.2, 1.0], "plum")
    v.box(23, 6, 21, 25, 8, 24, "neonviolet")
    v.box(14, 1, 12, 16, 3, 14, "gemviolet")
    return surprise(v, "neonviolet", "azure", "neonorange")


def wormhole_worm():
    v = rift(Vox("wormhole_worm", "Wormhole Worm", "Singularity", 30, 32, 27), ((14, 4, 18, 9), (13, 22, 17, 17)))
    v.use("neonviolet", "neonblue", "neoncyan", "neonwhite", "neonpink", "purple", "lime", "green", "forest", "honey", "cream", "white", "ink", "gold", "amber", "slate", "gunmetal", "silver",
          "red", "gemgreen")

    def gate(x, y, z, r, lip):
        v.cyl("z", x, y, z, z + 2, r + 2.4, "gunmetal").cyl("z", x, y, z, z + 2, r + 1.5, lip)
        v.cyl("z", x, y, z, z + 2, r + .5, "neonwhite").cyl("z", x, y, z, z + 2, r, "void")
        ring(v, x, y, z + .5, r - 1.6, .6, lip, axis="z", only="void")
        for k in range(8):
            a = math.pi * (k + .5) / 4
            v.put(int(x + (r + 1.6) * math.cos(a)), int(y + (r + 1.6) * math.sin(a)), z - 1, "gold")

    # two gates: it dives into the blue one and comes out of the orange one
    v.rbox(2, 3, 17, 13, 5, 22, "slate", r=1.4).rbox(16, 3, 17, 27, 5, 22, "slate", r=1.4)
    for x, y, lip in ((7.5, 12, "neonorange"), (22.5, 12, "neonblue")):
        gate(x, y, 18, 4.6, lip)
    v.box(14, 9, 18, 15, 13, 20, "gold").box(14, 11, 17, 15, 12, 17, "neonyellow")
    # the front half, out of the left gate, up and over to look at you
    path = [(7.5, 12, 18), (7.5, 11.4, 13), (9.5, 11.5, 9.5), (13, 14, 8.6), (15, 18, 9)]
    tube(v, path, [3.4, 3.4, 3.3, 3.0, 2.0], "lime")
    # the back half, its tail wagging outside the right gate
    tail = [(22.5, 12, 18), (22.5, 10.6, 13), (23.4, 7, 9), (24, 6.4, 5)]
    tube(v, tail, [3.4, 3.2, 2.6, 1.4], "lime")
    p = centres(v)
    worm = v.g == v.keys["lime"]
    v.g[worm & ((p[2] / 1.7).astype(int) % 3 == 0) & (p[1] < 14.6)] = v.keys["green"]
    v.g[worm & (p[1] > 14.6) & ((p[1] / 1.7).astype(int) % 3 == 0)] = v.keys["green"]
    v.g[(v.g == v.keys["lime"]) & (p[1] < 9.4)] = v.keys["honey"]
    v.box(23, 5, 2, 25, 8, 4, "neonpink").box(24, 6, 1, 24, 7, 1, "neonwhite")
    # little boots on the pairs of feet
    for x, z in ((5, 11), (9, 11), (21, 11), (24, 12)):
        v.box(x, 6, z, x + 1, 8, z + 1, "honey").rbox(x, 3, z - 2, x + 1, 5, z + 1, "red", r=.6).box(x, 3, z - 2, x + 1, 3, z + 1, "white")
    # head: round, helmeted, thrilled
    v.rbox(7, 18, 3, 22, 28, 14, "lime", r=4.2)
    v.ell(15, 20, 4, 5.4, 2.8, 2, "cream", only="lime")
    eyes(v, 8, 21, "neonviolet", blush="pink")
    v.decal(12, 20, 17, 20, "ink").decal(13, 19, 16, 19, "neonpink").decal(14, 20, 15, 20, "white")
    v.box(7, 25, 3, 22, 28, 14, "purple", only="lime").box(7, 25, 2, 22, 25, 14, "gold", only="purple")
    v.rbox(12, 27, 2, 17, 30, 5, "gold", r=1.2).box(13, 28, 1, 16, 29, 2, "neonyellow")
    for x in (9, 20):
        v.box(x, 28, 8, x, 30, 8, "forest").box(x - 1, 30, 7, x + 1, 31, 9, "neonviolet")
    # things that fell through with it
    for x, z, h, c in ((4, 6, 6, "neoncyan"), (15, 23, 7, "neonpink")):
        v.box(x, 3, z, x, h, z, "gold").box(x - 1, h + 1, z - 1, x + 1, h + 3, z + 1, c)
    v.box(14, 3, 18, 16, 5, 20, "gemgreen")
    return surprise(v, "neonviolet", "neonblue", "neonorange")


def collapsar_rhino():
    v = rift(Vox("collapsar_rhino", "Collapsar Rhino", "Singularity", 30, 32, 27))
    v.use("ash", "slate", "gunmetal", "ink", "void", "silver", "white", "ivory", "pink", "gold", "bronze", "crimson", "neonorange", "neonyellow", "neonwhite", "neonred", "gemgold")
    # pillars for legs, gold ankle rings
    for z in (12, 20):
        v.rbox(7, 3, z, 11, 9, z + 4, "slate", r=1.3, mx=True).box(7, 6, z, 11, 6, z + 4, "gold", mx=True, only="slate")
        for x in (7, 9, 11):
            v.put(x, 3, z, "ivory", mx=True)
    # body: hide in heavy armour plates, light leaking between them
    v.rbox(6, 7, 11, 23, 18, 25, "slate", r=4.5)
    for z in (15, 20):
        v.box(6, 7, z, 23, 18, z, "neonorange", only="slate")
    v.box(6, 15, 11, 23, 18, 14, "gunmetal", only="slate").box(6, 15, 16, 23, 18, 19, "gunmetal", only="slate").box(6, 15, 21, 23, 18, 25, "gunmetal", only="slate")
    v.box(6, 14, 11, 23, 14, 25, "bronze", only="slate")
    for z in (12, 17, 22):
        v.put(6, 12, z, "gold", mx=True).put(6, 10, z, "gold", mx=True)
    # a collapsing star riding in a golden cradle on its back
    v.box(14, 19, 17, 15, 21, 19, "gold")
    v.box(10, 19, 16, 11, 20, 20, "gold", mx=True)
    v.ell(15, 26, 18, 4.6, 4.6, 4.6, "void")
    ring(v, 15, 26, 18, 6.6, 1.1, "neonorange")
    ring(v, 15, 26, 18, 5.6, .8, "neonyellow")
    ring(v, 15, 26, 17, 4.9, .7, "neonyellow", axis="z", only="").box(9, 26, 11, 20, 26, 24, "neonwhite", only="neonyellow")
    # head low, ready to charge
    v.box(14, 11, 9, 15, 14, 11, "slate")
    v.rbox(7, 8, 1, 22, 20, 8, "slate", r=3.4)
    v.rbox(9, 7, 0, 20, 12, 4, "gunmetal", r=1.8)
    v.box(11, 10, 0, 11, 10, 0, "void", mx=True).box(12, 8, 0, 17, 8, 0, "void")
    eyes(v, 7, 13, "neonorange", h=4, blush=None)
    v.box(7, 17, 1, 11, 18, 2, "ash", mx=True)
    v.decal(8, 11, 8, 12, "neonred", mx=True)
    # horns: the great one glows hotter toward its tip
    for y, a, b, z0, z1, c in ((13, 13, 16, 0, 2, "bronze"), (14, 13, 16, 0, 2, "gold"), (15, 13, 16, 0, 2, "neonorange"), (16, 13, 16, 0, 1, "neonorange"), (17, 14, 15, 0, 1, "neonorange"),
                              (18, 14, 15, 0, 1, "neonyellow"), (19, 14, 15, 0, 1, "neonyellow"), (20, 14, 15, 0, 0, "neonwhite"), (21, 14, 15, 0, 0, "neonwhite")):
        v.box(a, y, z0, b, y, z1, c)
    v.box(13, 20, 3, 16, 21, 5, "gold").box(14, 22, 3, 15, 23, 4, "neonorange").box(14, 24, 3, 15, 24, 3, "neonyellow")
    # ears, tail
    for x0, y in ((6, 19), (5, 20), (5, 21), (5, 22)):
        v.box(x0, y, 5, x0 + 2, y, 7, "slate", mx=True)
    v.box(6, 20, 5, 6, 21, 5, "pink", mx=True)
    v.box(14, 12, 25, 15, 14, 26, "ash").box(14, 8, 26, 15, 13, 26, "ash").box(13, 6, 26, 16, 8, 26, "neonorange")
    # rubble lifting off the ground around it
    for x, z, h, c in ((3, 7, 6, "ash"), (26, 9, 8, "neonviolet"), (3, 19, 9, "neonviolet"), (26, 19, 6, "ash")):
        v.use(c, "neonviolet").box(x, 3, z, x, h - 1, z, "neonorange").rbox(x - 1, h, z - 1, x + 1, h + 2, z + 1, c if c != "ash" else "gunmetal", r=.8)
    v.box(14, 9, 16, 16, 11, 18, "gemgold")
    return surprise(v, "neonorange", "neonyellow", "bronze")


def last_claw():
    v = rift(Vox("last_claw", "The Last Claw", "Singularity", 30, 32, 27), ((3, 4, 5, 9), (26, 4, 24, 9)))
    v.use("ink", "void", "plum", "purple", "gold", "bronze", "silver", "steel", "white", "ivory", "red", "neonred", "neonviolet", "neonpink", "neoncyan", "neonyellow", "neonorange", "neonwhite",
          "pink", "azure", "aqua", "honey", "lime", "glass", "gemgold")
    # cabinet: a stout base with a face, coin slot, buttons and a prize door
    v.rbox(5, 3, 5, 24, 5, 22, "gold", r=1.5)
    v.rbox(6, 5, 6, 23, 13, 21, "plum", r=1.6)
    v.box(6, 12, 6, 23, 13, 21, "gold", only="plum").box(6, 6, 6, 23, 6, 21, "purple", only="plum")
    eyes(v, 8, 8, "neonorange", h=4, blush=None)
    v.decal(13, 7, 16, 8, "void").decal(13, 8, 13, 8, "ivory").decal(16, 8, 16, 8, "ivory").decal(14, 7, 15, 7, "neonpink")
    v.decal(7, 7, 7, 7, "pink", mx=True)
    for z in (9, 13, 17):
        v.box(6, 8, z, 6, 10, z + 1, "neonviolet", mx=True)
    # the control shelf: stick, two buttons
    v.box(8, 12, 3, 21, 12, 5, "gold").box(9, 13, 4, 9, 15, 4, "silver").box(8, 16, 3, 10, 17, 5, "neonred")
    v.box(16, 13, 4, 17, 13, 4, "neoncyan").box(19, 13, 4, 20, 13, 4, "neonyellow")
    # the pit: a black hole lying flat, prizes circling the rim
    for r, c in ((7.4, "rust"), (6.6, "neonorange"), (5.4, "neonyellow"), (4.4, "void")):
        v.cyl("y", 15, 13.5, 14, 14, r, c)
    for x, z, c, d in ((9, 11, "azure", "aqua"), (20, 10, "pink", "white"), (10, 18, "lime", "white"), (19, 18, "honey", "red")):
        v.rbox(x - 1, 15, z - 1, x + 1, 17, z + 1, c, r=.9).box(x - 1, 16, z - 1, x + 1, 16, z + 1, d, only=c)
    v.put(20, 16, 9, "ink")
    # gold corner posts and glass at the back only, so the inside shows
    for x, z in ((7, 7), (7, 20)):
        v.box(x, 14, z, x, 24, z, "gold", mx=True)
    # roof with a marquee, on the four posts
    v.rbox(5, 25, 5, 24, 27, 22, "plum", r=1.5).box(5, 25, 5, 24, 25, 22, "gold", only="plum")
    for i, x in enumerate(range(6, 24, 2)):
        v.box(x, 26, 5, x, 26, 5, ("neonyellow", "neonpink", "neoncyan")[i % 3])
        v.box(x, 26, 22, x, 26, 22, ("neonyellow", "neonpink", "neoncyan")[i % 3])
    v.box(14, 28, 12, 15, 28, 14, "gold")
    v.cyl("z", 15, 29.4, 12, 14, 2.6, "neonorange").cyl("z", 15, 29.4, 12, 14, 1.4, "void")
    v.box(7, 28, 13, 8, 29, 14, "neonviolet", mx=True).box(7, 30, 13, 7, 30, 13, "neonwhite", mx=True)
    # the claw itself, closing round the last star
    v.box(12, 24, 11, 17, 24, 15, "steel").box(14, 22, 13, 15, 24, 13, "silver")
    v.rbox(12, 21, 11, 17, 22, 15, "gold", r=1)
    for x, z in ((11, 13), (18, 13)):
        v.box(x, 18, z, x, 21, z, "silver").put(x + (1 if x < 15 else -1), 17, z, "silver")
    v.box(14, 18, 16, 15, 21, 16, "silver")
    sprite(v, 12, 16, 12, ["..yy..", "yywwyy", ".ywwy.", ".yyyy.", ".y..y."], {"y": "neonyellow", "w": "neonwhite"}, 3)
    # what has not been won yet, waiting outside: tickets, coins, a capsule
    v.box(3, 3, 14, 4, 5, 16, "gold").box(3, 6, 14, 4, 6, 16, "neonyellow")
    v.box(25, 3, 13, 26, 3, 18, "neonpink").box(25, 4, 14, 26, 4, 17, "white")
    v.ell(15, 4.4, 3.4, 2.4, 2.4, 2.2, "neoncyan", clip=(3, 7)).box(12, 5, 1, 17, 7, 5, "white", only="neoncyan")
    v.box(14, 7, 13, 16, 9, 15, "gemgold")
    return surprise(v, "neonorange", "neonviolet", "neoncyan")


ALL = [horizon_hamster, eclipse_wolf, gravity_pangolin, quasar_raven, gobble_hole, wormhole_worm, collapsar_rhino, last_claw]
