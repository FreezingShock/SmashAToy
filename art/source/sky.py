"""Draws the winter skies as six cube faces each: python3 art/source/sky.py art/sky

A night with northern lights and a violet dusk, both our own. The glass roof shows mostly the top face, so
the lights and clouds are there. Along every edge the sky depends on height alone, so the faces join whichever
way round Roblox lays them. Needs NumPy and Pillow.
"""
import os
import sys

import numpy as np
from PIL import Image

SIZE, BLOCK = 1024, 4  # the picture, and how many of its pixels make one of the sky's chunky ones
N = SIZE // BLOCK

SKIES = {
    # height (0 the horizon, 1 straight up) and color
    "night": [(-1, (10, 16, 44)), (0, (40, 78, 140)), (0.35, (24, 48, 112)), (0.7, (14, 28, 82)), (1, (9, 18, 62))],
    "dusk": [(-1, (40, 28, 70)), (0, (238, 142, 150)), (0.3, (150, 96, 176)), (0.65, (66, 68, 156)), (1, (34, 46, 122))],
}


def gradient(stops, height):
    at = [s[0] for s in stops]
    return np.stack([np.interp(height, at, [s[1][c] for s in stops]) for c in range(3)], -1)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def grid(n):
    line = (np.arange(n) + 0.5) / n * 2 - 1
    return np.meshgrid(line, line)


def noise(rng, n, cells, rows=None):
    """Soft noise, `cells` bumps across and `rows` down."""
    small = Image.fromarray((rng.random((rows or cells, cells)) * 255).astype(np.uint8))
    return np.asarray(small.resize((n, n), Image.BICUBIC)) / 255


def inside(x, y):
    """1 in a face's middle and 0 along its edges."""
    return 1 - smooth(0.62, 0.95, np.maximum(abs(x), abs(y)))


def aurora(rng, x, y):
    """Curtains of light: bright at the lower hem, fading upward in thin columns."""
    out = np.zeros((*x.shape, 3))
    green, cyan, violet = np.array([70, 255, 170.0]), np.array([60, 200, 255.0]), np.array([170, 90, 255.0])
    for k, (base, tall, strong) in enumerate([(0.42, 0.62, 1.0), (-0.12, 0.5, 0.75), (0.75, 0.4, 0.5)]):
        phase = rng.random(4) * 6.28
        hem = base + 0.16 * np.sin(x * 2.6 + phase[0]) + 0.07 * np.sin(x * 6.1 + phase[1]) + 0.025 * np.sin(x * 15 + phase[2])
        up = (hem - y) / tall
        columns = 0.62 + 0.38 * np.interp(x[0], np.linspace(-1, 1, 90), rng.random(90))[None, :]
        glow = np.where(up > 0, np.exp(-2.6 * up) * smooth(0, 0.07, up), 0) * columns * strong
        body = np.clip(up * 1.5 - 0.12, 0, 1)[..., None]
        color = np.where(body < 0.5, green + (cyan - green) * body * 2, cyan + (violet - cyan) * (body * 2 - 1))
        out += glow[..., None] * color * 0.72
    return out


def clouds(rng, x, y):
    """Long thin bars of cloud, lit pink from below."""
    where = noise(rng, N, 4)
    bars = np.repeat(noise(rng, N, 9, 64)[::4], 4, 0) * 0.55 + where * 0.45  # in rows four blocks tall
    steps = np.round(smooth(0.5, 0.72, bars) * 3) / 3
    pink, plum = np.array([150, 62, 60.0]), np.array([70, 30, 60.0])
    return steps[..., None] * (plum + (pink - plum) * where[..., None]) * 0.75


def stars(rng, picture, count, strength):
    """Square stars, a few of them crosses, clear of the edges."""
    for _ in range(count):
        px, py = rng.integers(6, N - 6, 2)
        bright = strength * (0.35 + 0.65 * rng.random() ** 2)
        tint = np.array([[255, 255, 255], [190, 220, 255], [255, 226, 190]][rng.integers(3)], float)
        cells = [(0, 0, 1.0)]
        if rng.random() < 0.1:
            cells += [(1, 0, 0.45), (-1, 0, 0.45), (0, 1, 0.45), (0, -1, 0.45)]
        for dx, dy, part in cells:
            old = picture[py + dy, px + dx]
            picture[py + dy, px + dx] = old + (tint - old) * bright * part


def grow(small):
    return np.repeat(np.repeat(small, BLOCK, 0), BLOCK, 1)


def face(kind, which, rng):
    x, y = grid(SIZE)
    if which == "up":
        height = 1 / np.sqrt(x * x + y * y + 1)
    elif which == "dn":
        height = -1 / np.sqrt(x * x + y * y + 1)
    else:
        height = -y / np.sqrt(x * x + y * y + 1)
    sky = gradient(SKIES[kind], np.arcsin(height) / (np.pi / 2))
    if which != "dn":
        bx, by = grid(N)
        extra = np.zeros((N, N, 3))
        if which == "up":
            extra = (aurora(rng, bx, by) if kind == "night" else clouds(rng, bx, by)) * inside(bx, by)[..., None]
        elif kind == "night":
            extra = aurora(rng, bx, by + 0.55) * (inside(bx, by) * smooth(0.1, -0.2, by))[..., None] * 0.7
        # drawn on the small grid, then grown
        layer = np.zeros((N, N, 3))
        stars(rng, layer, (230 if which == "up" else 120) if kind == "night" else 40, 1 if kind == "night" else 0.7)
        if which != "up":
            layer[by[:, 0] > -0.05] = 0
        sky = np.maximum(sky + grow(extra), grow(layer))
    # half a step of noise, so the smooth part shows no bands
    return Image.fromarray(np.clip(sky + rng.random(sky.shape) - 0.5, 0, 255).round().astype(np.uint8))


def main(out):
    os.makedirs(out, exist_ok=True)
    for i, kind in enumerate(SKIES):
        for j, which in enumerate(["up", "dn", "ft", "bk", "lf", "rt"]):
            face(kind, which, np.random.default_rng(100 * i + j + 7)).save(os.path.join(out, f"{kind}_{which}.png"))


if __name__ == "__main__":
    main(sys.argv[1])
