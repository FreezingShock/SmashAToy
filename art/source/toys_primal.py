"""The eight Primal toys: the first world, when everything was teeth, jungle and fire. Dark rock split by lava, with
one strong body colour each so eight beasts never blur together."""
import math
from fine import shade, spots
from toys_high import tube
from forever import rope, curve, face, cut, eye, finish
from realms import realm, lava, rocks, fern, cone, face_at, star


def toy(id, name, ground="basalt", deep="tire"):
    return realm(id, name, "Primal", ground, deep).use("neonorange", "neonyellow", "ember", "sand", "ash", "blush")


def magma_rex():
    v = toy("magma_rex", "Magma Rex")
    v.use("red", "crimson", "wine", "orange", "amber", "cream", "gold", "neonred", "gemgold", "pink")
    lava(v, "basalt", [(3, 5), (8, 9), (6, 15), (9, 22)], [(26, 8), (21, 12), (24, 18), (20, 22)], [(13, 3), (17, 6)])
    # thick legs with white claws
    v.rbox(7, 3, 9, 12, 9, 17, "red", r=2, mx=True)
    v.box(6, 3, 8, 12, 4, 13, "crimson", mx=True)
    for x in (6, 8, 10, 12):
        v.box(x, 3, 7, x, 4, 7, "ivory", mx=True)
    # body with a striped belly
    v.rbox(8, 7, 8, 21, 15, 19, "red", r=3.6)
    v.box(11, 7, 8, 18, 14, 9, "cream", only="red")
    for y in (8, 10, 12):
        v.box(11, y, 8, 18, y, 9, "amber", only="cream")
    # tail sweeping round to the right
    rope(v, [(15, 9, 18), (15, 6.5, 22), (21, 6, 22.5), (25.6, 9, 20), (26, 13, 18)], (3.4, 1.1), ("red", "red", "red", "crimson", "neonorange"))
    # tiny arms, enormous confidence
    rope(v, [(8.5, 12.5, 11), (5.6, 11, 8.5), (5.6, 12.6, 6)], (1.5, 1.2), ("red",), mx=True)
    v.box(4, 13, 5, 4, 14, 5, "ivory", mx=True).box(6, 13, 5, 6, 14, 5, "ivory", mx=True)
    # the head: jaw, glowing throat, snout, brow
    v.box(4, 16, 0, 25, 31, 20, None)
    v.box(14, 15, 12, 15, 17, 14, "red")
    v.rbox(8, 17, 3, 21, 19, 16, "crimson", r=1.8)
    v.box(9, 20, 4, 20, 20, 14, "neonorange")
    v.rbox(7, 21, 5, 22, 29, 18, "red", r=3.2)
    v.rbox(8, 21, 1, 21, 24, 8, "red", r=1.6)
    v.box(8, 20, 9, 21, 20, 16, "red")
    for x in (8, 10, 12):
        v.box(x, 20, 2, x, 20, 2, "ivory", mx=True)
    v.box(8, 19, 2, 8, 21, 2, "ivory", mx=True)
    for x in (9, 11, 13):
        v.box(x, 20, 3, x, 20, 3, "ivory", mx=True)
    v.box(11, 24, 1, 12, 24, 1, "wine", mx=True)
    face(v, 8, 25, "neonyellow", w=4, h=4, blush=None)
    v.box(7, 29, 4, 11, 29, 7, "crimson", mx=True)
    # lava plates from crown to tail
    for y, z, h in ((29, 8, 2), (29, 12, 2), (26, 18, 3), (21, 18, 3)):
        v.box(14, y, z, 15, min(31, y + h), z + 1, "neonyellow").box(13, y, z, 16, y + 1, z + 1, "neonorange")
    for y, z in ((13, 19), (9, 21)):
        v.box(14, y, z, 15, y + 1, z + 1, "neonorange")
    # an egg, hatching
    v.ell(24, 6.4, 5.4, 3.4, 4.2, 3.2, "cream")
    v.box(20, 8, 1, 28, 8, 9, "neonorange", only="cream")
    spots(v, "cream", "orange", ((22, 6, 3), (25.5, 5, 3), (26.5, 7, 6), (24, 10, 4)), 1.0)
    v.box(23, 11, 5, 24, 12, 5, "neonyellow")
    v.box(14, 1, 12, 16, 3, 14, "gemgold")
    v.box(14, 4, 12, 16, 6, 14, "red")
    return finish(v, "neonyellow", "neonorange", "amber")


