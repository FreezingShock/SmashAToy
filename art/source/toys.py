"""Original toy designs. Run: python toys.py <output folder>
Style: docs/reference/toy-style.md. Limits per rarity: voxlib.LIMITS.
Every toys_*.py module in this folder with an ALL list of toy functions is built too."""
import importlib, sys
from pathlib import Path
from voxlib import Vox

def biscuit_bot():
    v = Vox("biscuit_bot", "Biscuit Bot", "Common", 14, 18, 10).plinth(1, 0, 12, 9)
    v.use("teal", "cream", "tan", "choc", "ink", "orange", "steel", "neoncyan", "neonpink", "gemgold")
    # boots and stubby legs
    v.rbox(3, 1, 2, 5, 2, 7, "orange", r=1, mx=True).box(4, 3, 4, 5, 3, 5, "steel", mx=True)
    # tin body with a dial panel
    v.rbox(3, 4, 2, 10, 9, 7, "teal", r=1.6)
    v.decal(5, 5, 8, 8, "cream").decal(5, 7, 5, 7, "orange").decal(8, 7, 8, 7, "neonpink").decal(6, 5, 7, 5, "ink")
    # arms; the right hand holds a giant biscuit
    v.box(2, 7, 4, 2, 8, 5, "steel", mx=True).box(1, 5, 4, 1, 8, 5, "teal", mx=True).box(1, 4, 4, 1, 4, 5, "steel", mx=True)
    v.cyl("z", 11.5, 5.5, 2, 3, 2.6, "tan")
    for x, y in ((11, 4), (12, 6), (10, 6), (12, 4), (11, 7)):
        v.paint(x, y, "choc")
    v.box(12, 4, 4, 12, 5, 4, "steel")
    # neck, then the biscuit-tin head with a screen face
    v.box(6, 10, 4, 7, 10, 5, "steel")
    v.rbox(2, 11, 1, 11, 16, 8, "cream", r=2)
    v.box(3, 16, 2, 10, 16, 7, "tan", only="cream")
    for x, z in ((4, 3), (8, 2), (9, 6), (5, 6), (7, 4)):
        v.put(x, 16, z, "choc")
    v.decal(4, 12, 9, 15, "ink")
    v.decal(5, 13, 5, 14, "neoncyan", mx=True).decal(6, 12, 7, 12, "neonpink")
    v.box(1, 12, 3, 1, 14, 6, "orange", mx=True)
    v.box(6, 17, 4, 6, 17, 4, "steel").box(7, 17, 4, 7, 17, 4, "neonpink")
    v.box(6, 5, 4, 7, 6, 5, "gemgold")
    return v.filling("choc", "cream", "tan")

def sir_quackers():
    v = Vox("sir_quackers", "Sir Quackers", "Common", 14, 18, 14).plinth(0, 0, 13, 13)
    v.use("yellow", "amber", "orange", "ink", "white", "red", "gold", "brown", "gemgreen")
    v.box(3, 1, 3, 5, 1, 6, "orange", mx=True)
    # round body, wings, tail
    v.ell(7, 4.4, 8, 4.6, 3.4, 4.6, "yellow", clip=(1, 7))
    v.rbox(1, 2, 6, 2, 5, 10, "amber", r=1, mx=True)
    v.box(5, 5, 12, 8, 6, 12, "amber").box(6, 6, 13, 7, 7, 13, "amber")
    # thin neck with a bow tie
    v.box(6, 8, 6, 7, 8, 7, "yellow")
    v.box(4, 6, 3, 5, 7, 4, "red", mx=True).box(6, 6, 3, 7, 6, 4, "gold")
    # head
    v.rbox(3, 9, 3, 10, 13, 10, "yellow", r=2)
    v.face(4, 11, blush=False)
    v.box(4, 9, 1, 9, 10, 2, "orange").box(5, 10, 0, 8, 10, 0, "orange").box(5, 9, 2, 8, 9, 2, "amber")
    v.paint(3, 10, "amber", mx=True)
    # top hat
    v.cyl("y", 7, 7, 14, 14, 3.8, "ink").box(4, 15, 4, 9, 17, 9, "ink").box(4, 15, 4, 9, 15, 9, "red")
    v.put(8, 15, 4, "gold")
    # cane
    v.box(12, 1, 4, 12, 7, 4, "brown").box(11, 8, 4, 12, 9, 4, "gold").box(11, 4, 4, 11, 4, 6, "amber")
    v.box(6, 3, 7, 7, 4, 8, "gemgreen")
    return v.filling("red", "white", "orange")

