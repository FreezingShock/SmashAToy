"""Card art for every toy trait and size.

    python3 art/traits/cards.py            # needs numpy and Pillow

Each trait card is one game toy painted with that trait's look (read from src/shared/Traits.luau) in its own
voxel scene. Each size card shows one toy at its real size next to the outline of a normal one.
Writes png/<name>.png (512), sheets/cards_N.png (1020, what gets uploaded) and preview.png.
"""
import json
import math
import pathlib
import random
import re
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / 'art/icons'))
import voxicon as vx  # noqa: E402

# the icon renderer on a finer grid
vx.N = 64
vx.AX = np.arange(64) - 31.5
vx.X, vx.Y, vx.Z = np.meshgrid(vx.AX, vx.AX, vx.AX, indexing='ij')
X, Y, Z = vx.X, vx.Y, vx.Z

SIZE = 1024
FLOOR = -22  # voxel height the toy stands on


# game data --------------------------------------------------------------------

def lua_value(text):
    """Reads a Lua table literal made of strings, numbers, names and tables."""
    tokens = re.findall(r'"[^"]*"|-?\d+(?:\.\d+)?|\w+|[{}=,]', text)
    pos = 0

    def value():
        nonlocal pos
        t = tokens[pos]
        pos += 1
        if t != '{':
            if t[0] == '"':
                return t[1:-1]
            return float(t) if re.match(r'-?\d', t) else t
        keys, items = {}, []
        while tokens[pos] != '}':
            if tokens[pos + 1] == '=':
                key = tokens[pos]
                pos += 2
                keys[key] = value()
            else:
                items.append(value())
            if tokens[pos] == ',':
                pos += 1
        pos += 1
        return keys or items

    return value()


def table(name):
    src = (ROOT / 'src/shared/Traits.luau').read_text()
    body = re.search(rf'local {name}: {{ any }} = ({{.*?\n}})', src, re.S)[1]
    body = re.sub(r'--[^\n]*', '', body)
    for const in re.findall(r'^local (\w+) = ("[^"]*")', src, re.M):
        body = re.sub(rf'\b{const[0]}\b', const[1], body)
    return lua_value(body)


TRAITS = {t['id']: t for t in table('TRAITS')}
SIZES = {s['id']: s for s in table('SIZES')}


def toy(name):
    return json.loads((ROOT / f'src/shared/Toys/{name}.json').read_text())


def cycle(colors, at):
    p = (at % 1) * len(colors)
    i = int(p)
    a, b = colors[i % len(colors)], colors[(i + 1) % len(colors)]
    return [a[k] + (b[k] - a[k]) * (p - i) for k in range(3)]


def paint(look, color, kind, x, y, z, volume):
    """Port of Traits.paint; returns (rgb, neon)."""
    if kind == 'Gem':
        return look['core'], True
    light = (.299 * color[0] + .587 * color[1] + .114 * color[2]) / 255
    spark = look.get('spark')
    if spark and volume <= 2 and light > .2:
        noise = math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453
        if noise % 1 < spark['share']:
            return spark['color'], True
    if 'wave' in look:
        hue = cycle(look['wave'], x * .7 + y * 1.1 + z * .4 + .12 * math.sin(x * 9 + z * 7))
        out = [c * (.22 + .88 * math.sqrt(light)) for c in hue]
    else:
        ramp = look['ramp']
        p = min(max(light, 0), 1) * (len(ramp) - 1)
        i = min(int(p), len(ramp) - 2)
        out = [ramp[i][k] + (ramp[i + 1][k] - ramp[i][k]) * (p - i) for k in range(3)]
    keep = look.get('keep', 0)
    return [min(255, max(0, out[k] + (color[k] - out[k]) * keep)) for k in range(3)], kind == 'Neon'


# voxel helpers ----------------------------------------------------------------

def col(c):
    """A palette name for any RGB, with the same candy shading as the icons."""
    if isinstance(c, str):
        return c
    name = 'rgb_%d_%d_%d' % tuple(int(v) for v in c)
    if name not in vx.NAMES:
        c = np.array(c, float)
        lit = c + (255 - c) * .38
        shade = c * np.array([.66, .56, .76])
        vx.NAMES.append(name)
        vx.RAMP = np.concatenate([vx.RAMP, np.array([[lit, c, shade]])])
    return name