def wardrum_triceratops():
    v = toy("wardrum_triceratops", "Wardrum Triceratops")
    v.use("jade", "pine", "mint", "orange", "honey", "red", "brown", "tan", "neonmint", "gemgreen", "cream")
    lava(v, "basalt", [(3, 20), (6, 15), (4, 9)], [(26, 22), (24, 16), (27, 12)])
    # sturdy body
    for z in (11, 19):
        v.rbox(8, 3, z, 11, 8, z + 3, "jade", r=1, mx=True).box(8, 3, z, 11, 3, z + 3, "cream", mx=True)
    v.rbox(8, 6, 10, 21, 15, 23, "jade", r=3.8)
    shade(v, "jade", "pine", None, 0.3)
    spots(v, "jade", "mint", ((10, 15, 17), (14, 16, 20), (19, 15, 18), (21, 12, 15), (8, 12, 20)), 1.6)
    rope(v, [(15, 9, 22), (15, 7, 25)], (2.4, 1.4), ("jade",))
    # the frill: a painted sun behind its head
    v.box(3, 9, 7, 26, 31, 12, None)
    v.cyl("z", 15, 20.5, 9, 11, 10.8, "orange").cyl("z", 15, 20.5, 9, 9, 8.6, "honey", only="orange")
    v.cyl("z", 15, 20.5, 9, 9, 7.4, "red", only="honey")
    v.box(0, 0, 8, 29, 12, 12, None, only="orange").box(0, 0, 8, 29, 12, 12, None, only="honey").box(0, 0, 8, 29, 12, 12, None, only="red")
    for k in range(9):
        a = math.radians(-8 + 196 * k / 8)
        x, y = 15 + 10.6 * math.cos(a), 20.5 + 10.2 * math.sin(a)
        v.ell(x, y, 10.5, 1.6, 1.6, 1.5, "neonyellow")
    v.box(14, 13, 11, 15, 14, 13, "jade")
    # face, beak and three horns
    v.rbox(8, 12, 3, 21, 21, 9, "jade", r=3)
    v.rbox(11, 11, 0, 18, 15, 5, "honey", r=1.5).box(12, 13, 0, 13, 13, 0, "brown", mx=True)
    face(v, 9, 16, "neonmint", w=4, h=4)
    v.box(14, 16, 1, 15, 17, 3, "ivory").box(14, 18, 1, 15, 18, 1, "ivory")
    rope(v, [(10.5, 20.5, 6), (9.4, 24, 4.4), (9, 28, 1.6)], (1.7, 0.8), ("ivory",), mx=True)
    v.box(9, 21, 4, 11, 21, 7, "brown", mx=True)
    # its war drum, hide laced over a log, and a bone to beat it with
    v.cyl("y", 24.5, 5, 3, 8, 3.5, "brown").cyl("y", 24.5, 5, 9, 9, 3.9, "red").cyl("y", 24.5, 5, 10, 10, 3.5, "cream")
    v.cyl("y", 24.5, 5, 3, 3, 3.9, "red")
    for x, z in ((21, 4), (24, 1), (27, 4)):
        v.box(x, 4, z, x, 8, z, "honey")
    v.box(22, 11, 4, 27, 11, 4, "ivory").box(27, 11, 3, 28, 11, 5, "ivory").box(21, 11, 3, 21, 11, 5, "ivory")
    fern(v, 5, 7)
    v.box(14, 1, 15, 16, 3, 17, "gemgreen")
    return finish(v, "neonmint", "honey", "orange")


