"""The eight Cosmic toys: animals and playthings from outer space, on the finer end-game grid (art/source/fine.py).

The Core sits in the body, below the neck, so heads, planets, boosters and riders are what fall."""
import math

from fine import base, eyes, spots, sprite
from toys_high import ring, surprise, tube
from voxlib import Vox

STAR = ["..y..", "..y..", "yyyyy", ".yyy.", ".y.y."]
SPARK = [".y.", "yyy", ".y."]


def space(v, stars, ground="midnight", deep="cobalt"):
    """A patch of night sky for a floor, with a few stars let into it."""
    base(v, ground, deep)
    v.use("neonwhite", "neoncyan", "neonyellow")
    for n, (x, z) in enumerate(stars):
        v.put(x, 2, z, ("neonwhite", "neoncyan", "neonyellow")[n % 3])
    return v


def moon(v, x, y, z, r, c, dark, pits=True):
    """A small cratered world."""
    v.use(c, dark).ell(x, y, z, r, r, r, c)
    if pits:
        for a, b, e in ((-.5, .4, -.8), (.55, -.1, -.8), (-.1, -.6, -.75), (.9, .3, .2), (-.9, -.2, .3), (.2, .95, .1)):
            v.ell(x + a * r, y + b * r, z + e * r, r * .32, r * .32, r * .32, dark, only=c)
    return v


def orbit_elephant():
    v = space(Vox("orbit_elephant", "Orbit Elephant", "Cosmic", 30, 32, 27), ((5, 5), (24, 4), (4, 14), (25, 17), (9, 4), (21, 23), (6, 22)))
    v.use("lilac", "purple", "plum", "pink", "blush", "white", "ivory", "gold", "amber", "cobalt", "azure", "aqua", "neonpink", "gemblue")
    # sturdy legs with painted toes
    for z in (12, 19):
        v.rbox(8, 3, z, 12, 9, z + 4, "lilac", r=1.5, mx=True)
        for x in (8, 10, 12):
            v.box(x, 3, z, x, 3, z, "ivory", mx=True)
    v.rbox(7, 7, 11, 22, 17, 24, "lilac", r=4.5)
    # a parade blanket: plum, gold hem, moons and tassels
    v.box(7, 9, 14, 22, 17, 21, "plum", only="lilac")
    v.box(7, 9, 14, 22, 10, 21, "gold", only="plum").box(7, 9, 14, 22, 17, 14, "gold", only="plum").box(7, 9, 21, 22, 17, 21, "gold", only="plum")
    for z in (15, 17, 19):
        v.box(7, 8, z, 7, 8, z, "neonpink", mx=True)
    v.box(7, 13, 17, 7, 14, 18, "neonyellow", mx=True)
    v.box(14, 12, 24, 15, 13, 25, "lilac").box(14, 8, 25, 15, 12, 25, "lilac").box(14, 7, 25, 15, 7, 25, "purple")
    # the head on a neck of its own
    v.box(14, 12, 9, 15, 14, 11, "lilac")
    v.rbox(6, 9, 2, 23, 22, 9, "lilac", r=4)
    v.rbox(9, 21, 3, 20, 23, 8, "lilac", r=1.5)
    # great ears, pink inside with a darker rim
    for x, y, a, b, z, c in ((4, 18, 4.2, 5.4, 7.5, "purple"), (3.6, 13, 3.6, 4.2, 7.5, "purple"), (4, 18, 3, 4.1, 6.4, "pink"), (3.6, 13.4, 2.4, 3.4, 6.4, "pink")):
        v.ell(x, y, z, a, b, 1.2, c, mx=True, only=None if c == "purple" else "")
        if c == "pink":
            v.ell(x, y, 7, a, b, 1.0, c, mx=True, only="purple")
    v.box(5, 14, 6, 6, 17, 7, "lilac", mx=True)
    eyes(v, 8, 13, "neoncyan")
    # a jewelled browband
    v.box(6, 20, 1, 23, 20, 9, "gold", only="lilac").decal(14, 20, 15, 21, "neonpink")
    # tusks, and the trunk curling up round a star
    tube(v, [(10, 10.5, 2.5), (9, 8.5, 1), (8, 8.6, .8)], [1.1, .9, .7], "ivory", mx=True)
    tube(v, [(15, 13, 2), (15, 9.5, 1.4), (15, 6.4, 1.6), (18.5, 5, 1.6), (21, 7, 1.6)], [2.1, 1.7, 1.4, 1.2, 1.1], "lilac")
    for y in (8, 10, 12):
        v.box(13, y, 0, 16, y, 1, "purple", only="lilac")
    sprite(v, 19, 8, 1, STAR, {"y": "neonyellow"}, 2)
    # the ringed planet on a golden stand
    v.box(14, 23, 5, 15, 23, 6, "gold")
    v.ell(15, 27.8, 6.4, 4.4, 4.2, 4.4, "azure")
    v.box(8, 29, 0, 22, 29, 13, "aqua", only="azure").box(8, 26, 0, 22, 26, 13, "cobalt", only="azure").box(8, 24, 0, 22, 24, 13, "cobalt", only="azure")
    ring(v, 15, 27.5, 6.5, 5.9, .75, "neonyellow")
    v.box(10, 27, 6, 19, 27, 6, "amber", only="")
    # two moons on arms from the saddle
    tube(v, [(7.5, 14, 18), (4, 16, 19), (3.5, 20, 19)], .8, "gold")
    moon(v, 3.6, 22.4, 19, 2.6, "neoncyan", "azure")
    tube(v, [(22.5, 14, 18), (26, 17, 19), (26.5, 22, 19)], .8, "gold")
    moon(v, 26.4, 24.6, 19, 2.6, "pink", "neonpink")
    v.box(13, 10, 16, 16, 12, 18, "gemblue")
    return surprise(v, "neonpink", "azure", "neoncyan")


