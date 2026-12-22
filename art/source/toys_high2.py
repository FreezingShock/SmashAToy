"""Second batch of Legendary, Mythic and Divine toys, in the Toybox Chunk style (docs/reference/toy-style.md).

As in toys_high.py, the Core sits in the main body and holds it up, so the heads, wings and props on
2x2 necks are what fall."""
import math
import numpy as np
from voxlib import Vox
from toys_high import centres, ring, surprise, tube


def orb(v, x, y, z, r, c, band=None):
    """A small planet, with a band round the middle."""
    v.use(c).ell(x, y, z, r, r, r, c)
    if band:
        v.use(band).ell(x, y, z, r + .3, .8, r + .3, band, only=c)
    return v


# ---------------------------------------------------------------- Legendary

def frost_mammoth():
    v = Vox("frost_mammoth", "Frostpeak Mammoth", "Legendary", 20, 22, 20).plinth()
    v.use("brown", "choc", "tan", "cloud", "white", "sky", "cream", "gold", "red", "ink", "neoncyan", "neonyellow", "gemaqua")
    v.rbox(1, 1, 1, 18, 1, 18, "cloud", r=4)
    for x, z in ((3, 3), (15, 2), (2, 10), (17, 13)):
        v.box(x, 1, z, x + 1, 1, z + 1, "sky")
    # legs with toenails, then the shaggy body
    for z in (10, 15):
        v.rbox(4, 2, z, 7, 6, z + 3, "choc", r=1.2, mx=True)
        for x in (4, 6):
            v.put(x, 2, z, "cream", mx=True)
    v.ell(10, 9.5, 14.6, 5.9, 5.1, 4.8, "brown")
    v.ell(10, 6.6, 14.6, 6.6, 2.6, 5.2, "choc", only="brown")
    # saddle cloth, and an igloo camp on a 2x2 post
    v.box(6, 9, 13, 13, 15, 16, "red", only="brown").box(3, 9, 13, 16, 9, 16, "gold", only="brown")
    v.box(9, 14, 14, 10, 15, 15, "tan")
    v.rbox(5, 16, 11, 14, 16, 18, "red", r=1.5)
    v.box(5, 16, 11, 14, 16, 11, "gold", only="red")
    v.ell(10, 17, 15, 3.7, 3.8, 3.4, "white", clip=(17, 20))
    v.ell(10, 17, 15, 4.1, 1.1, 3.8, "sky", only="white")
    v.rbox(8, 17, 11, 11, 18, 12, "cloud", r=0.8).box(9, 17, 11, 10, 17, 11, "neonyellow")
    v.box(12, 20, 15, 12, 21, 15, "gold").box(13, 21, 15, 14, 21, 15, "red")
    # big head on a short neck
    v.box(9, 10, 9, 10, 12, 10, "choc")
    v.rbox(4, 9, 3, 15, 17, 7, "brown", r=2.6).box(8, 10, 8, 11, 14, 8, "brown")
    v.rbox(6, 17, 4, 13, 19, 7, "choc", r=1.4).box(7, 16, 3, 12, 17, 3, "choc")
    v.face(6, 12)
    v.rbox(1, 10, 6, 3, 16, 7, "choc", r=1.2, mx=True).box(2, 11, 6, 2, 14, 6, "tan", mx=True)
    # trunk curling up round a snowball, ice tusks
    tube(v, [(10, 11.5, 3), (10, 8, 1.8), (10, 5.4, 1.6), (12.4, 4.6, 1.6)], [1.5, 1.3, 1.1, 1.0], "tan")
    v.ell(14.4, 6, 1.8, 1.9, 1.9, 1.8, "white")
    tube(v, [(6, 10.4, 2.8), (4.6, 8, 1.6), (3, 7.6, 1.2), (2, 9.6, 1)], [1.2, 1.0, 0.9, 0.7], "neoncyan", mx=False)
    tube(v, [(14, 10.4, 2.8), (15.4, 9, 1.6), (17, 8.8, 1.2), (18, 10.8, 1)], [1.2, 1.0, 0.9, 0.7], "neoncyan")
    # icicle crystals at the back corners
    for x, h in ((2, 6), (16, 8)):
        v.box(x, 2, 17, x + 1, h, 18, "sky").box(x, h + 1, 17, x, h + 1, 17, "neoncyan")
    v.box(9, 7, 13, 10, 8, 15, "gemaqua")
    return surprise(v, "sky", "white", "neoncyan")


def scarab_pharaoh():
    v = Vox("scarab_pharaoh", "Scarab Pharaoh", "Legendary", 20, 22, 18).plinth()
    v.use("tan", "peach", "teal", "navy", "blue", "gold", "amber", "red", "ink", "white", "cream", "neoncyan", "neonyellow", "gemblue")
    # sand and two broken columns
    v.rbox(1, 1, 1, 18, 1, 16, "tan", r=4)
    for x, h in ((2, 4), (16, 6)):
        v.box(x, 2, 2, x + 1, h, 3, "cream").box(x, h, 2, x + 1, h, 3, "gold")
    # six golden legs
    for z, zz in ((6, 4.5), (9, 9), (12, 13.5)):
        tube(v, [(6, 5, z), (3, 6, zz), (2.2, 2.5, zz)], [1.0, 0.85, 0.75], "gold", mx=True)
    # beetle body with a jewelled chest
    v.ell(10, 7, 9, 5.4, 5.4, 5.2, "teal", clip=(2, 11))
    v.decal(8, 4, 11, 10, "gold")
    for y in (4, 6, 8, 10):
        v.decal(8, y, 11, y, "blue")
    v.decal(9, 7, 10, 8, "neoncyan")
    # head in a striped headdress
    v.box(9, 12, 8, 10, 12, 9, "gold")
    v.rbox(3, 13, 6, 16, 18, 12, "gold", r=2.2)
    for y in (14, 16):
        v.box(3, y, 6, 16, y, 12, "navy", only="gold")
    v.rbox(2, 10, 5, 4, 14, 6, "gold", r=0.8, mx=True)
    for y in (10, 12):
        v.box(2, y, 5, 4, y, 6, "navy", mx=True, only="gold")
    v.rbox(5, 13, 3, 14, 18, 8, "peach", r=2)
    v.box(5, 18, 3, 14, 18, 8, "gold", only="peach").box(5, 17, 3, 14, 17, 5, "gold", only="peach")
    v.face(6, 14, mouth="red")
    v.box(9, 11, 3, 10, 13, 3, "blue")
    v.box(9, 18, 2, 10, 19, 3, "neoncyan")
    # the sun held between two horns
    v.box(9, 19, 8, 10, 19, 9, "gold")
    v.cyl("z", 10, 20.2, 8, 9, 1.9, "neonyellow")
    tube(v, [(8, 19, 9), (6, 19.6, 9), (5.6, 21.6, 9)], [1.0, 0.9, 0.7], "red", mx=True)
    # open wing cases and glowing wings behind
    v.box(5, 9, 13, 6, 10, 14, "gold", mx=True).box(6, 9, 12, 7, 10, 13, "gold", mx=True)
    tube(v, [(4.5, 9.5, 14.8), (2.4, 15, 15), (2.2, 19, 15)], [1.7, 2.3, 1.2], "teal", mx=True)
    v.box(2, 11, 13, 2, 18, 14, "gold", mx=True, only="teal")
    tube(v, [(5, 9, 15.5), (2.4, 6, 16), (1.4, 4, 16)], [1.0, 1.5, 0.9], "neoncyan", mx=True)
    v.box(9, 5, 9, 10, 6, 11, "gemblue")
    return surprise(v, "amber", "gold", "neoncyan")


