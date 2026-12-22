"""Roblox community art for the studio behind the games: an emblem and a cover photo per name.
  python art/source/community.py <out dir> [name ...] [scale] [samples]
Needs bpy, numpy and Pillow. Scale and samples are for quick drafts."""
import math, os, random, sys
from PIL import Image, ImageDraw
from render import add_toy, area, box, camera, mat, render, reset, sun
from store import bloom, coin, crumbs, cut_out, group, spikes, sunburst, INK

# 5x7 pixel letters, one string per row
FONT = {k: v.split() for k, v in {
    "A": "01110 10001 10001 11111 10001 10001 10001", "B": "11110 10001 10001 11110 10001 10001 11110",
    "C": "01111 10000 10000 10000 10000 10000 01111", "D": "11110 10001 10001 10001 10001 10001 11110",
    "E": "11111 10000 10000 11110 10000 10000 11111", "F": "11111 10000 10000 11110 10000 10000 10000",
    "G": "01111 10000 10000 10111 10001 10001 01111", "I": "11111 00100 00100 00100 00100 00100 11111",
    "K": "10001 10010 10100 11000 10100 10010 10001", "L": "10000 10000 10000 10000 10000 10000 11111",
    "M": "10001 11011 10101 10101 10001 10001 10001", "N": "10001 11001 11001 10101 10011 10011 10001",
    "O": "01110 10001 10001 10001 10001 10001 01110", "P": "11110 10001 10001 11110 10000 10000 10000",
    "R": "11110 10001 10001 11110 10100 10010 10001", "S": "01111 10000 10000 01110 00001 00001 11110",
    "T": "11111 00100 00100 00100 00100 00100 00100", "U": "10001 10001 10001 10001 10001 10001 01110",
    "W": "10001 10001 10001 10101 10101 11011 10001", "X": "10001 10001 01010 00100 01010 10001 10001", "Y": "10001 10001 01010 00100 00100 00100 00100",
    "1": "00100 01100 00100 00100 00100 00100 01110", "+": "00000 00100 00100 11111 00100 00100 00000",
    " ": "000 000 000 000 000 000 000", ".": "0 0 0 1 0 0 0",
}.items()}
SUN = [(255, 244, 120), (255, 226, 60), (255, 200, 40), (255, 166, 40), (255, 128, 60), (255, 96, 110), (255, 74, 160)]
ICE = [(255, 255, 255), (232, 250, 255), (196, 240, 255), (150, 226, 255), (108, 206, 255), (80, 178, 255), (70, 146, 250)]
MINT = [(230, 255, 170), (190, 250, 110), (130, 236, 100), (72, 216, 130), (40, 196, 170), (30, 170, 196), (40, 140, 210)]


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


def disc(radius, z0, z1, color, inner=0, kind="Plastic"):
    n = int(radius) + 1
    for i in range(-n, n + 1):
        for j in range(-n, n + 1):
            d = math.hypot(i, j)
            if inner <= d <= radius:
                for k in range(z0, z1):
                    if k == z1 - 1 or d > radius - 1.6:  # only what shows
                        cube(i, j, k, color, kind)


def ball(center, radius, seed, tones):
    rnd = random.Random(seed)
    n = int(radius) + 1
    pts = {(i, j, k) for i in range(-n, n + 1) for j in range(-n, n + 1) for k in range(-n, n + 1)
           if math.sqrt(i * i + j * j + k * k) <= radius}
    for i, j, k in sorted(pts):
        if not all(p in pts for p in ((i + 1, j, k), (i - 1, j, k), (i, j + 1, k), (i, j - 1, k), (i, j, k + 1), (i, j, k - 1))):
            cube(center[0] + i, center[1] + j, center[2] + k, rnd.choice(tones))


# emblem subjects ---------------------------------------------------------------


def block(x0, x1, y0, y1, z0, z1, color, round_=True, kind="Plastic"):
    """A solid lump of voxels, shell only, with its long edges knocked off."""
    for x in range(x0, x1):
        for y in range(y0, y1):
            for z in range(z0, z1):
                edges = (x in (x0, x1 - 1)) + (y in (y0, y1 - 1)) + (z in (z0, z1 - 1))
                if edges and not (round_ and edges >= 2):
                    cube(x, y, z, color, kind)


# emblem subjects ---------------------------------------------------------------


