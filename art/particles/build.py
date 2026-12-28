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


# Flipbooks: 16 frames of something turning in 3D, 4 to a row, that end where they began ---------------
F = 128   # size of one frame
G = 4     # frames to a row; Roblox calls this Grid4x4


def turned(p, x=0.0, y=0.0, z=0.0):
    """A point turned by angles in degrees, about x, then y, then z."""
    for angle, a, b in ((x, 1, 2), (y, 2, 0), (z, 0, 1)):
        c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        p = list(p)
        p[a], p[b] = p[a] * c - p[b] * s, p[a] * s + p[b] * c
    return p


def lit(corners, low, high):
    """How bright a face is with the light over the left shoulder. Seen from +z, y up."""
    u = [corners[1][i] - corners[0][i] for i in range(3)]
    v = [corners[2][i] - corners[0][i] for i in range(3)]
    n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
    size = math.sqrt(sum(k * k for k in n)) or 1
    n = [k / size * (1 if n[2] >= 0 else -1) for k in n]
    return int(low + (high - low) * max(0, min(1, n[0] * -.42 + n[1] * .7 + n[2] * .58)))


def flat(p):
    """From -1..1 to the pixels of one enlarged frame, inside a margin so frames never bleed."""
    half = F * K / 2
    return (half + p[0] * half * .9, half - p[1] * half * .9)


