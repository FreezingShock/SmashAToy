"""The eight Abyssal toys: the floor of the deepest sea, where everything makes its own light. Dark teal ground,
glowing coral, and bodies in warm or bright colours so they stand out from the water."""
import math
import numpy as np
from fine import shade, spots, sprite
from toys_high import tube, ring
from forever import rope, curve, face, cut, eye, finish
from realms import dark_eyes, realm, kelp, coral, cone, face_at, star, big_star, rocks


def toy(id, name, ground="lagoon", deep="abyss"):
    v = realm(id, name, "Abyssal", ground, deep).use("neoncyan", "neonmint", "neonviolet", "sand", "blush", "aqua")
    for x, z in ((4, 8), (8, 21), (22, 22), (25, 9), (13, 4), (19, 5)):
        v.put(x, 2, z, "aqua")
    return v


def bubbles(v, *places):
    """Bubbles on hair-thin stems of light."""
    v.use("neonwhite")
    for x, y, z in places:
        v.box(x, 3, z, x, y - 1, z, "aqua").box(x - 1, y, z - 1, x, y + 1, z, "neoncyan").put(x - 1, y + 1, z - 1, "neonwhite")
    return v


def trench_turtle():
    v = toy("trench_turtle", "Trench Turtle")
    v.use("mint", "jade", "pine", "navy", "cobalt", "purple", "cream", "lilac", "neonyellow", "neonrose", "coral", "gemaqua", "teal")
    # one rock under the middle; everything else floats
    v.rbox(12, 3, 12, 17, 4, 17, "abyss", r=1).box(14, 5, 14, 15, 5, 16, "abyss")
    # flippers, spotted
    rope(v, [(8, 7, 14), (3, 6.8, 13), (2.4, 7.6, 7)], (2.0, 1.7), ("mint",), mx=True)
    rope(v, [(10, 7.4, 18), (5, 6.6, 20), (2.4, 6, 21)], (1.9, 1.3), ("mint",), mx=True)
    spots(v, "mint", "jade", ((4, 8, 11), (26, 8, 11), (2.4, 9, 7), (27.6, 9, 7), (5, 7, 21), (25, 7, 21)), 1.1)
    # shell: a deep dome of glowing plates over a pale rim
    v.rbox(6, 6, 8, 23, 8, 23, "purple", r=4)
    v.ell(15, 8, 15.5, 9.0, 9.0, 8.0, "navy", clip=(8, 18))
    x, y, z = np.indices(v.g.shape) + 0.5
    for cx, cy, cz in ((15, 17, 15.5), (9.5, 14.4, 12), (20.5, 14.4, 12), (9.5, 14.4, 19), (20.5, 14.4, 19), (15, 14, 22), (7, 10.6, 15.5), (23, 10.6, 15.5)):
        near = (x - cx) ** 2 + (y - cy) ** 2 + (z - cz) ** 2
        v._set(near <= 7.5, "neoncyan", "navy")
        v._set(near <= 2.6, "cobalt", "neoncyan")
    # a coral garden on top, each on a thin stem
    for sx, sz, h, c in ((10, 17, 24, "neonviolet"), (19, 17, 26, "neonrose"), (15, 20, 27, "neonviolet")):
        v.box(sx, 14, sz, sx, h, sz, "lilac")
        v.ell(sx + .5, h + 1.4, sz + .5, 2.7, 1.9, 2.7, c)
        v.box(sx - 1, h, sz - 1, sx + 1, h, sz + 1, "lilac")
    rope(v, [(9, 11.5, 19), (7, 13, 20), (5.5, 17, 20), (6.5, 21, 20)], (1.0, 0.8), ("coral", "coral", "neonrose"))
    rope(v, [(21, 11.5, 19), (23, 13, 19.4), (25, 17, 19.6), (24, 21, 20)], (1.0, 0.8), ("coral", "coral", "neonrose"))
    # the big sleepy head
    v.box(6, 5, 0, 23, 22, 9, None)
    v.box(14, 9, 8, 15, 10, 10, "mint")
    v.rbox(7, 7, 1, 22, 18, 9, "mint", r=3.6)
    shade(v, "mint", "jade", None, 0.2, box=(7, 7, 1, 22, 18, 9))
    v.rbox(10, 7, 0, 19, 10, 3, "cream", r=1.6).box(13, 10, 0, 13, 10, 0, "jade", mx=True).box(13, 8, 0, 16, 8, 0, "jade")
    face(v, 8, 11, "neonviolet", w=4, h=5)
    spots(v, "mint", "jade", ((10, 18, 5), (18, 18, 6), (15, 18, 8)), 1.3)
    # the lantern it hunts naps with
    rope(v, [(15, 18, 6), (15, 22, 6.4), (15, 24.4, 4.6), (15, 23.8, 2.8)], (0.9, 0.8), ("teal",))
    v.ell(15, 21.6, 2.6, 2.3, 2.3, 2.3, "neonyellow")
    v.box(14, 1, 14, 16, 3, 16, "gemaqua")
    return finish(v, "neoncyan", "neonviolet", "neonyellow")


