"""Everything done to a thumbnail after the 3D render (system Python, needs Pillow and numpy).

python finish.py finishes/<recipe>.json --shot <shot folder> --out thumb.png
python finish.py finishes/<recipe>.json --render shot.png --mask shot-mask.png --out thumb.png
python finish.py finishes/<split recipe>.json --shot <weak> --shot <strong> --out thumb.png

The recipe names a look and what goes on top. Every position is in pixels of a 1920x1080 frame.

A shot folder (the best input) holds 1920x1080 layers and shot.json:
  {"layers": [{"file": "back.png", "role": "back"}, ... back to front; roles back, scenery, toy, player, front],
   "faces": [[x0, y0, x1, y1]], "focus": [...],   boxes words must not cover
   "words_room": [...]}                           boxes left free for words
A flat render can bring a mask instead: red = player and tool, green = toy or main object, blue = loose
things in front (outline.subject_mask writes it). With neither, the grade, words and stickers still work;
the background blur, glow, outlines and words-behind are skipped."""
import argparse
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import outline  # noqa: E402
import title  # noqa: E402

W, H = 1920, 1080
FONT = os.path.join(HERE, "fonts", "LuckiestGuy-Regular.ttf")
COIN = os.path.join(HERE, "stickers", "coin.png")  # the game's own coin icon
INK = (22, 10, 46)
# Roblox lays the player count and other metadata over the bottom of a tile
SAFE_BOTTOM = 0.86
PHONE = 360  # pixels wide, about one tile on a phone
MIN_CAP = 20  # caption letters shorter than this at PHONE width do not read

# how the picture itself is treated
LOOKS = {
    "none": {},
    "punchy": {"saturation": 1.18, "contrast": 1.08, "brightness": 1.02, "bg_blur": 5, "bg_brightness": 0.9,
               "bg_saturation": 1.1, "vignette": 0.22, "bloom": 0.22, "sharpen": 70},
    "bright": {"saturation": 1.22, "contrast": 1.04, "brightness": 1.1, "bg_blur": 3, "bg_brightness": 1.08,
               "bloom": 0.3, "sharpen": 60},
    "spotlight": {"saturation": 1.2, "contrast": 1.12, "bg_blur": 9, "bg_brightness": 0.62, "bg_saturation": 0.9,
                  "vignette": 0.42, "bloom": 0.3, "sharpen": 80},
}
# caption colours; a fill of two colours runs top to bottom
RAINBOW = [(255, 70, 70), (255, 160, 20), (255, 232, 30), (80, 224, 60), (40, 190, 255), (190, 100, 255)]
STYLES = {
    # the look most games in marketing/research use: white, a very thick black edge, no second rim
    "shout": {"fill": (255, 255, 255), "ink": (8, 6, 14), "rim": (8, 6, 14), "rim_width": 6},
    "rainbow": {"fill": (255, 255, 255), "ink": (8, 6, 14), "rim": (255, 255, 255), "rainbow": True},
    "yellow": {"fill": (255, 226, 26), "ink": INK, "rim": (255, 255, 255), "ink_width": 14, "rim_width": 10, "depth": 14},  # Nate's approved words
    # the game icon's word: gold from top to bottom, a thick dark line, a thick white one
    "icon": {"fill": [[255, 240, 60], [255, 176, 20]], "ink": INK, "rim": (255, 255, 255), "ink_width": 20, "rim_width": 20, "depth": 12},
    "money": {"fill": [[170, 255, 90], [24, 190, 40]], "ink": (6, 46, 20), "rim": (255, 255, 255)},
    "white": {"fill": (255, 255, 255), "ink": INK, "rim": INK, "rim_width": 4},
    "red": {"fill": [[255, 90, 70], [214, 8, 20]], "ink": (60, 0, 10), "rim": (255, 255, 255)},
    "fire": {"fill": [[255, 240, 90], [255, 82, 10]], "ink": (70, 8, 0), "rim": (255, 255, 255)},
    "blue": {"fill": [[130, 236, 255], [20, 130, 255]], "ink": (8, 22, 80), "rim": (255, 255, 255)},
}
OUTLINES = {"player": {"color": (255, 255, 255), "width": 24, "edge": 0},
            "object": {"color": (255, 30, 30), "width": 14, "edge": 0}}
