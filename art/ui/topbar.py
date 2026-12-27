"""The plain white signs of the top bar and the text box, drawn like Roblox's own, and the frame of the bubbles over heads."""
import math

from PIL import Image, ImageDraw

CELL, OVER = 128, 4  # one sign, and how much bigger it is drawn first
S = CELL * OVER
W = (255, 255, 255, 255)
NONE = (255, 255, 255, 0)
SIGNS = ['chat', 'chat_on', 'bell', 'bell_on', 'menu', 'gear', 'news', 'invite', 'send']


def sheet_cells():
    return {name: ((i % 4) * CELL, i // 4 * CELL) for i, name in enumerate(SIGNS)}


def sign(name):
    im = Image.new('RGBA', (S, S), NONE)
    d = ImageDraw.Draw(im)
    u = S / 24  # the signs are laid out on a grid of 24
    t = 2.1  # how thick a line is

    def box(x, y, w, h, r, color=W):
        d.rounded_rectangle([x * u, y * u, (x + w) * u, (y + h) * u], r * u, fill=color)

    def poly(points, color=W):
        d.polygon([(x * u, y * u) for x, y in points], fill=color)

    def dot(x, y, r, color=W):
        d.ellipse([(x - r) * u, (y - r) * u, (x + r) * u, (y + r) * u], fill=color)

    def line(points, wide=t):
        d.line([(x * u, y * u) for x, y in points], fill=W, width=round(wide * u), joint='curve')
        for x, y in points:
            dot(x, y, wide / 2)

    if name.startswith('chat'):
        box(2.5, 3.5, 19, 14, 3.2)
        poly([(6, 16.5), (6, 22), (12.6, 16.5)])
        if name == 'chat':
            box(2.5 + t, 3.5 + t, 19 - t * 2, 14 - t * 2, 1.4, NONE)
            poly([(6 + t, 15.2), (6 + t, 17.6), (10.2, 15.2)], NONE)
            line([(7.6, 8.6), (16.4, 8.6)], 1.9)
            line([(7.6, 12.3), (13, 12.3)], 1.9)
        else:
            for y, x in ((8.6, 16.4), (12.3, 13)):
                box(6.6, y - 0.95, x - 5.6, 1.9, 0.95, NONE)
    elif name.startswith('bell'):
        def bell(grow, color):
            pts = []
            for i in range(41):  # the dome, then the flare down to the rim
                a = math.pi + math.pi * i / 40
                pts.append((12 + (6.3 + grow) * math.cos(a), 9.4 + (6.3 + grow) * math.sin(a)))
            pts += [(18.3 + grow, 13.4), (20.6 + grow * 1.3, 17.4 + grow), (3.4 - grow * 1.3, 17.4 + grow), (5.7 - grow, 13.4)]
            poly(pts, color)
        bell(0, W)
        line([(3.9, 17.1), (20.1, 17.1)], 1.6)
        if name == 'bell':
            bell(-t, NONE)
        d.pieslice([9 * u, 16.4 * u, 15 * u, 22.4 * u], 0, 180, fill=W)
        d.rectangle([8.5 * u, 18 * u, 15.5 * u, 19.3 * u], fill=NONE)
        box(11, 1.6, 2, 3, 1)
    elif name == 'menu':
        for y in (6, 12, 18):
            line([(4, y), (20, y)], 2.3)
    elif name == 'gear':
        pts = []
        for i in range(8):
            a = math.tau * i / 8
            for off, r in ((-0.27, 7.2), (-0.17, 10), (0.17, 10), (0.27, 7.2)):
                pts.append((12 + r * math.cos(a + off), 12 + r * math.sin(a + off)))
        poly(pts)
        dot(12, 12, 7.6)
        dot(12, 12, 3.4, NONE)
    elif name == 'news':  # a page of what is new
        box(3.5, 2.5, 17, 19, 3)
        box(3.5 + t, 2.5 + t, 17 - t * 2, 19 - t * 2, 1.2, NONE)
        box(7.4, 6.6, 9.2, 4.2, 0.8)
        line([(8.2, 13.8), (15.8, 13.8)], 1.7)
        line([(8.2, 17.2), (13, 17.2)], 1.7)
    elif name == 'invite':
        dot(9.2, 7.6, 4.4)
        d.pieslice([1.4 * u, 13.4 * u, 17 * u, 29 * u], 180, 360, fill=W)
        line([(19.2, 7.2), (19.2, 13.8)])
        line([(15.9, 10.5), (22.5, 10.5)])
    elif name == 'send':
        poly([(2.6, 3.2), (22, 12), (2.6, 20.8), (5.6, 13.1), (14, 12), (5.6, 10.9)])
    return im.resize((CELL, CELL), Image.LANCZOS)


def signs():
    out = Image.new('RGBA', (CELL * 4, CELL * 4), NONE)
    for name, at in sheet_cells().items():
        out.paste(sign(name), at)
    return out


def bubble():
    """White, with a thick dark edge: read against a bright hall and a dark one"""
    n, k = 96, 4
    im = Image.new('RGBA', (n * k, n * k), (20, 18, 28, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, n * k - 1, n * k - 1], 32 * k, fill=(20, 18, 28, 255))
    d.rounded_rectangle([8 * k, 8 * k, (n - 8) * k - 1, (n - 8) * k - 1], 24 * k, fill=W)
    return im.resize((n, n), Image.LANCZOS)


KIT = {'topbar': (signs, None, 4), 'speech': (bubble, (40, 40, 56, 56), 2)}
