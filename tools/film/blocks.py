"""Captions built out of blocks, like the logo: chunky letters with depth, an ink edge and a neon glow.
edit.py drops them in word by word. The letters are ours, drawn to match SMASH in the logo."""
import re
from functools import lru_cache

from PIL import Image, ImageDraw, ImageFilter

INK = (24, 14, 46)
TALL = 9  # rows of a letter
GAP = 1.4  # blocks between two letters
GLYPHS = {
    "A": "..###.. .#####. ##...## ##...## ####### ####### ##...## ##...## ##...##",
    "B": "######. ####### ##...## ######. ######. ##...## ##...## ####### ######.",
    "C": ".#####. ####### ##...## ##..... ##..... ##..... ##...## ####### .#####.",
    "D": "######. ####### ##...## ##...## ##...## ##...## ##...## ####### ######.",
    "E": "###### ###### ##.... #####. #####. ##.... ##.... ###### ######",
    "F": "###### ###### ##.... #####. #####. ##.... ##.... ##.... ##....",
    "G": ".#####. ####### ##...## ##..... ##.#### ##.#### ##...## ####### .#####.",
    "H": "##...## ##...## ##...## ####### ####### ##...## ##...## ##...## ##...##",
    "I": "## ## ## ## ## ## ## ## ##",
    "J": "....## ....## ....## ....## ....## ....## ##..## ###### .####.",
    "K": "##...## ##..### ##.###. #####.. ####... #####.. ##.###. ##..### ##...##",
    "L": "##.... ##.... ##.... ##.... ##.... ##.... ##.... ###### ######",
    "M": "##.....## ###...### ####.#### ######### ##.###.## ##..#..## ##.....## ##.....## ##.....##",
    "N": "##...## ###..## ####.## ####### ##.#### ##..### ##...## ##...## ##...##",
    "O": ".#####. ####### ##...## ##...## ##...## ##...## ##...## ####### .#####.",
    "P": "######. ####### ##...## ##...## ####### ######. ##..... ##..... ##.....",
    "Q": ".#####. ####### ##...## ##...## ##...## ##.#.## ##.#### ######. .###.##",
    "R": "######. ####### ##...## ##...## ####### ######. ##.###. ##..### ##...##",
    "S": ".###### ####### ##..... ######. ####### .###### .....## ####### ######.",
    "T": "######## ######## ...##... ...##... ...##... ...##... ...##... ...##... ...##...",
    "U": "##...## ##...## ##...## ##...## ##...## ##...## ##...## ####### .#####.",
    "V": "##...## ##...## ##...## ##...## ##...## ##...## .##.##. .#####. ..###..",
    "W": "##.....## ##.....## ##.....## ##..#..## ##.###.## ######### ####.#### ###...### ##.....##",
    "X": "##...## ##...## ###.### .#####. ..###.. .#####. ###.### ##...## ##...##",
    "Y": "##....## ##....## ###..### .######. ..####.. ...##... ...##... ...##... ...##...",
    "Z": "####### ####### ....### ...###. ..###.. .###... ###.... ####### #######",
    "0": ".#####. ####### ##...## ##..### ##.#.## ###..## ##...## ####### .#####.",
    "1": "..##.. .###.. ####.. ..##.. ..##.. ..##.. ..##.. ###### ######",
    "2": "######. ####### .....## ....### ..####. .###... ###.... ####### #######",
    "3": "######. ####### .....## ..####. ..####. .....## .....## ####### ######.",
    "4": "##..##. ##..##. ##..##. ##..##. ####### ####### ....##. ....##. ....##.",
    "5": "####### ####### ##..... ######. ####### .....## .....## ####### ######.",
    "6": ".#####. ######. ##..... ######. ####### ##...## ##...## ####### .#####.",
    "7": "####### ####### .....## ....### ...###. ..###.. ..##... ..##... ..##...",
    "8": ".#####. ####### ##...## .#####. .#####. ##...## ##...## ####### .#####.",
    "9": ".#####. ####### ##...## ##...## ####### .###### .....## .###### .#####.",
    ".": ".. .. .. .. .. .. .. ## ##",
    ",": ".. .. .. .. .. .. ## ## #.",
    "!": "## ## ## ## ## ## .. ## ##",
    "'": "## ## #. .. .. .. .. .. ..",
    "-": ".... .... .... .... #### #### .... .... ....",
    "&": ".###... ##.##.. ##.##.. .###... ####.## ##.#### ##..##. ####### .###.##",
}
# top to bottom, as in the logo; the last color is the glow
LOOKS = {
    "roll": ((214, 253, 255), (128, 238, 255), (44, 196, 255), (38, 128, 255), (34, 190, 255)),
    "smash": ((255, 250, 176), (255, 222, 48), (255, 148, 30), (255, 66, 120), (255, 60, 170)),
    "sell": ((255, 255, 214), (255, 238, 96), (255, 204, 28), (250, 150, 20), (255, 190, 40)),
    "build": ((255, 226, 250), (255, 140, 232), (255, 70, 205), (178, 62, 255), (255, 60, 220)),
    "green": ((240, 255, 196), (176, 255, 92), (84, 226, 60), (18, 178, 92), (110, 255, 90)),
    "star": ((236, 226, 255), (196, 166, 255), (146, 104, 255), (96, 84, 246), (150, 100, 255)),
    # the rarities' own colors (shared/Rarity.luau), light to dark
    "legendary": ((255, 238, 178), (255, 208, 84), (255, 170, 0), (222, 112, 0), (255, 170, 0)),
    "mythic": ((255, 226, 255), (255, 158, 255), (255, 85, 255), (196, 40, 214), (255, 85, 255)),
    "divine": ((232, 255, 255), (160, 255, 255), (85, 240, 255), (24, 168, 214), (85, 255, 255)),
    "cosmic": ((232, 240, 255), (180, 204, 255), (127, 168, 255), (74, 100, 232), (127, 168, 255)),
    "singularity": ((255, 246, 204), (255, 212, 112), (255, 176, 46), (236, 92, 16), (255, 150, 24)),
    "white": ((255, 255, 255), (255, 255, 255), (232, 230, 255), (196, 190, 246), (150, 110, 255)),
}


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def rows(letter):
    if letter not in GLYPHS:
        raise SystemExit(f'no block letter "{letter}" in tools/film/blocks.py')
    return GLYPHS[letter].split()