def rocket_otter():
    v = space(Vox("rocket_otter", "Rocket Otter", "Cosmic", 30, 32, 27), ((5, 6), (24, 5), (4, 20), (25, 21), (8, 3), (20, 24)))
    v.use("cocoa", "brown", "tan", "cream", "ivory", "white", "cloud", "slate", "steel", "silver", "red", "crimson", "orange",
          "gold", "ink", "neonorange", "neonyellow", "neoncyan", "gemaqua")
    # lift-off smoke
    for x, z, r in ((6, 17, 3.2), (24, 17, 3.2), (15, 21, 3.4), (10, 22, 2.6), (20, 22, 2.6)):
        v.ell(x, 3.6, z, r, 2.2, r, "cloud", clip=(3, 6))
    # feet, body, flight suit
    v.rbox(9, 3, 7, 13, 5, 13, "cocoa", r=1.4, mx=True)
    v.box(9, 3, 7, 13, 3, 7, "tan", mx=True)
    v.rbox(9, 5, 9, 20, 15, 18, "brown", r=3.5)
    v.box(8, 5, 8, 21, 11, 19, "white", only="brown")
    v.box(8, 11, 8, 21, 11, 19, "red", only="white").box(8, 6, 8, 21, 6, 19, "red", only="white")
    v.box(14, 5, 8, 15, 11, 9, "gold", only="white")
    v.decal(10, 8, 11, 9, "neoncyan").decal(18, 8, 18, 9, "red").decal(19, 8, 19, 9, "neoncyan")
    # arms: one holds a clam, one salutes
    tube(v, [(9.5, 12, 12), (7, 10, 9), (9.5, 9, 7)], [1.7, 1.5, 1.4], "white")
    tube(v, [(9.5, 9, 7), (10.5, 9, 6.4)], 1.5, "cocoa")
    v.ell(12.2, 9.4, 5.4, 2.4, 1.9, 1.6, "orange").box(9, 9, 3, 15, 9, 7, "ivory", only="orange").put(12, 9, 3, "neoncyan")
    tube(v, [(20.5, 12, 12), (24.4, 11.6, 10), (26.4, 14, 9)], [1.7, 1.4, 1.3], "white")
    v.ell(26.8, 15.6, 8.6, 1.8, 1.8, 1.8, "cocoa")
    # tail
    tube(v, [(15, 6, 18), (15, 5, 22), (18, 6.5, 24)], [2.6, 2.1, 1.2], "cocoa")
    # head with a muzzle, whiskers, round ears
    v.box(14, 15, 12, 15, 17, 14, "brown")
    v.rbox(6, 17, 7, 23, 28, 19, "brown", r=4.5)
    v.rbox(4, 24, 12, 7, 28, 14, "cocoa", r=1.4, mx=True).box(5, 25, 11, 6, 26, 11, "tan", mx=True)
    v.ell(15, 19.5, 8, 6.2, 3.6, 2.4, "cream")
    v.rbox(12, 18, 4, 17, 21, 7, "cream", r=1.4)
    eyes(v, 8, 20, "neonorange")
    v.box(13, 21, 3, 16, 22, 5, "ink").put(14, 22, 3, "white")
    v.box(14, 19, 4, 15, 19, 4, "ink").box(14, 18, 4, 15, 18, 4, "white")
    v.box(11, 20, 5, 11, 20, 5, "ink", mx=True)
    # flying helmet, goggles pushed up
    v.box(6, 25, 7, 23, 28, 19, "red", only="brown").box(6, 25, 7, 23, 25, 19, "crimson", only="red")
    v.box(14, 25, 6, 15, 28, 19, "white", only="red")
    v.rbox(8, 26, 5, 13, 29, 7, "gold", r=1.2, mx=True).box(9, 27, 5, 12, 28, 5, "neoncyan", mx=True).put(9, 28, 5, "white").put(17, 28, 5, "white")
    v.box(13, 27, 6, 16, 27, 6, "gold")
    # the jet pack: twin boosters on short struts, flames under them
    v.rbox(11, 8, 18, 18, 14, 20, "slate", r=1).box(13, 10, 21, 16, 12, 21, "neoncyan")
    v.box(6, 10, 20, 11, 12, 21, "gold", mx=True)
    v.cyl("y", 3.6, 22.5, 8, 17, 2.7, "silver", mx=True)
    v.cyl("y", 3.6, 22.5, 10, 10, 2.7, "red", mx=True, only="silver").cyl("y", 4.5, 20, 15, 15, 2.7, "red", mx=True, only="silver")
    v.cyl("y", 3.6, 22.5, 18, 19, 2.3, "red", mx=True).cyl("y", 4.5, 20, 20, 20, 1.5, "red", mx=True).cyl("y", 4.5, 20, 21, 22, .8, "gold", mx=True)
    v.cyl("y", 3.6, 22.5, 7, 7, 2.0, "slate", mx=True)
    v.cyl("y", 3.6, 22.5, 5, 6, 1.9, "neonorange", mx=True).cyl("y", 4.5, 20, 4, 4, 1.2, "neonyellow", mx=True)
    v.box(3, 8, 25, 4, 12, 25, "crimson", mx=True)
    v.box(14, 8, 12, 16, 10, 14, "gemaqua")
    return surprise(v, "neoncyan", "orange", "neonyellow")


