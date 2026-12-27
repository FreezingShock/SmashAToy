"""The 28 charms as little voxel figures. Run: python art/source/charms.py
Writes src/shared/CharmModels.json. Style: the toys' (docs/reference/toy-style.md), on a smaller stand.
Every charm is 14 wide, 16 tall and 12 deep, stands on y=0 and faces -Z. The function name is its id."""
import json
from pathlib import Path
import numpy as np
from voxlib import Vox, RARITY_COLOR

W, H, D = 14, 16, 12
MOST = 160  # boxes in one charm: a full cabinet stands 28 of them
GLOWS = ("Epic", "Legendary", "Mythic", "Divine")

class Charm(Vox):
    def __init__(self, id, name, rarity):
        super().__init__(id, name, rarity, W, H, D)
        self.use("dusk", "gold", "white")
        self.col("rim", RARITY_COLOR[rarity], "Neon" if rarity in GLOWS else "Trim")
        # the stand: a rim in the rarity's color, gold corners from Legendary up
        for x in range(1, W - 1):
            for z in range(1, D - 1):
                ex, ez = x in (1, W - 2), z in (1, D - 2)
                if not (ex and ez):
                    self.g[x, 0, z] = self.keys["rim" if ex or ez else "dusk"]
        if rarity in ("Legendary", "Mythic", "Divine"):
            for x in (1, W - 2):
                for z in (1, D - 2):
                    self.g[x, 0, z] = self.keys["gold"]

    def dots(self, color, *spots):
        for x, y in spots:
            self.paint(x, y, color)
        return self

    def sparkle(self, x, y, z, color):
        return self.put(x, y, z, color)

    def boxes(self, flat=False):
        """[x, y, z, w, h, d, color] as few as a greedy sweep finds; what is hidden takes any color."""
        g = np.where(self.g > 0, 1, 0) if flat else self.g
        hidden = self.hidden()
        free = g > 0
        out = []
        for y in range(H):
            for z in range(D):
                for x in range(W):
                    if not free[x, y, z] or hidden[x, y, z]:
                        continue
                    c = g[x, y, z]
                    best = None
                    ok = free & ((g == c) | hidden)
                    for order in ("xzy", "xyz", "zxy", "zyx", "yxz", "yzx"):
                        end = {"x": x + 1, "y": y + 1, "z": z + 1}
                        for a in order:
                            while True:
                                end[a] += 1
                                if end["x"] > W or end["y"] > H or end["z"] > D or not ok[x:end["x"], y:end["y"], z:end["z"]].all():
                                    end[a] -= 1
                                    break
                        size = (end["x"] - x) * (end["y"] - y) * (end["z"] - z)
                        if not best or size > best[0]:
                            best = (size, end)
                    e = best[1]
                    free[x:e["x"], y:e["y"], z:e["z"]] = False
                    out.append([int(v) for v in (x, y, z, e["x"] - x, e["y"] - y, e["z"] - z, c)])
        return out

# ---- Common: Pocket Finds ------------------------------------------------------------------
def lost_button():
    """A coat button on the run, trailing its thread, with a needle for a walking stick."""
    v = Charm("lost_button", "Lost Button", "Common")
    v.use("blue", "sky", "navy", "ink", "red", "steel", "crimson")
    v.box(4, 1, 5, 5, 2, 7, "navy", mx=True).box(4, 1, 4, 5, 1, 4, "navy", mx=True)
    v.cyl("z", 7, 8, 5, 7, 5.6, "blue").cyl("z", 7, 8, 4, 4, 5.6, "blue").cyl("z", 7, 8, 4, 4, 4.3, None)
    v.cyl("z", 7, 8, 5, 5, 4.3, "sky")
    # the four holes, crossed by what is left of the thread
    v.box(5, 10, 5, 5, 11, 5, "ink", mx=True)
    v.box(6, 10, 4, 7, 10, 4, "red").box(6, 11, 4, 7, 11, 4, "crimson")
    v.face(4, 6, mouth="ink")
    v.box(1, 6, 5, 1, 8, 6, "navy").box(12, 6, 5, 12, 8, 6, "navy")
    v.box(13, 1, 5, 13, 11, 5, "steel").box(13, 12, 5, 13, 12, 5, "red").put(13, 13, 5, "red").put(12, 13, 5, "red")
    v.box(0, 1, 8, 3, 1, 8, "red").box(8, 1, 9, 11, 1, 9, "red").box(0, 1, 6, 0, 1, 8, "red")
    return v

def lucky_die():
    """A die mid-roll in a felt tray, wearing a clover."""
    v = Charm("lucky_die", "Lucky Die", "Common")
    v.use("cloud", "ink", "red", "lime", "green", "forest")
    v.box(2, 1, 2, 11, 1, 9, "forest").box(3, 1, 3, 10, 1, 8, "green")
    v.rbox(3, 2, 2, 10, 9, 9, "white", r=1.6)
    v.box(3, 2, 2, 10, 2, 9, "cloud", only="white")
    v.face(4, 5, mouth="red")
    # pips on the sides and the top
    for y, z in ((3, 4), (3, 7), (8, 4), (8, 7), (5, 5), (6, 6), (5, 6), (6, 5)):
        v.put(10, y, z, "red" if y in (5, 6) else "ink").put(3, y, z, "ink")
    v.box(4, 9, 7, 4, 9, 7, "ink").box(9, 9, 7, 9, 9, 7, "ink")
    # clover
    v.box(7, 10, 5, 7, 11, 5, "forest")
    v.box(5, 12, 5, 6, 13, 6, "green").box(8, 12, 5, 9, 13, 6, "green").box(6, 14, 5, 8, 15, 6, "green").box(6, 11, 5, 8, 12, 6, "green")
    v.box(7, 12, 5, 7, 13, 5, "lime").put(5, 13, 5, "lime").put(9, 13, 5, "lime").put(7, 15, 5, "lime")
    return v

