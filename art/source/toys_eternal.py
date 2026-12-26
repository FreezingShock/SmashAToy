"""The eight Eternal toys: brass clockwork that has never once stopped. Brass, copper, walnut, ivory enamel and
green patina. Every one shows real works: dials, gears, springs, keys, bells and glowing steam."""
import math
from voxlib import Vox
from fine import base, shade
from toys_high import tube, ring
from forever import rope, curve, face, cut, finish

W, H, D = 30, 32, 26


def toy(id, name):
    """A walnut stage with a brass chapter ring let into it, an hour mark at every twelfth."""
    v = base(Vox(id, name, "Eternal", W, H, D), "cocoa", "bronze")
    v.use("gold", "bronze", "copper", "honey", "ivory", "ink", "white", "teal", "mint", "gunmetal", "steel", "neonyellow", "neonorange", "wine", "choc")
    ring(v, 15, 2.5, 13, 10, 1.2, "bronze", only="cocoa")
    for k in range(12):
        a = k * math.pi / 6
        x, z = int(15 + 10 * math.cos(a)), int(13 + 9.6 * math.sin(a))
        v.box(x, 2, z, x, 2, z, "neonyellow" if k % 3 == 0 else "ivory")
    return v


def gear(v, cx, cy, z0, z1, r, c="gold", hub="copper", teeth=8, axis="z", turn=0.0, spokes=True):
    """A toothed wheel; `axis` is the way its axle points. (cx, cy) are the other two axes in x, y, z order."""
    v.use(c, hub)
    v.cyl(axis, cx, cy, z0, z1, r, c)
    for k in range(teeth):
        a = turn + k * math.tau / teeth
        p, q = int(cx + (r + 0.7) * math.cos(a)), int(cy + (r + 0.7) * math.sin(a))
        lo, hi = {"z": ((p, q, z0), (p, q, z1)), "x": ((z0, p, q), (z1, p, q)), "y": ((p, z0, q), (p, z1, q))}[axis]
        if min(lo) >= 0 and all(b < n for b, n in zip(hi, v.g.shape)):
            v.box(*lo, *hi, c)
    if spokes and r > 2.4:
        v.cyl(axis, cx, cy, z0, z0, r - 1.2, "bronze" if c != "bronze" else "choc", only=c)
    return v.cyl(axis, cx, cy, z0, z1, max(0.9, r * 0.36), hub)


def dial(v, cx, cy, z, r, hour=(0, 2), minute=(2, 0), rim="gold", glow="neonorange"):
    """An enamel clock face in a brass bezel, facing the front. Hands are (dx, dy) from the middle."""
    v.cyl("z", cx, cy, z, z + 1, r, rim).cyl("z", cx, cy, z, z, r - 1, "ivory", only=rim)
    for k in range(4 if r < 4.4 else 12):
        a = k * math.tau / (4 if r < 4.4 else 12)
        x, y = int(cx + (r - 1.6) * math.cos(a)), int(cy + (r - 1.6) * math.sin(a))
        v.box(x, y, z, x, y, z, "wine" if k % 3 == 0 or r < 4.4 else "bronze", only="ivory")
    x, y = int(cx), int(cy)
    for dx, dy in (hour, minute):
        v.box(min(x, x + dx), min(y, y + dy), z - 1, max(x, x + dx), max(y, y + dy), z - 1, "ink")
    return v.put(x, y, z - 1, glow)


def key(v, x, y, z, side=1):
    """A wind-up key sticking out sideways: shaft, then a two-lobed bow."""
    v.box(min(x, x + 2 * side), y, z, max(x, x + 2 * side), y + 1, z + 1, "bronze")
    a = x + 3 * side
    for dz in (-3, 2):
        v.box(a, y - 1, z + dz, a, y + 2, z + dz + 2, "gold").box(a, y, z + dz + 1, a, y + 1, z + dz + 1, "choc")
    return v.box(a, y, z, a, y + 1, z + 1, "gold")


def rivets(v, places, c="honey"):
    v.use(c)
    for x, y in places:
        v.paint(x, y, c, mx=True)
    return v