def nebula_narwhal():
    v = space(Vox("nebula_narwhal", "Nebula Narwhal", "Cosmic", 30, 32, 27), ((4, 5), (25, 6), (5, 21), (24, 22), (14, 3), (21, 3)))
    v.use("midnight", "cobalt", "purple", "plum", "neonviolet", "neonpink", "neonlilac", "pink", "lilac", "aqua", "white", "ivory", "gold", "gemviolet")
    # nebula clouds it swims out of
    for x, y, z, r, c in ((4.6, 4, 9, 3, "plum"), (25, 4, 8, 3, "purple"), (5, 4, 18, 3.4, "purple"), (25, 4, 18, 3.4, "plum"), (15, 3.6, 22, 3.6, "purple"),
                          (10, 3.4, 5, 2.2, "neonviolet"), (26, 3.4, 12.5, 1.8, "neonpink"), (4, 3.4, 13, 1.8, "neonpink"), (20, 3.4, 5, 2.2, "neonviolet")):
        v.ell(x, y, z, r, r * .66, r, c, clip=(3, 5))
    v.rbox(11, 3, 9, 18, 4, 16, "plum", r=1.5)
    v.box(14, 5, 12, 15, 6, 14, "neonviolet")
    # big round body: night blue over a pale belly, a galaxy down each side
    v.ell(15, 14, 13, 10.6, 8.4, 10.4, "cobalt")
    v.ell(15, 9, 12, 9.2, 4.4, 9.8, "lilac", only="cobalt")
    for y in (7, 9):
        v.box(8, y, 0, 21, y, 11, "ivory", only="lilac")
    for x0, y0, z0, r, c in ((25, 15, 12, 4.6, "purple"), (25, 15, 12, 3.4, "neonviolet"), (25.6, 15, 12, 2.1, "neonpink"), (25.8, 15.2, 12, 1.1, "neonwhite"),
                             (22, 19, 16, 2.6, "purple"), (23, 11, 7, 2.0, "purple")):
        v.ell(x0, y0, z0, r, r * .8, r * 1.2, c, only="cobalt", mx=True)
    for x, y, z in ((9, 20, 8), (12, 21, 16), (7, 18, 7), (6, 17, 17), (11, 20, 19), (8, 14, 5)):
        spots(v, "cobalt", "neonwhite", ((x + .5, y + .5, z + .5),), .9)
        spots(v, "cobalt", "neoncyan", ((29.5 - x, y + .5, z + 1.5),), .9)
    eyes(v, 7, 12, "neonpink", blush="pink")
    v.decal(13, 11, 16, 11, "midnight").decal(13, 12, 13, 12, "midnight").decal(16, 12, 16, 12, "midnight")
    # flippers and fluke on thin roots
    v.box(4, 9, 11, 5, 10, 13, "cobalt", mx=True)
    v.use("azure").rbox(1, 7, 11, 4, 9, 17, "azure", r=1.2, mx=True)
    v.box(14, 12, 22, 15, 14, 25, "cobalt")
    tube(v, [(15, 13, 25), (15, 15, 25)], [1.5, 1.3], "cobalt")
    tube(v, [(15, 15.5, 25), (10, 18, 25), (5, 17, 25)], [1.4, 2.1, .9], "azure", mx=True)
    # the horn: twisted ivory and light, tipped with a star, on a collar
    v.cyl("y", 15, 9, 21, 22, 2.6, "gold")
    for y in range(23, 28):
        v.box(14, y, 8, 15, y, 9, "ivory" if y % 2 else "neoncyan")
    v.box(13, 23, 8, 16, 23, 9, "ivory").box(14, 23, 7, 15, 23, 10, "ivory")
    sprite(v, 12, 27, 7, ["...y..", "..yy..", "yyyyyy", ".yyyy.", ".y..y."], {"y": "neonyellow"}, 2)
    # planets drifting in the cloud
    for x, z, y, c, d in ((3.5, 4.5, 7, "pink", "neonpink"), (26, 21, 8, "aqua", "azure")):
        v.box(int(x), 1, int(z), int(x), y - 2, int(z), "gold")
        moon(v, x, y + .5, z + .5, 2.5, c, d)
    v.box(14, 1, 12, 16, 3, 14, "gemviolet")
    return surprise(v, "neonviolet", "neonpink", "neoncyan")


