"""Voxel sculpting, block merging and export for the toy format (see TOY-FORMAT.md).
Axes match Roblox: x right, y up, front of the toy faces -Z. Coordinates are inclusive voxels."""
import json, itertools
import numpy as np

KINDS = ["Trim", "Rubber", "Glass", "Plastic", "Metal", "Gem"]
MAX_EDGE = 4

class Vox:
    def __init__(self, id, name, rarity, w, h, d, category="toy"):
        self.id, self.name, self.rarity, self.category = id, name, rarity, category
        self.g = np.zeros((w, h, d), np.int16)
        self.palette, self.keys = [], {}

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

    # ---- merge ----
    def merge(self, max_edge=MAX_EDGE):
        g = self.g
        gem = {i + 1 for i, p in enumerate(self.palette) if p["kind"] == "Gem"}
        glass = {i + 1 for i, p in enumerate(self.palette) if p["kind"] == "Glass"}
        solid = (g > 0) & ~np.isin(g, list(glass))
        s = np.pad(solid, 1)
        hidden = s[2:, 1:-1, 1:-1] & s[:-2, 1:-1, 1:-1] & s[1:-1, 2:, 1:-1] & s[1:-1, :-2, 1:-1] & s[1:-1, 1:-1, 2:] & s[1:-1, 1:-1, :-2]
        wild = hidden & ~np.isin(g, list(gem | glass))   # never seen until it breaks: any colour will do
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
        assert all(a <= b for a, b in zip(self.g.shape, (14, 16, 14))) and 200 <= n <= 700, f"{self.id}: grid {self.g.shape}, {n} voxels"
        return {"format": 1, "id": self.id, "name": self.name, "category": self.category, "rarity": self.rarity,
                "grid": list(self.g.shape), "palette": self.palette, "blocks": blocks, "links": sorted(map(list, links))}

    def save(self, folder, max_edge=MAX_EDGE):
        d = self.data(max_edge)
        with open(f"{folder}/{self.id}.json", "w") as f:
            f.write("{\n" + ",\n".join(f'  "{k}": {json.dumps(v, separators=(",", ":"))}' for k, v in d.items()) + "\n}\n")
        return d