def book(draw, size=F):
    sheet = Image.new("RGBA", (size * G, size * G), (255, 255, 255, 0))
    for i in range(G * G):
        shade, a = Image.new("L", (size * K, size * K), 0), Image.new("L", (size * K, size * K), 0)
        draw(ImageDraw.Draw(shade), ImageDraw.Draw(a), i / (G * G))
        frame = Image.merge("RGBA", (shade, shade, shade, a)).resize((size, size), Image.LANCZOS)
        sheet.paste(frame, (i % G * size, i // G * size))
    return sheet


def cube_spin():
    """The toy voxel tumbling: a quarter turn looks like none."""
    corner = .56

    def draw(ds, da, t):
        faces = []
        for axis in range(3):
            for side in (-1, 1):
                around = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
                quad = []
                for a, b in around:
                    p = [0, 0, 0]
                    p[axis], p[(axis + 1) % 3], p[(axis + 2) % 3] = side * corner, a * corner, b * corner
                    quad.append(turned(turned(p, y=t * 90), x=34, z=18))
                faces.append((sum(q[2] for q in quad), quad))
        for depth, quad in sorted(faces, key=lambda f: f[0]):
            if depth <= .02:
                continue
            shape = [flat(q) for q in quad]
            for d, fill, edge in ((ds, lit(quad, 142, 285), 70), (da, 255, 255)):
                d.polygon(shape, fill=min(255, fill))
                d.line(shape + shape[:2], fill=edge, width=5 * K, joint="curve")
    return book(draw)


def coin_spin():
    """The coin turning about its height, with a rim; half a turn looks like none."""
    thick = .1

    def draw(ds, da, t):
        def disc(r, z, n=72):
            return [flat(turned((math.cos(i / n * math.tau) * r, math.sin(i / n * math.tau) * r, z), y=t * 180 - 8, x=10)) for i in range(n)]
        front = turned((0, 0, 1), y=t * 180 - 8, x=10)[2] >= 0
        near, far = (thick, -thick) if front else (-thick, thick)
        for step in range(13):  # the rim, as a stack of discs from the back
            edge = disc(.9, far + (near - far) * step / 12)
            ds.polygon(edge, fill=80 if step in (0, 12) else 150)
            da.polygon(edge, fill=255)
        glint = int(40 * max(0, math.cos(math.radians(t * 180 - 30))) ** 6)
        for r, fill in ((.82, 230 + glint), (.6, 165 + glint)):
            ds.polygon(disc(r, near), fill=min(255, fill))
        points = [(math.cos(math.radians(90 + i * 36)) * (.48 if i % 2 == 0 else .21), math.sin(math.radians(90 + i * 36)) * (.48 if i % 2 == 0 else .21)) for i in range(10)]
        ds.polygon([flat(turned((x, y, near), y=t * 180 - 8, x=10)) for x, y in points], fill=255)
    return book(draw)


def confetti_spin():
    """The strip of paper rolling over as it falls."""
    def draw(ds, da, t):
        steps, quads = 14, []
        for i in range(steps):
            quad = []
            for k, side in ((i, -1), (i + 1, -1), (i + 1, 1), (i, 1)):
                along = k / steps * 2 - 1
                quad.append(turned((along * .86, side * .34, .3 * math.sin(along * math.pi)), x=t * 360 + 20, y=16, z=12))
            quads.append((sum(q[2] for q in quad), quad))
        for _, quad in sorted(quads, key=lambda q: q[0]):
            shape = [flat(q) for q in quad]
            fill = lit(quad, 135, 270)
            ds.polygon(shape, fill=min(255, fill))
            ds.line(shape + shape[:1], fill=min(255, fill), width=K)
            da.polygon(shape, fill=255)
            da.line(shape + shape[:1], fill=255, width=K)
    return book(draw)


# Bursts: 16 frames that play once, drawn in blocks like the toys. Each says for a block at x, y (-1 to 1, y
# up) and a time (0 to 1) how much of the block is left and how bright it is, or None for no block ----------
N = 16   # blocks across a frame
FINE = 30   # and across the big ones, whose frames are twice the size


def noise(x, y, seed=0):
    """The same number from 0 to 1 every time for one block."""
    v = math.sin(x * 127.1 + y * 311.7 + seed * 74.7) * 43758.5453
    return v - math.floor(v)


def out(t):
    return 1 - (1 - t) ** 3


def blocks(rule, across=N, size=F):
    def draw(ds, da, t):
        cell = size * K / across
        for row in range(1, across - 1):
            for col in range(1, across - 1):
                x, y = (col + .5) / across * 2 - 1, 1 - (row + .5) / across * 2
                found = rule(x, y, math.hypot(x, y), math.atan2(y, x), t, noise(col, row))
                if not found or found[0] <= .08:
                    continue
                half, light = cell / 2 * min(1, found[0]), max(0, min(1, found[1]))
                cx, cy, edge = (col + .5) * cell, (row + .5) * cell, half * .3
                box = (cx - half, cy - half, cx + half - 1, cy + half - 1)
                ds.rectangle(box, fill=int(120 + 85 * light))
                ds.rectangle((box[0], box[1], box[2] - edge, box[3] - edge), fill=int(150 + 105 * light))
                da.rectangle(box, fill=255)
    return book(draw, size)


def boom():
    """A fireball: a white core, tongues of blocks, then a hollow shell that crumbles."""
    def rule(x, y, r, a, t, k):
        t = (t * 16 + .6) / 16.6
        reach = .92 * out(min(1, t * 1.5)) * (.82 + .18 * math.sin(a * 5 + 1) * math.cos(a * 3))
        hole = max(0, t - .12) / .88 * 1.08
        if r > reach or r < hole * .95:
            return None
        left = 1 if t < .35 else 1 - max(0, (t - .35) / .65 - k * .35) / .65
        return left, 1.15 - r / max(.1, reach) * .75 - t * .35 + k * .15
    return blocks(rule, FINE, F * 2)


def shock():
    """A wave of blocks running outward, breaking up as it goes."""
    def rule(x, y, r, a, t, k):
        front = .12 + .8 * out(t)
        thick = .3 * (1 - t) + .07
        if not front - thick < r < front:
            return None
        return 1 - max(0, t - .3) / .7 * (.55 + k * .6), 1 - (front - r) / thick * .8
    return blocks(rule, FINE, F * 2)


def poof():
    """Smoke in lumps that swells, rises and is eaten away."""
    lumps = [(0, 0, .5), (.38, .1, .36), (-.36, .14, .38), (.12, .4, .34), (-.16, -.34, .34), (.32, -.3, .3)]

    def rule(x, y, r, a, t, k):
        grow = .45 + .6 * out(t)
        inside = max((1 - math.hypot(x / grow - lx, (y - t * .12) / grow - ly) / lr) for lx, ly, lr in lumps)
        if inside <= 0:
            return None
        left = min(1, inside * 4 + .5) - max(0, max(0, t - .2) / .8 * 1.5 - inside * .7 - k * .35) * 2
        return left, .55 + .45 * (y / grow + .2) + inside * .3 - t * .2
    return blocks(rule)


def zap():
    """Forks of lightning that jump to a new place every other frame."""
    def rule(x, y, r, a, t, k):
        step = int(t * 16) // 2
        best = None
        for arm in range(5):
            way = (arm + noise(step, arm, 3) * .7) / 5 * math.tau
            along = x * math.cos(way) + y * math.sin(way)
            across = -x * math.sin(way) + y * math.cos(way)
            if 0 <= along <= .9 * min(1, .5 + t * 2) * (.6 + .4 * noise(arm, step, 5)):
                bend = (noise(int(along * 6), step, arm) - .5) * .42 * min(1, along * 3)
                near = abs(across - bend)
                if near < .085:
                    best = max(best or 0, 1 - near * 5)
        if r < .2 * (1 - t):
            best = 1
        return best and (1.05 - max(0, t - .55) * 2 * (.5 + k * .6), best)
    return blocks(rule)


def bloom():
    """A firework: chains of blocks shoot out along sixteen rays, hang, and go out from the middle."""
    size = F * 2

    def draw(ds, da, t):
        half = size * K / 2
        for arm in range(16):
            way, long = arm * math.tau / 16, (1, .62, .82, .62)[arm % 4]
            for link in range(7):
                age = t * 1.25 - link * .045  # those behind follow the first
                if age <= 0:
                    continue
                far = .9 * long * out(min(1, age)) * (1 - link * .085)
                left = 1 - max(0, t - .38 - (6 - link) * .035 - noise(arm, link) * .12) / .3
                r = (.062 - link * .0062) * (1.1 if arm % 4 == 0 else .9) * min(1, left)
                if r <= .006:
                    continue
                cx, cy, turn = math.cos(way) * far, math.sin(way) * far, way + t * 1.5
                for grow, light in ((1, 150), (.7, 255 - link * 12)):
                    quad = [(half + (cx + math.cos(turn + q * math.pi / 2) * r * grow * 1.3) * half, half - (cy + math.sin(turn + q * math.pi / 2) * r * grow * 1.3) * half) for q in range(4)]
                    ds.polygon(quad, fill=light)
                    if grow == 1:
                        da.polygon(quad, fill=255)
    return book(draw, size)


def swirl():
    """Three arms that turn, wind up and close: something is drawn in or appears."""
    def rule(x, y, r, a, t, k):
        size = .95 * math.sin(math.pi * min(1, .18 + t * .82)) ** .7
        if r > size:
            return None
        arm = math.cos(3 * (a + r * 3.4 - t * math.tau * .9))
        if arm < .1 + r * .35:
            return None
        return .55 + .6 * arm * (1 - r * .4), 1.1 - r * .8
    return blocks(rule, FINE, F * 2)


def flame():
    """A tongue of fire. It ends where it began, so it can also go round and round."""
    def rule(x, y, r, a, t, k):
        up = (y + .9) / 1.75
        if not 0 <= up <= 1:
            return None
        sway = math.sin(up * 4 - t * math.tau) * .16 * up
        top = .86 + .12 * math.sin(t * math.tau * 2)
        if up > top:
            return None
        wide = (.36 + .5 * up) * (1 - (up / top) ** 1.7) ** .8 * (1.25 + .3 * math.sin(up * 9 - t * math.tau * 2))
        near = abs(x - sway) / max(.05, wide)
        return None if near > 1 else (1.2 - up * .55, 1.15 - near * .5 - up * .55)
    return blocks(rule)


def twinkle():
    """A glint: a cross that opens, turns into an X and shuts, with a hard white middle."""
    def rule(x, y, r, a, t, k):
        def cross(u, v, size):
            u, v = abs(u), abs(v)
            return size > .1 and u + v < size and min(u, v) < .13 * (1 - max(u, v) / size) + .065
        c = math.sqrt(.5)
        big, small = math.sin(math.pi * min(1, t * 1.5 + .06)) if t < .64 else 0, math.sin(math.pi * max(0, min(1, (t - .4) / .6)))
        if cross(x, y, big * .98) or cross((x + y) * c, (x - y) * c, small * .72):
            return 1.05 - r * .35, 1.15 - r * .7
        return None
    return blocks(rule)


# More things that turn, and more that play once --------------------------------------------------------

def solid(faces, at, low=120, high=275, edge=70, line=4, cut=0):
    """A draw for `book` of a closed shape: `faces` in 3D, turned for a moment by `at(point, t)`. `cut` makes
    neighbouring faces flash light and dark, like glass."""
    def draw(ds, da, t):
        seen = []
        for face in faces:
            quad = [at(p, t) for p in face]
            u, v = [quad[1][i] - quad[0][i] for i in range(3)], [quad[2][i] - quad[0][i] for i in range(3)]
            if u[0] * v[1] - u[1] * v[0] > 1e-6:  # facing us
                seen.append((sum(q[2] for q in quad) / len(quad), quad))
        for _, quad in sorted(seen, key=lambda f: f[0]):
            shape = [flat(q) for q in quad]
            u, v = [quad[1][i] - quad[0][i] for i in range(3)], [quad[2][i] - quad[0][i] for i in range(3)]
            facing = math.atan2(u[1] * v[2] - u[2] * v[1], u[0] * v[1] - u[1] * v[0])
            fill = int(max(edge, min(255, lit(quad, low, high) + cut * math.sin(facing * 5 + 1))))
            for d, fill, rim in ((ds, fill, edge), (da, 255, 255)):
                d.polygon(shape, fill=fill)
                d.line(shape + shape[:2], fill=rim, width=line * K, joint="curve")
    return draw


def gem_spin():
    """A cut gem turning on its point: eight sides, so an eighth of a turn looks like none."""
    def around(r, y, half=0):
        return [(math.cos((i + half) / 8 * math.tau) * r, y, -math.sin((i + half) / 8 * math.tau) * r) for i in range(8)]
    top, belt = around(.46, .5), around(.86, .16)
    faces = [top]
    for i in range(8):
        j = (i + 1) % 8
        faces += [[top[i], belt[i], belt[j], top[j]], [belt[i], (0, -.88, 0), belt[j]]]
    return book(solid(faces, lambda p, t: turned(turned(p, y=t * 45), x=24, z=8), 165, 262, 84, 3, 62))


def star_spin():
    """A thick toy star turning about its height; half a turn looks like none."""
    points = [(math.cos(math.radians(90 + i * 36)) * (.92 if i % 2 == 0 else .44), math.sin(math.radians(90 + i * 36)) * (.92 if i % 2 == 0 else .44)) for i in range(10)]
    faces = []
    for i in range(10):
        (ax, ay), (bx, by) = points[i], points[(i + 1) % 10]
        faces += [[(0, 0, .3), (ax, ay, .1), (bx, by, .1)], [(0, 0, -.3), (bx, by, -.1), (ax, ay, -.1)], [(ax, ay, .1), (ax, ay, -.1), (bx, by, -.1), (bx, by, .1)]]
    return book(solid(faces, lambda p, t: turned(p, y=t * 180, x=12), 135, 280, 80, 2))


def ticket_spin():
    """A claw ticket rolling end over end, with its bitten ends and a star on it."""
    def draw(ds, da, t):
        def at(x, y):
            return flat(turned((x, y, .16 * math.sin(x * 3)), x=t * 360 + 15, y=22, z=-14))
        rim = [(-.9 + x / 10 * 1.8, .46) for x in range(11)]
        bite = [(.9 - math.sin(k / 8 * math.pi) * .16, .16 - k / 8 * .32) for k in range(9)]
        shape = rim + bite + [(-x, -y) for x, y in rim] + [(-x, -y) for x, y in bite]
        light = lit([turned(p, x=t * 360 + 15, y=22, z=-14) for p in ((-1, -1, 0), (1, -1, 0), (1, 1, 0))], 150, 262)
        for d, fill, edge in ((ds, min(255, light), 85), (da, 255, 255)):
            outline = [at(x, y) for x, y in shape]
            d.polygon(outline, fill=fill)
            d.line(outline + outline[:2], fill=edge, width=4 * K, joint="curve")
        points = [(math.cos(math.radians(90 + i * 36)) * (.3 if i % 2 == 0 else .13), math.sin(math.radians(90 + i * 36)) * (.3 if i % 2 == 0 else .13)) for i in range(10)]
        ds.polygon([at(x, y) for x, y in points], fill=int(light * .55))
        for x in (-.56, .56):
            for k in range(4):
                ds.line([at(x, .4 - k * .22), at(x, .29 - k * .22)], fill=int(light * .55), width=3 * K)
    return book(draw)


def petal_spin():
    """A cupped petal tumbling as it falls."""
    def draw(ds, da, t):
        def at(u, v):  # u along it, v across it
            wide = math.sin(math.pi * min(1, .06 + u * .97)) ** .7 * (.44 + .2 * u)
            return turned((v * wide, u * 1.7 - .85, .5 * (v * wide) ** 2 * 2 + .3 * math.sin(u * 2.6) - .2), x=math.sin(t * math.tau) * 62, y=t * 360, z=18 + 16 * math.sin(t * math.tau))
        quads = []
        for i in range(12):
            for j in range(6):
                quad = [at(u / 12, v / 3 - 1) for u, v in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))]
                quads.append((sum(q[2] for q in quad), quad, i / 12, abs(j - 2.5)))
        for _, quad, u, side in sorted(quads, key=lambda q: q[0]):
            shape = [flat(q) for q in quad]
            fill = min(255, int(lit(quad, 140, 262) * (.8 + .2 * u) * (.9 if side < 1 else 1)))
            ds.polygon(shape, fill=fill)
            ds.line(shape + shape[:1], fill=fill, width=K)
            da.polygon(shape, fill=255)
            da.line(shape + shape[:1], fill=255, width=K)
    return book(draw)