def sabertooth_cub():
    v = toy("sabertooth_cub", "Sabertooth Cub")
    v.use("amber", "orange", "rust", "cocoa", "cream", "pink", "aqua", "gemgold", "honey", "sky")
    lava(v, "basalt", [(25, 3), (22, 8), (26, 14)], [(4, 22), (9, 20)])
    # a cub sitting up
    v.rbox(8, 3, 10, 21, 14, 20, "amber", r=3.8)
    v.box(12, 5, 10, 17, 13, 10, "cream")
    v.rbox(8, 3, 5, 12, 7, 11, "amber", r=1.6, mx=True)
    for x in (8, 10, 12):
        v.box(x, 3, 4, x, 4, 4, "ivory", mx=True)
    v.box(8, 5, 5, 12, 5, 5, "honey", mx=True)
    for y in (8, 11):
        v.box(8, y, 12, 9, y, 17, "cocoa", mx=True, only="amber").box(8, y, 18, 9, y + 1, 20, "cocoa", mx=True, only="amber")
    # tail up with a dark tuft
    rope(v, [(18, 6, 19), (22, 5, 22), (26, 8, 22), (26.4, 13, 21), (24.4, 17, 21)], (1.5, 1.8), ("amber", "amber", "cocoa", "amber", "cocoa", "amber", "cocoa"))
    # huge head
    cut(v, 4, 15, 3, 25, 15, 18, (14, 13, 15, 14), "amber")
    v.box(4, 16, 2, 25, 31, 18, None)
    v.rbox(5, 16, 6, 24, 27, 18, "amber", r=4)
    shade(v, "amber", None, "orange", box=(5, 16, 6, 24, 27, 18))
    v.ell(4.6, 19, 11, 2.2, 3.4, 3, "cream", mx=True)
    face(v, 8, 20, "aqua", w=4, h=5)
    v.rbox(9, 16, 3, 20, 20, 8, "cream", r=1.9)
    v.box(13, 19, 2, 16, 20, 3, "pink").box(14, 17, 3, 15, 18, 3, "cocoa")
    # the teeth it has to grow into
    v.box(10, 10, 3, 11, 17, 4, "ivory", mx=True).box(10, 9, 3, 10, 9, 3, "ivory", mx=True)
    # stripes on brow and cheeks
    v.box(14, 24, 5, 15, 28, 14, "cocoa", only="amber").box(14, 24, 5, 15, 28, 14, "cocoa", only="orange")
    for x in (10, 18):
        v.box(x, 26, 5, x + 1, 28, 11, "cocoa", only="orange").box(x, 26, 5, x + 1, 28, 11, "cocoa", only="amber")
    for y in (20, 23):
        v.box(5, y, 10, 5, y, 15, "cocoa", mx=True, only="amber")
    # round ears
    v.ell(7, 27.6, 12, 3.0, 3.0, 1.8, "amber", mx=True).ell(7, 27.6, 10.8, 1.8, 1.8, 1.0, "pink", mx=True)
    # a bone bigger than its lunch
    rope(v, [(4, 5, 6), (5, 5.4, 13)], (1.1, 1.1), ("ivory",))
    for x, y, z in ((3, 4.4, 5), (5, 5.6, 5), (4, 4.4, 14), (6, 5.8, 14)):
        v.ell(x, y, z, 1.5, 1.5, 1.5, "ivory")
    # a hot rock to nap beside
    rocks(v, ((23, 5, 4, 4),))
    v.box(24, 6, 5, 26, 6, 8, "neonorange", only="ash")
    fern(v, 4, 18)
    v.box(14, 1, 14, 16, 3, 16, "gemgold")
    return finish(v, "neonyellow", "orange", "pink")


