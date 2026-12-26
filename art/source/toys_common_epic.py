"""Common to Epic toys, batch 2. Style: docs/reference/toy-style.md.
Each toy: plinth, a soft body, a hero head or prop joined by a narrow neck, candy filling, one Gem core."""
import numpy as np
from voxlib import Vox, LIMITS


def make(id, name, rarity, w, h, d, colors, plinth=True):
    v = Vox(id, name, rarity, w, h, d)
    if plinth:
        v.plinth()
    v.use(*colors.split())
    return v


def neck(v, y0, c, y1=None, cz=None, cx=None):
    """2x2 joint, the weak point everything above hangs from."""
    cx = v.g.shape[0] // 2 if cx is None else cx
    cz = v.g.shape[2] // 2 if cz is None else cz
    return v.box(cx - 1, y0, cz - 1, cx, y0 if y1 is None else y1, cz, c)


def core(v, c, x, y, z, s=2):
    v.use(c)
    return v.box(x, y, z, x + s - 1, y + s - 1, z + s - 1, c)


def finish(v, *fill):
    """Pour a candy centre: as large a striped middle as the part budget allows (colouring every
    hidden voxel would cost about 40% more parts)."""
    parts = LIMITS[v.rarity][2]
    base = v.g.copy()
    pos = np.indices(v.g.shape) + 0.5
    gems = np.argwhere(np.isin(v.g, [i + 1 for i, p in enumerate(v.palette) if p["kind"] == "Gem"]))
    mid = gems.mean(0) + 0.5
    for radius in (12, 9, 7.5, 6.5, 5.5, 4.5, 3.5, 2.5):
        v.g[:] = base
        v.inner = set()
        v.filling(*fill, band=2)
        far = sum((pos[i] - mid[i]) ** 2 for i in range(3)) > radius * radius
        v.g[far] = base[far]
        if len(v.merge()) <= parts:
            break
    return v


def collar(v, y, x0=0, x1=99, z0=0, z1=99, cx=None, cz=None, c=None):
    """Breakaway seam: empties layer y inside the area except a 2x2 joint, so everything above hangs from it."""
    cx = v.g.shape[0] // 2 if cx is None else cx
    cz = v.g.shape[2] // 2 if cz is None else cz
    under = v.g[cx - 1:cx + 1, y, cz - 1:cz + 1]
    key = c or next((k for k, i in v.keys.items() if i == int(under.max())), None)
    v.box(x0, y, z0, x1, y, z1, None)
    return v.box(cx - 1, y, cz - 1, cx, y, cz, key)


def wheels(v, xs, zs, y=1, c="tire", hub="steel"):
    """3x3x2 wheels on the plinth. zs are the near-side z of each wheel pair."""
    v.use(c, hub)
    for x in xs:
        for z in zs:
            v.box(x, y, z, x + 2, y + 2, z + 1, c).box(x + 1, y + 1, z, x + 1, y + 1, z + 1, hub)
    return v


# ---------------------------------------------------------------- Common ----

def toaster_pup():
    v = make("toaster_pup", "Toaster Pup", "Common", 12, 16, 10, "red cream ink steel tan brown pink")
    v.box(2, 1, 2, 3, 1, 3, "ink", mx=True).box(2, 1, 6, 3, 1, 7, "ink", mx=True)        # paws
    v.rbox(1, 2, 2, 10, 9, 7, "red", r=2).box(1, 3, 2, 10, 3, 7, "steel", only="red")
    v.face(3, 5, mouth="ink").put(5, 5, 2, "pink").put(6, 5, 2, "pink")
    v.box(11, 4, 4, 11, 7, 5, "steel").box(11, 7, 3, 11, 8, 6, "ink")                      # lever
    v.box(0, 5, 4, 0, 6, 5, "cream")                                                       # plug nub
    for z in (3, 6):                                                                       # toast ears
        v.box(5, 10, z, 6, 10, z + 1, "tan")
        v.rbox(1, 11, z, 10, 15, z + 1, "tan", r=2).box(2, 11, z, 9, 14, z, "cream", only="tan")
    v.box(4, 12, 3, 7, 13, 3, "brown", only="cream")
    core(v, "gemgold", 5, 4, 4)
    return finish(v, "tan", "cream", "brown")


def milk_cat():
    v = make("milk_cat", "Milk Carton Cat", "Common", 12, 18, 10, "white sky blue pink ink cream")
    v.box(3, 1, 3, 8, 7, 7, "white").box(3, 3, 3, 8, 5, 7, "sky").box(4, 3, 3, 7, 5, 3, "cream")
    v.put(5, 4, 3, "blue").put(6, 4, 3, "blue").put(5, 3, 3, "blue")                       # drop logo
    v.box(2, 1, 2, 3, 2, 3, "white", mx=True).box(2, 3, 4, 2, 5, 5, "white", mx=True)
    v.box(9, 1, 7, 10, 1, 8, "sky").box(10, 2, 8, 10, 5, 8, "sky")                         # tail
    neck(v, 8, "white")
    v.rbox(1, 9, 2, 10, 15, 8, "white", r=2.5)
    v.face(3, 11).put(5, 11, 2, "pink").put(6, 11, 2, "pink").box(5, 10, 2, 6, 10, 2, "ink", only="white")
    v.box(1, 15, 4, 3, 16, 5, "white", mx=True).box(1, 17, 4, 2, 17, 5, "white", mx=True)
    v.put(2, 16, 4, "pink", mx=True)
    v.box(4, 16, 4, 7, 16, 6, "blue")                                                      # bottle cap hat
    v.box(1, 9, 4, 10, 9, 5, "blue", only="white")
    core(v, "gemblue", 5, 3, 4)
    return finish(v, "cream", "white", "sky")


def cactus_cowboy():
    v = make("cactus_cowboy", "Cactus Cowboy", "Common", 14, 18, 10, "green forest orange brown tan red ink yellow pink")
    v.rbox(4, 1, 3, 9, 3, 7, "orange", r=1).box(3, 4, 2, 10, 4, 8, "orange").box(4, 4, 3, 9, 4, 7, "brown")
    v.rbox(4, 5, 3, 9, 13, 7, "green", r=2)
    for x in (5, 8):
        v.box(x, 5, 3, x, 6, 3, "forest", only="green").box(x, 12, 3, x, 13, 3, "forest", only="green")
    v.box(2, 7, 4, 3, 7, 5, "green").box(1, 7, 4, 2, 11, 5, "green")                       # left arm
    v.box(10, 9, 4, 11, 9, 5, "green").box(11, 9, 4, 12, 13, 5, "green")                   # right arm
    v.put(1, 12, 4, "pink").put(12, 14, 4, "yellow")
    v.face(4, 9, mouth="ink", blush=False)
    v.box(4, 7, 3, 9, 7, 3, "red").put(6, 6, 3, "red").put(7, 6, 3, "red")                 # bandana
    neck(v, 14, "brown")
    v.box(2, 15, 1, 11, 15, 9, "tan").rbox(4, 16, 3, 9, 17, 7, "tan", r=1).box(4, 16, 3, 9, 16, 7, "red")
    v.put(6, 16, 3, "yellow").put(7, 16, 3, "yellow")
    core(v, "gempink", 6, 7, 5)
    return finish(v, "yellow", "green")