def taco_tumbler():
    v = Vox("taco_tumbler", "Taco Tumbler", "Uncommon", 16, 18, 12).plinth()
    v.use("mint", "cream", "red", "tire", "steel", "glass", "amber", "lime", "brown", "yellow", "ink", "neonyellow", "gemblue")
    for x in (2, 11):
        v.cyl("z", x + 1.5, 2.5, 1, 2, 1.8, "tire").cyl("z", x + 1.5, 2.5, 9, 10, 1.8, "tire")
        v.box(x + 1, 2, 1, x + 1, 2, 1, "steel")
    # truck body and cab
    v.rbox(1, 3, 2, 14, 9, 9, "mint", r=1.2)
    v.box(1, 3, 2, 14, 3, 9, "cream", only="mint").box(1, 5, 2, 14, 5, 9, "red", only="mint")
    v.box(11, 7, 2, 14, 8, 3, "glass", only="mint").box(14, 7, 4, 14, 8, 7, "glass")
    v.box(14, 4, 3, 14, 4, 3, "neonyellow").box(14, 4, 8, 14, 4, 8, "neonyellow").box(15, 3, 3, 15, 3, 8, "steel")
    # serving window, counter, striped awning, menu sign
    v.decal(3, 6, 9, 8, "ink")
    v.box(2, 5, 1, 10, 5, 1, "steel")
    for x in range(2, 11):
        v.box(x, 9, 0, x, 9, 1, "red" if x % 4 in (2, 3) else "cream")
    v.box(3, 6, 1, 3, 7, 1, "red").box(3, 8, 1, 3, 8, 1, "yellow").box(9, 6, 1, 9, 6, 1, "amber")
    # roof post, then the taco mascot
    v.box(7, 10, 5, 8, 10, 6, "steel")
    for y in range(11, 18):
        for z0, z1, r, col in ((3, 3, 6.8, "amber"), (8, 8, 6.8, "amber"), (4, 7, 6.8, "brown"), (4, 7, 5.4, "yellow")):
            h = int((r * r - (y - 11) ** 2) ** 0.5 + 0.5) if r > y - 11 else 0
            if h:
                v.box(8 - h, y, z0, 7 + h, y, z1, col)
    for x, y in ((2, 13), (3, 15), (5, 16), (7, 17), (8, 16), (10, 17), (11, 15), (13, 14), (14, 12)):
        v.box(x - 1, y - 1, 4, x, y, 7, "lime")
    for x, y in ((3, 14), (6, 16), (9, 16), (12, 14)):
        v.box(x, y, 4, x, y, 5, "red")
    v.face(5, 12, mouth="ink")
    v.box(7, 5, 5, 8, 6, 6, "gemblue")
    return v.filling("yellow", "brown", "lime")

