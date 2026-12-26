"""The eight Astral toys: the zodiac and everything people have read in the night sky. Indigo ground, pale gold
stars; no planets or rockets, those are Cosmic."""
import math
from fine import shade, spots
from toys_high import tube, ring
from forever import rope, curve, face, cut, finish
from realms import dark_eyes, face_at, realm, star, big_star, star_floor, cone


def toy(id, name):
    return realm(id, name, "Astral", "indigo", "midnight").use("gold", "starlight", "peri", "lilac", "neonwhite", "neonyellow", "blush")


def zodiac_ram():
    v = toy("zodiac_ram", "Zodiac Ram")
    v.use("cloud", "cream", "amber", "bronze", "peach", "tan", "gemgold")
    star_floor(v, [(4, 6), (8, 4), (13, 5), (18, 3), (24, 6), (26, 12)])
    # hooves and legs
    for z in (9, 17):
        v.box(9, 3, z, 11, 8, z + 2, "cream", mx=True).box(9, 3, z, 11, 4, z + 2, "gold", mx=True)
    # a cloud of wool, clump by clump
    v.ell(15, 11, 14, 7, 4.6, 7, "white")
    for x, y, z in ((8.6, 11.5, 10), (8.2, 11.5, 14.5), (9, 11.5, 19), (11.5, 14.4, 13), (11.8, 14.2, 18), (12, 11, 21)):
        v.ell(x, y, z, 2.9, 2.7, 2.9, "white", mx=True)
    v.ell(15, 12.5, 22, 2, 2, 2, "white")
    shade(v, "white", "cloud", None, 0.32)
    # the wheel of twelve signs on a gold post
    v.box(14, 11, 22, 15, 14, 23, "gold")
    ring(v, 15, 20.5, 22.5, 9.4, 0.95, "gold", axis="z")
    for k in range(12):
        a = k * math.pi / 6
        x, y = 15 + 9.4 * math.cos(a), 20.5 + 9.4 * math.sin(a)
        v.ell(x, y, 22, 1.5, 1.5, 1.6, "neonyellow" if k % 3 == 0 else "neonwhite")
    # head, clear of the wool
    v.box(0, 13, 2, 29, 27, 14, None)
    v.box(14, 12, 8, 15, 14, 10, "cream")
    v.rbox(9, 14, 4, 20, 24, 12, "cream", r=2.8)
    v.rbox(11, 14, 2, 18, 16, 5, "peach", r=1.2)
    v.box(13, 16, 2, 16, 16, 2, "ink").box(14, 15, 2, 15, 15, 2, "ink")
    dark_eyes(v, 10, 17, "amber", w=4, h=5)
    v.decal(9, 16, 10, 16, "blush", mx=True)
    for x, y, z, r in ((11, 25, 8, 2.8), (15, 26, 7.5, 3.2), (15, 25, 10, 3), (11.5, 24.5, 5.8, 1.9)):
        v.ell(x, y, z, r, r * .85, r, "white", mx=True)
    big_star(v, 15, 25.6, 3, 4, 3.0, "neonyellow")
    # the great horns: a full curl each side, banded
    curl = curve(lambda t: (5.2 + (4.0 - 1.6 * t) * math.cos(math.radians(60 + 390 * t)),
                            21.4 + (5.2 - 2.6 * t) * math.sin(math.radians(60 + 390 * t)), 9 - 3.4 * t), 40)
    rope(v, [(10, 25, 9)] + curl, (1.75, 0.95), ("gold", "amber", "gold"), bands=9, mx=True)
    v.box(14, 1, 12, 16, 3, 14, "gemgold")
    return finish(v, "lilac", "neonyellow", "peach")