def deepcore_mole():
    v = Vox("deepcore_mole", "Deepcore Mole", "Legendary", 20, 22, 18).plinth()
    v.use("brown", "choc", "tan", "slate", "dusk", "pink", "peach", "yellow", "amber", "steel", "gunmetal", "red", "ink", "gold",
          "neoncyan", "neonpink", "neonyellow", "gempink")
    # dug-up rocks with glowing ore
    v.rbox(1, 1, 1, 18, 1, 16, "choc", r=3.5).rbox(5, 2, 3, 14, 2, 13, "choc", r=2)
    for x, z, h, c in ((2, 3, 3, "neoncyan"), (1, 12, 4, "neonpink"), (17, 13, 4, "neoncyan"), (13, 1, 2, "neonpink")):
        v.rbox(x, 1, z, min(x + 2, 18), h, z + 2, "slate", r=1).put(min(x + 1, 18), h + 1, z + 1, c)
    # round body, dungarees
    v.rbox(5, 3, 5, 14, 10, 12, "brown", r=3)
    v.box(5, 3, 5, 14, 6, 12, "red", only="brown")
    v.box(7, 6, 5, 12, 8, 5, "red").box(8, 7, 5, 11, 8, 5, "yellow")
    v.put(7, 9, 5, "gold", mx=True)
    v.rbox(5, 3, 2, 8, 4, 5, "peach", r=1, mx=True)
    # head with a star nose and a hard hat
    v.box(9, 11, 8, 10, 11, 9, "choc")
    v.rbox(5, 12, 3, 14, 18, 11, "brown", r=2.6)
    v.face(6, 14)
    v.rbox(7, 12, 1, 12, 14, 3, "tan", r=1)
    v.box(8, 13, 0, 11, 14, 1, "pink").box(9, 12, 0, 10, 15, 0, "pink")
    v.box(9, 12, 1, 10, 12, 1, "white")
    v.rbox(4, 17, 2, 15, 17, 12, "amber", r=2.5)
    v.ell(10, 17.5, 7.2, 5.6, 4.0, 4.6, "yellow", clip=(18, 21))
    v.box(9, 18, 2, 10, 21, 11, "amber", only="yellow")
    v.box(9, 18, 1, 10, 19, 2, "gunmetal").box(9, 18, 0, 10, 19, 0, "neonyellow")
    # drill arm: a cone bigger than its owner's head
    v.box(3, 8, 7, 4, 9, 8, "gunmetal")
    v.cyl("y", 2, 8, 7, 9, 2.2, "gunmetal").cyl("y", 2, 8, 10, 10, 2.3, "red")
    for y, r in ((11, 2.3), (12, 2.3), (13, 2.3), (14, 1.5), (15, 1.5)):
        v.cyl("y", 2, 8, y, y, r, "steel" if y % 2 else "gold", only="")
    v.box(1, 16, 7, 1, 18, 8, "steel")
    # other claw waves a gem the size of a melon
    v.box(15, 8, 7, 16, 9, 8, "brown").box(17, 8, 7, 18, 11, 8, "brown")
    v.rbox(17, 12, 6, 19, 12, 9, "peach", r=0.8)
    v.box(17, 13, 6, 19, 15, 9, "neonpink").box(17, 16, 7, 19, 16, 8, "pink").box(18, 17, 7, 18, 17, 8, "neonpink")
    # dynamite pack on the back
    v.box(9, 7, 13, 10, 8, 13, "gold")
    for x in (6, 9, 12):
        v.box(x, 4, 14, x + 1, 10, 15, "red").box(x, 7, 14, x + 1, 7, 15, "ink").put(x, 11, 14, "neonyellow")
    v.box(6, 5, 14, 13, 5, 14, "ink")
    v.box(9, 5, 8, 10, 6, 10, "gempink")
    return surprise(v, "neoncyan", "slate", "neonpink")


