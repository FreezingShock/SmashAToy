"""The eight Paradox toys: things that cannot be, in black and white with a violet glow."""
import math
import numpy as np
from voxlib import Vox
from fine import base, shade
from toys_high import tube, ring
from forever import rope, curve, heart, eye, face, cut, finish

W, H, D = 30, 32, 26


def toy(id, name, tile=3):
    """A checkerboard floor under every one of them."""
    v = base(Vox(id, name, "Paradox", W, H, D), "void", "ash")
    v.use("white", "ivory", "ink", "void", "ash", "cloud", "neonviolet", "neonlilac", "neoncyan", "plum")
    for x in range(3, 27):
        for z in range(3, 23):
            if (x // tile + z // tile) % 2 and v.g[x, 2, z]:
                v.g[x, 2, z] = v.keys["white"]
    return v


def portal(v, cx, cy, z, r=3.2, axis="z"):
    """A glowing ring with darkness in it."""
    ring(v, cx, cy, z + 0.5, r, 1.0, "neonviolet", axis=axis)
    v.use("void").cyl(axis, cx, cy, z, z, r - 0.6, "void", only="")
    return v


def checker_cat():
    v = toy("checker_cat", "Checker Cat")
    v.use("pink", "blush", "neonpink", "gold", "gemviolet", "slate", "silver", "honey")
    # sitting body: white on one side, black on the other, dissolving in checks between
    v.rbox(8, 3, 8, 21, 13, 19, "white", r=4)
    v.rbox(8, 3, 4, 12, 9, 9, "white", r=1.6).rbox(17, 3, 4, 21, 9, 9, "white", r=1.6)
    v.box(8, 3, 3, 12, 4, 5, "white").box(17, 3, 3, 21, 4, 5, "white")
    v.box(15, 3, 3, 21, 13, 19, "void", only="white")
    for x in (9, 11):
        v.box(x, 3, 3, x, 3, 3, "ink").box(29 - x, 3, 3, 29 - x, 3, 3, "ash")
    # huge head, each half the other's opposite
    v.box(7, 14, 4, 22, 14, 19, None)
    v.box(14, 13, 12, 14, 14, 13, "white").box(15, 13, 12, 15, 14, 13, "void")
    v.rbox(5, 15, 4, 24, 26, 15, "white", r=4)
    v.box(15, 15, 4, 24, 26, 15, "void", only="white")
    for x, y in ((12, 23), (9, 26), (18, 26), (15, 26), (6, 23), (21, 23)):
        a, b = ("void", "white") if x < 15 else ("white", "void")
        v.box(x, y, 3 if 11 < x < 18 else 8, x + 2, y + 2, 15, a, only=b)
    for x in (9, 18):
        v.box(x, 8, 8, x + 2, 10, 19, "void" if x < 15 else "white", only="white" if x < 15 else "void")
    # ears
    for k in range(5):
        v.box(5 + (k + 1) // 2, 25 + k, 8, 10 - (k + 1) // 2 - k // 2, 25 + k, 11, "white")
        v.box(19 + (k + 1) // 2 + k // 2, 25 + k, 8, 24 - (k + 1) // 2, 25 + k, 11, "void")
    v.box(7, 26, 7, 8, 28, 8, "blush").box(21, 26, 7, 22, 28, 8, "neonviolet")
    # eyes in negative, one grin across both halves
    eye(v, 8, 18, 4, 5, "neonviolet")
    eye(v, 18, 18, 4, 5, "neoncyan", ink="white", glint="ink")
    v.box(14, 18, 3, 15, 18, 4, "neonpink")
    for i, x in enumerate(range(9, 21)):
        up = 1 if x in (9, 20) else 0
        v.decal(x, 16 + up, x, 16 + up, ("ink" if i % 2 else "neonpink") if x < 15 else ("white" if i % 2 else "neonpink"))
    v.box(3, 18, 8, 4, 18, 8, "silver", mx=True).box(3, 16, 8, 4, 16, 8, "silver", mx=True)
    # the tail goes in one portal and comes out of the other
    rope(v, [(20, 5, 18), (24, 5, 19), (26, 7, 18), (26, 9, 17)], (1.6, 1.3), ("void", "void", "slate"))
    v.box(25, 3, 21, 26, 11, 21, "silver")
    portal(v, 26, 10.5, 17, 2.4)
    v.box(25, 10, 18, 26, 11, 21, "silver")
    v.box(2, 3, 17, 3, 20, 17, "silver")
    portal(v, 3, 22, 16, 2.4)
    rope(v, [(3, 22, 15), (2.4, 22, 11), (2.2, 25, 10), (2.4, 28.5, 10)], (1.5, 1.2), ("void", "slate", "neonviolet"))
    # collar with a cube bell that is also a hole
    v.box(10, 11, 7, 19, 11, 8, "neonviolet").box(14, 9, 5, 15, 10, 7, "gold").box(14, 9, 4, 15, 10, 4, "void")
    v.box(14, 6, 12, 16, 8, 14, "gemviolet")
    return finish(v, "neonviolet", "white", "neoncyan")


def flipside_penguin():
    v = toy("flipside_penguin", "Flipside Penguin")
    v.use("orange", "amber", "honey", "neonorange", "neonblue", "azure", "cobalt", "red", "crimson", "gold", "gemaqua", "blush", "silver")
    # drawn once, right way up, from the waist (y 17) to the crown
    v.rbox(7, 17, 8, 22, 19, 19, "void", r=3)
    v.box(10, 17, 7, 19, 19, 9, "white")
    cut(v, 5, 20, 3, 24, 20, 21, (14, 12, 15, 13), "void")
    v.rbox(5, 21, 5, 24, 29, 18, "void", r=4)
    v.rbox(7, 21, 4, 22, 27, 9, "white", r=2.6)
    v.box(14, 25, 4, 15, 29, 8, "void")
    v.box(13, 27, 4, 16, 28, 8, "void")
    v.rbox(6, 21, 4, 23, 22, 19, "red", r=3).box(18, 18, 4, 20, 21, 5, "red").box(18, 18, 4, 20, 18, 5, "gold")
    eye(v, 9, 23, 3, 4, "neonorange")
    eye(v, 18, 23, 3, 4, "neonorange")
    v.box(13, 23, 2, 16, 24, 4, "orange").box(14, 23, 1, 15, 23, 2, "amber")
    v.box(12, 30, 9, 17, 30, 13, "gold").box(12, 31, 9, 12, 31, 9, "gold", mx=True).box(14, 31, 9, 15, 31, 9, "neonorange")
    # flippers held out
    rope(v, [(8, 18.6, 13), (4, 19, 12), (1.8, 21.5, 11)], (1.5, 1.1), ("void", "void", "ash"))
    rope(v, [(22, 18.6, 13), (26, 19, 12), (28.2, 21.5, 11)], (1.5, 1.1), ("void", "void", "ash"))
    # the other side: the same penguin upside down in the opposite colours
    swap = {"void": "white", "white": "void", "ash": "cloud", "red": "azure", "gold": "silver", "orange": "neonblue",
            "amber": "neoncyan", "neonorange": "neoncyan", "ink": "ivory"}
    table = np.arange(len(v.palette) + 1)
    for a, b in swap.items():
        table[v.keys[a]] = v.keys[b]
    for y in range(17, 32):
        if 33 - y >= 3:
            v.g[:, 33 - y - 0, :] = table[v.g[:, y, :]]
    # a mirror line between the two worlds
    v.box(3, 17, 10, 26, 17, 16, "silver", only="")
    v.box(2, 17, 12, 2, 17, 14, "neonviolet", mx=True)
    # a rim that holds the lower one on its head
    v.box(10, 3, 8, 19, 3, 16, "silver", only="")
    v.box(14, 16, 12, 16, 18, 14, "gemaqua")
    return finish(v, "neoncyan", "white", "neonorange")


def hat_trick_rabbit():
    v = toy("hat_trick_rabbit", "Hat Trick Rabbit")
    v.use("pink", "blush", "neonpink", "crimson", "red", "gold", "slate", "neonyellow", "gemviolet", "silver")
    # the big hat, upside down on the floor: satin band, wide brim, bright lining
    v.cyl("y", 15, 13, 3, 11, 8.6, "void").cyl("y", 15, 13, 3, 3, 8.6, "ash")
    v.cyl("y", 15, 13, 8, 10, 8.9, "neonviolet")
    v.cyl("y", 15, 13, 12, 12, 11.4, "void").cyl("y", 15, 13, 12, 12, 8.0, "crimson")
    ring(v, 15, 12.6, 13, 11.2, 0.8, "ash")
    v.box(12, 8, 3, 17, 10, 4, "gold").box(13, 9, 3, 16, 9, 3, "void")
    for x in (8, 10, 19, 21):
        v.decal(x, 4, x, 7, "ash")
    # rabbit coming out of it: chest, bow tie, paws on the brim
    v.rbox(10, 12, 9, 19, 15, 17, "white", r=2)
    v.rbox(5, 13, 3, 9, 15, 7, "white", r=1.3, mx=True)
    v.box(6, 13, 3, 6, 13, 3, "blush", mx=True).box(8, 13, 3, 8, 13, 3, "blush", mx=True)
    v.box(11, 14, 7, 13, 16, 8, "neonpink", mx=True).box(14, 15, 7, 15, 15, 8, "gold")
    cut(v, 4, 16, 3, 25, 16, 19, (14, 12, 15, 13), "white")
    v.rbox(6, 17, 5, 23, 25, 16, "white", r=3.6)
    shade(v, "white", "cloud", None, 0.2, box=(6, 17, 5, 23, 25, 16))
    face(v, 8, 19, "neonpink", w=4, h=5)
    v.box(13, 18, 4, 16, 19, 5, "cloud").box(14, 20, 4, 15, 20, 5, "pink").box(14, 17, 4, 15, 17, 5, "ivory")
    # long ears that flop outwards
    for ends in ([(8, 24.5, 12), (4.5, 27, 12), (2.6, 23, 11), (2.4, 18.5, 10.5)],):
        rope(v, ends, (1.6, 1.8), ("white", "white", "cloud"), mx=True)
    v.box(2, 18, 8, 2, 23, 9, "pink", mx=True)
    # and a smaller hat on its head, with the next rabbit already on its way out
    v.cyl("y", 15, 11, 26, 26, 4.2, "void").cyl("y", 15, 11, 27, 27, 5.6, "void").cyl("y", 15, 11, 26, 26, 4.4, "neonviolet", only="void")
    v.box(12, 28, 8, 17, 30, 12, "white")
    v.box(12, 31, 9, 13, 31, 10, "white", mx=True)
    v.decal(13, 29, 13, 30, "ink", mx=True).decal(12, 28, 12, 28, "blush", mx=True).decal(14, 28, 15, 28, "pink")
    # wand standing by the hat, cards on the floor
    rope(v, [(25.5, 3, 6), (26, 14, 7)], (0.8, 0.8), ("ivory", "void", "void", "void", "void", "ivory"))
    v.box(24, 15, 6, 27, 15, 7, "neonyellow").box(25, 14, 6, 26, 17, 7, "neonyellow")
    for x, z, c in ((4, 4, "red"), (9, 3, "ink"), (3, 19, "ink")):
        v.box(x, 3, z, x + 2, 3, z + 3, "ivory").box(x + 1, 3, z + 1, x + 1, 3, z + 2, c)
    v.box(14, 5, 12, 16, 7, 14, "gemviolet")
    return finish(v, "neonpink", "neonyellow", "white")


def eggception_hen():
    v = toy("eggception_hen", "Eggception Hen")
    v.use("red", "crimson", "orange", "amber", "honey", "blush", "neonyellow", "neonorange", "gemgold", "yellow", "silver", "lilac")
    # nest of straw
    ring(v, 15, 3.8, 13, 9.8, 1.6, "honey")
    for k in range(18):
        a = k * math.pi / 9
        x, z = int(15 + 10.6 * math.cos(a)), int(13 + 9.8 * math.sin(a))
        v.box(x, 3, z, x, 4 + k % 2, z, "amber")
    # the egg she hatches from, jagged edge, checks round its middle
    v.ell(15, 12, 13, 9.8, 9.8, 8.6, "lilac", clip=(3, 14))
    for x in range(4, 26):
        for z in range(3, 23):
            if (x + z) % 4 < 2:
                v.box(x, 14, z, x, 14, z, None)
    for y in (4, 10):
        for x in range(4, 26):
            if (x // 2 + y) % 2 == 0:
                v.box(x, y, 3, x, y + 1, 23, "white", only="lilac")
    # a window in the shell: the hen inside the egg inside the hen
    v.cyl("z", 15, 8.5, 3, 6, 4.4, "silver", only=None)
    v.cyl("z", 15, 8.5, 3, 5, 3.6, None)
    v.cyl("z", 15, 8.5, 6, 6, 3.6, "neonviolet")
    v.box(13, 5, 5, 16, 7, 5, "ivory").box(12, 6, 5, 17, 6, 5, "ivory")
    v.box(13, 8, 4, 16, 10, 5, "yellow").box(13, 9, 4, 13, 9, 4, "ink", mx=True).box(14, 8, 3, 15, 8, 4, "orange").box(14, 11, 5, 15, 11, 5, "red")
    # hen: chest, big head, wings over the edge
    v.rbox(8, 13, 7, 21, 16, 19, "white", r=3)
    rope(v, [(8, 15.5, 13), (4, 15.8, 12), (2, 12.5, 11)], (1.9, 1.2), ("white", "cloud", "void"), mx=True)
    cut(v, 6, 17, 4, 23, 17, 21, (14, 12, 15, 13), "white")
    v.rbox(6, 18, 5, 23, 26, 16, "white", r=3.6)
    shade(v, "white", "cloud", None, 0.2, box=(6, 18, 5, 23, 26, 16))
    face(v, 8, 20, "neonorange", w=4, h=5)
    v.box(13, 20, 3, 16, 21, 5, "orange").box(13, 19, 4, 16, 19, 5, "amber").box(14, 20, 2, 15, 20, 3, "orange")
    v.box(13, 17, 4, 13, 18, 5, "red", mx=True)
    # comb, and the top of the shell for a hat
    v.ell(15, 26, 11, 6.8, 5.0, 5.8, "lilac", clip=(27, 31))
    for x in range(8, 22):
        if x % 4 < 2:
            v.box(x, 26, 5, x, 26, 6, "lilac")
    for x in range(8, 22):
        if (x // 2) % 2:
            v.box(x, 28, 4, x, 28, 17, "white", only="lilac")
    for z, h in ((8, 29), (11, 30), (14, 29)):
        v.box(14, 27, z + 6, 15, h, z + 7, "crimson")
    # tail feathers and a second egg, already cracked, with an eye looking out
    rope(v, [(15, 14, 19), (15, 18, 22), (15, 22, 23)], (1.6, 1.4), ("white", "cloud", "void", "neonviolet"))
    v.ell(25, 5.6, 5, 2.4, 3, 2.4, "ivory").box(23, 6, 2, 26, 6, 3, "void", only="ivory").box(24, 6, 2, 24, 6, 3, "neonyellow")
    v.box(14, 10, 12, 16, 12, 14, "gemgold")
    return finish(v, "neonyellow", "neonorange", "white")


def puddle_platypus():
    v = toy("puddle_platypus", "Puddle Platypus")
    v.use("aqua", "teal", "azure", "neonblue", "neoncyan", "orange", "amber", "yellow", "honey", "sky", "aqua", "silver", "gemaqua", "blush", "navy")
    # the only puddle for miles, right under the umbrella
    v.cyl("y", 15, 13, 2, 2, 9.6, "azure").cyl("y", 15, 13, 2, 2, 7.6, "neonblue", only="azure").cyl("y", 15, 13, 2, 2, 5.6, "azure", only="neonblue")
    # wellies, body, belly
    v.rbox(9, 3, 7, 13, 6, 14, "yellow", r=1.2, mx=True).box(9, 3, 6, 13, 3, 14, "amber", mx=True).box(9, 6, 9, 13, 6, 14, "honey", mx=True)
    v.rbox(8, 7, 9, 21, 13, 18, "aqua", r=3)
    v.ell(15, 9.5, 9, 4.2, 3.4, 2.4, "ivory", only="aqua")
    # beaver tail with a woven check
    rope(v, [(15, 8, 17), (17, 6, 20), (20, 5, 22)], (1.6, 1.4), ("aqua",))
    v.rbox(18, 4, 20, 25, 6, 24, "teal", r=1)
    for x in range(18, 26, 2):
        v.box(x, 6, 20 + (x // 2) % 2 * 2, x + 1, 6, 21 + (x // 2) % 2 * 2, "ash", only="teal")
    # arms: one waves, one holds the handle
    rope(v, [(8.5, 11, 12), (4.6, 11, 10), (3.4, 14, 9)], (1.6, 1.5), ("aqua", "aqua", "orange"))
    rope(v, [(21, 11, 12), (24.6, 10.4, 10), (25.5, 12, 9)], (1.6, 1.5), ("aqua", "aqua", "orange"))
    # head with the famous bill
    cut(v, 7, 14, 4, 22, 14, 19, (14, 12, 15, 13), "aqua")
    v.rbox(7, 15, 6, 22, 22, 16, "aqua", r=3.4)
    shade(v, "aqua", "teal", None, 0.25, box=(7, 15, 6, 22, 22, 16))
    face(v, 8, 18, "neoncyan", w=4, h=4)
    v.rbox(8, 15, 1, 21, 17, 7, "orange", r=1.6).box(9, 15, 1, 20, 15, 6, "amber")
    v.box(13, 17, 2, 13, 17, 2, "teal", mx=True)
    # umbrella, black outside, pouring rain inside
    rope(v, [(26, 9, 8), (26, 24, 9), (24, 25.5, 11)], (0.9, 0.9), ("ivory", "silver", "silver", "silver"))
    v.box(24, 8, 7, 26, 8, 8, "ivory").box(24, 9, 7, 24, 9, 8, "ivory")
    x, y, z = np.indices(v.g.shape) + 0.5
    dome = ((x - 15) / 13.6) ** 2 + ((y - 24) / 7.2) ** 2 + ((z - 13) / 12.4) ** 2
    shell = (dome <= 1) & (dome > 0.72) & (y > 24)
    wedge = (np.floor((np.arctan2(z - 13, x - 15) + math.pi) / (math.pi / 4)).astype(int)) % 2 == 0
    v.g[shell & wedge] = v.keys["void"]
    v.g[shell & ~wedge] = v.keys["white"]
    v.box(14, 30, 12, 15, 31, 13, "neonviolet")
    v.g[(dome <= 1) & (y > 24) & (y < 25) & (dome > 0.84)] = v.keys["neonviolet"]
    # its own little storm cloud under it, and drops on their way down
    for cx, cz, r in ((9, 11, 2.6), (14, 9, 2.8), (19, 11, 2.6), (14, 15, 3.0)):
        v.ell(cx + 0.5, 27, cz, r * 1.2, 2.2, r, "cloud", only="")
    for a, b, lo in ((4, 6, 17), (6, 15, 14), (10, 4, 23), (19, 4, 23), (23, 14, 15), (4, 18, 9), (25, 17, 12), (15, 20, 12)):
        v.box(a, lo, b, a, 25, b, "neoncyan", only="")
        v.box(a, lo, b, a, lo + 1, b, "aqua")
    v.box(14, 9, 13, 16, 11, 15, "gemaqua")
    return finish(v, "neonblue", "neonyellow", "white")


def staircase_chameleon():
    v = toy("staircase_chameleon", "Staircase Chameleon")
    v.use("lime", "green", "mint", "aqua", "yellow", "neonyellow", "neonmint", "orange", "honey", "silver", "gemgreen", "red")
    # an impossible tower: doors above doors, one stair going up and one hanging down
    v.box(8, 3, 9, 21, 14, 21, "cloud")
    v.box(7, 14, 8, 22, 15, 22, "white").box(7, 3, 8, 22, 3, 22, "white")
    for x0, y0 in ((9, 4), (17, 4), (13, 9)):
        v.box(x0, y0, 9, x0 + 3, y0 + 3, 10, "void").box(x0 + 1, y0 + 4, 9, x0 + 2, y0 + 4, 10, "void")
        v.box(x0 + 1, y0, 10, x0 + 2, y0 + 1, 10, "neonviolet")
    for k in range(6):     # front stair climbing to the right
        v.box(3 + 2 * k, 3, 4, 4 + 2 * k, 4 + k, 8, "ash" if k % 2 else "white")
    for k in range(6):     # the twin of it, hanging from the ledge
        v.box(23, 13 - k, 9 + 2 * k, 26, 14, 10 + 2 * k, "void" if k % 2 else "ash")
    v.box(23, 14, 8, 26, 15, 22, "white")
    for k in range(5):     # and one that walks up the wall on the left
        v.box(4, 5 + 2 * k, 10 + 2 * k, 7, 6 + 2 * k, 21, "ash" if k % 2 else "white")
    v.box(24, 16, 20, 25, 21, 21, "silver").box(23, 22, 19, 26, 24, 22, "neonyellow")
    v.box(3, 9, 12, 3, 9, 13, "neonviolet")
    # the chameleon on the roof, half of it already matching the floor
    v.ell(15, 19, 15, 6.0, 3.8, 5.6, "lime")
    v.box(14, 15, 14, 16, 16, 16, "gemgreen")
    for x in (9, 18):
        v.rbox(x, 16, 9, x + 2, 18, 12, "green", r=1)
    v.box(8, 16, 8, 11, 16, 9, "yellow", mx=True)
    for z in (13, 16, 18):
        v.box(9, 17, z, 20, 23, z, "aqua", only="lime")
    # spiral tail
    spiral = curve(lambda t: (25.4 + (4.2 - 3.6 * t) * math.cos(t * 9.4 - 1.6), 21.4 - 0 + (4.2 - 3.6 * t) * math.sin(t * 9.4 - 1.6), 15 - 1 * t), 50)
    rope(v, [(19, 18, 17), (22, 17.4, 16)] + spiral, (1.7, 0.8), ("lime", "aqua", "yellow", "mint"), bands=10)
    # head with a casque and eyes that never agree
    cut(v, 4, 20, 0, 21, 23, 13, (14, 10, 15, 11), "green")
    v.rbox(7, 22, 2, 22, 28, 12, "lime", r=3.2)
    shade(v, "lime", None, "mint", box=(7, 22, 2, 22, 28, 12))
    for k in range(4):
        v.box(12 + k // 2, 28 + k, 7 + k, 17 - k // 2, 28 + k, 12, "aqua" if k % 2 else "yellow")
    for cx, px, py in ((7.5, 5, 26), (22.5, 23, 23)):
        v.cyl("z", cx, 25, 1, 5, 4.0, "yellow").cyl("z", cx, 25, 1, 1, 3.2, "white", only="yellow")
        v.box(px, py - 1, 0, px + 2, py + 1, 1, "ink").put(px, py + 1, 0, "white").put(px + 2, py - 1, 0, "neonviolet")
    v.decal(10, 23, 19, 23, "green").box(12, 25, 1, 12, 25, 2, "green", mx=True)
    rope(v, [(14.5, 23, 2.5), (14.5, 21, 0.8), (16, 19.4, 0.8)], (0.8, 0.9), ("red",))
    # checks creeping over its far side
    m = np.indices(v.g.shape)
    check = ((m[0] // 2 + m[1] // 2 + m[2] // 2) % 2 == 0)
    skin = np.isin(v.g, [v.keys[c] for c in ("lime", "aqua", "green", "mint")]) & (m[0] >= 17) & (m[1] < 24) & (m[0] < 22)
    v.g[skin & check] = v.keys["white"]
    v.g[skin & ~check] = v.keys["void"]
    return finish(v, "neonmint", "neonyellow", "white")


def nesting_pandas():
    v = toy("nesting_pandas", "Nesting Pandas")
    v.use("red", "crimson", "gold", "blush", "neonred", "teal", "aqua", "neonyellow", "honey", "gempink", "green", "lime", "amber", "neonpink")
    # painted dolls, each one bigger than the one it came out of
    def doll(cy, r, top, robe, trim, flower, z, look):
        """Rounded doll from cy to top; its open lower half is the robe."""
        h = top - cy + 1
        v.rbox(int(15 - r), cy, int(z - r * 0.86), int(14 + r), top, int(z + r * 0.86) - 1, "white", r=r * 0.62)
        line = cy + max(2, int(h * 0.36))
        x0, x1 = int(15 - r), int(14 + r)
        v.box(x0, cy, 0, x1, line - 1, D - 1, robe, only="white")
        v.box(x0, line, 0, x1, line, D - 1, trim, only="white")
        return line
    line = doll(3, 6.0, 9, "crimson", "gold", "blush", 13, 0)
    eye(v, 11, 7, 2, 2, "ink"), eye(v, 17, 7, 2, 2, "ink")
    v.box(9, 9, 11, 10, 10, 13, "void", mx=True)
    v.box(14, 10, 12, 15, 10, 13, "white")
    v.ell(15, 4, 7.6, 1.6, 1.3, 1.6, "neonpink", only="crimson")
    line = doll(11, 9.0, 18, "teal", "gold", "blush", 13, 0)
    for x in (9, 18):
        v.decal(x - 1, 15, x + 2, 17, "void")
        eye(v, x, 15, 2, 3, "neoncyan", glint="white")
    v.decal(14, 15, 15, 15, "ink")
    v.box(5, 18, 10, 8, 20, 13, "void", mx=True)
    for x in (9, 13, 17, 20):
        v.decal(x, 12, x, 12, "honey")
    v.box(14, 19, 12, 15, 19, 13, "white")
    line = doll(20, 12.0, 29, "red", "gold", "blush", 13, 0)
    cut(v, 2, 19, 1, 25, 19, 25, (14, 12, 15, 13), "white")
    for x in range(5, 12):
        v.decal(x, 23 - (5 < x < 10), x, 28 - (x < 6), "void", mx=True)
    face(v, 7, 23, "neonred", w=4, h=5)
    v.decal(13, 26, 16, 26, "ink").decal(14, 25, 15, 25, "ink").decal(14, 24, 15, 24, "neonpink")
    for x in (3, 22):
        v.rbox(x, 27, 10, x + 4, 31, 14, "void", r=1.4)
        v.box(x + 1, 29, 9, x + 3, 30, 10, "neonviolet")
    # gold flowers on the big robe
    for x in (6, 14, 22):
        v.decal(x, 22, x + 1, 22, "neonyellow").decal(x - 1, 21, x + 2, 21, "honey").decal(x, 20, x + 1, 20, "neonyellow") if x == 14 else v.decal(x, 22, x + 1, 22, "neonyellow")
    # the empty lids wait on the floor, each too small for what they held
    for cx, cz, r, c in ((5.5, 5.5, 2.8, "teal"), (24.5, 5.5, 2.2, "crimson"), (25, 20, 2.6, "red")):
        v.ell(cx, 3, cz, r, r * 1.3, r, "white", clip=(3, 9)).box(int(cx - r), 3, int(cz - r), int(cx + r), 3, int(cz + r), c, only="white")
        v.box(int(cx), 3 + int(r * 1.3), int(cz), int(cx), 4 + int(r * 1.3), int(cz), "gold")
    # bamboo
    for x, z, h in ((3, 18, 15), (5, 20, 11)):
        for y in range(3, h):
            v.box(x, y, z, x + 1, y, z + 1, "lime" if y % 4 else "green")
    v.box(1, 13, 18, 3, 13, 19, "green").box(6, 9, 20, 8, 9, 21, "green")
    v.box(14, 4, 12, 16, 6, 14, "gempink")
    return finish(v, "neonred", "neoncyan", "neonyellow")


def unzipped_teddy():
    v = toy("unzipped_teddy", "Unzipped Teddy")
    v.use("honey", "tan", "brown", "cream", "silver", "gold", "blush", "neonpink", "neonblue", "red", "azure", "yellow", "gemviolet", "peach")
    # sitting teddy
    v.rbox(7, 4, 8, 22, 15, 19, "honey", r=4)
    v.rbox(5, 3, 3, 10, 7, 10, "honey", r=2, mx=True)
    v.box(6, 4, 2, 9, 6, 3, "cream", mx=True).box(7, 5, 1, 8, 5, 2, "neonpink", mx=True)
    rope(v, [(8, 13, 12), (4, 11.5, 10), (3.6, 8.5, 7)], (2.2, 2.0), ("honey", "honey", "tan"), mx=True)
    # big head
    cut(v, 5, 16, 4, 24, 16, 20, (14, 12, 15, 13), "honey")
    v.rbox(5, 17, 5, 24, 28, 17, "honey", r=4.4)
    for y in (0, 1):
        v.cyl("z", 6.5, 28, 9, 12, 3.4, "honey", mx=True).cyl("z", 6.5, 28, 9, 9, 2.0, "cream", mx=True, only="honey")
    # from the brow down the zip is open, and the inside is on show: the same bear, inside out
    inside = []
    for y in range(4, 29):
        w = {True: int(1 + (y - 17) * 0.62), False: int(1 + abs(10 - y) * -0.25 + 3)}[y >= 17]
        w = 8 if y > 17 else max(1, min(w, 7))
        if y == 16:
            continue
        x0 = 14
        for x in range(x0, x0 + w + 1):
            for z in range(0, 12):
                if v.g[x, y, z] and v.g[x, y, z] in (v.keys["honey"], v.keys["cream"], v.keys["tan"]):
                    v.g[x, y, z] = v.keys["void"]
        v.paint(x0 - 1, y, "silver" if y % 2 else "gold")
        v.paint(min(x0 + w + 1, 23), y, "gold" if y % 2 else "silver")
        inside.append((x0, y, w))
    # stars of thread and lost buttons in there
    for x, y, c in ((16, 27, "neonviolet"), (20, 26, "neonpink"), (15, 24, "neoncyan"), (15, 13, "neoncyan"), (16, 8, "neonviolet"), (15, 6, "neonpink")):
        v.paint(x, y, c)
    v.rbox(15, 9, 7, 18, 12, 8, "azure", r=1).box(16, 10, 6, 17, 11, 7, "neonblue")
    # face: a warm eye outside, a glowing one inside
    eye(v, 8, 20, 4, 5, "neonpink")
    eye(v, 18, 20, 4, 5, "neoncyan", ink="white", glint="neonviolet")
    v.decal(6, 18, 8, 19, "blush")
    v.rbox(10, 17, 3, 13, 21, 6, "cream", r=1.2).rbox(14, 17, 3, 18, 21, 6, "plum", r=1.2)
    v.box(12, 20, 2, 13, 21, 3, "ink").box(14, 20, 2, 16, 21, 3, "neonviolet")
    for z in (3, 4):
        v.box(13, 17, z, 13, 19, z, "silver")
    # peeled flap and the zip pull
    rope(v, [(22.5, 26, 7), (25.6, 25, 5), (26.6, 21, 4.6), (25.8, 18, 5)], (1.5, 1.2), ("honey", "honey", "cream"))
    v.box(14, 29, 6, 15, 30, 8, "gold").box(13, 30, 5, 16, 31, 6, "gold").box(14, 28, 6, 15, 28, 8, "gold")
    # stuffing bursting out and stitches on the plush side
    for x, y, z, r in ((18, 5.4, 7, 1.8),):
        v.ell(x, y, z, r, r, r, "white")
    for y in (7, 10, 13):
        v.paint(9, y, "brown").paint(10, y, "brown")
    # a tiny dark twin in its lap, zipped the other way round
    v.rbox(4, 9, 3, 8, 13, 6, "void", r=1.2).box(4, 14, 4, 4, 14, 5, "void").box(8, 14, 4, 8, 14, 5, "void")
    v.box(5, 11, 2, 5, 12, 3, "neonviolet").box(7, 11, 2, 7, 12, 3, "neonviolet").box(6, 9, 2, 6, 10, 3, "silver")
    for x, z, c in ((13, 3, "red"), (22, 5, "yellow"), (24, 18, "azure"), (4, 20, "neonpink")):
        v.box(x, 3, z, x + 1, 3, z + 1, c)
    v.box(14, 7, 14, 16, 9, 16, "gemviolet")
    return finish(v, "neonviolet", "neoncyan", "white")


ALL = [checker_cat, flipside_penguin, hat_trick_rabbit, eggception_hen, puddle_platypus, staircase_chameleon, nesting_pandas, unzipped_teddy]