def moonbeam_koala():
    v = space(Vox("moonbeam_koala", "Moonbeam Koala", "Cosmic", 30, 32, 27), ((5, 5), (23, 4), (25, 20), (4, 18), (19, 3), (10, 23)))
    v.use("slate", "steel", "cloud", "white", "ink", "pink", "blush", "honey", "amber", "gold", "neonyellow", "neonwhite", "lilac", "purple",
          "cobalt", "azure", "aqua", "gunmetal", "gemgold")
    # cloud bank under the moon
    for x, z, r in ((9, 17, 4), (21, 17, 4), (15, 20, 4.6), (15, 14, 4), (5.5, 13, 2.6), (24.5, 13, 2.6)):
        v.ell(x, 4, z, r, 2.8, r, "white", clip=(3, 7))
    # a crescent moon as tall as the toy, craters down its back
    v.cyl("z", 16, 17, 15, 20, 14, "neonyellow")
    v.cyl("z", 9.5, 19.5, 15, 20, 11.2, None)
    v.cyl("z", 16, 17, 15, 15, 14, "honey", only="neonyellow").cyl("z", 16, 17, 20, 20, 14, "honey", only="neonyellow")
    for x, y, r in ((25, 13, 1.9), (22, 7.4, 1.6), (27, 19, 1.4), (15, 5, 1.2), (25, 24, 1.3)):
        v.cyl("z", x, y, 15, 15, r, "amber", only="honey").cyl("z", x, y, 20, 20, r, "amber", only="honey")
    # what hangs from its upper tip: a little star lamp
    v.box(15, 29, 17, 16, 30, 18, "neonyellow")
    # koala sitting in the curve
    v.rbox(8, 7, 7, 19, 15, 16, "slate", r=3.5)
    v.ell(13.8, 11, 7.4, 3.9, 3.9, 1.8, "cloud", only="slate")
    v.rbox(6, 6, 4, 10, 8, 9, "slate", r=1.4).rbox(16, 6, 4, 20, 8, 9, "slate", r=1.4)
    v.box(7, 7, 4, 9, 7, 4, "pink").box(17, 7, 4, 19, 7, 4, "pink")
    # arms: one round the moon, one holding a bottle of starlight
    tube(v, [(19, 13, 11), (22, 13, 11), (23.6, 12, 13)], [1.9, 1.6, 1.4], "steel")
    tube(v, [(8.5, 13, 10), (6, 11, 7), (8, 11, 5)], [1.9, 1.6, 1.4], "steel")
    v.rbox(8, 10, 2, 11, 13, 5, "aqua", r=1).box(9, 11, 2, 10, 12, 2, "neonyellow").box(9, 14, 3, 10, 15, 4, "gold")
    # sleepy head, enormous fluffy ears
    v.box(13, 16, 9, 14, 17, 11, "slate")
    v.rbox(5, 18, 4, 22, 28, 13, "slate", r=4)
    for x in (4.2, 23.8):
        v.ell(x, 26, 9, 4.0, 4.2, 1.8, "steel").ell(x, 25.6, 7.6, 2.6, 2.8, 1.4, "blush")
    for x, y in ((1, 24), (2, 23), (3, 22)):
        v.box(x, y, 8, x, y, 9, "white").box(27 - x, y, 8, 27 - x, y, 9, "white")
    v.use("neoncyan")
    for x0 in (7, 17):   # eyes shut, long lashes
        v.decal(x0, 22, x0 + 3, 22, "ink").paint(x0, 23, "ink").paint(x0 + 3, 23, "ink").paint(x0 - 1 if x0 == 7 else x0 + 4, 21, "ink")
    v.decal(6, 20, 8, 20, "blush").decal(19, 20, 21, 20, "blush")
    v.rbox(12, 20, 2, 15, 24, 4, "ink", r=1.2).put(12, 23, 2, "white").put(13, 23, 2, "white")
    v.decal(12, 19, 15, 19, "gunmetal")
    # nightcap with a moon bobble
    v.box(6, 26, 4, 21, 28, 13, "purple", only="slate").box(5, 26, 3, 22, 26, 13, "white", only="purple")
    tube(v, [(13.5, 28, 9), (10, 30.4, 9), (6, 30.6, 7)], [3.2, 1.6, 1.1], "purple")
    v.use("neonlilac").ell(4.4, 30, 5.6, 1.7, 1.7, 1.7, "neonwhite")
    for x, y in ((9, 27), (17, 27), (13, 27)):
        v.paint(x, y, "neonyellow")
    v.box(12, 9, 11, 14, 11, 13, "gemgold")
    return surprise(v, "neonyellow", "aqua", "lilac")