def honey_queen():
    v = Vox("honey_queen", "Honeycrown Queen", "Legendary", 20, 22, 18).plinth(1, 1, 18, 16)
    v.use("amber", "yellow", "orange", "ink", "cream", "white", "gold", "glass", "red", "pink", "green", "neonyellow", "amberglass", "gemgold")
    # hive throne with honey running down
    for y, r in ((1, 7.4), (2, 7.4), (3, 6.6), (4, 6.6), (5, 5.4)):
        v.cyl("y", 10, 9, y, y, r, "amber" if y % 2 else "orange")
    v.box(9, 1, 1, 10, 3, 3, "ink", only="amber").box(9, 1, 1, 10, 3, 3, "ink", only="orange")
    for x, low in ((5, 3), (7, 2), (13, 3), (14, 2)):
        z = int(np.flatnonzero(v.g[x, 4])[0])
        v.box(x, low, z, x, 5, z, "neonyellow")
    for x, z, c in ((2, 3, "pink"), (16, 3, "red"), (2, 14, "red"), (16, 14, "pink")):
        v.box(x, 1, z, x, 2, z, "green").box(x, 3, z, x + 1, 4, z, c)
    # striped body
    v.ell(10, 8.5, 9, 4.8, 4.0, 4.6, "yellow", clip=(5, 11))
    for y in (6, 9):
        v.box(4, y, 3, 15, y, 14, "ink", only="yellow")
    v.box(8, 10, 4, 11, 11, 5, "cream", only="yellow")
    tube(v, [(10, 7.5, 13), (10, 6.5, 15), (10, 5.8, 16.4)], [2.0, 1.2, 0.8], "ink")
    # head, cheeks and crown
    v.box(9, 12, 8, 10, 12, 9, "ink")
    v.rbox(4, 13, 3, 15, 19, 11, "yellow", r=3)
    v.face(6, 14, mouth="red")
    v.rbox(5, 17, 3, 14, 19, 11, "amber", r=2, only="yellow")
    v.box(9, 20, 6, 10, 20, 7, "gold").box(7, 20, 5, 12, 20, 9, "gold")
    for x in (7, 9, 12):
        v.put(x, 21, 5, "neonyellow").put(x, 21, 9, "gold")
    tube(v, [(6, 19, 6), (4, 20.6, 5), (2.6, 21, 4.5)], [0.9, 0.8, 0.8], "ink", mx=True)
    v.box(1, 20, 4, 2, 21, 5, "neonyellow", mx=True)
    # glass wings, two a side
    v.box(5, 10, 12, 6, 10, 13, "gold", mx=True).box(6, 9, 11, 7, 10, 12, "gold", mx=True)
    tube(v, [(4.6, 10.6, 13.5), (2.2, 15, 14), (2, 17.6, 14)], [1.1, 2.1, 1.2], "glass", mx=True)
    tube(v, [(4.6, 10, 13.5), (2.2, 8, 14.5), (1.6, 6.6, 14.5)], [1.1, 1.7, 1.0], "amberglass", mx=True)
    # honey dipper sceptre, and a jar in the other hand
    v.box(3, 8, 6, 5, 9, 7, "ink").box(14, 8, 6, 16, 9, 7, "ink")
    v.box(1, 5, 6, 1, 12, 6, "gold").box(2, 8, 6, 2, 9, 7, "ink")
    v.box(0, 11, 5, 2, 15, 7, "orange").box(0, 12, 5, 2, 12, 7, "neonyellow").box(0, 14, 5, 2, 14, 7, "neonyellow")
    v.rbox(15, 6, 3, 18, 9, 6, "amberglass", r=0.8).box(16, 6, 4, 17, 8, 5, "neonyellow").box(15, 10, 3, 18, 10, 6, "red")
    v.box(9, 7, 8, 10, 8, 10, "gemgold")
    return surprise(v, "neonyellow", "amber", "cream")


# ---------------------------------------------------------------- Mythic

def comet_express():
    v = Vox("comet_express", "Comet Express", "Mythic", 20, 22, 20).plinth()
    v.use("white", "cloud", "lilac", "navy", "blue", "purple", "gold", "red", "ink", "steel", "gunmetal", "amber",
          "neoncyan", "neonpink", "neonyellow", "neonviolet", "gemviolet")
    # a bank of clouds
    v.rbox(1, 1, 1, 18, 1, 18, "lilac", r=4)
    for x, z, r in ((4, 4, 2.6), (16, 5, 2.4), (3.5, 15, 2.6), (16, 15.5, 2.6), (10, 17, 2.2)):
        v.ell(x, 2, z, r, 2.0, r, "white", clip=(1, 4))
    # starlight rails on arches
    for z in (4, 14):
        v.box(6, 2, z, 7, 4, z + 1, "gold", mx=True)
    v.box(5, 5, 1, 6, 5, 18, "neonpink", mx=True).box(7, 5, 1, 7, 5, 18, "neoncyan", mx=True)
    for z in range(2, 18, 4):
        v.box(8, 5, z, 11, 5, z, "gold")
    # engine: the round front is its face
    v.box(7, 6, 4, 12, 7, 11, "gunmetal")
    v.cyl("z", 10, 11, 3, 11, 4.6, "navy")
    for z in (5, 9):
        v.cyl("z", 10, 11, z, z, 4.6, "gold", only="navy")
    v.cyl("z", 10, 11, 2, 2, 4.6, "gold").cyl("z", 10, 11, 2, 2, 3.8, "cloud")
    v.face(7, 10, mouth="ink")
    v.box(6, 6, 1, 13, 6, 3, "red").box(7, 7, 2, 12, 7, 3, "red")
    for z in (5.0, 9.6):
        v.cyl("x", 8, z, 4, 5, 2.1, "gold", mx=True).cyl("x", 8, z, 4, 4, 1.0, "red", mx=True)
    # headlamp, bell and a chimney puffing a galaxy
    v.box(9, 16, 3, 10, 16, 3, "gold").box(9, 17, 2, 10, 18, 3, "neonyellow")
    v.box(9, 16, 6, 10, 16, 7, "gunmetal")
    v.rbox(8, 17, 5, 11, 18, 8, "gold", r=0.8)
    v.box(9, 19, 6, 10, 19, 7, "purple")
    v.ell(10, 20.2, 7.5, 3.4, 1.8, 2.6, "purple", clip=(19, 21)).ell(13.4, 20.4, 9.5, 2.4, 1.6, 2.2, "neonviolet")
    for x, z in ((8, 6), (11, 7), (10, 9)):
        v.put(x, 21, z, "neonyellow")
    # driver's cab on a coupling of its own
    v.box(9, 10, 12, 10, 11, 13, "steel")
    v.rbox(5, 7, 14, 14, 15, 18, "purple", r=1)
    v.box(5, 7, 14, 14, 7, 18, "gold").box(5, 11, 15, 5, 13, 17, "neonyellow", mx=True).box(6, 11, 18, 13, 13, 18, "neonyellow")
    v.box(9, 11, 18, 10, 13, 18, "purple")
    v.rbox(4, 16, 13, 15, 17, 19, "blue", r=1.5)
    v.rbox(7, 18, 15, 12, 18, 17, "gold", r=0.8)
    # comets racing alongside, on thin gold posts
    for x, z, y, c, t in ((1.5, 7, 9, "neoncyan", "blue"), (18.5, 9, 11, "neonpink", "purple"), (18.5, 3, 7, "neonyellow", "amber")):
        xi, zi = int(x), int(z)
        v.box(xi, 1, zi, xi, y, zi, "gold")
        tube(v, [(x, y + 1.5, z + .5), (x, y + 3, z + 4), (x, y + 4, z + 6.5)], [1.5, 1.1, 0.7], t)
        v.ell(x, y + 1.2, z, 1.9, 1.9, 1.9, c)
    v.box(9, 10, 7, 10, 11, 9, "gemviolet")
    return surprise(v, "neonyellow", "neonpink", "neoncyan")


