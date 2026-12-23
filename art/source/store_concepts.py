"""Test concepts for the Roblox page: thumbnails and icons that each try one idea.
  lune run tools/store_paint /tmp/galaxy.json boba_axolotl galaxy
  python art/source/store_concepts.py <out dir> /tmp/galaxy.json [scale] [samples]
Toys are rendered once each as cut-outs, then laid over flat backgrounds. Needs bpy, numpy, Pillow."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import store
from store import (GREEN, LIME, ORANGE, TOYS, area, box, bloom, camera, coin, crumbs, cut_out, group, hammer,
                   mat, render, reset, smashed_toy, spikes, sun, sunburst, add_toy, random)

FONT = "/usr/share/fonts/opentype/inter/Inter-Black.otf"
OUT, GALAXY = sys.argv[1], sys.argv[2]
SCALE = float(sys.argv[3]) if len(sys.argv) > 3 else 1
SAMPLES = int(sys.argv[4]) if len(sys.argv) > 4 else 48


def shot(name, build, target, dist, az=12, el=10, lens=70):
    """One subject on a clear background, cut to its own edges."""
    s = reset((185, 190, 235), .9)
    s.cycles.samples = SAMPLES
    sun((45, 0, 25), 2.8, (1, .97, .9))
    area((-30, -28, 30), (0, 0, 10), 8000, 12, (1, .75, .9))
    area((30, 10, 34), (0, 0, 10), 11000, 10, (.55, .85, 1))
    build()
    camera(target, dist, az, el, lens)
    path = f"{OUT}/.{name}.png"
    n = int(1400 * SCALE)
    render(path, n, n, True)
    im = Image.open(path).convert("RGBA")
    os.remove(path)
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox())


def eyes(name):
    d = json.load(open(f"{TOYS}/{name}.json"))["palette"]
    return [c["color"] for c in d if max(c["color"]) < 70 or min(c["color"]) > 235]


def broken(name="dozer_dino"):
    """The toy burst open, its gold Core showing."""
    smashed_toy(name, hit=(8, -3, 10), reach=10.5, power=7, seed=6, keep=eyes(name),
                lift=(16, (-2, -1, 4), (14, -20, 8)))
    box((-2, -7.5, 6.5), (4, 4, 4), mat((255, 200, 30), "Neon"), bevel=.4)
    rnd = random.Random(5)
    for x, z, r in ((-13, 3, 1.6), (12, 5, 1.8), (-11, 17, 1.3), (13, 16, 1.4), (-5, 1, 1.5), (7, 0, 1.3)):
        coin((x, -6, z), r, rnd)


def kid():
    """An original blocky player swinging the starter hammer: the game's own action."""
    skin, shirt, legs, cap = mat((255, 200, 150)), mat((255, 80, 180)), mat((50, 190, 90)), mat((255, 200, 30))
    ink, white, mouth = mat((25, 18, 45)), mat((255, 255, 255)), mat((150, 30, 60))
    for x in (-3.2, .2):
        box((x, -1.5, 0), (3, 3, 6), legs, .3)
    box((-4, -2, 6), (8, 4, 7), shirt, .4)
    box((-3.5, -3.5, 13), (7, 7, 6.5), skin, .6)
    box((-3.8, -3.6, 18.6), (7.6, 7.6, 2.4), cap, .8)
    box((-2.6, -5.8, 18.6), (5.2, 2.6, .8), cap, .3)  # cap brim
    box((-1, -1, 20.8), (2, 2, 1), shirt, .4)
    for x in (-2.3, .9):
        box((x, -3.8, 16), (1.4, .5, 1.8), ink, .1)
        box((x + .7, -3.95, 17), (.5, .3, .6), white, .05)
    box((-1.6, -3.8, 13.9), (3.2, .5, 1.4), mouth, .2)
    group(lambda: box((0, -1.3, -1.3), (8.5, 2.6, 2.6), skin, .4), (3.5, -1, 11.5), (0, -38, 0))
    group(lambda: box((-2.6, -1.3, -6), (2.6, 2.6, 6.5), shirt, .4), (-4, 0, 12.5), (0, 25, 0))
    hammer((17.9, -1, 24.4), (0, 45, 180), .75)  # grip in the raised hand