def bubble():
    """A bubble that wobbles, then pops into drops."""
    def rule(x, y, r, a, t, k):
        if t < .72:
            size = .5 + .28 * out(t / .72)
            edge = size * (1 + .06 * math.sin(a * 2 + t * 22))
            shine = math.hypot(x + size * .38, y - size * .4) < size * .2
            if shine:
                return 1, 1.15
            return (1, .55 + .45 * (y / edge)) if edge - .13 < r < edge else None
        fly = (t - .72) / .28
        ray = math.cos(a * 9)
        return (1 - fly * .85, 1) if ray > .55 and abs(r - (.76 + fly * .16)) < .1 else None
    return blocks(rule, 22)


def splash():
    """A crown of drops thrown up out of a pool, falling back."""
    size = F * 2

    def draw(ds, da, t):
        half = size * K / 2

        def dot(x, y, r, light):
            box = (half + (x - r) * half, half - (y + r) * half, half + (x + r) * half, half - (y - r) * half)
            ds.rectangle(box, fill=light)
            da.rectangle(box, fill=255)
        pool = out(min(1, t * 1.3))
        for i in range(44):  # the rim running outward on the water
            a = i / 44 * math.tau
            r = .034 * (1 - t) + .004
            if r > .008 and noise(i, 2) > t * .9 - .25:
                dot(math.cos(a) * .9 * pool, -.62 + math.sin(a) * .22 * pool, r, 190 if math.sin(a) > 0 else 235)
        for arm in range(13):
            lean = (arm / 12 * 2 - 1)
            high = 2.55 + .5 * noise(arm, 7) - abs(lean) * .55
            for link in range(6):
                age = t * 1.12 - link * .035
                if age <= 0:
                    continue
                x, y = lean * .86 * age ** .8, -.62 + high * age - 2.62 * age * age
                r = (.052 - link * .007) * (1 - max(0, t - .7) / .3)
                if y > -.7 and r > .006:
                    dot(x, y, r, 255 if link == 0 else 215 - link * 12)
    return book(draw, size)