def wishlight_genie():
    v = Vox("wishlight_genie", "Wishlight Genie", "Mythic", 20, 22, 18).plinth()
    v.use("gold", "amber", "red", "crimson", "sky", "blue", "navy", "purple", "lilac", "white", "ink", "pink", "tan",
          "neoncyan", "neonpink", "neonyellow", "gemaqua")
    # rug, coins and the lamp
    v.rbox(1, 1, 2, 18, 1, 15, "crimson", r=1.5).box(3, 1, 4, 16, 1, 13, "purple", only="crimson").box(5, 1, 6, 14, 1, 11, "amber", only="purple")
    v.ell(10, 4, 9, 5.6, 2.9, 4.6, "gold", clip=(2, 6))
    v.box(5, 4, 3, 14, 4, 14, "red", only="gold")
    v.decal(9, 4, 10, 4, "neoncyan")
    tube(v, [(5, 4, 8), (2.4, 5, 7), (1.6, 7, 6.5)], [1.4, 1.1, 1.0], "gold")
    v.put(1, 8, 6, "neonyellow")
    tube(v, [(15, 5, 9), (18, 6, 9), (18, 3.4, 9), (15.4, 2.8, 9)], 0.85, "gold")
    for x, z in ((3, 3), (6, 2), (15, 3), (16, 13), (4, 14)):
        v.box(x, 2, z, x + 1, 2, z + 1, "amber").put(x, 3, z, "neonyellow")
    # smoke tail swelling into the chest
    tube(v, [(10, 6.5, 9), (11.4, 8, 9.4), (10, 10, 9)], [1.3, 1.7, 2.6], "sky")
    v.rbox(5, 10, 5, 14, 13, 12, "blue", r=2)
    v.box(5, 10, 5, 14, 10, 12, "gold", only="blue")
    v.decal(8, 12, 11, 13, "white").decal(9, 12, 10, 12, "neonyellow")
    # huge hands on thin wrists, gold cuffs
    v.box(3, 12, 8, 4, 13, 9, "blue", mx=True)
    v.rbox(1, 11, 7, 3, 14, 10, "gold", r=0.8, mx=True)
    v.box(1, 15, 8, 2, 15, 9, "sky", mx=True)
    v.rbox(0, 16, 6, 2, 19, 10, "sky", r=1.2, mx=True)
    # three wishes: a heart, a star, a coin, hovering over hands and head
    v.box(1, 20, 8, 1, 20, 8, "gold", mx=True)
    v.box(0, 21, 7, 2, 21, 9, "neonpink").box(17, 21, 7, 19, 21, 9, "neoncyan")
    # head: turban, jewel, curled beard
    v.box(9, 14, 8, 10, 14, 9, "sky")
    v.rbox(5, 15, 4, 14, 19, 11, "sky", r=2)
    v.face(6, 15, blush=False)
    v.box(9, 14, 3, 10, 15, 4, "navy").put(9, 13, 3, "navy")
    v.rbox(4, 18, 4, 15, 20, 12, "purple", r=1.6)
    v.box(4, 18, 4, 15, 18, 12, "pink", only="purple")
    v.box(9, 18, 2, 10, 20, 3, "neonyellow")
    v.rbox(6, 21, 5, 13, 21, 10, "lilac", r=1.4)
    v.put(4, 15, 8, "gold", mx=True).put(4, 16, 8, "sky", mx=True)
    # little lanterns floating round the smoke
    for x, z, c in ((3, 4, "neonpink"), (16, 5, "neonyellow"), (10, 15, "neoncyan")):
        v.box(x, 2, z, x, 6, z, "tan").box(x - 1, 7, z - 1, x + 1, 9, z + 1, c).box(x - 1, 10, z - 1, x + 1, 10, z + 1, "gold")
    v.box(9, 11, 8, 10, 12, 10, "gemaqua")
    return surprise(v, "neoncyan", "pink", "gold")


def abyss_angler():
    v = Vox("abyss_angler", "Abyss Angler", "Mythic", 20, 22, 20).plinth()
    v.use("blue", "sky", "teal", "purple", "lilac", "tan", "cream", "white", "ink", "pink", "orange", "brown", "choc", "gold", "red",
          "neoncyan", "neonyellow", "neonpink", "gemgreen")
    # sea bed, coral and vents
    v.rbox(1, 1, 1, 18, 1, 18, "tan", r=4)
    v.box(8, 2, 9, 11, 4, 12, "purple")
    for x, z, h, c in ((2, 14, 6, "pink"), (17, 15, 5, "orange"), (2, 5, 3, "orange"), (16, 3, 2, "pink")):
        v.box(x, 2, z, x, h, z, c).box(x - 1, h - 1, z, x + 1, h - 1, z, c).put(x - 1, h, z, "neonpink").put(x + 1, h, z, "neonpink")
    # the fish is mostly mouth
    v.ell(10, 10.5, 10.5, 7.2, 6.2, 7.6, "blue")
    v.ell(10, 6.6, 10.5, 7.2, 2.6, 7.4, "sky", only="blue")
    v.box(4, 6, 0, 15, 9, 5, "ink", only="blue").box(4, 6, 0, 15, 9, 5, "ink", only="sky")
    for x in range(4, 16, 2):
        for y in (9, 6):
            zs = np.flatnonzero(v.g[x, y])
            if len(zs):
                v.put(x, y, int(zs[0]), "white")
        zs = np.flatnonzero(v.g[x, 8])
        if x % 4 == 0 and len(zs):
            v.put(x, 8, int(zs[0]), "white")
    v.decal(9, 7, 10, 7, "neonpink")
    v.decal(5, 12, 8, 14, "white", mx=True)
    v.decal(6, 12, 7, 13, "ink", mx=True).paint(6, 13, "neoncyan").paint(12, 13, "neoncyan")
    for x, y, z in ((3, 9, 9), (3, 11, 12), (3, 8, 13), (4, 12, 8), (5, 7, 16), (5, 10, 16)):
        for xx in (x, 19 - x):
            if v.g[xx, y, z]:
                v.put(xx, y, z, "neoncyan")
    # fins and a ragged tail, each on a thin root
    v.box(2, 9, 11, 2, 10, 12, "teal", mx=True)
    v.box(1, 7, 11, 1, 12, 15, "teal", mx=True).box(0, 8, 13, 0, 13, 16, "neoncyan", mx=True)
    v.box(9, 10, 17, 10, 11, 18, "teal")
    v.box(9, 6, 19, 10, 15, 19, "teal").box(7, 12, 19, 12, 14, 19, "teal").box(7, 7, 19, 12, 9, 19, "teal")
    v.box(6, 14, 19, 7, 16, 19, "neoncyan", mx=True).box(6, 5, 19, 7, 7, 19, "neoncyan", mx=True)
    # the lure: a lantern on a long stalk, hanging in front of the face
    tube(v, [(10, 16, 8), (10, 19.6, 7), (10, 20.6, 4), (10, 19.4, 1.8)], [1.1, 0.9, 0.9, 0.8], "lilac")
    v.box(9, 18, 1, 10, 18, 2, "gold").ell(10, 17, 2, 2.1, 1.9, 1.9, "neonyellow")
    # a sunken ship caught on its back
    v.box(9, 16, 12, 10, 16, 13, "brown")
    v.rbox(4, 17, 11, 15, 19, 18, "brown", r=1.6).box(5, 20, 11, 14, 20, 17, "tan")
    v.box(4, 19, 11, 15, 19, 18, "gold", only="brown").box(4, 17, 11, 15, 17, 18, "choc", only="brown")
    for x in (6, 9, 12):
        v.box(x, 18, 11, x + 1, 18, 11, "neonyellow")
    v.box(12, 21, 14, 12, 21, 14, "brown").box(6, 21, 13, 8, 21, 15, "gold").put(7, 21, 13, "neonyellow")
    v.box(9, 9, 10, 10, 10, 12, "gemgreen")
    return surprise(v, "neoncyan", "teal", "neonpink")


