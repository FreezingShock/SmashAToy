"""The big voxel pictures: logo, title hero and the figure on each window's corner.

They use the icon renderer (art/icons/voxicon.py), so blocks, light, ink and neon rim match the icons.
"""
import json
import pathlib
import sys

import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'art/icons'))
import icons  # noqa: E402
import voxicon as vx  # noqa: E402


class Voxels:
    """Any block of voxels, ready for vx.render: color numbers point into its own ramp list."""

    def __init__(self, n, rim):
        self.v, self.neon, self.rim, self.ramp, self.n = np.zeros((n, n, n), int), np.zeros((n, n, n), bool), rim, [], n

    def color(self, triple):
        if triple not in self.ramp:
            self.ramp.append(triple)
        return self.ramp.index(triple) + 1

    def render(self, size, yaw=vx.YAW, pitch=vx.PITCH):
        keep, rim = (vx.N, vx.RAMP, vx.YAW, vx.PITCH, vx.rgb), vx.rgb(self.rim)
        vx.rgb = lambda _name: rim
        vx.N, vx.RAMP, vx.YAW, vx.PITCH = self.n, np.array(self.ramp, float), yaw, pitch
        try:
            return vx.render(self, size)
        finally:
            vx.N, vx.RAMP, vx.YAW, vx.PITCH, vx.rgb = keep


def candy(c):
    """Lit and shaded versions of a toy color; shade leans toward violet like the icons."""
    c = np.array(c, float)
    return tuple(tuple(np.clip(v, 0, 255).tolist()) for v in (c * .62 + 97, c, c * .62 + np.array((14, 0, 34))))


def toy(name, rim, size):
    t = json.loads((ROOT / f'src/shared/Toys/{name}.json').read_text())
    gx, gy, gz = t['grid']
    n = max(gx, gy, gz) + 2
    out = Voxels(n, rim)
    ox, oy, oz = (n - gx) // 2, (n - gy) // 2, (n - gz) // 2
    for x, y, z, w, h, d, p in t['blocks']:
        entry = t['palette'][p - 1]
        # toys face -Z and pictures face +Z
        block = (slice(ox + gx - x - w, ox + gx - x), slice(oy + y, oy + y + h), slice(oz + gz - z - d, oz + gz - z))
        out.v[block] = out.color(candy(entry['color']))
        out.neon[block] = entry.get('kind') == 'Neon'
    return out.render(size)


GLYPHS = {
    'S': ['.######', '#######', '##.....', '######.', '.######', '.....##', '#######', '######.'],
    'M': ['##...##', '###.###', '#######', '#######', '##.#.##', '##...##', '##...##', '##...##'],
    'A': ['..###..', '.#####.', '##...##', '##...##', '#######', '#######', '##...##', '##...##'],
    'H': ['##...##', '##...##', '##...##', '#######', '#######', '##...##', '##...##', '##...##'],
    'T': ['########', '########', '...##...', '...##...', '...##...', '...##...', '...##...', '...##...'],
    'O': ['.######.', '########', '##....##', '##....##', '##....##', '##....##', '########', '.######.'],
    'Y': ['##....##', '##....##', '###..###', '.######.', '..####..', '...##...', '...##...', '...##...'],
    'a': ['.###.', '##.##', '#####', '##.##', '##.##'],
}


def ramp(*hexes):
    return tuple(tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in hexes)