def place(i, data, look=None):
    """The toy, two cells a voxel, turned to face the viewer, standing on FLOOR."""
    gx, gy, gz = data['grid']
    for x, y, z, w, h, d, p in data['blocks']:
        entry = data['palette'][p - 1]
        color, neon = entry['color'], entry['kind'] in ('Neon', 'Gem')
        if look:
            color, neon = paint(look, color, entry['kind'], (x + w / 2) / gx, (y + h / 2) / gy, (z + d / 2) / gz, w * h * d)
        x0, y0, z0 = -gx + 2 * (gx - x - w), FLOOR + 2 * y, -gz + 2 * (gz - z - d)
        i.add((X > x0) & (X < x0 + 2 * w) & (Y > y0) & (Y < y0 + 2 * h) & (Z > z0) & (Z < z0 + 2 * d), col(color), neon)


def cube(i, x, y, z, r, color, neon=False):
    i.add((abs(X - x) < r) & (abs(Y - y) < r) & (abs(Z - z) < r), col(color), neon)


def behind(i, mask, color, neon=False):
    """Fills only empty cells, so scenery never eats the toy."""
    i.add(mask & (i.v == 0), col(color), neon)


def tops(i, share, color, rng, neon=False):
    """Voxels resting on the toy's upward faces (snow, sprinkles)."""
    solid = i.v > 0
    open_top = solid & ~np.roll(solid, -1, axis=1)
    for x, y, z in np.argwhere(open_top):
        if y > 32 + FLOOR + 6 and y < 62 and rng.random() < share:
            i.v[x, y + 1, z] = vx.NAMES.index(col(color)) + 1
            i.neon[x, y + 1, z] = neon


def under(i):
    """Cells hanging just below the toy's overhangs."""
    solid = i.v > 0
    return [(x, y - 1, z) for x, y, z in np.argwhere(solid & ~np.roll(solid, 1, axis=1)) if y - 1 > 32 + FLOOR + 3]


def put(i, x, y, z, color, neon=False):
    if 0 <= x < 64 and 0 <= y < 64 and 0 <= z < 64:
        i.v[x, y, z] = vx.NAMES.index(col(color)) + 1
        i.neon[x, y, z] = neon


def platform(i, color, r=21, lip=None):
    i.tube(0, 0, r, FLOOR - 4, FLOOR, col(color))
    if lip:
        i.add(((X ** 2 + Z ** 2) > (r - 2) ** 2) & ((X ** 2 + Z ** 2) <= r * r) & (Y > FLOOR - 3) & (Y < FLOOR - 1), col(lip), True)


def crystal(i, x, h, r, color, lean=0, z=-8):
    i.crystal(x, FLOOR - 1, h, r, col(color), lean=lean, cz=z)


def star(i, x, y, r, color, z=0):
    """A four-point glint with curved sides."""
    d = np.sqrt(abs(X - x) / (r + 1)) + np.sqrt(abs(Y - y) / (r + 1))
    i.add((d <= 1.08) & (abs(Z - z) < 1), col(color), True)


def slab(i, points, color, z=(-12, -9), neon=False):
    behind(i, i.m_poly(points) & (Z > z[0]) & (Z < z[1]), color, neon)


# scenes -----------------------------------------------------------------------

def poisonous(i, rng):
    platform(i, [70, 30, 108], lip='lime')
    i.ell(0, FLOOR, 4, 17, 1.6, 15, col([150, 255, 40]), True)
    tops_of = under(i)
    for x, y, z in rng.sample(tops_of, min(14, len(tops_of))):
        for k in range(rng.randint(1, 4)):
            put(i, x, y - k, z, [150, 255, 40], True)
    for x, y, r in ((-21, -4, 3.5), (-23, 8, 2.4), (-18, 16, 1.6), (22, 0, 2.8), (19, 12, 4), (24, 21, 1.8), (-14, -18, 2), (13, -19, 2.6)):
        i.ell(x, y, 4, r, color=col([150, 255, 40]), neon=True)


