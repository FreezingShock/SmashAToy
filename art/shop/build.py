"""Draw the shop pictures and pack them for upload.

    python3 art/shop/build.py              # needs numpy and Pillow

Writes products/<id>.png (512 x 512, the picture for that pass or product on Roblox),
sheets/shop_N.png (what the game loads), preview.png, and src/shared/DealSheet.luau
(which cell of which sheet holds each id).
"""
import math
import pathlib
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from deals import BAG_SQUARE, HOT, LAST_SQUARE, LATER_SQUARE, LATER_WIDE, LATEST_SQUARE, SQUARE, WIDE
import models
import voxicon

HERE = pathlib.Path(__file__).parent
TABLE = HERE.parent.parent / 'src/shared/DealSheet.luau'
SHEET = 1024
CELLS = {'square': (340, 340, 3), 'wide': (510, 340, 2)}  # width, height, how many across; three rows each
ROWS = 3
# in the order of the sheets: add a group at the end, never in the middle, or the uploaded sheets go wrong
GROUPS = (('square', SQUARE), ('wide', WIDE), ('square', LATER_SQUARE), ('wide', LATER_WIDE), ('square', BAG_SQUARE),
          ('square', LATEST_SQUARE), ('square', LAST_SQUARE))
SQUARES, WIDES = {**SQUARE, **LATER_SQUARE, **BAG_SQUARE, **LATEST_SQUARE, **LAST_SQUARE}, {**WIDE, **LATER_WIDE}
BIG = 900  # drawing height, scaled down at the end


def ramp(hue):
    return voxicon.RAMP[voxicon.NAMES.index(hue)]


def backdrop(w, h, hue, seed, hot, confetti=True):
    """Sun rays in the hue, darker to the edges, with voxel confetti or embers."""
    hi, mid, lo = ramp(hue)
    q = 3  # rays and glows are soft, so a third of the size is enough
    gw, gh = w // q, h // q
    x, y = np.meshgrid((np.arange(gw) + .5) / gh - w / h / 2, (np.arange(gh) + .5) / gh - .52)
    r = np.sqrt(x * x + y * y)
    ray = np.clip(np.sin(np.arctan2(y, x) * 14 + .3) * 6, -1, 1) * .5 + .5
    t = np.clip(r / .85, 0, 1)[..., None]
    col = (hi * .35 + mid * .65) * (1 - t) + (lo * .82) * t
    col = col * (1 - .15 * ray[..., None] * np.clip(r * 3, 0, 1)[..., None])
    col += (255 - col) * (.5 * np.exp(-(r / .3) ** 2))[..., None]
    floor = np.exp(-((x / .62) ** 2 + ((y - .4) / .07) ** 2))[..., None]
    col = col * (1 - .42 * floor)
    im = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    d = ImageDraw.Draw(im, 'RGBA')
    rng = np.random.default_rng(seed)
    palette = ['yellow', 'orange', 'white'] if hot else ['yellow', 'cyan', 'pink', 'white', 'lime']
    for n in range(int(34 * w / h) if confetti else 0):
        px, py, s = rng.uniform(0, w), rng.uniform(0, h * (1 if hot else .9)), rng.uniform(.009, .026) * h
        a, b, c = ramp(palette[n % len(palette)])
        s = s * (.6 + py / h) if hot else s
        for quad, shade in (([(0, 0), (s, 0), (s, s), (0, s)], b), ([(0, 0), (s * .4, -s * .4), (s * 1.4, -s * .4), (s, 0)], a), ([(s, 0), (s * 1.4, -s * .4), (s * 1.4, s * .6), (s, s)], c)):
            d.polygon([(px + u, py + v) for u, v in quad], fill=tuple(int(k) for k in shade) + (235,))
    return im.convert('RGBA')