def gumball_gus():
    v = make("gumball_gus", "Gumball Gus", "Common", 12, 18, 12, "red gold cream ink glass yellow blue lime pink orange purple cloud")
    v.rbox(2, 1, 2, 9, 3, 9, "red", r=1).rbox(3, 4, 3, 8, 6, 8, "red", r=1)
    v.box(4, 2, 2, 7, 5, 2, "gold").box(5, 3, 1, 6, 3, 1, "ink").put(5, 5, 2, "ink").put(6, 5, 2, "ink")
    neck(v, 7, "gold")
    v.box(3, 8, 3, 8, 8, 8, "gold")
    v.ell(6, 12.2, 6, 4.8, 4.2, 4.8, "cloud", clip=(9, 16))
    candy = ["red", "yellow", "blue", "lime", "pink", "orange", "purple"]
    for i, (x, y, z) in enumerate(((2, 10, 4), (9, 10, 5), (4, 15, 3), (8, 15, 4), (2, 13, 7), (9, 13, 3), (6, 9, 2),
                                   (10, 12, 7), (4, 10, 9), (7, 14, 9), (1, 11, 6), (7, 16, 6), (3, 14, 2), (9, 15, 7))):
        v.ell(x, y, z, 1.5, 1.5, 1.5, candy[i % 7], only="cloud")
    v.put(2, 14, 3, "glass")
    v.face(3, 11, mouth="ink", blush=False)
    v.box(4, 16, 4, 7, 16, 7, "red").box(5, 17, 5, 6, 17, 6, "gold")
    core(v, "gemgreen", 5, 2, 5)
    return finish(v, "cream", "pink")


def sushi_sumo():
    v = make("sushi_sumo", "Sushi Sumo", "Common", 14, 15, 10, "white cream orange forest ink red brown peach lime")
    v.box(2, 1, 2, 4, 2, 4, "peach", mx=True)                                              # feet
    v.rbox(2, 3, 2, 11, 9, 8, "white", r=2.5)
    v.box(2, 3, 2, 11, 5, 8, "forest", only="white")                                       # nori belt
    v.box(5, 1, 2, 8, 4, 2, "forest").box(6, 2, 2, 7, 2, 2, "red")
    v.box(0, 5, 3, 1, 7, 5, "peach", mx=True)                                              # hands
    v.face(4, 6, mouth="ink")
    neck(v, 10, "cream")
    v.rbox(1, 11, 2, 12, 13, 8, "orange", r=1.5)
    for x in (3, 6, 9):
        v.box(x, 11, 2, x, 13, 8, "peach", only="orange")
    v.box(6, 14, 4, 7, 14, 5, "ink").box(8, 14, 4, 9, 14, 5, "lime")                       # topknot, wasabi
    core(v, "gempink", 6, 5, 4)
    return finish(v, "cream", "orange", "lime")


def popcorn_chick():
    v = make("popcorn_chick", "Popcorn Chick", "Common", 12, 18, 12, "red white yellow cream orange ink amber")
    for y in range(1, 9):
        a = 3 if y < 4 else 2
        v.box(a, y, a, 11 - a, y, 11 - a, "red")
        for i in (3, 4, 7, 8):
            v.box(i, y, a, i, y, 11 - a, "white", only="red")
    v.box(3, 4, 2, 8, 6, 2, "yellow").box(4, 5, 2, 7, 5, 2, "red")
    for cx, cy, cz in ((3, 9.5, 3), (9, 9.5, 3), (3, 9.5, 9), (9, 9.5, 9), (6, 9.6, 6)):
        v.ell(cx, cy, cz, 2, 1.6, 2, "cream")
    neck(v, 11, "amber")
    v.box(0, 11, 0, 4, 11, 11, None).box(7, 11, 0, 11, 11, 11, None)
    v.ell(6, 14, 6, 3.8, 3.2, 3.6, "yellow")
    v.face(3, 13, blush=False).box(5, 12, 2, 6, 13, 2, "orange")
    v.box(1, 12, 5, 2, 14, 6, "amber", mx=True)
    v.box(5, 17, 5, 6, 17, 6, "orange")
    core(v, "gemgold", 5, 3, 5)
    collar(v, 11, c="amber")
    return finish(v, "cream", "yellow", "amber")


def melon_piglet():
    v = make("melon_piglet", "Melon Piglet", "Common", 12, 16, 12, "green forest red pink blush ink cream lime brown")
    v.box(3, 1, 3, 4, 2, 4, "pink", mx=True).box(3, 1, 8, 4, 2, 9, "pink", mx=True)
    v.ell(6, 5.5, 6.2, 4.8, 3.8, 4.8, "green")
    for x in (2, 5):
        v.box(x, 2, 0, x, 9, 11, "forest", only="green", mx=True)
    v.put(5, 6, 11, "pink").put(5, 7, 11, "pink").put(6, 7, 11, "pink")
    neck(v, 9, "pink", cz=5)
    v.rbox(2, 10, 1, 9, 14, 8, "pink", r=2.3)
    v.face(3, 12, blush=False)
    v.box(4, 10, 0, 7, 11, 0, "blush").put(5, 10, 0, "ink").put(6, 10, 0, "ink")
    v.box(2, 15, 4, 3, 15, 5, "pink", mx=True)
    v.box(5, 15, 4, 6, 15, 5, "brown").box(7, 15, 4, 8, 15, 5, "lime")                     # stem and leaf
    core(v, "gemviolet", 5, 4, 5)
    v.rbox(4, 3, 1, 7, 8, 2, "red", r=1).decal(3, 3, 3, 7, "cream", mx=True)
    for x, y in ((4, 7), (7, 6), (5, 4)):
        v.paint(x, y, "ink")
    return finish(v, "red", "red", "cream")


def burger_frog():
    v = make("burger_frog", "Burger Frog", "Common", 14, 15, 10, "green lime tan brown red yellow white ink cream pink")
    v.box(1, 1, 1, 3, 1, 3, "green", mx=True)                                              # front toes
    v.rbox(2, 2, 2, 11, 3, 8, "tan", r=1)
    v.box(1, 4, 1, 12, 4, 8, "lime").box(2, 5, 2, 11, 6, 8, "brown")
    v.box(1, 7, 1, 12, 7, 8, "yellow").box(2, 6, 1, 3, 6, 1, "yellow", mx=True).box(2, 8, 2, 11, 8, 8, "red")
    neck(v, 9, "cream")
    v.rbox(2, 10, 2, 11, 12, 8, "green", r=1.5)
    v.box(2, 13, 2, 5, 14, 5, "green", mx=True)
    v.box(3, 13, 2, 4, 14, 2, "white", mx=True).box(4, 13, 2, 4, 13, 2, "ink", mx=True)
    v.box(4, 10, 2, 9, 10, 2, "ink").box(2, 11, 2, 3, 11, 2, "pink", mx=True)
    for x, z in ((4, 4), (8, 3), (7, 6), (3, 6)):
        v.put(x, 12, z, "lime")
    core(v, "gemaqua", 6, 3, 4)
    return finish(v, "brown", "yellow", "red")


# -------------------------------------------------------------- Uncommon ----

def bumble_blimp():
    v = make("bumble_blimp", "Bumble Blimp", "Uncommon", 14, 18, 16, "yellow ink white sky brown tan red steel amberglass")
    v.rbox(5, 1, 5, 8, 4, 10, "brown", r=1).box(5, 3, 5, 8, 3, 10, "tan")
    v.box(6, 3, 5, 7, 3, 5, "amberglass").box(4, 2, 7, 4, 3, 8, "red", mx=True)
    v.box(5, 5, 7, 5, 6, 8, "steel", mx=True)                                              # ropes
    v.ell(7, 11.5, 8, 5.8, 5, 7.2, "yellow")
    for z in (6, 7, 10, 11):
        v.box(0, 0, z, 13, 17, z, "ink", only="yellow")
    v.face(4, 11, mouth="ink")
    v.box(0, 12, 6, 1, 15, 9, "sky", mx=True).box(1, 12, 6, 2, 13, 9, "white", mx=True)     # wings
    v.box(4, 14, 3, 4, 17, 3, "ink", mx=True).box(3, 17, 3, 3, 17, 3, "yellow", mx=True)
    v.box(6, 10, 15, 7, 12, 15, "ink")                                                     # stinger
    v.box(6, 16, 9, 7, 17, 11, "red")                                                      # tail fin
    core(v, "gemviolet", 6, 1, 7)
    neck(v, 5, "steel", y1=6)
    collar(v, 7, c="steel")
    return finish(v, "yellow", "white")


