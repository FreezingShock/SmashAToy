"""Draws the particle pictures: python art/particles/build.py  (needs Pillow)

White and grey on transparent, so the game can tint each one to any rarity or trait color.
Upload the files in png/ to Roblox and put the ids in src/shared/ParticleIds.luau.
"""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

S = 256   # size of each picture
K = 4     # drawn this much bigger, then shrunk, for smooth edges
B = S * K
OUT = Path(__file__).parent / "png"


def blank(value=0):
    return Image.new("L", (B, B), value)


def pts(points):
    return [(x * K, y * K) for x, y in points]


def done(shade, alpha, halo=0, strength=0.6):
    """Grey `shade` with `alpha` coverage, plus a soft white halo around it."""
    shape = Image.merge("RGBA", (shade, shade, shade, alpha)).resize((S, S), Image.LANCZOS)
    if not halo:
        return shape
    soft = shape.getchannel("A").filter(ImageFilter.GaussianBlur(halo)).point(lambda a: int(a * strength))
    under = Image.new("RGBA", (S, S), (255, 255, 255, 0))
    under.putalpha(soft)
    return Image.alpha_composite(under, shape)


def radial(falloff):
    img = Image.new("RGBA", (S, S), (255, 255, 255, 0))
    px = img.load()
    for y in range(S):
        for x in range(S):
            r = math.hypot(x + .5 - S / 2, y + .5 - S / 2) / (S / 2)
            px[x, y] = (255, 255, 255, int(255 * max(0, min(1, falloff(r)))))
    return img


def glow():
    return radial(lambda r: max(0, 1 - r) ** 2.2 * 1.1)


def star():
    """A four point glint with a hot middle."""
    a = blank()
    d = ImageDraw.Draw(a)
    for length, width, turn in ((122, 22, 0), (62, 14, 45)):
        for i in range(4):
            t = math.radians(turn + i * 90)
            side = t + math.pi / 2
            c = (128, 128)
            d.polygon(pts([
                (c[0] + math.cos(t) * length, c[1] + math.sin(t) * length),
                (c[0] + math.cos(side) * width, c[1] + math.sin(side) * width),
                c,
                (c[0] - math.cos(side) * width, c[1] - math.sin(side) * width),
            ]), fill=255)
    d.ellipse(pts([(100, 100), (156, 156)]), fill=255)
    return done(blank(255), a, halo=11, strength=0.75)


def ring():
    return radial(lambda r: math.exp(-((r - .82) / .055) ** 2) + .35 * math.exp(-((r - .72) / .12) ** 2) if r < 1 else 0)


def cube():
    """A toy voxel: bright top, two shaded sides and a dark edge, so tints stay readable."""
    shade, a = blank(), blank()
    ds, da = ImageDraw.Draw(shade), ImageDraw.Draw(a)
    top = [(128, 26), (218, 76), (128, 126), (38, 76)]
    left = [(38, 76), (128, 126), (128, 232), (38, 182)]
    right = [(128, 126), (218, 76), (218, 182), (128, 232)]
    for face, value in ((top, 255), (left, 204), (right, 150)):
        ds.polygon(pts(face), fill=value)
        da.polygon(pts(face), fill=255)
        ds.line(pts(face + face[:1]), fill=70, width=9 * K, joint="curve")
        da.line(pts(face + face[:1]), fill=255, width=9 * K, joint="curve")
    return done(shade, a)


def confetti():
    """A curled strip of paper."""
    shade, a = blank(), blank()
    ds, da = ImageDraw.Draw(shade), ImageDraw.Draw(a)
    edge = [(x, 98 + 24 * math.sin((x - 34) / 188 * math.pi * 2)) for x in range(34, 223, 4)]
    under = [(x, y + 64) for x, y in edge]
    da.polygon(pts(edge + under[::-1]), fill=255)
    for i in range(len(edge) - 1):
        lit = 205 + 50 * math.cos((edge[i][0] - 34) / 188 * math.pi * 2)
        ds.polygon(pts([edge[i], (edge[i + 1][0] + 1, edge[i + 1][1]), (under[i + 1][0] + 1, under[i + 1][1]), under[i]]), fill=int(lit))
    return done(shade, a)