def comet_corgi():
    v = space(Vox("comet_corgi", "Comet Corgi", "Cosmic", 30, 32, 27), ((5, 5), (24, 5), (4, 12), (25, 14), (9, 3), (21, 3)))
    v.use("orange", "rust", "white", "ivory", "cream", "ink", "pink", "blush", "azure", "cobalt", "aqua", "neonblue", "neoncyan", "neonwhite", "glass",
          "gold", "silver", "slate", "red", "neonorange", "gemblue")
    # the comet: icy rock, burning tail streaming up and back
    v.box(13, 3, 8, 16, 4, 12, "silver").rbox(11, 3, 7, 18, 3, 13, "slate", r=1)
    v.ell(15, 8.6, 9.6, 7.6, 4.8, 6.6, "azure")
    v.ell(15, 7.0, 9, 7.8, 2.4, 6.8, "cobalt", only="azure")
    for x, y, z in ((9, 9, 5), (20, 10, 6), (22, 8, 10), (8, 8, 12), (13, 6, 3.6), (18, 6.5, 4)):
        spots(v, "azure", "aqua", ((x, y, z),), 1.7)
        spots(v, "cobalt", "aqua", ((x, y, z),), 1.7)
    for x, s, c in ((15, 1.0, "neonblue"), (9.6, .8, "neoncyan"), (20.4, .8, "neoncyan")):
        tube(v, [(x, 9, 14), (x, 11, 20), (x + (x - 15) * .3, 15, 25)], [3.6 * s, 2.5 * s, .9], c)
    tube(v, [(15, 9.6, 15), (15, 12, 21)], [1.9, 1.1], "neonwhite")
    # corgi: loaf of a body, stubby legs, paws over the front
    v.rbox(9, 13, 6, 20, 19, 18, "orange", r=3)
    v.box(9, 13, 6, 20, 14, 18, "white", only="orange").rbox(11, 13, 5, 18, 18, 7, "white", r=1.5)
    v.rbox(9, 11, 3, 12, 14, 6, "white", r=1.2, mx=True).box(10, 11, 3, 11, 11, 3, "pink", mx=True)
    v.rbox(7, 11, 14, 10, 14, 18, "orange", r=1.4, mx=True).box(7, 11, 14, 10, 11, 18, "white", mx=True, only="orange")
    v.ell(15, 18.5, 19, 1.9, 1.9, 1.6, "white")
    # space collar, then the head inside a glass bubble rim
    v.box(14, 19, 8, 15, 20, 10, "orange")
    v.cyl("y", 15, 9.5, 19, 19, 5.4, "silver", only="").cyl("y", 15, 9.5, 19, 19, 3, "gold", only="silver")
    v.rbox(6, 21, 4, 23, 28, 14, "orange", r=3.4)
    v.box(13, 24, 3, 16, 29, 14, "white", only="orange")
    v.ell(15, 22.6, 5, 7.4, 3.0, 2.6, "white", only="orange")
    v.rbox(11, 21, 2, 18, 24, 5, "ivory", r=1.4)
    eyes(v, 7, 23, "neonblue")
    v.box(13, 24, 1, 16, 25, 2, "ink").put(13, 25, 1, "white")
    v.box(12, 22, 2, 17, 22, 2, "ink").box(14, 21, 1, 15, 22, 2, "pink").box(14, 20, 1, 15, 20, 2, "pink")
    # tall ears on their own roots
    for x0, x1, y in ((5, 9, 27), (4, 9, 28), (4, 8, 29), (4, 7, 30), (4, 6, 31)):
        v.box(x0, y, 8, x1, y, 10, "rust", mx=True)
    v.box(5, 28, 7, 7, 29, 8, "blush", mx=True).box(5, 30, 8, 6, 30, 8, "blush", mx=True)
    # antenna headset
    v.box(3, 23, 8, 5, 26, 11, "red", mx=True).box(2, 24, 9, 2, 25, 10, "neonorange", mx=True)
    v.box(2, 26, 9, 2, 29, 9, "silver").put(2, 30, 9, "neonorange")
    # a tag with a bone
    v.box(14, 17, 4, 15, 18, 4, "gold")
    # sparks shed by the comet
    for x, y, z in ((4, 7, 6), (25, 9, 6), (25, 6, 20), (4, 9, 20)):
        v.box(x, 3, z, x, y, z, "silver")
        sprite(v, x - 1, y, z, SPARK, {"y": "neonwhite" if x < 10 else "neoncyan"}, 1)
    v.box(13, 7, 8, 16, 9, 10, "gemblue")
    return surprise(v, "neoncyan", "orange", "neonwhite")