def pickle_sub():
    v = make("pickle_sub", "Pickle Submarine", "Uncommon", 16, 16, 12, "green forest lime steel gold glass yellow ink red blue white")
    v.box(3, 1, 4, 4, 2, 7, "steel").box(11, 1, 4, 12, 2, 7, "steel")
    v.rbox(1, 3, 2, 14, 10, 9, "green", r=3.8)
    for x, y in ((3, 5), (6, 9), (12, 6), (10, 4), (4, 8), (13, 8)):
        v.paint(x, y, "forest")
    v.box(1, 6, 2, 14, 6, 9, "lime", only="green")
    for cx in (5, 11):                                                                     # portholes
        v.cyl("z", cx, 7, 1, 2, 2.3, "gold").cyl("z", cx, 7, 1, 1, 1.2, "glass")
    v.box(7, 4, 2, 8, 4, 2, "ink")
    v.box(15, 4, 5, 15, 9, 6, "gold").box(15, 6, 3, 15, 7, 8, "gold")                      # propeller
    v.box(0, 5, 5, 0, 8, 6, "yellow").put(0, 6, 4, "white").put(0, 7, 4, "white")
    neck(v, 11, "steel", cz=6)
    v.rbox(3, 12, 2, 12, 15, 9, "forest", r=1.8).box(5, 13, 2, 10, 14, 2, "glass")
    v.box(8, 15, 1, 8, 15, 5, "red")                      # periscope
    core(v, "gemgold", 7, 6, 5)
    return finish(v, "lime", "green", "yellow")


def snail_camper():
    v = make("snail_camper", "Snail Mail Camper", "Uncommon", 16, 17, 10, "peach pink mint cream ink white red brown yellow sky amberglass")
    v.rbox(1, 1, 2, 14, 3, 7, "peach", r=1)
    v.rbox(1, 4, 2, 4, 9, 7, "peach", r=1.5)                                               # head at the left
    v.box(2, 10, 3, 2, 12, 3, "peach").box(2, 10, 6, 2, 12, 6, "peach")
    v.box(1, 13, 2, 3, 15, 4, "white").box(1, 13, 5, 3, 15, 7, "white").box(2, 14, 2, 2, 14, 2, "ink").box(1, 14, 6, 1, 14, 6, "ink")
    v.box(2, 7, 2, 2, 8, 2, "ink").put(4, 7, 2, "ink").box(2, 5, 2, 4, 5, 2, "red")
    v.box(8, 4, 3, 10, 4, 6, "brown")                                                      # mount
    v.rbox(5, 5, 1, 14, 14, 8, "mint", r=3.2)
    for r, c in ((3.6, "pink"), (2.5, "cream"), (1.4, "pink")):
        v.cyl("z", 10, 9.8, 1, 1, r, c, only="mint")
    v.box(6, 5, 1, 7, 8, 1, "brown").put(7, 6, 0, "yellow")                                # door
    v.box(12, 11, 1, 13, 12, 1, "amberglass")
    v.box(11, 15, 4, 11, 16, 4, "brown").box(12, 15, 4, 14, 16, 4, "red").put(13, 16, 4, "white")  # mail flag
    v.box(15, 2, 4, 15, 3, 5, "peach")
    core(v, "gemblue", 2, 2, 4)
    v.box(5, 5, 0, 5, 16, 15, None).box(8, 4, 3, 10, 4, 6, None).box(9, 4, 4, 10, 4, 5, "brown")
    v.box(2, 13, 2, 3, 14, 2, "ink").put(3, 14, 2, "white")
    return finish(v, "cream", "pink", "sky")


def waffle_tractor():
    v = make("waffle_tractor", "Waffle Tractor", "Uncommon", 16, 17, 12, "tan brown red cream ink steel yellow glass lime white")
    wheels(v, (9,), (1, 9), c="tire", hub="yellow")
    v.cyl("z", 11, 4.5, 1, 2, 3.4, "tire").cyl("z", 11, 4.5, 9, 10, 3.4, "tire").cyl("z", 11, 4.5, 1, 1, 1.3, "yellow")
    wheels(v, (1,), (2, 8), c="tire", hub="yellow")
    v.box(1, 3, 4, 10, 4, 7, "steel")
    v.rbox(1, 5, 3, 7, 8, 8, "red", r=1.2).box(0, 5, 4, 0, 7, 7, "steel").put(0, 6, 4, "yellow").put(0, 6, 7, "yellow")
    v.box(3, 9, 4, 3, 11, 4, "steel").box(2, 12, 3, 4, 13, 5, "white")                     # smoke puff
    v.box(8, 4, 3, 14, 7, 8, "red")
    v.rbox(7, 11, 1, 15, 14, 10, "tan", r=1)                                               # waffle roof
    for x in (9, 12):
        v.box(x, 14, 1, x, 14, 10, "brown")
    for z in (3, 6, 8):
        v.box(7, 14, z, 15, 14, z, "brown")
    v.box(10, 15, 4, 12, 16, 6, "yellow").put(8, 10, 1, "brown").box(14, 12, 1, 14, 13, 1, "brown")
    v.box(10, 8, 4, 12, 9, 7, "cream")                                                    # driver
    v.box(10, 9, 4, 10, 9, 4, "ink").box(10, 9, 7, 10, 9, 7, "ink")
    core(v, "gemgreen", 4, 6, 5)
    neck(v, 10, "steel", cx=11, cz=6)
    return finish(v, "cream", "tan", "brown")


def penguin_cart():
    v = make("penguin_cart", "Penguin Ice Cream Cart", "Uncommon", 16, 18, 12, "dusk white orange ink pink mint cream brown tan red sky steel")
    v.box(1, 1, 3, 3, 1, 6, "orange")
    v.rbox(1, 2, 3, 6, 7, 8, "dusk", r=2).box(2, 2, 3, 5, 6, 3, "white")
    v.box(0, 3, 5, 0, 7, 6, "dusk").box(7, 6, 5, 8, 6, 6, "dusk")
    neck(v, 8, "dusk", cx=4, cz=6)
    v.rbox(1, 9, 3, 6, 14, 8, "dusk", r=2.2).box(2, 9, 3, 5, 13, 3, "white")
    v.box(2, 11, 3, 2, 12, 3, "ink").box(5, 11, 3, 5, 12, 3, "ink").box(3, 10, 2, 4, 10, 3, "orange")
    v.box(2, 15, 4, 5, 15, 7, "red").box(3, 16, 5, 4, 16, 6, "white")
    wheels(v, (8, 13), (2, 8))
    v.rbox(8, 4, 2, 15, 8, 9, "mint", r=1).box(8, 6, 2, 15, 6, 9, "white", only="mint")
    v.box(11, 5, 2, 12, 7, 2, "pink")
    v.box(11, 9, 5, 12, 11, 6, "steel")
    v.rbox(8, 12, 2, 15, 13, 9, "pink", r=1)
    for x in (9, 11, 13):
        v.box(x, 12, 2, x, 13, 9, "white", only="pink")
    v.box(11, 14, 5, 12, 14, 6, "tan").rbox(10, 15, 4, 13, 17, 7, "cream", r=1.5)          # cone topper
    v.box(9, 9, 3, 10, 10, 4, "pink").box(13, 9, 7, 14, 10, 8, "brown")
    core(v, "gemaqua", 3, 4, 5)
    return finish(v, "pink", "cream", "mint")


