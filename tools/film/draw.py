"""Everything the film editor lays over a video, in the game's own look: its logo, icons, fonts and
stepped pixel corners. Each function returns an RGBA picture; edit.py moves them about."""
import math, re
from functools import lru_cache
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
FONTS = {"loud": "LondrinaSolid-Black.ttf", "hit": "Bangers.ttf", "value": "Teko-Bold.ttf",
         "name": "FredokaOne.ttf", "hint": "Silkscreen.ttf"}
INK, WHITE, YELLOW = (24, 14, 46), (255, 255, 255), (255, 222, 64)
COLORS = {"white": WHITE, "yellow": YELLOW, "pink": (255, 94, 214), "cyan": (84, 214, 255), "green": (112, 236, 84),
          "orange": (255, 152, 48), "red": (255, 84, 92), "violet": (160, 108, 255), "gold": (255, 205, 50),
          "Common": (190, 200, 220), "Uncommon": (100, 230, 110), "Rare": (70, 160, 255), "Epic": (190, 90, 255),
          "Legendary": (255, 200, 40), "Mythic": (255, 80, 110), "Divine": (120, 240, 255)}
WELL = (30, 20, 58)


@lru_cache(None)
def font(kind, size):
    return ImageFont.truetype(str(HERE / "fonts" / FONTS[kind]), size)


def color(name):
    return COLORS[name] if isinstance(name, str) else tuple(name)


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


@lru_cache(None)
def _cells():
    text = (ROOT / "src/shared/IconSheet.luau").read_text(encoding="utf-8")
    found = re.findall(r"^\t(\w+) = \{ (\d+), (\d+), (\d+) \}", text, re.M)
    return {name: tuple(map(int, at)) for name, *at in found}


@lru_cache(None)
def icon(name, size):
    if name not in _cells():
        raise SystemExit(f'no icon "{name}" in IconSheet.luau')
    sheet, column, row = _cells()[name]
    cell = 204
    whole = Image.open(ROOT / f"art/icons/sheets/icons_{sheet}.png").convert("RGBA")
    return whole.crop((column * cell, row * cell, (column + 1) * cell, (row + 1) * cell)).resize((size, size), Image.LANCZOS)


@lru_cache(None)
def logo(width):
    whole = Image.open(ROOT / "art/ui/out/logo.png").convert("RGBA")
    return whole.resize((width, round(whole.height * width / whole.width)), Image.LANCZOS)


def grown(mask, by):
    """The mask, `by` pixels fatter all round."""
    out = mask
    while by > 0:
        step = min(by, 7)
        out = out.filter(ImageFilter.MaxFilter(step * 2 + 1))
        by -= step
    return out


def pixels(width, height, step, steps=2):
    """A box whose corners go up in blocks, like the game's windows."""
    mask = Image.new("L", (width, height), 255)
    d = ImageDraw.Draw(mask)
    for i in range(steps):
        cut, tall = (steps - i) * step, (i + 1) * step
        y0 = i * step
        for x in (0, width - cut):
            d.rectangle((x, y0, x + cut - 1, tall - 1), fill=0)
            d.rectangle((x, height - tall, x + cut - 1, height - y0 - 1), fill=0)
    return mask


def fade(width, height, top, bottom):
    out = Image.new("RGB", (1, height))
    for y in range(height):
        out.putpixel((0, y), mix(top, bottom, y / max(1, height - 1)))
    return out.resize((width, height))


def panel(width, height, rim, step=8, face=None):
    """A window of the game: dark inside, a bright rim, an ink edge and a drop shadow."""
    pad = 14
    out = Image.new("RGBA", (width + pad * 2, height + pad * 2 + 10))
    outer = pixels(width + 16, height + 16, step)
    shadow = Image.new("RGBA", outer.size, (10, 4, 26, 150))
    out.paste(shadow, (pad - 8, pad + 4), outer)
    out.paste(Image.new("RGBA", outer.size, INK + (255,)), (pad - 8, pad - 8), outer)
    out.paste(fade(width, height, mix(rim, WHITE, 0.35), mix(rim, INK, 0.15)), (pad, pad), pixels(width, height, step))
    inside = (width - 16, height - 16)
    top, bottom = face or (mix(WELL, rim, 0.24), WELL)
    out.paste(fade(*inside, top, bottom), (pad + 8, pad + 8), pixels(*inside, step, 1))
    return out, pad