def dozer_dino():
    v = Vox("dozer_dino", "Dozer Dino", "Uncommon", 16, 18, 16).plinth()
    v.use("green", "lime", "forest", "orange", "yellow", "amber", "ink", "white", "steel", "gemviolet")
    # feet and legs
    v.rbox(3, 1, 4, 6, 3, 9, "green", r=1, mx=True)
    v.box(3, 1, 4, 3, 1, 4, "white", mx=True).box(5, 1, 4, 5, 1, 4, "white", mx=True)
    # body, belly, tail
    v.rbox(3, 3, 6, 12, 9, 12, "green", r=2.5)
    v.decal(5, 4, 10, 8, "lime")
    v.box(6, 3, 12, 9, 5, 13, "green").box(6, 2, 13, 9, 3, 14, "green").box(7, 1, 14, 8, 2, 15, "green")
    for y, z in ((9, 12), (7, 13), (5, 14), (3, 15)):
        v.box(7, y, z - 1 if y > 7 else z, 8, y, z - 1 if y > 7 else z, "orange")
    # dozer blade with hazard stripes, held by both arms
    v.box(2, 1, 1, 13, 4, 1, "amber").box(2, 1, 2, 13, 1, 2, "steel")
    for x in range(2, 14):
        for y in range(1, 5):
            if (x + y) % 4 < 2:
                v.put(x, y, 1, "ink")
    v.box(3, 5, 1, 12, 5, 1, "steel")
    v.box(2, 6, 4, 3, 7, 8, "green", mx=True).box(3, 5, 2, 3, 6, 4, "green", mx=True)
    # neck, big head, snout
    v.box(7, 10, 8, 8, 10, 9, "green")
    v.rbox(3, 11, 4, 12, 15, 11, "green", r=2)
    v.rbox(4, 10, 1, 11, 12, 5, "green", r=1)
    v.box(5, 10, 1, 5, 10, 1, "white", mx=True).box(7, 10, 1, 7, 10, 1, "white", mx=True)
    v.decal(5, 12, 5, 12, "forest", mx=True)
    v.face(4, 12, blush=False)
    for y, z in ((14, 12), (12, 12)):
        v.box(7, y, z, 8, y, z, "orange")
    # hard hat with lamp
    v.box(3, 16, 4, 12, 16, 11, "yellow").box(4, 16, 3, 11, 16, 3, "amber").box(4, 17, 5, 11, 17, 10, "yellow")
    v.box(7, 17, 4, 8, 17, 4, "steel").box(7, 17, 5, 8, 17, 10, "amber")
    v.box(7, 5, 8, 8, 6, 9, "gemviolet")
    return v.filling("lime", "orange", "forest")

def moonpop_rocket():
    v = Vox("moonpop_rocket", "Moonpop Rocket", "Rare", 16, 20, 16).plinth()
    v.use("white", "cloud", "pink", "navy", "sky", "steel", "neonpink", "neonyellow", "neoncyan", "amberglass", "gold", "ink", "red", "gemaqua")
    # launch smoke
    v.ell(8, 1.6, 8, 4.6, 2.4, 4.6, "cloud", clip=(1, 4))
    for cx, cz in ((4, 4.5), (12, 5), (4.5, 12), (11.5, 11.5)):
        v.ell(cx, 1.6, cz, 2.3, 2.2, 2.3, "white", clip=(1, 4))
    # flame and nozzle
    v.cyl("y", 8, 8, 4, 4, 1.5, "neonyellow").cyl("y", 8, 8, 5, 5, 2.4, "steel")
    # hull
    v.cyl("y", 8, 8, 6, 6, 3.3, "navy").cyl("y", 8, 8, 7, 12, 3.8, "white")
    v.cyl("y", 8, 8, 7, 7, 3.8, "pink").cyl("y", 8, 8, 12, 12, 3.8, "sky")
    # fins: the side pair reaches the ground as landing legs
    v.box(3, 6, 7, 3, 9, 8, "pink", mx=True).box(2, 3, 7, 2, 8, 8, "pink", mx=True).box(1, 1, 7, 1, 5, 8, "pink", mx=True)
    v.box(7, 6, 11, 8, 10, 12, "pink").box(7, 5, 13, 8, 8, 13, "pink")
    v.face(5, 9, mouth="ink")
    # nose cone on its own collar, with a popsicle moon
    v.box(7, 13, 7, 8, 13, 8, "gold")
    v.cyl("y", 8, 8, 14, 15, 4.2, "pink").cyl("y", 8, 8, 16, 16, 3.0, "pink").cyl("y", 8, 8, 17, 17, 2.0, "pink")
    v.box(7, 18, 7, 8, 18, 8, "steel")
    v.box(6, 19, 7, 9, 19, 8, "neonyellow")
    # gantry tower with a blinking lamp and a crew flag
    v.box(14, 1, 13, 14, 12, 13, "steel").box(12, 9, 13, 13, 9, 13, "steel").put(14, 13, 13, "neoncyan")
    v.box(1, 1, 13, 1, 7, 13, "steel").box(2, 5, 13, 4, 7, 13, "red").put(3, 6, 13, "neonyellow")
    v.box(7, 1, 7, 8, 2, 8, "gemaqua")
    return v.filling("neonpink", "white", "sky")