def sundial_golem():
    v = toy("sundial_golem", "Sundial Golem")
    v.use("gemgold", "neonmint", "rust")
    # piston legs in patina boots
    v.rbox(7, 3, 8, 12, 5, 16, "teal", r=1.3, mx=True).box(7, 3, 7, 12, 3, 8, "mint", mx=True)
    v.box(8, 6, 10, 11, 8, 14, "steel", mx=True).box(8, 7, 9, 11, 7, 15, "copper", mx=True)
    # boiler body, hooped, with a furnace door
    v.rbox(6, 9, 7, 23, 17, 18, "gold", r=3.4)
    for y in (9, 13, 17):
        v.box(6, y, 7, 23, y, 18, "bronze", only="gold")
    v.cyl("z", 15, 13, 5, 8, 4.0, "bronze").cyl("z", 15, 13, 5, 5, 3.0, "neonorange", only="bronze")
    for x in (13, 15, 17):
        v.box(x, 10, 5, x, 15, 5, "gunmetal", only="neonorange")
    rivets(v, ((8, 11), (8, 15), (9, 16)))
    # gear shoulders, piston arms, heavy hands
    gear(v, 16, 13, 2, 4, 3.4, axis="x", teeth=8)
    gear(v, 16, 13, 25, 27, 3.4, axis="x", teeth=8)
    v.box(5, 15, 12, 5, 16, 13, "steel", mx=True)
    v.box(3, 9, 10, 4, 13, 11, "steel", mx=True).box(3, 11, 10, 4, 11, 11, "copper", mx=True)
    v.rbox(1, 4, 5, 6, 9, 11, "copper", r=1.6, mx=True)
    v.box(1, 6, 4, 2, 7, 5, "teal", mx=True).box(4, 6, 4, 5, 7, 5, "teal", mx=True).box(1, 9, 6, 6, 9, 10, "bronze", mx=True, only="copper")
    # head: a round enamel dial with a face
    cut(v, 1, 18, 4, 28, 18, 19, (14, 12, 15, 13), "steel")
    v.box(5, 19, 4, 24, 20, 17, None)
    v.rbox(8, 19, 5, 21, 26, 16, "gold", r=2.6)
    v.rbox(9, 19, 4, 20, 26, 6, "ivory", r=2)
    face(v, 9, 21, "neonorange", w=4, h=4, blush=None)
    v.decal(13, 20, 16, 20, "wine")
    v.box(7, 21, 9, 7, 24, 12, "copper", mx=True)
    # the great sundial it carries: tilted plate behind the head with rays of light
    v.cyl("y", 15, 12, 27, 27, 10.4, "bronze").cyl("y", 15, 12, 28, 28, 10.4, "gold").cyl("y", 15, 12, 28, 28, 8.6, "ivory", only="gold")
    v.cyl("y", 15, 12, 28, 28, 4.6, "teal", only="ivory")
    for k in range(12):
        a = k * math.tau / 12
        x, z = int(15 + 7.4 * math.cos(a)), int(12 + 7.4 * math.sin(a))
        v.put(x, 29, z, "neonyellow" if k % 3 == 0 else "bronze")
    for k, y in enumerate((29, 30, 31)):
        v.box(14, y, 6 + 3 * k, 15, y, 14, "neonyellow")
    v.box(16, 28, 13, 21, 28, 14, "ink")
    # exhaust pipes off its back
    rope(v, [(9, 14, 18), (9, 15, 21), (9, 20, 21.5)], (1.2, 1.2), ("copper", "bronze"), bands=5, mx=True)
    v.box(8, 21, 20, 9, 22, 22, "neonmint", mx=True)
    v.box(14, 3, 12, 16, 5, 14, "gemgold").box(14, 6, 12, 15, 9, 13, "steel")
    return finish(v, "honey", "copper", "neonyellow")