def rune():
    """A magic circle: a dashed ring one way, a square and its twin the other, blocks at the corners. Goes round."""
    size = F * 2

    def draw(ds, da, t):
        half = size * K / 2

        def quad(x, y, r, turn, light):
            shape = [(half + (x + math.cos(turn + q * math.pi / 2) * r) * half, half - (y + math.sin(turn + q * math.pi / 2) * r) * half) for q in range(4)]
            ds.polygon(shape, fill=light)
            da.polygon(shape, fill=255)
        for i in range(48):
            a = (i + t * 4) / 48 * math.tau
            quad(math.cos(a) * .88, math.sin(a) * .88, .044 if i % 4 else .068, a + math.pi / 4, 215 if i % 4 else 255)
        for i in range(24):
            if i % 3:
                a = (i - t * 3) / 24 * math.tau
                quad(math.cos(a) * .3, math.sin(a) * .3, .034, a + math.pi / 4, 225)
        for twin in (0, 1):
            turn = -t * math.pi / 4 + twin * math.pi / 4
            corners = [(math.cos(turn + q * math.pi / 2) * .74, math.sin(turn + q * math.pi / 2) * .74) for q in range(4)]
            for q in range(4):
                (ax, ay), (bx, by) = corners[q], corners[(q + 1) % 4]
                for s in range(1, 15):
                    quad(ax + (bx - ax) * s / 15, ay + (by - ay) * s / 15, .024, turn, 200)
                quad(ax, ay, .078, turn, 255)
    return book(draw, size)