def zombified(i, rng):
    platform(i, [96, 66, 52], 22)
    behind(i, (abs(X - 14) < 9) & (Y > FLOOR) & (Y < 8) & (Z > -18) & (Z < -13), [120, 126, 146])
    behind(i, ((X - 14) ** 2 + (Y - 8) ** 2 < 81) & (Z > -18) & (Z < -13), [120, 126, 146])
    i.front((abs(X - 14) < 1.5) & (abs(Y - 5) < 7) & (Z < -12), 'ink').front((abs(X - 14) < 5) & (abs(Y - 7) < 1.5) & (Z < -12), 'ink')
    for x, z in ((-19, 6), (20, 4), (-9, 17)):
        i.rbox(x - 2, FLOOR - 2, x + 2, FLOOR + 5, 1, col([124, 152, 92]), z=(z - 2, z + 2))
        for dx in (-2.5, 0, 2.5):
            i.box(x + dx - 1, FLOOR + 4, x + dx + 1, FLOOR + 9 - abs(dx), col([124, 152, 92]), z=(z - 1, z + 1))
    for x, y in ((-22, 2), (-19, 14), (24, 16), (-25, 20)):
        cube(i, x, y, -4, 1.5, [255, 60, 50], True)


def frozen(i, rng):
    tops(i, .4, [240, 252, 255], rng)
    hang = under(i)
    for x, y, z in rng.sample(hang, min(22, len(hang))):
        for k in range(rng.randint(1, 4)):
            put(i, x, y - k, z, [160, 222, 255], True)
    platform(i, [160, 222, 255], 22, 'white')
    for x, h, r, lean, z in ((-18, 24, 5, -5, -6), (-24, 14, 3.5, -5, 2), (18, 30, 5.5, 4, -8), (23, 15, 4, 6, 4), (-11, 12, 3, -2, 14)):
        crystal(i, x, h, r, [84, 186, 240], lean, z)
    for x, y in ((-22, 16), (22, 22), (-12, 24)):
        star(i, x, y, 4, [255, 255, 255])


def candied(i, rng):
    for color in ([255, 120, 190], [130, 226, 255], [255, 232, 80], [150, 255, 120]):
        tops(i, .05, color, rng)
    platform(i, [255, 244, 250], 22, [255, 120, 190])
    for x, y, r, c in ((-21, 6, 8, [255, 120, 190]), (21, 14, 9, [130, 226, 255])):
        behind(i, (abs(X - x) < 1.5) & (Y > FLOOR) & (Y < y) & (abs(Z + 10) < 1.5), [255, 255, 255])
        d = np.hypot(X - x, Y - y)
        disc = (d < r) & (abs(Z + 9) < 2.5)
        behind(i, disc, c)
        i.paint(disc & ((np.arctan2(Y - y, X - x) / math.pi * 2 + d * .2) % 1 < .5), 'white')
    for x, z, c in ((-16, 12, [255, 120, 190]), (17, 11, [130, 226, 255])):
        i.ell(x, FLOOR + 3, z, 3.6, color=col(c))
        for s in (-1, 1):
            i.poly([(x + s * 3, FLOOR + 3), (x + s * 7, FLOOR + 6), (x + s * 7, FLOOR)], col(c), z=(z - 1, z + 1))


def fiery(i, rng):
    platform(i, [44, 26, 30], 22, [255, 120, 20])
    for pts, color, z, neon in (
            ([(-23, -22), (-25, -6), (-18, 2), (-19, -8), (-13, 6), (-14, 18), (-6, 12), (0, 29), (5, 14), (12, 20), (13, 6),
              (20, 14), (19, -2), (26, 4), (23, -22)], [236, 50, 12], (-17, -14), False),
            ([(-17, -22), (-16, -4), (-9, 4), (-8, -4), (-2, 16), (4, 4), (11, 10), (11, -4), (18, 0), (16, -22)], [255, 140, 20], (-14, -12), True)):
        slab(i, pts, color, z, neon)
    for _ in range(18):
        x = rng.choice((-1, 1)) * rng.uniform(17, 27)
        cube(i, x, rng.uniform(-6, 27), rng.uniform(-6, 8), rng.choice((1, 1, 1.5)), rng.choice(([255, 200, 60], [255, 110, 20])), True)
    for x, z in ((-17, 10), (16, 13), (-6, 18)):
        i.ell(x, FLOOR + 1, z, 4, 3, 3, col([60, 34, 34]))
        cube(i, x, FLOOR + 4, z + 1, 1, [255, 176, 40], True)