def pocket_watch_hedgehog():
    v = toy("pocket_watch_hedgehog", "Pocket Watch Hedgehog")
    v.use("tan", "cream", "blush", "gemaqua", "brown", "neonmint")
    # its back is an open pocket watch: case, works on show, winding crown on top
    v.cyl("z", 15, 16, 13, 20, 11.6, "gold").cyl("z", 15, 16, 14, 18, 11.8, "bronze", only="gold")
    v.cyl("z", 15, 16, 20, 21, 10.2, "gold")
    v.cyl("z", 15, 16, 13, 13, 10.4, "choc", only="gold")
    # spines: a crown of clock hands, long and short in turn
    for k in range(13):
        a = math.radians(-26 + 232 * k / 12)
        long = k % 2 == 0
        r0, r1 = 11, 14.6 if long else 13.2
        c, tip = ("copper", "neonorange") if long else ("gold", "ivory")
        rope(v, [(15 + r0 * math.cos(a), 16 + r0 * math.sin(a), 16.5), (15 + r1 * math.cos(a), 16 + r1 * math.sin(a), 15)], (1.3, 0.8), (c, c, tip))
    # works turning inside the case, showing round the head
    gear(v, 7.5, 20.5, 11, 12, 3.2, "gold", "wine", 8)
    gear(v, 22.5, 20.5, 11, 12, 3.2, "copper", "neonmint", 8)
    gear(v, 6.6, 13, 11, 12, 2.6, "teal", "gold", 6)
    gear(v, 23.4, 13, 11, 12, 2.6, "honey", "wine", 6)
    gear(v, 15, 25, 11, 12, 2.8, "teal", "neonyellow", 8)
    # clear the case off the stage: it stands on its own crown
    v.box(2, 3, 9, 27, 5, 23, None)
    v.box(13, 3, 14, 16, 5, 18, "bronze")
    # little belly, feet, paws with a chain
    v.rbox(9, 4, 5, 20, 12, 11, "tan", r=3)
    v.ell(15, 8, 5.6, 4.2, 3.8, 1.8, "cream", only="tan")
    v.rbox(8, 3, 3, 12, 4, 8, "brown", r=1, mx=True)
    v.rbox(7, 8, 3, 10, 10, 7, "tan", r=1.2, mx=True)
    rope(v, [(9, 9, 2.6), (12, 6.6, 2.4), (15, 6, 2.4), (18, 6.6, 2.4), (21, 9, 2.6)], (0.8, 0.8), ("gold", "bronze"), bands=10)
    v.cyl("z", 15, 6, 1, 2, 1.8, "gold").box(14, 5, 1, 15, 6, 1, "neonmint")
    # face
    cut(v, 5, 13, 1, 24, 13, 10, (14, 7, 15, 8), "tan")
    v.rbox(7, 14, 3, 22, 22, 9, "tan", r=3.2)
    v.rbox(9, 14, 2, 20, 20, 5, "cream", r=2.2)
    face(v, 8, 16, "neonorange", w=4, h=5)
    v.box(13, 15, 0, 16, 17, 3, "cream").box(14, 17, 0, 15, 18, 1, "ink")
    v.box(5, 14, 10, 24, 27, 10, None)
    v.rbox(5, 20, 5, 8, 23, 8, "brown", r=1, mx=True).box(6, 21, 4, 7, 22, 5, "blush", mx=True)
    # top hat fit for a watchmaker
    v.box(11, 23, 5, 18, 23, 9, "choc").box(12, 24, 6, 17, 26, 8, "choc").box(12, 24, 6, 17, 24, 8, "teal")
    v.box(14, 3, 8, 16, 5, 10, "gemaqua")
    return finish(v, "honey", "mint", "neonyellow")