def raccoon_scooter():
    v = make("raccoon_scooter", "Raccoon Scooter", "Uncommon", 14, 18, 16, "slate cloud ink red tan cream steel yellow white lime tire")
    for z in (1, 11):                                                                      # wheels on the centre line
        v.cyl("x", 3.5, z + 2, 5, 8, 2.6, "tire").box(5, 3, z + 1, 8, 3, z + 2, "steel", only="tire")
    v.rbox(4, 4, 3, 9, 6, 13, "red", r=1)
    v.box(5, 7, 2, 8, 9, 3, "red").box(6, 10, 3, 7, 11, 3, "steel").box(3, 11, 3, 10, 11, 3, "ink").box(6, 8, 1, 7, 9, 1, "yellow")
    v.rbox(4, 7, 6, 9, 10, 10, "slate", r=1.5).box(5, 7, 6, 8, 9, 6, "cloud").box(4, 9, 4, 4, 10, 6, "slate", mx=True)
    neck(v, 11, "slate", cz=8)
    v.rbox(3, 12, 5, 10, 16, 10, "slate", r=2)
    v.box(3, 13, 5, 10, 15, 5, "cloud", only="slate").box(3, 14, 5, 5, 15, 5, "ink", mx=True).put(4, 15, 5, "white").put(9, 15, 5, "white")
    v.box(6, 13, 4, 7, 13, 4, "ink")
    v.box(3, 17, 7, 4, 17, 8, "ink", mx=True)
    v.rbox(3, 7, 11, 10, 9, 15, "tan", r=1).box(3, 9, 11, 10, 9, 15, "cream")              # pizza box
    v.box(5, 10, 12, 8, 10, 14, "red", only="")
    for i, c in enumerate(("slate", "ink", "slate", "ink")):
        v.box(10, 7 + i, 9 + (i > 1), 11, 7 + i, 10 + (i > 1), c)
    core(v, "gemgold", 6, 4, 7)
    return finish(v, "yellow", "cream", "red")


def frog_fire_engine():
    v = make("frog_fire_engine", "Frog Fire Engine", "Uncommon", 16, 16, 12, "red green lime white ink steel yellow gold glass neoncyan pink")
    wheels(v, (1, 11), (1, 9))
    v.rbox(1, 4, 2, 14, 8, 9, "red", r=1).box(1, 5, 2, 14, 5, 9, "white", only="red").box(0, 4, 3, 0, 4, 8, "steel")
    v.put(0, 6, 3, "yellow").put(0, 6, 8, "yellow")
    for x in (8, 11):
        v.box(x, 6, 2, x + 1, 7, 2, "steel")
    v.box(7, 9, 3, 15, 9, 3, "steel").box(7, 9, 8, 15, 9, 8, "steel")                      # ladder
    for x in range(8, 16, 2):
        v.box(x, 9, 4, x, 9, 7, "gold")
    v.cyl("x", 10, 6, 8, 9, 1.4, "yellow")
    neck(v, 9, "green", cx=4, cz=6)
    v.rbox(1, 10, 2, 6, 12, 9, "green", r=1.5)
    v.box(1, 13, 2, 3, 14, 4, "white").box(4, 13, 7, 6, 14, 9, "green").box(1, 13, 7, 3, 14, 9, "white")
    v.put(1, 14, 3, "ink").put(1, 14, 8, "ink").box(1, 10, 4, 1, 10, 7, "ink").put(1, 11, 3, "pink").put(1, 11, 8, "pink")
    v.box(3, 13, 4, 5, 13, 7, "red").box(4, 14, 5, 4, 15, 6, "neoncyan")                   # helmet and siren
    core(v, "gemblue", 6, 5, 5)
    v.paint(2, 11, "ink").paint(5, 11, "ink").paint(3, 10, "ink").paint(4, 10, "ink")
    return finish(v, "lime", "white", "yellow")


def cupcake_pug():
    v = make("cupcake_pug", "Cupcake Pug", "Uncommon", 14, 18, 14, "pink blush teal cream tan brown ink white red yellow sky lime purple")
    for y in range(1, 7):
        a = 4 if y < 3 else 3
        v.rbox(a, y, a, 13 - a, y, 13 - a, "teal", r=1)
    for i in (3, 6, 8, 10):
        v.box(i, 1, 0, i, 6, 13, "sky", only="teal")
    v.ell(7, 7.8, 7, 5.6, 2.2, 5.6, "pink").ell(7, 9.4, 7, 4, 1.8, 4, "cream")
    for x, y, z, c in ((3, 8, 3, "yellow"), (9, 8, 2, "sky"), (11, 8, 7, "lime"), (2, 8, 8, "purple"), (6, 8, 2, "white"), (8, 9, 4, "red")):
        v.ell(x + .5, y + .5, z + .5, .9, .9, .9, c, only="pink")
    neck(v, 11, "tan")
    v.rbox(3, 12, 3, 10, 16, 10, "tan", r=2)
    v.box(5, 12, 3, 8, 13, 3, "brown").box(6, 13, 2, 7, 13, 2, "ink").box(6, 12, 2, 7, 12, 2, "red")
    v.face(4, 14, blush=False)
    v.box(2, 14, 4, 2, 16, 6, "brown", mx=True)
    v.box(5, 17, 5, 8, 17, 8, "white").put(6, 17, 6, "red").put(7, 17, 6, "red")
    core(v, "gemviolet", 6, 3, 6)
    return finish(v, "yellow", "pink", "brown")


# ------------------------------------------------------------------ Rare ----

def ramen_panda():
    v = make("ramen_panda", "Ramen Spa Panda", "Rare", 16, 20, 14, "red crimson white ink amber yellow pink lime tan brown cream neonpink sky")
    v.rbox(5, 1, 4, 10, 2, 9, "crimson", r=1)
    for y, a in ((3, 4), (4, 3), (5, 2), (6, 1), (7, 1)):
        v.rbox(a, y, max(a - 1, 1), 15 - a, y, 14 - max(a, 2), "red", r=3)
    v.box(1, 6, 1, 14, 6, 12, "white", only="red")
    v.rbox(2, 8, 2, 13, 8, 11, "amber", r=2)
    for x, z in ((3, 3), (11, 3), (3, 9), (12, 8)):
        v.box(x, 9, z, x + 1, 9, z + 1, "white").put(x, 9, z, "yellow")                    # eggs
    v.box(4, 9, 2, 6, 9, 2, "yellow").box(9, 9, 2, 11, 9, 3, "lime").put(2, 9, 6, "pink").put(13, 9, 6, "pink")
    neck(v, 9, "white", cz=7)
    v.rbox(3, 10, 4, 12, 16, 11, "white", r=3)
    v.box(4, 11, 4, 6, 14, 4, "ink", mx=True).box(5, 12, 4, 6, 13, 4, "white", mx=True).box(6, 12, 4, 6, 13, 4, "ink", mx=True)
    v.box(7, 11, 3, 8, 11, 4, "ink").box(4, 10, 4, 5, 10, 4, "pink", mx=True)
    v.box(2, 15, 6, 4, 17, 8, "ink", mx=True)
    v.rbox(5, 17, 5, 10, 18, 10, "cream", r=1).box(5, 17, 5, 10, 17, 10, "sky")            # folded towel
    v.box(2, 8, 12, 13, 8, 12, "tan").box(4, 9, 12, 15, 9, 12, "tan")                      # chopsticks on the rim
    v.box(0, 5, 6, 0, 9, 7, "neonpink").box(1, 6, 6, 1, 6, 7, "neonpink")
    core(v, "gemgold", 7, 5, 6)
    collar(v, 10, 3, 12, 0, 12, cz=7, c="white")
    return finish(v, "amber", "yellow", "cream")


def snowglobe_yeti():
    v = make("snowglobe_yeti", "Snow Globe Yeti", "Rare", 16, 20, 16, "crimson gold white cloud sky blue ink glass forest red pink yellow")
    v.rbox(2, 1, 2, 13, 4, 13, "crimson", r=2).box(2, 3, 2, 13, 3, 13, "gold", only="crimson")
    v.box(6, 2, 2, 9, 2, 2, "gold")
    v.box(3, 5, 3, 12, 5, 12, "white")
    v.rbox(5, 6, 6, 10, 9, 10, "cloud", r=1.5)                                             # yeti body
    v.box(3, 7, 7, 4, 9, 8, "cloud", mx=True)
    neck(v, 10, "cloud", cz=8)
    v.rbox(4, 11, 5, 11, 15, 11, "white", r=2.5).box(6, 11, 5, 9, 13, 5, "sky")
    v.put(6, 13, 5, "ink", mx=True).box(7, 11, 5, 8, 11, 5, "ink")
    v.box(5, 16, 7, 5, 16, 8, "blue", mx=True)
    for x, z in ((3, 9), (11, 10)):
        v.box(x, 6, z, x + 1, 9, z + 1, "forest").box(x, 10, z, x, 11, z, "forest")
    v.box(10, 6, 4, 11, 7, 5, "red").put(10, 8, 4, "yellow")
    # glass frame: four posts and a top ring, so it shatters off in pieces
    for x in (3, 12):
        for z in (3, 12):
            v.box(x, 4, z, x, 16, z, "glass")
    v.box(3, 17, 3, 12, 17, 12, "glass").box(4, 17, 4, 11, 17, 11, None)
    v.rbox(5, 18, 5, 10, 19, 10, "glass", r=2)
    v.box(4, 18, 2, 11, 18, 4, "white", only="")
    for x, y, z in ((3, 12, 3), (12, 9, 12), (12, 14, 3), (3, 7, 12)):
        v.put(x, y, z, "white")
    core(v, "gemaqua", 7, 3, 7)
    collar(v, 11, 4, 11, 5, 11, cz=8, c="cloud")
    return finish(v, "sky", "white", "blue")