def lavaback_stego():
    v = toy("lavaback_stego", "Lavaback Stego")
    v.use("plum", "purple", "lilac", "neonred", "neonrose", "gemviolet", "cream", "neonyellow")
    lava(v, "basalt", [(4, 4), (9, 7), (15, 4), (22, 6), (26, 3)], [(4, 21), (12, 23), (20, 21)])
    # body side on, so the plates make the outline
    for x in (13, 21):
        for z in (9, 16):
            v.rbox(x, 3, z, x + 3, 8, z + 3, "purple", r=1).box(x, 3, z, x + 3, 3, z + 3, "lilac")
    v.ell(18.5, 11.4, 14, 8.8, 7.0, 5.4, "purple")
    shade(v, "purple", "plum", None, 0.35, box=(9, 5, 0, 29, 18, 25))
    # tail with four spikes
    rope(v, [(25, 11, 14), (27.4, 13.5, 14), (28, 18, 14)], (2.4, 1.2), ("purple",))
    for y, z in ((18, 11), (18, 17), (21, 12), (21, 16)):
        rope(v, [(28, y - 1.5, 14), (28, y + .5, z)], (0.9, 0.8), ("ivory",))
    # leaves of cooling lava: two staggered rows, lit from inside, biggest in the middle
    def leaf(cx, y, half, tall, z, edge, core):
        for k in range(tall):
            t = (k + 0.5) / tall
            w = max(0, round(half * min(1, t * 2.4 + 0.3, (1 - t) * 2.2)))
            v.box(cx - w, y + k, z, cx + w, y + k, z + 1, edge)
            if w > 0 and 0 < k < tall - 1:
                v.box(cx - w + 1, y + k, z, cx + w - 1, y + k, z + 1, core)
    for cx, y, half, tall in ((15, 17, 3, 11), (22, 16, 2, 9)):
        leaf(cx, y, half, tall, 16, "ember", "neonred")
    for cx, y, half, tall in ((11, 14, 2, 7), (18, 17, 3, 11), (25, 14, 2, 8)):
        leaf(cx, y, half, tall, 12, "neonorange", "neonyellow")
    # head low, turned to look at you
    v.box(0, 5, 0, 10, 21, 17, None).box(11, 5, 0, 13, 20, 6, None)
    v.box(9, 8, 9, 11, 9, 10, "purple")
    v.rbox(1, 5, 3, 10, 13, 11, "purple", r=2.8)
    shade(v, "purple", "plum", None, 0.2, box=(1, 5, 3, 10, 13, 11))
    v.rbox(3, 5, 0, 8, 7, 4, "cream", r=1.2).box(4, 7, 0, 4, 7, 0, "plum").box(7, 7, 0, 7, 7, 0, "plum")
    face_at(v, 6, 8, gap=2, w=3, h=4, iris="neonrose", blush=None)
    v.box(1, 7, 4, 2, 7, 4, "blush", only="plum").box(9, 7, 4, 10, 7, 4, "blush", only="plum")
    leaf(5, 14, 1, 4, 6, "neonorange", "neonyellow")
    fern(v, 5, 17, h=5)
    v.box(17, 1, 13, 19, 3, 15, "gemviolet")
    return finish(v, "neonorange", "neonrose", "lilac")


def cliffwing_ptero():
    v = toy("cliffwing_ptero", "Cliffwing Ptero")
    v.use("rust", "azure", "sky", "cobalt", "coral", "orange", "yellow", "amber", "brown", "tan", "cream", "aqua", "gemblue", "lime", "moss")
    lava(v, "basalt", [(3, 8), (7, 4), (13, 3)], [(27, 9), (23, 4)])
    # the cliff, narrowing to a perch
    v.rbox(6, 3, 8, 23, 4, 22, "ash", r=3).rbox(8, 6, 9, 21, 9, 21, "rust", r=3)
    v.rbox(8, 5, 9, 21, 6, 21, "rust", r=3).rbox(9, 7, 10, 20, 7, 20, "moss", r=2)
    for x, z in ((9, 8), (18, 8), (21, 13)):
        v.box(x, 3, z, x + 1, 6, z, "moss")
    # nest with two eggs in front
    v.cyl("y", 8, 6, 3, 5, 4.2, "brown").cyl("y", 8, 6, 5, 5, 3.0, "tan", only="brown")
    v.ell(6.6, 6.6, 6, 1.6, 2.3, 1.6, "aqua").ell(9.8, 6.4, 5.6, 1.5, 2.0, 1.5, "cream")
    # feet, body
    v.box(14, 8, 14, 15, 9, 15, "amber").box(12, 8, 12, 13, 8, 15, "amber", mx=True)
    v.rbox(10, 9, 11, 19, 17, 19, "azure", r=3.2)
    v.box(12, 10, 11, 17, 16, 11, "sky")
    # wings spread wide: finger bone on top, sunset skin below
    for x in range(0, 11):
        t = (10 - x) / 10
        top = 14 + round(9 * math.sin(t * 1.75))
        low = 9 + round(5 * t) + (0 if (x % 4) else -1)
        v.box(x, low, 15, x, top, 15, "orange" if x in (3, 7) else "coral", mx=True)
        v.box(x, top - 1, 14, x, top + 1, 16, "cobalt", mx=True)
    v.box(3, 24, 13, 4, 27, 14, "yellow", mx=True)
    # head: long straight bill, longer crest
    v.box(8, 18, 0, 21, 31, 25, None)
    v.box(14, 17, 13, 15, 19, 14, "azure")
    v.rbox(9, 19, 9, 20, 26, 17, "azure", r=2.8)
    shade(v, "azure", None, "cobalt", box=(9, 19, 9, 20, 26, 17))
    face(v, 10, 21, "yellow", w=3, h=4)
    v.rbox(12, 19, 6, 17, 22, 9, "yellow", r=1)
    v.box(13, 19, 2, 16, 21, 6, "yellow").box(14, 19, 0, 15, 20, 2, "yellow").box(13, 19, 2, 16, 19, 8, "amber")
    rope(v, [(15, 25, 13), (15, 28, 17), (15, 30.5, 23)], (2.0, 1.1), ("cobalt", "orange", "orange", "neonorange"))
    fern(v, 25, 17, h=5)
    v.box(14, 1, 14, 16, 3, 16, "gemblue")
    return finish(v, "sky", "neonorange", "yellow")