def electric(i, rng):
    platform(i, [96, 108, 150], 22, [60, 190, 255])
    for s in (-1, 1):
        x = s * 20
        i.tube(x, -6, 3, FLOOR, 2, col([60, 74, 120]))
        for y in (-18, -12, -6):
            i.tube(x, -6, 5, y, y + 2, col([60, 190, 255]), neon=True)
        i.ell(x, 5, -6, 5, color=col([255, 244, 90]), neon=True)
        pts = [(x, 8), (x + s * 6, 17), (x + s * 1, 17), (x + s * 5, 29), (x - s * 7, 14), (x - s * 2, 14)]
        i.poly(pts, col([255, 244, 90]), z=(-7, -4), neon=True)
    for x, y in ((-10, 25), (9, 27), (-27, -4), (27, -10)):
        star(i, x, y, 3, [200, 240, 255])


def shadow(i, rng):
    platform(i, [28, 18, 52], 22, [170, 80, 255])
    for x, y, r in ((-18, -14, 8), (-22, -3, 6), (-19, 7, 4), (-22, 14, 2.5), (18, -16, 8), (23, -6, 5.5), (20, 4, 4), (23, 12, 2.5),
                    (-11, -19, 6), (12, -19, 6)):
        behind(i, i.m_ell(x, y, -6 if abs(x) > 15 else 9, r, r, 5), [44, 30, 76])
    for x, y in ((-18, 20), (17, 23)):
        for s in (-1, 1):
            i.poly([(x + s * 1.5, y - 1), (x + s * 7, y + 3), (x + s * 6, y - 2)], col([190, 100, 255]), z=(-9, -6), neon=True)
    for _ in range(14):
        cube(i, rng.choice((-1, 1)) * rng.uniform(16, 27), rng.uniform(-6, 27), rng.uniform(-8, 6), 1, [170, 80, 255], True)


def golden(i, rng):
    platform(i, [196, 126, 14], 23, [255, 240, 150])
    for x, z, n in ((-19, -4, 9), (-22, 8, 4), (19, -6, 12), (22, 7, 5), (-12, 15, 2), (13, 16, 3)):
        for k in range(n):
            dx = rng.uniform(-.8, .8)
            i.tube(x + dx, z, 4.6, FLOOR + k * 2, FLOOR + k * 2 + 2, col([255, 196, 40] if k % 2 else [236, 164, 24]))
        i.tube(x + dx, z, 2.6, FLOOR + n * 2, FLOOR + n * 2 + 1, col([255, 240, 150]))
    for x, y, r in ((-20, 12, 5), (21, 20, 6), (-12, 24, 3), (25, -2, 3)):
        star(i, x, y, r, [255, 250, 210])


def emerald(i, rng):
    platform(i, [6, 80, 52], 22, [120, 255, 180])
    for x, h, r, lean, z in ((-17, 34, 6, -8, -9), (-23, 18, 4.5, -7, 0), (18, 38, 6.5, 6, -10), (23, 20, 5, 8, 2), (-14, 13, 3.5, -3, 13),
                             (15, 11, 3, 3, 14), (0, 46, 6, 3, -17)):
        crystal(i, x, h, r, [24, 204, 108], lean, z)
    for x, y, r in ((-21, 17, 4), (22, 22, 5), (-9, 26, 3)):
        star(i, x, y, r, [210, 255, 230])


def diamond(i, rng):
    platform(i, [92, 204, 238], 22, [255, 255, 255])
    for x, y, r in ((-20, 8, 7), (21, 16, 8)):
        for z, g in ((-8, 0), (-7, 1.6), (-6, 3.2)):
            i.poly([(x - r * .6 + g * .3, y + r * .7 - g * .4), (x + r * .6 - g * .3, y + r * .7 - g * .4), (x + r - g, y + r * .15),
                    (x, y - r + g), (x - r + g, y + r * .15)], col([[92, 204, 238], [176, 244, 255], [240, 255, 255]][int(g / 1.6)]), z=(-9, z))
    for x, h, r, lean, z in ((-19, 14, 4, -4, 6), (20, 17, 4.5, 4, 4), (-12, 9, 3, -2, 15), (13, 10, 3, 2, 15)):
        crystal(i, x, h, r, [176, 244, 255], lean, z)
    for x, y, r in ((-24, 22, 4), (-9, 27, 5), (12, 27, 3), (26, -1, 4), (-27, -6, 3)):
        star(i, x, y, r, [255, 255, 255])


