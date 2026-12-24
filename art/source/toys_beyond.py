"""One toy for each rarity past Divine (Astral to Singularity). Original designs, in the Toybox Chunk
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


def sundial_golem():
    v = Vox("sundial_golem", "Sundial Golem", "Eternal", 22, 24, 18).plinth(1, 1, 20, 16)
    v.use("cloud", "slate", "dusk", "cream", "gold", "amber", "copper", "pink", "blush", "ink", "white", "neonpink", "neonyellow", "gemviolet")
    v.rbox(3, 1, 3, 18, 2, 14, "slate", r=3)
    for x in (4, 7, 14, 17):
        v.put(x, 2, 3, "neonpink")
    # stone legs and body with a clock in the chest
    v.rbox(6, 3, 7, 9, 6, 11, "cloud", r=1, mx=True)
    v.rbox(5, 7, 6, 16, 12, 13, "cloud", r=2)
    v.box(10, 13, 8, 11, 13, 9, "gold")
    v.cyl("z", 11, 10.5, 5, 6, 3.6, "gold")
    v.cyl("z", 11, 10.5, 5, 5, 2.7, "cream", only="gold")
    v.box(10, 10, 5, 10, 12, 5, "ink").box(10, 10, 5, 12, 10, 5, "ink")
    # floating fists on thin golden arms
    tube(v, [(6, 12, 9), (3, 10, 8), (3, 8, 6)], 0.8, "gold", mx=True)
    v.rbox(1, 4, 3, 4, 8, 7, "slate", r=1.2, mx=True)
    v.box(1, 6, 3, 4, 6, 3, "neonpink", mx=True)
    # head with a mossy brow
    v.rbox(6, 14, 5, 15, 20, 12, "cream", r=2)
    v.face(8, 16)
    v.box(6, 20, 5, 15, 20, 7, "copper")
    # the sundial hat: a wide plate, its gnomon and hour stones
    v.cyl("y", 11, 9, 21, 21, 6.2, "amber")
    v.cyl("y", 11, 9, 21, 21, 4.6, "gold", only="amber")
    v.box(10, 22, 7, 11, 23, 8, "neonyellow").box(10, 22, 9, 11, 22, 10, "neonyellow")
    for x, z in ((6, 9), (15, 9), (11, 4), (11, 14)):
        v.put(x, 22, z, "neonpink")
    # two hourglasses on the shoulders
    for y, r, c in ((15, 2.0, "gold"), (16, 1.4, "pink"), (17, 0.8, "cream"), (18, 1.4, "pink"), (19, 2.0, "gold")):
        v.cyl("y", 3.5, 10, y, y, r, c, mx=True)
    v.box(3, 13, 9, 3, 14, 10, "gold", mx=True).box(4, 13, 9, 6, 13, 10, "gold", mx=True)
    v.box(10, 9, 9, 11, 10, 10, "gemviolet")
    return surprise(v, "neonpink", "amber", "blush")


def checker_cat():
    v = Vox("checker_cat", "Checker Cat", "Paradox", 22, 24, 18).plinth(1, 1, 20, 16)
    v.use("white", "cloud", "ink", "tire", "dusk", "slate", "pink", "blush", "steel", "neonviolet", "neoncyan", "neonpink", "gemviolet")
    for x in range(3, 19):
        for z in range(3, 15):
            v.put(x, 1, z, "white" if (x // 2 + z // 2) % 2 else "tire")
    # sitting body, split down the middle
    v.rbox(6, 2, 6, 15, 8, 13, "white", r=3)
    v.box(10, 9, 9, 11, 10, 9, "cloud")
    v.box(11, 2, 6, 15, 8, 13, "dusk", only="white")
    v.rbox(6, 2, 3, 8, 6, 6, "cloud", r=1)
    v.rbox(13, 2, 3, 15, 6, 6, "slate", r=1)
    tube(v, [(14, 4, 13), (18, 5, 15), (18.5, 8, 15), (16.5, 9.5, 15)], [1.3, 1.1, 1.0, 0.9], "dusk")
    v.put(16, 10, 15, "neonpink")
    # huge head, one side each way round
    v.rbox(5, 11, 4, 16, 19, 12, "white", r=2.6)
    v.box(11, 11, 4, 16, 19, 12, "dusk", only="white")
    for y, x0, x1 in ((20, 5, 8), (21, 5, 7), (22, 5, 6)):
        v.box(x0, y, 7, x1, y, 9, "white")
        v.box(21 - x1, y, 7, 21 - x0, y, 9, "dusk")
    v.box(6, 20, 7, 6, 21, 7, "pink", mx=True)
    v.decal(7, 14, 8, 16, "neonviolet", mx=True)
    v.paint(7, 16, "white").paint(13, 16, "white")
    v.decal(10, 13, 11, 13, "pink")
    v.box(4, 13, 6, 4, 13, 6, "steel", mx=True)
    v.box(10, 9, 8, 11, 10, 9, "neoncyan")
    v.box(8, 9, 6, 13, 9, 8, "neoncyan")
    # its own opposite, floating on a thin post
    v.box(1, 1, 11, 1, 16, 11, "steel")
    v.rbox(0, 17, 9, 3, 21, 13, "tire", r=1.2)
    v.decal(0, 18, 0, 19, "white").decal(3, 18, 3, 19, "white")
    v.box(0, 22, 11, 0, 22, 11, "tire").box(3, 22, 11, 3, 22, 11, "tire")
    # a portal ring the other side
    v.box(19, 1, 8, 19, 15, 8, "steel")
    ring(v, 20, 17.5, 8.5, 1.4, 0.7, "neonviolet", axis="z")
    v.box(10, 6, 9, 11, 7, 10, "gemviolet")
    return surprise(v, "neonviolet", "white", "slate")


def prism_peacock():
    v = Vox("prism_peacock", "Prism Peacock", "Infinite", 22, 24, 18).plinth(1, 1, 20, 16)
    v.use("blue", "navy", "teal", "sky", "white", "cream", "orange", "amber", "gold", "ink", "purple", "neonpink", "neonyellow", "neoncyan", "neonviolet", "gemaqua")
    v.rbox(4, 1, 4, 17, 2, 13, "purple", r=3)
    # the fan: rings of every colour behind, one inside the next
    for r, c in ((10.2, "neonpink"), (8.8, "amber"), (7.4, "neonyellow"), (6.0, "teal"), (4.6, "neoncyan"), (3.2, "neonviolet")):
        v.cyl("z", 11, 12.5, 12, 12, r, c)
    for x, y in ((11, 21), (4, 16), (17, 16), (5, 8), (16, 8), (7, 20), (14, 20)):
        v.box(x, y, 11, x, y + 1, 11, "gold")
        v.put(x, y, 10, "neoncyan")
    v.box(10, 3, 11, 11, 8, 12, "gold")
    # legs, plump body
    v.box(8, 3, 7, 8, 5, 8, "orange", mx=True).box(8, 3, 5, 9, 3, 6, "orange", mx=True)
    v.ell(11, 8, 8, 4.4, 3.8, 3.8, "blue")
    v.ell(11, 7.5, 5.5, 2.6, 2.6, 1.8, "sky")
    v.rbox(4, 6, 6, 6, 10, 10, "teal", r=1, mx=True)
    # neck and head
    v.box(10, 10, 6, 11, 12, 7, "blue")
    v.rbox(7, 13, 3, 14, 18, 9, "blue", r=2.4)
    v.face(8, 14, blush=True)
    v.rbox(10, 13, 1, 11, 14, 3, "orange", r=0.6)
    for x, h in ((8, 20), (10, 21), (13, 20)):
        v.box(x, 18, 6, x, h, 6, "navy")
        v.box(x, h, 6, x + (1 if x == 10 else 0), h + 1, 6, "neonyellow")
    v.box(10, 7, 8, 11, 8, 9, "gemaqua")
    return surprise(v, "neonpink", "neonyellow", "neoncyan")


def orbit_elephant():
    v = Vox("orbit_elephant", "Orbit Elephant", "Cosmic", 22, 24, 20).plinth(1, 1, 20, 18)
    v.use("navy", "dusk", "blue", "lilac", "purple", "pink", "blush", "white", "cream", "ink", "gold", "neoncyan", "neonpink", "neonyellow", "gemblue")
    v.rbox(2, 1, 2, 19, 2, 17, "navy", r=4)
    for x, z in ((3, 5), (6, 3), (16, 3), (18, 8), (4, 14), (15, 16), (9, 2)):
        v.put(x, 2, z, "neoncyan")
    # legs and round body with a saddle
    for z in (11, 15):
        v.box(6, 3, z, 8, 6, z + 2, "lilac", mx=True).box(6, 3, z, 8, 3, z + 2, "white", mx=True)
    v.rbox(5, 6, 11, 16, 13, 18, "lilac", r=3.2)
    v.box(10, 12, 10, 11, 13, 10, "lilac")
    v.box(5, 11, 11, 16, 13, 15, "purple", only="lilac")
    v.box(5, 10, 11, 16, 10, 15, "gold", only="lilac")
    # head, ears and a raised trunk
    v.rbox(6, 8, 3, 15, 16, 9, "lilac", r=2.8)
    v.rbox(1, 9, 6, 5, 16, 7, "pink", r=1.6, mx=True)
    v.box(2, 11, 5, 3, 14, 5, "blush", mx=True)
    v.face(7, 12, blush=True)
    v.box(8, 8, 2, 8, 9, 2, "cream", mx=True).box(8, 8, 1, 8, 8, 1, "cream", mx=True)
    tube(v, [(11, 11, 3), (11, 8, 1.4), (11, 6, 1.4)], [1.3, 1.1, 1.0], "lilac")
    tube(v, [(11, 16, 6), (11, 19, 6)], 1.2, "purple")
    # the ringed planet balanced on top
    v.ell(11, 19.8, 8, 4.2, 4.2, 4.2, "blue")
    v.box(6, 21, 3, 15, 21, 13, "neonpink", only="blue")
    ring(v, 11, 19.8, 8, 6.2, 0.8, "neonyellow")
    v.box(5, 20, 8, 16, 20, 8, "gold", only="")
    # two moons on arms from the saddle
    tube(v, [(6, 13, 13), (3, 15, 14), (2.5, 18, 14)], 1.0, "gold")
    v.ell(2.5, 19.5, 14, 2.0, 2.0, 2.0, "neoncyan")
    tube(v, [(16, 13, 13), (19, 16, 14), (19, 19, 13)], 1.0, "gold")
    v.ell(19, 20.5, 13, 1.7, 1.7, 1.7, "neonpink")
    v.box(10, 9, 13, 11, 10, 14, "gemblue")
    return surprise(v, "neonpink", "blue", "neoncyan")


def horizon_hamster():
    v = Vox("horizon_hamster", "Horizon Hamster", "Singularity", 22, 24, 20).plinth(1, 1, 20, 18)
    v.use("ink", "tire", "orange", "amber", "gold", "cream", "peach", "white", "brown", "gunmetal", "purple", "neonyellow", "neonviolet", "neonpink", "gemgold")
    v.rbox(3, 1, 4, 18, 2, 15, "tire", r=3)
    # the event horizon: a black disc in a burning ring, on a stand
    v.box(8, 2, 14, 13, 7, 15, "gunmetal")
    v.cyl("z", 11, 13.5, 14, 14, 8.6, "ink")
    ring(v, 11, 13.5, 14.5, 9.4, 1.0, "orange", axis="z")
    ring(v, 11, 13.5, 13.8, 7.8, 0.6, "neonyellow", axis="z", only="ink")
    # round hamster sitting in front of it
    v.rbox(6, 3, 5, 15, 8, 12, "amber", r=2.4)
    v.box(10, 9, 8, 11, 9, 9, "amber")
    v.ell(11, 6, 5.4, 3.4, 3.4, 1.6, "cream")
    v.box(6, 3, 3, 8, 4, 5, "peach", mx=True)
    v.rbox(5, 10, 4, 16, 18, 11, "amber", r=3)
    v.box(9, 12, 4, 12, 18, 4, "cream", only="amber")
    v.rbox(5, 17, 6, 7, 20, 8, "orange", r=1, mx=True)
    v.box(6, 18, 5, 6, 19, 6, "peach", mx=True)
    v.face(7, 13, blush=True)
    v.rbox(5, 11, 3, 8, 12, 4, "cream", r=0.8, mx=True)
    v.box(10, 12, 3, 11, 12, 4, "brown")
    # a star being pulled apart in its paws
    star(v, 10, 6, 2, "neonyellow", 2)
    v.box(10, 6, 3, 11, 7, 4, "neonyellow")
    # things spiralling in, each on a thin arm
    tube(v, [(6, 5, 12), (3, 7, 9), (2.5, 9, 7)], 1.0, "purple")
    v.ell(2.5, 10.5, 7, 1.9, 1.9, 1.9, "neonviolet")
    tube(v, [(15, 5, 12), (18, 6, 8), (19.5, 6, 6)], 1.0, "purple")
    v.ell(19.5, 7.5, 6, 1.6, 1.6, 1.6, "neonpink")
    v.box(10, 6, 9, 11, 7, 10, "gemgold")
    return surprise(v, "neonviolet", "orange", "neonyellow")


ALL = [zodiac_ram, magma_rex, trench_turtle, sundial_golem, checker_cat, prism_peacock, orbit_elephant, horizon_hamster]