def gumdrop_hydra():
    v = Vox("gumdrop_hydra", "Gumdrop Hydra", "Mythic", 20, 22, 20).plinth()
    v.use("mint", "teal", "pink", "purple", "lilac", "yellow", "cream", "white", "choc", "red", "orange", "sky", "ink",
          "neonpink", "neonyellow", "neoncyan", "gempink")
    # cake base with dripping icing and gumdrops
    v.rbox(1, 1, 1, 18, 1, 18, "choc", r=4)
    v.rbox(2, 2, 2, 17, 2, 17, "pink", r=4)
    for x, z, c in ((3, 3, "red"), (15, 3, "sky"), (3, 15, "yellow"), (15, 15, "orange"), (9, 1, "purple")):
        v.rbox(x, 3 if z > 1 else 2, z, x + 1, 4 if z > 1 else 3, z + 1, c, r=0.8)
    # round body with a cream belly
    v.ell(10, 6.6, 11, 6.2, 4.4, 5.8, "mint", clip=(3, 11))
    v.box(7, 3, 4, 12, 9, 6, "cream", only="mint")
    for y in (4, 6, 8):
        v.box(7, y, 4, 12, y, 6, "white", only="cream")
    v.rbox(4, 3, 4, 7, 4, 7, "mint", r=1, mx=True)
    # tail with a lollipop on the end
    tube(v, [(10, 5, 16), (14, 4.2, 18), (18, 5, 16.5), (18.6, 8, 15)], [1.7, 1.3, 1.1, 0.9], "mint")
    v.box(18, 8, 14, 18, 10, 14, "white").cyl("z", 17.5, 12.5, 13, 15, 2.4, "red").cyl("z", 17.5, 12.5, 13, 15, 1.5, "white").cyl("z", 17.5, 12.5, 13, 15, .8, "red")
    # three necks
    tube(v, [(10, 9.5, 12), (10, 14.5, 12)], 1.25, "teal")
    tube(v, [(6.4, 8.8, 8), (4, 11.5, 5)], 1.2, "teal", mx=True)
    # middle head: the biggest, with candy cane horns
    v.rbox(6, 15, 9, 13, 20, 15, "mint", r=2)
    v.rbox(7, 15, 7, 12, 16, 9, "cream", r=0.8)
    v.face(7, 17, blush=False).put(8, 16, 7, "ink", mx=True)
    v.box(7, 21, 12, 7, 21, 13, "red", mx=True).box(9, 21, 11, 10, 21, 14, "neonpink")
    # left head, cheeky; right head, asleep. Neither touches the middle one
    v.rbox(0, 11, 1, 5, 16, 6, "pink", r=1.6)
    for x in (1, 3):
        v.decal(x, 13, x + 1, 14, "ink").paint(x, 14, "white")
    v.decal(2, 12, 3, 12, "neonyellow")
    v.box(2, 17, 3, 3, 18, 4, "yellow").put(2, 19, 3, "neonyellow")
    v.rbox(14, 11, 1, 19, 16, 6, "lilac", r=1.6)
    for x in (15, 17):
        v.decal(x, 13, x + 1, 13, "ink")
    v.decal(16, 12, 17, 12, "white")
    v.box(16, 17, 3, 17, 18, 4, "orange").put(17, 19, 3, "neonyellow")
    # gumdrop spikes down the back
    for y, z in ((10, 15), (7, 17)):
        v.box(9, y, z - 1, 10, y + 1, z, "neoncyan")
    for x, y, z in ((5, 9, 12), (14, 9, 12), (4, 7, 13), (15, 7, 13)):
        v.put(x, y, z, "neonpink")
    v.box(9, 5, 10, 10, 6, 12, "gempink")
    return surprise(v, "neonpink", "yellow", "sky")


# ---------------------------------------------------------------- Divine