def stargazer_badger():
    v = toy("stargazer_badger", "Stargazer Badger")
    v.use("cloud", "slate", "ash", "purple", "plum", "neoncyan", "gemblue", "brown", "amber", "pink")
    star_floor(v, [(2, 6), (5, 3), (10, 4), (14, 3)])
    # a stout body in an astronomer's robe
    v.rbox(4, 3, 9, 17, 14, 20, "purple", r=3.2)
    shade(v, "purple", "plum", None, 0.25)
    v.rbox(4, 3, 9, 17, 3, 20, "gold", r=3)
    v.box(9, 4, 9, 12, 13, 9, "white").box(10, 10, 9, 11, 11, 9, "gold").box(10, 6, 9, 11, 7, 9, "gold")
    for x, y in ((6, 6), (15, 8)):
        v.paint(x, y, "neonyellow")
    for z, y in ((12, 10), (16, 6), (17, 12)):
        v.box(17, y, z, 17, y, z, "neonyellow")
    v.rbox(5, 3, 6, 9, 5, 10, "ash", r=1).rbox(12, 3, 6, 16, 5, 10, "ash", r=1)
    rope(v, [(11, 5, 20), (11, 6, 22), (8, 9, 23.4)], (1.8, 1.4), ("ash", "white"))
    # sleeves: one paw on the hip, one on the eyepiece
    rope(v, [(5, 11.5, 13), (2.6, 9, 11), (5, 7.6, 8)], (1.9, 1.6), ("purple", "purple", "ash"))
    rope(v, [(16.5, 11.5, 13), (19, 9.6, 11.5), (20.6, 9.4, 10.6)], (1.8, 1.4), ("purple", "purple", "ash"))
    # the striped head
    cut(v, 2, 14, 3, 20, 14, 20, (10, 13, 11, 14), "white")
    v.rbox(3, 15, 6, 18, 25, 17, "white", r=3.6)
    v.box(5, 17, 5, 8, 26, 14, "ink", only="white").box(13, 17, 5, 16, 26, 14, "ink", only="white")
    v.box(3, 15, 13, 18, 26, 18, "slate", only="white").box(3, 15, 13, 18, 26, 18, "ash", only="ink")
    for x in (5, 13):
        v.decal(x, 18, x + 3, 21, "neonyellow").decal(x + 1, 18, x + 2, 20, "ink").paint(x + 1, 20, "white")
    v.rbox(7, 15, 3, 14, 17, 8, "white", r=1.2).box(9, 17, 2, 12, 18, 3, "ink").put(9, 18, 2, "white")
    v.decal(5, 16, 6, 16, "blush").decal(15, 16, 16, 16, "blush")
    for x in (3, 15):
        v.rbox(x, 24, 11, x + 3, 27, 13, "ash", r=1.2).box(x + 1, 25, 10, x + 2, 26, 11, "pink")
    # a nightcap with its own star
    cone(v, "y", 11, 12, 26, 29, 3.8, 1.6, "indigo")
    v.cyl("y", 11, 12, 26, 26, 4.2, "gold")
    star(v, 10, 30, 11, "neonyellow", 1)
    # the telescope: white and gold, on a wide tripod
    for x, z in ((19, 4), (28, 5), (24, 13)):
        tube(v, [(23.6, 10, 8), (x + .5, 3, z + .5)], 0.75, "brown")
    v.ell(23.6, 10.5, 8, 1.8, 1.4, 1.8, "gold")
    rope(v, [(21, 9, 14), (22.4, 11.6, 11)], (1.3, 1.3), ("gold",))
    rope(v, [(22.4, 12, 10.6), (26, 21, 3.4)], (2.0, 2.4), ("white", "white", "gold", "white", "white", "white", "gold"))
    v.ell(26.4, 21.8, 2.6, 1.6, 1.8, 1.9, "neoncyan")
    v.box(10, 1, 13, 12, 3, 15, "gemblue")
    return finish(v, "neonyellow", "lilac", "neoncyan")