def places(word):
    """How far in each letter starts, in blocks, and the word's width. A dot tucks in under a letter with a thin foot."""
    out, x = [], 0
    for i, letter in enumerate(word):
        if i:
            x += GAP - (1.6 if letter in ".," and word[i - 1] in "TYPFV7" else 0)
        out.append(x)
        x += len(rows(letter)[0])
    return out, x


def cells(word):
    return places(word)[1]


def parts(text):
    """Lines of (word, starred): `|` breaks a line and *starred* words take the look's color."""
    out, lit = [[]], False
    for word in text.upper().split():
        if word == "|":
            out.append([])
            continue
        if word.startswith("*"):
            lit, word = True, word[1:]
        ends = "*" in word
        out[-1].append((word.replace("*", ""), lit))
        lit = lit and not ends
    return out


SPACE = 4  # blocks between words


def layout(text, block, width):
    """Where each word's middle goes, from the caption's middle, and the block that makes it fit."""
    lines = parts(text)
    wide = [sum(cells(w) for w, _ in line) + SPACE * (len(line) - 1) for line in lines]
    block = min(block, int(width / (max(wide) + 3)))
    out = []
    for i, (line, w) in enumerate(zip(lines, wide)):
        x = -w / 2
        y = (i - (len(lines) - 1) / 2) * (TALL + 3.2)
        for word, lit in line:
            n = cells(word)
            out.append((word, lit, (x + n / 2) * block, y * block))
            x += n + SPACE
    return out, block


@lru_cache(256)
def word(text, look, block):
    """One word as solid blocks seen a little from the top right."""
    colors = LOOKS[look]
    face = [mix(*pair) for pair in _ramp(colors[:4])]
    deep = max(3, round(block * 0.55))
    pad = block * 3
    starts, wide = places(text)
    size = (round(wide * block) + pad * 2 + deep, TALL * block + pad * 2 + deep)
    solid = Image.new("L", size, 0)
    d = ImageDraw.Draw(solid)
    spots = []
    for letter, start in zip(text, starts):
        shape, x = rows(letter), pad + round(start * block)
        for j, row in enumerate(shape):
            for i, on in enumerate(row):
                if on == "#":
                    at = (x + i * block, pad + deep + j * block)
                    spots.append((at, j, not (j and shape[j - 1][i] == "#"), not (i + 1 < len(row) and row[i + 1] == "#")))
                    d.rectangle((at[0], at[1] - deep, at[0] + block - 1 + deep, at[1] + block - 1), fill=255)
    # the glow and the ink edge, stepped like the letters themselves
    edge = max(4, round(block * 0.55))
    shut = max(2, round(block * 0.4))  # no slivers of the picture between two letters
    ink = solid.filter(ImageFilter.MaxFilter((edge + shut) * 2 + 1)).filter(ImageFilter.MinFilter(shut * 2 + 1))
    small = ink.resize((size[0] // 4, size[1] // 4), Image.BILINEAR)
    glow = small.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(max(1, block / 5))).resize(size, Image.BILINEAR)
    out = Image.new("RGBA", size, colors[4] + (0,))
    out.putalpha(glow.point(lambda a: a * 215 // 255))
    dark = Image.new("RGBA", size, INK + (0,))
    dark.putalpha(ink)
    out.alpha_composite(dark)
    d = ImageDraw.Draw(out)
    for (px, py), j, top, side in spots:  # tops and sides first: a face hides what is behind it
        c, e = face[j], block - 1
        if side:
            d.polygon([(px + e, py), (px + e + deep, py - deep), (px + e + deep, py + e - deep), (px + e, py + e)], fill=mix(c, INK, 0.45))
        if top:
            d.polygon([(px, py), (px + deep, py - deep), (px + e + deep, py - deep), (px + e, py)], fill=mix(c, (255, 255, 255), 0.62))
    seam = max(1, block // 12)
    for (px, py), j, top, side in spots:
        c, e = face[j], block - 1
        d.rectangle((px, py, px + e, py + e), fill=mix(c, INK, 0.14))
        d.rectangle((px, py, px + e - seam, py + e - seam), fill=c)
        d.rectangle((px, py, px + e - seam, py + seam - 1), fill=mix(c, (255, 255, 255), 0.35))
    return out


def _ramp(colors):
    """The two colors and the share between them, for each row."""
    out = []
    for j in range(TALL):
        at = j / (TALL - 1) * (len(colors) - 1)
        i = min(int(at), len(colors) - 2)
        out.append((colors[i], colors[i + 1], at - i))
    return out


@lru_cache(64)
def cube(look, size):
    """A loose block, for the ones that jump off when a word lands."""
    colors = LOOKS[look]
    out = Image.new("RGBA", (size + 6, size + 6), INK + (255,))
    ImageDraw.Draw(out).rectangle((3, 3, size + 2, size + 2), fill=colors[2])
    ImageDraw.Draw(out).rectangle((3, 3, size + 2, 3 + size // 4), fill=colors[0])
    return out


def count(text):
    return len(re.findall(r"[^\s|]+", text))