def moo_saucer():
    v = space(Vox("moo_saucer", "Moo Saucer", "Cosmic", 30, 32, 27), ((5, 3), (25, 22), (4, 23)), "green", "forest")
    v.use("silver", "steel", "gunmetal", "slate", "purple", "neonviolet", "neonmint", "neoncyan", "neonpink", "neonyellow", "neonred", "mint", "lime", "ink", "white",
          "pink", "blush", "cream", "gold", "brown", "tan", "red", "glass", "gemgreen")
    # a meadow: fence, flowers, crop circle
    v.cyl("y", 15, 13, 2, 2, 8.6, "lime").cyl("y", 15, 13, 2, 2, 7, "green").cyl("y", 15, 13, 2, 2, 5.5, "lime")
    for x in (3, 7, 22, 26):
        v.box(x, 3, 21, x, 6, 21, "tan")
    v.box(3, 5, 21, 7, 5, 21, "white").box(22, 5, 21, 26, 5, 21, "white").box(3, 3, 21, 7, 3, 21, "white").box(22, 3, 21, 26, 3, 21, "white")
    for x, z, c in ((4, 7, "red"), (25, 8, "neonyellow"), (6, 16, "pink"), (24, 15, "red"), (22, 4, "pink"), (8, 4, "neonyellow")):
        v.box(x, 3, z, x, 3, z, "forest").put(x, 4, z, c)
    # light beam: glowing rings on four thin rails
    for a, b in ((9, 7), (20, 7), (9, 18), (20, 18)):
        v.box(a, 3, b, a, 5 if b == 7 else 13, b, "neonmint")
    v.cyl("y", 15, 13, 3, 3, 6.4, "neonmint").cyl("y", 15, 13, 3, 3, 5.2, "mint", only="neonmint")
    # the cow, halfway up, legs out, very surprised
    v.box(14, 4, 12, 15, 6, 13, "neonmint").box(14, 13, 12, 15, 16, 14, "neonmint")
    v.rbox(10, 7, 9, 19, 12, 17, "white", r=2.2)
    spots(v, "white", "ink", ((10, 10, 14), (19.5, 11, 11), (15, 12.6, 15), (18.6, 8, 16.5)), 1.9)
    for x, z in ((8, 10), (8, 15)):
        v.box(x, 7, z, x + 2, 8, z + 1, "white", mx=True).box(x - 1, 7, z, x - 1, 8, z + 1, "ink", mx=True)
    v.rbox(10, 9, 4, 19, 15, 9, "white", r=2)
    v.box(10, 13, 6, 12, 15, 9, "ink", only="white").box(17, 15, 5, 19, 15, 9, "ink", only="white")
    v.rbox(11, 9, 2, 18, 11, 4, "blush", r=1).box(13, 10, 2, 13, 10, 2, "ink", mx=True)
    v.decal(11, 12, 12, 14, "ink").decal(17, 12, 18, 14, "ink").paint(11, 14, "white").paint(17, 14, "white")
    v.box(8, 13, 6, 9, 14, 7, "blush", mx=True)
    v.box(14, 7, 5, 15, 8, 6, "gold")
    # the saucer: three tiers, a skirt of lamps
    v.cyl("y", 15, 13, 17, 17, 7.4, "gunmetal").cyl("y", 15, 13, 17, 17, 4.6, "neonmint")
    v.cyl("y", 15, 13, 18, 18, 10.6, "steel").cyl("y", 15, 13, 19, 20, 13, "silver").cyl("y", 15, 13, 21, 21, 10.6, "steel").cyl("y", 15, 13, 22, 22, 7.6, "purple")
    for k in range(12):
        a = math.pi * (k + .5) / 6
        x, z = int(15 + 12.1 * math.cos(a)), int(13 + 12.1 * math.sin(a))
        v.box(x, 19, z, x, 20, z, ("neonpink", "neonyellow", "neoncyan")[k % 3])
    ring(v, 15, 21.6, 13, 9.4, .7, "neonviolet", only="")
    # the pilot, a green plush with one antenna, in an open glass dome
    v.rbox(12, 23, 10, 17, 24, 15, "purple", r=1)
    v.rbox(10, 24, 9, 19, 30, 16, "lime", r=2.6)
    v.decal(11, 26, 13, 28, "ink", mx=True).paint(11, 28, "white").paint(16, 28, "white").paint(13, 26, "neoncyan").paint(18, 26, "neoncyan")
    v.decal(13, 25, 16, 25, "forest").decal(10, 25, 10, 25, "pink", mx=True)
    v.box(14, 30, 12, 14, 31, 12, "forest").box(13, 31, 11, 15, 31, 13, "neonpink")
    v.box(8, 25, 11, 9, 26, 12, "lime", mx=True)
    v.box(10, 22, 6, 19, 24, 6, "glass").box(8, 22, 7, 9, 24, 7, "glass", mx=True).box(7, 22, 8, 7, 23, 9, "glass", mx=True)
    v.box(14, 3, 21, 14, 7, 21, "tan").box(12, 7, 20, 17, 9, 20, "gold").box(13, 8, 20, 16, 8, 20, "ink")
    v.box(14, 9, 12, 16, 10, 14, "gemgreen")
    return surprise(v, "neonmint", "pink", "neonviolet")