def celestial_stag():
    v = Vox("celestial_stag", "Celestial Stag", "Divine", 22, 24, 20).plinth(1, 1, 20, 18)
    v.use("white", "cloud", "cream", "sky", "lilac", "gold", "amber", "ink", "navy", "neoncyan", "neonyellow", "neonviolet", "gemaqua")
    # night-sky pool with cloud banks
    v.rbox(3, 1, 3, 18, 1, 16, "navy", r=4)
    for x, z in ((6, 4), (14, 5), (5, 11), (16, 12), (10, 3)):
        v.put(x, 1, z, "neoncyan")
    for x, z, r in ((4, 14.5, 2.6), (18, 14.5, 2.6), (3.6, 5, 2.0), (18.4, 5, 2.0)):
        v.ell(x, 2, z, r, 2.0, r, "cloud", clip=(1, 4))
    # legs with golden hooves
    for z in (7, 13):
        v.box(7, 2, z, 8, 6, z + 1, "white", mx=True).box(7, 2, z, 8, 2, z + 1, "gold", mx=True)
    # body, starry blanket, chest ruff
    v.rbox(6, 7, 6, 15, 12, 15, "white", r=2.6)
    v.box(6, 10, 9, 15, 12, 13, "navy", only="white").box(6, 9, 9, 15, 9, 13, "gold", only="white")
    for x, y, z in ((6, 11, 10), (15, 10, 12), (15, 11, 9), (6, 10, 12)):
        if v.g[x, y, z]:
            v.put(x, y, z, "neonyellow")
    v.rbox(8, 7, 5, 13, 11, 6, "cloud", r=1.5)
    v.box(10, 8, 4, 11, 9, 5, "neoncyan")
    v.ell(11, 11, 16.4, 1.6, 1.8, 1.6, "cloud")
    # head
    v.box(10, 12, 6, 11, 13, 7, "white")
    v.rbox(6, 14, 3, 15, 19, 9, "white", r=2.6)
    v.face(8, 16)
    v.rbox(9, 14, 1, 12, 15, 3, "cream", r=0.8).box(10, 15, 1, 11, 15, 1, "ink")
    v.box(10, 17, 3, 11, 19, 3, "neoncyan")
    v.box(4, 15, 6, 5, 16, 7, "white", mx=True).box(2, 15, 6, 3, 17, 7, "cream", mx=True)
    # antlers: a branching golden crown, lit at every tip
    tube(v, [(8, 19, 7), (6, 20.4, 8), (3.4, 21, 8.5), (1.6, 23, 9)], [1.0, 0.95, 0.85, 0.75], "gold", mx=True)
    tube(v, [(6, 20.4, 8), (6, 22.6, 8.5)], 0.8, "gold", mx=True)
    tube(v, [(3.4, 21, 8.5), (1.4, 19.4, 8)], 0.75, "gold", mx=True)
    v.box(5, 23, 8, 6, 23, 8, "neoncyan", mx=True).box(0, 23, 8, 1, 23, 9, "neoncyan", mx=True).box(0, 18, 7, 1, 19, 8, "neonviolet", mx=True)
    # the moon between them, on one thin stem
    v.box(10, 20, 6, 11, 20, 7, "gold")
    v.cyl("z", 11, 22, 6, 7, 1.9, "neonyellow")
    # planets on golden arms
    tube(v, [(6.5, 9, 14), (3.4, 9, 15.5), (2.8, 10, 15.5)], 0.8, "gold")
    orb(v, 2.8, 12, 15.5, 2.3, "lilac", "neonviolet")
    tube(v, [(15.5, 9, 14), (18.6, 9, 15.5), (19, 11, 15.5)], 0.8, "gold")
    orb(v, 19, 13.4, 15.5, 2.3, "sky", "white")
    tube(v, [(6.5, 8.5, 8), (3, 7.5, 6)], 0.8, "gold")
    orb(v, 2.6, 8.4, 5.4, 1.9, "amber")
    v.box(10, 9, 9, 11, 10, 11, "gemaqua")
    return surprise(v, "neoncyan", "lilac", "gold")


def eternity_hourglass():
    v = Vox("eternity_hourglass", "Eternity Hourglass", "Divine", 22, 24, 20).plinth(1, 1, 20, 18)
    v.use("gold", "white", "cloud", "purple", "lilac", "amber", "orange", "sky", "green", "red", "cream", "ink", "pink",
          "neoncyan", "neonyellow", "neonviolet", "gemgold")
    # stepped marble foot
    v.cyl("y", 11, 10, 1, 1, 8.0, "cloud").cyl("y", 11, 10, 2, 2, 7.0, "gold").cyl("y", 11, 10, 3, 3, 6.4, "white")
    # lower bulb: golden sand with a tiny lost city on it
    v.ell(11, 6.6, 10, 5.6, 4.6, 5.6, "amber", clip=(4, 10))
    v.box(4, 4, 3, 18, 5, 16, "orange", only="amber")
    v.box(4, 8, 3, 18, 8, 16, "neonyellow", only="amber")
    v.decal(8, 5, 9, 7, "cream").decal(12, 5, 13, 6, "cream").decal(8, 5, 8, 5, "ink").decal(13, 5, 13, 5, "ink").decal(8, 8, 9, 8, "red")
    # the waist: one stream of sand
    v.box(10, 11, 9, 11, 12, 10, "neonyellow")
    # upper bulb: a night sky with a sleepy face
    v.ell(11, 16.6, 10, 6.4, 4.0, 6.0, "lilac", clip=(13, 20))
    v.box(4, 13, 3, 18, 13, 16, "purple", only="lilac").box(4, 18, 3, 18, 20, 16, "purple", only="lilac")
    v.face(7, 15, mouth="ink", blush=False)
    v.decal(7, 14, 8, 14, "pink", mx=True)
    for x, y in ((11, 18), (14, 18), (9, 18), (12, 13), (9, 13)):
        v.paint(x, y, "neonyellow")
    for x, y, z in ((5, 16, 12), (5, 17, 8), (16, 17, 8), (16, 16, 13), (9, 17, 15), (13, 15, 15)):
        if v.g[x, y, z]:
            v.put(x, y, z, "neoncyan")
    # crown cap
    v.cyl("y", 11, 10, 20, 20, 5.0, "white").cyl("y", 11, 10, 21, 21, 4.6, "gold")
    for k in range(6):
        a = k * math.pi / 3 + math.pi / 6
        x, z = int(11 + 3.9 * math.cos(a)), int(10 + 3.9 * math.sin(a))
        v.box(x, 22, z, x, 23, z, "gold").put(x, 23, z, "neoncyan")
    v.box(10, 22, 9, 11, 22, 10, "gold").ell(11, 23, 10, 1.6, 1.2, 1.6, "neonyellow")
    # arms holding a clock hand each, hung from the cap's sides
    v.box(3, 16, 9, 4, 17, 10, "gold", mx=True)
    v.rbox(0, 14, 8, 2, 18, 11, "white", r=1.2, mx=True).box(0, 16, 8, 2, 16, 11, "gold", mx=True, only="white")
    v.box(1, 12, 9, 1, 13, 10, "gold", mx=True)
    v.box(1, 6, 9, 1, 11, 10, "neoncyan", mx=True).box(0, 8, 9, 2, 9, 10, "neoncyan", mx=True)
    # a clock face rising behind, on its own stem
    v.box(10, 4, 16, 11, 13, 17, "gold")
    v.cyl("z", 11, 15.5, 18, 18, 5.6, "cream")
    ring(v, 11, 15.5, 18.5, 6.0, 0.95, "gold", axis="z")
    v.box(10, 15, 19, 11, 19, 19, "ink").box(11, 15, 19, 14, 16, 19, "ink")
    for x, y in ((10, 20), (10, 10), (6, 15), (15, 15)):
        v.box(x, y, 19, x + 1, y, 19, "red")
    # four seasons orbiting the foot
    for x, z, y, c, b in ((3, 4, 5, "green", "neonyellow"), (19, 4, 6, "sky", "white"), (3, 16, 6, "red", "gold"), (19, 16, 5, "orange", "neonyellow")):
        v.box(int(x), 1, int(z), int(x), y, int(z), "gold")
        orb(v, x + .5 if x < 11 else x, y + 2, z, 2.0, c, b)
    v.box(10, 6, 9, 11, 7, 11, "gemgold")
    return surprise(v, "neonyellow", "neonviolet", "sky")