def crack():
    """The ground breaking: jagged cracks run out from the middle, glow, and close."""
    size = F * 2
    arms = []
    for arm in range(9):
        x, y, way, path = 0, 0, arm / 9 * math.tau + noise(arm, 1) * .4, [(0, 0)]
        for step in range(9):
            bend = way + (noise(arm, step, 9) - .5) * 1.7
            x, y = x + math.cos(bend) * .115, y + math.sin(bend) * .115
            path.append((x, y))
        arms.append(path)

    def draw(ds, da, t):
        half, reach, left = size * K / 2, out(min(1, t * 2.4)) * 9, 1 - max(0, t - .5) / .5
        for wide, light in ((1, 150), (.5, 255)):
            for arm, path in enumerate(arms):
                for i in range(9):
                    if i > reach:
                        break
                    (ax, ay), (bx, by) = path[i], path[i + 1]
                    r = .085 * (1 - i / 10.5) * left * wide * (1 if arm % 2 else .8)
                    for s in range(5):
                        x, y = ax + (bx - ax) * s / 5, ay + (by - ay) * s / 5
                        if r > .006:
                            box = (half + (x - r) * half, half - (y + r) * half, half + (x + r) * half, half - (y - r) * half)
                            ds.rectangle(box, fill=light)
                            da.rectangle(box, fill=255)
    return book(draw, size)