def marble():
    """A glass marble with a galaxy swirl, on a ring of chalk."""
    v = Charm("marble", "Marble", "Common")
    v.use("teal", "sky", "pink", "blush", "orange", "cloud", "ink")
    v.cyl("y", 7, 6, 1, 1, 4.2, "cloud").cyl("y", 7, 6, 1, 1, 3, "orange")
    v.ell(7, 7.6, 6, 5.6, 5.8, 5, "teal")
    x, y, z = np.indices(v.g.shape) + 0.5
    ball = v.g == v.keys["teal"]
    turn = (y - 7.6) * 0.95 + (x - 7) * 0.6 + (z - 6) * 0.55
    v.g[ball & (np.abs(turn) < 1.5)] = v.keys["pink"]
    v.g[ball & (np.abs(turn - 2.2) < 0.75)] = v.keys["white"]
    v.g[ball & (np.abs(turn + 2.4) < 0.9)] = v.keys["sky"]
    v.face(4, 6, mouth="ink", blush=False)
    v.decal(3, 11, 4, 11, "white").paint(3, 10, "white")
    # two small friends
    v.box(1, 1, 2, 2, 2, 3, "orange").put(1, 2, 2, "white")
    v.box(12, 1, 3, 13, 2, 4, "pink").put(12, 2, 3, "white")
    return v

def spare_key():
    """A brass key with a fob, whose ring is a face."""
    v = Charm("spare_key", "Spare Key", "Common")
    v.use("amber", "ink", "red", "cream", "copper", "yellow")
    v.box(5, 1, 4, 8, 1, 7, "copper")
    v.box(6, 2, 5, 7, 8, 6, "gold").box(6, 2, 5, 6, 8, 6, "amber")
    v.box(8, 2, 5, 10, 3, 6, "gold").box(8, 5, 5, 9, 5, 6, "gold").box(10, 4, 5, 10, 4, 6, "amber").put(8, 7, 5, "gold")
    v.box(5, 8, 4, 8, 8, 7, "amber")
    v.rbox(2, 9, 4, 11, 15, 7, "gold", r=2.4).rbox(3, 10, 4, 10, 14, 4, "yellow", r=1.2)
    v.face(4, 11, mouth="ink")
    # the fob on its string
    v.box(1, 10, 5, 1, 12, 5, "red").box(1, 8, 5, 1, 9, 5, "red").box(0, 3, 4, 3, 7, 5, "red").box(0, 3, 4, 3, 3, 5, "red")
    v.box(1, 4, 4, 2, 6, 4, "cream").put(1, 5, 4, "ink")
    return v

# ---- Uncommon: Snack Bar -------------------------------------------------------------------
def cherry_pair():
    """Two cherries, best friends."""
    v = Charm("cherry_pair", "Cherry Pair", "Uncommon")
    v.use("red", "crimson", "green", "lime", "forest", "ink", "blush", "pink")
    v.ell(3.8, 4, 6, 3.6, 3.4, 3.5, "red", clip=(1, 7)).ell(10.2, 5, 6, 3.6, 3.4, 3.5, "crimson", clip=(1, 8))
    v.box(9, 1, 5, 11, 1, 7, "crimson")
    for x, y in ((1, 3), (4, 3), (8, 4), (11, 4)):
        v.decal(x, y, x + 1, y + 1, "ink").paint(x, y + 1, "white")
    v.dots("blush", (1, 2), (6, 3)).dots("pink", (8, 3), (12, 3))
    v.dots("white", (2, 6), (9, 7))
    for i, (x, y) in enumerate(((4, 7), (4, 8), (4, 9), (5, 10), (5, 11), (6, 12), (6, 13))):
        v.box(x, y, 5, x, y, 6, "forest")
    for x, y in ((10, 8), (10, 9), (9, 10), (9, 11), (8, 12), (7, 13)):
        v.box(x, y, 5, x, y, 6, "forest")
    v.box(6, 14, 5, 7, 14, 6, "forest")
    v.box(8, 14, 5, 11, 14, 7, "green").box(9, 15, 5, 12, 15, 7, "lime").box(9, 13, 5, 11, 13, 6, "green").box(8, 14, 6, 11, 14, 6, "lime")
    return v

def pizza_slice():
    """A slice with a crust for hair, dripping cheese."""
    v = Charm("pizza_slice", "Pizza Slice", "Uncommon")
    v.use("tan", "brown", "yellow", "amber", "red", "crimson", "green", "ink", "cream")
    v.box(4, 1, 4, 5, 1, 6, "red", mx=True)
    v.box(5, 2, 5, 5, 2, 6, "brown", mx=True)
    for y in range(2, 13):
        half = (y - 1) * 0.5 + 0.5
        a, b = max(1, round(7 - half)), min(12, round(6 + half))
        v.box(a, y, 6, b, y, 7, "tan").box(a, y, 4, b, y, 5, "yellow")
    v.box(1, 13, 3, 12, 14, 8, "tan").box(2, 15, 4, 11, 15, 7, "tan").box(1, 13, 3, 12, 13, 3, "brown", only="tan")
    v.dots("cream", (3, 14), (4, 14), (9, 14)).box(5, 15, 5, 6, 15, 5, "cream")
    v.box(3, 10, 3, 4, 11, 3, "red").put(3, 10, 3, "crimson").box(9, 10, 3, 10, 11, 3, "red").put(10, 10, 3, "crimson")
    v.box(6, 11, 3, 7, 12, 3, "red").put(8, 11, 3, "green").put(5, 12, 3, "green")
    v.face(4, 7, mouth="crimson", blush=False)
    v.box(3, 5, 4, 3, 7, 4, "amber").box(10, 6, 4, 10, 7, 4, "amber").put(9, 4, 4, "amber")
    return v

