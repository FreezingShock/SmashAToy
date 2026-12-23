"""Roblox community art for FreezingNexus, the studio behind the games: the emblem, the group cover
and the YouTube banner.
  python art/source/community.py <out dir> [scale] [samples]
Needs bpy, numpy and Pillow. Scale and samples are for quick drafts."""
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw
from render import area, box, camera, mat, render, reset, sun
from store import bloom, cut_out, spikes, sunburst, INK

# 5x7 pixel letters, one string per row
FONT = {k: v.split() for k, v in {
    "A": "01110 10001 10001 11111 10001 10001 10001", "B": "11110 10001 10001 11110 10001 10001 11110",
    "C": "01111 10000 10000 10000 10000 10000 01111", "D": "11100 10010 10001 10001 10001 10010 11100",
    "E": "11111 10000 10000 11110 10000 10000 11111", "F": "11111 10000 10000 11110 10000 10000 10000",
    "G": "01111 10000 10000 10111 10001 10001 01111", "H": "10001 10001 10001 11111 10001 10001 10001", "I": "11111 00100 00100 00100 00100 00100 11111",
    "K": "10001 10010 10100 11000 10100 10010 10001", "L": "10000 10000 10000 10000 10000 10000 11111",
    "M": "10001 11011 10101 10101 10001 10001 10001", "N": "10001 11001 11001 10101 10011 10011 10001",
    "O": "01110 10001 10001 10001 10001 10001 01110", "P": "11110 10001 10001 11110 10000 10000 10000",
    "R": "11110 10001 10001 11110 10100 10010 10001", "S": "01111 10000 10000 01110 00001 00001 11110",
    "T": "11111 00100 00100 00100 00100 00100 00100", "U": "10001 10001 10001 10001 10001 10001 01110", "V": "10001 10001 10001 10001 10001 01010 00100",
    "W": "10001 10001 10001 10101 10101 11011 10001", "X": "10001 10001 01010 00100 01010 10001 10001", "Z": "11111 00001 00010 00100 01000 10000 11111", "Y": "10001 10001 01010 00100 00100 00100 00100",
    "1": "00100 01100 00100 00100 00100 00100 01110", "+": "00000 00100 00100 11111 00100 00100 00000",
    " ": "000 000 000 000 000 000 000", ".": "0 0 0 0 0 0 1",
}.items()}
ICE = [(255, 255, 255), (236, 251, 255), (204, 242, 255), (160, 230, 255), (118, 212, 255), (86, 186, 255), (74, 154, 250)]
DEEP = [(190, 255, 250), (110, 240, 244), (60, 214, 244), (56, 176, 246), (76, 138, 250), (112, 108, 244), (138, 90, 232)]


def width(text):
    return sum(len(FONT[c][0]) + 1 for c in text) - 1


def cells(text):
    """(column, row, row from the top) for every lit pixel; row 0 is the baseline."""
    x = 0
    for c in text:
        for r, line in enumerate(FONT[c]):
            for i, bit in enumerate(line):
                if bit == "1":
                    yield x + i, 6 - r, r
        x += len(FONT[c][0]) + 1


def word(text, at, size, ramp, depth=2.2):
    for x, z, r in cells(text):
        box((at[0] + x * size, at[1], at[2] + z * size), (size, size * depth, size), mat(ramp[r]), bevel=.11 * size, gap=.03 * size)


def cube(x, y, z, color, kind="Plastic"):
    box((x - .5, y - .5, z - .5), (1, 1, 1), mat(color, kind), bevel=.11, gap=.03)


def rod(a, b, size, color, kind="Plastic"):
    steps = max(1, int(math.dist(a, b) / (size * 1.25)))
    for n in range(1, steps):
        o = box((-size / 2,) * 3, (size,) * 3, mat(color, kind), bevel=.1 * size)
        o.location = [p + (q - p) * n / steps for p, q in zip(a, b)]


def block(x0, x1, y0, y1, z0, z1, color):
    """A solid lump of voxels, shell only, with its long edges knocked off."""
    for x in range(x0, x1):
        for y in range(y0, y1):
            for z in range(z0, z1):
                if (x in (x0, x1 - 1)) + (y in (y0, y1 - 1)) + (z in (z0, z1 - 1)) == 1:
                    cube(x, y, z, color)


def speck(at, size, color, kind="Plastic", turn=(0, 0, 0)):
    o = box((-size / 2,) * 3, (size,) * 3, mat(color, kind), bevel=.12 * size)
    o.location, o.rotation_euler = at, turn


SILVER = (225, 238, 255)