def logo():
    """SMASH in hot blocks with its last letter breaking apart, over A TOY on toy blocks."""
    n = 46
    out = Voxels(n, 'pink')
    fire = [ramp('#FFFBD0', '#FFF07A', '#FFB92E'), ramp('#FFF7A0', '#FFE03A', '#FF9412'), ramp('#FFF09A', '#FFCB22', '#F57A10'),
            ramp('#FFE08A', '#FFAE1F', '#E85A14'), ramp('#FFC98A', '#FF8E2A', '#DE3C1E'), ramp('#FFB59A', '#FF6D48', '#C9243E'),
            ramp('#FFAEC0', '#FF5480', '#B81A6E'), ramp('#FFB8EC', '#FF49B8', '#A81592')]
    top, z = 38, 20
    rng = np.random.default_rng(11)
    x = 3
    for k, letter in enumerate('SMASH'):
        for j, row in enumerate(GLYPHS[letter]):
            for i, ch in enumerate(row):
                if ch != '#':
                    continue
                at = [x + i, top - j - (k % 2), z]
                if k == 4 and i >= 4 and i + (7 - j) > 9 and rng.random() < .62:
                    # knocked loose: flies up and out toward the viewer
                    push = rng.integers(1, 4)
                    at = [min(n - 2, at[0] + push), min(n - 2, at[1] + rng.integers(0, 5)), z + rng.integers(3, 10)]
                    out.v[at[0], at[1], at[2]] = out.color(fire[j])
                else:
                    out.v[at[0], at[1], z:z + 5] = out.color(fire[j])
        x += 8
    white = ramp('#FFFFFF', '#FFFFFF', '#C9C2FF')
    for j, row in enumerate(GLYPHS['a']):
        for i, ch in enumerate(row):
            if ch == '#':
                out.v[5 + i, 23 - j, z:z + 4] = out.color(white)
    blocks = [('T', ramp('#C4FBFF', '#25DDFF', '#0F8BE8'), 0), ('O', ramp('#D6FF8F', '#6BF53A', '#12B04E'), 1), ('Y', ramp('#FFC2F2', '#FF49CF', '#C41CAE'), -1)]
    x = 12
    for letter, col, lift in blocks:
        base = 14 + lift
        body = slice(x, x + 10), slice(base, base + 11), slice(z - 4, z + 4)
        out.v[body] = out.color(col)
        for cx in (x, x + 9):
            for cy in (base, base + 10):
                out.v[cx, cy, :] = np.where(out.v[cx, cy, :] == out.color(col), 0, out.v[cx, cy, :])
        for j, row in enumerate(GLYPHS[letter]):
            for i, ch in enumerate(row):
                if ch == '#':
                    out.v[x + 1 + i, base + 9 - j, z + 4:z + 6] = out.color(white)
        x += 11
    return out.render(1024, yaw=-.2, pitch=.2)


def icon(name, size, rim=None):
    art = icons.ICONS[name][2]
    if rim:
        art.rim = rim
    return vx.render(art, size)


def paste(canvas, im, cx, cy, turn=0, flip=False):
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    if turn:
        im = im.rotate(turn, Image.BICUBIC, expand=True)
    canvas.alpha_composite(im, (int(cx - im.width / 2), int(cy - im.height / 2)))


def chip(color, size, seed):
    """A little lump of loose voxels."""
    rng = np.random.default_rng(seed)
    out = Voxels(7, color)
    c = out.color(tuple(map(tuple, vx.RAMP[vx.NAMES.index(color)].tolist())))
    for _ in range(3):
        a = rng.integers(1, 4, 3)
        out.v[a[0]:a[0] + 2, a[1]:a[1] + 2, a[2]:a[2] + 2] = c
    return out.render(size)


def hero():
    """Title screen: the claw drops a toy just as the hammer lands."""
    im = Image.new('RGBA', (1024, 1024))
    for k, (color, x, y, s) in enumerate((('orange', 150, 420, 130), ('lime', 245, 250, 96), ('cyan', 860, 250, 120), ('pink', 900, 470, 100),
                                          ('yellow', 130, 640, 104), ('violet', 330, 130, 84), ('red', 780, 120, 88), ('lime', 905, 690, 120),
                                          ('cyan', 220, 830, 120), ('yellow', 740, 880, 92))):
        paste(im, chip(color, s, k + 3), x, y, 20 * k)
    paste(im, toy('burger_frog', 'lime', 620), 520, 640)
    cable = Image.new('RGBA', (26, 90), (*vx.INK, 255))
    cable.paste((180, 190, 230, 255), (6, 0, 20, 90))
    im.alpha_composite(cable, (507, 0))
    paste(im, icon('claw', 430), 520, 255)
    paste(im, icon('hammer', 520), 830, 560, 28)
    paste(im, icon('bat', 330), 190, 560, 16, True)
    return im


def crest(*layers):
    """A window's corner figure: a main picture with small ones tucked behind or in front."""
    im = Image.new('RGBA', (384, 384))
    for picture, x, y, turn in layers:
        paste(im, picture, x, y, turn)
    return im


SCENES = {
    'logo': logo,
    'hero': hero,
    'crest_prizes': lambda: crest((toy('gumball_gus', 'cyan', 250), 200, 250, 0), (icon('claw', 230, 'cyan'), 196, 112, 0)),
    'crest_items': lambda: crest((icon('hammer', 200), 110, 130, 20), (icon('toys', 190), 262, 120, -12), (icon('bag', 270), 190, 236, 0)),
    'crest_book': lambda: crest((toy('biscuit_bot', 'violet', 230), 240, 140, -10), (icon('book', 280), 176, 232, 8)),
    'crest_settings': lambda: crest((icon('gear', 210), 270, 130, 14), (icon('maker', 270), 170, 226, 0)),
    'crest_shop': lambda: crest((icon('coin_bag', 200), 276, 140, -10), (icon('shop', 290), 172, 220, 0)),
}
