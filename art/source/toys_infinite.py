"""The eight Infinite toys: loops without an end, in every colour there is."""
import math
import numpy as np
from voxlib import Vox
from fine import base, shade
from toys_high import ring
from forever import RAINBOW, rope, curve, heart, eye, face, cut, finish

W, H, D = 30, 32, 26
PASTEL = ("neonrose", "neonorange", "neonyellow", "neonmint", "neoncyan", "neonblue", "neonviolet")


def toy(id, name, ground="purple", deep="plum"):
    """A dark violet stage with a rainbow running round its edge for ever."""
    v = base(Vox(id, name, "Infinite", W, H, D), ground, deep)
    v.use("white", "ivory", "ink", "gold", "cloud", "lilac", "neonwhite", "neonviolet", *RAINBOW)
    for x in range(2, 28):
        for z in range(2, 24):
            if v.g[x, 1, z] and not v.g[x, 2, z]:
                turn = (math.atan2(z - 13, x - 15) / math.tau) % 1
                v.g[x, 1, z] = v.keys[RAINBOW[int(turn * 16) % 8]]
    return v


def prism_peacock():
    v = toy("prism_peacock", "Prism Peacock", "midnight", "void")
    v.use("cobalt", "azure", "aqua", "amber", "honey", "gemaqua", "glass", "teal", "blush", *PASTEL)
    # the fan: eleven feathers, each a colour of its own with a bright eye near the tip
    n = 11
    for i in range(n):
        a = math.radians(-14 + 208 * i / (n - 1))
        c, bright = RAINBOW[i % 8], PASTEL[i % 7]
        dx, dy = math.cos(a), math.sin(a)
        z = 18.5 + (i % 2) * 1.6
        rope(v, [(15 + 3 * dx, 13 + 3 * dy, z), (15 + 12.2 * dx, 14.5 + 13.6 * dy, z)], (0.9, 2.1), ("teal", c, c, c, c, c))
        x, y = 15 + 11.2 * dx, 14.5 + 12.6 * dy
        v.cyl("z", x, y, int(z) - 2, int(z) - 1, 1.9, "gold").cyl("z", x, y, int(z) - 2, int(z) - 2, 1.2, bright)
        v.cyl("z", 15 + 6.8 * dx, 14.2 + 7.6 * dy, int(z) - 1, int(z) - 1, 0.9, bright)
    v.cyl("z", 15, 13, 17, 19, 4.6, "cobalt").box(14, 9, 14, 15, 11, 18, "cobalt")
    # feet and plump body with scale rows
    v.box(10, 3, 10, 11, 5, 11, "amber", mx=True).box(9, 3, 7, 12, 3, 11, "amber", mx=True)
    v.ell(15, 9.4, 11, 6.2, 5.2, 5.2, "azure")
    shade(v, "azure", "cobalt", None, 0.3)
    v.ell(15, 9, 7.4, 3.8, 3.8, 2.4, "aqua", only="azure")
    for y in (7, 9, 11):
        for x in range(12 + (y // 2) % 2, 18, 2):
            v.paint(x, y, "neoncyan")
    # wings folded like cut glass
    for k, c in enumerate(("cobalt", "neonviolet", "neonblue")):
        v.box(7 - k // 2, 11 - 2 * k, 8 + k, 8 - k // 2, 13 - 2 * k, 14 + k, c, mx=True)
    # head
    cut(v, 8, 15, 4, 21, 15, 15, (14, 10, 15, 11), "azure")
    v.rbox(8, 16, 4, 21, 24, 14, "azure", r=3.4)
    face(v, 9, 18, "neonyellow", w=4, h=5)
    v.box(13, 17, 2, 16, 18, 4, "honey").box(14, 16, 2, 15, 17, 3, "amber")
    # crest of little prisms
    for x, h, c in ((10, 27, "neonrose"), (12, 28, "neonyellow"), (14, 29, "neonwhite"), (16, 28, "neonmint"), (18, 27, "neonblue")):
        v.box(x, 25, 9, x, h - 1, 9, "gold").box(x, h, 8, x + 1, h + 1, 9, c)
    v.box(8, 15, 10, 21, 15, 10, None).box(14, 15, 10, 15, 15, 11, "azure")
    # a prism splitting light across the stage
    for y in range(4):
        v.box(3 + y // 2, 3 + y, 4, 7 - (y + 1) // 2, 3 + y, 6, "glass")
    for i, c in enumerate(("neonrose", "neonyellow", "neonmint", "neonblue")):
        v.box(9, 2, 4 + i, 24, 2, 4 + i, c)
    v.box(14, 6, 11, 16, 8, 13, "gemaqua")
    return finish(v, "neonrose", "neonyellow", "neoncyan")


def loop_dragon():
    v = toy("loop_dragon", "Loop Dragon")
    v.use("cream", "honey", "amber", "rose", "cobalt", "gemgold", *PASTEL)
    # cloud it floats over
    for x, z, r in ((9, 13, 3.6), (15, 11, 4.2), (21, 13, 3.6), (15, 16, 4.0)):
        v.ell(x, 3.4, z, r * 1.2, r * 0.8, r, "cloud", clip=(3, 5))
    v.box(14, 5, 15, 15, 12, 16, "gold")
    # a body in the shape of forever, two loops that cross in the middle
    def loop(t):
        a = t * math.tau
        k = 1 + math.sin(a) ** 2
        return 15 + 11.6 * math.cos(a) / k, 15.5 + 16.6 * math.sin(a) * math.cos(a) / k, 15.5 + 2.8 * math.sin(a)
    path = curve(loop, 90)
    rope(v, path, 2.7, RAINBOW, bands=16)
    for i in range(3, 90, 6):          # fins along the outside
        x, y, z = path[i]
        ox, oy = x - (22 if x > 15 else 8), y - 15.5
        size = math.hypot(ox, oy) or 1
        px, py = x + 3.0 * ox / size, y + 3.0 * oy / size
        if 0 <= px < 29 and 8 < py < 30:
            v.box(int(px), int(py), int(z) - 1, int(px) + 1, int(py), int(z), "gold", only="")
    # paler belly plates on the front of the coils
    for i in range(0, 90, 3):
        x, y, z = path[i]
        v.ell(x, y, z - 2.6, 1.2, 1.2, 1.2, "ivory", only=RAINBOW[int(i / 90 * 16) % 8])
    # head in the middle, about to catch its own tail
    v.box(7, 17, 1, 22, 31, 11, None)
    v.box(14, 16, 9, 15, 18, 13, "purple")
    v.rbox(8, 18, 3, 21, 26, 11, "lilac", r=3)
    shade(v, "lilac", "purple", "white", 0.2, box=(8, 18, 3, 21, 26, 11))
    face(v, 9, 20, "neonyellow", w=3, h=5)
    v.rbox(11, 17, 0, 18, 19, 5, "cream", r=1.2)
    v.box(12, 19, 0, 12, 19, 0, "ink", mx=True).box(11, 16, 1, 11, 16, 1, "white", mx=True)
    # the tail tip in its teeth
    rope(v, [(12, 16.4, 1.4), (17, 16.4, 1.4), (20, 15, 3), (22.6, 12, 6), (23, 11, 11)], (1.0, 1.6), ("neonrose", "red", "orange"))
    # antlers, ears and a flowing mane
    rope(v, [(10.5, 26, 9), (8.6, 28, 9), (8, 31.4, 9)], (1.1, 0.9), ("gold", "gold", "neonyellow"), mx=True)
    v.box(5, 28, 8, 7, 28, 9, "gold", mx=True)
    v.box(5, 22, 7, 7, 24, 9, "neonviolet", mx=True)
    for i, c in enumerate(PASTEL):
        v.box(12 + (i % 2) * 2, 27 - max(0, i - 2) * 2, 5 + min(i, 6), 14 + (i % 2) * 2, 28 - max(0, i - 2) * 2, 6 + min(i, 6), c)
    v.box(14, 3, 12, 16, 5, 14, "gemgold")
    return finish(v, "neonyellow", "neonrose", "neoncyan")


def endless_dachshund():
    v = toy("endless_dachshund", "Endless Dachshund", "sage", "forest")
    v.use("tan", "brown", "rust", "peach", "red", "neonred", "neonyellow", "gemgold", "blush", "forest", "neonrose", "honey", "cream")
    # hind end on the left at the back, up and over a full loop, and down to the front
    road = [(5, 7.5, 21), (10, 7, 21)] + curve(
        lambda t: (15 + 9.2 * math.sin(t * math.tau), 17.4 - 10.2 * math.cos(t * math.tau), 21 - 6 * t), 40) + [(15, 7.5, 13), (15, 7.5, 10)]
    rope(v, road, 2.9, ("tan",))
    # a striped jumper that goes all the way round
    rope(v, road[3:-3], 3.3, RAINBOW, bands=16, only=None)
    ring(v, 15, 17.4, 18, 6.0, 0.9, "cloud", axis="z", only=RAINBOW[0])
    # back legs, and a tail that wags
    for x, z in ((3, 18), (3, 22), (8, 22)):
        v.rbox(x, 3, z, x + 2, 6, z + 2, "brown", r=0.8)
    rope(v, [(3.5, 8, 21), (1.8, 11, 21), (2, 15, 20)], (1.1, 0.8), ("tan", "brown"))
    # chest and front paws
    v.rbox(10, 5, 7, 19, 11, 14, "tan", r=2.4)
    v.box(12, 5, 7, 17, 10, 8, "cream", only="tan")
    v.rbox(9, 3, 4, 12, 6, 9, "brown", r=1, mx=True)
    v.box(9, 3, 3, 9, 3, 4, "cream", mx=True).box(11, 3, 3, 11, 3, 4, "cream", mx=True)
    # collar with an endless tag
    v.box(10, 11, 7, 19, 11, 13, "neonred")
    v.cyl("z", 13, 9, 5, 6, 1.6, "gold").cyl("z", 17, 9, 5, 6, 1.6, "gold").box(12, 8, 5, 12, 9, 5, "neonyellow").box(16, 8, 5, 16, 9, 5, "neonyellow")
    # long sweet head in front of the loop
    v.box(4, 12, 2, 25, 24, 14, None)
    v.box(14, 12, 9, 15, 12, 10, "tan")
    v.rbox(7, 13, 4, 22, 22, 13, "tan", r=3.4)
    shade(v, "tan", None, "rust", box=(7, 13, 4, 22, 22, 13))
    face(v, 8, 17, "honey", w=4, h=4)
    v.decal(8, 21, 10, 21, "cream", mx=True)
    v.rbox(11, 13, 0, 18, 17, 6, "cream", r=1.6).box(13, 16, 0, 16, 17, 1, "ink").put(13, 17, 0, "white")
    v.box(13, 13, 0, 16, 13, 1, "neonrose")
    # velvet ears
    v.rbox(4, 11, 7, 7, 20, 11, "rust", r=1.4, mx=True)
    v.box(4, 12, 7, 6, 13, 7, "brown", mx=True)
    # little propeller cap, and butterflies going round too
    v.box(12, 23, 7, 17, 23, 11, "azure").box(13, 24, 8, 16, 24, 10, "yellow").box(14, 25, 9, 15, 25, 9, "red")
    for x, z in ((6, 5), (24, 6), (22, 19), (13, 20), (25, 13)):
        v.put(x, 3, z, "forest").box(x - 1, 4, z, x + 1, 4, z, "neonrose").put(x, 4, z, "neonyellow")
    v.box(14, 6, 10, 16, 8, 12, "gemgold")
    return finish(v, "neonyellow", "neonrose", "cream")


def nine_tail_fox():
    v = toy("nine_tail_fox", "Nine Tail Fox", "plum", "midnight")
    v.use("crimson", "neonred", "blush", "neonrose", "honey", "gemviolet", "silver", *PASTEL)
    # nine tails, one for each life it still has
    for i in range(9):
        a = math.radians(-8 + 196 * i / 8)
        c, tip = RAINBOW[i % 8], PASTEL[i % 7]
        dx, dy = math.cos(a), math.sin(a)
        z = 18 + (i % 2) * 2.4
        pts = [(15 + 2 * dx, 8 + 2 * dy, 17), (15 + 7 * dx, 11 + 9 * dy, z), (15 + 12 * dx, 13.5 + 15 * dy + (2 if abs(dx) > 0.8 else 0), z)]
        rope(v, pts, (1.0, 2.3), ("white", c, c, c, "white", tip))
    # sitting body and bib
    v.rbox(9, 3, 8, 20, 12, 17, "white", r=3.4)
    shade(v, "white", "lilac", None, 0.25, box=(9, 3, 8, 20, 12, 17))
    v.rbox(9, 3, 4, 13, 8, 9, "white", r=1.4, mx=True)
    for x in (9, 11, 13):
        v.box(x, 3, 3, x, 4, 4, "crimson", mx=True)
    v.box(12, 8, 7, 17, 11, 7, "ivory").box(13, 7, 7, 16, 7, 7, "ivory")
    # rope collar with a bell
    v.box(10, 12, 7, 19, 12, 16, "crimson")
    v.rbox(13, 9, 4, 16, 12, 7, "gold", r=1.2).box(14, 9, 4, 15, 10, 4, "ink")
    # big head with a painted mask
    v.box(6, 14, 14, 23, 24, 15, None)
    cut(v, 6, 13, 2, 23, 13, 16, (14, 11, 15, 12), "white")
    v.rbox(6, 14, 4, 23, 23, 13, "white", r=3.8)
    v.box(4, 14, 7, 5, 16, 10, "ivory", mx=True).box(3, 16, 8, 5, 18, 9, "ivory", mx=True)
    face(v, 8, 16, "neonviolet", w=4, h=5)
    v.decal(8, 21, 11, 21, "neonred", mx=True).decal(6, 19, 7, 20, "neonred", mx=True)
    v.decal(14, 20, 15, 23, "neonred").decal(13, 22, 16, 22, "neonred")
    v.rbox(12, 14, 1, 17, 16, 5, "ivory", r=1.2).box(14, 16, 1, 15, 16, 2, "ink")
    # tall ears
    for k in range(6):
        v.box(6 + k // 2, 23 + k, 8, 11 - (k + 1) // 2, 23 + k, 10, "white" if k < 4 else "crimson", mx=True)
    v.box(8, 23, 7, 9, 26, 8, "neonrose", mx=True)
    # floating fox fire on thin wicks
    for x, z, c in ((4, 5, "neoncyan"), (25, 5, "neonrose"), (3, 12, "neonyellow"), (26, 12, "neonmint")):
        v.box(x, 3, z, x, 5, z, "silver").box(x - 1, 6, z - 1, x + 1, 8, z + 1, c).box(x, 9, z, x, 10, z, "neonwhite")
    v.box(14, 5, 11, 16, 7, 13, "gemviolet")
    return finish(v, "neonrose", "neonyellow", "neoncyan")


def spiral_nautilus():
    v = toy("spiral_nautilus", "Spiral Nautilus", "cobalt", "midnight")
    v.use("cream", "peach", "honey", "rose", "blush", "gemaqua", "aqua", "neonrose", *PASTEL)
    # the shell: a golden spiral, a new colour for every room
    x, y, z = np.indices(v.g.shape) + 0.5
    cx, cy, cz = 17.0, 18.4, 15.0
    dx, dy = x - cx, y - cy
    r = np.hypot(dx, dy)
    turn = np.arctan2(dy, dx) / math.tau
    wind = (np.log(np.maximum(r, 0.4) / 12.6) / 0.98 - turn + 0.62)
    thick = 1.4 + 6.6 * np.sqrt(np.clip(1 - (r / 13.2) ** 2, 0, 1)) * (0.55 + 0.45 * np.sqrt(np.clip(1 - (2 * (wind % 1) - 1) ** 2, 0, 1)))
    thick = np.round(thick / 2) * 2
    shell = (r <= 12.6) & (np.abs(z - cz) <= thick)
    rooms = (np.floor((turn + np.floor(wind)) * 9).astype(int)) % 8
    for i, c in enumerate(RAINBOW):
        v.g[shell & (rooms == i)] = v.keys[c]
    seam = shell & ((wind % 1) < 0.13)
    v.g[seam] = v.keys["ivory"]
    v.g[shell & (r < 1.9)] = v.keys["neonwhite"]
    v.box(3, 3, 5, 28, 6, 25, None)
    # stand of coral and foam
    v.rbox(11, 3, 11, 22, 5, 19, "rose", r=2)
    for a, b, h, c in ((23, 5, 6, "rose"), (25, 9, 5, "orange"), (24, 18, 5, "pink"), (5, 20, 8, "rose"), (3, 17, 6, "orange")):
        v.box(a, 3, b, a + 1, h, b + 1, c).box(a - 1, h - 2, b, a + 2, h - 2, b, c).box(a, h + 1, b, a, h + 1, b, "neonrose")
    # the owner leaning out of its front door
    v.box(2, 6, 0, 20, 17, 11, None)
    v.box(10, 11, 11, 11, 12, 13, "peach")
    v.rbox(3, 7, 3, 18, 16, 10, "peach", r=3)
    shade(v, "peach", "blush", None, 0.2, box=(3, 7, 3, 18, 16, 10))
    v.rbox(2, 15, 2, 19, 18, 10, "honey", r=1.6)
    for a in range(3, 19, 3):
        v.box(a, 17, 2, a + 1, 18, 9, "orange", only="honey")
    v.box(2, 18, 8, 20, 18, 11, None)
    v.box(15, 6, 14, 17, 6, 16, "ivory")
    eye(v, 5, 10, 4, 4, "neonrose")
    eye(v, 13, 10, 4, 4, "neonrose")
    v.decal(3, 8, 5, 9, "rose").decal(16, 8, 18, 9, "rose").decal(10, 9, 11, 9, "ink")
    # tentacles in every colour, curling at the ends
    for i, a in enumerate((4, 7, 10, 13, 16)):
        c = PASTEL[i]
        rope(v, [(a + 1, 8, 5), (a + 0.6, 6.2, 4), (a + 0.5 + (i - 2), 5.4, 2), (a + 0.5 + (i - 2) * 1.4, 7, 1)], (1.2, 0.9), ("peach", "blush", c))
    # pearls and bubbles
    for a, b, c in ((22, 4, "neonwhite"), (21, 22, "neoncyan"), (8, 22, "neonwhite")):
        v.box(a, 3, b, a + 1, 4, b + 1, c)
    v.box(15, 3, 14, 17, 5, 16, "gemaqua")
    return finish(v, "neonwhite", "neonrose", "neoncyan")


def kaleido_jellyfish():
    v = toy("kaleido_jellyfish", "Kaleido Jellyfish", "midnight", "void")
    v.use("roseglass", "glass", "blush", "gemviolet", "silver", "cobalt", *PASTEL)
    # mirrors around the stage
    for k in range(6):
        a = k * math.pi / 3 + 0.2
        x, z = int(15 + 10.4 * math.cos(a)), int(13 + 9 * math.sin(a))
        v.box(x - 1, 3, z - 1, x, 3 + k % 2, z, PASTEL[k % 7]).box(x, 4 + k % 2, z, x, 4 + k % 2, z, "glass")
    # bell: a kaleidoscope of six mirrored wedges
    x, y, z = np.indices(v.g.shape) + 0.5
    dx, dz = x - 15, z - 13
    bell = (dx / 13.4) ** 2 + ((y - 18) / 12.6) ** 2 + (dz / 11.6) ** 2 <= 1
    bell &= y > 18
    r = np.hypot(dx / 13.4, dz / 11.6)
    wedge = np.abs(((np.arctan2(dz, dx) / (math.pi / 3)) % 1) * 2 - 1)
    tone = np.floor(r * 4 + wedge * 1.2).astype(int) % 7
    for i, c in enumerate(("purple", "pink", "yellow", "aqua", "azure", "lilac", "red")):
        v.g[bell & (tone == i)] = v.keys[c]
    v.g[bell & (r < 0.17)] = v.keys["neonwhite"]
    # calm face band on the front, frilled glowing hem
    front = bell & (z < 8.5) & (np.abs(dx) < 9.5) & (y < 27)
    v.g[front] = v.keys["lilac"]
    v.box(3, 18, 2, 26, 18, 24, None, only="")
    hem = ((dx / 13.6) ** 2 + (dz / 11.8) ** 2 <= 1) & (y > 17) & (y < 19) & ((dx / 11) ** 2 + (dz / 9.2) ** 2 > 1)
    v.g[hem] = v.keys["neonviolet"]
    drop = hem & (np.floor(np.arctan2(dz, dx) * 5).astype(int) % 2 == 0)
    v.g[:, 16][drop[:, 18] | drop[:, 17]] = v.keys["neonrose"]
    v.g[:, 17][hem[:, 17] | hem[:, 18]] = v.keys["neonviolet"]
    face(v, 8, 20, "neoncyan", w=4, h=5)
    v.decal(14, 20, 15, 20, "neonrose")
    # hollow underside so the arms can be cut free
    v.box(6, 18, 6, 23, 20, 19, None)
    v.box(14, 17, 12, 15, 21, 13, "neonrose")
    # frilly middle arms and long outer tentacles, each a rainbow
    rope(v, [(15, 17.5, 13), (13.5, 13, 12), (16.5, 9, 13.6), (15, 3.5, 13)], (1.7, 2.3), ("blush", "roseglass", "pink", "blush"), bands=12)
    for k in range(6):
        a = k * math.pi / 3 + 0.5
        cx, cz = math.cos(a), math.sin(a)
        s = 1 if k % 2 else -1
        pts = [(15 + 11.4 * cx, 17, 13 + 9.6 * cz), (15 + 9 * cx + s, 12.5, 13 + 8.4 * cz), (15 + 10.4 * cx - s, 8.5, 13 + 8.6 * cz), (15 + 8 * cx, 7.4, 13 + 7 * cz)]
        rope(v, pts, (1.2, 0.9), RAINBOW[k:] + RAINBOW[:k], bands=4)
    for a, b in ((8, 5), (21, 20), (5, 15), (24, 11)):
        v.box(a, 3, b, a, 3, b, "neonwhite")
    v.box(14, 3, 12, 16, 5, 14, "gemviolet")
    return finish(v, "neonrose", "neonyellow", "neoncyan")


def pinwheel(v, cx, cy, z, r, flip=False):
    """Eight curled sails round a gold pin."""
    x, y, _ = np.indices(v.g.shape) + 0.5
    d = np.hypot(x - cx, y - cy)
    t = (np.arctan2(y - cy, (cx - x) if flip else (x - cx)) / math.tau + d * 0.022) % 1
    sail = np.floor(t * 8).astype(int)
    edge = r - 2.6 * ((t * 8) % 1)
    zi = np.indices(v.g.shape)[2]
    for i, c in enumerate(RAINBOW):
        v.g[(sail == i) & (d <= edge) & (zi >= z + i % 2) & (zi <= z + 1)] = v.keys[c]
    v.cyl("z", cx, cy, z - 1, z + 1, 1.5, "gold").cyl("z", cx, cy, z - 2, z - 1, 0.8, "neonwhite")
    return v


def pinwheel_pegasus():
    v = toy("pinwheel_pegasus", "Pinwheel Pegasus", "azure", "cobalt")
    v.use("blush", "neonyellow", "honey", "gemgold", "neonrose", "silver", "peach", *PASTEL)
    # clouds to gallop on
    for x, z, r in ((7, 8, 3), (22, 7, 3), (8, 19, 3.4), (22, 19, 3.4), (15, 13, 4)):
        v.ell(x, 3, z, r * 1.4, r * 0.75, r * 1.1, "cloud", clip=(3, 6)).ell(x, 4, z, r, r * 0.5, r * 0.8, "white", only="cloud")
    # body and golden hooves
    for z in (8, 17):
        v.rbox(9, 5, z, 12, 9, z + 3, "white", r=0.8, mx=True).box(9, 4, z, 12, 5, z + 3, "honey", mx=True)
    v.rbox(8, 8, 8, 21, 15, 21, "white", r=3.4)
    shade(v, "white", "lilac", None, 0.25, box=(8, 8, 8, 21, 15, 21))
    heart(v, 15, 11.5, 7, 8, 2.6, "neonrose")
    # wings that are pinwheels, each on one thin axle
    v.box(5, 13, 16, 8, 14, 17, "gold", mx=True)
    v.box(5, 13, 16, 6, 19, 17, "gold", mx=True)
    pinwheel(v, 5.5, 19.5, 14, 7.4)
    pinwheel(v, 24.5, 19.5, 14, 7.4, flip=True)
    # head
    v.box(8, 16, 1, 21, 31, 13, None)
    v.box(14, 16, 10, 15, 17, 11, "white")
    v.rbox(8, 17, 4, 21, 26, 12, "white", r=3)
    face(v, 9, 20, "neonblue", w=3, h=5)
    v.rbox(10, 16, 1, 19, 19, 6, "peach", r=1.5).box(12, 18, 1, 12, 18, 1, "pink", mx=True)
    v.box(8, 26, 8, 10, 28, 9, "white", mx=True).box(9, 26, 7, 9, 27, 7, "blush", mx=True)
    # a rainbow mane falling to one side, and the tail
    for i, c in enumerate(RAINBOW[:7]):
        v.box(11 + i, 26, 5, 11 + i, 28 - abs(i - 3) // 2, 11, c)
        v.box(11 + i, 25 - i // 3, 3, 11 + i, 26, 5, c, only="")
    rope(v, [(15, 14, 21), (19, 13, 23), (23, 9, 23), (24, 5, 22)], (1.6, 2.0), RAINBOW)
    v.box(14, 29, 7, 15, 29, 8, "gold").box(14, 30, 7, 15, 31, 7, "neonyellow")
    v.box(14, 10, 14, 16, 12, 16, "gemgold")
    return finish(v, "neonrose", "neonyellow", "neoncyan")


def coil_caterpillar():
    v = toy("coil_caterpillar", "Coil Caterpillar", "sage", "forest")
    v.use("green", "forest", "mint", "honey", "gemaqua", "blush", "neonyellow", "neonrose", "neonmint", "cocoa", "cream", *PASTEL)
    # a big leaf to bounce on
    v.ell(15, 3, 13, 12, 1.4, 9.8, "green", clip=(3, 4))
    v.box(4, 4, 13, 25, 4, 13, "lime", only="green")
    for x in range(6, 24, 4):
        v.box(x, 4, 7, x, 4, 19, "lime", only="green")
    # the coil: three and a half turns of rainbow spring
    turns = 3.5
    path = curve(lambda t: (15 - 8.4 * math.sin(t * turns * math.tau), 5.6 + 12.6 * t, 13.5 + 7.0 * math.cos(t * turns * math.tau)), 140)
    rope(v, path, 1.75, RAINBOW, bands=40)
    # little feet all the way along
    for i in range(4, 140, 9):
        x, y, z = path[i]
        ox, oz = (x - 15) / 8.4, (z - 13.5) / 7.0
        v.box(int(x + 2.2 * ox), int(y) - 1, int(z + 2.2 * oz), int(x + 2.2 * ox), int(y) - 1, int(z + 2.2 * oz), "neonyellow", only="")
    # glowing stem in the middle with the Core on it
    v.box(14, 4, 12, 16, 7, 14, "cocoa")
    v.box(14, 8, 12, 16, 10, 14, "gemaqua")
    # tail bobble
    x, y, z = path[0]
    v.ell(x + 2, 6, z + 1, 1.6, 1.6, 1.6, "neonrose")
    # head sitting on the last turn
    v.box(5, 19, 2, 24, 31, 13, None)
    x, y, z = path[-1]
    rope(v, [path[-1], (15, 19, 8.5)], 1.4, ("purple",))
    v.rbox(6, 20, 3, 23, 28, 14, "lime", r=3.8)
    shade(v, "lime", "green", "mint", 0.2, box=(6, 20, 3, 23, 28, 14))
    face(v, 8, 22, "neonrose", w=4, h=5)
    v.rbox(13, 21, 2, 16, 22, 4, "neonyellow", r=0.8)
    # curling feelers and a tiny leaf umbrella hat
    rope(v, [(10, 28, 9), (8.4, 30, 9), (5.6, 30.6, 9)], (0.9, 0.9), ("forest",), mx=True)
    v.box(3, 29, 8, 5, 31, 10, "neonrose", mx=True)
    v.box(12, 29, 7, 17, 29, 11, "red").box(13, 30, 8, 16, 30, 10, "red").box(14, 31, 9, 15, 31, 9, "forest")
    for x, z in ((12, 7), (15, 7), (17, 8)):
        v.put(x, 29, z, "white")
    # dew drops and flowers
    for x, z, c in ((4, 6, "neoncyan"), (25, 7, "neoncyan"), (24, 20, "neonrose"), (5, 20, "neonyellow")):
        v.box(x, 3, z, x + 1, 4, z + 1, c)
    return finish(v, "neonyellow", "neonrose", "neoncyan")


ALL = [prism_peacock, loop_dragon, endless_dachshund, nine_tail_fox, spiral_nautilus, kaleido_jellyfish, pinwheel_pegasus, coil_caterpillar]