TUCK = 5  # a cut-out is shrunk this much under its line, so no grey edge shows inside it


# masks and shapes -----------------------------------------------------------------

def grow(mask, r):
    """A round-edged thicker copy of an L mask."""
    if r < 1:
        return mask
    a = np.asarray(mask) > 110
    if not a.any():
        return mask
    out = outline.dilate(a, r)
    return Image.fromarray(out.astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(0.8))


def paint(canvas, colour, alpha):
    canvas.paste(Image.new("RGB", canvas.size, tuple(colour)), (0, 0), alpha)


def sticker(shape, colour, line=10, rim=(255, 255, 255), shadow=10):
    """An L shape as a flat sticker: colour, dark edge, white rim, soft drop shadow."""
    out = Image.new("RGBA", shape.size)
    inner = grow(shape, line)
    outer = grow(inner, line * 0.8)
    if shadow:
        drop = ImageChops.offset(outer, 0, shadow).filter(ImageFilter.GaussianBlur(shadow * 0.7))
        out.paste(Image.new("RGBA", shape.size, (0, 0, 0, 255)), (0, 0), drop.point(lambda v: v * 0.45))
    for m, c in ((outer, rim), (inner, INK), (shape, colour)):
        layer = Image.new("RGBA", shape.size, (*c, 0))
        layer.putalpha(m)
        out.alpha_composite(layer)
    return out


def polygon(points, size=(W, H)):
    """An antialiased filled polygon."""
    m = Image.new("L", (size[0] * 2, size[1] * 2))
    ImageDraw.Draw(m).polygon([(x * 2, y * 2) for x, y in points], fill=255)
    return m.resize(size, Image.LANCZOS)


# things laid on top -----------------------------------------------------------------

def arrow(spec):
    """A thick curved arrow from `from` to `to`; `bend` bows it to one side."""
    (x0, y0), (x1, y1) = spec["from"], spec["to"]
    width = spec.get("width", 62)
    dx, dy = x1 - x0, y1 - y0
    bend = spec.get("bend", 0.25)
    cx, cy = (x0 + x1) / 2 - dy * bend, (y0 + y1) / 2 + dx * bend
    pts = [((1 - t) ** 2 * x0 + 2 * (1 - t) * t * cx + t * t * x1,
            (1 - t) ** 2 * y0 + 2 * (1 - t) * t * cy + t * t * y1) for t in (i / 60 for i in range(61))]
    head = width * 2.1
    # the shaft stops where the head begins
    body = [p for p in pts if math.hypot(p[0] - x1, p[1] - y1) > head * 0.85] or pts[:2]
    left, right = [], []
    for i, (x, y) in enumerate(body):
        a, b = body[max(i - 1, 0)], body[min(i + 1, len(body) - 1)]
        tx, ty = b[0] - a[0], b[1] - a[1]
        n = math.hypot(tx, ty) or 1
        half = width / 2 * (0.45 + 0.55 * i / max(1, len(body) - 1))
        left.append((x - ty / n * half, y + tx / n * half))
        right.append((x + ty / n * half, y - tx / n * half))
    bx, by = body[-1]
    tx, ty = x1 - bx, y1 - by
    n = math.hypot(tx, ty) or 1
    tx, ty = tx / n, ty / n
    wing = head * 0.62
    shape = left + [(bx - ty * wing, by + tx * wing), (x1, y1), (bx + ty * wing, by - tx * wing)] + right[::-1]
    return sticker(polygon(shape), tuple(spec.get("color", (255, 30, 30))), line=9)