def metronome_meerkat():
    v = toy("metronome_meerkat", "Metronome Meerkat")
    v.use("brown", "tan", "cream", "blush", "gemgold", "red", "crimson", "cobalt", "azure")
    # the metronome: a walnut pyramid with a brass scale
    for y in range(4, 18):
        n = (y - 4) // 3
        v.box(5 + n, y, 8 + n // 2, 24 - n, y, 21 - n // 2, "brown" if y % 6 else "choc")
    v.box(4, 3, 7, 25, 4, 22, "gold")
    v.box(12, 5, 7, 17, 16, 9, "choc").box(14, 5, 7, 15, 16, 7, "ivory")
    for y in range(6, 17, 2):
        v.box(13, y, 7, 16, y, 7, "wine")
    v.box(10, 17, 10, 19, 18, 19, "gold")
    # its arm, mid swing, with a sliding weight and a star of steam at the tip
    v.box(13, 5, 5, 16, 7, 7, "gold").box(14, 6, 4, 15, 6, 5, "neonorange")
    rope(v, [(15, 6.5, 5), (24.6, 21.5, 5)], (1.05, 1.05), ("steel",))
    v.rbox(20, 13, 3, 24, 17, 6, "copper", r=1).box(21, 15, 3, 23, 15, 3, "neonyellow")
    v.box(23, 21, 3, 26, 24, 6, "gold").box(24, 22, 2, 25, 23, 6, "neonyellow")
    # meerkat standing guard on top, conductor's coat with tails
    v.box(14, 19, 14, 15, 19, 15, "tan")
    v.rbox(10, 19, 12, 19, 22, 18, "wine", r=1.6).box(13, 19, 11, 16, 22, 12, "ivory")
    v.box(14, 19, 14, 15, 19, 15, "wine")
    rope(v, [(10, 21.5, 14), (6, 20, 11), (5, 23.5, 9)], (1.4, 1.2), ("wine", "wine", "tan"))
    rope(v, [(5, 24, 9), (2.4, 29.4, 8)], (0.7, 0.7), ("ivory", "ivory", "neonyellow"))
    v.box(18, 19, 13, 20, 22, 16, "wine")
    cut(v, 8, 23, 8, 21, 23, 20, (14, 14, 15, 15), "tan")
    v.rbox(8, 24, 8, 21, 30, 18, "tan", r=2.6)
    v.decal(9, 24, 12, 28, "brown", mx=True)
    v.rbox(12, 24, 6, 17, 26, 9, "cream", r=1).box(14, 26, 5, 15, 26, 6, "ink")
    face(v, 9, 25, "neonorange", w=3, h=4, blush=None)
    v.box(7, 27, 12, 8, 29, 14, "choc", mx=True)
    # gold monocle band
    v.box(8, 30, 10, 21, 30, 16, "brown", only="tan").box(12, 31, 11, 17, 31, 15, "teal")
    # tail and gears on the side of the case
    rope(v, [(17, 19.5, 18), (21, 19, 21), (23.5, 23, 21), (22.5, 27, 21)], (1.2, 0.9), ("tan", "tan", "brown"))
    gear(v, 9, 14, 2, 4, 3.2, axis="x")
    gear(v, 14, 13, 2, 4, 2.6, "teal", "gold", axis="x", teeth=6)
    v.box(5, 9, 13, 6, 9, 14, "bronze")
    key(v, 23, 9, 14)
    v.box(14, 8, 13, 16, 10, 15, "gemgold")
    return finish(v, "neonyellow", "honey", "mint")


def clocktower_gargoyle():
    v = toy("clocktower_gargoyle", "Clocktower Gargoyle")
    v.use("gold", "bronze", "brown", "tan", "gemaqua", "neonmint", "rust", "red")
    # the tower: stone, buttresses, arched door, a lit clock on the front
    v.box(8, 3, 9, 21, 17, 21, "brown")
    for x in (7, 21):
        for z in (8, 20):
            v.box(x, 3, z, x + 1, 17, z + 1, "gold").box(x, 3, z, x + 1, 5, z + 1, "bronze")
    for x, y in ((9, 6), (19, 8), (18, 4), (9, 16)):
        v.decal(x, y, x + 1, y, "tan")
    v.box(13, 3, 8, 16, 6, 9, "choc").box(14, 7, 8, 15, 7, 9, "choc").put(15, 5, 7, "gold")
    dial(v, 15, 12.5, 7, 4.8, (0, 2), (2, 0))
    v.box(7, 18, 8, 22, 18, 22, "gold").box(6, 19, 7, 23, 19, 23, "bronze")
    v.box(6, 20, 7, 7, 20, 8, "teal", mx=True).box(6, 20, 22, 7, 21, 23, "teal", mx=True)
    # gears spilling from the walls
    gear(v, 9, 14, 4, 6, 3.4, "copper", "gold", axis="x")
    gear(v, 14, 15, 23, 25, 3.8, "gold", "teal", axis="x")
    gear(v, 8, 15, 23, 24, 2.6, "copper", "gold", axis="x", teeth=6)
    v.box(6, 9, 14, 8, 9, 14, "bronze").box(21, 14, 15, 23, 14, 15, "bronze").box(21, 8, 15, 23, 8, 15, "bronze")
    # patina gargoyle crouched on the ledge
    v.box(14, 20, 14, 15, 20, 15, "teal")
    v.rbox(10, 20, 11, 19, 23, 18, "teal", r=1.8)
    v.rbox(8, 20, 8, 11, 21, 12, "teal", r=0.8, mx=True)
    v.box(8, 20, 7, 8, 20, 7, "ivory", mx=True).box(10, 20, 7, 10, 20, 7, "ivory", mx=True)
    v.box(9, 24, 5, 20, 24, 18, None).box(14, 24, 12, 15, 24, 13, "teal")
    v.rbox(9, 25, 6, 20, 30, 15, "teal", r=2.2)
    shade(v, "teal", None, "mint", box=(9, 25, 6, 20, 30, 15))
    face(v, 10, 26, "neonorange", w=3, h=4, blush=None)
    v.box(12, 25, 4, 17, 26, 6, "mint").box(12, 24, 4, 12, 24, 4, "ivory", mx=True)
    rope(v, [(10, 30, 11), (7.6, 31, 11), (6.6, 31.4, 9)], (1.0, 0.7), ("gold", "bronze"), mx=True)
    # brass wings: ribs, copper skin and a gear for a shoulder
    v.cyl("z", 7, 22.5, 18, 19, 2.2, "gold", mx=True).cyl("z", 7, 22.5, 17, 17, 0.9, "neonorange", mx=True)
    v.box(8, 21, 18, 10, 22, 18, "gold", mx=True)
    for k, (x, y) in enumerate(((1.2, 30), (0.8, 25), (2.6, 20.6))):
        rope(v, [(6.5, 23, 19.5), (x, y, 19.5)], (0.8, 0.7), ("gold", "gold", "neonyellow"), mx=True)
    for y, x0, x1 in ((22, 3, 5), (23, 2, 5), (24, 2, 5), (25, 2, 5), (26, 2, 4), (27, 2, 4), (28, 2, 3)):
        v.box(x0, y, 20, x1, y, 20, "copper", mx=True)
    rope(v, [(17, 21, 18), (19, 20.6, 21), (22, 24, 22), (21, 27, 22)], (1.1, 0.8), ("teal", "teal", "mint", "neonorange"))
    v.box(14, 4, 14, 16, 6, 16, "gemaqua")
    # lamps either side of the door
    for x in (10, 19):
        v.box(x, 3, 5, x, 6, 5, "bronze").box(x - 1, 7, 4, x + 1, 8, 6, "neonyellow").box(x, 9, 5, x, 9, 5, "bronze")
    cut(v, 6, 18, 7, 23, 18, 23, (13, 13, 16, 16), "bronze")
    return finish(v, "neonyellow", "mint", "honey")


def windup_mouse():
    v = toy("windup_mouse", "Wind-Up Mouse")
    v.use("cream", "blush", "rose", "gemgold", "neonmint", "rust", "tan", "azure")
    # wheels
    for z in (7, 18):
        gear(v, 6, z + 0.5, 5, 7, 3.0, "bronze", "gold", axis="x")
        gear(v, 6, z + 0.5, 22, 24, 3.0, "bronze", "gold", axis="x")
        v.box(8, 5, z, 21, 6, z + 1, "steel")
    # tin body: copper shell with a cutaway that shows the works
    v.ell(15, 11, 13.5, 8.6, 7.6, 9.6, "copper", clip=(5, 18))
    v.box(6, 5, 4, 23, 6, 23, "gold", only="copper")
    v.box(14, 7, 3, 15, 18, 23, "honey", only="copper")
    for z in (9, 14, 19):
        v.box(5, 7, z, 24, 18, z, "bronze", only="copper")
    v.box(6, 9, 10, 9, 14, 17, None).box(9, 9, 10, 9, 14, 17, "choc").box(20, 9, 10, 23, 14, 17, None).box(20, 9, 10, 20, 14, 17, "choc")
    for lo in (7, 21):
        gear(v, 12.5, 12.5, lo, lo + 1, 2.4, "gold", "neonorange", axis="x", teeth=6)
        gear(v, 10.5, 16, lo, lo + 1, 1.4, "teal", "gold", axis="x", teeth=4)
    # head with huge tin ears
    v.box(5, 7, 0, 24, 21, 7, None)
    v.box(14, 12, 6, 15, 13, 8, "bronze")
    v.rbox(7, 7, 1, 22, 18, 6, "copper", r=3)
    v.rbox(9, 7, 1, 20, 11, 5, "cream", r=1.8)
    face(v, 8, 12, "neonmint", w=4, h=5)
    v.box(13, 10, 0, 16, 12, 2, "cream").box(14, 12, 0, 15, 13, 0, "neonorange")
    v.box(13, 8, 0, 13, 9, 1, "white", mx=True).box(14, 8, 0, 14, 9, 1, "white", mx=True)
    v.box(4, 10, 3, 7, 10, 3, "steel", mx=True).box(5, 8, 3, 7, 8, 3, "steel", mx=True)
    v.cyl("z", 6.5, 21.4, 3, 5, 4.6, "copper", mx=True).cyl("z", 6.5, 21.4, 3, 3, 3.4, "gold", mx=True, only="copper").cyl("z", 6.5, 21.4, 3, 3, 2.2, "rose", mx=True, only="gold")
    # the giant key in its back
    v.box(14, 18, 14, 15, 21, 15, "steel").box(13, 19, 13, 16, 19, 16, "bronze")
    ring(v, 10.6, 26, 15, 3.6, 1.2, "gold", axis="z")
    ring(v, 19.4, 26, 15, 3.6, 1.2, "gold", axis="z")
    v.rbox(13, 21, 13, 16, 29, 16, "gold", r=1).box(14, 24, 12, 15, 26, 12, "neonyellow")
    # braided wire tail with a plug of light
    rope(v, [(15, 8, 22), (18, 5, 23.4), (23, 4.6, 22.6), (26, 8, 21), (25.6, 13, 20)], (0.9, 0.9), ("steel", "bronze"), bands=16)
    v.box(24, 13, 19, 26, 15, 21, "neonorange")
    # a wedge of clockwork cheese
    for x in range(4):
        v.box(2 + x, 3, 2, 2 + x, 6 - x, 5, "honey")
    v.box(14, 9, 13, 16, 11, 15, "gemgold")
    return finish(v, "neonyellow", "mint", "ivory")


def alarm_rooster():
    v = toy("alarm_rooster", "Alarm Clock Rooster")
    v.use("red", "crimson", "rust", "amber", "gemaqua", "neonmint", "neonred")
    # clock body on two brass feet
    v.box(7, 3, 5, 11, 3, 12, "gold", mx=True).box(9, 4, 9, 10, 4, 10, "bronze", mx=True)
    v.cyl("z", 15, 12.5, 8, 18, 8.6, "teal").cyl("z", 15, 12.5, 8, 9, 8.8, "gold").cyl("z", 15, 12.5, 18, 18, 7.4, "bronze")
    v.cyl("z", 15, 12.5, 11, 11, 8.7, "mint", only="teal").cyl("z", 15, 12.5, 15, 15, 8.7, "mint", only="teal")
    dial(v, 15, 12.5, 7, 7.4, (-3, 2), (0, 4))
    v.box(5, 4, 7, 24, 5, 19, None)
    v.box(9, 4, 9, 10, 4, 10, "bronze", mx=True).box(14, 4, 12, 15, 5, 14, "steel")
    # wings like shutters of brass feathers
    for k, c in enumerate(("copper", "gold", "bronze")):
        v.box(3 - k // 2, 13 - 3 * k, 10 + k, 5, 15 - 3 * k, 17 + k, c, mx=True)
    v.box(5, 13, 12, 7, 14, 14, "bronze", mx=True)
    # tail: five springs of coloured tin with bells of light
    for k, (dx, c) in enumerate(((-8, "wine"), (-4, "teal"), (0, "copper"), (4, "gold"), (8, "rust"))):
        rope(v, [(15 + dx * 0.4, 14, 19), (15 + dx * 0.9, 20, 22.6), (15 + dx * 1.3, 24 - abs(dx) * 0.5, 22.4), (15 + dx * 1.45, 21.4 - abs(dx) * 0.5, 22.6)], (1.1, 1.0), (c, c, c, "neonorange"))
    # bells on the shoulders and the hammer between them
    for sx in (6.5,):
        v.ell(sx, 21.4, 13.5, 3.6, 3.0, 3.6, "gold", clip=(21, 24), mx=True)
        v.box(4, 21, 10, 8, 21, 16, "bronze", mx=True, only="gold").box(6, 24, 13, 6, 25, 13, "neonyellow", mx=True)
        v.box(7, 15, 13, 8, 20, 14, "steel", mx=True)
    # head with a comb of gear teeth
    v.box(9, 21, 4, 20, 31, 17, None)
    v.box(14, 20, 12, 15, 21, 13, "steel")
    v.rbox(10, 22, 6, 19, 28, 15, "ivory", r=2.4)
    v.box(10, 22, 6, 19, 22, 15, "copper", only="ivory")
    face(v, 10, 23, "neonorange", w=3, h=4, blush=None)
    v.box(13, 23, 4, 16, 24, 6, "amber").box(13, 22, 5, 13, 22, 5, "crimson", mx=True).box(14, 23, 3, 15, 23, 4, "gold")
    for z in (6, 9, 12):
        v.box(14, 29, z, 15, 30, z + 1, "red").box(14, 28, z, 15, 28, z + 2, "crimson")
        v.put(14, 31, z, "neonred").put(15, 31, z, "neonred")
    # sound waves on the floor, and an egg timer it guards
    for x, z in ((5, 5), (23, 5)):
        v.rbox(x, 3, z - 1, x + 2, 6, z + 1, "ivory", r=1).box(x, 5, z - 1, x + 2, 5, z + 1, "neonmint")
    v.box(14, 1, 12, 16, 3, 14, "gemaqua")
    return finish(v, "neonyellow", "neonorange", "ivory")


def mainspring_seahorse():
    """Stands side on, so the long snout, the S of its body and the curled tail all show from the front."""
    v = toy("mainspring_seahorse", "Mainspring Seahorse")
    v.use("neonmint", "gemaqua", "neoncyan", "blush")
    # low winding barrel, and the post it is wound on
    gear(v, 16, 14, 3, 3, 8.4, "gold", "bronze", 12, axis="y")
    v.box(17, 4, 13, 18, 7, 14, "steel")
    # tail: the mainspring, curling in on itself in front of the body
    rope(v, [(18.6, 12, 14), (19.4, 9, 14), (17.6, 6.4, 13.6), (13.6, 5.2, 13), (9.4, 6, 12.6), (7.4, 9, 12.4), (9, 12, 12.2), (12, 12, 12), (13, 9.6, 12), (11, 8.8, 12)],
         (2.4, 1.0), ("teal", "mint", "gold"), bands=24)
    v.cyl("z", 10.8, 9, 11, 13, 1.2, "neonorange")
    # body: a proud belly and an arched back, hooped in brass
    rope(v, [(18.4, 12.4, 14), (16.4, 15, 14), (15.8, 17.6, 14)], (2.8, 4.6), ("teal",))
    rope(v, [(15.8, 17.6, 14), (17.6, 20.4, 14), (18, 22, 14)], (4.6, 2.6), ("teal",))
    for y in (12, 15, 18, 21):
        v.box(8, y, 6, 23, y, 22, "gold", only="teal")
    v.ell(12, 17, 14, 2.6, 4.2, 4.2, "ivory", only="teal")
    # its works, turning in the side
    gear(v, 16.5, 17, 8, 9, 2.8, "copper", "neonorange", 8)
    gear(v, 16.5, 17, 18, 19, 2.8, "copper", "neonorange", 8)
    # back fin: a fan of clock hands
    for k in range(5):
        a = math.radians(-40 + 24 * k)
        rope(v, [(20.4, 16.4, 14), (20.6 + 6.4 * math.cos(a), 16.6 + 6.4 * math.sin(a), 14)], (0.9, 0.8), ("bronze", "neoncyan", "neonyellow"))
    # head bowed on the arch of the neck
    cut(v, 9, 22, 5, 24, 22, 22, (16, 13, 18, 14), "steel")
    v.rbox(11, 23, 9, 20, 29, 18, "teal", r=2.8)
    shade(v, "teal", None, "mint", box=(11, 23, 9, 20, 29, 18))
    # the long bugle of a snout
    rope(v, [(11.5, 25, 14), (4, 24, 14)], (1.9, 1.2), ("gold", "bronze", "gold", "gold"))
    v.cyl("x", 24, 14, 1, 1, 1.9, "honey").cyl("x", 24, 14, 1, 1, 0.9, "ink")
    # one great eye on each side, in a brass porthole
    for z, step in ((8, -1), (19, 1)):
        v.cyl("z", 15.5, 26, z, z, 2.9, "gold")
        v.box(14, 25, z + step, 16, 27, z + step, "ink").box(14, 27, z + step, 14, 27, z + step, "white").box(14, 25, z + step, 16, 25, z + step, "neonorange")
        v.box(18, 24, z, 19, 24, z, "blush", only="")
    # coronet of gear teeth, running down the neck
    for x, y in ((12, 30), (15, 30), (18, 30)):
        v.box(x, y, 13, x + 1, y, 14, "gold").box(x, y + 1, 13, x + 1, y + 1, 14, "neonyellow")
    v.box(21, 26, 13, 22, 27, 14, "gold").box(23, 26, 13, 23, 27, 14, "neonyellow")
    # brass weeds and bubbles of steam
    rope(v, [(25, 3, 20), (26, 6, 20), (24.8, 9, 20)], (1.0, 0.8), ("teal", "mint"), bands=6)
    rope(v, [(4, 3, 20), (3.4, 7, 20), (5, 11, 20), (4, 15, 20)], (1.0, 0.8), ("teal", "mint"), bands=8)
    for a, b, h in ((25, 6, 5), (4, 5, 4)):
        v.box(a, 3, b, a, h - 1, b, "steel").box(a - 1, h, b - 1, a + 1, h + 2, b + 1, "neoncyan")
    v.box(16, 1, 12, 18, 3, 14, "gemaqua")
    return finish(v, "neonyellow", "mint", "honey")


def stopwatch_kangaroo():
    v = toy("stopwatch_kangaroo", "Stopwatch Kangaroo")
    v.use("rust", "tan", "cream", "peach", "gemgold", "blush", "neonmint", "red")
    # spring legs: coiled steel over long tin feet
    v.rbox(6, 3, 3, 11, 4, 14, "copper", r=1, mx=True).box(6, 3, 3, 11, 3, 4, "gold", mx=True)
    for k, y in enumerate(range(5, 9)):
        v.cyl("y", 9, 12, y, y, 2.6 if k % 2 == 0 else 1.7, "steel" if k % 2 == 0 else "gunmetal", mx=True)
    # body with riveted belly plate
    v.rbox(7, 9, 7, 22, 18, 18, "rust", r=3.6)
    shade(v, "rust", None, "copper", box=(7, 9, 7, 22, 18, 18))
    gear(v, 11, 13, 4, 6, 3.6, "gold", "teal", axis="x")
    gear(v, 11, 13, 23, 25, 3.6, "gold", "teal", axis="x")
    # the pouch is a stopwatch, and someone small is timing you from it
    v.box(13, 16, 5, 16, 17, 7, "bronze")
    dial(v, 15, 12, 4, 5.0, (0, 3), (-2, 0), glow="neonmint")
    v.cyl("z", 15, 12, 6, 7, 5.0, "gold")
    v.box(9, 15, 4, 10, 16, 6, "neonorange", mx=True)
    v.rbox(12, 17, 3, 17, 20, 7, "peach", r=1.2).box(12, 21, 5, 12, 22, 5, "peach", mx=True)
    v.box(13, 18, 3, 13, 19, 3, "ink", mx=True).box(14, 18, 2, 15, 18, 3, "choc")
    # arms with boxing gloves of leather and brass
    rope(v, [(8, 16.4, 10), (4.4, 16, 8), (3.6, 18, 5)], (1.5, 1.3), ("copper", "steel", "copper"), mx=True)
    v.rbox(1, 17, 2, 5, 21, 6, "wine", r=1.4, mx=True).box(2, 17, 3, 4, 17, 6, "gold", mx=True)
    # head, long in the muzzle
    cut(v, 8, 19, 8, 21, 20, 19, (14, 12, 15, 13), "steel")
    v.rbox(8, 21, 6, 21, 26, 16, "rust", r=2.4)
    v.box(8, 20, 0, 21, 21, 7, None)
    v.box(12, 20, 4, 17, 20, 7, "peach")
    v.rbox(11, 22, 1, 18, 24, 7, "tan", r=1.2).box(13, 24, 0, 16, 25, 1, "ink").box(14, 23, 0, 15, 23, 1, "wine")
    face(v, 8, 22, "neonorange", w=3, h=4, blush=None)
    # tall ears made of clock hands
    for y, x0, x1 in ((26, 9, 11), (27, 8, 11), (28, 8, 11), (29, 8, 10), (30, 8, 10), (31, 9, 9)):
        v.box(x0, y, 11, x1, y, 12, "copper", mx=True)
    v.box(9, 26, 10, 10, 29, 10, "neonorange", mx=True)
    v.box(13, 27, 8, 16, 27, 13, "gold").box(14, 28, 9, 15, 28, 12, "neonyellow")
    # jointed tail, brass hoops
    rope(v, [(15, 11, 18), (15, 7, 21), (18, 4.4, 22), (23, 4.2, 21.6)], (2.2, 1.0), ("copper", "gold"), bands=10)
    v.box(23, 3, 20, 25, 5, 22, "neonorange")
    v.box(14, 11, 12, 16, 13, 14, "gemgold")
    return finish(v, "neonyellow", "honey", "mint")


ALL = [sundial_golem, pocket_watch_hedgehog, metronome_meerkat, clocktower_gargoyle, windup_mouse, alarm_rooster, mainspring_seahorse, stopwatch_kangaroo]