# text ------------------------------------------------------------------------------------------------

def tokens(text):
    """Words of a line: *starred* ones are lit, {icon} ones are pictures."""
    out = []
    lit = False
    for word in text.split():
        if re.fullmatch(r"\{\w+\}", word):
            out.append(("icon", word[1:-1], False))
            continue
        if word.startswith("*"):
            lit, word = True, word[1:]
        ends = re.search(r"\*(\W*)$", word)
        if ends:
            word = word[:ends.start()] + ends.group(1)
        out.append(("word", word, lit))
        if ends:
            lit = False
    return out


def lines_of(words, face, size, width):
    space = face.getlength(" ")
    lines, line, wide = [], [], 0
    for word in words:
        w = size * 1.05 if word[0] == "icon" else face.getlength(word[1])
        if word[1] == "|" or (line and wide + space + w > width):
            lines.append((line, wide))
            line, wide = [], 0
            if word[1] == "|":
                continue
        wide += (space if line else 0) + w
        line.append((word, w))
    lines.append((line, wide))
    return lines


def words(text, size=100, width=880, kind="loud", lit="yellow", plain="white", edge=None, only=None, spacing=0.98):
    """Text with a thick ink edge and a soft drop, wrapped to `width`. `|` breaks a line. `only` draws the
    first so many words and leaves room for the rest, so a caption can come in word by word."""
    while True:
        face = font(kind, size)
        laid = lines_of(tokens(text), face, size, width)
        if max(w for _, w in laid) <= width or size < 30:
            break
        size -= 4
    edge = edge or max(5, size // 9)
    ascent, descent = face.getmetrics()
    tall = round((ascent + descent) * spacing)
    pad = edge + 14
    out_size = (round(max(w for _, w in laid)) + pad * 2, tall * len(laid) + pad * 2)
    fill, mask = Image.new("RGB", out_size, WHITE), Image.new("L", out_size, 0)
    icons = Image.new("RGBA", out_size)
    space = face.getlength(" ")
    count = 0
    for i, (line, wide) in enumerate(laid):
        x, y = (out_size[0] - wide) / 2, pad + i * tall
        for (what, word, bright), w in line:
            count += 1
            if only is None or count <= only:
                if what == "icon":
                    picture = icon(word, round(size * 1.05))
                    icons.alpha_composite(picture, (round(x), round(y + (tall - picture.height) / 2)))
                else:
                    one = Image.new("L", out_size, 0)
                    ImageDraw.Draw(one).text((x, y), word, font=face, fill=255)
                    base = color(lit if bright else plain)
                    shade = fade(out_size[0], tall, mix(base, WHITE, 0.45), mix(base, INK, 0.08) if bright else mix(base, (190, 200, 255), 0.4))
                    fill.paste(shade, (0, round(y)), one.crop((0, round(y), out_size[0], round(y) + tall)))
                    mask = ImageChops.lighter(mask, one)
            x += w + space
    shape = ImageChops.lighter(mask, icons.getchannel("A").point(lambda a: 255 if a > 128 else 0))
    border = grown(shape, edge).filter(ImageFilter.GaussianBlur(0.8))
    out = Image.new("RGBA", (out_size[0], out_size[1] + 12))
    drop = border.filter(ImageFilter.GaussianBlur(3)).point(lambda a: a * 160 // 255)
    out.paste(Image.new("RGBA", out_size, (8, 2, 24, 255)), (0, 10), drop)
    ink = Image.new("RGBA", out_size, INK + (0,))
    ink.putalpha(border)
    out.alpha_composite(ink)
    face_ = fill.convert("RGBA")
    face_.putalpha(mask)
    out.alpha_composite(face_)
    out.alpha_composite(icons)
    return out


# cards -----------------------------------------------------------------------------------------------

def _write(d, at, text, kind, size, fill, width=None, anchor="la"):
    while width and size > 20 and font(kind, size).getlength(text) > width:
        size -= 2
    d.text(at, text, font=font(kind, size), fill=fill, anchor=anchor)


def card(picture, title, line, tag=None, rim="cyan", width=760):
    """A menu card: an icon in a well, a name, one line and a tag. For weapons, toys, workers, upgrades."""
    rim = color(rim)
    height = 200
    out, pad = panel(width, height, rim)
    d = ImageDraw.Draw(out)
    well = pixels(148, 148, 8, 1)
    out.paste(fade(148, 148, mix(rim, INK, 0.35), mix(rim, INK, 0.7)), (pad + 26, pad + 26), well)
    out.alpha_composite(icon(picture, 136), (pad + 32, pad + 32))
    left = pad + 196
    room = width - 196 - 30
    if tag:
        _write(d, (left, pad + 28), tag.upper(), "hint", 26, mix(rim, WHITE, 0.4), room)
    _write(d, (left, pad + (58 if tag else 40)), title.upper(), "loud", 68, WHITE, room)
    _write(d, (left, pad + 142), line, "name", 32, (214, 208, 240), room)
    return out


def counter(value, picture="coin", rim="gold", width=520):
    """The coin counter. edit.py draws one a frame while the number climbs."""
    out, pad = panel(width, 132, color(rim))
    out.alpha_composite(icon(picture, 104), (pad + 20, pad + 14))
    text = f"{int(value):,}"
    _write(ImageDraw.Draw(out), (pad + 140, pad + 74), text, "value", 104, (255, 240, 190), width - 170, "lm")
    return out


def steps(items, done, rim="violet", width=640):
    """A checklist: the first `done` rows are ticked and the next is lit."""
    row = 92
    out, pad = panel(width, 36 + row * len(items), color(rim))
    d = ImageDraw.Draw(out)
    for i, (picture, text) in enumerate(items):
        y = pad + 18 + i * row
        if i == done:
            out.paste(fade(width - 40, row - 8, mix(color(rim), WHITE, 0.1), mix(color(rim), INK, 0.3)), (pad + 20, y + 4), pixels(width - 40, row - 8, 6, 1))
        out.alpha_composite(icon("check" if i < done else picture, 68), (pad + 34, y + 12))
        _write(d, (pad + 122, y + row // 2), text.upper(), "loud", 52, WHITE if i <= done else (150, 140, 190), width - 160, "lm")
    return out


def ribbon(tag, text, rim="pink", width=900):
    """A promo: a slanted strip with a tag on its left."""
    height = 150
    base = color(rim)
    out = Image.new("RGBA", (width, height + 24))
    d = ImageDraw.Draw(out)
    lean = 26

    def slab(x0, x1, y0, y1, top, bottom):
        mask = Image.new("L", out.size, 0)
        ImageDraw.Draw(mask).polygon([(x0 + lean, y0), (x1, y0), (x1 - lean, y1), (x0, y1)], fill=255)
        whole = Image.new("RGB", out.size)
        whole.paste(fade(width, y1 - y0, top, bottom), (0, y0))
        out.paste(whole, (0, 0), mask)
    slab(0, width, 8, height + 20, INK, INK)
    slab(0, width, 0, height, INK, INK)
    slab(12, width - 14, 10, height - 10, mix(base, WHITE, 0.25), mix(base, INK, 0.25))
    wide = round(font("hit", 84).getlength(tag.upper())) + 90
    slab(12, 12 + wide, 10, height - 10, (255, 240, 120), (255, 176, 32))
    _write(d, (12 + wide / 2, height / 2), tag.upper(), "hit", 84, INK, None, "mm")
    _write(d, (12 + wide + (width - wide - 30) / 2, height / 2), text.upper(), "loud", 78, WHITE, width - wide - 110, "mm")
    return out


def ring(radius, along, tint="yellow"):
    """A hand-drawn circle, drawn as far as `along` (0 to 1), to point something out."""
    size = radius * 2 + 60
    scale = 2
    out = Image.new("RGBA", (size * scale, size * scale))
    d = ImageDraw.Draw(out)
    points = []
    for i in range(round(76 * along) + 1):
        a = -2.2 + i / 76 * math.pi * 2.18
        r = (radius + 5 * math.sin(a * 2 + 0.7) + i * 0.09) * scale
        points.append((size * scale / 2 + math.cos(a) * r, size * scale / 2 + math.sin(a) * r * 0.94))
    for width, fill in ((30, INK), (17, color(tint))):
        if len(points) > 1:
            d.line(points, fill=fill + (255,), width=width * scale, joint="curve")
        for x, y in (points[0], points[-1]):
            r = width * scale / 2
            d.ellipse((x - r, y - r, x + r, y + r), fill=fill + (255,))
    return out.resize((size, size), Image.LANCZOS)


@lru_cache(None)
def arrow(tint="yellow", size=210):
    """A fat arrow pointing down."""
    scale, w = 2, size * 2
    out = Image.new("RGBA", (w, w))
    shape = [(0.34, 0.08), (0.66, 0.08), (0.66, 0.5), (0.9, 0.5), (0.5, 0.93), (0.1, 0.5), (0.34, 0.5)]
    mask = Image.new("L", (w, w), 0)
    ImageDraw.Draw(mask).polygon([(x * w, y * w) for x, y in shape], fill=255)
    inner = mask.filter(ImageFilter.MinFilter(23))
    out.paste(Image.new("RGBA", (w, w), INK + (255,)), (0, 0), mask)
    out.paste(fade(w, w, mix(color(tint), WHITE, 0.4), mix(color(tint), INK, 0.1)), (0, 0), inner)
    return out.resize((w // scale, w // scale), Image.LANCZOS)


def search(text, typed, width=780):
    """A search box with the game's name being typed into it."""
    out, pad = panel(width, 124, (255, 255, 255), face=((250, 250, 255), (226, 228, 244)))
    out.alpha_composite(icon("search", 84), (pad + 22, pad + 20))
    shown = text[:typed]
    d = ImageDraw.Draw(out)
    _write(d, (pad + 126, pad + 64), shown, "name", 58, INK, None, "lm")
    if typed < len(text) or typed % 2 == 0:
        x = pad + 130 + font("name", 58).getlength(shown)
        d.rectangle((x, pad + 34, x + 5, pad + 92), fill=color("pink"))
    return out


def button(text, picture=None, tint="green", width=620):
    out, pad = panel(width, 150, color(tint), face=(mix(color(tint), WHITE, 0.3), mix(color(tint), INK, 0.18)))
    left = 0
    if picture:
        out.alpha_composite(icon(picture, 104), (pad + 26, pad + 22))
        left = 90
    label = words(text, 84, width - 60 - left)
    out.alpha_composite(label, (pad + left + (width - left - label.width) // 2, pad + (150 - label.height) // 2 + 4))
    return out


@lru_cache(None)
def rays(size=2300, count=18, tint=(255, 120, 230)):
    """Turning light behind the logo."""
    small = size // 4
    out = Image.new("L", (small, small), 0)
    d = ImageDraw.Draw(out)
    c = small / 2
    for i in range(count):
        a, b = i / count * 2 * math.pi, (i + 0.5) / count * 2 * math.pi
        d.polygon([(c, c), (c + math.cos(a) * small, c + math.sin(a) * small), (c + math.cos(b) * small, c + math.sin(b) * small)], fill=90)
    ramp = Image.radial_gradient("L").resize((small, small)).point(lambda v: max(0, 255 - int(v * 1.35)))
    light = Image.new("RGBA", (small, small), tint + (0,))
    light.putalpha(ImageChops.multiply(out, ramp))
    return light