def star_points(x, y, outer, inner, n, seed=0, jitter=0.0, turn=0.0):
    rnd = random.Random(seed)
    out = []
    for i in range(n * 2):
        a = turn + i / (n * 2) * 2 * math.pi
        r = outer * (1 + rnd.uniform(-jitter, jitter)) if i % 2 == 0 else inner
        out.append((x + math.cos(a) * r, y + math.sin(a) * r))
    return out


def burst(canvas, spec):
    """Behind the subjects: an impact flash (`spikes`) or speed rays (`rays`)."""
    x, y = spec["at"]
    radius = spec.get("radius", 360)
    colour = tuple(spec.get("color", (255, 214, 30)))
    if spec.get("kind", "spikes") == "rays":
        rnd = random.Random(spec.get("seed", 1))
        m = Image.new("L", (W, H))
        d = ImageDraw.Draw(m)
        n = spec.get("count", 26)
        for i in range(n):
            a = (i + rnd.random() * 0.6) / n * 2 * math.pi
            half = rnd.uniform(0.012, 0.03)
            far = 2400
            d.polygon([(x + math.cos(a) * radius, y + math.sin(a) * radius),
                       (x + math.cos(a - half) * far, y + math.sin(a - half) * far),
                       (x + math.cos(a + half) * far, y + math.sin(a + half) * far)], fill=int(255 * spec.get("alpha", 0.35)))
        paint(canvas, colour, m.filter(ImageFilter.GaussianBlur(1)))
        return
    seed = spec.get("seed", 3)
    paint(canvas, colour, polygon(star_points(x, y, radius, radius * 0.5, 13, seed, 0.18)))
    paint(canvas, (255, 250, 205), polygon(star_points(x, y, radius * 0.68, radius * 0.36, 13, seed + 1, 0.18, 0.2)))


def sparks(spec):
    """Four-point glints scattered round a spot."""
    x, y = spec["at"]
    spread = spec.get("spread", 260)
    rnd = random.Random(spec.get("seed", 5))
    colour = tuple(spec.get("color", (255, 244, 160)))
    m = Image.new("L", (W * 2, H * 2))
    d = ImageDraw.Draw(m)
    for _ in range(spec.get("count", 12)):
        a, r = rnd.uniform(0, 2 * math.pi), spread * rnd.uniform(0.45, 1.0)
        s = spec.get("size", 36) * rnd.uniform(0.45, 1.25)
        pts = star_points((x + math.cos(a) * r) * 2, (y + math.sin(a) * r) * 2, s * 2, s * 0.36, 4)
        d.polygon(pts, fill=255)
    m = m.resize((W, H), Image.LANCZOS)
    out = Image.new("RGBA", (W, H))
    out.paste(Image.new("RGBA", (W, H), (*colour, 255)), (0, 0), grow(m, 5).filter(ImageFilter.GaussianBlur(9)))
    core = Image.new("RGBA", (W, H), (255, 255, 255, 0))
    core.putalpha(m)
    out.alpha_composite(core)
    return out