def big_dipper_bear():
    v = toy("big_dipper_bear", "Big Dipper Bear")
    v.use("cobalt", "navy", "amber", "sky", "gemviolet", "bronze", "honey")
    star_floor(v, [(3, 8), (6, 4), (11, 5), (14, 3), (19, 4)])
    # sitting bear, blue as the night
    v.rbox(7, 3, 8, 22, 15, 20, "cobalt", r=4.4)
    v.ell(15, 8.6, 9, 5.6, 5.4, 3, "peri", only="cobalt")
    v.rbox(5, 3, 4, 11, 8, 11, "cobalt", r=2, mx=True)
    v.box(7, 4, 4, 9, 6, 4, "peri", mx=True).box(6, 7, 4, 6, 7, 4, "peri", mx=True).box(8, 7, 4, 8, 7, 4, "peri", mx=True).box(10, 7, 4, 10, 7, 4, "peri", mx=True)
    v.ell(15, 5, 21, 2, 2, 2, "peri")
    # left paw waves, right paw holds the dipper
    rope(v, [(8, 12.5, 13), (4.5, 11, 10.5), (3.2, 14, 8)], (2.3, 2.0), ("cobalt",))
    rope(v, [(22, 12.5, 13), (25, 10.5, 9.5), (24.5, 12, 6.5)], (2.3, 2.0), ("cobalt",))
    # the Big Dipper itself: a gold ladle with its seven stars, spilling light
    rope(v, [(24.5, 5, 5), (24.8, 14, 5), (25.5, 20, 7)], (0.9, 0.9), ("gold",))
    cone(v, "y", 26, 8, 21, 25, 2.0, 3.3, "gold")
    v.cyl("y", 26, 8, 25, 25, 2.7, "neonyellow").cyl("y", 26, 8, 26, 26, 1.8, "neonyellow")
    star(v, 26, 28, 7, "neonyellow", 1)
    v.box(24, 20, 6, 26, 21, 8, "gold")
    for y in (6, 10, 15, 18):
        v.ell(24.9, y, 4.6, 1.3, 1.3, 1.3, "neonwhite")
    # big round head
    cut(v, 5, 16, 5, 24, 16, 21, (14, 12, 15, 13), "cobalt")
    v.box(5, 17, 4, 21, 28, 16, None)
    v.rbox(5, 17, 5, 21, 27, 17, "cobalt", r=4)
    v.rbox(5, 17, 5, 21, 27, 17, "cobalt", r=4)
    for x in (7, 19):
        v.ell(x, 27.5, 11, 2.9, 3, 2, "cobalt").ell(x, 27.5, 9.6, 1.8, 1.8, 1.2, "peri")
    v.rbox(9, 17, 2, 17, 21, 7, "peri", r=2)
    v.box(12, 20, 1, 14, 21, 2, "ink").put(12, 21, 1, "white").box(13, 18, 2, 13, 19, 2, "ink")
    face_at(v, 13, 21, gap=5, w=4, h=5, iris="sky", blush=None)
    v.decal(6, 19, 7, 20, "lilac").decal(19, 19, 20, 20, "lilac")
    big_star(v, 13.5, 27.5, 4, 5, 2.6, "neonyellow")
    shade(v, "cobalt", "indigo", None, 0.18)
    # its own constellation across the belly
    dots = [(11, 12), (12, 10), (14, 9), (16, 8), (18, 5), (14, 4), (12, 6), (16, 8)]
    for (x0, y0), (x1, y1) in zip(dots, dots[1:]):
        n = max(abs(x1 - x0), abs(y1 - y0))
        for i in range(n):
            v.paint(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), "indigo")
    for x, y in dots:
        v.paint(x, y, "neonwhite")
    v.box(14, 1, 13, 16, 3, 15, "gemviolet")
    return finish(v, "neonyellow", "peri", "neonwhite")


