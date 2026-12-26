"""Voxel sculpting, block merging and export for the toy format (see TOY-FORMAT.md).
Axes match Roblox: x right, y up, front of the toy faces -Z. Coordinates are inclusive voxels."""
import json, itertools
import numpy as np

KINDS = ["Trim", "Rubber", "Glass", "Plastic", "Metal", "Gem", "Neon"]
MAX_EDGE = 4

# ---- Toybox Chunk design language (docs/reference/toy-style.md) ----
# name: (hex, kind). Use these names; add a new one only when nothing here works.
PALETTE = {
    "red": ("EF4358", "Plastic"), "crimson": ("B82D4A", "Plastic"), "orange": ("FF8A33", "Plastic"),
    "amber": ("F7AE1B", "Plastic"), "yellow": ("FFD23F", "Plastic"), "lime": ("9BDB4D", "Plastic"),
    "green": ("4CB44C", "Plastic"), "forest": ("2F7D4C", "Plastic"), "mint": ("5FD3A6", "Plastic"),
    "teal": ("1FA7A0", "Plastic"), "sky": ("5CC8F5", "Plastic"), "blue": ("3D7DF0", "Plastic"),
    "navy": ("2C3A78", "Plastic"), "purple": ("7B4BE0", "Plastic"), "lilac": ("B79CFF", "Plastic"),
    "pink": ("FF5FA2", "Plastic"), "blush": ("FF9DB8", "Trim"), "peach": ("FFC79A", "Plastic"),
    "cream": ("FFEFC9", "Plastic"), "white": ("FFFFFF", "Plastic"), "cloud": ("E4E9F7", "Plastic"),
    "tan": ("D9A066", "Plastic"), "brown": ("8C5A3B", "Plastic"), "choc": ("5A3A31", "Plastic"),
    "slate": ("596293", "Plastic"), "dusk": ("3B4266", "Plastic"), "ink": ("232433", "Rubber"),
    "tire": ("2E3040", "Rubber"), "steel": ("AEB9C7", "Metal"), "gunmetal": ("6B7388", "Metal"),
    "gold": ("FFC23A", "Metal"), "copper": ("D9824B", "Metal"),
    "glass": ("9BE3FF", "Glass"), "amberglass": ("FFD97A", "Glass"), "roseglass": ("FFA8D8", "Glass"),
    "neoncyan": ("35F2D0", "Neon"), "neonpink": ("FF4FB0", "Neon"), "neonyellow": ("FFF04D", "Neon"), "neonviolet": ("B45CFF", "Neon"),
    # added for the end-game toys (art/source/fine.py): shades to pair with the ones above, and softer glows
    "rose": ("E8788F", "Plastic"), "wine": ("7A2145", "Plastic"), "plum": ("5B2A86", "Plastic"), "ivory": ("FFF8E7", "Plastic"),
    "sage": ("A9C99A", "Plastic"), "honey": ("FFDC8A", "Plastic"), "rust": ("C4562B", "Plastic"), "cocoa": ("6E4630", "Plastic"),
    "aqua": ("7FE6E0", "Plastic"), "azure": ("2E9BE6", "Plastic"), "cobalt": ("2549B8", "Plastic"), "midnight": ("1B2150", "Plastic"),
    "void": ("141320", "Rubber"), "ash": ("4A4C5E", "Plastic"), "silver": ("D5DCE8", "Metal"), "bronze": ("A8662F", "Metal"),
    "neonorange": ("FF8A1F", "Neon"), "neonblue": ("4AA8FF", "Neon"), "neonwhite": ("FFF6DC", "Neon"), "neonmint": ("8CFFC8", "Neon"),
    "neonred": ("FF4A4A", "Neon"), "neonlilac": ("D9B0FF", "Neon"), "neonrose": ("FFA6C9", "Neon"),
    # added for Astral, Primal and Abyssal (art/source/realms.py)
    "indigo": ("3B2F96", "Plastic"), "peri": ("8E9BFF", "Plastic"), "starlight": ("FFF1B0", "Plastic"), "coral": ("FF7466", "Plastic"),
    "jade": ("22B07D", "Plastic"), "pine": ("146B57", "Plastic"), "moss": ("7FA63C", "Plastic"), "sand": ("EBCB8B", "Plastic"),
    "basalt": ("37303A", "Rubber"), "ember": ("FF5A2B", "Plastic"), "lagoon": ("0F7C93", "Plastic"), "abyss": ("0C3247", "Plastic"),
    # the Core: exactly one gem colour per toy
    "gempink": ("FF3D81", "Gem"), "gemblue": ("4F8BFF", "Gem"), "gemgreen": ("37D67A", "Gem"),
    "gemgold": ("FFB020", "Gem"), "gemviolet": ("C04DFF", "Gem"), "gemaqua": ("38F0C0", "Gem"),
}