def streak():
    """A spark that points up, with a tail."""
    img = Image.new("RGBA", (S, S), (255, 255, 255, 0))
    px = img.load()
    for y in range(S):
        along = (y - 10) / 236
        if not 0 <= along <= 1:
            continue
        head = min(1, along / .12) if along < .12 else (1 - along) / .88
        width = 4 + 20 * head
        for x in range(S):
            px[x, y] = (255, 255, 255, int(255 * min(1, head * 1.5) * math.exp(-((x - 127.5) / width) ** 2)))
    return img


def puff():
    """A lumpy cloud."""
    a = blank()
    d = ImageDraw.Draw(a)
    random.seed(4)
    blobs = [(128, 128, 62)] + [
        (128 + math.cos(i * math.tau / 7) * 52, 128 + math.sin(i * math.tau / 7) * 52, random.randint(34, 48))
        for i in range(7)
    ]
    for x, y, r in blobs:
        d.ellipse(pts([(x - r, y - r), (x + r, y + r)]), fill=235)
    soft = a.resize((S, S), Image.LANCZOS).filter(ImageFilter.GaussianBlur(9))
    img = Image.new("RGBA", (S, S), (255, 255, 255, 0))
    img.putalpha(soft)
    return img


def coin():
    """Grey so it tints gold, with a rim and a star stamped in."""
    shade, a = blank(), blank()
    ds, da = ImageDraw.Draw(shade), ImageDraw.Draw(a)
    da.ellipse(pts([(26, 26), (230, 230)]), fill=255)
    ds.ellipse(pts([(26, 26), (230, 230)]), fill=90)
    ds.ellipse(pts([(36, 36), (220, 220)]), fill=255)
    ds.ellipse(pts([(60, 60), (196, 196)]), fill=185)
    points = []
    for i in range(10):
        r = 54 if i % 2 == 0 else 24
        t = math.radians(-90 + i * 36)
        points.append((128 + math.cos(t) * r, 130 + math.sin(t) * r))
    ds.polygon(pts(points), fill=255)
    return done(shade, a)


def flake(rows):
    """A pixel snowflake from a quarter of its picture, mirrored both ways; '+' is a paler pixel."""
    n = len(rows)
    size = 2 * n - 1
    cell = 232 // size
    edge = (S - cell * size) // 2
    shade, a = Image.new("L", (S, S), 0), Image.new("L", (S, S), 0)
    ds, da = ImageDraw.Draw(shade), ImageDraw.Draw(a)
    for y in range(size):
        for x in range(size):
            mark = rows[min(y, size - 1 - y)][min(x, size - 1 - x)]
            if mark != ".":
                box = (edge + x * cell, edge + y * cell, edge + (x + 1) * cell - 1, edge + (y + 1) * cell - 1)
                ds.rectangle(box, fill=255 if mark == "#" else 214)
                da.rectangle(box, fill=255)
    shape = Image.merge("RGBA", (shade, shade, shade, a))
    under = Image.new("RGBA", (S, S), (255, 255, 255, 0))
    under.putalpha(a.filter(ImageFilter.GaussianBlur(7)).point(lambda v: int(v * .45)))
    return Image.alpha_composite(under, shape)


def snowflake():
    """Eight arms, the straight ones with barbs."""
    return flake([
        ".....+.#",
        ".+....+#",
        "..#..+.#",
        "...#..##",
        "....#..#",
        "+.+..#.#",
        ".+.#..##",
        "########",
    ])


def snowcrystal():
    """A small rounder one, for flakes further off."""
    return flake([
        "...+#",
        ".#..#",
        "..#.#",
        "+..##",
        "#####",
    ])


SPRITES = {"glow": glow, "star": star, "ring": ring, "cube": cube, "confetti": confetti,
           "streak": streak, "puff": puff, "coin": coin,
           "snowflake": snowflake, "snowcrystal": snowcrystal}

if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    sheet = Image.new("RGBA", (S * 4, S * 3), (22, 16, 44, 255))
    for i, (name, draw) in enumerate(SPRITES.items()):
        img = draw()
        img.save(OUT / f"{name}.png")
        sheet.alpha_composite(img, ((i % 4) * S, (i // 4) * S))
        print(name)
    sheet.convert("RGB").save(OUT.parent / "sprites.png")