def starglider_manta():
    v = space(Vox("starglider_manta", "Starglider Manta", "Cosmic", 30, 32, 27), ((5, 5), (24, 6), (5, 20), (24, 20), (15, 3), (15, 24)))
    v.use("cobalt", "midnight", "azure", "aqua", "white", "ivory", "lilac", "purple", "pink", "gold", "neoncyan", "neonblue", "neonpink", "neonviolet", "neonwhite", "neonyellow", "gemaqua")
    # stardust fountain that carries it
    v.cyl("y", 15, 13, 3, 3, 5.6, "purple").cyl("y", 15, 13, 3, 3, 4, "neonviolet", only="purple")
    for y, r, c in ((4, 2.8, "neonviolet"), (5, 2.3, "neonpink"), (6, 1.9, "neonpink"), (7, 1.6, "neonwhite"), (8, 1.6, "neonwhite")):
        v.cyl("y", 15, 13, y, y, r, c)
    for x, z, h in ((7, 9, 5), (23, 10, 7), (9, 19, 6), (21, 20, 5)):
        v.box(x, 3, z, x, h, z, "gold")
        sprite(v, x - 1, h, z, SPARK, {"y": "neonyellow"}, 1)
    # plump diamond body
    v.ell(15, 13.5, 12, 8.6, 5.2, 9.6, "cobalt")
    v.ell(15, 10.6, 11, 8, 3.6, 9, "white", only="cobalt")
    for z in (4, 6, 8):   # gills
        v.box(10, 9, z, 11, 10, z, "lilac", mx=True, only="white")
    # wings sweeping up, lit along the edge, each on a joint of its own
    v.box(5, 13, 10, 7, 15, 13, "cobalt", mx=True)
    for x, y, z0, z1 in ((5, 15, 7, 16), (4, 17, 7, 17), (3, 19, 8, 18), (2, 21, 9, 19), (1, 23, 11, 20), (0, 25, 14, 21)):
        v.box(x, y, z0, x + 2, y + 2, z1, "cobalt", mx=True)
        v.box(x, y, z0, x + 1, y + 1, z0, "neoncyan", mx=True)
        v.box(x, y, z1, x, y + 2, z1, "neonblue", mx=True)
    v.box(0, 27, 15, 1, 28, 21, "neoncyan", mx=True)
    for x, y, z in ((3, 21, 13), (5, 17, 12), (2, 24, 16), (4, 19, 16)):
        v.box(x, y, z, x + 1, y + 1, z + 1, "neonwhite", mx=True, only="cobalt")
    # galaxy swirl on the back
    for x, z, r, c in ((15, 13, 5, "purple"), (15, 13, 3.4, "neonviolet"), (15, 13, 2, "neonpink"), (15, 13, 1, "neonwhite")):
        v.ell(x, 18, z, r, 2.4, r, c, only="cobalt")
    tube(v, [(9, 17.5, 9), (12, 18.5, 7), (17, 18, 7.4)], .8, "aqua", only="cobalt")
    # the smiling face
    v.rbox(8, 12, 1, 21, 18, 6, "cobalt", r=2.6)
    v.box(8, 12, 1, 21, 13, 6, "white", only="cobalt")
    eyes(v, 9, 14, "neoncyan", w=3, h=4, blush="pink")
    v.decal(13, 13, 16, 13, "midnight")
    # curled head fins
    tube(v, [(9, 17, 4), (7, 20, 3), (8.5, 22.4, 2.6)], [1.6, 1.4, 1.0], "azure", mx=True)
    v.box(7, 22, 1, 9, 23, 3, "neonpink", mx=True)
    # a long tail with a comet on the end
    tube(v, [(15, 14, 20), (15, 16, 23.4), (15, 22, 24.4)], [1.6, 1.2, 1.0], "azure")
    v.ell(15, 25, 24, 2.7, 2.7, 2.4, "neonyellow").ell(15, 25, 22, 1.4, 1.4, 1, "neonwhite", only="neonyellow")
    # a tiny sailor: a star asleep on its back
    v.box(14, 19, 12, 15, 20, 13, "gold")
    v.box(14, 20, 11, 15, 21, 13, "neonyellow")
    sprite(v, 11, 20, 11, ["...yy...", "...yy...", "yyyyyyyy", ".yiyyiy.", "..yyyy..", ".yyyyyy.", ".yyyyyy."], {"y": "neonyellow", "i": "ink"}, 3)
    v.box(14, 1, 12, 16, 3, 14, "gemaqua")
    return surprise(v, "neoncyan", "neonviolet", "neonpink")