RARITY_COLOR = {"Common": "BEC4CC", "Uncommon": "60C878", "Rare": "5096FF", "Epic": "B464F0",
                "Legendary": "FFB428", "Mythic": "FF55C8", "Divine": "55F0FF",
                "Astral": "FFE88C", "Primal": "FF4630", "Abyssal": "00D6B2", "Eternal": "FF80A8",
                "Paradox": "E8E6FA", "Infinite": "AA78FF", "Cosmic": "7FA8FF", "Singularity": "FF9618"}
# past Divine: the Divine's limits, and a plinth that glows
BEYOND = ["Astral", "Primal", "Abyssal", "Eternal", "Paradox", "Infinite", "Cosmic", "Singularity"]

# largest grid, most voxels, most blocks (parts) per rarity. Every toy needs at least MIN_VOXELS.
LIMITS = {
    "Common": ((16, 18, 16), 1200, 240), "Uncommon": ((16, 18, 16), 1700, 300), "Rare": ((18, 20, 18), 2200, 400),
    "Epic": ((18, 20, 18), 2400, 420), "Legendary": ((20, 22, 20), 2600, 450), "Mythic": ((20, 22, 20), 3000, 500),
    "Divine": ((22, 24, 22), 3400, 550),
}
# everything past Divine is built from finer voxels: the same size in the world (Config.voxel), far more detail
FINE = BEYOND
LIMITS.update({name: ((30, 32, 27), 9000, 900) for name in FINE})
MIN_VOXELS = 200