def coin(r):
    """One gold star coin, radius r, drawn at twice the size."""
    s = r * 4 + 16
    im = Image.new("RGBA", (s, s))
    d = ImageDraw.Draw(im)
    c, R = s / 2, r * 2
    for dy, fill in ((R * 0.14, (150, 84, 0)), (0, (255, 196, 20))):
        d.ellipse((c - R, c - R + dy, c + R, c + R + dy), fill=fill, outline=(90, 46, 0), width=max(3, R // 12))
    d.ellipse((c - R * 0.72, c - R * 0.72, c + R * 0.72, c + R * 0.72), fill=(255, 222, 60), outline=(196, 122, 0), width=max(2, R // 14))
    d.polygon(star_points(c, c, R * 0.48, R * 0.22, 5, turn=-math.pi / 2), fill=(214, 138, 0))
    d.arc((c - R * 0.86, c - R * 0.86, c + R * 0.86, c + R * 0.86), 195, 265, fill=(255, 255, 230), width=max(3, R // 9))
    return im.resize((s // 2, s // 2), Image.LANCZOS)


def coins(spec):
    """Coins at `at` [[x, y, radius, tilt]]; far (small) ones are blurred a little."""
    out = Image.new("RGBA", (W, H))
    for n, (x, y, r, *tilt) in enumerate(spec["at"]):
        angle = tilt[0] if tilt else (n * 47) % 70 - 35
        im = coin(int(r))
        im = im.resize((int(im.width * (0.72 + (n * 13 % 28) / 100)), im.height), Image.LANCZOS)
        im = im.rotate(angle, Image.BICUBIC, expand=True)
        if r < spec.get("blur_under", 34) or r > spec.get("blur_over", 90):
            im = im.filter(ImageFilter.GaussianBlur(3))
        out.alpha_composite(im, (int(x - im.width / 2), int(y - im.height / 2)))
    return out


def badge(spec):
    """A short word or symbol on a starburst or a pill."""
    x, y = spec["at"]
    r = spec.get("radius", 120)
    if spec.get("kind") == "key":  # a key prompt, such as E SELL
        font = ImageFont.truetype(FONT, int(r * 0.9))
        wide = int(font.getlength(spec["text"]))
        out = Image.new("RGBA", (W, H))
        d = ImageDraw.Draw(out)
        left, total = x - (r * 1.75 + wide) / 2, r * 1.75 + wide
        d.rounded_rectangle((left - r * 0.25, y - r * 0.8, left + total + r * 0.25, y + r * 0.8), r * 0.3,
                            fill=(20, 18, 28, 225), outline=(255, 255, 255), width=6)
        d.rounded_rectangle((left, y - r * 0.55, left + r * 1.1, y + r * 0.55), r * 0.22, fill=(255, 255, 255))
        d.text((left + r * 0.55, y), spec.get("key", "E"), font=font, fill=(20, 18, 28), anchor="mm")
        d.text((left + r * 1.4, y), spec["text"], font=font, fill=(255, 255, 255), anchor="lm")
        return out
    if spec.get("kind", "burst") == "pill":
        m = Image.new("L", (W, H))
        ImageDraw.Draw(m).rounded_rectangle((x - r * 1.5, y - r * 0.6, x + r * 1.5, y + r * 0.6), r * 0.6, fill=255)
    else:
        m = polygon(star_points(x, y, r * 1.18, r * 0.92, 14))
    out = sticker(m, tuple(spec.get("color", (255, 30, 30))), line=8)
    font = ImageFont.truetype(FONT, int(r * spec.get("text_size", 0.8)))
    look = {**title.DEFAULTS, **STYLES[spec.get("style", "white")], "ink_width": 8, "rim_width": 0, "depth": 6}
    im = title.word(spec["text"], font, look, 1.0)
    im = im.crop(im.getbbox()).rotate(spec.get("tilt", 8), Image.BICUBIC, expand=True)
    out.alpha_composite(im, (int(x - im.width / 2), int(y - im.height / 2)))
    return out


def word(text, font, look, scale):
    """title.word, or for `rainbow` the same letters each in the next colour."""
    im = title.word(text, font, look, scale)
    if not look.get("rainbow"):
        return im
    ink, rim, depth = (round(look[k] * scale) for k in ("ink_width", "rim_width", "depth"))
    pad = ink + rim + depth + 8
    box = font.getbbox(text)
    at = (pad - box[0], pad - box[1])
    d = ImageDraw.Draw(im)
    n = 0
    for i, letter in enumerate(text):
        if letter.strip():
            d.text((at[0] + font.getlength(text[:i]), at[1]), letter, font=font, fill=RAINBOW[n % len(RAINBOW)])
            n += 1
    return im


def with_icon(im, icon):
    """A picture (the coin) standing left of the word, a little taller than the letters."""
    pic = Image.open(COIN if icon == "coin" else icon).convert("RGBA")
    h = int(im.height * 0.98)
    pic = pic.resize((pic.width * h // pic.height, h), Image.LANCZOS)
    gap = -int(h * 0.04)
    out = Image.new("RGBA", (pic.width + gap + im.width, max(im.height, h)))
    out.alpha_composite(pic, (0, (out.height - h) // 2))
    out.alpha_composite(im, (pic.width + gap, (out.height - im.height) // 2))
    return out


def caption(spec):
    """One short word, placed by its `at` (centre) or in a `corner`. Returns (layer, cap height)."""
    style = STYLES[spec.get("style", "yellow")]
    look = {**title.DEFAULTS, "ink_width": 16, "depth": 16, "rim_width": 12, **style}
    look.update({k: spec[k] for k in ("fill", "ink", "rim", "ink_width", "rim_width", "depth") if k in spec})
    size = spec.get("size", 250)
    path = spec.get("font", FONT)
    while True:
        im = word(spec["text"], ImageFont.truetype(path, size), look, size / 250)
        if spec.get("icon"):
            im = with_icon(im.crop(im.getbbox()), spec["icon"])
        im = im.rotate(spec.get("tilt", 0), Image.BICUBIC, expand=True)
        im = im.crop(im.getbbox())
        if im.width <= spec.get("max_width", 900) or size < 60:
            break
        size = int(size * 0.94)
    box = ImageFont.truetype(path, size).getbbox("H")
    if "room" in spec:  # centred in one of the shot's free boxes
        x0, y0, x1, y1 = spec["room"]
        x, y = (x0 + x1 - im.width) // 2, (y0 + y1 - im.height) // 2
    elif "at" in spec:
        x, y = spec["at"][0] - im.width // 2, spec["at"][1] - im.height // 2
    else:
        m = spec.get("margin", 40)
        corner = spec.get("corner", "top_left")
        x = {"left": m, "right": W - m - im.width}.get(corner.split("_")[-1], (W - im.width) // 2)
        y = H - int(H * (1 - SAFE_BOTTOM)) - im.height if corner.startswith("bottom") else m
    layer = Image.new("RGBA", (W, H))
    layer.alpha_composite(im, (max(0, int(x)), max(0, int(y))))
    return layer, box[3] - box[1]


# the picture ----------------------------------------------------------------------

def grade(im, look):
    for key, tool in (("brightness", ImageEnhance.Brightness), ("contrast", ImageEnhance.Contrast), ("saturation", ImageEnhance.Color)):
        if look.get(key, 1.0) != 1.0:
            im = tool(im).enhance(look[key])
    return im


def background(im, subjects, look):
    """Blurred, dimmed or recoloured, without the subjects' colours smearing into it."""
    r = look.get("bg_blur", 0)
    out = im
    if r:
        keep = 1 - np.asarray(grow(subjects, 3), np.float32) / 255
        a = np.asarray(im, np.float32)
        weight = np.asarray(Image.fromarray((keep * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), np.float32) / 255
        near = np.asarray(Image.fromarray((a * keep[..., None]).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), np.float32)
        out = im.filter(ImageFilter.GaussianBlur(r))  # deep inside a subject, where there is nothing else to borrow
        soft = np.clip(near / np.maximum(weight, 0.02)[..., None], 0, 255).astype(np.uint8)
        out.paste(Image.fromarray(soft), (0, 0), Image.fromarray((weight > 0.04).astype(np.uint8) * 255))
    out = grade(out, {"brightness": look.get("bg_brightness", 1.0), "saturation": look.get("bg_saturation", 1.0)})
    if look.get("bg_tint"):
        out = Image.blend(out, Image.new("RGB", out.size, tuple(look["bg_tint"])), look.get("bg_tint_amount", 0.25))
    return out


def finish_light(im, look):
    if look.get("bloom"):
        hot = im.point(lambda v: max(0, v - 200) * 3).filter(ImageFilter.GaussianBlur(22))
        im = Image.blend(im, ImageChops.screen(im, hot), look["bloom"])
    if look.get("vignette"):
        y, x = np.mgrid[0:H, 0:W].astype(np.float32)
        d = np.clip((np.hypot((x - W / 2) / (W / 2), (y - H / 2) / (H / 2)) - 0.62) / 0.7, 0, 1)
        a = np.asarray(im, np.float32) * (1 - look["vignette"] * d ** 1.4)[..., None]
        im = Image.fromarray(a.astype(np.uint8))
    return im


def load_shot(folder):
    """A layered shot: the background (back and scenery) and the cut-outs in front of it, back to front."""
    with open(os.path.join(folder, "shot.json"), encoding="utf-8") as f:
        shot = json.load(f)
    behind, cuts = Image.new("RGBA", (W, H), (0, 0, 0, 255)), []
    for entry in shot["layers"]:
        im = Image.open(os.path.join(folder, entry["file"])).convert("RGBA").resize((W, H), Image.LANCZOS)
        if entry["role"] in ("back", "scenery"):
            behind.alpha_composite(im)
        else:
            cuts.append((entry["role"], im))
    return {**shot, "behind": behind.convert("RGB"), "cuts": cuts}


def flat_shot(render, mask):
    """The same from one picture and its mask."""
    base = render.convert("RGB").resize((W, H), Image.LANCZOS)
    cuts = []
    if mask:
        red, green, blue = mask.convert("RGB").resize((W, H), Image.LANCZOS).split()
        for role, shape in (("toy", ImageChops.subtract(green, red)), ("player", red), ("front", blue)):
            if shape.getbbox():
                cut = base.convert("RGBA")
                cut.putalpha(shape)
                cuts.append((role, cut))
    return {"behind": base, "cuts": cuts}


def compose(shot, recipe):
    """Returns the finished picture and a list of things to fix."""
    look = recipe.get("look", "punchy")
    look = dict(LOOKS[look]) if isinstance(look, str) else {**LOOKS[look.get("base", "punchy")], **look}

    def treat(im):
        out = grade(im, look)
        return out.filter(ImageFilter.UnsharpMask(2, look["sharpen"], 2)) if look.get("sharpen") else out

    cuts = [(role, treat(im.convert("RGB")), im.getchannel("A")) for role, im in shot["cuts"]]
    empty = Image.new("L", (W, H))

    def union(*roles):
        out = empty
        for role, _, alpha in cuts:
            if role in roles:
                out = ImageChops.lighter(out, alpha)
        return out

    subjects = union("player", "toy", "front")
    masked = bool(cuts)
    behind = grade(shot["behind"], look)
    # a flat render still has its subjects in the background, so they are kept out of the blur
    canvas = background(behind, subjects, look) if masked else treat(shot["behind"])
    warnings, words = [], []

    # the vignette and bloom go on now, so words and lines keep their own colours
    canvas = finish_light(canvas, look)

    for spec in recipe.get("bursts", []):
        burst(canvas, spec)
    for spec in recipe.get("captions", []):
        if "room" in spec and isinstance(spec["room"], int):
            rooms = shot.get("words_room", [])
            if spec["room"] < len(rooms):
                box = rooms[spec["room"]]
                spec = {**spec, "room": box, "max_width": min(spec.get("max_width", W), box[2] - box[0])}
            else:
                spec = {k: v for k, v in spec.items() if k != "room"}
        layer, cap = caption(spec)
        words.append((spec, layer, cap))
        if spec.get("behind", True) and masked:
            canvas.paste(layer, (0, 0), layer)

    lines = {k: {**v, **recipe.get("outlines", {}).get(k, {})} for k, v in OUTLINES.items()}
    glow = recipe.get("glow")
    if glow and masked:
        around = {"player": ("player",), "both": ("player", "toy")}.get(glow.get("around", "player"), ("toy",))
        halo = grow(union(*around), glow.get("width", 26))
        halo = halo.filter(ImageFilter.GaussianBlur(glow.get("soft", 28)))
        paint(canvas, glow.get("color", (255, 240, 120)), halo.point(lambda v: min(255, int(v * glow.get("strength", 1.5)))))
    if recipe.get("shadow") and masked:  # a soft one under the whole sticker, as on the game icon
        drop = recipe["shadow"]
        reach = max(lines["player"]["width"], lines["object"]["width"])
        cast = ImageChops.offset(grow(union("player", "toy"), reach), 0, drop.get("down", 16)).filter(ImageFilter.GaussianBlur(drop.get("soft", 14)))
        paint(canvas, drop.get("color", INK), cast.point(lambda v: int(v * drop.get("strength", .55))))
    front = union("front")
    for role, picture, alpha in cuts:  # back to front, so a nearer line lies over what is behind it
        style = lines.get({"player": "player", "toy": "object"}.get(role))
        if style and style["width"]:
            solid = alpha.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))  # no slivers
            ring = grow(solid, style["width"])
            if style.get("edge"):
                paint(canvas, INK, ImageChops.subtract(grow(ring, style["edge"]), front))
            paint(canvas, style["color"], ImageChops.subtract(ring, front))
            if style.get("gap"):  # a dark line between the subject and a line of nearly its own color
                paint(canvas, INK, ImageChops.subtract(grow(solid, style["gap"]), front))
            paint(canvas, INK, solid.filter(ImageFilter.MinFilter(9)))  # or the line shines through the gaps between voxels
            alpha = alpha.filter(ImageFilter.MinFilter(TUCK))
        canvas.paste(picture, (0, 0), alpha)

    for key, make in (("coins", coins), ("arrows", arrow), ("sparks", sparks), ("badges", badge)):
        specs = recipe.get(key, [])
        for spec in ([specs] if isinstance(specs, dict) else specs):
            layer = make(spec)
            canvas.paste(layer, (0, 0), layer)

    arrows = recipe.get("arrows", [])
    for spec in ([arrows] if isinstance(arrows, dict) else arrows):
        x, y = spec["to"]
        near = (max(0, x - 30), max(0, y - 30), min(W, x + 30), min(H, y + 30))
        if masked and not union("player", "toy").crop(near).getbbox():
            warnings.append(f"the arrow ending at {spec['to']} points at nothing")
    cover = grow(subjects, lines["player"]["width"])
    for spec, layer, cap in words:
        text = spec["text"]
        tucked = spec.get("behind", True) and masked
        if not tucked:
            canvas.paste(layer, (0, 0), layer)
        alpha = layer.getchannel("A")
        box = alpha.getbbox()
        if cap * PHONE / W < MIN_CAP:
            warnings.append(f'"{text}" is {cap * PHONE / W:.0f} px tall on a phone; aim for {MIN_CAP} or more')
        if box[3] > H * SAFE_BOTTOM:
            warnings.append(f'"{text}" reaches into the bottom strip Roblox may cover')
        if tucked:
            hidden = ImageChops.multiply(alpha, cover)
            share = sum(hidden.histogram()[128:]) / max(1, sum(alpha.histogram()[128:]))
            if share > 0.18:
                warnings.append(f'"{text}" is {share:.0%} hidden behind the subjects')
        elif any(box[0] < x1 and x0 < box[2] and box[1] < y1 and y0 < box[3] and alpha.crop((x0, y0, x1, y1)).getbbox()
                 for x0, y0, x1, y1 in shot.get("faces", [])):
            warnings.append(f'"{text}" covers a face')
    if len(words) > 2 or sum(len(s["text"]) for s, _, _ in words) > 12:
        warnings.append("too many words: one or two short ones read at a glance")
    return canvas, warnings


def split(shots, recipe):
    """Two pictures side by side, weak on the left and strong on the right; words and arrows go over both."""
    base = {k: v for k, v in recipe.items() if k in ("look", "outlines")}
    joined, sides = Image.new("RGB", (W, H)), recipe["split"]
    for n, (shot, side) in enumerate(zip(shots, sides)):
        image, _ = compose(shot, {**base, **{k: v for k, v in side.items() if k in ("look", "outlines", "bursts", "glow")}})
        centre = side.get("centre", W // 2)  # which column of the full picture lands in the middle of this half
        x = max(0, min(W // 2, centre - W // 4))
        half = image.crop((x, 0, x + W // 2, H))
        half = grade(half, {"saturation": side.get("saturation", 1.0), "brightness": side.get("brightness", 1.0)})
        joined.paste(half, (n * W // 2, 0))
    d = ImageDraw.Draw(joined)
    for width, colour in ((34, INK), (18, (255, 255, 255))):
        d.line((W // 2, -20, W // 2, H + 20), fill=colour, width=width)
    over = {k: v for k, v in recipe.items() if k not in ("split", "bursts", "glow", "look", "outlines")}
    return compose({"behind": joined, "cuts": []}, {**over, "look": "none"})


def save(im, path):
    """Roblox wants thumbnails under 3 MB."""
    im.save(path)
    if path.lower().endswith(".png") and os.path.getsize(path) > 2.9e6:
        os.remove(path)
        path = path[:-3] + "jpg"
        im.save(path, quality=94, subsampling=0)
    return path


def sheet(pairs, out, width=960):
    """Before and after side by side, each row also at phone size. `pairs` are (label, before, after)."""
    h = width * H // W
    ph = PHONE * H // W
    gap = 16
    page = Image.new("RGB", (width * 2 + PHONE + gap * 4, 70 + len(pairs) * (h + 46 + gap)), (18, 16, 28))
    d = ImageDraw.Draw(page)
    big, small = ImageFont.truetype(FONT, 34), ImageFont.truetype(FONT, 24)
    for x, text in ((gap, "BEFORE"), (width + gap * 2, "AFTER"), (width * 2 + gap * 3, "PHONE SIZE")):
        d.text((x, 20), text, font=big, fill=(255, 255, 255))
    for n, (label, before, after) in enumerate(pairs):
        y = 70 + n * (h + 46 + gap)
        d.text((gap, y + 6), label, font=small, fill=(255, 226, 26))
        for x, im in ((gap, before), (width + gap * 2, after)):
            page.paste(im.convert("RGB").resize((width, h), Image.LANCZOS), (x, y + 40))
        for k, im in enumerate((before, after)):
            page.paste(im.convert("RGB").resize((PHONE, ph), Image.LANCZOS), (width * 2 + gap * 3, y + 40 + k * (ph + gap)))
    page.save(out, quality=90)


def main():
    p = argparse.ArgumentParser(prog="finish.py", description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("recipe")
    p.add_argument("--shot", action="append", help="a layered shot folder with shot.json; twice for a `split` recipe")
    p.add_argument("--render", action="append", help="the picture to finish (else the recipe's `render`); twice for a split")
    p.add_argument("--mask", action="append", help="subject mask (else the recipe's `mask`, else <render>-mask.png if it exists)")
    p.add_argument("--out", required=True)
    a = p.parse_args()
    with open(a.recipe, encoding="utf-8") as f:
        recipe = json.load(f)
    here = os.path.dirname(os.path.abspath(a.recipe))
    def flat(render, mask):
        chosen = mask or os.path.splitext(render)[0] + "-mask.png"
        if not os.path.exists(chosen):
            if mask:
                raise SystemExit(f"no mask at {chosen}")
            print("note: no mask, so no background blur, glow, outlines or words behind")
            chosen = None
        return flat_shot(Image.open(render), Image.open(chosen) if chosen else None)

    if a.shot:
        shots = [load_shot(folder) for folder in a.shot]
    else:
        renders = a.render or ([os.path.join(here, recipe["render"])] if "render" in recipe else [])
        if not renders:
            raise SystemExit("give --shot, or --render")
        masks = a.mask or ([os.path.join(here, recipe["mask"])] if "mask" in recipe else [])
        shots = [flat(r, masks[n] if n < len(masks) else None) for n, r in enumerate(renders)]
    if "split" in recipe:
        if len(shots) != 2:
            raise SystemExit("a split recipe needs two shots")
        image, warnings = split(shots, recipe)
    else:
        image, warnings = compose(shots[0], recipe)
    print("SAVED", save(image, a.out))
    for w in warnings:
        print("FIX:", w)


if __name__ == "__main__":
    main()