def galaxy_giraffe():
    v = space(Vox("galaxy_giraffe", "Galaxy Giraffe", "Cosmic", 30, 32, 27), ((5, 5), (24, 4), (4, 13), (25, 23), (9, 23), (21, 3)))
    v.use("honey", "amber", "purple", "plum", "neonviolet", "neonpink", "cream", "ivory", "ink", "white", "pink", "cocoa", "gold", "azure", "aqua", "slate", "silver", "red",
          "cobalt", "neonyellow", "gemviolet")
    # long legs with planet-dust socks, a small body set back
    for z in (14, 21):
        v.box(9, 3, z, 11, 9, z + 2, "honey", mx=True).box(9, 3, z, 11, 4, z + 2, "plum", mx=True).box(9, 5, z, 11, 5, z + 2, "neonpink", mx=True)
    v.rbox(8, 8, 13, 21, 15, 24, "honey", r=3.2)
    v.box(9, 8, 14, 20, 8, 23, "cream", only="honey")
    # patches: each a small window into space
    for x, y, z, r in ((22, 12.5, 15, 2.2), (22, 11, 20, 2.3), (19, 16, 21, 2), (12, 16, 18, 2.0), (15, 12, 25, 2.2), (21, 15.5, 18, 1.5)):
        for q, c, on in ((r, "plum", "honey"), (r * .74, "neonviolet", "plum"), (r * .4, "neonpink", "neonviolet")):
            spots(v, on, c, ((x, y, z), (30 - x, y, z)), q)
    tube(v, [(15, 13, 24), (15, 10, 25.4), (15, 8, 25.4)], [1, .8, .8], "honey")
    v.rbox(14, 5, 24, 16, 7, 26, "neonpink", r=1)
    # the neck, half the height of the toy, patched too, in a striped scarf
    tube(v, [(15, 13, 15), (15, 24, 9.5)], [2.6, 1.7], "honey")
    for x, y, z in ((17.4, 20.4, 11), (12.6, 18, 12), (17.4, 16.4, 13.6), (13.4, 21.4, 9), (15.6, 16.6, 10.6)):
        spots(v, "honey", "plum", ((x, y, z),), 1.7)
        spots(v, "plum", "neonviolet", ((x, y, z),), 1.0)
    v.rbox(11, 13, 11, 18, 14, 18, "red", r=2)
    v.box(16, 7, 11, 18, 13, 12, "red").box(16, 8, 11, 18, 8, 12, "white").box(16, 11, 11, 18, 11, 12, "white").put(17, 9, 11, "neonyellow")
    # head, muzzle, horns tipped with stars
    v.rbox(9, 22, 5, 20, 28, 12, "honey", r=2.4)
    v.rbox(11, 22, 2, 18, 24, 6, "cream", r=1.3)
    v.put(12, 24, 2, "cocoa", mx=True).box(13, 22, 2, 16, 22, 2, "cocoa")
    eyes(v, 10, 24, "neonpink", w=3, h=4, blush=None)
    v.decal(9, 23, 9, 23, "pink", mx=True)
    spots(v, "honey", "plum", ((9.6, 28.5, 11), (20.4, 28, 11), (15, 30, 9), (9, 24, 12), (21, 24, 12)), 1.5)
    v.box(5, 26, 9, 8, 27, 10, "honey", mx=True).box(4, 25, 9, 6, 26, 10, "honey", mx=True).box(5, 26, 8, 7, 26, 8, "pink", mx=True)
    v.box(11, 28, 9, 11, 30, 9, "amber", mx=True)
    v.box(10, 30, 8, 11, 31, 10, "neonyellow", mx=True)
    # a mane of light
    for y in range(16, 29, 2):
        z = int(max(k for k in range(27) if v.g[14, y, k])) + 1
        v.box(14, y, z, 15, y + 1, z, "neonviolet" if y % 4 else "neonpink")
    # a telescope on a tripod beside it, and the galaxy it has found
    v.box(3, 3, 6, 3, 9, 6, "silver").box(1, 3, 4, 1, 4, 4, "silver").box(1, 5, 5, 3, 5, 5, "silver").box(1, 4, 4, 1, 5, 5, "silver")
    tube(v, [(4, 9.5, 9), (3.4, 12, 4), (3.2, 13, 2)], [1.0, 1.4, 1.8], "azure")
    v.box(1, 12, 0, 5, 14, 0, "neoncyan", only="azure").box(1, 11, 3, 5, 13, 4, "gold", only="azure")
    v.box(26, 3, 9, 26, 12, 9, "gold")
    v.cyl("z", 26, 15, 8, 9, 3.4, "plum").cyl("z", 26, 15, 8, 8, 2.5, "neonviolet").cyl("z", 26, 15, 8, 8, 1.2, "neonwhite")
    v.put(27, 17, 8, "neonpink").put(24, 13, 8, "neonpink").put(28, 14, 8, "neonpink").put(24, 16, 8, "neonpink")
    v.box(14, 10, 18, 16, 12, 20, "gemviolet")
    return surprise(v, "neonviolet", "amber", "neonpink")


ALL = [orbit_elephant, rocket_otter, nebula_narwhal, moonbeam_koala, comet_corgi, moo_saucer, starglider_manta, galaxy_giraffe]
