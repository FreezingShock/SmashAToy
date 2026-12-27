"""Voxel icon renderer for Smash a Toy. The look is described in docs/reference/icons.md.

An icon is a 24x24x24 voxel model. Shapes are added with the methods of Icon, in
coordinates from -12 to 12: x right, y up, z toward the viewer. render() turns it into
a picture with the shared camera, light, ink outline and neon rim.
"""
import math
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

INK = (23, 16, 46)
# name: (lit, main, shade). Shades slide toward the next hue instead of toward grey.
COLORS = {
    'red': ('#FF9AA0', '#FF3B55', '#B80F55'), 'orange': ('#FFD08A', '#FF8A1F', '#D8431A'),
    'yellow': ('#FFF7A0', '#FFD61F', '#FF9412'), 'gold': ('#FFE96B', '#FFB414', '#E06A08'),
    'lime': ('#D6FF8F', '#6BF53A', '#12B04E'), 'green': ('#7DF29A', '#1FC25A', '#0A7A5E'),
    'cyan': ('#C4FBFF', '#25DDFF', '#0F8BE8'), 'blue': ('#8FC0FF', '#3B78FF', '#3A36D6'),
    'violet': ('#D2BEFF', '#9160FF', '#5A28D8'), 'purple': ('#F08CFF', '#C22BE8', '#7A10B8'),
    'pink': ('#FFC2F2', '#FF49CF', '#C41CAE'), 'white': ('#FFFFFF', '#F4F0FF', '#B9B4EE'),
    'steel': ('#F2F6FF', '#B4BEE6', '#6F74BC'), 'grey': ('#A9A4D0', '#746EA6', '#48427C'),
    'ink': ('#5A4E96', '#352B66', '#1F1746'), 'brown': ('#E8A46A', '#B0683A', '#75382F'),
    'cream': ('#FFFBEA', '#FFE7BC', '#F0AE82'), 'teal': ('#8FFFE0', '#17D9B0', '#0A8FA0'),
    # one shade on every side, for a disc of light seen from above
    'glow_pink': ('#FF5AD2', '#FF49CF', '#E033BE'), 'glow_violet': ('#8A4DFF', '#8246FA', '#6A30E0'), 'glow_orange': ('#FFA040', '#FF952E', '#F07A1F'),
    'void': ('#2B1C5A', '#130A2A', '#080414'),
}
NAMES = list(COLORS)
RAMP = np.array([[[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in v] for v in COLORS.values()], float)

N = 24
AX = np.arange(N) - N / 2 + .5
X, Y, Z = np.meshgrid(AX, AX, AX, indexing='ij')


def grid(n):
    """Make icons created from now on n voxels wide (the shop art uses bigger models than the 24 of an icon)."""
    global N, AX, X, Y, Z
    N = n
    AX = np.arange(N) - N / 2 + .5
    X, Y, Z = np.meshgrid(AX, AX, AX, indexing='ij')


YAW, PITCH = -.42, .32  # same camera as the first icon set and Icons.luau


def rgb(name):
    return tuple(int(v) for v in RAMP[NAMES.index(name)][1])


class Icon:
    def __init__(self, rim):
        self.rim = rim
        self.v = np.zeros((N, N, N), int)      # 0 is empty, otherwise color index + 1
        self.neon = np.zeros((N, N, N), bool)  # neon voxels ignore shade and glow

    # ---- masks
    @staticmethod
    def spin(deg, cx=0, cy=0):
        a = math.radians(-deg)
        dx, dy = X - cx, Y - cy
        return dx * math.cos(a) - dy * math.sin(a), dx * math.sin(a) + dy * math.cos(a)

    @staticmethod
    def m_poly(points):
        inside = np.zeros((N, N, N), bool)
        n = len(points)
        for i in range(n):
            (x1, y1), (x2, y2) = points[i], points[(i + 1) % n]
            if y1 == y2:
                continue
            cross = (Y > min(y1, y2)) & (Y <= max(y1, y2))
            inside ^= cross & (X < (Y - y1) * (x2 - x1) / (y2 - y1) + x1)
        return inside

    @staticmethod
    def m_ell(cx, cy, cz, rx, ry=None, rz=None):
        ry, rz = ry or rx, rz or rx
        return ((X - cx) / rx) ** 2 + ((Y - cy) / ry) ** 2 + ((Z - cz) / rz) ** 2 <= 1

    @staticmethod
    def m_disc(cx, cy, r, hole=0):
        d = (X - cx) ** 2 + (Y - cy) ** 2
        return (d <= r * r) & (d >= hole * hole)

    @staticmethod
    def m_line(x1, y1, x2, y2, r):
        dx, dy = x2 - x1, y2 - y1
        t = np.clip(((X - x1) * dx + (Y - y1) * dy) / (dx * dx + dy * dy or 1), 0, 1)
        return (X - x1 - t * dx) ** 2 + (Y - y1 - t * dy) ** 2 <= r * r

    @staticmethod
    def star(cx, cy, r, inner=.48, n=5, turn=0):
        return [(cx + (r if i % 2 == 0 else r * inner) * math.sin(math.pi * i / n + turn),
                 cy + (r if i % 2 == 0 else r * inner) * math.cos(math.pi * i / n + turn)) for i in range(2 * n)]

    # ---- add solids
    def add(self, mask, color, neon=False):
        if color is None:
            self.v[mask] = 0
        else:
            self.v[mask] = NAMES.index(color) + 1
        self.neon[mask] = neon
        return self

    def box(self, x1, y1, x2, y2, color, z=(-3, 3), neon=False):
        return self.add((X > x1) & (X < x2) & (Y > y1) & (Y < y2) & (Z > z[0]) & (Z < z[1]), color, neon)

    def rbox(self, x1, y1, x2, y2, r, color, z=(-3, 3), neon=False):
        dx = np.maximum(np.maximum(x1 + r - X, X - x2 + r), 0)
        dy = np.maximum(np.maximum(y1 + r - Y, Y - y2 + r), 0)
        return self.add((dx * dx + dy * dy <= r * r) & (Z > z[0]) & (Z < z[1]), color, neon)

    def poly(self, points, color, z=(-3, 3), neon=False):
        return self.add(self.m_poly(points) & (Z > z[0]) & (Z < z[1]), color, neon)

    def disc(self, cx, cy, r, color, z=(-3, 3), hole=0, neon=False):
        return self.add(self.m_disc(cx, cy, r, hole) & (Z > z[0]) & (Z < z[1]), color, neon)

    def line(self, x1, y1, x2, y2, r, color, z=(-3, 3), neon=False):
        return self.add(self.m_line(x1, y1, x2, y2, r) & (Z > z[0]) & (Z < z[1]), color, neon)

    def ell(self, cx, cy, cz, rx, ry=None, rz=None, color='white', neon=False):
        return self.add(self.m_ell(cx, cy, cz, rx, ry, rz), color, neon)

    def tube(self, cx, cz, r, y1, y2, color, r2=None, neon=False):
        """Upright cylinder, or a cone when r2 (the top radius) is given."""
        rr = r if r2 is None else r + (r2 - r) * (Y - y1) / (y2 - y1)
        return self.add(((X - cx) ** 2 + (Z - cz) ** 2 <= rr * rr) & (Y > y1) & (Y < y2), color, neon)

    def crystal(self, cx, cy, h, r, color, lean=0, cz=0, neon=False):
        """Pointed gem standing on cy. lean is the sideways shift at the tip."""
        t = (Y - cy) / h
        w = np.where(t < .62, r * (.72 + .28 * t / .62), r * (1 - t) / .38)
        d = np.maximum(np.abs(X - cx - lean * t) + .45 * np.abs(Z - cz), np.abs(Z - cz) + .45 * np.abs(X - cx - lean * t))
        return self.add((t > 0) & (t < 1) & (d <= w), color, neon)

    # ---- recolor what is already there
    def paint(self, mask, color, neon=False):
        return self.add(mask & (self.v > 0), color, neon)

    def front(self, mask, color, neon=False, depth=1):
        """Recolor only the voxels you can see from the front, depth layers deep."""
        solid = self.v > 0
        layer = np.cumsum(solid[:, :, ::-1], axis=2)[:, :, ::-1]
        return self.add(mask & solid & (layer <= depth), color, neon)

    def art(self, rows, colors, x, y, neon=False, px=1):
        """Pixel drawing on the front face; x, y is its top left corner."""
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in colors:
                    a, b = x + i * px, y - j * px
                    self.front((X > a) & (X < a + px) & (Y < b) & (Y >= b - px), colors[ch], neon)
        return self

    def eyes(self, cx, cy, gap=3, size=2, color='ink'):
        """The toy face used on every character: two eyes with a shine."""
        for s in (-1, 1):
            a = cx + s * gap
            self.front((abs(X - a) < size / 2 + .1) & (abs(Y - cy) < size / 2 + .6), color)
            self.front((X > a - size / 2 - .1) & (X < a - size / 2 + 1) & (Y > cy + size / 2 - .5) & (Y < cy + size / 2 + .6), 'white')
        return self


def render(icon, size=512):
    v, neon = icon.v, icon.neon
    n = v.shape[0]
    solid = np.pad(v > 0, 1)
    ss = size * 2
    cy, sy, cp, sp = math.cos(YAW), math.sin(YAW), math.cos(PITCH), math.sin(PITCH)

    def project(p):  # nearest voxels have the largest depth
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        a, b = x * cy + z * sy, z * cy - x * sy
        return a, -(y * cp - b * sp), b * cp + y * sp

    idx = np.argwhere(v > 0)
    pos = idx - n / 2
    corners = np.array([[a, b, c] for a in (0, 1) for b in (0, 1) for c in (0, 1)], float)
    px, py, _ = project((pos[:, None] + corners[None]).reshape(-1, 3))
    fit = size * .80 * 2
    k = min(fit / max(px.max() - px.min(), py.max() - py.min()), ss * .80 / (21 * n / 24))
    ox, oy = ss / 2 - k * (px.max() + px.min()) / 2, ss / 2 - k * (py.max() + py.min()) / 2

    side = 1 if sy < 0 else -1
    s0 = (side + 1) // 2
    faces = [((0, 0, 1), [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)], 'front'),
             ((side, 0, 0), [(s0, 0, 0), (s0, 0, 1), (s0, 1, 1), (s0, 1, 0)], 'side'),
             ((0, 1, 0), [(0, 1, 0), (1, 1, 0), (1, 1, 1), (0, 1, 1)], 'top')]
    im = Image.new('RGBA', (ss, ss))
    glow = Image.new('RGB', (ss, ss))
    d, dg = ImageDraw.Draw(im), ImageDraw.Draw(glow)
    order = np.argsort(project(pos + .5)[2])
    ymin, ymax = pos[:, 1].min(), pos[:, 1].max() + 1
    for q in order:
        i, j, l = idx[q]
        hi, mid, lo = RAMP[v[i, j, l] - 1]
        lit = neon[i, j, l]
        for normal, quad, kind in faces:
            a, b, c = i + 1 + normal[0], j + 1 + normal[1], l + 1 + normal[2]
            if solid[a, b, c]:
                continue
            # corner darkening from solid neighbours in the layer in front of this face
            if kind == 'front':
                near = solid[a - 1:a + 2, b - 1:b + 2, c].sum()
                t = (pos[q][1] - ymin) / (ymax - ymin)
                col = mid * (.72 + .28 * min(1, t * 1.7)) + lo * (.28 - .28 * min(1, t * 1.7))
                if not solid[i + 1, j + 2, l + 1]:
                    col = col * .6 + hi * .4  # bright lip along every top edge
            elif kind == 'side':
                near = solid[a, b - 1:b + 2, c - 1:c + 2].sum()
                col = lo * .9 + mid * .1
            else:
                near = solid[a - 1:a + 2, b, c - 1:c + 2].sum()
                col = hi
            col = col * (1 - .04 * min(near, 5))
            if lit:
                col = {'front': mid * .75 + hi * .25, 'side': mid * .75 + lo * .25, 'top': hi}[kind]
            x, y, _ = project(pos[q] + np.array(quad, float))
            x, y = x * k + ox, y * k + oy
            d.polygon(list(zip(x, y)), fill=tuple(int(u * .88) for u in col) + (255,))
            mx, my = x.mean(), y.mean()
            f = .88
            d.polygon(list(zip(mx + (x - mx) * f, my + (y - my) * f)), fill=tuple(int(u) for u in np.clip(col, 0, 255)) + (255,))
            dg.polygon(list(zip(x, y)), fill=tuple(int(u) for u in mid) if lit else (0, 0, 0))
    im = im.resize((size, size), Image.LANCZOS)
    glow = glow.resize((size // 4, size // 4), Image.BOX).filter(ImageFilter.GaussianBlur(size / 110)).resize((size, size), Image.BICUBIC)

    # ink outline, then the neon rim, then its glow
    alpha = im.getchannel('A')

    def grow(r):
        g = alpha.filter(ImageFilter.GaussianBlur(r * .62))
        return g.point(lambda p: max(0, min(255, int((p - 26) * 9))))
    ink, rim = grow(size * .028), grow(size * .046)
    color = rgb(icon.rim)
    halo = rim.resize((size // 4, size // 4)).filter(ImageFilter.GaussianBlur(size / 90)).resize((size, size), Image.BICUBIC)
    out = Image.new('RGBA', (size, size), color + (0,))
    out.putalpha(halo.point(lambda p: int(p * .62)))
    out.alpha_composite(Image.merge('RGBA', [Image.new('L', (size, size), c) for c in color] + [rim]))
    out.alpha_composite(Image.merge('RGBA', [Image.new('L', (size, size), c) for c in INK] + [ink]))
    out.alpha_composite(im)
    lit = ImageChops.screen(out.convert('RGB'), glow.point(lambda p: int(p * .55)))
    lit.putalpha(out.getchannel('A'))
    return lit