def claw(name="sir_quackers"):
    """The claw lifting a prize."""
    steel, pink = mat((200, 210, 235), "Metal"), mat((245, 70, 160))
    add_toy(f"{TOYS}/{name}.json")
    d = json.load(open(f"{TOYS}/{name}.json"))["grid"]
    top, half = d[1], d[0] / 2
    box((-1, -1, top + 5), (2, 2, 16), steel, .3)
    box((-4, -4, top + 2), (8, 8, 4), pink, 1)
    for side in (-1, 1):
        box((side * 4 if side > 0 else -half - 2, -1.2, top + 2), (half - 2, 2.4, 1.8), steel, .4)
        x = side * (half + .6) - 1
        box((x, -1.2, top - 8), (2, 2.4, 11), steel, .4)
        box((x - side * 2.4, -1.2, top - 9.5), (3, 2.4, 2), pink, .4)


def place(back, im, cx, bottom, height, glow=(255, 255, 255)):
    """Lay a cut-out with its ink line, `height` and position as shares of the canvas."""
    w, h = back.size
    ht = int(h * height)
    im = im.resize((max(1, im.width * ht // im.height), ht), Image.LANCZOS)
    pad = int(h * .05)
    big = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2))
    big.alpha_composite(im, (pad, pad))
    big = cut_out(big, h * .009, h * .016, glow)
    layer = Image.new("RGBA", back.size)
    layer.paste(big, (int(w * cx) - big.width // 2, int(h * bottom) - ht - pad))
    back.alpha_composite(layer)


def words(back, text, cx, cy, size, fill=(255, 225, 40), tilt=0):
    w, h = back.size
    font = ImageFont.truetype(FONT, int(h * size))
    line = max(2, int(h * size * .13))
    box_ = font.getbbox(text, stroke_width=line)
    im = Image.new("RGBA", (box_[2] - box_[0] + line * 2, box_[3] - box_[1] + line * 3))
    d = ImageDraw.Draw(im)
    for dy, col in ((line, store.INK), (0, fill)):
        d.text((line - box_[0], line - box_[1] + dy), text, font=font, fill=col, stroke_width=line, stroke_fill=store.INK)
    im = im.rotate(tilt, Image.BICUBIC, expand=True)
    layer = Image.new("RGBA", back.size)
    layer.paste(im, (int(w * cx) - im.width // 2, int(h * cy) - im.height // 2))
    back.alpha_composite(layer)


def arrow(back, a, b, color=(255, 40, 60)):
    w, h = back.size
    a, b = np.array((a[0] * w, a[1] * h)), np.array((b[0] * w, b[1] * h))
    u = (b - a) / np.linalg.norm(b - a)
    n = np.array((-u[1], u[0]))
    r = h * .035
    neck = b - u * r * 2.6
    pts = [a + n * r, neck + n * r, neck + n * r * 2.3, b, neck - n * r * 2.3, neck - n * r, a - n * r]
    d = ImageDraw.Draw(back)
    pts = [tuple(p) for p in pts]
    d.line(pts + pts[:2], fill=store.INK, width=int(h * .022), joint="curve")
    d.polygon(pts, fill=color)


def sky(w, h, cx=.5, cy=.5, colors=((200, 245, 255), (20, 125, 235), (105, 205, 255))):
    return sunburst(w, h, w * cx, h * cy, *colors)


def star(back, cx, cy, r, seed=3):
    w, h = back.size
    back.alpha_composite(spikes(back.size, w * cx, h * cy, h * r * .6, h * r, 13, (255, 225, 50, 255), seed))
    back.alpha_composite(spikes(back.size, w * cx, h * cy, h * r * .45, h * r * .72, 13, (255, 255, 230, 255), seed + 2))


def save(im, name):
    im = bloom(im, im.height * .012, .25)
    path = f"{OUT}/{name}"
    im.convert("RGB").save(path)
    assert os.path.getsize(path) < 3e6, "Roblox takes pictures under 3 MB"
    print(path, im.size, flush=True)


# subjects, each rendered once ---------------------------------------------------
player = shot("kid", kid, (4, 0, 14), 82, 10, 8)
dino = shot("dino", lambda: add_toy(f"{TOYS}/dozer_dino.json"), (0, 0, 10), 75, 20, 12)
burst = shot("burst", broken, (0, 0, 11), 100, 8, 10)
plain = shot("plain", lambda: add_toy(f"{TOYS}/boba_axolotl.json"), (0, 0, 10), 75, 18, 10)
galaxy = shot("galaxy", lambda: add_toy(GALAXY), (0, 0, 10), 75, -18, 10)
grab = shot("claw", claw, (0, 0, 15), 118, 14, 8)

W, H = int(1920 * SCALE), int(1080 * SCALE)

t = sky(W, H, .66, .45)
star(t, .70, .42, .52)
place(t, dino, .68, .93, .80)
place(t, player, .31, .96, .84)
words(t, "SMASH IT!", .30, .13, .15, tilt=5)
save(t, "A-big-hit.png")

t = sky(W, H, .26, .5)
right = sky(W, H, .76, .5, ((255, 250, 190), (235, 90, 20), (255, 180, 40)))
mask = Image.new("L", (W, H))
ImageDraw.Draw(mask).polygon([(W * .50, 0), (W, 0), (W, H), (W * .42, H)], fill=255)
t.paste(right, (0, 0), mask)
ImageDraw.Draw(t).line([(W * .50, -5), (W * .42, H + 5)], fill=(255, 255, 255, 255), width=int(H * .018))
place(t, dino, .22, .93, .68)
place(t, burst, .73, .93, .72)
words(t, "WIN IT", .21, .13, .13, (255, 255, 255))
words(t, "SMASH IT", .74, .13, .13)
arrow(t, (.37, .55), (.54, .50))
save(t, "B-before-after.png")

t = sky(W, H, .72, .5, ((220, 120, 255), (30, 10, 80), (120, 50, 220)))
star(t, .73, .52, .46, 9)
place(t, plain, .22, .92, .56)
place(t, galaxy, .73, .95, .78, (255, 90, 230))
words(t, "PLAIN", .22, .29, .09, (255, 255, 255))
words(t, "GALAXY  1 in 4,000", .50, .10, .12)
arrow(t, (.36, .62), (.53, .55))
save(t, "C-rare-pull.png")

t = sky(W, H, .5, .45, ((255, 235, 250), (190, 30, 140), (255, 90, 200)))
place(t, grab, .64, 1.02, 1.0)
words(t, "GRAB IT!", .24, .34, .16, tilt=6)
words(t, "THEN SMASH IT", .27, .56, .085, (255, 255, 255), tilt=6)
save(t, "D-claw-grab.png")

# icons: one subject, no words, must read at 150 px -------------------------------
n = int(1024 * SCALE)
i = sky(n, n, .5, .5)
star(i, .6, .42, .55)
place(i, dino, .50, 1.04, .92)
save(i, "icon-A-whole-toy.png")

i = sky(n, n, .5, .5, ((255, 250, 190), (235, 70, 20), (255, 170, 40)))
place(i, burst, .5, .96, .88)
save(i, "icon-B-core-burst.png")

i = sky(n, n, .5, .5, ((220, 120, 255), (30, 10, 80), (120, 50, 220)))
star(i, .5, .48, .52, 9)
place(i, galaxy, .5, 1.02, .94, (255, 90, 230))
save(i, "icon-C-galaxy.png")

# contact sheet at the small sizes players see
names = ["A-big-hit", "B-before-after", "C-rare-pull", "D-claw-grab"]
sheet = Image.new("RGB", (1000, 800), (25, 25, 28))
d = ImageDraw.Draw(sheet)
for k, name in enumerate(names):
    x, y = 20 + (k % 2) * 490, 20 + (k // 2) * 300
    sheet.paste(Image.open(f"{OUT}/{name}.png").resize((470, 264), Image.LANCZOS), (x, y))
    d.text((x, y + 268), name, fill="white")
for k, name in enumerate(["icon-A-whole-toy", "icon-B-core-burst", "icon-C-galaxy"]):
    im = Image.open(f"{OUT}/{name}.png")
    sheet.paste(im.resize((150, 150), Image.LANCZOS), (20 + k * 250, 625))
    sheet.paste(im.resize((48, 48), Image.LANCZOS), (180 + k * 250, 727))
sheet.save(f"{OUT}/contact-sheet.png")
