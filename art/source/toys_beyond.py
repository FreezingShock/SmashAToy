"""What is left of the first toys past Divine: the Sundial Golem, until Eternal's new batch replaces it. The other
rarities have their own files, toys_<rarity>.py."""
from voxlib import Vox
from toys_high import tube, surprise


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


ALL = [sundial_golem]
