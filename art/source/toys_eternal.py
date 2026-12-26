"""The eight Eternal toys: time that never runs out, and flowers that never fade. Rose, ivory and gold."""
import math
from voxlib import Vox
from fine import base, shade
from toys_high import tube, ring
from forever import rope, heart, blossom, eye, face, cut, finish

W, H, D = 30, 32, 26


def toy(id, name, ground="sage", deep="forest"):
    v = base(Vox(id, name, "Eternal", W, H, D), ground, deep)
    v.use("white", "ink", "gold", "ivory", "rose", "wine", "blush", "neonrose", "honey")
    return v


def petals(v, places, c="blush"):
    v.use(c)
    for x, z in places:
        v.box(x, 3, z, x + 1, 3, z, c)
    return v


def sundial_golem():
    v = toy("sundial_golem", "Sundial Golem")
    v.use("cream", "pink", "tan", "copper", "bronze", "amber", "neonyellow", "gemviolet", "sage", "forest")
    # stone path of hour markers
    for k in range(12):
        a = k * math.pi / 6
        x, z = int(15 + 11.4 * math.cos(a)), int(13 + 9.6 * math.sin(a))
        v.box(x - 1, 3, z - 1, x, 3, z, "honey" if k % 3 else "neonrose")
    # legs with carved toes and vine cuffs
    v.rbox(8, 3, 9, 13, 8, 16, "blush", r=1.6, mx=True)
    v.box(7, 3, 8, 13, 4, 16, "rose", mx=True)
    v.box(8, 7, 9, 13, 7, 9, "sage", mx=True)
    # body of stacked stone, a big clock for a heart
    v.rbox(6, 9, 8, 23, 17, 18, "blush", r=3)
    shade(v, "blush", "pink", "ivory", 0.25, box=(6, 9, 8, 23, 17, 18))
    for x, y in ((6, 11), (7, 15), (21, 15), (22, 11)):
        v.decal(x, y, x + 1, y, "rose")
    v.cyl("z", 15, 13, 6, 8, 5.0, "bronze").cyl("z", 15, 13, 6, 6, 4.2, "gold", only="bronze")
    v.cyl("z", 15, 13, 6, 6, 3.3, "ivory", only="gold")
    v.box(14, 13, 5, 15, 15, 5, "wine").box(16, 13, 5, 17, 13, 5, "wine").box(14, 12, 5, 15, 12, 5, "neonrose")
    # hourglass pauldrons
    for y, r, c in ((17, 3.0, "gold"), (18, 2.4, "roseglass"), (19, 1.8, "roseglass"), (20, 1.1, "neonrose"),
                    (21, 1.8, "roseglass"), (22, 2.4, "neonrose"), (23, 3.0, "gold")):
        v.use(c).cyl("y", 3.5, 14, y, y, r, c, mx=True)
    v.box(4, 15, 13, 5, 16, 14, "gold", mx=True)
    # loose fists held by golden links
    tube(v, [(6.5, 13, 12), (3.5, 11.5, 11), (3.5, 9.5, 8.5)], 1.0, "gold", mx=True)
    v.rbox(1, 4, 4, 6, 9, 9, "blush", r=1.6, mx=True)
    v.box(1, 7, 4, 6, 7, 4, "rose", mx=True).box(2, 5, 3, 3, 6, 4, "cream", mx=True).box(5, 5, 3, 6, 6, 4, "cream", mx=True)
    # head
    v.box(14, 18, 12, 15, 18, 13, "gold")
    v.rbox(7, 19, 6, 22, 27, 17, "blush", r=3)
    shade(v, "blush", "pink", "ivory", 0.2, box=(7, 19, 6, 22, 27, 17))
    face(v, 9, 21, "neonrose", h=5, blush="rose")
    v.decal(14, 20, 15, 20, "wine")
    v.box(8, 26, 5, 21, 27, 7, "sage").box(8, 25, 5, 9, 25, 6, "sage").box(19, 25, 5, 20, 25, 6, "sage")
    blossom(v, 20, 26, 4)
    # the sundial hat: dished plate, numerals, a glowing gnomon and its shadow
    v.cyl("y", 15, 13, 28, 28, 11.4, "bronze").cyl("y", 15, 13, 28, 28, 10.2, "gold", only="bronze")
    v.cyl("y", 15, 13, 29, 29, 10.8, "gold").cyl("y", 15, 13, 29, 29, 9.2, "honey", only="gold")
    v.cyl("y", 15, 13, 29, 29, 5.0, "ivory", only="honey")
    for k in range(12):
        a = k * math.pi / 6
        x, z = int(15 + 9.3 * math.cos(a)), int(13 + 9.3 * math.sin(a))
        v.box(x, 30, z, x, 30, z, "neonrose" if k % 3 == 0 else "wine")
    for i, y in enumerate((30, 31)):
        v.box(14, y, 8 + i * 3, 15, y, 16, "neonyellow")
    v.box(16, 29, 13, 21, 29, 14, "wine")
    # climbing roses
    rope(v, [(24, 3, 17), (25, 8, 18), (23.5, 13, 18.5), (24, 16, 16)], (1.0, 0.7), ("forest",))
    for x, y, z in ((25, 7, 16), (24, 12, 17)):
        blossom(v, x, y, z)
    petals(v, ((4, 12), (22, 5), (10, 5), (25, 20)))
    v.box(14, 11, 12, 16, 13, 14, "gemviolet")
    return finish(v, "neonrose", "honey", "blush")