def spore_cottage():
    v = Vox("spore_cottage", "Spore Cottage", "Rare", 18, 20, 16).plinth()
    v.use("green", "lime", "forest", "cream", "red", "white", "peach", "brown", "tan", "amberglass", "gold", "steel", "gunmetal", "cloud", "pink", "ink", "neonyellow", "gemgold")
    v.rbox(1, 1, 1, 16, 1, 14, "green", r=1)
    c, z = 8, 9
    # stem house
    v.cyl("y", c, z, 2, 7, 4.3, "cream").cyl("y", c, z, 2, 2, 4.3, "tan")
    v.box(6, 2, 4, 9, 5, 5, "brown").box(7, 6, 5, 8, 6, 5, "brown").box(6, 2, 4, 9, 5, 4, "brown").put(9, 3, 4, "gold")
    v.box(12, 4, 8, 12, 5, 10, "amberglass").box(3, 4, 8, 3, 5, 10, "amberglass")
    v.box(12, 3, 8, 12, 3, 10, "brown").box(3, 3, 8, 3, 3, 10, "brown")
    # gills and cap
    v.box(7, 8, 8, 8, 8, 9, "peach").cyl("y", c, z, 9, 9, 6.2, "peach")
    v.ell(c, 10, z, 7.6, 7.6, 6.9, "red", clip=(10, 16))
    for cx, cy, cz, r in ((8, 13, 2.6, 2.0), (2, 11.5, 7, 1.9), (14, 11.5, 7, 1.9), (3.5, 14, 12.5, 1.8), (13, 14, 12, 1.9), (8, 17, 9, 2.3), (8, 11, 15.5, 2.0)):
        v.ell(cx, cy, cz, r, r, r, "white", only="red")
    # crooked chimney with smoke
    v.box(11, 13, 10, 12, 17, 11, "gunmetal").box(11, 17, 10, 12, 17, 11, "steel")
    v.box(12, 18, 11, 12, 18, 11, "cloud").box(12, 19, 11, 14, 19, 12, "cloud")
    # path, fence, mailbox, flowers
    for x, zz in ((7, 1), (8, 2), (7, 3)):
        v.put(x, 1, zz, "steel")
    for x in (1, 3, 5, 12, 14, 16):
        v.box(x, 2, 2, x, 3, 2, "white")
    v.box(1, 3, 2, 5, 3, 2, "white").box(12, 3, 2, 16, 3, 2, "white")
    v.box(3, 2, 12, 3, 3, 12, "brown").box(1, 4, 11, 4, 6, 13, "pink").put(4, 5, 11, "gold")
    for x, zz, col in ((2, 5, "pink"), (15, 5, "neonyellow"), (2, 9, "neonyellow"), (15, 13, "pink")):
        v.box(x, 2, zz, x, 2, zz, "forest").put(x, 3, zz, col)
    # snail neighbour
    v.box(12, 2, 4, 15, 2, 6, "lime").box(12, 3, 3, 13, 5, 4, "lime").box(14, 3, 5, 15, 5, 6, "tan")
    v.put(12, 5, 3, "ink").put(13, 5, 3, "ink").put(12, 6, 3, "lime").put(13, 6, 3, "lime")
    v.box(7, 3, 8, 9, 4, 10, "gemgold")
    return v.filling("peach", "red", "cream")