def capy():
    """A very calm capybara, an orange balanced on its head, a gear for a seat."""
    fur, dark, snout, ink = (196, 128, 72), (132, 80, 48), (156, 96, 58), (34, 22, 30)
    flat_gear(-3, 11.5, 8, 3, (30, 190, 230), (120, 232, 255), .2, tooth=3.6)
    block(-7, 7, -3, 11, 0, 10, fur)  # body
    for x in (-7, 3):
        block(x, x + 4, -6, -1, 0, 3, dark)  # front paws
    block(-7, 7, -7, 3, 8, 17, fur)  # head
    block(-5, 5, -12, -6, 7, 13, snout)  # the big blunt muzzle
    for x in (-3, 2):
        cube(x, -12.4, 11, ink)  # nostrils
    for x in (-2, -1, 0, 1):
        cube(x, -12.4, 8, ink)  # mouth
    for x in (-6, -5, 4, 5):
        cube(x, -7.4, 14, ink)  # sleepy eyes: one flat line each
    for x in (-7, 5):
        block(x, x + 2, -2, 1, 17, 20, dark, False)  # ears
        cube(x + .5, -2.4, 18, (255, 140, 160))
    for x in (-6, -5, 4, 5):
        cube(x, -7.3, 12, (255, 128, 140))  # blush
    ball((0, -2, 19), 2.9, 1, [(255, 150, 30)] * 4 + [(255, 184, 60)])
    cube(0, -2, 22.4, (110, 70, 40))
    for x in (1, 2):
        cube(x, -2, 22.6, (90, 220, 90))
    rnd = random.Random(8)
    for x, y, z, r in ((-11.5, -5, 14, 1.7), (11.5, -4, 17, 1.5), (10.6, -7, 6, 1.3)):
        coin((x, y, z), r, rnd)
    crumbs([(-9.6, -4, 20, 1.2), (9, -3, 22.5, 1.0), (-12, -3, 7, .9)], [(80, 225, 255), (255, 214, 60), (255, 90, 200)], 9)


def rod(a, b, size, color, kind="Plastic"):
    steps = max(1, int(math.dist(a, b) / (size * 1.25)))
    for n in range(1, steps):
        o = box((-size / 2,) * 3, (size,) * 3, mat(color, kind), bevel=.1 * size)
        o.location = [p + (q - p) * n / steps for p, q in zip(a, b)]


def nexus():
    """One glowing core wired to six nodes: everything connects here."""
    c = (0, 0, 12)
    for i in range(-4, 5):
        for j in range(-4, 5):
            for k in range(-4, 5):
                m = abs(i) + abs(j) + abs(k)
                if 6 <= m <= 7:
                    cube(i, j, c[2] + k, ((190, 250, 255), (80, 220, 255), (30, 160, 240), (60, 100, 220))[(i > 0) + 2 * (k < 0)])
    cube(0, -6.4, 12, (255, 255, 255), "Neon")
    tones = [(255, 74, 170), (255, 214, 60), (150, 240, 90), (190, 120, 255), (255, 150, 36), (80, 160, 255)]
    for n, color in enumerate(tones):
        a = math.tau * n / 6 + math.pi / 2
        end = (12.4 * math.cos(a), 0, c[2] + 12.4 * math.sin(a))
        nxt = (12.4 * math.cos(a + math.tau / 6), 0, c[2] + 12.4 * math.sin(a + math.tau / 6))
        rod(c, end, 1.2, (255, 255, 255))
        rod(end, nxt, .7, (130, 170, 255))
        x, z = round(end[0]), round(end[2])
        block(x - 2, x + 3, -2, 3, z - 2, z + 3, color)


def flat_gear(z, radius, teeth, thick, color, hub, turn, tooth=2.4):
    """A gear lying flat, so gears can be stacked like a tower."""
    n = int(radius + 3)
    for i in range(-n, n + 1):
        for j in range(-n, n + 1):
            d, a = math.hypot(i, j), math.atan2(j, i) + turn
            out = radius + (tooth if math.cos(a * teeth) > .2 else 0)
            if d <= out:
                for k in range(thick):
                    if k == thick - 1 or d > radius - 1.8:
                        cube(i, j, z + k, hub if d < radius * .55 and k == thick - 1 else color)


def cogstack():
    """A big gold cog with a tower of blocks stacking up out of it."""
    flat_gear(0, 10, 8, 4, (255, 172, 30), (255, 214, 60), .39, tooth=4)
    disc(5.4, 4, 5, (124, 82, 232))
    z = 5
    for size, color, turn in ((7.6, (255, 74, 160), 0), (6.2, (24, 184, 232), 22), (5, (120, 226, 80), 44), (3.9, (170, 110, 255), 66)):
        o = box((-size / 2,) * 3, (size, size, size * .78), mat(color), bevel=size * .1)
        o.location, o.rotation_euler = (0, 0, z + size * .39), (0, 0, math.radians(turn))
        z += size * .78 + .25
    o = box((-1.6,) * 3, (3.2,) * 3, mat((255, 232, 90), "Neon"), bevel=.4)
    o.location, o.rotation_euler = (0, 0, z + 3), (.6, .62, .5)
    rnd = random.Random(3)
    for x, y, zz, r in ((-10.5, -3, 16, 1.8), (10.4, -4, 13, 1.5), (8, -3, 22.5, 1.3)):
        coin((x, y, zz), r, rnd)
    crumbs([(-7.6, -3, 22, 1.2), (11.5, -2, 19.5, 1.0), (-12, -2, 9.5, 1.0)], [(150, 240, 90), (255, 214, 60), (80, 225, 255)], 6)


