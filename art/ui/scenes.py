"""The big voxel pictures: the logo and the figure for each window and title button.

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
    'S': ['.########', '#########', '##.....##', '##.......', '########.', '#########', '.......##', '##.....##', '#########', '########.'],
    'M': ['##.....##', '###...###', '####.####', '#########', '##.###.##', '##..#..##', '##.....##', '##.....##', '##.....##', '##.....##'],
    'A': ['...###...', '..#####..', '.###.###.', '.##...##.', '##.....##', '#########', '#########', '##.....##', '##.....##', '##.....##'],
    'H': ['##.....##', '##.....##', '##.....##', '##.....##', '#########', '#########', '##.....##', '##.....##', '##.....##', '##.....##'],
    'T': ['########', '########', '...##...', '...##...', '...##...', '...##...', '...##...', '...##...'],
    'O': ['.######.', '########', '##....##', '##....##', '##....##', '##....##', '########', '.######.'],
    'Y': ['##....##', '##....##', '###..###', '.######.', '..####..', '...##...', '...##...', '...##...'],
    'a': ['.###.', '##.##', '#####', '##.##', '##.##'],
}


def ramp(*hexes):
    return tuple(tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in hexes)


def logo():
    """SMASH in hot blocks with its last letter breaking apart, over A TOY on toy blocks."""
    n = 58
    out = Voxels(n, 'pink')
    fire = [ramp('#FFFFF0', '#FFF9B0', '#FFC94A'), ramp('#FFFBD0', '#FFF07A', '#FFB92E'), ramp('#FFF7A0', '#FFE03A', '#FF9412'),
            ramp('#FFF09A', '#FFCB22', '#F57A10'), ramp('#FFE08A', '#FFAE1F', '#E85A14'), ramp('#FFC98A', '#FF8E2A', '#DE3C1E'),
            ramp('#FFB59A', '#FF6D48', '#C9243E'), ramp('#FFAEC0', '#FF5480', '#B81A6E'), ramp('#FFB4DC', '#FF4CA0', '#AE1784'),
            ramp('#FFB8EC', '#FF49B8', '#A81592')]
    top, z = 46, 26
    rng = np.random.default_rng(11)
    x = 2
    for k, letter in enumerate('SMASH'):
        for j, row in enumerate(GLYPHS[letter]):
            for i, ch in enumerate(row):
                if ch != '#':
                    continue
                y = top - j - (k % 2)
                if k == 4 and i >= 5 and i + (9 - j) > 12 and rng.random() < .55:
                    # knocked loose: flies up and out toward the viewer
                    at = min(n - 2, x + i + rng.integers(0, 3)), min(n - 2, y + rng.integers(1, 6)), z + rng.integers(3, 9)
                    out.v[at] = out.color(fire[j])
                else:
                    out.v[x + i, y, z:z + 3] = out.color(fire[j])
        x += 11
    white = ramp('#FFFFFF', '#FFFFFF', '#C9C2FF')
    for j, row in enumerate(GLYPHS['a']):
        for i, ch in enumerate(row):
            if ch == '#':
                out.v[6 + i, 28 - j, z:z + 3] = out.color(white)
    blocks = [('T', ramp('#C4FBFF', '#25DDFF', '#0F8BE8'), 0), ('O', ramp('#D6FF8F', '#6BF53A', '#12B04E'), 1), ('Y', ramp('#FFC2F2', '#FF49CF', '#C41CAE'), -1)]
    x = 14
    for letter, col, lift in blocks:
        base = 19 + lift
        fill = out.color(col)
        out.v[x:x + 12, base:base + 12, z - 4:z + 3] = fill
        for cx in (x, x + 11):
            for cy in (base, base + 11):
                out.v[cx, cy, z - 4:z + 3] = 0
        for j, row in enumerate(GLYPHS[letter]):
            for i, ch in enumerate(row):
                if ch == '#':
                    out.v[x + 2 + i, base + 9 - j, z + 3] = out.color(white)
        x += 13
    im = Image.new('RGBA', (1024, 1024))
    paste(im, out.render(960, yaw=-.16, pitch=.13), 512, 512)
    return im.crop(im.getchannel('A').point(lambda a: 255 * (a > 6)).getbbox())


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


def crest(*layers):
    """A window's corner figure: a main picture with small ones tucked behind or in front."""
    im = Image.new('RGBA', (384, 384))
    for picture, x, y, turn in layers:
        paste(im, picture, x, y, turn)
    return im


SCENES = {
    'logo': logo,
    'crest_prizes': lambda: crest((toy('gumball_gus', 'cyan', 250), 192, 262, 0), (icon('claw', 210, 'cyan'), 194, 92, 0)),
    'crest_items': lambda: crest((icon('hammer', 200), 110, 130, 20), (icon('toys', 190), 262, 120, -12), (icon('bag', 270), 190, 236, 0)),
    'crest_book': lambda: crest((toy('biscuit_bot', 'violet', 250), 232, 126, -8), (icon('book', 270), 176, 246, 8)),
    'crest_settings': lambda: crest((icon('gear', 210), 270, 130, 14), (icon('maker', 270), 170, 226, 0)),
    'crest_upgrades': lambda: crest((icon('hammer', 200), 100, 160, 22), (icon('coins', 180), 286, 262, 0), (icon('up', 290), 192, 196, 0)),
    'crest_shop': lambda: crest((icon('coin_bag', 200), 276, 140, -10), (icon('shop', 290), 172, 220, 0)),
}