def jungleback_bronto():
    v = toy("jungleback_bronto", "Jungleback Bronto", "moss", "forest")
    v.use("aqua", "teal", "azure", "cream", "brown", "cocoa", "lime", "green", "forest", "neoncyan", "sky", "red", "tan", "gemaqua", "pink", "yellow")
    # a lagoon at its feet
    v.rbox(3, 2, 3, 13, 2, 11, "sky", r=4, only="moss").rbox(5, 2, 5, 11, 2, 9, "neoncyan", r=3, only="sky")
    # great body side on
    for x in (12, 22):
        for z in (9, 16):
            v.rbox(x, 3, z, x + 3, 8, z + 3, "aqua", r=1).box(x, 3, z, x + 3, 3, z + 3, "cream")
    v.ell(19, 11.4, 14, 8.8, 5.4, 6.0, "aqua")
    shade(v, "aqua", "teal", None, 0.3, box=(9, 4, 0, 29, 18, 25))
    rope(v, [(25, 10, 15), (27.6, 7, 19), (25, 5, 23), (19, 4.4, 24)], (2.6, 1.0), ("aqua",))
    # neck
    rope(v, [(13, 12.6, 13), (9.2, 15, 11.6), (8, 20, 10.6), (8, 22, 10)], (3.1, 2.0), ("aqua",))
    # head
    v.box(0, 22, 0, 16, 31, 18, None)
    v.box(7, 20, 10, 8, 23, 11, "aqua")
    v.rbox(2, 23, 4, 13, 31, 13, "aqua", r=3)
    v.rbox(4, 23, 2, 11, 26, 6, "cream", r=1.4).box(5, 26, 2, 5, 26, 2, "teal").box(10, 26, 2, 10, 26, 2, "teal")
    face_at(v, 8, 27, gap=2, w=3, h=4, iris="azure", blush="pink")
    # a jungle lives on its back: moss, a palm, a hut and a waterfall
    v.ell(20, 15.6, 14, 7.4, 2.4, 5.4, "green").ell(20, 16.8, 14, 5.6, 1.8, 4.2, "lime")
    v.box(20, 17, 15, 21, 18, 16, "brown")
    rope(v, [(21, 18, 16), (21.6, 22, 16), (23, 27, 16)], (1.0, 0.9), ("brown", "tan"), bands=8)
    for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1), (.7, .7), (-.7, .7), (.7, -.7), (-.7, -.7)):
        rope(v, [(23, 28, 16), (23 + 3 * dx, 29.4, 16 + 3 * dz), (23 + 5.4 * dx, 26.6, 16 + 5.4 * dz)], (1.1, 0.7), ("forest", "green", "lime"))
    v.box(22, 26, 14, 23, 27, 14, "red")
    v.rbox(14, 17, 9, 18, 21, 13, "tan", r=0.6).box(15, 17, 8, 16, 19, 9, "cocoa")
    for i in range(4):
        v.box(13 + i, 21 + i, 8 + min(i, 2), 19 - i, 21 + i, 14 - min(i, 2), "red" if i % 2 else "yellow")
    v.box(24, 13, 7, 25, 17, 8, "neoncyan").box(24, 3, 6, 25, 13, 7, "neoncyan").box(23, 3, 5, 26, 3, 7, "white")
    fern(v, 3, 20, h=6)
    fern(v, 26, 3, "forest", "green", 3)
    v.box(18, 1, 13, 20, 3, 15, "gemaqua")
    return finish(v, "neoncyan", "lime", "yellow")