def coral_sea_bunny():
    v = toy("coral_sea_bunny", "Coral Sea Bunny")
    v.use("cloud", "cream", "pink", "neonrose", "coral", "honey", "gempink", "ash", "neonyellow", "rose")
    # a real sea slug: fluffy, spotted, with rabbit ears and a flower of gills
    v.rbox(10, 3, 9, 19, 3, 18, "coral", r=3).box(14, 4, 13, 15, 4, 15, "coral")
    v.ell(15, 11, 15.4, 10.4, 6.6, 8.2, "ivory", clip=(5, 18))
    v.rbox(7, 6, 3, 22, 18, 14, "ivory", r=4)
    # a frilly skirt all the way round
    x, y, z = np.indices(v.g.shape) + 0.5
    edge = ((x - 15) / 12) ** 2 + ((z - 13.4) / 11) ** 2
    angle = np.arctan2(z - 13.4, x - 15)
    for lo, c in ((5, "neonrose"), (6, "blush")):
        v._set((edge <= 1.0 + 0.12 * np.sin(angle * 14)) & (y >= lo) & (y < lo + 1), c)
    v.box(0, 5, 0, 29, 6, 1, None)
    # fluff: soft little tufts and black freckles
    for a, b, d in ((6, 14, 17), (10, 17, 16), (20, 17, 16), (24, 14, 17), (15, 17.6, 14), (12, 16, 21), (18, 16, 21), (5.6, 11, 13), (24.4, 11, 13)):
        v.ell(a, b, d, 1.3, 1.3, 1.3, "white")
    spots(v, "ivory", "ash", ((8, 18, 13), (13, 18, 17), (18, 18, 18), (22, 17, 13), (25, 12, 16), (24, 14, 20), (11, 18, 12), (19, 18, 12), (4.6, 13, 15), (6, 14, 20), (23, 13, 9), (23, 8, 12)), 1.25)
    # face
    dark_eyes(v, 9, 10, "neonrose", w=4, h=5)
    v.decal(7, 9, 9, 9, "blush", mx=True)
    v.box(14, 10, 2, 15, 11, 3, "pink").decal(13, 8, 16, 8, "rose")
    # rabbit ears
    v.box(9, 15, 9, 10, 18, 10, "ivory", mx=True)
    for k in range(9):
        w = 1 if k in (0, 8) else 2
        v.box(10 - w, 18 + k, 8, 9 + w, 18 + k, 10, "ivory" if k < 6 else "ash", mx=True)
    v.box(9, 20, 7, 10, 24, 7, "neonrose", mx=True)
    for k in range(9, 12):
        v.box(9, 18 + k, 9, 10, 18 + k, 9, "ash", mx=True)
    # the flower of gills on its back
    v.box(14, 17, 18, 15, 20, 19, "blush")
    for k in range(8):
        a = k * math.pi / 4
        dx, dz = math.cos(a), math.sin(a)
        rope(v, [(15, 20, 20), (15 + 3.2 * dx, 21.6, 20 + 2.6 * dz), (15 + 4.8 * dx, 24.6, 20 + 4 * dz)], (1.2, 1.0), ("coral", "neonrose", "neonyellow"))
    v.ell(15, 22, 20, 1.7, 1.7, 1.7, "neonyellow")
    bubbles(v, (24, 9, 4), (5, 8, 4))
    v.box(14, 1, 13, 16, 3, 15, "gempink")
    return finish(v, "neonrose", "neonyellow", "coral")