def nebula_serpent():
    v = Vox("nebula_serpent", "Nebula Serpent", "Divine", 22, 24, 22).plinth(1, 1, 20, 20)
    v.use("purple", "navy", "lilac", "pink", "teal", "blue", "green", "white", "gold", "ink", "cloud",
          "neoncyan", "neonpink", "neonyellow", "neonviolet", "gemviolet")
    v.cyl("y", 11, 11, 1, 1, 8.4, "navy")
    for x, z in ((6, 5), (15, 6), (5, 14), (16, 15), (11, 18)):
        v.put(x, 1, z, "neonyellow")
    v.cyl("y", 11, 11, 2, 2, 3.0, "gold").box(10, 3, 10, 11, 6, 11, "gold")
    # the world it guards
    v.ell(11, 11, 11.4, 4.7, 4.7, 4.7, "blue")
    for cx, cy, cz, r in ((8, 13, 8, 2.4), (14, 10, 8, 2.2), (11, 7.4, 9, 1.9), (15, 12, 14, 2.6), (8, 9, 15, 2.6)):
        v.ell(cx, cy, cz, r, r, r, "green", only="blue")
    v.ell(11, 15, 11.4, 2.4, 1.6, 2.4, "white", only="blue")
    v.ell(11, 10.8, 11.4, 5, 0.9, 5, "white", only="blue")
    # the serpent climbs round it once and a half, thinner toward the tail
    pts, rad = [], []
    for k in range(40):
        t = k / 39
        a = -math.pi / 2 - 2 * math.pi * 1.5 * (1 - t)
        pts.append((11 + 8.6 * math.cos(a), 3 + 13.5 * t, 11.4 + 8.4 * math.sin(a)))
        rad.append(0.95 + 1.0 * min(1, t * 1.6))
    tube(v, pts, rad, "purple")
    p = centres(v)
    v._set((np.floor(np.arctan2(p[2] - 11.4, p[0] - 11) / (math.pi / 6)) % 2 == 0) & (v.g == v.keys["purple"]), "neonviolet")
    # belly side and fins
    near = np.sqrt((p[0] - 11) ** 2 + (p[2] - 11.4) ** 2) < 7.8
    v._set(near & np.isin(v.g, [v.keys["purple"], v.keys["neonviolet"]]), "pink")
    # head at the front, over the world
    v.rbox(6, 16, 1, 15, 21, 8, "purple", r=2.4)
    v.rbox(7, 15, 0, 14, 17, 4, "lilac", r=1)
    v.face(7, 18, blush=False).put(9, 17, 0, "ink", mx=True)
    v.box(10, 14, 1, 11, 14, 1, "neonpink")
    v.box(10, 19, 1, 11, 21, 2, "neoncyan")
    tube(v, [(8, 21, 6), (6.4, 22.4, 7.5), (6, 23.4, 9.5)], [1.1, 0.9, 0.75], "gold", mx=True)
    tube(v, [(6, 18, 6), (4, 19, 8), (3, 21, 9)], [1.2, 1.0, 0.7], "neonpink", mx=True)
    # crown star
    v.box(10, 22, 4, 11, 22, 5, "gold").box(9, 23, 4, 12, 23, 5, "neonyellow")
    # moons on golden arms from the pedestal
    for x, z, y, c, b in ((18.4, 3.4, 7, "teal", "white"), (3.4, 18.4, 13, "pink", "neonyellow"), (18.4, 18.6, 15, "cloud", "neoncyan")):
        v.box(int(x), 1, int(z), int(x), y, int(z), "gold", only="")
        orb(v, x, y + 1.8, z, 1.9, c, b)
    v.box(10, 10, 11, 11, 11, 13, "gemviolet")
    return surprise(v, "neonpink", "neoncyan", "neonyellow")


def moth_empress():
    v = Vox("moth_empress", "Aurora Moth Empress", "Divine", 22, 24, 16).plinth(2, 1, 19, 14)
    v.use("white", "cloud", "cream", "lilac", "purple", "navy", "sky", "teal", "gold", "green", "pink", "ink",
          "neoncyan", "neonpink", "neonyellow", "neonviolet", "gempink")
    # a moonflower in bloom
    v.rbox(3, 1, 2, 18, 1, 12, "green", r=2)
    for x, z in ((4, 5), (15, 5), (4, 9), (15, 9), (7, 2), (12, 2), (7, 11), (12, 11)):
        v.rbox(x, 2, z, x + 2, 3, z + 2, "pink" if z in (2, 11) else "lilac", r=1)
    v.cyl("y", 11, 7.5, 2, 3, 2.9, "neonyellow")
    # fluffy body in a golden robe
    v.rbox(7, 4, 4, 14, 10, 10, "cloud", r=2.4)
    v.box(7, 4, 4, 14, 6, 10, "purple", only="cloud").box(7, 6, 4, 14, 6, 10, "gold", only="purple")
    v.rbox(7, 9, 3, 14, 11, 10, "white", r=1.5)
    v.decal(10, 7, 11, 8, "neoncyan")
    for x in (8, 11):
        v.decal(x, 5, x, 5, "neonyellow")
    v.box(5, 7, 3, 6, 8, 5, "ink", mx=True).box(5, 7, 2, 6, 8, 2, "white", mx=True)
    # head: huge eyes' face, feather antennae, crown
    v.box(10, 12, 6, 11, 12, 7, "white")
    v.rbox(6, 13, 2, 15, 18, 9, "white", r=2.6)
    v.face(8, 15, mouth="pink")
    tube(v, [(8, 18, 5), (6, 20.4, 4.5), (3.4, 22.4, 4.5)], [0.9, 0.85, 0.75], "gold", mx=True)
    for x, y in ((6, 21), (4, 22), (3, 22)):
        v.box(x, y, 3, x, y, 5, "neonpink", mx=True)
    v.box(10, 19, 5, 11, 19, 6, "gold").rbox(8, 20, 3, 13, 20, 8, "gold", r=0.8)
    for x in (8, 10):
        v.put(x, 21, 3, "neonyellow", mx=True)
    v.box(10, 21, 5, 11, 23, 6, "neoncyan")
    # upper wings: each on its own 2x2 root, with an eye that looks back at you
    v.box(5, 10, 11, 7, 11, 12, "gold", mx=True).box(7, 9, 10, 8, 10, 11, "gold", mx=True)
    p = centres(v)
    def wing(cx, cy, rx, ry, tilt, z0, z1, c):
        for s in (1, -1):
            dx, dy = (p[0] - 11) * s + 11 - cx, p[1] - cy
            u, w = dx * math.cos(tilt) + dy * math.sin(tilt), -dx * math.sin(tilt) + dy * math.cos(tilt)
            v._set((u / rx) ** 2 + (w / ry) ** 2 + 0 * p[2] <= (p[2] > z0) * (p[2] < z1), c)
    wing(4.0, 15.4, 4.3, 7.2, .42, 12, 14, "navy")
    wing(4.1, 15.4, 3.4, 6.2, .42, 12, 14, "teal")
    wing(4.2, 15.2, 2.6, 4.9, .42, 12, 14, "neoncyan")
    wing(3.6, 16.4, 2.0, 2.0, 0, 11, 14, "gold")
    wing(3.6, 16.4, 1.3, 1.3, 0, 11, 14, "ink")
    # lower wings, long swallow tails
    v.box(6, 6, 11, 7, 7, 12, "gold", mx=True)
    wing(4.4, 5.8, 3.0, 3.9, -.5, 12, 14, "purple")
    wing(4.4, 5.8, 1.9, 2.8, -.5, 12, 14, "neonviolet")
    wing(4.2, 5.8, 1.0, 1.0, 0, 11, 14, "neonyellow")
    # moonlets on stems at the front corners
    for x, y in ((4, 5), (17, 5)):
        v.box(x, 2, 2, x, y - 2, 2, "green").ell(x + .5, y - .5, 2.5, 1.5, 1.5, 1.5, "neonpink")
    v.box(10, 6, 6, 11, 7, 8, "gempink")
    return surprise(v, "neonpink", "neoncyan", "lilac")