def doomsday_dodo():
    v = toy("doomsday_dodo", "Doomsday Dodo")
    v.use("teal", "lagoon", "aqua", "cream", "honey", "amber", "orange", "red", "coral", "bronze", "neonred", "gemaqua", "rust")
    lava(v, "basalt", [(3, 14), (7, 19), (5, 23)], [(26, 14), (23, 5), (17, 3)])
    # stout yellow feet
    v.box(10, 3, 12, 11, 4, 13, "amber").box(16, 3, 12, 17, 4, 13, "amber")
    for x in (8, 14):
        v.box(x, 3, 8, x + 4, 3, 13, "amber")
        for i in (0, 2, 4):
            v.box(x + i, 3, 7, x + i, 3, 7, "ivory")
    # round body, a fluffy front and a silly tail
    v.ell(14, 8.8, 14, 7.6, 4.9, 7.0, "teal")
    shade(v, "teal", "lagoon", None, 0.3)
    v.ell(14, 8.6, 8.6, 5.0, 3.8, 2.6, "cream", only="teal").ell(14, 7, 8.6, 5.0, 3.8, 2.6, "cream", only="lagoon")
    for dx in (-2, 0, 2):
        rope(v, [(14 + dx, 11, 19), (14 + 1.6 * dx, 15, 22.6), (14 + 2.4 * dx, 14, 24)], (1.6, 1.2), ("aqua", "white"))
    v.rbox(4, 6, 11, 6, 11, 17, "aqua", r=1.4)
    # the wing with the umbrella
    rope(v, [(20.5, 10, 13), (23.4, 9.4, 11), (25, 10.6, 9)], (2.0, 1.6), ("teal", "aqua"))
    # head with the big hooked bill
    cut(v, 5, 13, 3, 23, 13, 18, (13, 12, 14, 13), "teal")
    v.rbox(6, 14, 6, 21, 22, 16, "teal", r=3.2)
    v.rbox(8, 14, 5, 19, 21, 8, "cream", r=2.4)
    face_at(v, 14, 17, gap=2, w=4, h=4, iris="orange", blush=None)
    v.decal(7, 16, 8, 16, "coral").decal(19, 16, 20, 16, "coral")
    v.rbox(11, 14, 1, 16, 16, 6, "honey", r=1).box(11, 13, 0, 16, 16, 1, "amber").box(12, 12, 0, 15, 13, 0, "orange")
    v.box(11, 17, 1, 12, 17, 3, "honey").box(15, 17, 1, 16, 17, 3, "honey")
    # one beach umbrella against the end of the world
    v.box(25, 3, 8, 25, 25, 8, "bronze")
    for y, r0 in ((24, 9.6), (25, 8.2), (26, 5.6)):
        v.cyl("y", 19, 11, y, y, r0, "ivory")
        for x in range(30):
            for z in range(26):
                if int((math.atan2(z + .5 - 11, x + .5 - 19) + math.pi) // (math.pi / 5)) % 2 and v.g[x, y, z] == v.keys["ivory"]:
                    v.g[x, y, z] = v.keys["red"]
    # the meteor has already landed on it
    v.box(18, 27, 10, 19, 27, 11, "neonyellow")
    v.ell(19, 30, 11, 4.4, 3.0, 4.4, "rust")
    v.ell(19, 27.6, 11, 4.6, 1.7, 4.6, "neonorange", only="rust")
    spots(v, "rust", "neonyellow", ((17, 30.5, 7), (22, 30, 8), (23, 31, 12)), 1.2)
    rope(v, [(21.5, 30, 14), (24, 30.4, 18), (26, 30.8, 23)], (2.2, 0.8), ("neonred", "neonorange", "neonyellow"))
    v.box(13, 1, 12, 15, 2, 14, "gemaqua")
    return finish(v, "neonorange", "aqua", "honey")


def bonfire_boar():
    v = toy("bonfire_boar", "Bonfire Boar")
    v.use("cocoa", "choc", "brown", "pink", "rose", "neonred", "neonwhite", "gemgold", "tan", "sand", "orange")
    lava(v, "basalt", [(4, 3), (8, 6), (5, 12)], [(25, 4), (22, 9), (26, 16)])
    # ring of campfire stones
    for x, z in ((5, 22), (10, 23), (19, 23), (24, 22), (3, 17), (26, 19)):
        v.rbox(x, 3, z - 1, x + 2, 4, z, "ash", r=0.6)
    # legs and barrel body
    for z in (9, 17):
        v.rbox(8, 3, z, 11, 8, z + 3, "cocoa", r=1, mx=True).box(8, 3, z, 11, 4, z + 3, "ink", mx=True)
    v.rbox(7, 7, 8, 22, 16, 21, "cocoa", r=4)
    shade(v, "cocoa", "choc", None, 0.3, box=(7, 5, 8, 22, 16, 21))
    # the mane: a whole bonfire from brow to tail
    for x, z, top, wide in ((15, 14, 27, 3.0), (11.5, 16, 24, 2.3), (18.5, 16, 25, 2.3), (15, 18, 31, 3.4), (11, 20, 21, 1.8), (19, 20, 22, 1.8)):
        for y in range(15, top + 1):
            t = (y - 15) / (top - 15)
            c = "neonred" if t < 0.3 else "neonorange" if t < 0.65 else "neonyellow"
            v.cyl("y", x + math.sin(y * .8) * .7, z, y, y, max(0.75, wide * (1 - t * t)), c)
    rope(v, [(15, 12, 21), (17.5, 13, 23), (15, 15.5, 24)], (1.0, 0.8), ("cocoa", "neonorange"))
    v.box(14, 16, 23, 15, 18, 24, "neonyellow")
    # head low and stubborn
    v.box(4, 8, 0, 25, 31, 11, None)
    v.box(14, 12, 9, 15, 14, 12, "cocoa")
    v.rbox(7, 10, 3, 22, 21, 10, "brown", r=3.2)
    v.rbox(10, 9, 0, 19, 14, 5, "tan", r=1.6).rbox(11, 11, 0, 18, 14, 0, "pink", r=1)
    v.box(12, 12, 0, 13, 13, 0, "choc", mx=True)
    face(v, 8, 15, "neonorange", w=4, h=4, blush="rose")
    v.box(8, 20, 3, 11, 20, 4, "choc", mx=True)
    # tusks and ears
    rope(v, [(10, 10.5, 3), (7.4, 10.5, 1.8), (6.4, 14.5, 1.4)], (1.4, 0.8), ("ivory",), mx=True)
    for k in range(4):
        v.box(5 + k // 2, 19 + k, 7, 8 - k // 2, 19 + k, 9, "cocoa", mx=True)
    v.box(6, 20, 6, 7, 21, 7, "rose", mx=True)
    # fringe of flame
    v.box(11, 21, 5, 18, 22, 8, "neonred").box(12, 22, 5, 17, 24, 7, "neonorange").box(13, 24, 6, 16, 26, 7, "neonyellow").box(14, 27, 6, 14, 28, 6, "neonyellow")
    v.box(14, 1, 14, 16, 3, 16, "gemgold")
    return finish(v, "neonyellow", "neonorange", "neonred")


ALL = [magma_rex, wardrum_triceratops, sabertooth_cub, lavaback_stego, cliffwing_ptero, jungleback_bronto, doomsday_dodo, bonfire_boar]