def dj_inkwell():
    v = Vox("dj_inkwell", "DJ Inkwell", "Epic", 18, 20, 16).plinth()
    v.use("purple", "lilac", "ink", "white", "dusk", "steel", "gunmetal", "pink", "neoncyan", "neonpink", "neonyellow", "gemgold")
    # decks: desk with an equaliser front
    v.box(4, 1, 1, 13, 4, 4, "ink").box(3, 5, 0, 14, 5, 4, "steel")
    for i, x in enumerate(range(5, 13)):
        h = (2, 3, 1, 3, 2, 3, 1, 2)[i]
        v.box(x, 1, 1, x, h, 1, "neoncyan" if i % 2 else "neonpink")
    v.cyl("y", 6, 2, 6, 6, 2.2, "ink", mx=True).box(5, 6, 1, 5, 6, 2, "neonpink", mx=True)
    v.box(8, 6, 1, 9, 6, 2, "gunmetal").put(8, 7, 1, "neonyellow")
    # tentacles around the desk
    v.box(5, 1, 7, 7, 3, 11, "purple", mx=True).box(2, 1, 6, 5, 2, 8, "purple", mx=True).box(2, 1, 3, 3, 2, 6, "purple", mx=True)
    v.box(2, 3, 3, 3, 4, 3, "purple", mx=True).box(2, 1, 11, 5, 2, 13, "purple", mx=True)
    for x, zz in ((2, 4), (2, 7), (3, 12)):
        v.put(x, 2, zz, "lilac", mx=True)
    # body, reaching arms, neck, head
    v.rbox(5, 3, 7, 12, 8, 12, "purple", r=2)
    v.box(4, 7, 5, 5, 7, 8, "purple", mx=True).box(5, 7, 3, 6, 7, 5, "purple", mx=True)
    v.box(8, 9, 9, 9, 9, 10, "purple")
    v.rbox(3, 10, 5, 14, 17, 13, "purple", r=3)
    v.face(5, 12, mouth="neonpink")
    v.decal(8, 16, 9, 16, "lilac")
    for x, y in ((6, 17), (11, 16), (5, 16)):
        v.put(x, y, 7, "lilac", mx=False)
    # headphones
    v.rbox(1, 11, 7, 2, 15, 11, "ink", r=1, mx=True).box(1, 12, 8, 1, 14, 10, "neoncyan", mx=True)
    v.box(2, 16, 8, 2, 18, 9, "steel", mx=True).box(3, 18, 8, 14, 18, 9, "steel")
    # speaker stacks, tweeter on a short stalk
    v.box(0, 1, 10, 2, 6, 13, "dusk", mx=True)
    v.decal(0, 2, 2, 5, "gunmetal", mx=True).decal(1, 3, 1, 4, "neonpink", mx=True)
    v.put(1, 7, 11, "steel", mx=True).box(0, 8, 10, 2, 9, 12, "neonyellow", mx=True)
    v.box(8, 5, 9, 9, 6, 10, "gemgold")
    return v.filling("neonpink", "lilac", "neoncyan")