def infinity_arcade():
    v = Vox("infinity_arcade", "Infinity Arcade", "Divine", 22, 24, 20).plinth(1, 1, 20, 18)
    v.use("white", "cloud", "navy", "purple", "blue", "gold", "red", "yellow", "ink", "steel", "sky", "pink",
          "neoncyan", "neonpink", "neonyellow", "neonviolet", "gemblue")
    # it floats on its own cloud
    v.rbox(3, 1, 3, 18, 1, 16, "sky", r=4)
    for x, z, r in ((5, 5, 2.6), (17, 5, 2.6), (4.6, 14, 2.6), (17.4, 14, 2.6), (11, 4, 2.2)):
        v.ell(x, 2, z, r, 1.9, r, "white", clip=(1, 3))
    # cabinet
    v.rbox(6, 2, 6, 15, 7, 15, "navy", r=1)
    v.box(6, 2, 6, 6, 7, 15, "neonviolet", mx=True, only="navy").box(7, 3, 6, 14, 3, 6, "gold")
    v.box(9, 4, 5, 12, 6, 6, "gold").box(9, 5, 5, 9, 6, 5, "ink").box(12, 5, 5, 12, 6, 5, "ink").put(10, 4, 5, "neonpink").put(11, 4, 5, "neonpink")
    # control deck
    v.rbox(5, 8, 3, 16, 9, 8, "purple", r=1).box(5, 9, 3, 16, 9, 3, "gold", only="purple")
    v.box(7, 10, 5, 7, 11, 5, "steel").box(6, 12, 4, 8, 14, 6, "red").put(6, 14, 4, "white")
    for x, z, c in ((11, 4, "neonyellow"), (13, 4, "neoncyan"), (12, 6, "neonpink"), (14, 6, "neonyellow")):
        v.put(x, 10, z, c)
    # screen with a face, set in a thick frame
    v.rbox(6, 8, 9, 15, 17, 15, "navy", r=1.2)
    v.box(6, 9, 9, 6, 17, 15, "neonviolet", mx=True, only="navy")
    v.box(8, 11, 9, 13, 16, 9, "neoncyan")
    v.decal(8, 13, 9, 15, "ink").decal(12, 13, 13, 15, "ink").paint(8, 15, "white").paint(12, 15, "white").decal(10, 12, 11, 12, "ink")
    v.decal(8, 12, 8, 12, "neonpink").decal(13, 12, 13, 12, "neonpink")
    # marquee on a 2x2 neck, with the endless sign
    v.box(10, 18, 11, 11, 18, 12, "gold")
    v.rbox(4, 19, 8, 17, 23, 14, "purple", r=1).box(4, 19, 8, 17, 19, 14, "gold", only="purple").box(4, 23, 8, 17, 23, 14, "gold", only="purple")
    for y, row in ((22, ".XX..XX."), (21, "X..XX..X"), (20, ".XX..XX.")):
        for k, c in enumerate(row):
            if c == "X":
                v.paint(7 + k, y, "neonyellow")
    v.box(5, 20, 8, 5, 22, 8, "neonpink", mx=True)
    # pixel wings
    v.box(4, 11, 12, 5, 12, 13, "gold", mx=True)
    for x, low, high, c in ((3, 9, 15, "white"), (2, 10, 17, "white"), (1, 12, 18, "cloud"), (0, 14, 18, "neoncyan")):
        v.box(x, low, 12, x, high, 13, c, mx=True)
    v.box(1, 17, 12, 3, 18, 13, "neoncyan", mx=True, only="cloud")
    # orbiting prizes: a planet, a coin, a pixel heart
    tube(v, [(6, 5, 8), (3, 5.4, 7), (2.4, 6, 6.6)], 0.8, "gold")
    orb(v, 2.4, 7.4, 6.4, 2.1, "blue", "neonpink")
    tube(v, [(16, 5, 8), (19, 5.4, 7)], 0.8, "gold")
    v.cyl("z", 19, 8, 6, 7, 2.3, "neonyellow").box(18, 7, 5, 19, 8, 5, "gold")
    v.box(10, 9, 16, 11, 10, 17, "gold")
    v.box(8, 10, 18, 13, 12, 18, "neonpink").box(9, 9, 18, 12, 9, 18, "neonpink").box(8, 13, 18, 9, 13, 18, "neonpink", mx=True).box(10, 8, 18, 11, 8, 18, "neonpink")
    v.box(10, 5, 10, 11, 6, 12, "gemblue")
    return surprise(v, "neonyellow", "neonpink", "neoncyan")


ALL = [frost_mammoth, scarab_pharaoh, deepcore_mole, honey_queen,
       comet_express, wishlight_genie, abyss_angler, gumdrop_hydra,
       celestial_stag, eternity_hourglass, nebula_serpent, moth_empress, infinity_arcade]
