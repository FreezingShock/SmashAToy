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
    "W": "10001 10001 10001 10101 10101 11011 10001", "Y": "10001 10001 01010 00100 00100 00100 00100",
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


# emblem subjects ---------------------------------------------------------------


def button():
    """A pressed-to-pop arcade button with a gold +1 flying off it."""
    disc(10.4, 0, 2, (58, 44, 110))
    disc(10.4, 2, 3, (255, 214, 60), inner=8.8, kind="Neon")
    disc(8.2, 2, 5, (186, 24, 66))
    disc(7.6, 5, 6, (240, 52, 76))
    disc(5.6, 6, 7, (255, 92, 108))
    word("+1", (-width("+1") * 1.6 / 2, -1.4, 9.6), 1.6, SUN, 1.8)
    rnd = random.Random(4)
    for x, y, z, r in ((-10, -4, 14, 2.0), (10.6, -3, 9.4, 1.7), (9, -2, 21, 1.4), (-9.6, -3, 6.8, 1.5)):
        coin((x, y, z), r, rnd)
    crumbs([(-7.5, -3, 20.6, 1.2), (8, -4, 15.5, .9), (-11, -2, 10, .9), (11, -2, 17.8, 1.0), (3, -2, 23, .9)],
           [(80, 225, 255), (255, 90, 200), (150, 240, 90)], 6)


def gear(cx, cz, radius, teeth, color, hub, y=0.0, turn=0.0, thick=3):
    n = int(radius + 3)
    for i in range(-n, n + 1):
        for j in range(-n, n + 1):
            d, a = math.hypot(i, j), math.atan2(j, i) + turn
            out = radius + (2.1 if math.cos(a * teeth) > .15 else 0)
            if 1.7 < d <= out:
                c = hub if d < radius * .46 else color
                lift = -1 if radius * .26 < d < radius * .5 else 0
                for k in range(thick):
                    cube(cx + i, y + k + (lift if k == 0 else 0), cz + j, c)


def cogs():
    """Three meshed gears climbing: the automation machine."""
    gear(-3.5, 8, 8, 10, (255, 150, 36), (255, 214, 60))
    gear(8.6, 15.6, 5.2, 8, (40, 200, 235), (190, 245, 255), y=.6, turn=.2)
    gear(-5.6, 21.6, 3.8, 7, (255, 74, 170), (255, 180, 225), y=1.2, turn=.1)
    crumbs([(9, -3, 5, 2.2), (11.5, -2, 1.6, 1.4), (5.6, -3, 24.6, 1.5), (-13, -2, 17, 1.1), (13, -2, 23, .9)],
           [(150, 240, 90), (255, 214, 60), (190, 120, 255)], 3)


def ball(center, radius, seed):
    rnd = random.Random(seed)
    n = int(radius) + 1
    tones = [(255, 255, 255)] * 5 + [(214, 240, 255)] * 2 + [(166, 222, 255)]
    pts = {(i, j, k) for i in range(-n, n + 1) for j in range(-n, n + 1) for k in range(-n, n + 1)
           if math.sqrt(i * i + j * j + k * k) <= radius}
    for i, j, k in sorted(pts):
        if not all(p in pts for p in ((i + 1, j, k), (i - 1, j, k), (i, j + 1, k), (i, j - 1, k), (i, j, k + 1), (i, j, k - 1))):
            cube(center[0] + i, center[1] + j, center[2] + k, rnd.choice(tones))
    return pts


def snowball():
    """A rolling snowball that keeps getting bigger, with the toys' own eyes."""
    r, c = 8.6, (2, 0, 10)
    pts = ball(c, r, 2)
    front = {}
    for i, j, k in pts:
        front[i, k] = min(j, front.get((i, k), 99))
    def stick(i, k, color, out=.5):
        cube(c[0] + i, c[1] + front[i, k] - out, c[2] + k, color)
    for left in (-5, 2):  # 3 by 4 eyes, corners rounded off, the glint inside so it shows
        for i in range(3):
            for k in range(4):
                if not (i != 1 and k in (0, 3)):
                    stick(left + i, k - 1, (255, 255, 255) if (i, k) == (1, 2) else (26, 18, 52), .7)
    for i, k in ((-1, -3), (0, -3), (-2, -2), (1, -2)):
        stick(i, k, (26, 18, 52))
    for i in (-6, -5, 5, 6):
        stick(i, -2, (255, 130, 185))
    ball((-9.6, 1, 4.4), 3.4, 3)
    ball((-12.6, 2, 1.6), 1.8, 4)
    rnd = random.Random(8)
    for x, y, z, s in ((-9, -4, 15.5, 1.8), (13, -3, 4.4, 1.6), (11.6, -2, 19.4, 1.3)):
        coin((x, y, z), s, rnd)
    crumbs([(-6, -5, 21, 1.3), (-12, -2, 11, 1.0), (13.5, -2, 13, .9), (6, -5, 21.6, .9)],
           [(80, 225, 255), (255, 214, 60), (255, 90, 200)], 9)


# the three brands --------------------------------------------------------------

BRANDS = {
    "plus_one_works": dict(words=("PLUS ONE", "WORKS"), ramps=(SUN, ICE), hero=button, view=(14, 24, 10.4, 30.5),
                           back=((255, 130, 225), (64, 22, 172), (150, 60, 255)), star=(255, 236, 90), glow=(255, 60, 200)),
    "cogstack_studios": dict(words=("COGSTACK", "STUDIOS"), ramps=(SUN, ICE), hero=cogs, view=(16, 10, 13, 34),
                             back=((90, 226, 255), (24, 36, 120), (60, 110, 235)), star=(150, 240, 255), glow=(40, 220, 255)),
    "snowball_works": dict(words=("SNOWBALL", "WORKS"), ramps=(ICE, SUN), hero=snowball, view=(8, 10, 10.6, 31),
                           back=((140, 240, 220), (38, 40, 150), (60, 150, 225)), star=(255, 236, 90), glow=(90, 190, 255)),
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