def rainbow(i, rng):
    d = np.hypot(X, Y + 6)
    for k, c in enumerate(([255, 60, 70], [255, 150, 30], [255, 232, 50], [60, 220, 90], [50, 160, 255], [170, 80, 255])):
        r = 31 - k * 2.2
        behind(i, (d <= r) & (d > r - 2.2) & (Y > -16) & (Z > -15) & (Z < -11), c)
    platform(i, [240, 244, 255], 18)
    for x, y, z, r in ((-22, -18, -4, 7), (-16, -21, 4, 6), (-27, -21, 0, 5), (22, -18, -4, 7), (16, -21, 5, 6), (27, -21, 0, 5),
                       (-6, -23, 14, 5), (7, -23, 14, 5)):
        i.ell(x, y, z, r, color=col([246, 248, 255]))
    for x, y in ((-24, 24), (24, 25), (-28, 2)):
        star(i, x, y, 3, [255, 255, 255])


def galaxy(i, rng):
    platform(i, [30, 16, 96], 20, [255, 80, 200])
    # a tilted ring around the toy's middle
    lift = Y - (-14 - X * .2 + Z * .2)
    d = np.hypot(X, Z)
    behind(i, (d > 19.5) & (d < 23) & (abs(lift) < 1), [206, 110, 255], True)
    behind(i, (d > 24) & (d < 25.6) & (abs(lift) < .8), [110, 190, 255], True)
    i.ell(-20, 17, -8, 7, color=col([206, 44, 178]))
    i.paint(i.m_ell(-20, 17, -8, 8) & ((Y - X * .4) % 4 < 1.6), col([255, 150, 210]))
    i.ell(21, 23, -8, 4.5, color=col([16, 140, 230]))
    for x, y, r in ((-9, 27, 3), (10, 29, 4), (25, 8, 3), (-27, -2, 3), (27, -19, 2)):
        star(i, x, y, r, [255, 250, 255])
    for _ in range(26):
        cube(i, rng.uniform(-28, 28), rng.uniform(-4, 29), rng.uniform(-20, -14), .9, [255, 220, 255], True)


# trait: (scene, toy that stars in it, backdrop pattern)
CAST = {
    'poisonous': (poisonous, 'burger_frog', 'bubbles'), 'zombified': (zombified, 'toaster_pup', 'fog'),
    'frozen': (frozen, 'sir_quackers', 'flakes'), 'candied': (candied, 'cupcake_pug', 'sprinkles'),
    'fiery': (fiery, 'dozer_dino', 'embers'), 'electric': (electric, 'biscuit_bot', 'bolts'),
    'shadow': (shadow, 'cauldron_cat', 'fog'), 'golden': (golden, 'ramen_panda', 'glints'),
    'emerald': (emerald, 'cactus_cowboy', 'facets'), 'diamond': (diamond, 'milk_cat', 'facets'),
    'rainbow': (rainbow, 'moonpop_rocket', 'glints'), 'galaxy': (galaxy, 'moon_whale', 'stars'),
}
SIZE_TOY = 'sir_quackers'


# backdrop ---------------------------------------------------------------------

def mix(a, b, t):
    return tuple(int(a[k] + (b[k] - a[k]) * t) for k in range(3))