def heart(c):
    """The centrepiece: a tall cut crystal of ice with silver ridges, shards, two orbit rings and a crown of light."""
    r, tall = 8, 1.3
    height = int(r * tall)
    shades = ((150, 236, 255), (40, 190, 255), (20, 116, 232), (72, 66, 208))
    for i in range(-r, r + 1):
        for j in range(-r, r + 1):
            for k in range(-height, height + 1):
                m = abs(i) + abs(j) + abs(k) / tall
                if not r - 1.8 < m <= r + .2:
                    continue
                if i == 0 or j == 0 or abs(k) <= 0:  # the edges of the eight faces
                    cube(i, j, c[2] + k, SILVER, "Metal")
                else:
                    face = (i > 0) + 2 * (k < 0)
                    cube(i, j, c[2] + k, shades[face], "Plastic")
    for end in (height + 1.2, -height - 1.2):
        speck((0, 0, c[2] + end), 2.0, (200, 248, 255), "Neon", (.6, .62, .5))
    speck((0, -r - .9, c[2]), 1.5, (255, 255, 255), "Neon", (0, math.pi / 4, 0))
    # ice shards growing out of the crystal between the rings
    for ang, long in ((35, 14.5), (145, 14.5), (215, 14.5), (325, 14.5), (0, 13), (180, 13)):
        a = math.radians(ang)
        t = 5.0
        while t < long:
            size = max(.55, 3.1 * (1 - (t - 5) / (long - 5)))
            speck((t * math.cos(a), 1.6, c[2] + t * math.sin(a)), size,
                  (255, 255, 255) if t > long - 3 else (150, 226, 255), "Plastic", (.5, a, .4))
            t += size * .7
    for tilt, radius, color in ((24, 11.6, (245, 250, 255)), (-24, 11.6, (70, 230, 240))):
        lean = math.radians(tilt)
        for n in range(120):
            a = math.tau * n / 120
            x, y = radius * math.cos(a), radius * math.sin(a)
            speck((x * math.cos(lean), y * .8, c[2] + x * math.sin(lean) + y * .22), .72, color)


def nexus():
    """One grand core wired to six nodes: everything connects here."""
    c = (0, 0, 16)
    tones = [(240, 250, 255), (90, 220, 255), (70, 150, 255), (160, 130, 255), (80, 240, 220), (150, 200, 255)]
    spot = [(17 * math.cos(math.tau * n / 6 + math.pi / 2), 0, c[2] + 17 * math.sin(math.tau * n / 6 + math.pi / 2))
            for n in range(6)]
    for n, color in enumerate(tones):
        end = spot[n]
        rod([p + (q - p) * .5 for p, q in zip(c, end)], end, 1.25, (255, 255, 255))
        rod(end, spot[(n + 1) % 6], .7, (130, 170, 255))
        x, z = round(end[0]), round(end[2])
        block(x - 2, x + 3, -2, 3, z - 2, z + 3, color)
        cube(x, -2.6, z, (255, 255, 255), "Neon")
    heart(c)


# the pictures -------------------------------------------------------------------

VIEW = (12, 14, 16, 41)  # azimuth, elevation, target height, width in voxels
BACK = ((110, 190, 255), (8, 20, 66), (40, 100, 190))
GLOW = (130, 236, 255)
TAGLINE = "START SMALL. SNOWBALL BIG."


def flare(size, cx, cy, r, color):
    """A soft glow with long thin points, centred behind or over the core."""
    w, h = size
    y, x = np.mgrid[:h, :w].astype(np.float32)
    dx, dy = np.abs(x - cx) / r, np.abs(y - cy) / r
    glow = np.clip(1 - np.hypot(dx, dy), 0, 1) ** 2
    rays = np.clip(1 - (np.sqrt(dx) + np.sqrt(dy)) / 1.25, 0, 1) ** .7
    a = (np.clip(glow * .9 + rays, 0, 1) * 255).astype(np.uint8)
    im = Image.new("RGBA", size, (*color, 0))
    im.putalpha(Image.fromarray(a))
    return im


def flake(draw, x, y, r, color):
    """A six armed snowflake."""
    for i in range(6):
        a = math.pi * i / 3 + .2
        cos, sin = math.cos(a), math.sin(a)
        line = max(1, int(r / 7))
        draw.line((x, y, x + cos * r, y + sin * r), fill=color, width=line)
        for turn in (.7, -.7):
            bx, by = x + cos * r * .55, y + sin * r * .55
            draw.line((bx, by, bx + math.cos(a + turn) * r * .34, by + math.sin(a + turn) * r * .34), fill=color, width=line)