def anchorhead_shark():
    v = toy("anchorhead_shark", "Anchorhead Shark")
    v.use("azure", "cobalt", "sky", "cloud", "silver", "steel", "coral", "red", "crimson", "gunmetal", "neonyellow", "gemblue", "rust")
    # held up by a spout of bright water
    v.cyl("y", 15, 15, 3, 3, 4.6, "aqua").cyl("y", 15, 15, 4, 4, 3.0, "neoncyan").box(14, 5, 14, 15, 7, 15, "neoncyan")
    # body back to the tail
    v.ell(15, 12.4, 14, 6.0, 5.0, 8.6, "azure")
    rope(v, [(15, 13, 20), (15, 15, 23), (15, 18, 24)], (3.0, 1.6), ("azure",))
    rope(v, [(15, 17, 24), (15, 24, 24.4)], (2.0, 1.0), ("azure", "cobalt"))
    v.ell(15, 9.6, 13, 4.8, 3.4, 7.4, "cloud", only="azure")
    # fins
    for k in range(8):
        v.box(14, 16 + k, 12 + k // 2, 15, 16 + k, 18 - k // 3, "azure" if k < 5 else "cobalt")
    rope(v, [(9.6, 11, 14), (5, 8.4, 16), (2, 7.6, 18)], (1.9, 1.0), ("azure", "azure", "cobalt"), mx=True)
    for y in (11, 13):
        v.box(8, y, 9, 9, y, 11, "cobalt", mx=True)
    # the hammer
    v.box(0, 9, 0, 29, 22, 7, None)
    v.box(14, 13, 6, 15, 14, 8, "azure")
    v.rbox(9, 10, 1, 20, 18, 6, "azure", r=2.2)
    v.rbox(1, 14, 1, 28, 20, 6, "azure", r=2.4)
    shade(v, "azure", None, "cobalt", box=(1, 10, 1, 28, 20, 6))
    v.box(10, 10, 1, 19, 11, 6, "cloud", only="azure")
    for x0 in (3, 23):
        eye(v, x0, 15, 4, 4, "neonyellow")
        v.paint(x0 + 1, 17, "white")
    v.decal(8, 14, 9, 14, "blush", mx=True)
    # a grin wider than its manners
    v.decal(9, 12, 20, 13, "crimson")
    for x in range(9, 21, 2):
        v.paint(x, 13, "white").paint(x + 1, 12, "white")
    v.decal(12, 17, 12, 18, "cobalt", mx=True)
    # an old sea dog's cap with a gold anchor
    v.rbox(9, 21, 2, 20, 21, 7, "ink", r=1).rbox(8, 22, 2, 21, 25, 9, "white", r=2).box(9, 21, 1, 20, 21, 1, "ink")
    sprite(v, 13, 22, 1, ["..g..", ".ggg.", "..g..", "g.g.g", ".ggg."], {"g": "neonyellow"})
    # the anchor it broke off a ship, chain and all
    v.box(25, 4, 10, 26, 13, 11, "gunmetal").box(22, 11, 10, 29, 11, 11, "rust")
    rope(v, [(22, 8.5, 11), (22.8, 5.4, 11), (25.9, 3.8, 11), (28.2, 5.4, 11), (28.8, 8.5, 11)], (1.2, 1.0), ("gunmetal",))
    ring(v, 26, 14.6, 11, 1.6, 0.7, "steel", axis="z")
    kelp(v, 3, 6, 6)
    coral(v, 5, 21, 4)
    v.box(14, 1, 14, 16, 3, 16, "gemblue")
    return finish(v, "neoncyan", "sky", "coral")


def pearl_clam():
    v = toy("pearl_clam", "Pearl Clam")
    v.use("purple", "plum", "lilac", "pink", "rose", "neonrose", "neonwhite", "gold", "neonyellow", "gemviolet", "coral", "cloud")
    x, y, z = np.indices(v.g.shape) + 0.5
    # ribs run out from the hinge at the back
    ang = np.arctan2(x - 15, 26 - z)
    rib = np.sin(ang * 9) > 0
    # lower shell, a scalloped bowl on a small foot
    v.box(13, 3, 12, 16, 4, 15, "plum")
    bowl = ((x - 15) / 12.8) ** 2 + ((y - 10.2) / 5.8) ** 2 + ((z - 14) / 11) ** 2
    lip = 1 + 0.05 * np.sin(ang * 9)
    v._set((bowl <= lip) & (y < 10) & (y >= 4), "purple")
    v._set((bowl <= lip) & (y < 10) & (y >= 4) & rib, "lilac", "purple")
    v._set((bowl <= 0.80) & (y >= 7) & (y < 10), "rose")
    v._set((bowl <= lip) & (bowl > 0.80) & (y >= 9) & (y < 10), "neonrose")
    # soft pink flesh, ruffled
    v._set((bowl <= 0.80) & (bowl > 0.45) & (y >= 9) & (y < 10), "pink")
    for k in range(7):
        a = math.pi + math.pi * k / 6
        v.ell(15 + 9.4 * math.cos(a), 10, 14 + 7.8 * math.sin(a), 1.7, 1.4, 1.7, "neonrose" if k % 2 else "blush")
    # upper shell standing open behind
    v.box(14, 10, 22, 15, 11, 23, "plum")
    fan = np.hypot((x - 15) / 1.0, (y - 11) / 1.32)
    a2 = np.arctan2(x - 15, y - 9)
    rib2 = np.cos(a2 * 7) > 0
    top = fan <= 14.2 + 0.7 * np.cos(a2 * 7)
    back = 22.6 - 1.4 * np.cos(np.clip(fan / 14, 0, 1) * 1.5)
    shell = top & (y >= 12) & (z >= back - 1.2) & (z <= back + 1.6)
    v._set(shell, "purple")
    v._set(shell & rib2, "lilac", "purple")
    inner = top & (fan <= 12.0) & (y >= 13) & (z >= back - 1.2) & (z < back)
    v._set(inner, "pink")
    v._set(inner & (fan <= 8.5), "blush", "pink")
    v._set(shell & (fan > 12.0) & (z < back), "neonrose")
    # the pearl, wide awake, with a crown
    v.box(14, 9, 11, 15, 11, 12, "rose")
    v.rbox(9, 11, 5, 20, 22, 17, "ivory", r=4.4)
    shade(v, "ivory", "cloud", None, 0.25, box=(7, 11, 4, 22, 24, 19))
    dark_eyes(v, 10, 14, "neonviolet", w=4, h=5)
    v.decal(10, 13, 11, 13, "blush", mx=True)
    v.decal(14, 13, 15, 13, "rose")
    v.cyl("y", 15, 12, 23, 24, 3.6, "gold")
    for dx, dz in ((-3, -1), (3, -1), (0, -3), (0, 3), (-2, 2), (2, 2)):
        v.box(14 + dx if dx < 0 else 15 + dx if dx > 0 else 14, 25, 12 + dz - 1, 14 + dx if dx < 0 else 15 + dx if dx > 0 else 15, 26, 12 + dz - 1, "neonyellow")
    # little pearls spilled around, coral and kelp
    for a, b in ((4, 5), (7, 3), (24, 4)):
        v.ell(a + .5, 4, b + .5, 1.5, 1.4, 1.5, "ivory").put(a, 4, b - 1, "neonwhite")
    coral(v, 26, 7, 4)
    kelp(v, 2, 17, 8)
    v.box(14, 1, 13, 16, 3, 15, "gemviolet")
    return finish(v, "neonrose", "lilac", "neonwhite")


def blobfish_king():
    v = toy("blobfish_king", "Blobfish King")
    v.use("rose", "pink", "peach", "red", "crimson", "gold", "neonyellow", "coral", "wine", "gempink", "honey", "purple")
    # throne of coral and shells
    v.rbox(5, 3, 9, 24, 5, 22, "wine", r=2.5).rbox(5, 5, 9, 24, 5, 22, "gold", r=2.5)
    for x, top in ((3, 24), (7, 27), (11, 30)):
        rope(v, [(x + 2, 5, 21), (x + .5, 14, 23.4), (x + .8, top, 23.4)], (1.4, 1.2), ("purple", "purple", "neonviolet"), mx=True)
    v.box(8, 9, 22, 21, 22, 23, "wine")
    # the robe, with its spotted trim
    v.rbox(6, 6, 9, 23, 12, 20, "red", r=3)
    v.rbox(5, 6, 8, 24, 7, 21, "white", r=3).box(13, 8, 8, 16, 12, 9, "white")
    for x in (7, 11, 18, 22):
        v.paint(x, 6, "ink")
    v.paint(14, 9, "ink").paint(15, 11, "ink")
    # one great sad blob
    v.box(2, 13, 0, 27, 31, 21, None)
    v.box(14, 12, 13, 15, 14, 15, "rose")
    v.rbox(6, 14, 5, 23, 24, 20, "rose", r=5)
    v.rbox(5, 14, 5, 24, 18, 20, "rose", r=2.6)
    shade(v, "rose", None, "blush", box=(3, 19, 3, 26, 26, 21))
    # drooping nose, tiny worried eyes, the famous mouth
    face(v, 8, 18, "honey", w=3, h=4, blush=None)
    v.rbox(12, 16, 2, 17, 21, 7, "blush", r=1.8).box(12, 16, 2, 17, 17, 4, "pink", only="blush")
    v.decal(9, 15, 20, 15, "crimson").decal(7, 14, 8, 14, "crimson", mx=True).decal(9, 14, 20, 14, "pink")
    v.decal(8, 23, 9, 23, "crimson", mx=True).decal(10, 24, 10, 24, "crimson", mx=True)
    # side fins that gave up
    rope(v, [(5.4, 16, 13), (2, 14, 12), (1.6, 11.6, 11)], (1.7, 1.2), ("pink", "blush"), mx=True)
    # crown, a size too small
    v.cyl("y", 15, 12, 24, 27, 4.4, "gold").cyl("y", 15, 12, 27, 27, 3.4, "red", only="gold")
    for a, b in ((10, 12), (19, 12), (12, 8), (17, 8), (12, 15), (17, 15)):
        v.box(a, 28, b, a, 29, b, "gold").put(a, 30, b, "neonyellow")
    v.box(14, 26, 7, 15, 26, 8, "neoncyan")
    # a trident for a sceptre
    v.box(26, 3, 7, 26, 20, 7, "gold").box(24, 21, 7, 28, 21, 7, "gold")
    for x in (24, 26, 28):
        v.box(x, 22, 7, x, 25 + (x == 26), 7, "neoncyan")
    kelp(v, 3, 6, 7)
    v.box(14, 1, 14, 16, 3, 16, "gempink")
    return finish(v, "neonyellow", "pink", "neoncyan")


def depth_charge_puffer():
    v = toy("depth_charge_puffer", "Depth Charge Puffer")
    v.use("yellow", "amber", "cream", "orange", "gunmetal", "steel", "ash", "neonred", "neonorange", "gemgold", "honey", "rust")
    # an iron weight and a chain, like the sea mine it thinks it is
    v.rbox(11, 3, 11, 18, 5, 18, "gunmetal", r=1.4).box(13, 6, 13, 16, 6, 16, "steel")
    v.box(14, 7, 14, 15, 8, 15, "ash")
    v.rbox(6, 10, 5, 23, 27, 22, "yellow", r=6.8)
    v.box(5, 9, 5, 24, 14, 23, "cream", only="yellow").box(14, 7, 14, 15, 10, 15, "ash", only=None)
    shade(v, "yellow", None, "amber", box=(4, 18, 4, 25, 28, 24))
    # spikes in rings, each ending in a red light
    for el, count, turn in ((62, 5, .5), (28, 8, .5), (-8, 8, 0), (-42, 6, .5)):
        for k in range(count):
            e, a = math.radians(el), math.tau * (k + turn) / count
            d = (math.cos(e) * math.cos(a), math.sin(e), math.cos(e) * math.sin(a))
            if d[2] < -0.72 or (d[2] < -0.3 and abs(d[0]) > 0.5 and -0.3 < d[1] < 0.75):
                continue
            far = 6.0
            while True:
                p = [c + far * n for c, n in zip((15, 18.2, 14.5), d)]
                if v.g[int(p[0]), int(p[1]), int(p[2])] == 0:
                    break
                far += 0.4
            q = [p[0] + 1.6 * d[0], p[1] + 1.6 * d[1], p[2] + 1.4 * d[2]]
            tube(v, [tuple(p), tuple(q)], 1.0, "gunmetal")
            v.ell(q[0] + 1.0 * d[0], q[1] + 1.0 * d[1], q[2] + .8 * d[2], 1.15, 1.15, 1.15, "neonred")
    # brown freckles, face with puffed cheeks and a small round mouth
    spots(v, "amber", "orange", ((10, 27, 12), (19, 27, 16), (15, 28, 17), (8, 25, 17), (22, 25, 12)), 1.7)
    face(v, 9, 18, "neonorange", w=4, h=5, blush=None)
    v.decal(7, 16, 9, 17, "blush", mx=True)
    v.rbox(12, 13, 3, 17, 16, 6, "orange", r=1.4).box(14, 14, 3, 15, 15, 3, "rust")
    # little fins working hard, and a tail
    for k, (y0, y1) in enumerate(((16, 20), (15, 21), (14, 21))):
        v.box(5 - k, y0, 12 + k, 5 - k, y1, 14 + k, "orange" if k < 2 else "neonorange", mx=True)
    rope(v, [(15, 19, 23), (15, 20, 25)], (2.0, 2.4), ("orange",))
    # a warning sign nobody down here can read
    v.box(4, 3, 4, 4, 7, 4, "steel").box(2, 8, 4, 7, 12, 4, "honey").box(4, 9, 3, 5, 11, 3, "neonred")
    coral(v, 24, 6, 5)
    bubbles(v, (25, 4, 14))
    v.box(14, 1, 14, 16, 3, 16, "gemgold")
    return finish(v, "neonred", "neonorange", "neoncyan")


def treasure_moray():
    v = toy("treasure_moray", "Treasure Moray")
    v.use("lime", "green", "yellow", "rust", "coral", "bronze", "gold", "neonyellow", "neonrose", "red", "crimson", "gemgreen", "cream", "orange", "ember")
    # a great clay jar, painted with waves
    for y, r in ((3, 5.0), (4, 6.4), (5, 7.4), (6, 8.0), (7, 8.2), (8, 8.2), (9, 7.8), (10, 7.0), (11, 5.8), (12, 4.8), (13, 5.6)):
        v.cyl("y", 17, 14, y, y, r, "coral" if y in (6, 9, 13) else "rust")
    v.cyl("y", 17, 14, 13, 13, 4.2, "ink", only="coral")
    for k in range(0, 16):
        a = math.tau * k / 16
        v.ell(17 + 8 * math.cos(a), 7.6, 14 + 8 * math.sin(a), 0.9, 0.9, 0.9, "cream", only="rust")
    rope(v, [(10.4, 11, 14), (7.4, 11, 14), (9, 7.6, 14)], (1.0, 1.0), ("coral",))
    rope(v, [(23.6, 11, 14), (26.6, 11, 14), (25, 7.6, 14)], (1.0, 1.0), ("coral",))
    # its hoard
    for x, z, h in ((5, 6, 1), (8, 5, 2), (4, 10, 2), (24, 5, 2), (21, 4, 1), (26, 8, 1), (6, 21, 1)):
        v.cyl("y", x + .5, z + .5, 3, 2 + h, 1.8, "gold").put(x, 2 + h, z, "neonyellow")
    v.box(11, 3, 4, 12, 4, 5, "neonrose").box(3, 3, 14, 4, 5, 15, "neoncyan")
    # the eel: up out of the jar in one lazy S
    body = [(17, 9, 14), (17, 15, 14), (21.6, 18, 15), (22.6, 22, 16), (18, 24, 16), (14, 23, 14)]
    rope(v, body, (2.6, 2.5), ("lime",))
    rope(v, [(17, 15.6, 16.4), (23, 17.6, 17.6), (25.2, 22, 18.4), (19, 27, 17.6), (15, 26, 16)], (1.4, 1.3), ("yellow", "neonmint"), bands=8)
    spots(v, "lime", "green", ((16, 16, 11.6), (20, 17, 12.6), (23, 20, 13.6), (24.6, 22, 16), (21, 25.6, 15), (20, 20.4, 16), (17, 26, 14)), 1.4)
    # head: long jaw, needle teeth, very pleased
    v.box(3, 15, 0, 13, 31, 16, None).box(12, 19, 0, 17, 31, 10, None)
    v.box(12, 22, 11, 14, 23, 12, "lime")
    v.box(3, 15, 0, 13, 31, 12, None)
    v.box(11, 22, 10, 13, 23, 12, "lime")
    v.rbox(3, 20, 3, 14, 30, 12, "lime", r=3)
    v.rbox(5, 17, 2, 12, 19, 10, "lime", r=1.3).box(5, 20, 3, 12, 20, 9, "crimson").box(6, 17, 2, 11, 18, 2, "yellow")
    v.rbox(5, 21, 1, 12, 23, 6, "lime", r=1.4)
    for x in (5, 7, 10, 12):
        v.put(x, 20, 2, "white")
    v.box(6, 23, 0, 6, 24, 1, "yellow").box(11, 23, 0, 11, 24, 1, "yellow")
    face_at(v, 9, 24, gap=2, w=3, h=5, iris="neonrose", blush=None)
    rope(v, [(9, 30.6, 5), (9, 31, 10), (13, 29, 14)], (1.3, 1.3), ("yellow", "neonmint"), bands=5)
    spots(v, "lime", "green", ((4, 26, 9), (14, 24, 8), (14, 27, 10), (12, 30, 7), (5, 30, 9)), 1.4)
    # one gold hoop earring, taken
    v.box(15, 20, 6, 15, 23, 6, "gold").box(15, 20, 8, 15, 23, 8, "gold").box(15, 20, 6, 15, 20, 8, "gold").box(15, 23, 6, 15, 23, 8, "gold")
    kelp(v, 25, 19, 9)
    v.box(16, 1, 13, 18, 3, 15, "gemgreen")
    return finish(v, "neonyellow", "neonmint", "neonrose")


def lobster_knight():
    v = toy("lobster_knight", "Lobster Knight")
    v.use("red", "crimson", "wine", "orange", "silver", "steel", "gold", "neonrose", "neonyellow", "gempink", "cream", "coral", "purple")
    # tail fan curled round behind
    rope(v, [(15, 8, 17), (15, 5.4, 21), (15, 6.5, 24)], (4.0, 2.4), ("red", "crimson", "red", "crimson", "red"))
    for dx in (-5, -2.5, 0, 2.5, 5):
        rope(v, [(15, 7, 23), (15 + dx, 11, 24.4)], (1.4, 1.5), ("crimson", "orange"))
    # little legs and an armoured body
    for z in (9, 12, 15):
        rope(v, [(10.5, 6, z), (6.6, 6.4, z - 1), (5.4, 3.4, z - 1)], (0.9, 0.8), ("crimson", "red", "orange"), mx=True)
    v.rbox(9, 5, 7, 20, 14, 18, "red", r=3)
    v.rbox(10, 6, 6, 19, 13, 9, "silver", r=2).box(14, 6, 6, 15, 13, 6, "steel")
    big_star(v, 15, 10, 5, 5, 2.6, "neoncyan")
    v.rbox(9, 5, 7, 20, 5, 18, "gold", r=3)
    v.box(12, 4, 11, 17, 4, 15, "crimson").box(12, 3, 11, 17, 3, 15, "crimson")
    # claws: the left one is far too big, the right one has a sword
    rope(v, [(9.5, 11.5, 11), (5, 10.4, 9), (4, 14, 7.6)], (1.7, 1.6), ("red", "gold", "red"))
    v.ell(4.1, 18, 7, 3.9, 4.2, 2.9, "red")
    rope(v, [(2.6, 19, 7), (1.8, 23, 7), (3.4, 26.4, 7)], (2.0, 0.9), ("red", "red", "crimson"))
    rope(v, [(6, 19, 7), (6.6, 22.4, 7), (5.6, 25, 7)], (1.3, 0.8), ("red", "red", "crimson"))
    spots(v, "red", "orange", ((3, 17, 4.6), (6, 16.4, 4.6), (4.4, 19.4, 4.4)), 0.95)
    rope(v, [(20.5, 11.5, 11), (24.6, 10, 9), (25, 12.4, 7)], (1.7, 1.6), ("red", "gold", "red"))
    v.ell(25.4, 14, 6, 3.2, 2.8, 2.6, "red")
    v.box(25, 9, 3, 26, 29, 3, "neoncyan").box(25, 10, 3, 26, 13, 3, "purple").box(22, 15, 3, 29, 16, 3, "gold").box(25, 8, 3, 26, 9, 3, "gold").box(25, 30, 3, 25, 30, 3, "neoncyan")
    v.box(24, 13, 3, 27, 14, 4, "crimson")
    # head under an open helmet
    v.box(9, 15, 3, 20, 31, 20, None)
    v.box(14, 14, 11, 15, 16, 12, "red")
    v.rbox(9, 16, 6, 20, 25, 16, "red", r=3)
    v.rbox(9, 22, 6, 20, 27, 17, "silver", r=2.6).box(9, 22, 6, 20, 22, 16, "gold", only="silver")
    v.box(9, 16, 12, 9, 22, 16, "silver", mx=True, only="red").box(14, 20, 5, 15, 26, 6, "gold")
    v.box(14, 20, 5, 15, 21, 6, None)
    face(v, 10, 17, "neonyellow", w=3, h=5)
    v.decal(14, 16, 15, 16, "wine")
    v.box(11, 16, 5, 11, 17, 6, "orange", mx=True)
    # plume, and feelers that bend over it
    rope(v, [(15, 27, 9), (15, 30, 12), (15, 29.4, 17), (15, 25, 20)], (1.6, 1.5), ("neoncyan", "aqua", "neoncyan", "aqua"))
    rope(v, [(11.5, 24, 6), (10.6, 28, 4.4), (8.4, 31, 5)], (0.8, 0.7), ("orange",), mx=True)
    coral(v, 24, 19, 5, "purple", "neonviolet")
    v.box(14, 1, 12, 16, 3, 14, "gempink")
    return finish(v, "neonyellow", "neoncyan", "orange")


ALL = [trench_turtle, coral_sea_bunny, anchorhead_shark, pearl_clam, blobfish_king, depth_charge_puffer, treasure_moray, lobster_knight]