def place(canvas, sprite, x, y, turn):
    if turn:
        sprite = sprite.rotate(-turn, Image.BICUBIC)
    at = (int(canvas.width / 2 + x * canvas.height - sprite.width / 2), int(y * canvas.height - sprite.height / 2))
    # a soft shadow keeps overlapping models apart
    small = sprite.getchannel('A').resize((sprite.width // 4, sprite.height // 4)).filter(ImageFilter.GaussianBlur(5)).resize(sprite.size, Image.BICUBIC)
    shadow = Image.new('RGBA', sprite.size, (23, 16, 46, 0))
    shadow.putalpha(small.point(lambda p: int(p * .5)))
    layer = Image.new('RGBA', canvas.size)
    layer.paste(shadow, (at[0], at[1] + canvas.height // 50))
    canvas.alpha_composite(layer)
    layer = Image.new('RGBA', canvas.size)
    layer.paste(sprite, at)
    canvas.alpha_composite(layer)


def scene(name, w, h, squeeze=1.0, shrink=1.0):
    hue, layers = SQUARES[name] if name in SQUARES else WIDES[name]
    if isinstance(layers, str):
        layers = [(layers, 0, .5, 1.0, 0)]
    im = backdrop(w, h, hue, zlib.crc32(name.lstrip('_').encode()), name.lstrip('_').startswith(HOT), name not in BAG_SQUARE)
    for model, x, y, size, turn in layers:
        sprite = voxicon.render(models.build(model), int(size * shrink * h))
        place(im, sprite, x * squeeze, .5 + (y - .5) * (.5 + .5 * shrink), turn)
    return im.convert('RGB')


def draw(name):
    if name in SQUARES:
        im = scene(name, BIG, BIG)
        icon = im
    else:
        im = scene(name, BIG * 3 // 2, BIG)
        icon = scene(name, BIG, BIG, .62, .8)  # Roblox shows product pictures in a circle
    if not name.startswith('_'):
        icon.resize((512, 512), Image.LANCZOS).save(HERE / 'products' / f'{name}.png')
    return im


def main():
    for sub in ('products', 'sheets'):
        (HERE / sub).mkdir(exist_ok=True)
        for old in (HERE / sub).glob('*.png'):
            old.unlink()
    names = list(SQUARES) + list(WIDES)
    with ProcessPoolExecutor() as pool:
        images = dict(zip(names, pool.map(draw, names)))

    lines, number = [], 0
    for kind, group in GROUPS:
        group = list(group)
        cw, ch, across = CELLS[kind]
        per = across * ROWS
        for s in range(math.ceil(len(group) / per)):
            number += 1
            sheet = Image.new('RGB', (SHEET, SHEET))
            for k, n in enumerate(group[s * per:(s + 1) * per]):
                x, y = k % across * cw, k // across * ch
                sheet.paste(images[n].resize((cw, ch), Image.LANCZOS), (x, y))
                if not n.startswith('_'):
                    lines.append(f'\t{n} = {{ {number}, {x}, {y}, {cw}, {ch} }},')
            sheet.save(HERE / 'sheets' / f'shop_{number}.png')
    TABLE.write_text(
        '-- Generated by art/shop/build.py. Do not edit; image ids go in StoreIds.luau.\n'
        '-- id = { sheet number, x, y, width, height }\n'
        'return {\n' + '\n'.join(sorted(lines)) + '\n}\n')

    pw, ph = 300, 300
    rows = math.ceil(len(SQUARES) / 7) * (ph + 16) + math.ceil(len(WIDES) / 4) * (356 + 16)
    out = Image.new('RGB', (7 * (pw + 16) + 16, rows + 16), (24, 17, 50))
    x = y = 16
    for group, w, h, across in ((SQUARES, pw, ph, 7), (WIDES, 537, 356, 4)):
        for k, n in enumerate(group):
            out.paste(images[n].resize((w, h), Image.LANCZOS), (16 + k % across * (w + 16), y + k // across * (h + 16)))
        y += math.ceil(len(group) / across) * (h + 16)
    out.save(HERE / 'preview.png')
    print(len(names), 'pictures,', number, 'sheets')


if __name__ == '__main__':
    sys.exit(main())