def studio(samples):
    s = reset((170, 165, 220), .95)
    s.cycles.samples = samples
    sun((42, 0, 25), 2.8, (1, .96, .88))
    area((-26, -20, 18), (0, 0, 10), 4000, 10, (1, .5, .8))
    area((26, 8, 26), (0, 0, 10), 7000, 8, (.4, .85, 1))


def flat_camera(target, az, el, across):
    cam = camera(target, 200, az, el)
    cam.data.type, cam.data.ortho_scale = "ORTHO", across


def shot(path, w, h):
    render(path, w, h, True)
    im = Image.open(path).convert("RGBA")
    os.remove(path)
    return im


def pixels(draw, text, x, y, s, color):
    for cx, cz, _ in cells(text):
        draw.rectangle((x + cx * s, y + (6 - cz) * s, x + (cx + 1) * s - 1, y + (7 - cz) * s - 1), fill=color)


def make(out, scale, samples):
    n = int(1024 * scale)
    az, el, mid, across = VIEW
    studio(samples)
    nexus()
    flat_camera((0, 0, mid), az, el, across)
    hero = shot(f"{out}/.hero.png", n, n)
    inner, outer, ray = BACK

    em = sunburst(n, n, n * .5, n * .5, inner, outer, ray)
    em.alpha_composite(spikes((n, n), n * .5, n * .5, n * .3, n * .49, 16, (170, 226, 255, 255), 3))
    em.alpha_composite(spikes((n, n), n * .5, n * .5, n * .24, n * .38, 16, (240, 252, 255, 255), 5))
    em.alpha_composite(flare((n, n), n * .5, n * .5, n * .46, (70, 170, 255)))
    em.alpha_composite(cut_out(hero, n * .01, n * .018, GLOW))
    em.alpha_composite(flare((n, n), n * .5, n * .5, n * .13, (255, 255, 255)))
    d = ImageDraw.Draw(em, "RGBA")
    for x, y, r in ((.09, .09, .06), (.91, .1, .045), (.07, .9, .045), (.92, .91, .062), (.04, .5, .026), (.96, .46, .03)):
        flake(d, x * n, y * n, r * n, (235, 250, 255, 235))
    em = bloom(em, n * .02, .28).convert("RGB")
    em.save(f"{out}/freezingnexus-emblem-1024.png")
    em.resize((512, 512), Image.LANCZOS).save(f"{out}/freezingnexus-emblem-512.png")

    # cover: the name in real voxels on one line, the emblem's subject on the right
    w, h = int(1440 * scale), int(456 * scale)
    studio(samples)
    word("FREEZING", (-width("FREEZING") / 2, 0, 9.2), 1.0, ICE, 2.6)
    word("NEXUS", (-width("NEXUS") / 2, 0, 0), 1.0, DEEP, 2.6)
    flat_camera((0, 0, 8.1), -7, 14, max(width("FREEZING") * 1.09, 18.5 * w * .7 / (h * .76)))
    name = shot(f"{out}/.name.png", int(w * .7), int(h * .76))

    cov = sunburst(w, h, w * .84, h * .5, inner, outer, ray, 18)
    d = ImageDraw.Draw(cov, "RGBA")
    rnd = random.Random(11)
    for _ in range(46):  # loose voxels drifting behind the name
        x, y, size = rnd.uniform(0, w), rnd.uniform(0, h), rnd.uniform(5, 16) * scale
        d.rounded_rectangle((x, y, x + size, y + size), size * .2,
                            fill=(*rnd.choice(((90, 180, 255), inner, (255, 255, 255))), rnd.randint(40, 100)))
    for _ in range(16):
        flake(d, rnd.uniform(0, w * .72), rnd.uniform(0, h), rnd.uniform(7, 20) * scale, (220, 244, 255, rnd.randint(90, 180)))
    part = hero.crop(hero.getbbox())
    k = h * .93 / part.height
    part = part.resize((int(part.width * k), int(part.height * k)), Image.LANCZOS)
    cx = w * .845
    cov.alpha_composite(spikes((w, h), cx, h * .5, h * .34, h * .56, 16, (170, 226, 255, 255), 3))
    cov.alpha_composite(flare((w, h), cx, h * .5, h * .7, (170, 245, 255)))
    layer = Image.new("RGBA", (w, h))
    layer.alpha_composite(part, (int(cx - part.width / 2), int(h * .035)))
    cov.alpha_composite(cut_out(layer, h * .012, h * .022, GLOW))
    layer = Image.new("RGBA", (w, h))
    layer.alpha_composite(name, (int(w * .004), int(h * .02)))
    cov.alpha_composite(cut_out(layer, h * .022, h * .035, GLOW))

    s = max(1, int(4 * scale))
    tw = width(TAGLINE) * s
    tx, ty = int(w * .354 - tw / 2), int(h * .83)
    d = ImageDraw.Draw(cov)
    d.rounded_rectangle((tx - 7 * s, ty - 4 * s, tx + tw + 7 * s, ty + 11 * s), 6 * s, fill=INK, outline=(150, 226, 255), width=s)
    pixels(d, TAGLINE, tx, ty, s, (226, 250, 255))
    bloom(cov, w * .008, .3).convert("RGB").save(f"{out}/freezingnexus-cover-1440x456.png")
    banner(out, hero, name, scale)


