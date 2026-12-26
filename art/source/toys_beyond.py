"""The first toys past Divine. Original designs, in the Toybox Chunk
style (docs/reference/toy-style.md). The Core sits inside each body; the big props around it fall."""
import math
from voxlib import Vox
from toys_high import tube, ring, surprise, centres


def star(v, x, y, z, c, arm=1):
    """A four-pointed star facing the front."""
    v.box(x - arm, y, z, x + arm, y, z, c)
    v.box(x, y - arm, z, x, y + arm, z, c)
    return v


def zodiac_ram():
    v = Vox("zodiac_ram", "Zodiac Ram", "Astral", 22, 24, 18).plinth(1, 1, 20, 16)
    v.use("white", "cloud", "cream", "gold", "amber", "navy", "ink", "lilac", "neonyellow", "neoncyan", "peach", "gemgold")
    v.rbox(3, 1, 3, 18, 2, 14, "navy", r=3)
    for x, z in ((4, 4), (8, 3), (15, 4), (17, 9), (5, 12), (13, 14)):
        v.put(x, 2, z, "neonyellow")
    for z in (6, 11):
        v.box(7, 3, z, 8, 5, z + 1, "cream", mx=True).box(7, 3, z, 8, 3, z + 1, "gold", mx=True)
    # woolly body in clumps
    v.rbox(6, 6, 6, 15, 9, 14, "white", r=2)
    for x, y, z in ((5.5, 8, 9), (5.5, 8, 13), (8, 8.6, 14), (10.9, 8.4, 15), (6, 7, 11)):
        v.ell(x, y, z, 2.0, 2.0, 2.0, "cloud", mx=True)
    v.box(10, 10, 8, 11, 10, 9, "cloud")
    # big chibi head
    v.rbox(6, 11, 2, 15, 19, 9, "cream", r=2.6)
    v.face(8, 13, blush=True)
    v.rbox(9, 11, 1, 12, 12, 2, "peach", r=0.6).box(10, 12, 1, 11, 12, 1, "ink")
    v.ell(11, 19.5, 6, 4.2, 2.2, 3.6, "white")
    star(v, 10, 18, 1, "neonyellow", 1)
    v.box(10, 18, 2, 11, 18, 2, "neonyellow")
    # great curled horns, one each side on a thin root
    horn = [(6, 18, 6), (3, 20, 6), (1.5, 17, 6), (2, 13.5, 6), (4, 13, 5), (4.6, 15, 4.5)]
    tube(v, horn, [1.0, 1.6, 1.7, 1.4, 1.1, 0.8], "gold", mx=True)
    for x, y in ((2, 19), (1, 15), (3, 13)):
        v.put(x, y, 6, "amber", mx=True)
    # a ring of little stars on a golden spire behind
    v.box(10, 8, 15, 11, 21, 15, "gold")
    ring(v, 11, 19, 15.5, 5.6, 0.8, "neoncyan", axis="z")
    for x, y in ((11, 23), (5, 19), (16, 19), (7, 15), (14, 23)):
        star(v, x, y - 0 if y < 23 else 22, 15, "neonyellow", 1)
    v.box(10, 8, 9, 11, 9, 10, "gemgold")
    return surprise(v, "lilac", "neonyellow", "peach")