def fortune_lemur():
    v = toy("fortune_lemur", "Fortune Lemur")
    v.use("silver", "cloud", "slate", "purple", "plum", "neonorange", "neonlilac", "neonviolet", "pink", "amber", "gemviolet", "ash")
    star_floor(v, [(3, 14), (4, 8), (8, 4)])
    # fringed cushion
    v.rbox(5, 3, 7, 24, 5, 21, "plum", r=2.6)
    v.rbox(5, 4, 7, 24, 4, 21, "gold", r=2.6)
    # body and knees
    v.rbox(9, 6, 12, 20, 15, 19, "cloud", r=3)
    v.rbox(6, 6, 10, 10, 9, 16, "slate", r=1.6, mx=True)
    # the ringed tail, up and over
    tail = curve(lambda t: (21 + 4.6 * math.sin(math.pi * (t * 1.45)), 8 + 19 * t + 2.2 * math.sin(t * math.pi), 21.6), 24)
    rope(v, [(17, 8, 19)] + tail, (1.6, 2.3), ("ink", "white"), bands=13)
    # crystal ball on gold claws
    v.rbox(12, 3, 2, 17, 4, 8, "gold", r=1.4).box(13, 5, 4, 16, 5, 6, "gold")
    v.ell(15, 9.4, 5.2, 4.2, 4.2, 4.2, "neonviolet")
    v.ell(15, 7, 5.2, 4.3, 2.6, 4.3, "purple", only="neonviolet")
    v.box(12, 11, 2, 12, 12, 3, "neonwhite")
    big_star(v, 15, 9.4, 1, 1, 2.6, "neonyellow")
    # hands hovering beside it
    rope(v, [(9.5, 13, 13), (7, 11, 9), (8.6, 11.6, 5)], (1.4, 1.2), ("cloud", "cloud", "slate"), mx=True)
    # head: white face, dark patches, orange stare
    cut(v, 5, 16, 5, 24, 16, 17, (14, 14, 15, 15), "cloud")
    v.rbox(7, 17, 7, 22, 26, 17, "cloud", r=3.4)
    v.rbox(8, 18, 6, 21, 24, 9, "white", r=2.6)
    v.box(8, 19, 6, 13, 24, 7, "ink", mx=True, only="white")
    v.decal(9, 20, 12, 23, "neonorange", mx=True).decal(10, 21, 11, 22, "ink", mx=True)
    v.paint(10, 22, "white").paint(18, 22, "white")
    v.rbox(12, 17, 4, 17, 20, 8, "white", r=1.4).box(13, 19, 3, 16, 20, 4, "ink").put(13, 20, 3, "white")
    for y, x0, x1 in ((23, 4, 7), (24, 3, 7), (25, 3, 6), (26, 4, 5)):
        v.box(x0, y, 11, x1, y, 13, "cloud", mx=True)
    v.box(4, 24, 10, 5, 25, 10, "pink", mx=True)
    # turban, gem and feather
    v.rbox(7, 25, 6, 22, 28, 17, "purple", r=2.4)
    v.rbox(9, 28, 8, 20, 30, 15, "purple", r=2)
    for x in range(8, 22, 4):
        v.box(x, 26, 5, x + 1, 27, 6, "lilac")
    v.box(13, 25, 5, 16, 28, 6, "gold").box(14, 26, 4, 15, 27, 5, "neonorange")
    v.box(14, 29, 7, 15, 31, 7, "neonwhite").box(15, 31, 7, 17, 31, 7, "neonwhite")
    v.box(14, 1, 14, 16, 3, 16, "gemviolet")
    return finish(v, "neonlilac", "amber", "pink")