# the three brands --------------------------------------------------------------

BRANDS = {
    "capy_nexus": dict(words=("CAPY", "NEXUS"), ramps=(SUN, ICE), hero=capy, view=(30, 20, 9.4, 36),
                       back=((255, 200, 120), (92, 38, 140), (255, 110, 130)), star=(255, 240, 130), glow=(255, 150, 60)),
    "nexus_forge": dict(words=("NEXUS", "FORGE"), ramps=(ICE, SUN), hero=nexus, view=(14, 14, 12, 35),
                        back=((110, 120, 255), (16, 12, 62), (60, 50, 170)), star=(90, 120, 255), glow=(70, 230, 255)),
    "cogstack": dict(words=("COG", "STACK"), ramps=(SUN, MINT), hero=cogstack, view=(18, 27, 11.6, 34),
                     back=((150, 250, 210), (12, 66, 100), (30, 150, 160)), star=(255, 236, 90), glow=(80, 255, 200)),
}
TAGLINE = "SIMULATORS . CLICKERS . INCREMENTALS . AUTOMATION"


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


def make(key, out, scale, samples):
    b = BRANDS[key]
    n = int(1024 * scale)
    az, el, mid, across = b["view"]
    studio(samples)
    b["hero"]()
    flat_camera((0, 0, mid), az, el, across)
    hero = shot(f"{out}/.hero.png", n, n)
    inner, outer, ray = b["back"]

    em = sunburst(n, n, n * .5, n * .46, inner, outer, ray)
    em.alpha_composite(spikes((n, n), n * .5, n * .48, n * .29, n * .45, 14, (*b["star"], 255), 3))
    em.alpha_composite(cut_out(hero, n * .012, n * .02, b["glow"]))
    em = bloom(em, n * .02, .3).convert("RGB")
    em.save(f"{out}/{key}-emblem-1024.png")
    em.resize((512, 512), Image.LANCZOS).save(f"{out}/{key}-emblem-512.png")

    # cover: name in real voxels on the left, the emblem's subject on the right
    w, h = int(1440 * scale), int(456 * scale)
    studio(samples)
    top, low = b["words"]
    big = 1.0
    word(top, (-width(top) / 2, 0, 9.2), big, b["ramps"][0])
    word(low, (-width(low) / 2, 0, 0), big, b["ramps"][1])
    span = max(width(top), width(low))
    flat_camera((0, 0, 8.1), -9, 13, max(span * 1.09, 19 * w / h))
    name = shot(f"{out}/.name.png", int(w * .64), int(h * .8))

    cov = sunburst(w, h, w * .8, h * .5, inner, outer, ray, 18)
    d = ImageDraw.Draw(cov, "RGBA")
    rnd = random.Random(11)
    for _ in range(46):  # loose voxels drifting behind the name
        x, y, s = rnd.uniform(0, w), rnd.uniform(0, h), rnd.uniform(5, 17) * scale
        d.rounded_rectangle((x, y, x + s, y + s), s * .2, fill=(*rnd.choice((b["star"], inner, (255, 255, 255))), rnd.randint(50, 120)))
    part = hero.crop(hero.getbbox())
    k = h * .92 / part.height
    part = part.resize((int(part.width * k), int(part.height * k)), Image.LANCZOS)
    hx, hy = int(w * .815 - part.width / 2), int(h * .04)
    cov.alpha_composite(spikes((w, h), w * .815, h * .5, h * .34, h * .54, 14, (*b["star"], 255), 5))
    layer = Image.new("RGBA", (w, h))
    layer.alpha_composite(part, (hx, hy))
    cov.alpha_composite(cut_out(layer, h * .014, h * .025, b["glow"]))
    layer = Image.new("RGBA", (w, h))
    layer.alpha_composite(name, (int(w * .012), int(h * .0)))
    cov.alpha_composite(cut_out(layer, h * .022, h * .03, b["glow"]))

    s = max(1, int(3 * scale))
    tw = width(TAGLINE) * s
    tx, ty = int(w * .332 - tw / 2), int(h * .85)
    d = ImageDraw.Draw(cov)
    d.rounded_rectangle((tx - 7 * s, ty - 4 * s, tx + tw + 7 * s, ty + 11 * s), 6 * s, fill=INK)
    pixels(d, TAGLINE, tx, ty, s, (255, 255, 255))
    cov = bloom(cov, w * .008, .25).convert("RGB")
    cov.save(f"{out}/{key}-cover-1440x456.png")


if __name__ == "__main__":
    args = sys.argv[1:]
    nums = [float(a) for a in args[1:] if a.replace(".", "").isdigit()]
    keys = [a for a in args[1:] if a in BRANDS] or list(BRANDS)
    os.makedirs(args[0], exist_ok=True)
    for key in keys:
        make(key, args[0], nums[0] if nums else 1, int(nums[1]) if len(nums) > 1 else 64)
        print("done", key)