def banner(out, hero, name, scale):
    """YouTube channel art. Only the middle 1235x338 shows on every screen, so everything that
    matters stays in it; the frost around it is for desktops and TVs."""
    w, h = int(2048 * scale), int(1152 * scale)
    inner, outer, ray = BACK
    im = sunburst(w, h, w * .5, h * .5, inner, outer, ray, 20)
    d = ImageDraw.Draw(im, "RGBA")
    rnd = random.Random(21)
    safe = (w * .19, h * .34, w * .81, h * .66)
    def clear(x, y):
        return not (safe[0] < x < safe[2] and safe[1] < y < safe[3])
    for _ in range(150):
        x, y, size = rnd.uniform(0, w), rnd.uniform(0, h), rnd.uniform(5, 20) * scale
        if clear(x, y):
            d.rounded_rectangle((x, y, x + size, y + size), size * .2,
                                fill=(*rnd.choice(((90, 180, 255), inner, (255, 255, 255))), rnd.randint(50, 130)))
    for _ in range(46):
        x, y = rnd.uniform(0, w), rnd.uniform(0, h)
        if clear(x, y):
            flake(d, x, y, rnd.uniform(10, 40) * scale, (225, 246, 255, rnd.randint(100, 210)))
    step = int(32 * scale)  # voxel icicles from the top, a snowdrift along the bottom
    for i in range(w // step + 1):
        x = i * step
        for top, long in ((True, rnd.choice((1, 1, 1, 2, 2, 3))), (False, rnd.choice((1, 2, 2, 3)))):
            for j in range(long):
                y = j * step if top else h - (j + 1) * step
                edge = j == long - 1
                color = (236, 250, 255) if edge != top else ((150, 214, 255) if top else (196, 232, 255))
                if top and edge:
                    color = (236, 250, 255)
                d.rounded_rectangle((x + 1, y + 1, x + step - 1, y + step - 1), step * .16, fill=(*color, 235 if edge else 150))

    def fit(picture, wide, tall):
        part = picture.crop(picture.getbbox())
        k = min(wide / part.width, tall / part.height)
        return part.resize((int(part.width * k), int(part.height * k)), Image.LANCZOS)

    def place(part, x, y, line, soft):
        layer = Image.new("RGBA", (w, h))
        layer.alpha_composite(part, (int(x - part.width / 2), int(y)))
        im.alpha_composite(cut_out(layer, line * scale, soft * scale, GLOW))

    cx, cy = w * .722, h * .5
    im.alpha_composite(spikes((w, h), cx, cy, 140 * scale, 220 * scale, 16, (170, 226, 255, 255), 3))
    im.alpha_composite(flare((w, h), cx, cy, 270 * scale, (170, 245, 255)))
    emblem = fit(hero, 340 * scale, 320 * scale)
    place(emblem, cx, cy - emblem.height / 2, 4, 8)
    title = fit(name, 800 * scale, 256 * scale)
    place(title, w * .405, 411 * scale, 7, 10)

    s = max(1, int(5 * scale))
    tw = width(TAGLINE) * s
    tx, ty = int(w * .405 - tw / 2), int(688 * scale)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((tx - 5 * s, ty - 2 * s, tx + tw + 5 * s, ty + 9 * s), 5 * s, fill=INK, outline=(150, 226, 255), width=s)
    pixels(d, TAGLINE, tx, ty, s, (226, 250, 255))
    bloom(im, w * .006, .25).convert("RGB").save(f"{out}/freezingnexus-youtube-2048x1152.png")


if __name__ == "__main__":
    args = sys.argv[1:]
    os.makedirs(args[0], exist_ok=True)
    make(args[0], float(args[1]) if len(args) > 1 else 1, int(args[2]) if len(args) > 2 else 64)