def dreamcatcher_llama():
    v = toy("dreamcatcher_llama", "Dreamcatcher Llama")
    v.use("cream", "tan", "cloud", "pink", "purple", "orange", "teal", "aqua", "neonlilac", "neonrose", "gempink", "sand", "coral")
    star_floor(v, [(3, 5), (7, 8), (4, 13), (5, 19)])
    star_floor(v, [(26, 5), (23, 9), (26, 14)])
    # legs and woolly body
    for z in (8, 17):
        v.rbox(9, 3, z, 12, 9, z + 3, "ivory", r=1, mx=True).box(9, 3, z, 12, 3, z + 3, "tan", mx=True)
    v.rbox(8, 8, 7, 21, 16, 21, "ivory", r=3)
    # woven blanket with fringe
    for i, c in enumerate(("coral", "gold", "purple", "aqua", "purple", "gold", "coral")):
        v.box(7, 9, 11 + i, 22, 17, 11 + i, c)
    v.box(8, 9, 11, 21, 15, 17, "ivory").box(7, 8, 11, 7, 8, 17, "starlight", mx=True)
    for z in (12, 14, 16):
        v.put(7, 7, z, "gold", mx=True)
    # dreamcatcher hoop on the back
    v.box(14, 17, 20, 15, 18, 21, "purple")
    ring(v, 15, 23, 21, 8.2, 1.1, "purple", axis="z")
    for k in range(4):
        a = k * math.pi / 4
        dx, dy = 7.6 * math.cos(a), 7.6 * math.sin(a)
        tube(v, [(15 - dx, 23 - dy, 21.5), (15 + dx, 23 + dy, 21.5)], 0.55, "starlight")
    big_star(v, 15, 23, 20, 21, 3.6, "neonyellow")
    for x, c in ((5, "aqua"), (3, "coral")):
        v.box(x + 1, 13, 21, x + 1, 19, 21, "gold", mx=True).rbox(x, 9 + (x - 3), 21, x + 2, 14 + (x - 3), 21, c, r=1, mx=True)
    v.box(7, 18, 21, 8, 18, 21, "purple", mx=True).box(4, 18, 21, 7, 18, 21, "gold", mx=True)
    # long neck with pom-poms
    v.rbox(11, 15, 6, 18, 20, 11, "ivory", r=1.6)
    for x, c in ((10, "coral"), (13, "aqua"), (16, "coral"), (19, "aqua")):
        v.rbox(x, 14, 4, x + 1, 15, 5, c, r=0.5)
    v.box(10, 16, 5, 19, 16, 6, "purple")
    # head
    cut(v, 8, 19, 3, 21, 19, 12, (14, 8, 15, 9), "ivory")
    v.rbox(9, 20, 4, 20, 28, 12, "ivory", r=2.8)
    v.rbox(11, 20, 2, 18, 22, 5, "sand", r=1.2)
    v.box(13, 22, 2, 16, 22, 2, "ink").box(14, 21, 2, 15, 21, 2, "ink")
    dark_eyes(v, 10, 23, "purple", w=4, h=4)
    for x, y, z in ((15, 28.6, 8), (12.4, 28, 7), (17.6, 28, 7)):
        v.ell(x, y, z, 2.5, 2, 2.6, "white")
    # banana ears with tassels
    v.box(9, 27, 8, 10, 30, 9, "ivory", mx=True).box(8, 29, 8, 9, 31, 9, "ivory", mx=True).box(9, 28, 7, 9, 30, 7, "pink", mx=True)
    v.box(8, 23, 7, 8, 26, 8, "purple", mx=True).rbox(7, 21, 6, 8, 23, 8, "coral", r=0.6, mx=True)
    shade(v, "ivory", "cloud", None, 0.25, box=(8, 3, 7, 21, 16, 21))
    v.box(14, 1, 13, 16, 3, 15, "gempink")
    return finish(v, "neonlilac", "aqua", "coral")