class Vox:
    def __init__(self, id, name, rarity, w, h, d, category="toy"):
        self.id, self.name, self.rarity, self.category = id, name, rarity, category
        self.g = np.zeros((w, h, d), np.int16)
        self.palette, self.keys = [], {}
        self.inner = set()   # palette indices whose hidden voxels keep their colour

    def col(self, key, hexrgb, kind="Plastic"):
        assert kind in KINDS
        rgb = [int(hexrgb[i:i + 2], 16) for i in (0, 2, 4)]
        self.palette.append({"color": rgb, "kind": kind})
        self.keys[key] = len(self.palette)
        return self

    def _set(self, mask, c, only=None):
        v = self.keys[c] if c else 0
        if only is not None:
            mask = mask & (self.g == (self.keys[only] if only else 0))
        self.g[mask] = v

    def box(self, x0, y0, z0, x1, y1, z1, c, mx=False, only=None):
        m = np.zeros(self.g.shape, bool)
        m[max(x0, 0):x1 + 1, max(y0, 0):y1 + 1, max(z0, 0):z1 + 1] = True
        self._set(m | m[::-1] if mx else m, c, only)
        return self

    def ell(self, cx, cy, cz, rx, ry, rz, c, mx=False, only=None, clip=None):
        """Ellipsoid. Centres are in voxel-corner space, so 6.0 is the seam between cells 5 and 6."""
        x, y, z = np.indices(self.g.shape) + 0.5
        m = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + ((z - cz) / rz) ** 2 <= 1.0
        if clip:
            m &= (y >= clip[0]) & (y < clip[1] + 1)
        self._set(m | m[::-1] if mx else m, c, only)
        return self

    def cyl(self, axis, a, b, lo, hi, r, c, mx=False, only=None):
        """Cylinder along axis 'x','y' or 'z'. (a,b) = centre in the other two axes, in x,y,z order."""
        p = np.indices(self.g.shape) + 0.5
        i = "xyz".index(axis)
        o = [k for k in range(3) if k != i]
        m = (p[o[0]] - a) ** 2 + (p[o[1]] - b) ** 2 <= r * r
        m &= (p[i] >= lo) & (p[i] <= hi + 1)
        self._set(m | m[::-1] if mx else m, c, only)
        return self

    # ---- design language helpers ----
    def use(self, *names):
        """Adds named PALETTE colours."""
        for n in names:
            if n not in self.keys:
                self.col(n, *PALETTE[n])
        return self

    def put(self, x, y, z, c, mx=False):
        return self.box(x, y, z, x, y, z, c, mx=mx)

    def rbox(self, x0, y0, z0, x1, y1, z1, c, r=1.5, mx=False, only=None):
        """Box with rounded edges and corners: the default body shape."""
        p = np.indices(self.g.shape) + 0.5
        d2 = 0
        for i, (a, b) in enumerate(((x0, x1), (y0, y1), (z0, z1))):
            rr = min(r, (b + 1 - a) / 2)
            d2 = d2 + np.maximum(np.maximum(a + rr - p[i], p[i] - (b + 1 - rr)), 0) ** 2
        m = np.ones(self.g.shape, bool)
        for i, (a, b) in enumerate(((x0, x1), (y0, y1), (z0, z1))):
            m &= (p[i] >= a) & (p[i] <= b + 1)
        m &= d2 <= (r * r) * 1.05
        self._set(m | m[::-1] if mx else m, c, only)
        return self

    def paint(self, x, y, c, mx=False):
        """Recolours the front-most voxel of column (x, y). Faces and decals are painted, never stuck on."""
        xs = {x, self.g.shape[0] - 1 - x} if mx else {x}
        for i in xs:
            zs = np.flatnonzero(self.g[i, y])
            assert len(zs), f"{self.id}: nothing to paint at x={i} y={y}"
            self.g[i, y, zs[0]] = self.keys[c]
        return self

    def decal(self, x0, y0, x1, y1, c, mx=False):
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                self.paint(x, y, c, mx)
        return self

    def face(self, x, y, mouth=None, blush=True):
        """The shared face. x = left column of the left eye (the right eye is mirrored), y = bottom row
        of the eyes. Eyes are 2 wide x 3 tall with one white glint; cheeks sit just below and outside."""
        self.use("ink", "white")
        self.decal(x, y, x + 1, y + 2, "ink", mx=True)
        self.paint(x, y + 2, "white")
        self.paint(self.g.shape[0] - 2 - x, y + 2, "white")
        if blush and x >= 1 and y >= 1:
            self.use("blush")
            self.decal(x - 1, y - 1, x, y - 1, "blush", mx=True)
        if mouth:
            self.use(mouth)
            c = self.g.shape[0] // 2
            self.decal(c - 1, y - 1, c - 1 + (self.g.shape[0] % 2 == 0), y - 1, mouth)
        return self

    def plinth(self, x0=0, z0=0, x1=None, z1=None):
        """The collector base every toy stands on (y=0): dark, rounded, rimmed in the rarity colour.
        Build the toy from y=1 up."""
        x1 = self.g.shape[0] - 1 if x1 is None else x1
        z1 = self.g.shape[2] - 1 if z1 is None else z1
        self.use("dusk")
        self.col("rim", RARITY_COLOR[self.rarity], "Neon" if self.rarity in ("Legendary", "Mythic", "Divine", *BEYOND) else "Trim")
        for x in range(x0, x1 + 1):
            for z in range(z0, z1 + 1):
                ex, ez = x in (x0, x1), z in (z0, z1)
                if not (ex and ez):
                    self.g[x, 0, z] = self.keys["rim" if ex or ez else "dusk"]
        return self

    def hidden(self):
        """Solid voxels nobody can see until the toy is broken."""
        glass = [i + 1 for i, p in enumerate(self.palette) if p["kind"] == "Glass"]
        s = np.pad((self.g > 0) & ~np.isin(self.g, glass), 1)
        return s[1:-1, 1:-1, 1:-1] & s[2:, 1:-1, 1:-1] & s[:-2, 1:-1, 1:-1] & s[1:-1, 2:, 1:-1] \
            & s[1:-1, :-2, 1:-1] & s[1:-1, 1:-1, 2:] & s[1:-1, 1:-1, :-2]

    def filling(self, *names, band=3):
        """Call last. Hidden voxels become horizontal layers of these colours, the surprise inside."""
        self.use(*names)
        gem = [i + 1 for i, p in enumerate(self.palette) if p["kind"] == "Gem"]
        m = self.hidden() & ~np.isin(self.g, gem)
        y = np.indices(self.g.shape)[1]
        for i, n in enumerate(names):
            self.g[m & ((y // band) % len(names) == i)] = self.keys[n]
            self.inner.add(self.keys[n])
        return self

    def biggest_drop(self, share=1 / 40, samples=250):
        """Largest share of the toy that falls from a single hit, using the game's rules
        (nearest voxels are removed; anything cut off from the ground and the Core drops)."""
        gem = [i + 1 for i, p in enumerate(self.palette) if p["kind"] == "Gem"]
        solid = self.g > 0
        core = np.isin(self.g, gem)
        cells = np.argwhere(solid & ~core)
        surface = np.argwhere(solid & ~self.hidden() & ~core)
        total, best = solid.sum(), 0
        for p in surface[::max(1, len(surface) // samples)]:
            left = solid.copy()
            order = np.argsort(((cells - p) ** 2).sum(1), kind="stable")[:max(1, int(total * share))]
            left[tuple(cells[order].T)] = False
            seen = left & core
            seen[:, 0, :] |= left[:, 0, :]
            while True:
                n = seen.copy()
                for ax in range(3):
                    a, b = np.moveaxis(seen, ax, 0), np.moveaxis(n, ax, 0)
                    b[1:] |= a[:-1]
                    b[:-1] |= a[1:]
                n &= left
                if (n == seen).all():
                    break
                seen = n
            best = max(best, int(left.sum() - seen.sum()))
        return best / total

    # ---- merge ----
    def merge(self, max_edge=MAX_EDGE):
        g = self.g
        gem = {i + 1 for i, p in enumerate(self.palette) if p["kind"] == "Gem"}
        glass = {i + 1 for i, p in enumerate(self.palette) if p["kind"] == "Glass"}
        solid = (g > 0) & ~np.isin(g, list(glass))
        s = np.pad(solid, 1)
        hidden = s[2:, 1:-1, 1:-1] & s[:-2, 1:-1, 1:-1] & s[1:-1, 2:, 1:-1] & s[1:-1, :-2, 1:-1] & s[1:-1, 1:-1, 2:] & s[1:-1, 1:-1, :-2]
        wild = hidden & ~np.isin(g, list(gem | glass | self.inner))   # never seen until it breaks: any colour will do
        free = g > 0
        out = []
        sizes = sorted(itertools.product(range(1, max_edge + 1), repeat=3), key=lambda t: (-t[0] * t[1] * t[2], max(t)))
        order = np.argsort([-(g == c + 1).sum() for c in range(len(self.palette))]) + 1
        for w, h, d in sizes:
            if any(a > b for a, b in zip((w, h, d), g.shape)):
                continue
            for c in order:
                c = int(c)
                own = free & (g == c) & (~wild)
                ok = own | (free & wild & (c not in gem | glass))
                win = np.lib.stride_tricks.sliding_window_view(ok, (w, h, d)).all(axis=(3, 4, 5))
                for x, y, z in np.argwhere(win):
                    sl = (slice(x, x + w), slice(y, y + h), slice(z, z + d))
                    if free[sl].all() and own[sl].any():
                        free[sl] = False; own[sl] = False
                        out.append([int(x), int(y), int(z), w, h, d, c])
        for w, h, d in sizes:                             # leftover hidden cells
            if not free.any(): break
            if any(a > b for a, b in zip((w, h, d), g.shape)): continue
            win = np.lib.stride_tricks.sliding_window_view(free, (w, h, d)).all(axis=(3, 4, 5))
            for x, y, z in np.argwhere(win):
                sl = (slice(x, x + w), slice(y, y + h), slice(z, z + d))
                if free[sl].all():
                    free[sl] = False
                    out.append([int(x), int(y), int(z), w, h, d, int(g[x, y, z])])
        out.sort(key=lambda b: (b[1], b[2], b[0]))
        return out

    def data(self, max_edge=MAX_EDGE):
        blocks = self.merge(max_edge)
        own = np.zeros(self.g.shape, int)
        for i, (x, y, z, w, h, d, c) in enumerate(blocks, 1):
            sl = (slice(x, x + w), slice(y, y + h), slice(z, z + d))
            assert (own[sl] == 0).all(), "overlap"
            own[sl] = i
        assert ((own > 0) == (self.g > 0)).all(), "coverage"
        links = set()
        for ax in range(3):
            a = np.moveaxis(own, ax, 0)
            p, q = a[:-1].ravel(), a[1:].ravel()
            k = (p > 0) & (q > 0) & (p != q)
            links |= {(int(min(i, j)), int(max(i, j))) for i, j in zip(p[k], q[k])}
        adj = {i: set() for i in range(1, len(blocks) + 1)}
        for a, b in links: adj[a].add(b); adj[b].add(a)
        seen = {next(i for i, b in enumerate(blocks, 1) if b[1] == 0)}; st = list(seen)   # one single body
        while st:
            for n in adj[st.pop()] - seen: seen.add(n); st.append(n)
        loose = [blocks[i - 1] for i in adj if i not in seen]
        assert not loose, f"{self.id}: separate piece(s): {loose[:6]}"
        n = int((self.g > 0).sum())
        grid, most, parts = LIMITS[self.rarity]
        assert all(a <= b for a, b in zip(self.g.shape, grid)) and MIN_VOXELS <= n <= most and len(blocks) <= parts, \
            f"{self.id}: grid {self.g.shape} (max {grid}), {n} voxels ({MIN_VOXELS}-{most}), {len(blocks)} blocks (max {parts})"
        return {"format": 1, "id": self.id, "name": self.name, "category": self.category, "rarity": self.rarity,
                "grid": list(self.g.shape), "palette": self.palette, "blocks": blocks,
                # the game never reads them, and on toys this fine they would be half the file
                **({} if self.rarity in FINE else {"links": sorted(map(list, links))})}

    def save(self, folder, max_edge=MAX_EDGE):
        d = self.data(max_edge)
        with open(f"{folder}/{self.id}.json", "w") as f:
            f.write("{\n" + ",\n".join(f'  "{k}": {json.dumps(v, separators=(",", ":"))}' for k, v in d.items()) + "\n}\n")
        return d