def magma_rex():
    v = Vox("magma_rex", "Magma Rex", "Primal", 22, 24, 20).plinth(1, 1, 20, 18)
    v.use("crimson", "red", "orange", "amber", "cream", "ink", "tire", "dusk", "white", "gold", "neonyellow", "neonpink", "gemgold")
    # cracked rock with lava running through
    v.rbox(2, 1, 2, 19, 2, 17, "tire", r=4)
    for a, b in (((3, 2, 4), (10, 2, 9)), ((18, 2, 6), (13, 2, 10)), ((6, 2, 16), (10, 2, 12)), ((16, 2, 16), (12, 2, 12))):
        tube(v, [(a[0] + .5, 2.5, a[2] + .5), (b[0] + .5, 2.5, b[2] + .5)], 0.7, "orange")
    # stout legs, body and belly
    v.rbox(5, 3, 7, 8, 7, 12, "crimson", r=1.2, mx=True)
    v.box(5, 3, 6, 5, 3, 6, "white", mx=True).box(7, 3, 6, 7, 3, 6, "white", mx=True)
    v.rbox(6, 6, 7, 15, 11, 14, "red", r=2.6)
    v.box(8, 6, 7, 13, 10, 7, "cream")
    for y in (7, 9):
        v.box(8, y, 7, 13, y, 7, "amber")
    v.box(10, 12, 9, 11, 13, 10, "crimson")
    # tiny arms
    tube(v, [(6.5, 9, 8), (3.5, 8, 5), (3.5, 9.5, 3.5)], 1.0, "red", mx=True)
    v.put(3, 10, 3, "white", mx=True)
    # heavy tail
    tube(v, [(11, 8, 14), (11, 5, 17), (16, 4, 18), (19, 7, 17)], [2.4, 1.7, 1.2, 0.8], "red")
    # huge head with an open grin
    v.rbox(5, 14, 3, 16, 22, 12, "red", r=2.6)
    v.rbox(5, 13, 2, 16, 15, 7, "crimson", r=1)
    for x in (7, 9, 12, 14):
        v.put(x, 15, 2, "white")
    v.face(7, 18, blush=False)
    v.box(6, 21, 3, 9, 21, 4, "crimson", mx=True)
    # lava spines from brow to tail
    for x, y, z in ((10, 23, 6), (10, 23, 10), (10, 19, 13), (10, 11, 13), (10, 10, 13)):
        v.box(x, y, z, x + 1, min(23, y + 1), z, "neonyellow")
    # a cracking egg beside it
    v.ell(17.5, 5, 4.5, 2.6, 3.2, 2.6, "cream")
    v.box(16, 7, 2, 19, 7, 3, "neonpink", only="cream")
    v.box(17, 1, 4, 18, 2, 5, "cream")
    v.box(10, 9, 10, 11, 10, 11, "gemgold")
    return surprise(v, "neonyellow", "orange", "amber")


def trench_turtle():
    v = Vox("trench_turtle", "Trench Turtle", "Abyssal", 22, 24, 20).plinth(1, 1, 20, 18)
    v.use("navy", "dusk", "teal", "mint", "sky", "purple", "lilac", "ink", "white", "cream", "neoncyan", "neonviolet", "neonyellow", "gemaqua")
    # sea floor, weeds and bubbles
    v.rbox(2, 1, 2, 19, 2, 17, "dusk", r=4)
    tube(v, [(3.5, 3, 14), (2.5, 7, 15), (3.5, 11, 14.5)], [1.1, 0.8, 0.6], "teal")
    tube(v, [(18.5, 3, 15), (19.5, 6, 14), (18.5, 9, 14.5)], [1.0, 0.8, 0.6], "mint")
    # flippers
    v.rbox(2, 3, 5, 6, 4, 8, "teal", r=1, mx=True)
    v.rbox(2, 3, 13, 6, 4, 16, "teal", r=1, mx=True)
    # shell: a deep dome with glowing plates
    v.ell(11, 6, 12, 7.6, 7.6, 5.6, "navy", clip=(4, 13))
    v.rbox(4, 4, 6, 17, 5, 17, "purple", r=3)
    for x, y, z in ((7, 12, 10), (13, 12, 10), (10, 13, 13), (5, 9, 11), (15, 9, 11), (8, 10, 16), (13, 10, 16)):
        v.box(x, y, z, x + 1, y, z + 1, "neoncyan", only="navy")
    # corals growing on top, each on a thin stem
    for x, z, h, c in ((7, 13, 17, "neonviolet"), (13, 14, 18, "neoncyan"), (10, 10, 16, "neonviolet")):
        v.box(x, 12, z, x, h, z, "lilac")
        v.ell(x + .5, h + 1.4, z + .5, 1.8, 1.8, 1.8, c)
    # big sleepy head in front
    v.box(10, 8, 4, 11, 9, 7, "mint")
    v.rbox(5, 7, 0, 16, 15, 3, "mint", r=2.4)
    v.rbox(8, 7, 0, 13, 9, 1, "cream", r=0.8)
    v.face(8, 10)
    # an angler lantern dangling over the brow
    v.box(10, 15, 2, 11, 19, 2, "teal").box(10, 20, 0, 11, 20, 2, "teal").box(10, 19, 0, 11, 19, 0, "teal")
    v.rbox(9, 16, 0, 12, 18, 1, "neonyellow", r=0.8)
    for x, y, z in ((2, 9, 4), (19, 8, 5)):
        tube(v, [(x + .5, 3, z + .5), (x + .5, y, z + .5)], 0.6, "lilac")
        v.ell(x + .5, y + 1, z + .5, 1.6, 1.4, 1.6, "neonviolet")
    for x, y, z in ((3, 14, 8), (18, 15, 10)):
        v.box(x, 3, z, x, y, z, "teal")
        v.ell(x + .5, y + 1, z + .5, 1.3, 1.3, 1.3, "sky")
    v.box(10, 7, 10, 11, 8, 11, "gemaqua")
    return surprise(v, "neoncyan", "neonviolet", "sky")


ALL = [zodiac_ram, magma_rex, trench_turtle]