def backdrop(color, pattern, rng, accent=None):
    yy, xx = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    r = np.clip(np.hypot(xx - .5, yy - .48) / .68, 0, 1)[..., None]
    mid = np.array(mix(vx.INK, color, .52), float)
    base = mid + (np.array(mix(vx.INK, color, .08), float) - mid) * r ** 1.2
    # sunburst behind the subject
    ang = np.arctan2(yy - .5, xx - .5)
    rays = ((ang / (math.pi * 2) * 16) % 1 < .5)[..., None]
    base += rays * (np.array(color, float) - base) * .09 * (1 - r)
    im = Image.fromarray(base.clip(0, 255).astype(np.uint8)).convert('RGBA')

    lay = Image.new('RGBA', im.size)
    d = ImageDraw.Draw(lay)
    light = mix(color, (255, 255, 255), .45)
    for n in range(70):
        # keep the middle clear for the subject
        while True:
            x, y = rng.uniform(30, SIZE - 30), rng.uniform(30, SIZE - 30)
            if math.hypot(x - 512, y - 512) > 300:
                break
        s = rng.uniform(6, 22)
        c = (accent[n % len(accent)] if accent else light)
        c = tuple(int(v) for v in c) + (rng.randint(60, 150),)
        if pattern == 'bubbles':
            d.ellipse([x - s, y - s, x + s, y + s], outline=c, width=5)
        elif pattern == 'fog':
            d.rounded_rectangle([x - s * 4, y - s * .7, x + s * 4, y + s * .7], s * .7, fill=c[:3] + (30,))
        elif pattern == 'flakes':
            for k in range(3):
                a = k * math.pi / 3
                d.line([x - s * math.cos(a), y - s * math.sin(a), x + s * math.cos(a), y + s * math.sin(a)], fill=c, width=4)
        elif pattern == 'sprinkles':
            a = rng.uniform(0, math.pi)
            d.line([x, y, x + s * 1.6 * math.cos(a), y + s * 1.6 * math.sin(a)], fill=c, width=9)
        elif pattern == 'embers':
            d.rectangle([x, y, x + s * .5, y + s * .5], fill=c)
        elif pattern == 'bolts':
            d.line([x, y - s * 2, x - s * .7, y, x + s * .5, y, x - s * .3, y + s * 2], fill=c, width=5)
        elif pattern == 'facets':
            d.polygon([(x, y - s * 1.5), (x + s, y), (x, y + s * 1.5), (x - s, y)], outline=c, width=4)
        elif pattern == 'glints':
            d.polygon([(x, y - s), (x + s * .22, y - s * .22), (x + s, y), (x + s * .22, y + s * .22), (x, y + s),
                       (x - s * .22, y + s * .22), (x - s, y), (x - s * .22, y - s * .22)], fill=c)
        elif pattern == 'stars':
            d.ellipse([x - s * .2, y - s * .2, x + s * .2, y + s * .2], fill=c)
    im.alpha_composite(lay.resize((256, 256)).filter(ImageFilter.GaussianBlur(4)).resize(im.size))
    im.alpha_composite(lay)
    return im


def frame(im, color):
    """Rounded corners and a thin neon edge; the game's own UI frame goes around this."""
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([14, 14, SIZE - 15, SIZE - 15], 84, outline=mix(color, (255, 255, 255), .25) + (255,), width=10)
    d.rounded_rectangle([4, 4, SIZE - 5, SIZE - 5], 94, outline=vx.INK + (255,), width=12)
    mask = Image.new('L', im.size)
    ImageDraw.Draw(mask).rounded_rectangle([4, 4, SIZE - 5, SIZE - 5], 94, fill=255)
    im.putalpha(mask)
    return im


# cards ------------------------------------------------------------------------