def blossom_sloth():
    v = toy("blossom_sloth", "Blossom Sloth")
    v.use("brown", "choc", "cocoa", "tan", "cream", "pink", "lime", "gemgold", "white")
    # an old cherry tree behind, its trunk leaning in
    rope(v, [(22, 3, 20), (20.5, 9, 20), (16, 15, 19.5), (15, 24, 17)], (3.6, 1.7), ("cocoa",))
    rope(v, [(24, 3, 20), (21.8, 9, 19), (17, 15.5, 18.5)], (1.0, 0.7), ("brown",))
    for x, z in ((18, 17), (25, 17), (17, 22), (26, 22)):
        tube(v, [(21, 4, 20), (x + 0.5, 3, z)], [1.8, 0.8], "cocoa")
    # the branch it hangs from
    rope(v, [(2, 25, 11), (8, 25.6, 12), (15, 25.8, 13), (22, 25.6, 12), (28, 25, 11)], (1.5, 1.5), ("cocoa", "brown"), bands=9)
    # blossom clouds, each on its own twig
    for x, y, z, r in ((5, 28.8, 12, 3.8), (25, 28.8, 12, 3.8), (15, 29, 15, 4.2), (8, 28.4, 19, 3.6), (22, 28.4, 19, 3.6)):
        v.ell(x, y, z, r * 1.2, r * 0.86, r * 1.1, "blush")
        v.ell(x, y + r * 0.45, z, r * 0.95, r * 0.55, r * 0.8, "ivory", only="blush")
        v.ell(x, y - r * 0.6, z, r * 1.2, r * 0.45, r * 1.1, "rose", only="blush")
    for x, y, z in ((3, 28, 7), (7, 29, 8), (22, 29, 8), (26, 28, 8), (13, 28, 11), (16, 30, 12)):
        blossom(v, x, y, z)
    # the sloth: dangling body, cream belly, little feet
    v.ell(15, 8.6, 12, 6.2, 5.4, 5.0, "tan")
    shade(v, "tan", "brown", None, 0.25)
    v.ell(15, 8.6, 9, 4.0, 4.2, 3.0, "cream", only="tan")
    v.rbox(8, 3, 6, 11, 6, 10, "brown", r=1.2, mx=True)
    for x in (8, 10):
        v.box(x, 3, 4, x, 4, 5, "ivory", mx=True)
    # long arms up to the branch, three claws over it
    rope(v, [(10, 10.5, 12), (3.6, 12, 11), (3, 18, 11), (3, 25, 11)], (2.0, 1.7), ("tan", "tan", "brown", "tan"), mx=True)
    v.box(2, 26, 8, 2, 26, 11, "ivory", mx=True).box(4, 26, 8, 4, 26, 11, "ivory", mx=True)
    for x in (2, 4):
        v.box(x, 23, 8, x, 26, 8, "ivory", mx=True)
    # big round head with the sleepy mask
    cut(v, 6, 13, 5, 23, 13, 15, (14, 11, 15, 12), "brown")
    v.box(5, 14, 3, 24, 23, 15, None)
    v.rbox(6, 14, 4, 23, 22, 14, "tan", r=3.6)
    v.ell(15, 17.8, 5, 7.8, 4.6, 3.4, "cream", only="tan")
    for x in range(7, 13):
        v.decal(x, 17 - (12 - x) // 3, x, 21, "brown", mx=True)
    face(v, 9, 17, "honey", w=4, h=4)
    v.box(13, 16, 3, 16, 17, 4, "choc").box(14, 17, 3, 14, 17, 3, "white")
    v.decal(13, 14, 16, 14, "wine")
    # a flower crown and falling petals
    for x in (8, 11, 18, 21):
        blossom(v, x, 21, 3)
    petals(v, ((5, 6), (9, 21), (23, 8), (20, 4), (6, 16), (12, 4)))
    v.box(4, 3, 20, 6, 4, 22, "tan").box(4, 5, 20, 6, 5, 22, "rose")
    v.box(14, 7, 12, 16, 9, 14, "gemgold")
    return finish(v, "blush", "ivory", "neonrose")


def locket_lovebirds():
    v = toy("locket_lovebirds", "Locket Lovebirds", "wine", "plum")
    v.use("roseglass", "bronze", "amber", "neonyellow", "mint", "teal", "aqua", "pink", "red", "orange", "cream", "gempink", "peach")
    # velvet cushion with gold piping
    v.rbox(4, 3, 4, 25, 5, 22, "rose", r=2)
    v.rbox(4, 4, 4, 25, 4, 22, "gold", r=2)
    for x in (4, 24):
        for z in (4, 21):
            v.box(x, 3, z, x + 1, 5, z + 1, "gold")
    # the great open locket
    v.box(14, 6, 18, 15, 8, 19, "gold")
    heart(v, 15, 17.5, 16, 20, 11.6, "gold")
    heart(v, 15, 17.5, 16, 16, 10.4, "bronze", only="gold")
    heart(v, 15, 17.5, 16, 16, 9.7, "roseglass", only="bronze")
    heart(v, 15, 18.5, 16, 16, 6.2, "neonrose", only="roseglass")
    heart(v, 15, 17.5, 20, 20, 8.6, "wine", only="gold")
    for x, y in ((3, 21), (5, 26), (9, 29), (4, 16), (9, 9)):
        v.box(x, y, 16, x, y, 16, "neonyellow", mx=True)
    cut(v, 2, 6, 15, 27, 8, 21, (14, 18, 15, 19), "gold")
    # bail and a chain spilling down one side
    v.box(14, 27, 18, 15, 28, 19, "gold")
    ring(v, 15, 29.6, 19, 1.9, 0.8, "gold", axis="z")
    rope(v, [(26, 21, 19), (27.6, 16, 18), (27.4, 11, 18)], (0.8, 0.8), ("gold", "bronze"), bands=12)
    # perch
    v.box(2, 6, 11, 27, 6, 12, "bronze")
    # two birds, cheek to cheek
    for x0, body, low, tip, chest, blushc in ((3, "aqua", "teal", "mint", "cream", "blush"), (16, "pink", "rose", "orange", "peach", "red")):
        v.use(body, low, tip)
        c = x0 + 5.5
        v.ell(c, 10.5, 10.4, 5.2, 4.8, 4.2, low)
        v.ell(c, 10.3, 7.6, 3.4, 3.8, 2.6, chest, only=low)
        v.box(int(c) - 2, 5, 9, int(c) - 1, 6, 10, "orange").box(int(c) + 1, 5, 9, int(c) + 2, 6, 10, "orange")
        cut(v, x0 - 1, 14, 5, x0 + 12, 14, 15, (int(c), 10, int(c) + 1, 11), low)
        v.rbox(x0, 15, 5, x0 + 10, 23, 14, body, r=3.4)
        v.decal(x0 + 3, 15, x0 + 7, 16, chest)
        eye(v, x0 + 1, 17, 3, 5, "neonyellow")
        eye(v, x0 + 7, 17, 3, 5, "neonyellow")
        v.decal(x0 + 1, 16, x0 + 2, 16, blushc).decal(x0 + 8, 16, x0 + 9, 16, blushc)
        v.box(x0 + 4, 17, 3, x0 + 6, 18, 5, "orange").box(x0 + 5, 16, 3, x0 + 5, 16, 4, "amber")
        for i, h in ((3, 24), (5, 26), (7, 24)):
            v.box(x0 + i, 23, 9, x0 + i, h, 10, tip)
        # outer wing, three feather rows
        out = x0 - 1 if x0 < 10 else x0 + 11
        for k, col in enumerate((body, tip, "ivory")):
            v.box(out, 11 - 2 * k, 9 + k, out, 13 - 2 * k, 12 + k, col)
    v.box(13, 9, 9, 16, 10, 11, "honey")
    heart(v, 15, 11, 4, 5, 2.6, "neonrose").box(14, 9, 6, 15, 10, 8, "gold")
    for x, z in ((6, 4), (20, 4), (12, 3)):
        blossom(v, x, 6, z, axis="y")
    v.box(14, 3, 14, 16, 5, 16, "gempink")
    return finish(v, "neonrose", "ivory", "aqua")


def amber_raptor():
    v = toy("amber_raptor", "Amber Raptor", "tan", "cocoa")
    v.use("amberglass", "honey", "amber", "teal", "mint", "aqua", "rose", "orange", "choc", "bronze", "neonyellow", "cream", "gemaqua", "forest", "sage")
    # a lump of ancient amber, broken open at the top
    v.ell(15, 11, 15, 12.4, 10.4, 9.2, "amberglass", clip=(3, 17))
    v.box(4, 3, 7, 25, 3, 23, "honey", only="amberglass")
    for x in range(2, 28):
        top = 17 - (x * 5 % 7) // 2
        v.box(x, top, 4, x, 18, 25, None)
    for x, y, z, h in ((3, 9, 8, 8), (25, 8, 9, 9), (5, 12, 19, 9), (23, 13, 19, 10), (14, 14, 22, 9)):
        v.box(x, y, z, x + 1, y + h - 2, z + 1, "amber").box(x, y + h - 1, z, x, y + h, z, "neonyellow")
    # bright facets, a trapped fern and beetle
    v.ell(8, 12, 7, 2.4, 3.4, 2, "honey", only="amberglass").ell(22, 9, 7.5, 2.4, 2.6, 2, "honey", only="amberglass")
    for i in range(5):
        v.decal(5 + i, 6 + i, 5 + i, 6 + i, "forest")
        v.decal(6 + i, 5 + i, 6 + i, 5 + i, "sage")
    v.decal(22, 6, 24, 7, "choc").decal(23, 8, 23, 8, "choc").decal(21, 7, 21, 7, "ink")
    # chest and arms stepping out
    v.ell(15, 12, 9, 5.6, 6.0, 5.8, "teal")
    v.ell(15, 11.5, 4.6, 3.6, 5.0, 2.6, "cream", only="teal")
    for y in (8, 10, 12, 14):
        v.box(11, y, 3, 18, y, 5, "blush", only="cream")
    tube(v, [(10, 13, 7), (6, 12, 4), (5.5, 14, 2.6)], [1.7, 1.4, 1.2], "teal", mx=True)
    v.box(4, 15, 2, 4, 16, 2, "ivory", mx=True).box(6, 15, 2, 6, 16, 2, "ivory", mx=True)
    rope(v, [(8, 15, 9), (4, 13, 9), (2, 10, 9)], (1.6, 0.7), ("rose", "neonrose", "honey"), mx=True)
    v.rbox(9, 3, 2, 12, 5, 8, "teal", r=1, mx=True)
    v.box(9, 3, 1, 9, 3, 2, "ivory", mx=True).box(12, 3, 1, 12, 3, 2, "ivory", mx=True)
    # head: long snout, grin, feather crest
    cut(v, 6, 18, 2, 23, 18, 15, (14, 9, 15, 10), "teal")
    v.rbox(7, 19, 4, 22, 28, 14, "teal", r=3.4)
    shade(v, "teal", None, "aqua", box=(7, 19, 4, 22, 28, 14))
    face(v, 8, 22, "neonyellow", w=4, h=5)
    v.rbox(10, 19, 1, 19, 22, 6, "mint", r=1.4)
    v.box(10, 19, 1, 19, 19, 5, "cream", only="mint")
    v.decal(11, 20, 18, 20, "wine")
    for x in (11, 13):
        v.paint(x, 20, "white", mx=True)
    v.put(12, 22, 1, "ink", mx=True)
    for x, z, h, c in ((14, 5, 30, "neonrose"), (14, 8, 31, "rose"), (14, 11, 31, "neonrose"), (11, 9, 30, "honey"), (17, 9, 30, "honey")):
        v.box(x, 28, z, x + 1, h, z + 1, c)
    for y in (24, 26):
        v.box(7, y, 9, 7, y, 12, "rose", mx=True)
    # tail curling out of the back
    rope(v, [(18, 8, 22), (24, 6, 22), (27, 9, 19), (27, 13, 17)], (2.0, 0.9), ("teal", "rose"), bands=8)
    petals(v, ((4, 5), (23, 4), (20, 23)), "honey")
    v.box(14, 9, 13, 16, 11, 15, "gemaqua")
    return finish(v, "honey", "neonyellow", "mint")


def grandfather_gorilla():
    v = toy("grandfather_gorilla", "Grandfather Gorilla", "wine", "plum")
    v.use("choc", "cocoa", "brown", "tan", "cream", "ash", "silver", "bronze", "amber", "roseglass", "neonyellow", "gemgold", "peach")
    # parquet rug
    for x in range(5, 25, 4):
        v.box(x, 2, 3, x + 1, 2, 22, "rose", only="wine")
    # barrel body with a silver back
    v.rbox(6, 3, 8, 23, 17, 20, "cocoa", r=4)
    v.box(6, 9, 17, 23, 17, 20, "silver", only="cocoa")
    v.rbox(7, 3, 5, 11, 5, 9, "choc", r=1.2, mx=True)
    # clock case in the chest: door, glass, pendulum, weights
    v.box(9, 5, 6, 20, 16, 8, "brown")
    v.box(9, 5, 6, 20, 5, 6, "bronze").box(9, 16, 6, 20, 16, 6, "bronze").box(9, 5, 6, 9, 16, 6, "bronze", mx=True)
    v.box(11, 6, 6, 18, 15, 6, "wine")
    v.box(14, 9, 5, 15, 15, 6, "gold").cyl("z", 15, 8.5, 4, 6, 2.3, "gold").cyl("z", 15, 8.5, 4, 4, 1.3, "neonyellow")
    v.box(12, 11, 5, 12, 14, 6, "bronze", mx=True).box(12, 9, 5, 12, 10, 5, "neonrose", mx=True)
    # heavy knuckle arms
    rope(v, [(7, 15.5, 12), (3.6, 12, 11), (3.6, 6, 8)], (3.0, 2.6), ("cocoa",), mx=True)
    v.rbox(1, 3, 3, 6, 6, 9, "choc", r=1.3, mx=True)
    for x in (1, 3, 5):
        v.box(x, 3, 3, x, 4, 3, "tan", mx=True)
    v.box(1, 8, 5, 6, 9, 11, "ivory", mx=True, only="cocoa").put(3, 8, 5, "gold", mx=True)
    # head: brow, muzzle, a clock-hand moustache
    cut(v, 7, 18, 5, 22, 18, 20, (14, 12, 15, 13), "choc")
    v.rbox(6, 19, 5, 23, 28, 16, "cocoa", r=3.8)
    v.ell(15, 23.6, 6, 8.2, 4.6, 3.0, "tan", only="cocoa")
    face(v, 8, 22, "amber", w=4, h=5, blush=None)
    v.box(7, 27, 4, 12, 27, 6, "choc", mx=True)
    v.rbox(10, 19, 2, 19, 21, 7, "peach", r=1.6)
    v.box(12, 21, 2, 13, 21, 2, "choc", mx=True)
    v.box(10, 19, 1, 13, 19, 1, "ivory", mx=True).box(9, 20, 1, 9, 20, 2, "ivory", mx=True)
    v.box(3, 21, 9, 5, 24, 12, "tan", mx=True)
    # gold monocle with a chain
    ring(v, 20, 24.5, 4, 3.4, 0.6, "gold", axis="z")
    rope(v, [(23, 22, 4), (24, 18, 4.5), (21, 15, 5.5)], (0.7, 0.7), ("gold",))
    # the clock crown: carved bonnet, dial and finials
    v.box(8, 28, 8, 21, 29, 14, "brown").box(7, 28, 7, 22, 28, 15, "bronze")
    v.cyl("z", 15, 28, 5, 8, 4.0, "gold").cyl("z", 15, 28, 5, 5, 3.1, "ivory", only="gold")
    v.box(14, 28, 4, 15, 30, 4, "ink").box(16, 28, 4, 17, 28, 4, "ink")
    v.box(9, 30, 10, 10, 31, 11, "gold", mx=True).box(9, 31, 10, 10, 31, 11, "neonrose", mx=True)
    # bow tie and a rose
    v.box(11, 17, 5, 13, 18, 6, "neonrose", mx=True).box(14, 17, 4, 15, 17, 6, "gold")
    cut(v, 5, 18, 1, 24, 18, 11)
    petals(v, ((9, 3), (24, 14), (4, 18), (19, 3)))
    v.box(14, 9, 12, 16, 11, 14, "gemgold")
    return finish(v, "neonrose", "gold", "ivory")


def candle(v, x, y, z, h, wax="ivory", w=2):
    """A candle that never melts: dripping wax, a wick and a two-tone flame."""
    v.use(wax, "ink", "neonorange", "neonyellow")
    v.box(x, y, z, x + w - 1, y + h - 1, z + w - 1, wax)
    v.box(x, y, z, x + w - 1, y, z + w - 1, "rose")
    v.box(x, y + h, z, x + w - 1, y + h, z + w - 1, "neonorange").box(x, y + h + 1, z, x, y + h + 1, z, "neonyellow")
    return v


def candle_capybara():
    v = toy("candle_capybara", "Candle Capybara", "rose", "wine")
    v.use("tan", "brown", "cocoa", "choc", "peach", "cream", "amber", "bronze", "neonyellow", "neonorange", "forest", "sage", "gempink")
    # lace doily and a gold dish
    v.cyl("y", 15, 13, 3, 3, 11.4, "ivory").cyl("y", 15, 13, 3, 3, 10.2, "gold", only="ivory")
    for k in range(16):
        a = k * math.pi / 8
        v.box(int(15 + 11 * math.cos(a)), 3, int(13 + 10.6 * math.sin(a)), int(15 + 11 * math.cos(a)), 3, int(13 + 10.6 * math.sin(a)), "neonrose")
    # loaf body
    v.rbox(5, 4, 8, 24, 15, 23, "tan", r=5)
    shade(v, "tan", "brown", None, 0.25)
    v.ell(15, 7, 9, 6, 4.4, 3, "cream", only="tan")
    v.rbox(7, 4, 5, 10, 6, 10, "cocoa", r=1.2, mx=True)
    v.box(7, 4, 4, 7, 4, 5, "choc", mx=True).box(9, 4, 4, 9, 4, 5, "choc", mx=True)
    v.rbox(3, 4, 16, 6, 7, 21, "brown", r=1.4, mx=True)
    # rose garland over the shoulders
    rope(v, [(5, 13, 13), (8, 10, 8), (15, 8.6, 6.8), (22, 10, 8), (25, 13, 13)], (1.2, 1.2), ("forest", "sage"), bands=14)
    for x, y, z in ((7, 10, 6), (11, 9, 5), (18, 9, 5), (22, 10, 6)):
        blossom(v, x, y, z)
        v.box(x, y, z + 1, x, y, z + 1, "forest")
    # blocky capybara head, sleepy and content
    v.box(7, 15, 4, 22, 15, 14, None)
    v.box(14, 15, 11, 15, 16, 12, "brown")
    v.rbox(6, 17, 3, 23, 25, 15, "tan", r=3)
    shade(v, "tan", None, "peach", box=(6, 17, 3, 23, 25, 15))
    v.box(6, 16, 3, 23, 16, 10, None)
    face(v, 7, 20, "amber", w=3, h=5)
    v.rbox(10, 17, 1, 19, 22, 6, "brown", r=1.6)
    v.box(12, 21, 1, 13, 21, 1, "ink", mx=True).decal(14, 18, 15, 19, "choc").decal(12, 18, 17, 18, "choc")
    v.box(5, 24, 9, 8, 27, 11, "brown", mx=True).box(6, 25, 9, 7, 26, 9, "blush", mx=True)
    # candles on head and back, wax running down
    v.box(10, 26, 6, 19, 26, 13, "ivory").box(11, 25, 3, 12, 26, 6, "ivory").box(17, 24, 3, 18, 26, 6, "ivory")
    candle(v, 14, 27, 9, 3)
    candle(v, 11, 27, 7, 1).box(17, 27, 7, 18, 27, 8, "ivory")
    candle(v, 17, 27, 11, 2)
    for x, z, h in ((8, 18, 6), (20, 19, 8), (14, 20, 10)):
        v.box(x - 1, 14, z - 1, x + 2, 15, z + 2, "ivory").box(x - 1, 12, z + 2, x, 14, z + 3, "ivory")
        candle(v, x, 16, z, h - 2)
    v.box(14, 7, 13, 16, 9, 15, "gempink")
    return finish(v, "neonrose", "honey", "ivory")


def music_box_swan():
    v = toy("music_box_swan", "Music Box Swan", "plum", "midnight")
    v.use("cloud", "silver", "bronze", "roseglass", "orange", "neonyellow", "pink", "amber", "gemviolet", "ash", "lilac")
    # jewellery box with drawers, inlay and claw feet
    for x in (4, 23):
        for z in (4, 20):
            v.box(x, 3, z, x + 2, 4, z + 2, "gold")
    v.rbox(4, 4, 4, 25, 8, 22, "wine", r=1.2)
    for y in (4, 8):
        v.box(4, y, 4, 25, y, 22, "gold", only="wine")
    for x in (7, 14, 21):
        v.box(x, 6, 3, x + 1, 7, 4, "neonrose")
    v.rbox(5, 8, 5, 24, 8, 21, "rose", r=1)
    # open lid with a heart mirror
    v.box(14, 9, 21, 15, 12, 22, "gold")
    v.rbox(4, 13, 21, 25, 28, 23, "wine", r=2)
    v.box(5, 14, 21, 24, 27, 21, "gold", only="wine").box(6, 15, 21, 23, 26, 21, "plum", only="gold")
    heart(v, 15, 20, 20, 21, 6.4, "roseglass")
    for x, y in ((7, 25), (7, 16), (9, 15)):
        v.box(x, y, 20, x, y, 20, "neonyellow", mx=True)
    v.box(14, 29, 21, 15, 30, 22, "neonrose").box(13, 29, 21, 16, 29, 22, "gold")
    # winding key at the side
    v.box(26, 6, 12, 27, 6, 13, "bronze")
    v.box(28, 5, 9, 28, 8, 11, "gold").box(28, 5, 14, 28, 8, 16, "gold").box(28, 6, 11, 28, 7, 14, "gold")
    # turning disc and the swan on it
    v.cyl("y", 15, 12, 9, 9, 6.4, "gold").cyl("y", 15, 12, 9, 9, 5.0, "ivory", only="gold")
    v.box(14, 10, 12, 15, 10, 13, "gold")
    v.ell(15, 13.6, 14, 5.6, 3.2, 6.0, "white")
    shade(v, "white", "cloud", None, 0.4, box=(9, 11, 7, 20, 17, 20))
    v.box(12, 14, 19, 17, 16, 19, "white").box(14, 17, 19, 15, 18, 19, "neonrose")
    # wings raised in a heart shape
    for k, (c, r) in enumerate((("white", 1.6), ("cloud", 1.3), ("blush", 1.0))):
        rope(v, [(9, 14, 13 + k * 1.6), (4.6 + k, 17, 13 + k * 1.6), (3 + k * 1.2, 24 - 2 * k, 14 + k * 1.6)], (r + 0.5, 0.9), (c, c, c, "rose"), mx=True)
    # S neck to a big head
    rope(v, [(15, 13.5, 9), (15, 16, 6), (15, 19, 6.6), (15, 21.5, 8.5)], (1.7, 1.1), ("white",))
    v.rbox(9, 22, 3, 20, 28, 13, "white", r=3.4)
    face(v, 10, 24, "neonrose", w=3, h=4)
    v.box(13, 23, 1, 16, 24, 3, "orange").box(14, 25, 2, 15, 25, 3, "ink")
    # crown and pearls
    v.box(11, 28, 6, 18, 28, 11, "gold")
    for x in (11, 14, 17):
        v.box(x, 29, 6, x + 1, 30, 7, "gold").box(x, 31, 6, x + 1, 31, 7, "neonrose" if x == 14 else "neonyellow")
    for x in (11, 18):
        v.box(x, 14, 8, x, 14, 8, "honey")
    blossom(v, 8, 9, 7, axis="y")
    blossom(v, 21, 9, 7, axis="y")
    petals(v, ((9, 2), (3, 12), (20, 24)), "neonrose")
    v.box(14, 5, 12, 16, 7, 14, "gemviolet")
    return finish(v, "neonrose", "gold", "lilac")


def hourglass_snail():
    v = toy("hourglass_snail", "Hourglass Snail", "sage", "forest")
    v.use("peach", "pink", "cream", "tan", "bronze", "roseglass", "amber", "neonyellow", "orange", "forest", "lime", "gemgold")
    # sandy trail of petals and tiny mushrooms
    v.rbox(8, 3, 14, 21, 3, 24, "honey", r=3)
    for x, z, h in ((4, 8, 5), (24, 6, 4), (25, 19, 6), (4, 20, 5)):
        v.box(x, 3, z, x + 1, h, z + 1, "ivory").box(x - 1, h + 1, z - 1, x + 2, h + 1, z + 2, "rose").box(x, h + 2, z, x + 1, h + 2, z + 1, "neonrose")
    # snail foot, frilled edge
    v.rbox(8, 3, 4, 21, 6, 23, "peach", r=3)
    v.rbox(7, 3, 5, 22, 3, 22, "pink", r=3)
    for z in range(6, 22, 3):
        v.box(6, 3, z, 6, 3, z + 1, "blush", mx=True)
    # hourglass shell: gold caps, three posts, rose glass and falling sand
    v.box(14, 7, 15, 15, 7, 16, "gold")
    v.cyl("y", 15, 16, 8, 9, 8.2, "gold").cyl("y", 15, 16, 8, 8, 8.2, "bronze", only="gold")
    v.cyl("y", 15, 16, 28, 29, 8.2, "gold").cyl("y", 15, 16, 28, 28, 8.2, "bronze", only="gold")
    v.cyl("y", 15, 16, 30, 30, 4.4, "gold").cyl("y", 15, 16, 31, 31, 2.2, "neonrose")
    for y in range(10, 28):
        r = 1.6 + 5.2 * min(1, (abs(y - 18.5) / 7.5) ** 0.8)
        v.cyl("y", 15, 16, y, y, r, "roseglass")
        if y < 15:
            v.cyl("y", 15, 16, y, y, min(r, 6.6 - (y - 10) * 1.2), "neonrose")
        elif 19 < y < 25:
            v.cyl("y", 15, 16, y, y, r - (0 if y < 24 else 1), "honey" if y % 2 else "neonyellow")
        elif y <= 19:
            v.box(14, y, 15, 15, y, 16, "neonyellow")
    for x, z in ((7, 16), (21, 16), (14, 22)):
        v.box(x, 10, z, x + 1, 27, z + 1, "gold").box(x, 18, z, x + 1, 19, z + 1, "bronze")
    # spiral on the front of the shell caps
    for x in (9, 12, 17, 20):
        v.decal(x, 8, x, 9, "neonrose").decal(x, 28, x, 29, "wine")
    # head and long eye stalks
    v.box(14, 7, 6, 15, 7, 7, "peach")
    v.rbox(7, 8, 1, 22, 16, 7, "peach", r=3)
    v.box(8, 8, 7, 21, 16, 7, None)
    shade(v, "peach", "pink", None, 0.25, box=(7, 8, 1, 22, 16, 7))
    face(v, 9, 10, "honey", w=4, h=5)
    v.decal(13, 9, 16, 9, "wine")
    rope(v, [(10, 16, 4.5), (8, 19, 4), (6.5, 21, 4)], (1.2, 1.0), ("peach", "blush"), bands=6, mx=True)
    v.ell(6, 23, 4, 2.4, 2.4, 2.4, "ivory", mx=True)
    v.box(5, 22, 1, 6, 24, 2, "neonrose", mx=True)
    # a nightcap of blossom
    blossom(v, 15, 17, 4, axis="y")
    blossom(v, 11, 17, 4, axis="y")
    petals(v, ((10, 2), (19, 3), (23, 12), (5, 14)))
    v.box(14, 4, 12, 16, 6, 14, "gemgold")
    return finish(v, "neonrose", "honey", "ivory")


ALL = [sundial_golem, blossom_sloth, locket_lovebirds, amber_raptor, grandfather_gorilla, candle_capybara, music_box_swan, hourglass_snail]