def mimic_chest():
    v = make("mimic_chest", "Mimic Chest", "Rare", 16, 19, 12, "brown choc gold ink white red pink purple neonviolet yellow steel")
    v.box(2, 1, 3, 3, 2, 4, "choc", mx=True).box(2, 1, 8, 3, 2, 9, "choc", mx=True)
    v.box(1, 3, 2, 14, 8, 9, "brown")
    for x in (1, 4, 11, 14):
        v.box(x, 3, 2, x, 8, 9, "gold", only="brown")
    v.box(1, 8, 2, 14, 8, 9, "gold")
    v.box(3, 8, 4, 12, 8, 7, "purple")
    for x in (2, 4, 6, 9, 11, 13):
        v.box(x, 9, 2, x, 10, 2, "white")                                                  # teeth
    v.rbox(6, 7, 0, 9, 9, 1, "pink", r=1).box(6, 5, 0, 9, 6, 0, "pink")                    # tongue
    v.box(7, 9, 8, 8, 11, 9, "choc")                                              # hinges
    v.rbox(1, 12, 2, 14, 17, 9, "brown", r=1.5)
    for x in (1, 4, 11, 14):
        v.box(x, 12, 2, x, 17, 9, "gold", only="brown")
    v.box(1, 12, 2, 14, 12, 9, "gold", only="brown")
    for x in (3, 5, 10, 12):
        v.put(x, 11, 2, "white")
    v.box(5, 14, 2, 6, 15, 2, "neonviolet", mx=True).put(5, 14, 2, "ink").put(10, 14, 2, "ink")
    v.box(7, 12, 1, 8, 13, 1, "gold").put(7, 12, 1, "ink")
    v.box(6, 18, 5, 9, 18, 6, "gold").put(6, 18, 5, "red").put(9, 18, 6, "red")
    for x, z, y in ((4, 4, 9), (10, 6, 9), (8, 4, 9)):
        v.box(x, y, z, x + 1, y, z + 1, "yellow")                                          # coins
    core(v, "gempink", 7, 5, 5)
    return finish(v, "yellow", "gold", "purple")