def popcorn_tub():
    """A striped tub, brim full and grinning."""
    v = Charm("popcorn_tub", "Popcorn Tub", "Uncommon")
    v.use("red", "cream", "yellow", "amber", "ink")
    for y in range(1, 10):
        i = 0 if y > 5 else 1
        for x in range(2 + i, 12 - i):
            v.box(x, y, 2 + i, x, y, 9 - i, "red" if (x // 2) % 2 else "white")
    v.box(1, 9, 1, 12, 9, 10, "cream").box(2, 9, 2, 11, 9, 9, "cream")
    for cx, cy, cz, c in ((3, 10.5, 4, "cream"), (6.5, 11, 3.5, "white"), (10.5, 10.6, 4, "cream"), (4, 11, 7.5, "yellow"), (8, 12, 6, "cream"),
                          (11, 11, 7.5, "white"), (5.5, 13, 5.5, "yellow"), (9.4, 13, 4.6, "white"), (7.2, 14, 6.5, "cream")):
        v.ell(cx, cy, cz, 1.9, 1.7, 1.9, c)
    v.put(6, 12, 2, "amber").put(9, 14, 4, "amber").put(3, 12, 4, "amber").put(11, 12, 4, "amber")
    v.box(3, 3, 3, 10, 7, 3, "cream").box(3, 6, 2, 10, 8, 2, "cream")
    v.face(4, 5, mouth="red")
    v.put(1, 1, 2, "cream").put(13, 1, 4, "yellow").put(12, 1, 2, "white")
    return v

def fizz_cup():
    """A soda with a bendy straw and bubbles on top."""
    v = Charm("fizz_cup", "Fizz Cup", "Uncommon")
    v.use("sky", "blue", "pink", "cloud", "red", "ink", "neoncyan", "yellow")
    v.cyl("y", 7, 6, 1, 3, 3.3, "blue").cyl("y", 7, 6, 4, 7, 3.9, "sky").cyl("y", 7, 6, 8, 10, 4.4, "sky")
    v.cyl("y", 7, 6, 4, 4, 3.9, "white")
    v.cyl("y", 7, 6, 11, 11, 5, "cloud").cyl("y", 7, 6, 12, 12, 3.8, "white")
    v.box(8, 12, 6, 9, 13, 7, "red").box(8, 14, 6, 9, 14, 7, "white").box(8, 15, 6, 12, 15, 7, "red").box(10, 15, 6, 10, 15, 7, "white")
    v.face(4, 6, mouth="pink")
    v.dots("pink", (6, 2), (7, 2), (8, 3), (5, 3))
    v.put(4, 13, 5, "neoncyan").put(5, 14, 4, "neoncyan").put(3, 15, 6, "neoncyan")
    v.box(11, 1, 2, 12, 2, 3, "sky").box(1, 1, 3, 2, 2, 4, "white")
    return v

# ---- Rare: Arcade Bits ---------------------------------------------------------------------
def joystick():
    """A stick on its control deck, smiling, with lit buttons."""
    v = Charm("joystick", "Joystick", "Rare")
    v.use("navy", "blue", "red", "crimson", "steel", "ink", "neonyellow", "neonpink", "neoncyan", "purple")
    v.rbox(1, 1, 1, 12, 4, 10, "navy", r=1.3).box(1, 1, 1, 12, 1, 10, "purple", only="navy")
    v.box(2, 5, 2, 11, 5, 9, "blue").box(5, 5, 4, 8, 5, 7, "ink")
    v.box(2, 5, 2, 3, 6, 3, "neonyellow").box(10, 5, 2, 11, 6, 3, "neonpink").box(10, 5, 7, 11, 6, 8, "neoncyan")
    v.decal(3, 3, 10, 3, "neoncyan").decal(5, 2, 8, 2, "neonpink")
    v.box(6, 6, 5, 7, 9, 6, "steel")
    v.ell(7, 12, 6, 4, 3.9, 3.9, "red").ell(7, 9.6, 6, 3, 1.4, 3, "crimson", only="red")
    v.face(4, 11, mouth="ink", blush=False)
    v.dots("white", (4, 14), (5, 14))
    return v

def prize_token():
    """A fat gold token, standing on its winnings."""
    v = Charm("prize_token", "Prize Token", "Rare")
    v.use("amber", "yellow", "ink", "orange", "neonyellow", "copper")
    v.cyl("y", 3.5, 6, 1, 1, 2.4, "amber").cyl("y", 3.5, 6, 2, 2, 2.4, "yellow").cyl("y", 10.5, 6, 1, 1, 2.4, "amber")
    v.box(5, 1, 4, 8, 2, 7, "copper")
    v.cyl("z", 7, 9, 4, 7, 6, "gold").cyl("z", 7, 9, 3, 3, 6, "amber").cyl("z", 7, 9, 3, 3, 4.8, None)
    v.cyl("z", 7, 9, 4, 4, 4.8, "yellow").cyl("z", 7, 9, 7, 7, 4.8, "amber").cyl("z", 7, 9, 8, 8, 6, "amber")
    v.box(6, 5, 8, 7, 13, 8, "yellow")
    # a star for a crown, and the face
    v.box(6, 13, 4, 7, 13, 4, "neonyellow").box(5, 12, 4, 8, 12, 4, "neonyellow")
    v.face(4, 8, mouth="orange")
    v.put(1, 14, 4, "neonyellow").put(12, 4, 3, "neonyellow").put(13, 13, 4, "neonyellow")
    return v

def tiny_cabinet():
    """An arcade machine no taller than a thumb, playing itself."""
    v = Charm("tiny_cabinet", "Tiny Cabinet", "Rare")
    v.use("purple", "lilac", "ink", "neonpink", "neoncyan", "neonyellow", "red", "steel", "navy")
    v.box(3, 1, 3, 10, 14, 9, "purple").box(2, 1, 3, 2, 15, 9, "navy", mx=True).box(3, 15, 3, 10, 15, 9, "navy")
    v.box(2, 1, 2, 11, 5, 2, "purple").box(2, 12, 2, 11, 14, 2, "neonpink").box(3, 13, 1, 10, 13, 1, "neonyellow")
    v.box(3, 7, 3, 10, 11, 3, "ink")
    v.decal(4, 9, 4, 10, "neoncyan", mx=True).decal(6, 8, 7, 8, "neonpink")
    v.box(2, 6, 1, 11, 6, 3, "lilac").box(4, 7, 1, 4, 8, 1, "steel").put(4, 9, 1, "red")
    v.put(7, 7, 1, "neonyellow").put(9, 7, 1, "neoncyan")
    v.box(5, 3, 2, 8, 4, 2, "ink").put(6, 4, 2, "neonyellow").box(3, 1, 2, 10, 1, 2, "ink")
    for y in (4, 7, 10, 13):
        v.box(2, y, 5, 2, y, 7, "neoncyan", mx=True)
    return v

def headphones():
    """Big cans on a little listening head."""
    v = Charm("headphones", "Headphones", "Rare")
    v.use("pink", "lilac", "purple", "ink", "neonpink", "neoncyan", "cream", "crimson")
    v.box(5, 1, 4, 8, 2, 7, "purple").rbox(3, 3, 3, 10, 11, 9, "cream", r=2.2)
    v.face(4, 6, mouth="crimson")
    v.box(3, 11, 5, 10, 12, 7, "pink").box(2, 13, 5, 11, 13, 7, "pink", ).box(4, 14, 5, 9, 14, 7, "pink").box(3, 12, 4, 10, 13, 4, "pink")
    v.box(1, 9, 5, 2, 12, 7, "pink", mx=True)
    v.rbox(1, 4, 3, 2, 9, 9, "purple", r=1, mx=True).box(0, 5, 4, 0, 8, 8, "lilac", mx=True).box(0, 6, 5, 0, 7, 7, "neonpink", mx=True)
    # a note in the air
    v.box(12, 12, 3, 12, 15, 3, "neoncyan").box(11, 12, 3, 11, 12, 3, "neoncyan").box(13, 14, 3, 13, 15, 3, "neoncyan")
    return v

# ---- Epic: Workshop ------------------------------------------------------------------------
def mini_mallet():
    """A carnival mallet that has just rung the bell."""
    v = Charm("mini_mallet", "Mini Mallet", "Epic")
    v.use("red", "crimson", "tan", "brown", "ink", "neonyellow", "cream")
    v.box(4, 1, 4, 9, 1, 7, "brown").box(6, 2, 5, 7, 8, 6, "tan").box(6, 3, 5, 7, 3, 6, "brown").box(6, 6, 5, 7, 6, 6, "brown")
    v.cyl("x", 11, 6, 2, 11, 4.1, "red").cyl("x", 11, 6, 2, 2, 4.1, "gold", mx=True).cyl("x", 11, 6, 1, 1, 3.4, "cream", mx=True)
    v.cyl("x", 11, 6, 4, 4, 4.1, "crimson", mx=True)
    v.face(4, 10, mouth="ink", blush=False)
    v.box(3, 2, 2, 3, 2, 2, "neonyellow").put(2, 4, 3, "neonyellow").put(11, 3, 2, "neonyellow").put(12, 5, 4, "neonyellow").put(1, 2, 5, "neonyellow")
    return v

def magnet():
    """A horseshoe magnet pulling in bolts."""
    v = Charm("magnet", "Magnet", "Epic")
    v.use("red", "crimson", "steel", "ink", "neoncyan", "gunmetal", "white")
    v.cyl("z", 7, 6.6, 3, 8, 5.7, "red").box(0, 7, 3, 13, 15, 8, None).box(1, 7, 3, 4, 11, 8, "red", mx=True)
    v.box(5, 7, 3, 8, 15, 8, None).box(6, 6, 3, 7, 6, 8, None)
    v.box(1, 12, 3, 4, 14, 8, "steel", mx=True).box(1, 12, 3, 4, 12, 8, "white", mx=True)
    v.box(1, 1, 8, 12, 11, 8, "crimson", only="red")
    v.face(3, 3, mouth="ink", blush=False)
    # sparks between the poles and a bolt on its way in
    v.put(5, 13, 5, "neoncyan").put(6, 14, 6, "neoncyan").put(7, 13, 5, "neoncyan").put(8, 14, 6, "neoncyan")
    v.box(6, 9, 5, 7, 10, 6, "gunmetal").box(6, 11, 5, 7, 11, 5, "steel")
    v.put(2, 15, 5, "gunmetal").box(10, 15, 5, 11, 15, 6, "gunmetal")
    return v

def boom_ball():
    """A round bomb with a lit fuse and a cheeky look."""
    v = Charm("boom_ball", "Boom Ball", "Epic")
    v.use("ink", "slate", "navy", "steel", "tan", "neonyellow", "orange", "red", "blush")
    v.box(3, 1, 4, 5, 1, 7, "orange", mx=True)
    v.ell(7, 6.6, 6, 5.5, 5.4, 5, "navy", clip=(1, 12)).box(5, 11, 4, 8, 12, 7, "steel")
    v.decal(4, 5, 5, 7, "white", mx=True).decal(5, 5, 5, 6, "ink").decal(8, 5, 8, 6, "ink")
    v.decal(4, 8, 5, 8, "slate").decal(8, 8, 9, 8, "slate").decal(5, 3, 8, 3, "red").dots("blush", (3, 4), (10, 4))
    v.decal(3, 9, 3, 9, "slate").decal(4, 10, 5, 10, "slate")
    v.box(7, 13, 5, 7, 13, 6, "tan").box(8, 14, 5, 9, 14, 5, "tan")
    v.box(10, 14, 4, 11, 15, 5, "neonyellow").put(12, 15, 5, "orange").put(12, 13, 4, "orange").put(10, 13, 4, "red").put(9, 15, 4, "red")
    return v

def zap_bolt():
    """A lightning bolt landing on a storm cloud."""
    v = Charm("zap_bolt", "Zap Bolt", "Epic")
    v.use("neonyellow", "yellow", "amber", "cloud", "slate", "ink", "neoncyan")
    v.ell(4, 2, 6, 3, 1.9, 3.2, "slate", clip=(1, 4)).ell(10, 2, 6, 3, 1.9, 3.2, "slate", clip=(1, 4)).ell(7, 2.4, 5.4, 3, 2.2, 3.6, "cloud", clip=(1, 4))
    rows = {15: (8, 11), 14: (7, 10), 13: (6, 10), 12: (5, 9), 11: (4, 9), 10: (3, 10), 9: (3, 11), 8: (4, 10), 7: (6, 9), 6: (6, 8), 5: (5, 7), 4: (5, 6)}
    for y, (a, b) in rows.items():
        v.box(a, y, 4, b, y, 7, "yellow").box(a, y, 4, a, y, 7, "neonyellow").box(b, y, 5, b, y, 7, "amber")
    for x in (4, 8):
        v.decal(x, 9, x + 1, 10, "ink").paint(x, 10, "white")
    v.decal(6, 8, 7, 8, "ink")
    for x, y in ((2, 12), (1, 13), (12, 12), (12, 6), (13, 7), (2, 6)):
        v.put(x, y, 5, "neoncyan")
    return v

# ---- Legendary: Treasure -------------------------------------------------------------------
def tiny_crown():
    """A crown on a velvet cushion."""
    v = Charm("tiny_crown", "Tiny Crown", "Legendary")
    v.use("purple", "lilac", "amber", "yellow", "neonpink", "neoncyan", "crimson", "ink", "red")
    v.rbox(1, 1, 1, 12, 4, 10, "purple", r=1.6).box(1, 2, 1, 12, 2, 10, "lilac", only="purple")
    v.box(1, 1, 1, 2, 2, 2, "gold", mx=True).box(1, 1, 9, 2, 2, 10, "gold", mx=True)
    v.cyl("y", 7, 6, 5, 9, 4.9, "gold").cyl("y", 7, 6, 5, 5, 4.9, "amber").cyl("y", 7, 6, 9, 9, 4.9, "yellow")
    v.cyl("y", 7, 6, 8, 11, 3.7, "crimson").cyl("y", 7, 6, 12, 12, 2.6, "red")
    for x, z in ((2, 5), (11, 5), (6, 1), (6, 9), (3, 2), (9, 2), (3, 8), (9, 8)):
        v.box(x, 10, z, x + (x in (6,)), 12, z + 1, "gold")
    v.box(6, 13, 1, 7, 14, 2, "neonpink").put(2, 13, 5, "neoncyan").put(11, 13, 5, "neoncyan").put(3, 13, 2, "neoncyan").put(10, 13, 2, "neoncyan")
    v.box(9, 10, 2, 10, 12, 3, "gold").box(3, 10, 2, 4, 12, 3, "gold")
    v.face(4, 6, mouth="crimson", blush=False)
    return v

def gem_ring():
    """A ring with a gem far too big for it."""
    v = Charm("gem_ring", "Gem Ring", "Legendary")
    v.use("amber", "yellow", "neoncyan", "sky", "crimson", "teal", "ink", "red")
    v.rbox(2, 1, 2, 11, 2, 9, "crimson", r=1).box(5, 2, 4, 8, 2, 7, "red")
    v.cyl("z", 7, 5.6, 4, 7, 4.2, "gold").cyl("z", 7, 5.6, 4, 7, 2.6, None).box(6, 2, 4, 7, 2, 7, "red")
    v.box(4, 8, 3, 9, 9, 8, "amber").box(3, 9, 4, 3, 11, 5, "gold", mx=True).box(3, 9, 7, 3, 11, 7, "gold", mx=True)
    # the gem: wide at the girdle, narrow below, a flat table on top
    v.box(4, 10, 3, 9, 10, 8, "teal").box(3, 11, 2, 10, 13, 9, "sky").box(4, 14, 3, 9, 14, 8, "neoncyan").box(5, 15, 4, 8, 15, 7, "white")
    for x in (3, 10):
        for z in (2, 9):
            v.box(x, 11, z, x, 13, z, None)
    v.box(2, 12, 4, 2, 12, 7, "teal", mx=True).decal(6, 10, 7, 13, "neoncyan").paint(3, 13, "white")
    v.decal(4, 11, 4, 12, "ink", mx=True).decal(4, 13, 5, 13, "white").decal(6, 10, 7, 10, "ink")
    v.put(1, 14, 4, "white").put(12, 9, 4, "white").put(13, 14, 5, "yellow")
    return v

def trophy():
    """First prize, and it knows it."""
    v = Charm("trophy", "Trophy", "Legendary")
    v.use("amber", "yellow", "choc", "brown", "ink", "neonyellow", "red")
    v.box(3, 1, 3, 10, 3, 8, "choc").box(4, 2, 3, 9, 2, 3, "yellow").box(4, 4, 4, 9, 4, 7, "brown")
    v.box(6, 5, 5, 7, 6, 6, "amber").cyl("y", 7, 6, 7, 7, 2.6, "amber")
    v.cyl("y", 7, 6, 8, 8, 3.4, "gold").cyl("y", 7, 6, 9, 13, 4.1, "gold").cyl("y", 7, 6, 14, 14, 4.7, "yellow").cyl("y", 7, 6, 14, 14, 3.4, "amber")
    v.box(1, 9, 5, 2, 9, 6, "gold", mx=True).box(0, 10, 5, 0, 12, 6, "gold", mx=True).box(1, 13, 5, 2, 13, 6, "gold", mx=True)
    v.face(4, 10, mouth="red")
    # a star rising out of the cup
    v.box(6, 14, 5, 7, 15, 6, "neonyellow").box(5, 15, 5, 8, 15, 6, "neonyellow")
    return v

def star_blade():
    """A short sword standing in its stone."""
    v = Charm("star_blade", "Star Blade", "Legendary")
    v.use("gunmetal", "slate", "steel", "cloud", "amber", "crimson", "neoncyan", "neonyellow", "lime", "ink")
    v.ell(7, 1.6, 6, 5.4, 3.4, 4.6, "slate", clip=(1, 4)).box(3, 1, 3, 5, 2, 4, "gunmetal").box(9, 3, 4, 10, 3, 6, "gunmetal")
    v.box(3, 3, 5, 4, 3, 6, "lime").box(10, 2, 3, 11, 2, 5, "lime")
    v.face(4, 1, blush=False)
    v.box(5, 4, 5, 8, 10, 6, "cloud").box(8, 4, 5, 8, 10, 6, "steel").box(6, 5, 5, 6, 9, 5, "neoncyan")
    v.box(2, 11, 4, 11, 11, 7, "gold").box(1, 10, 5, 2, 12, 6, "gold", mx=True).box(6, 11, 3, 7, 11, 3, "neonyellow")
    v.box(6, 12, 5, 7, 13, 6, "crimson").box(6, 12, 5, 7, 12, 6, "amber")
    v.box(5, 14, 4, 8, 14, 7, "gold").box(6, 15, 5, 7, 15, 6, "neonyellow").box(6, 14, 4, 7, 14, 4, "neonyellow")
    return v

# ---- Mythic: Spell Shelf -------------------------------------------------------------------
def love_potion():
    """A heart shaped flask, in love with everybody."""
    v = Charm("love_potion", "Love Potion", "Mythic")
    v.use("neonpink", "pink", "roseglass", "blush", "tan", "brown", "red", "crimson", "ink", "cream")
    for y, half in enumerate((2, 3, 4, 5, 6, 6, 6, 6), 1):
        v.box(7 - half, y, 4 - (half > 3), 6 + half, y, 7 + (half > 3), "pink")
    v.box(1, 9, 3, 5, 9, 8, "blush", mx=True).box(2, 10, 4, 4, 10, 7, "blush", mx=True)
    v.box(1, 5, 3, 12, 8, 3, "pink").box(1, 7, 3, 1, 8, 3, "neonpink", mx=True)
    v.box(0, 5, 3, 0, 8, 3, None, mx=True).box(0, 5, 8, 0, 8, 8, None, mx=True)
    v.face(4, 5, mouth="crimson", blush=False).dots("neonpink", (3, 4), (10, 4))
    v.dots("white", (2, 8), (3, 9))
    v.box(6, 9, 5, 7, 11, 6, "blush").box(5, 12, 4, 8, 12, 7, "gold").box(6, 13, 5, 7, 14, 6, "tan").box(6, 14, 5, 7, 14, 6, "brown")
    # hearts bubbling off
    for x, y in ((11, 12), (2, 13)):
        v.put(x, y, 5, "neonpink").put(x - 1, y + 1, 5, "neonpink").put(x + 1, y + 1, 5, "neonpink").put(x, y + 1, 5, "neonpink").box(x - 1, y + 2, 5, x - 1, y + 2, 5, "neonpink").put(x + 1, y + 2, 5, "neonpink")
    return v

def glow_shroom():
    """A glowing mushroom with a lantern habit and a small friend."""
    v = Charm("glow_shroom", "Glow Shroom", "Mythic")
    v.use("neonpink", "neonviolet", "purple", "cream", "lime", "forest", "ink", "pink", "neoncyan", "lilac")
    v.cyl("y", 7, 6, 1, 1, 4.6, "forest").box(2, 1, 4, 3, 1, 5, "lime").box(10, 1, 3, 11, 1, 4, "lime")
    v.rbox(4, 1, 3, 9, 8, 8, "cream", r=1.6)
    v.face(4, 4, mouth="pink", blush=False)
    v.cyl("y", 7, 6, 8, 8, 4.6, "lilac").ell(7, 9, 6, 6.6, 6.4, 5.8, "purple", clip=(9, 15)).cyl("y", 7, 6, 9, 9, 5.9, "neonviolet", only="purple")
    for x, y in ((3, 11), (4, 11), (3, 12), (4, 12), (8, 12), (9, 12), (8, 13), (9, 13), (11, 10), (6, 10), (1, 10)):
        v.paint(x, y, "neonpink")
    v.box(5, 14, 6, 6, 14, 7, "neonpink").box(12, 11, 6, 12, 11, 7, "neonpink")
    v.box(12, 1, 4, 12, 2, 4, "cream").box(11, 3, 3, 13, 3, 5, "neoncyan").put(12, 4, 4, "neoncyan")
    return v

def crystal_ball():
    """It sees a win in your future."""
    v = Charm("crystal_ball", "Crystal Ball", "Mythic")
    v.use("amber", "purple", "neonviolet", "lilac", "navy", "ink", "neonyellow", "neoncyan", "neonpink")
    v.box(3, 1, 2, 10, 1, 9, "amber").box(2, 1, 2, 3, 2, 3, "gold", mx=True).box(2, 1, 8, 3, 2, 9, "gold", mx=True).cyl("y", 7, 6, 2, 3, 4, "gold")
    v.box(6, 2, 1, 7, 3, 1, "neonpink")
    v.ell(7, 9, 6, 5.6, 5.8, 5.2, "purple", clip=(3, 14))
    x, y, z = np.indices(v.g.shape) + 0.5
    ball = v.g == v.keys["purple"]
    mist = np.sin(x * 0.9 + z * 0.5) * 1.1 + 6.2
    v.g[ball & (y < mist)] = v.keys["neonviolet"]
    v.g[ball & (y > 12)] = v.keys["lilac"]
    v.face(4, 8, mouth="neonpink", blush=False)
    v.dots("white", (3, 11), (4, 12), (4, 13)).dots("neonyellow", (9, 12), (10, 11), (7, 13)).dots("neoncyan", (2, 7), (11, 9))
    v.put(1, 13, 4, "neonyellow").put(12, 14, 5, "neonyellow").put(13, 5, 4, "neoncyan")
    return v

def moon_wand():
    """A sleepy moon on a ribboned wand."""
    v = Charm("moon_wand", "Moon Wand", "Mythic")
    v.use("yellow", "neonyellow", "amber", "purple", "lilac", "pink", "ink", "neonviolet", "blush", "cloud")
    v.ell(7, 1, 6, 4.4, 1.9, 3.8, "cloud", clip=(1, 2))
    v.box(6, 2, 5, 7, 6, 6, "purple").box(6, 4, 5, 7, 4, 6, "gold")
    v.box(3, 5, 5, 5, 7, 5, "pink", mx=True).box(6, 6, 4, 7, 6, 4, "neonviolet").put(4, 6, 5, "blush", mx=True).box(4, 3, 5, 4, 4, 5, "pink", mx=True)
    # the crescent, open to the right
    v.cyl("z", 6.6, 11, 4, 7, 4.8, "yellow").cyl("z", 9.6, 12, 4, 7, 3.2, None).cyl("z", 6.6, 11, 7, 7, 4.8, "amber", only="yellow")
    v.decal(3, 11, 5, 11, "ink").paint(3, 12, "ink").dots("blush", (3, 9), (4, 9)).dots("ink", (5, 9))
    v.box(9, 12, 5, 11, 12, 5, "neonyellow").box(10, 11, 5, 10, 13, 5, "neonyellow")
    v.put(1, 14, 5, "neonviolet").put(12, 8, 5, "neonviolet").put(12, 15, 5, "white").put(1, 7, 5, "white")
    return v

# ---- Divine: Sky Box -----------------------------------------------------------------------
def wish_star():
    """The star you wished on, riding its own trail."""
    v = Charm("wish_star", "Wish Star", "Divine")
    v.use("neonyellow", "yellow", "amber", "ink", "neoncyan", "sky", "neonpink", "orange")
    v.box(3, 1, 7, 10, 1, 9, "sky").box(4, 2, 8, 9, 2, 9, "neoncyan").box(5, 3, 7, 8, 3, 8, "white")
    rows = {15: (6, 7), 14: (6, 7), 13: (5, 8), 12: (5, 8), 11: (0, 13), 10: (1, 12), 9: (2, 11), 8: (3, 10), 7: (3, 10), 6: (2, 11), 5: (2, 11), 4: (1, 12)}
    for y, (a, b) in rows.items():
        v.box(a, y, 4, b, y, 7, "yellow").put(a, y, 4, "neonyellow").put(b, y, 4, "neonyellow")
    v.box(6, 4, 4, 7, 4, 7, None).box(5, 4, 4, 8, 4, 7, None).put(4, 4, 4, "neonyellow", mx=True)
    v.box(2, 7, 3, 11, 10, 3, None).box(4, 7, 3, 9, 11, 3, "yellow").box(5, 6, 3, 8, 12, 3, "yellow")
    v.box(0, 4, 7, 13, 15, 7, "amber", only="yellow")
    v.face(4, 8, mouth="orange")
    v.put(1, 14, 5, "neoncyan").put(12, 14, 6, "neonpink").put(13, 7, 5, "neoncyan").put(0, 7, 5, "neonpink")
    return v

def ring_planet():
    """A planet with a glowing ring and a moon that follows it."""
    v = Charm("ring_planet", "Ring Planet", "Divine")
    v.use("orange", "amber", "cream", "neoncyan", "sky", "ink", "red", "cloud", "neonpink", "peach")
    v.cyl("y", 7, 6, 1, 1, 2.6, "gold").box(6, 2, 5, 7, 3, 6, "gold")
    v.ell(7, 8.6, 6, 4.9, 4.9, 4.4, "orange")
    v.box(0, 11, 0, 13, 11, 11, "peach", only="orange").box(0, 5, 0, 13, 5, 11, "amber", only="orange").box(0, 12, 0, 13, 13, 11, "amber", only="orange")
    x, y, z = np.indices(v.g.shape) + 0.5
    far = ((x - 7) / 6.9) ** 2 + ((z - 6) / 5.9) ** 2
    level = 7 + (x - 7) * 0.3
    ring = (far <= 1) & (far > 0.6) & (np.abs(y - level) <= 0.65)
    v.g[ring] = v.keys["neoncyan"]
    v.g[ring & (far > 0.86)] = v.keys["sky"]
    v.face(4, 8, mouth="red", blush=False)
    v.box(1, 12, 4, 2, 13, 5, "cloud").put(1, 13, 4, "white")
    v.put(12, 13, 5, "neonpink").put(12, 3, 3, "neonpink").put(4, 15, 6, "neoncyan")
    return v

def pocket_rocket():
    """Lift off, with a porthole for a grin."""
    v = Charm("pocket_rocket", "Pocket Rocket", "Divine")
    v.use("cloud", "red", "crimson", "neoncyan", "navy", "steel", "neonyellow", "orange", "ink", "sky", "neonpink")
    for cx, cz in ((3.4, 4), (10.6, 4), (4, 8.6), (10, 8.6), (7, 3)):
        v.ell(cx, 1.4, cz, 2.3, 1.8, 2.2, "cloud", clip=(1, 3))
    v.box(6, 1, 5, 7, 3, 6, "neonyellow").box(5, 3, 4, 8, 3, 7, "orange").cyl("y", 7, 6, 4, 4, 2.7, "steel")
    v.cyl("y", 7, 6, 5, 11, 3.8, "white").cyl("y", 7, 6, 5, 5, 3.8, "gold").cyl("y", 7, 6, 11, 11, 3.8, "red")
    v.cyl("y", 7, 6, 12, 13, 2.9, "red").cyl("y", 7, 6, 14, 14, 1.8, "red").box(6, 15, 5, 7, 15, 6, "neonyellow")
    v.box(1, 4, 5, 2, 7, 6, "red", mx=True).box(1, 3, 5, 1, 4, 6, "crimson", mx=True).box(6, 4, 10, 7, 7, 10, "red").box(3, 6, 5, 3, 8, 6, "red", mx=True)
    v.decal(4, 7, 9, 10, "navy").decal(5, 8, 5, 9, "neoncyan", mx=True).decal(6, 7, 7, 7, "neonpink")
    v.put(12, 13, 4, "neoncyan").put(1, 11, 4, "neonyellow").put(13, 10, 6, "neonyellow")
    return v

def halo_cloud():
    """A small cloud on its best behaviour."""
    v = Charm("halo_cloud", "Halo Cloud", "Divine")
    v.use("cloud", "sky", "neonyellow", "ink", "pink", "neoncyan", "lilac", "blush")
    # three drops of gold rain hold it up
    v.box(6, 1, 5, 7, 2, 6, "neoncyan").box(3, 1, 5, 3, 2, 5, "gold", mx=True).box(6, 3, 5, 7, 3, 6, "sky")
    v.rbox(1, 4, 3, 12, 8, 9, "white", r=2).ell(4, 8, 6, 2.9, 2.9, 3, "white").ell(8.4, 9, 6, 3.9, 3.6, 3.7, "white")
    v.box(0, 4, 0, 13, 4, 11, "sky", only="white").box(0, 5, 0, 13, 5, 11, "cloud", only="white")
    v.face(4, 6, mouth="pink")
    v.cyl("y", 7.5, 6, 14, 14, 3.9, "neonyellow").cyl("y", 7.5, 6, 14, 14, 2.6, None)
    # little wings
    v.box(0, 7, 6, 0, 10, 7, "lilac", mx=True).box(1, 8, 7, 1, 9, 7, "lilac").box(13, 9, 6, 13, 11, 7, "lilac")
    v.put(1, 13, 4, "neoncyan").put(12, 13, 7, "neoncyan")
    return v

ALL = [lost_button, lucky_die, marble, spare_key, cherry_pair, pizza_slice, popcorn_tub, fizz_cup, joystick, prize_token, tiny_cabinet, headphones,
       mini_mallet, magnet, boom_ball, zap_bolt, tiny_crown, gem_ring, trophy, star_blade, love_potion, glow_shroom, crystal_ball, moon_wand,
       wish_star, ring_planet, pocket_rocket, halo_cloud]

def main():
    out = []
    for make in ALL:
        v = make()
        assert v.id == make.__name__
        boxes, flat = v.boxes(), v.boxes(flat=True)
        print(f"{v.id:14} {int((v.g > 0).sum()):5} voxels {len(boxes):4} boxes {len(flat):4} as a shape")
        assert len(boxes) <= MOST, f"{v.id}: {len(boxes)} boxes, at most {MOST}"
        palette = [p["color"] + ([1] if p["kind"] == "Neon" else []) for p in v.palette]
        used = sorted({b[6] for b in boxes})
        out.append(f'"{v.id}":' + json.dumps({"palette": [palette[i - 1] for i in used], "boxes": [b[:6] + [used.index(b[6]) + 1] for b in boxes],
                                             "shape": [b[:6] for b in flat]}, separators=(",", ":")))
    path = Path(__file__).resolve().parents[2] / "src/shared/CharmModels.json"
    path.write_text("{\n" + ",\n".join(out) + "\n}\n")
    print(path.stat().st_size // 1024, "KB")

if __name__ == "__main__":
    main()