def beam():
    """A shaft of light made of rising blocks, wide at the foot. Goes round."""
    size = F * 2

    def draw(ds, da, t):
        half = size * K / 2
        for lane in range(11):
            lean = lane / 10 * 2 - 1
            for n in range(5):
                up = (n / 5 + noise(lane, 3) + t * (1 if lane % 2 else 2) / 5 * (5 if lane % 3 == 0 else 5)) % 1
                r = .055 * math.sin(math.pi * up) * (1 - abs(lean) * .55)
                x, y, tall = lean * (.5 - .16 * up), up * 1.84 - .92, r * (2.6 + 2 * noise(lane, n))
                if r > .006:
                    box = (half + (x - r) * half, half - min(.97, y + tall) * half, half + (x + r) * half, half - max(-.97, y - tall) * half)
                    ds.rectangle(box, fill=int(255 - 80 * abs(lean)))
                    da.rectangle(box, fill=255)
    return book(draw, size)


BOOKS = {"cube_spin": cube_spin, "coin_spin": coin_spin, "confetti_spin": confetti_spin, "boom": boom, "shock": shock, "poof": poof,
         "zap": zap, "bloom": bloom, "swirl": swirl, "flame": flame, "twinkle": twinkle,
         "gem_spin": gem_spin, "star_spin": star_spin, "ticket_spin": ticket_spin, "petal_spin": petal_spin, "bubble": bubble,
         "splash": splash, "rune": rune, "crack": crack, "beam": beam}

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
    books = Image.new("RGBA", (F * G * 4, F * G * math.ceil(len(BOOKS) / 4)), (22, 16, 44, 255))
    for i, (name, draw) in enumerate(BOOKS.items()):
        img = draw()
        img.save(OUT / f"{name}.png")
        books.alpha_composite(img.resize((F * G, F * G), Image.LANCZOS), (i % 4 * F * G, i // 4 * F * G))
        print(name)
    books.convert("RGB").save(OUT.parent / "flipbooks.png")