def lighthouse_walrus():
    v = make("lighthouse_walrus", "Lighthouse Walrus", "Rare", 16, 20, 14, "slate dusk brown tan white red ink neonyellow glass blue sky steel yellow")
    v.rbox(1, 1, 1, 14, 3, 12, "slate", r=2.5).box(1, 1, 1, 14, 1, 12, "blue", only="slate")
    v.rbox(1, 4, 2, 7, 8, 9, "brown", r=2.5).box(0, 4, 3, 1, 4, 5, "brown").box(2, 4, 1, 3, 4, 2, "brown")
    neck(v, 9, "brown", cx=4, cz=5)
    v.rbox(1, 10, 2, 7, 14, 8, "brown", r=2.2)
    v.rbox(2, 10, 1, 6, 11, 2, "tan", r=.8).box(2, 8, 1, 2, 9, 1, "white").box(6, 8, 1, 6, 9, 1, "white")
    v.box(2, 12, 2, 2, 13, 2, "ink").box(6, 12, 2, 6, 13, 2, "ink").box(3, 11, 1, 5, 11, 1, "ink")
    v.box(2, 15, 3, 6, 15, 7, "white").box(3, 16, 4, 5, 16, 6, "blue")                     # sailor cap
    cx, cz = 11.5, 7
    for y in range(4, 14):
        v.cyl("y", cx, cz, y, y, 3.0 if y < 9 else 2.5, "red" if (y - 4) // 2 % 2 == 0 else "white")
    v.put(11, 5, 4, "ink").put(11, 9, 4, "yellow")
    v.cyl("y", cx, cz, 14, 14, 3.4, "dusk")
    v.box(10, 15, 6, 12, 16, 8, "neonyellow")
    for x in (9, 13):
        for z in (5, 9):
            v.box(x, 15, z, x, 16, z, "steel")
    v.cyl("y", cx, cz, 17, 17, 3.0, "red").cyl("y", cx, cz, 18, 18, 2.0, "red").box(11, 19, 6, 11, 19, 7, "yellow")
    v.box(14, 15, 7, 15, 15, 7, "glass")
    core(v, "gemgold", 7, 2, 6)
    return finish(v, "sky", "white", "red")


def boba_axolotl():
    v = make("boba_axolotl", "Boba Axolotl", "Rare", 16, 20, 14, "pink blush roseglass tan cream brown choc white ink neonpink mint lilac")
    v.cyl("y", 8, 7, 1, 2, 3.6, "white")
    for y, r in ((3, 3.8), (4, 3.9), (5, 4.1), (6, 4.2), (7, 4.4), (8, 4.5), (9, 4.6)):
        v.cyl("y", 8, 7, y, y, r, "tan")
        v.cyl("y", 8, 7, y, y, r, "cream", only=None) if y in (6, 7) else None
    for x, y, z in ((5, 3, 3), (8, 4, 3), (10, 3, 3), (4, 4, 6), (11, 4, 7), (7, 3, 10), (6, 5, 3), (10, 5, 3)):
        v.ell(x + .5, y + .5, z + .5, 1, 1, 1, "choc", only="tan")                         # pearls
    v.box(3, 8, 2, 12, 9, 11, "mint", only="tan")
    v.cyl("y", 8, 7, 10, 10, 5.0, "white")
    neck(v, 11, "pink")
    v.rbox(3, 12, 3, 12, 17, 10, "pink", r=2.8)
    v.face(5, 13, mouth="ink")
    for y in (13, 15, 17):
        v.box(0, y, 6, 2, y, 7, "neonpink", mx=True)
    v.box(2, 13, 6, 2, 17, 7, "blush", mx=True)
    v.box(10, 18, 7, 11, 19, 8, "lilac")                                                   # straw stub
    v.box(12, 10, 9, 14, 10, 10, "lilac").box(14, 11, 9, 14, 19, 10, "lilac")
    v.box(4, 10, 2, 5, 10, 3, "pink", mx=True)                                             # hands on the lid
    core(v, "gemviolet", 7, 5, 6)
    return finish(v, "tan", "cream", "brown")


def cuckoo_owl():
    v = make("cuckoo_owl", "Cuckoo Clock Owl", "Rare", 14, 20, 12, "brown choc tan cream white ink orange gold forest red glass amberglass")
    v.box(3, 1, 4, 4, 1, 7, "gold", mx=True)
    for x in (3, 10):
        v.box(x, 2, 5, x, 4, 5, "gold").rbox(x - 1, 2, 3, x + 1, 4, 4, "forest", r=1)      # pinecones
    v.box(6, 2, 7, 7, 5, 8, "choc")
    v.rbox(2, 5, 3, 11, 12, 9, "brown", r=1)
    v.cyl("z", 7, 8.5, 2, 2, 3.4, "cream").cyl("z", 7, 8.5, 2, 2, 3.4, "gold", only="")
    v.box(6, 9, 2, 6, 10, 2, "ink").box(7, 8, 2, 8, 8, 2, "ink")
    for x, y in ((6, 11), (10, 8), (6, 5), (3, 8)):
        v.put(x, y, 2, "choc")
    for i in range(5):                                                                     # roof
        v.box(i, 14 + i, 2, 13 - i, 14 + i, 10, "red" if i % 2 == 0 else "choc")
    neck(v, 13, "gold", cz=6)
    v.box(5, 14, 1, 8, 16, 2, "choc")
    v.box(6, 14, 0, 7, 14, 1, "tan")                                                       # perch
    v.rbox(5, 15, 0, 8, 18, 1, "tan", r=1).box(5, 17, 0, 5, 18, 0, "white", mx=True).box(5, 17, 0, 5, 17, 0, "ink", mx=True)
    v.box(6, 16, 0, 7, 16, 0, "orange").box(5, 19, 0, 5, 19, 1, "brown", mx=True)
    v.box(2, 14, 1, 3, 15, 2, "forest", mx=True).box(6, 19, 4, 7, 19, 6, "gold")
    core(v, "gemgreen", 6, 8, 5)
    return finish(v, "tan", "cream", "gold")


def cauldron_cat():
    v = make("cauldron_cat", "Cauldron Cat", "Rare", 16, 20, 14, "ink dusk gunmetal brown orange yellow neonviolet lime purple white pink gold roseglass")
    for x, z in ((4, 3), (10, 3), (7, 10)):
        v.box(x, 1, z, x + 1, 2, z + 1, "gunmetal")
    v.box(6, 1, 5, 9, 1, 8, "orange").box(7, 2, 6, 8, 2, 7, "yellow")                      # fire
    v.box(3, 1, 6, 5, 1, 7, "brown", mx=True)
    v.ell(8, 6.2, 7, 6.2, 4.4, 5.6, "gunmetal", clip=(3, 9))
    v.cyl("y", 8, 7, 10, 10, 6.0, "dusk").cyl("y", 8, 7, 10, 10, 4.6, "neonviolet")
    for x, z, h in ((3, 5, 2), (11, 4, 3), (10, 10, 2), (5, 10, 1)):
        v.box(x, 11, z, x + 1, 10 + h, z + 1, "lime" if h > 1 else "neonviolet")           # bubbles
    neck(v, 11, "ink")
    v.rbox(4, 12, 3, 11, 16, 10, "ink", r=2)
    v.box(5, 13, 3, 6, 15, 3, "yellow", mx=True).box(6, 13, 3, 6, 14, 3, "dusk", mx=True)
    v.box(7, 13, 2, 8, 13, 3, "pink")
    v.box(4, 17, 5, 5, 17, 6, "ink", mx=True)
    v.box(3, 17, 7, 12, 17, 11, "purple").box(5, 18, 6, 10, 18, 10, "purple").box(5, 18, 6, 10, 18, 6, "gold")
    v.box(6, 19, 7, 9, 19, 9, "purple").box(5, 17, 7, 10, 17, 9, "purple")
    v.box(14, 7, 7, 14, 14, 7, "brown").box(14, 15, 6, 15, 17, 8, "orange")                # spoon
    v.decal(6, 6, 9, 6, "gold").decal(7, 5, 8, 7, "gold")
    core(v, "gemgreen", 7, 5, 6)
    collar(v, 12, 3, 12, 2, 11, c="ink")
    return finish(v, "lime", "purple", "neonviolet")


def jukebox_croc():
    v = make("jukebox_croc", "Jukebox Croc", "Rare", 16, 20, 14, "green lime crimson gold neonpink neoncyan neonyellow ink white cream steel amberglass")
    v.rbox(2, 1, 4, 13, 10, 11, "crimson", r=1)
    v.box(3, 3, 4, 12, 6, 4, "gold")
    for x in range(4, 12, 2):
        v.box(x, 3, 3, x, 6, 3, "ink")
    v.box(3, 8, 4, 12, 9, 4, "amberglass").box(4, 8, 4, 5, 9, 4, "neonyellow", mx=True)
    v.box(1, 2, 5, 1, 10, 6, "neonpink", mx=True).box(1, 4, 5, 1, 5, 6, "neoncyan", mx=True)
    neck(v, 11, "gold", cz=7)
    v.rbox(2, 12, 2, 13, 14, 10, "green", r=1.2).box(2, 12, 2, 13, 12, 6, "lime", only="green")
    for x in range(3, 13, 2):
        v.put(x, 13, 2, "white")
    v.box(3, 15, 6, 6, 17, 9, "green", mx=True).box(4, 15, 6, 5, 16, 6, "white", mx=True).box(5, 15, 6, 5, 16, 6, "ink", mx=True)
    v.box(5, 15, 2, 5, 15, 3, "green", mx=True)                                            # nostrils
    v.box(2, 16, 8, 13, 16, 8, "ink", only="").box(3, 18, 8, 12, 18, 8, "ink")             # headphones
    v.box(3, 17, 8, 3, 17, 8, "ink", mx=True).box(1, 13, 7, 1, 16, 9, "neoncyan", mx=True)
    for z in (8, 10):
        v.box(7, 15, z, 8, 15, z, "lime")
    v.box(14, 14, 3, 14, 17, 3, "ink").box(14, 17, 3, 15, 17, 3, "ink").box(14, 13, 3, 14, 14, 3, "neonyellow").box(13, 13, 3, 13, 13, 3, "steel")
    core(v, "gemblue", 7, 5, 7)
    return finish(v, "cream", "lime", "crimson")


# ------------------------------------------------------------------ Epic ----

def shark_truck():
    v = make("shark_truck", "Chomp Truck", "Epic", 18, 20, 16, "blue sky white ink red steel gold orange neonyellow neoncyan gunmetal tire")
    for x in (1, 12):
        for z in (0, 12):
            v.cyl("z", x + 2.5, 3.5, z, z + 3, 2.9, "tire").cyl("z", x + 2.5, 3.5, z, z + 3, 1.2, "gold")
        v.box(x + 2, 3, 4, x + 3, 4, 11, "gunmetal")
    v.box(3, 4, 7, 14, 4, 8, "gunmetal").box(5, 5, 6, 12, 6, 9, "steel")
    v.rbox(1, 7, 3, 16, 12, 12, "blue", r=2.5)
    v.box(1, 7, 3, 16, 8, 12, "white", only="blue")
    v.box(0, 8, 4, 1, 9, 11, "ink")                                                        # mouth
    for z in (4, 6, 8, 10):
        v.put(0, 10, z, "white").put(0, 7, z + 1, "white")
    for z in (3, 12):
        v.box(3, 10, z, 4, 11, z, "white").put(3, 10, z, "ink")
        for x in (7, 8, 9):
            v.box(x, 9, z, x, 11, z, "sky" if x != 8 else "blue")                          # gills
    for i, y in enumerate((13, 14, 15, 16)):
        v.box(8 + i, y, 7, 12, y, 8, "blue")                                               # back fin
    neck(v, 11, "blue", cx=17, cz=8)
    v.box(17, 12, 7, 17, 17, 8, "blue").box(17, 16, 5, 17, 18, 10, "sky")                  # tail
    for z in (1, 13):
        v.box(6, 9, z, 11, 9, z + 1, "steel").box(6, 10, z, 6, 14, z, "steel")             # exhaust stacks
        v.box(6, 15, z, 6, 17, z, "orange").put(6, 18, z, "neonyellow")
    v.box(3, 13, 5, 5, 14, 10, "red").box(3, 15, 6, 4, 15, 9, "neoncyan")
    core(v, "gempink", 8, 4, 7)
    collar(v, 6, 3, 14, 4, 11, c="steel")
    v.decal(3, 8, 14, 9, "ink")
    for x in range(3, 15, 2):
        v.paint(x, 9, "white").paint(x + 1, 8, "white")
    v.decal(3, 10, 5, 12, "white", mx=True).decal(4, 10, 5, 11, "ink", mx=True)
    return finish(v, "red", "white", "sky")


def arcade_ape():
    v = make("arcade_ape", "Arcade Ape", "Epic", 18, 20, 14, "choc brown peach purple ink neoncyan neonpink neonyellow gold red white steel slate")
    v.rbox(10, 1, 3, 16, 9, 10, "purple", r=1).rbox(10, 10, 5, 16, 16, 10, "purple", r=1)   # cabinet
    v.box(11, 10, 5, 15, 14, 5, "ink").box(12, 11, 5, 12, 13, 5, "neoncyan").box(14, 12, 5, 14, 13, 5, "neonpink").put(13, 11, 5, "neonyellow")
    v.box(10, 9, 1, 16, 9, 4, "slate").box(12, 10, 2, 12, 11, 2, "steel").put(12, 12, 2, "red").put(14, 10, 2, "neonyellow").put(15, 10, 2, "neonpink")
    v.box(10, 17, 4, 16, 18, 9, "neonpink").box(11, 17, 4, 15, 17, 4, "neonyellow")
    v.box(17, 2, 3, 17, 15, 3, "neoncyan").box(11, 3, 3, 15, 5, 3, "gold").put(13, 4, 3, "ink")
    v.box(2, 1, 3, 4, 2, 6, "choc").box(6, 1, 3, 8, 2, 6, "choc")
    v.rbox(1, 3, 4, 9, 9, 10, "brown", r=2.5).box(3, 4, 4, 7, 8, 4, "peach")
    v.box(0, 2, 3, 1, 8, 5, "choc").box(8, 7, 1, 10, 8, 3, "choc").box(9, 9, 1, 10, 9, 2, "peach")
    neck(v, 10, "brown", cx=5, cz=7)
    v.rbox(1, 11, 3, 8, 17, 10, "brown", r=2.6)
    v.rbox(2, 11, 2, 8, 13, 3, "peach", r=1).box(3, 14, 3, 7, 15, 3, "peach")
    v.box(3, 14, 3, 3, 15, 3, "ink").box(7, 14, 3, 7, 15, 3, "ink").box(4, 11, 2, 6, 11, 2, "ink").box(4, 13, 2, 4, 13, 2, "choc").box(6, 13, 2, 6, 13, 2, "choc")
    v.box(0, 13, 6, 0, 15, 7, "peach")
    v.box(2, 18, 5, 7, 18, 9, "red").box(3, 19, 6, 7, 19, 8, "red").box(2, 17, 2, 7, 17, 3, "red")  # cap
    core(v, "gemgold", 4, 5, 7, 3)
    collar(v, 11, 0, 9, cx=5, cz=7, c="brown")
    collar(v, 10, 10, 17, 5, 13, cx=13, cz=7, c="gold")
    return finish(v, "neonyellow", "purple", "peach")


def candy_king():
    v = make("candy_king", "Candy Castle King", "Epic", 18, 20, 16, "pink cream white red mint lilac sky gold brown neonpink neonyellow ink peach")
    v.box(2, 1, 4, 15, 7, 13, "cream").box(2, 5, 4, 15, 5, 13, "pink", only="cream")
    for x in range(3, 16, 2):
        v.box(x, 8, 4, x, 8, 4, "pink").box(x, 8, 13, x, 8, 13, "pink")
    v.box(7, 1, 4, 10, 4, 4, "brown").box(8, 5, 4, 9, 5, 4, "brown").put(10, 2, 3, "gold")
    v.box(5, 3, 4, 5, 4, 4, "neonyellow", mx=True)
    for x in (0, 14):
        for z in (2, 11):
            v.cyl("y", x + 2, z + 2, 1, 10, 2.0, "white")
            for y in (2, 5, 8):
                v.cyl("y", x + 2, z + 2, y, y, 2.0, "red")
            for i, r in enumerate((2.4, 1.8, 1.0)):
                v.cyl("y", x + 2, z + 2, 11 + i, 11 + i, r, "mint" if z == 2 else "lilac")
            v.box(x + 1, 14, z + 1, x + 2, 15, z + 2, "neonpink")
    neck(v, 8, "gold", y1=9)
    v.rbox(5, 10, 5, 12, 15, 11, "peach", r=2)
    v.face(6, 12, mouth="ink")
    v.box(5, 10, 5, 12, 10, 5, "white").box(6, 9, 5, 11, 9, 5, "white")                    # beard
    v.box(5, 16, 5, 12, 16, 11, "gold")
    for x in (5, 8, 11):
        v.box(x, 17, 5, x + 1, 18, 6, "gold").box(x, 19, 5, x + 1, 19, 6, "red" if x != 8 else "sky")
    v.box(13, 11, 7, 13, 14, 7, "white").box(12, 15, 7, 14, 17, 7, "neonpink").put(13, 16, 7, "white").box(12, 11, 7, 13, 11, 7, "peach")
    core(v, "gemaqua", 8, 3, 8, 3)
    return finish(v, "pink", "mint", "sky", "lilac")


def pinball_wizard():
    v = make("pinball_wizard", "Pinball Wizard", "Epic", 16, 20, 16, "navy blue purple peach white cloud ink gold steel neoncyan neonpink neonyellow red")
    for x in (2, 12):
        v.box(x, 1, 2, x + 1, 3, 3, "steel").box(x, 1, 11, x + 1, 5, 12, "steel")
    for z in range(1, 14):                                                                 # sloped table
        y = 3 + (z - 1) // 4
        v.box(1, y, z, 14, y + 2, z, "navy").box(2, y + 2, z, 13, y + 2, z, "blue")
        v.box(1, y + 3, z, 1, y + 3, z, "gold", mx=True)
    for x, z, c in ((3, 3, "neonpink"), (11, 5, "neoncyan"), (5, 7, "neonyellow")):
        y = 6 + (z - 1) // 4
        v.box(x, y, z, x + 1, y + 1, z + 1, c)
    v.box(4, 6, 2, 6, 6, 2, "red").box(9, 6, 2, 11, 6, 2, "red").box(7, 8, 9, 8, 9, 10, "steel")
    v.rbox(4, 9, 10, 11, 12, 14, "purple", r=1.5)                                          # wizard
    v.box(3, 9, 10, 3, 11, 11, "purple", mx=True).box(3, 8, 9, 3, 8, 10, "peach", mx=True)
    neck(v, 13, "peach", cz=12)
    v.rbox(4, 14, 9, 11, 15, 14, "peach", r=1)
    v.box(6, 15, 9, 6, 15, 9, "ink", mx=True).box(5, 14, 9, 10, 14, 9, "white").box(6, 9, 9, 9, 10, 9, "cloud")
    v.box(3, 16, 8, 12, 16, 15, "purple").box(3, 16, 8, 12, 16, 8, "gold")
    for y, a in ((17, 5), (18, 6), (19, 7)):
        v.box(a, y, 11 - (y == 17), 15 - a, y, 13 - (y == 19), "purple")
    v.put(7, 17, 10, "neonyellow").put(8, 18, 11, "neonyellow")
    v.box(14, 9, 9, 14, 16, 9, "gold").box(13, 17, 8, 15, 19, 10, "neoncyan")              # staff
    v.box(12, 9, 10, 14, 9, 10, "purple")
    core(v, "gempink", 7, 4, 6, 3)
    return finish(v, "neonpink", "navy", "neoncyan")


def boombox_bulldog():
    v = make("boombox_bulldog", "Boombox Bulldog", "Epic", 18, 20, 12, "slate gunmetal steel ink tan cream white red neoncyan neonpink neonyellow gold blush")
    v.box(3, 1, 3, 4, 2, 8, "gunmetal", mx=True)
    v.rbox(1, 3, 2, 16, 10, 9, "slate", r=1.5)
    for cx in (5, 13):                                                                     # speakers
        v.cyl("z", cx, 6.5, 1, 2, 3.2, "steel").cyl("z", cx, 6.5, 1, 1, 2.3, "ink").cyl("z", cx, 6.5, 1, 1, 1.0, "neoncyan")
    v.box(8, 4, 2, 9, 5, 2, "neonpink").box(8, 7, 2, 9, 9, 2, "neonyellow")
    for x in (2, 4, 6, 11, 13, 15):
        v.put(x, 10, 2, "red")
    v.box(1, 11, 5, 1, 12, 6, "steel", mx=True).box(1, 13, 5, 2, 13, 6, "steel", mx=True)   # handle
    neck(v, 11, "tan", cz=5)
    v.rbox(4, 12, 2, 13, 18, 9, "tan", r=2.8)
    v.rbox(5, 12, 1, 12, 14, 3, "cream", r=1).box(7, 14, 0, 10, 14, 1, "ink").box(6, 12, 1, 11, 12, 1, "ink").box(6, 13, 0, 6, 13, 0, "white", mx=True)
    v.box(5, 15, 2, 7, 17, 2, "neonpink", mx=True).box(6, 16, 2, 6, 16, 2, "ink", mx=True).box(8, 16, 2, 9, 16, 2, "neonpink")  # shades
    v.box(3, 17, 4, 4, 19, 6, "tan", mx=True).box(3, 17, 4, 3, 18, 4, "blush", mx=True)
    v.box(6, 12, 2, 11, 12, 9, "red", only="tan").box(8, 11, 1, 9, 11, 3, "gold")          # collar and tag
    v.box(16, 11, 7, 16, 18, 7, "steel").box(16, 19, 7, 17, 19, 7, "neonyellow")           # antenna
    core(v, "gemviolet", 7, 6, 5, 3)
    return finish(v, "neoncyan", "cream", "neonpink")


def crab_fort():
    v = make("crab_fort", "Crab Buccaneer", "Epic", 18, 20, 16, "red orange crimson brown tan choc ink white gold steel neonyellow cream sky")
    for x in (1, 3, 5):
        v.box(x, 1, 4, x, 3, 4, "crimson", mx=True).box(x, 1, 11, x, 3, 11, "crimson", mx=True)
        v.box(x, 4, 4, x + 1, 4, 4, "crimson", mx=True).box(x, 4, 11, x + 1, 4, 11, "crimson", mx=True)
    v.ell(9, 7, 8, 6.5, 3.6, 6, "red")
    v.box(3, 5, 3, 14, 5, 12, "orange", only="red")
    for x in (7, 10):
        v.box(x, 8, 2, x, 10, 3, "red").box(x - 1, 11, 2, x + 1, 13, 3, "white").box(x, 12, 2, x, 12, 2, "ink")
    v.box(5, 5, 2, 12, 5, 2, "ink").box(6, 6, 2, 6, 6, 2, "white", mx=True)
    v.box(2, 8, 4, 3, 9, 5, "crimson", mx=True).rbox(0, 10, 2, 3, 14, 7, "red", r=1.8, mx=True)
    v.box(2, 13, 2, 2, 14, 7, None, mx=True)                                               # pincer notch
    neck(v, 11, "brown", cz=9)
    v.rbox(5, 12, 6, 12, 15, 12, "brown", r=1).box(5, 13, 6, 12, 13, 12, "choc", only="brown")  # fort hull
    for x in (6, 10):
        v.box(x, 13, 5, x + 1, 14, 5, "ink")
    for x in (5, 8, 11):
        v.box(x, 16, 6, x + 1, 16, 7, "tan").box(x, 16, 11, x + 1, 16, 12, "tan")
    v.box(8, 16, 9, 9, 19, 9, "tan").box(10, 17, 9, 14, 19, 9, "ink").box(11, 18, 9, 12, 18, 9, "white")
    v.box(3, 15, 4, 4, 15, 5, "gold").box(13, 15, 4, 14, 15, 5, "neonyellow")
    core(v, "gemgold", 8, 6, 7, 3)
    collar(v, 12, 4, 13, 4, 13, cz=9, c="brown")
    return finish(v, "cream", "orange", "sky")


def balloon_fox():
    v = make("balloon_fox", "Balloon Chef Fox", "Epic", 16, 20, 16, "red white yellow teal orange cream brown tan ink steel neonyellow pink")
    v.box(4, 1, 4, 11, 4, 11, "tan").box(4, 4, 4, 11, 4, 11, "brown").box(5, 4, 5, 10, 4, 10, None)
    v.box(3, 2, 6, 3, 3, 7, "red").box(12, 2, 8, 12, 3, 9, "teal")
    v.rbox(5, 2, 6, 10, 6, 10, "orange", r=1.5).box(6, 2, 6, 9, 5, 6, "white")
    v.rbox(4, 7, 4, 11, 11, 9, "orange", r=2)
    v.box(5, 7, 4, 10, 8, 4, "white").box(5, 9, 4, 6, 10, 4, "ink", mx=True).box(7, 8, 3, 8, 8, 4, "ink")
    v.box(3, 10, 6, 3, 11, 7, "orange", mx=True)
    neck(v, 12, "white", cz=7)                                                     # chef hat, the neck
    v.box(4, 13, 4, 11, 13, 11, "steel").box(6, 13, 6, 9, 13, 9, "neonyellow")
    v.ell(8, 16.8, 8, 7, 3.6, 7, "red", clip=(14, 19))
    for i, c in enumerate(("white", "yellow", "white", "teal")):
        v.box(2 + i * 3 + (i > 1), 14, 0, 3 + i * 3 + (i > 1), 19, 15, c, only="red")
    v.box(11, 5, 6, 12, 6, 8, "cream").box(12, 7, 7, 12, 7, 7, "pink")                      # cake on the rim
    core(v, "gemblue", 7, 2, 8)
    return finish(v, "yellow", "white", "pink")


def night_yatai():
    v = make("night_yatai", "Night Market Yatai", "Epic", 18, 20, 14, "brown choc tan red white ink cream orange neonyellow neonpink neoncyan slate pink steel")
    wheels(v, (1, 14), (1, 11), c="choc", hub="tan")
    v.box(2, 4, 2, 15, 9, 11, "brown").box(3, 5, 2, 14, 8, 2, "tan")
    for x in (5, 8, 11):
        v.box(x, 5, 2, x, 8, 2, "choc")
    v.box(1, 10, 1, 16, 10, 12, "tan")
    for x, c in ((2, "orange"), (5, "cream"), (12, "pink"), (14, "orange")):
        v.box(x, 11, 2, x + 1, 12, 3, c)                                                   # dumplings and skewers
        v.rbox(6, 11, 6, 11, 12, 10, "slate", r=1)
    v.rbox(5, 13, 4, 12, 16, 10, "cream", r=2.2)                                           # cook cat
    v.face(6, 14, mouth="ink", blush=False)
    v.box(5, 17, 6, 6, 17, 7, "orange", mx=True).box(5, 16, 4, 12, 16, 10, "white", only="cream")
    v.box(8, 11, 12, 9, 18, 12, "choc")                                                    # mast
    v.box(0, 19, 0, 17, 19, 13, "red")
    for x in range(1, 18, 3):
        v.box(x, 19, 0, x, 19, 13, "white")
    v.box(4, 19, 5, 13, 19, 9, "neoncyan", only="red")
    for x, col in ((0, "neonpink"), (16, "neonyellow")):
        v.box(x, 15, 0, x + 1, 17, 1, col).box(x, 18, 0, x, 18, 0, "choc")                 # lanterns
    core(v, "gemgreen", 8, 6, 6, 3)
    return finish(v, "cream", "orange", "neonpink")


ALL = [
    toaster_pup, milk_cat, cactus_cowboy, gumball_gus, sushi_sumo, popcorn_chick, melon_piglet, burger_frog,
    bumble_blimp, pickle_sub, snail_camper, waffle_tractor, penguin_cart, raccoon_scooter, frog_fire_engine, cupcake_pug,
    ramen_panda, snowglobe_yeti, mimic_chest, lighthouse_walrus, boba_axolotl, cuckoo_owl, cauldron_cat, jukebox_croc,
    shark_truck, arcade_ape, candy_king, pinball_wizard, boombox_bulldog, crab_fort, balloon_fox, night_yatai,
]