def geode_dragon():
    v = Vox("geode_dragon", "Geode Dragon", "Legendary", 20, 22, 18).plinth()
    v.use("slate", "dusk", "teal", "sky", "mint", "gold", "purple", "lilac", "neonviolet", "neoncyan", "white", "ink", "gempink")
    # cracked geode: rock shell with a lining of crystals
    v.ell(10, 1, 10, 7.4, 4.6, 6.6, "slate", clip=(1, 4))
    v.ell(10, 1, 10, 6.0, 4.0, 5.2, "neonviolet", clip=(3, 4), only="slate")
    for x, z, h, col in ((2, 10, 5, "sky"), (16, 10, 6, "purple"), (4, 14, 8, "neonviolet"), (14, 14, 7, "neoncyan")):
        v.box(x, 1, z, x + 1, h - 2, z + 1, col).box(x, h - 1, z, x, h, z, col)
    # haunches, paws, body with gold belly plates
    v.rbox(5, 4, 8, 14, 7, 14, "teal", r=1.8)
    v.box(5, 4, 5, 7, 6, 8, "teal", mx=True).box(5, 4, 4, 5, 4, 4, "gold", mx=True).box(7, 4, 4, 7, 4, 4, "gold", mx=True)
    v.rbox(6, 6, 7, 13, 11, 12, "teal", r=2)
    for y in range(5, 11):
        v.decal(8, y, 11, y, "gold" if y % 2 else "mint")
    # tail curling round to the front, crystal tip
    v.box(12, 4, 13, 16, 5, 15, "teal").box(15, 4, 7, 16, 5, 13, "teal").box(14, 4, 4, 16, 5, 6, "teal")
    v.box(14, 6, 4, 15, 7, 5, "neoncyan").put(14, 8, 4, "neoncyan")
    # neck and head
    v.box(9, 12, 8, 10, 12, 9, "teal")
    v.rbox(5, 13, 4, 14, 18, 12, "teal", r=2.2)
    v.rbox(7, 13, 1, 12, 15, 5, "teal", r=1)
    v.decal(8, 15, 8, 15, "ink", mx=True).box(7, 12, 2, 7, 12, 2, "white", mx=True)
    v.box(8, 13, 1, 11, 13, 1, "mint")
    v.face(6, 16)
    # horns, cheek frills, crown crystal
    v.box(5, 18, 9, 6, 19, 10, "gold", mx=True).box(4, 20, 10, 5, 21, 11, "gold", mx=True)
    v.box(3, 14, 8, 4, 16, 9, "mint", mx=True)
    v.box(9, 19, 7, 10, 20, 8, "neonviolet").box(9, 21, 7, 9, 21, 7, "neonviolet")
    # wings on thin roots
    v.box(4, 9, 11, 5, 9, 12, "gold", mx=True)
    v.box(2, 9, 12, 3, 10, 12, "gold", mx=True).box(1, 10, 12, 2, 17, 12, "gold", mx=True)
    for y, x0, x1 in ((10, 0, 3), (11, 0, 4), (12, 0, 4), (13, 0, 4), (14, 1, 4), (15, 1, 4), (16, 1, 3)):
        v.box(x0, y, 13, x1, y, 13, "purple", mx=True)
    v.box(1, 11, 13, 2, 16, 13, "purple", mx=True).box(2, 12, 13, 2, 15, 13, "lilac", mx=True)
    v.box(1, 18, 12, 1, 20, 12, "neoncyan", mx=True)
    # crystal spine
    for y, z in ((8, 13), (10, 13), (12, 11), (15, 13), (17, 13)):
        v.box(9, y, z - 1, 10, y + 1, z, "neoncyan")
    v.box(9, 5, 10, 10, 7, 11, "gempink")
    return v.filling("neonviolet", "mint", "neoncyan")

ALL = [biscuit_bot, sir_quackers, taco_tumbler, dozer_dino, moonpop_rocket, spore_cottage, dj_inkwell, geode_dragon]

for path in sorted(Path(__file__).parent.glob("toys_*.py")):
    ALL += importlib.import_module(path.stem).ALL

if __name__ == "__main__":
    bad = 0
    only = set(sys.argv[2:])
    for f in ALL:
        if only and f.__name__ not in only:
            continue
        try:
            v = f(); d = v.save(sys.argv[1])
            print(f"{d['id']:18}{d['rarity']:10} grid {d['grid']} voxels {(v.g>0).sum():5} blocks {len(d['blocks']):4} biggest drop {v.biggest_drop():4.0%}")
        except AssertionError as e:
            bad += 1; print(e)
    sys.exit(bad)