def trait_card(key):
    trait, (scene, name, pattern) = TRAITS[key], CAST[key]
    rng = random.Random(key)
    look = trait['look']
    color = tuple(int(v) for v in trait['color'])
    icon = vx.Icon('white')
    icon.rim = col(color)
    place(icon, toy(name), look)
    scene(icon, rng)
    art = vx.render(icon, SIZE)
    # fill the card the same way whatever the scene's bounds are
    art = art.crop(art.getbbox())
    k = min(940 / art.width, 940 / art.height)
    art = art.resize((round(art.width * k), round(art.height * k)), Image.LANCZOS)
    accent = look.get('wave') if key == 'rainbow' else None
    im = backdrop(color, pattern, rng, accent)
    im.alpha_composite(art, ((SIZE - art.width) // 2, (SIZE - art.height) // 2))
    return frame(im, color)


def size_card(key):
    size = SIZES[key]
    rng = random.Random(key)
    color = tuple(int(v) for v in size['color'])
    icon = vx.Icon('white')
    icon.rim = col(color)
    place(icon, toy(SIZE_TOY))
    duck = vx.render(icon, SIZE)
    duck = duck.crop(duck.getchannel('A').point(lambda p: 255 if p > 200 else 0).getbbox())
    normal = 450  # height of a normal toy on the card; Colossal still fits
    floor = 905

    def at(scale):
        h = round(normal * scale)
        return duck.resize((round(duck.width * h / duck.height), h), Image.LANCZOS)

    im = backdrop(color, 'glints', rng)
    d = ImageDraw.Draw(im)
    pale = mix(color, (255, 255, 255), .4)
    # floor tiles and a ruler marked in normal-toy heights
    d.rectangle([0, floor, SIZE, SIZE], fill=mix(vx.INK, color, .2) + (255,))
    d.rectangle([0, floor, SIZE, floor + 10], fill=color + (255,))
    for x in range(-600, 1700, 150):
        d.line([512 + (x - 512) * .55, floor + 10, x, SIZE], fill=mix(vx.INK, color, .42) + (255,), width=5)
    d.rectangle([66, floor - normal * 1.85, 80, floor], fill=pale + (255,))
    for n in range(8):
        y = floor - normal * n / 4
        d.rectangle([66, y - 5, 134 if n % 4 == 0 else 108, y + 5], fill=pale + (255,))
    # dashed outline of a normal toy
    ref = at(1)
    pad = Image.new('L', (ref.width + 40, ref.height + 40))
    pad.paste(ref.getchannel('A').point(lambda p: 255 if p > 200 else 0), (20, 20))
    edge = ImageChops.subtract(pad.filter(ImageFilter.MaxFilter(17)), pad)
    gy, gx = np.mgrid[0:pad.height, 0:pad.width]
    edge = Image.fromarray((np.array(edge) * (((gx + gy) // 26) % 2 == 0)).astype(np.uint8))
    ghost = Image.new('RGBA', pad.size, (255, 255, 255, 0))
    ghost.putalpha(edge.point(lambda p: int(p * .85)))

    toy_im = at(size['scale'])
    s = size['scale']
    # tiny and small stand beside the outline; bigger ones stand in front of it
    cx = 735 if s < 1 else 640
    gx0 = 330
    shadow_w = toy_im.width * .58
    d.ellipse([cx - shadow_w, floor - 16, cx + shadow_w, floor + 34], fill=(10, 6, 24, 255))
    if s >= 1.7:
        for k in range(9):
            x, y = cx + rng.uniform(-shadow_w, shadow_w), floor + 14
            pts = [(x, y)]
            for _ in range(4):
                x += rng.uniform(-45, 45) + (x - cx) * .08
                y += rng.uniform(14, 28)
                pts.append((x, y))
            d.line(pts, fill=vx.INK + (255,), width=9)
    im.alpha_composite(ghost, (round(gx0 - pad.width / 2), floor - ref.height - 20))
    im.alpha_composite(toy_im, (cx - toy_im.width // 2, floor - toy_im.height + 6))
    d = ImageDraw.Draw(im)
    if s >= 1.7:
        for k in range(34):
            side = rng.choice((-1, 1))
            x, y = cx + side * rng.uniform(shadow_w * .75, shadow_w * 1.05), floor - rng.uniform(-6, 70)
            r = rng.uniform(6, 15)
            d.rectangle([x - r, y - r, x + r, y + r], fill=mix(pale, (150, 130, 140), .6) + (255,), outline=vx.INK + (255,), width=5)
    return frame(im, color)


def draw(name):
    kind, key = name.split('_', 1)
    im = (trait_card if kind == 'trait' else size_card)(key).resize((512, 512), Image.LANCZOS)
    im.save(HERE / 'png' / f'{name}.png')
    return im


def main():
    for sub in ('png', 'sheets'):
        (HERE / sub).mkdir(exist_ok=True)
    names = [f'trait_{k}' for k in TRAITS] + [f'size_{k}' for k in ('tiny', 'small', 'large', 'huge', 'colossal')]
    with ProcessPoolExecutor() as pool:
        images = dict(zip(names, pool.map(draw, names)))
    # upload sheets: 3 x 3 cells of 340, in the order of `names`
    for n in range(0, len(names), 9):
        sheet = Image.new('RGBA', (1020, 1020))
        for k, name in enumerate(names[n:n + 9]):
            sheet.paste(images[name].resize((340, 340), Image.LANCZOS), (k % 3 * 340, k // 3 * 340))
        sheet.save(HERE / 'sheets' / f'cards_{n // 9 + 1}.png')
    # labelled preview for people
    cell, cols = 320, 6
    out = Image.new('RGB', (cols * (cell + 20) + 20, 4 * (cell + 52) + 20), (24, 17, 50))
    d = ImageDraw.Draw(out)
    try:
        font = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 24)
    except OSError:
        font = ImageFont.load_default(24)
    for n, name in enumerate(names):
        k = n  # twelve traits, then the sizes
        x, y = 20 + k % cols * (cell + 20), 20 + k // cols * (cell + 52)
        im = images[name].resize((cell, cell), Image.LANCZOS)
        out.paste(im, (x, y), im)
        d.text((x + cell / 2, y + cell + 20), name.split('_', 1)[1].title(), font=font, fill=(235, 228, 255), anchor='mm')
    out.crop((0, 0, out.width, 3 * (cell + 52) + 20)).save(HERE / 'preview.png')


if __name__ == '__main__':
    main()