def starfall_squirrel():
    v = toy("starfall_squirrel", "Starfall Squirrel")
    v.use("rust", "orange", "cream", "amber", "choc", "neonorange", "gemgold", "honey", "brown")
    star_floor(v, [(26, 4), (22, 6), (25, 11)])
    # a branch stump
    v.rbox(8, 3, 9, 21, 5, 19, "brown", r=3).rbox(9, 5, 10, 20, 5, 18, "choc", r=3)
    # the tail: a shooting star going up and curling over
    tail = [(15, 8, 18), (18, 7, 21), (24, 9, 21.6), (25.4, 15, 21.8), (24, 21, 21.8), (20, 25.6, 21.8), (17, 28.4, 21.8)]
    rope(v, tail, (2.6, 3.5), ("rust", "rust", "rust", "orange", "orange", "amber", "neonyellow", "neonyellow", "neonwhite"))
    # body, feet, belly
    v.rbox(9, 6, 9, 20, 16, 18, "rust", r=3.2)
    v.box(12, 7, 9, 17, 15, 9, "cream")
    v.rbox(8, 6, 6, 12, 7, 11, "orange", r=1, mx=True)
    # the star it caught, wearing an acorn cap
    big_star(v, 15, 10.6, 3, 6, 6.4, "neonyellow")
    v.box(13, 10, 3, 13, 11, 3, "ink", mx=True).box(14, 9, 3, 15, 9, 3, "ink")
    v.rbox(12, 14, 3, 17, 15, 7, "choc", r=1.2)
    rope(v, [(9.5, 13.5, 13), (6.8, 11, 9), (9.5, 10, 5)], (1.5, 1.3), ("rust", "rust", "orange"), mx=True)
    # head
    cut(v, 5, 17, 3, 24, 17, 17, (14, 12, 15, 13), "rust")
    v.rbox(7, 18, 6, 22, 27, 16, "rust", r=3.6)
    shade(v, "rust", None, "orange", box=(7, 18, 6, 22, 27, 17))
    v.ell(15, 20, 7, 6.6, 3.0, 3, "cream", only="rust")
    face(v, 8, 20, "honey", w=4, h=5)
    v.rbox(12, 18, 5, 17, 20, 7, "cream", r=1).box(14, 20, 4, 15, 20, 5, "ink")
    v.box(14, 18, 4, 15, 18, 4, "white")
    # tufted ears
    for k in range(5):
        v.box(8 + k // 3, 26 + k, 10, 11 - k // 2, 26 + k, 12, "rust" if k < 3 else "choc", mx=True)
    v.box(9, 26, 9, 10, 28, 9, "blush", mx=True)
    # sparks still falling off the tail
    for x, z, h in ((27, 14, 9), (3, 19, 13), (6, 22, 6)):
        v.box(x, 3, z, x, h, z, "gold")
        star(v, x, h + 2, z, "neonyellow", 1)
    v.box(14, 1, 13, 16, 3, 15, "gemgold")
    return finish(v, "neonyellow", "honey", "neonorange")


def libra_flamingo():
    v = toy("libra_flamingo", "Libra Flamingo")
    v.use("pink", "neonrose", "coral", "rose", "sky", "aqua", "amber", "gempink", "neoncyan", "bronze")
    # a pool that holds the sky
    v.rbox(5, 2, 4, 24, 2, 21, "sky", r=7, only="indigo")
    v.rbox(8, 2, 7, 21, 2, 18, "aqua", r=5, only="sky")
    for x, z in ((7, 9), (21, 6), (20, 17), (10, 18), (12, 6)):
        v.put(x, 2, z, "neonwhite")
    for x, z in ((3, 18), (26, 19), (3, 5)):
        v.box(x, 3, z, x, 9, z, "peri").box(x, 10, z, x, 12, z, "neonwhite")
    # one leg down, one tucked up
    v.box(14, 3, 12, 15, 10, 13, "coral").box(12, 3, 9, 17, 3, 14, "coral").box(13, 3, 8, 16, 3, 8, "coral")
    rope(v, [(18, 11, 12), (18, 8, 9.5), (17, 8.5, 13.5)], (0.9, 0.8), ("coral",))
    # body, wings and tail feathers
    v.ell(15, 14, 14, 6.4, 4.4, 7.4, "pink")
    shade(v, "pink", "rose", None, 0.3)
    v.rbox(7, 12, 10, 8, 17, 18, "neonrose", r=1.6, mx=True).rbox(6, 13, 13, 7, 16, 20, "coral", r=1.2, mx=True)
    for x in (11, 14, 17):
        rope(v, [(x + .8, 14, 20), (x + .8, 17.5, 23)], (1.4, 1.1), ("pink", "neonrose"))
    # curved neck
    rope(v, [(15, 15, 9), (15, 16, 6.5), (15, 18.5, 7), (15, 20, 9.5)], (1.7, 1.4), ("pink",))
    # head and the bent bill
    v.box(8, 20, 3, 21, 29, 14, None)
    v.box(14, 19, 8, 15, 20, 9, "pink")
    v.rbox(9, 21, 6, 20, 28, 14, "pink", r=3)
    face(v, 9, 23, "neoncyan", w=3, h=4, blush="coral")
    v.rbox(12, 21, 3, 17, 24, 7, "ivory", r=1).box(12, 20, 1, 17, 23, 3, "ivory").box(12, 18, 1, 17, 20, 3, "ink").box(13, 17, 2, 16, 18, 3, "ink")
    # the scales of Libra on its crown
    v.box(14, 29, 9, 15, 30, 10, "gold")
    v.box(3, 30, 9, 26, 30, 10, "gold").box(13, 31, 8, 16, 31, 11, "neonyellow")
    for x, y, c in ((3, 22, "neonyellow"), (26, 19, "neonwhite")):
        v.box(x, y + 2, 9, x, 30, 9, "bronze")
        v.cyl("y", x + .5 + (0.5 if x < 9 else -0.5), 10, y, y, 2.9, "gold").box(x - 1 if x > 9 else x, y + 1, 9, x + 1 if x < 9 else x, y + 2, 10, "gold")
    star(v, 3, 26, 8, "neonyellow", 2)
    v.ell(26, 23, 8.5, 2.3, 2.3, 1.6, "neonwhite")
    v.box(14, 1, 12, 16, 2, 14, "gempink")
    return finish(v, "neonrose", "aqua", "starlight")


def starball_seal():
    v = toy("starball_seal", "Starball Seal")
    v.use("cloud", "slate", "purple", "plum", "neoncyan", "gemblue")
    star_floor(v, [(2, 6), (5, 3), (9, 3)])
    star_floor(v, [(20, 3), (24, 3), (27, 7)])
    # the drum it performs on
    v.cyl("y", 15, 14, 3, 6, 10, "purple").cyl("y", 15, 14, 3, 3, 10.6, "gold").cyl("y", 15, 14, 6, 6, 10.6, "gold")
    v.cyl("y", 15, 14, 6, 6, 9.2, "plum", only="gold")
    # fat spotted pup: chest up, tail in the air
    v.box(14, 7, 12, 15, 7, 14, "peri")
    v.ell(15, 11.4, 14, 6.8, 3.9, 7.6, "peri")
    v.ell(15, 12, 10.5, 6.4, 4.6, 5, "peri")
    v.ell(15, 10.8, 7.6, 4.8, 3.8, 3.4, "cloud", only="peri")
    rope(v, [(15, 11, 19), (15, 13, 22), (15, 17, 22.6)], (2.4, 1.5), ("peri",))
    v.rbox(8, 17, 21, 14, 20, 23, "peri", r=1.5, mx=True)
    # flippers out for balance
    rope(v, [(9.5, 11, 10), (5, 12, 9), (1.8, 15, 8)], (2.0, 1.5), ("peri", "peri", "slate"), mx=True)
    # head
    v.box(5, 16, 2, 24, 17, 16, None)
    v.box(14, 15, 9, 15, 17, 10, "peri")
    v.rbox(7, 17, 5, 22, 24, 15, "peri", r=3.4)
    v.ell(15, 18.6, 5.4, 5.0, 1.9, 2.4, "cloud")
    v.box(14, 19, 2, 15, 19, 3, "ink").box(13, 20, 3, 16, 20, 4, "ink")
    face(v, 9, 19, "neoncyan", w=4, h=5)
    spots(v, "peri", "slate", ((10, 24, 10), (19, 24, 13), (8, 13, 17), (21, 12, 15), (13, 15, 17)), 1.6)
    # the ball: a little striped sun with a star on it
    v.box(14, 25, 9, 15, 25, 10, "peri")
    v.ell(15, 28.6, 10, 3.6, 3.4, 3.6, "neonyellow")
    v.box(11, 28, 6, 18, 28, 13, "neonwhite", only="neonyellow")
    v.box(14, 1, 12, 16, 3, 14, "gemblue")
    return finish(v, "neoncyan", "neonyellow", "lilac")


ALL = [zodiac_ram, stargazer_badger, big_dipper_bear, fortune_lemur, dreamcatcher_llama, starfall_squirrel, libra_flamingo, starball_seal]
