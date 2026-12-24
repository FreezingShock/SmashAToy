"""Roblox store page art: the game icon and thumbnail, rendered from the game's own toys and models.
  lune run tools/dump_models /tmp/models.json
  python art/source/store.py <icon|thumb> /tmp/models.json <out dir> [scale] [samples]
Needs bpy (Blender as a Python module), numpy and Pillow. Scale and samples are for quick drafts."""
import json, math, os, random, sys
import bpy
import numpy as np
from mathutils import Euler, Vector
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
from render import add_toy, area, box, camera, mat, render, reset, sun
from machines import add as add_model

HERE = os.path.dirname(os.path.abspath(__file__))
TOYS = os.path.join(HERE, "../../src/shared/Toys")
LOGO = os.path.join(HERE, "../ui/out/logo.png")
INK = (23, 16, 46)


def group(build, pos=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    """Everything `build` adds, moved as one piece. Rotation in degrees."""
    before = set(bpy.context.collection.objects)
    build()
    pivot = bpy.data.objects.new("pivot", None)
    made = set(bpy.context.collection.objects) - before
    bpy.context.collection.objects.link(pivot)
    for o in made:
        if not o.parent:  # a group inside a group moves with its own pivot
            o.parent = pivot
    pivot.location, pivot.scale = pos, (scale,) * 3
    pivot.rotation_euler = [math.radians(a) for a in rot]
    return pivot


def toy(name, pos, scale, turn=0, tilt=0, lean=0):
    return group(lambda: add_toy(f"{TOYS}/{name}.json"), pos, (tilt, lean, turn), scale)


def smashed_toy(name, hit, reach, power, seed=4, drift=(0, 0, 0), lift=None, keep=(), paint=None):
    """A toy with every voxel near `hit` thrown outward, so its real filling and Core show.
    `lift` = (row, move, rotation): everything from that row up comes off as one piece.
    Front voxels in a `keep` color stay put, so the eyes always read.
    `paint` = {"x,y,z": (r, g, b, material)}, a trait's own coat from tools/dump_props."""
    d = json.load(open(f"{TOYS}/{name}.json"))
    w, h, depth = d["grid"]
    cells = {}
    for x, y, z, bw, bh, bd, c in d["blocks"]:
        for i in range(x, x + bw):
            for j in range(y, y + bh):
                for k in range(z, z + bd):
                    cells[i, j, k] = c
    rnd, hit, drift = random.Random(seed), Vector(hit), Vector(drift)
    for (i, j, k), c in cells.items():
        p = Vector((i - w / 2 + .5, k - depth / 2 + .5, j + .5))
        off = p - hit
        near = 1 - off.length / reach
        inside = all((i + a, j + b, k + e) in cells for a, b, e in
                     ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)))
        lifted = lift and j >= lift[0]
        if inside and near < -.45 and not (lift and abs(j - lift[0]) < 2):
            continue
        look = d["palette"][c - 1]
        coat = mat(look["color"], look["kind"])
        if paint and f"{i},{j},{k}" in paint:
            *rgb, kind = paint[f"{i},{j},{k}"]
            coat = mat(tuple(v // 6 * 6 for v in rgb), {"Neon": "Gem", "Metal": "Metal"}.get(kind, "Plastic"))
        o = box(tuple(p - Vector((.5,) * 3)), (1, 1, 1), coat, bevel=.09, gap=.02)
        if lifted:
            turn = Euler([math.radians(a) for a in lift[2]])
            pivot = Vector((0, 0, lift[0]))
            q = p - pivot
            q.rotate(turn)
            o.location, o.rotation_euler = pivot + q + Vector(lift[1]), turn
        elif near > 0 and look["kind"] != "Gem" and not (look["color"] in keep and p.y < 0):
            o.location = p + (off.normalized() + drift) * (.5 + near * power) * rnd.uniform(.5, 1.35)
            o.rotation_euler = [rnd.uniform(0, 3) for _ in range(3)]
            o.scale = (rnd.uniform(.8, 1.15),) * 3


def hammer(pos, rot, scale):
    """The starter hammer from ToolModels, made chunkier so it reads small. The head's gold face
    points down local -Z, the handle runs along local +X."""
    steel, gold = mat((196, 206, 226), "Plastic"), mat((255, 190, 40), "Plastic")
    red, wood, grip = mat((240, 52, 76)), mat((214, 132, 62)), mat((112, 62, 220))

    def build():
        def block(cx, cy, cz, sx, sy, sz, m, bevel=.25):
            box((cx - sx / 2, cy - sy / 2, cz - sz / 2), (sx, sy, sz), m, bevel=bevel)
        block(0, 0, 0, 5, 5, 6, red, .4)
        for z, s in ((-3.5, 5.8), (3.5, 5.8)):
            block(0, 0, z, s, s, 1.6, steel, .35)
        block(0, 0, -4.6, 5, 5, .9, gold, .3)
        block(0, 0, 4.6, 5, 5, .9, gold, .3)
        block(7.5, 0, 0, 10, 1.9, 1.9, wood)
        block(14.5, 0, 0, 5, 2.4, 2.4, grip)
        block(17.4, 0, 0, 1, 2.9, 2.9, gold)
    return group(build, pos, rot, scale)


def crumbs(spots, colors, seed):
    """Loose voxels in flight: (x, y, z, size)."""
    rnd = random.Random(seed)
    for n, (x, y, z, r) in enumerate(spots):
        o = box((x - .5, y - .5, z - .5), (1, 1, 1), mat(colors[n % len(colors)]), bevel=.09)
        o.scale, o.rotation_euler = (r,) * 3, [rnd.uniform(0, 3) for _ in range(3)]


def coin(pos, size, rnd):
    def build():
        import bmesh
        bm = bmesh.new()
        for r, d in ((1, .3), (.72, .38)):
            bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=r, radius2=r, depth=d)
        me = bpy.data.meshes.new("coin")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mat((255, 196, 30)))
        bpy.context.collection.objects.link(bpy.data.objects.new("coin", me))
    group(build, pos, (90 + rnd.uniform(-35, 35), rnd.uniform(-40, 40), rnd.uniform(-30, 30)), size)


GREEN, LIME, ORANGE = (72, 210, 72), (190, 245, 90), (255, 140, 40)


def hero(at=(0, 0, 0), turn=0):
    """Dozer Dino losing its hard hat and half its head to the starter hammer."""
    def build():
        d = json.load(open(f"{TOYS}/dozer_dino.json"))["palette"]
        eyes = [c["color"] for c in d if max(c["color"]) < 70 or min(c["color"]) > 235]
        smashed_toy("dozer_dino", hit=(6.6, 2.4, 13.4), reach=5.9, power=8, drift=(.8, -.35, .15),
                    lift=(16, (-2.6, -1, 2.2), (16, -24, 8)), keep=eyes)
        hammer((9.4, 0, 17.8), (0, 40, -14), .9)
    return group(build, at, (0, 0, turn))


def flash(at, r1, r2, points, color, seed):
    """A flat glowing impact star facing the camera."""
    rnd = random.Random(seed)
    ring = [(math.cos(math.pi * i / points) * r, 0, math.sin(math.pi * i / points) * r)
            for i in range(points * 2) for r in [r2 * rnd.uniform(.8, 1.15) if i % 2 else r1]]
    me = bpy.data.meshes.new("flash")
    me.from_pydata([(0, 0, 0)] + ring, [], [(0, i + 1, (i + 1) % len(ring) + 1) for i in range(len(ring))])
    me.materials.append(mat(color, "Gem"))
    o = bpy.data.objects.new("flash", me)
    o.location = at
    bpy.context.collection.objects.link(o)


# flat layers --------------------------------------------------------------------


def sunburst(w, h, cx, cy, inner, outer, ray, count=14):
    """A glow from the middle with rays, in the pink-to-violet of the game's neon."""
    y, x = np.mgrid[:h, :w].astype(np.float32)
    dx, dy = (x - cx) / h, (y - cy) / h
    far = np.clip(np.hypot(dx, dy) / .85, 0, 1)[..., None]
    img = np.array(inner) * (1 - far) + np.array(outer) * far
    wave = np.sin(np.arctan2(dy, dx) * count)
    edge = np.clip(wave * 14, 0, 1)[..., None] * .55 * (1 - far * .35)
    img = img * (1 - edge) + np.array(ray) * edge * (1 - far * .5) + np.array(outer) * edge * far * .5
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).convert("RGBA")


def spikes(size, cx, cy, r1, r2, n, color, seed):
    rnd = random.Random(seed)
    im = Image.new("RGBA", size)
    pts = []
    for i in range(n * 2):
        r = (r2 * rnd.uniform(.82, 1.12)) if i % 2 else r1
        a = math.pi * i / n + .1
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    ImageDraw.Draw(im).polygon(pts, fill=color)
    return im


def cut_out(im, line, glow, color):
    """Ink outline and neon glow round a picture with a clear background."""
    a = im.getchannel("A").point(lambda v: 255 if v > 90 else 0)
    thick = a.filter(ImageFilter.GaussianBlur(line / 1.6)).point(lambda v: min(255, max(0, (v - 14) * 9)))
    halo = thick.filter(ImageFilter.GaussianBlur(glow)).point(lambda v: min(255, int(v * 1.25)))
    out = Image.new("RGBA", im.size)
    out.paste(Image.new("RGBA", im.size, (*color, 255)), (0, 0), halo)
    out.paste(Image.new("RGBA", im.size, (*INK, 255)), (0, 0), thick)
    return Image.alpha_composite(out, im)


def bloom(im, radius, amount):
    """Soft light from the brightest, most colourful parts."""
    small = im.convert("RGB").resize((im.width // 4, im.height // 4), Image.BILINEAR)
    px = np.asarray(small).astype(np.float32)
    keep = np.clip((px.max(2, keepdims=True) - 215) / 40, 0, 1) * np.clip((px.max(2, keepdims=True) - px.min(2, keepdims=True)) / 90, 0, 1)
    light = Image.fromarray((px * keep).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius / 4)).resize(im.size, Image.BILINEAR)
    light = light.point(lambda v: int(v * amount))
    from PIL import ImageChops
    return ImageChops.screen(im.convert("RGB"), light)


def save(im, path):
    im.convert("RGB").save(path)
    size = os.path.getsize(path) / 1e6
    print(path, im.size, f"{size:.2f} MB")
    assert size < 3, "Roblox takes pictures under 3 MB"


# pictures -----------------------------------------------------------------------


def icon(models, out, scale, samples):
    n = int(1024 * scale)
    s = reset((170, 165, 220), 1.0)
    s.cycles.samples = samples
    sun((42, 0, 25), 3.0, (1, .96, .88))
    area((-18, -14, 16), (0, 0, 10), 3000, 8, (1, .45, .8))
    area((18, 10, 20), (0, 0, 10), 5000, 6, (.4, .85, 1))
    hero()
    crumbs([(9.6, -5, 11.2, 1.3), (8.2, -7, 8.8, 1.0), (10.2, -4, 13.6, .8), (3.6, -3, 19.6, 1.2), (5.4, -3, 21.2, .8),
            (7.4, -6, 6.4, .8), (-8.4, -5, 11.6, .9), (1.5, -3, 21.4, .7)], (ORANGE, LIME, GREEN), 2)
    rnd = random.Random(8)
    for x, y, z, r in ((-7.6, -5, 7.4, 1.35), (9.2, -8, 5.0, 1.4), (-8.4, -3, 14.4, 1.0)):
        coin((x, y, z), r, rnd)
    camera((1.5, 0, 13.5), 54, 10, 14, 90)
    raw = f"{out}/.icon-raw.png"
    render(raw, n, n, True)
    subject = Image.open(raw).convert("RGBA")
    os.remove(raw)
    back = sunburst(n, n, n * .56, n * .42, (255, 120, 225), (72, 24, 190), (150, 60, 255))
    back.alpha_composite(spikes((n, n), n * .66, n * .33, n * .3, n * .52, 13, (255, 236, 90, 255), 3))
    back.alpha_composite(spikes((n, n), n * .66, n * .33, n * .22, n * .39, 13, (255, 255, 240, 255), 5))
    back.alpha_composite(cut_out(subject, n * .013, n * .02, (255, 60, 200)))
    return bloom(back, n * .02, .4)


def thumb(models, out, scale, samples):
    w, h = int(1920 * scale), int(1080 * scale)
    s = reset((92, 74, 190), .8)
    s.cycles.samples = samples
    sun((48, 0, 28), 2.6, (1, .95, .9))
    area((-34, -26, 34), (0, 0, 8), 16000, 14, (1, .4, .8))
    area((44, -6, 34), (8, 0, 8), 16000, 12, (.35, .8, 1))
    # the hall
    tiles = (mat((66, 46, 140)), mat((86, 58, 176)))
    for i in range(-12, 13):
        for j in range(-4, 8):
            box((i * 6 - 3, j * 6 - 3, -.5), (6, 6, .5), tiles[(i + j) % 2], bevel=.08)
    box((-90, 42, -1), (180, 1, 70), mat((44, 26, 104)), bevel=0)
    for z, color in ((33, (255, 60, 190)), (35.4, (60, 225, 255))):
        box((-90, 41, z), (180, .7, .7), mat(color, "Neon"), bevel=.1)
    row = ("vend_rare_drop", "vend_legendary_drop", "claw_machine", "vend_mythic_drop", "vend_epic_drop")
    for n, name in enumerate(row):
        x = -43 + n * 22
        group(lambda: add_model(models[name]), (x, 31, 0), (0, 0, 0), 1.55)
        area((x, 14, 32), (x, 27, 14), 2600, 6)
    # the crowd, all in the game
    toy("boba_axolotl", (-22.6, 0, 0), .56, 24)
    toy("sir_quackers", (-13.2, -5, 0), .58, 16)
    toy("dj_inkwell", (-5.2, 1, 0), .62, 14)
    toy("moon_whale", (27.4, 3, 0), .56, -22)
    # smash pad and hero
    box((.8, -9.5, 0), (20, 19, .9), mat((34, 24, 70)), bevel=.2)
    for a in ((.4, -9.9, 20.8, .6), (.4, 9.3, 20.8, .6), (.4, -9.9, .6, 19.8), (20.6, -9.9, .6, 19.8)):
        box((a[0], a[1], .3), (a[2], a[3], .8), mat((255, 214, 60), "Neon"), bevel=.1)
    hero((10.4, 0, .9), 4)
    flash((17.4, 9, 17.5), 7, 13.5, 13, (255, 214, 40), 3)
    flash((17.4, 8.8, 17.5), 5, 9.5, 13, (255, 255, 225), 5)
    area((4, -34, 26), (10, 0, 9), 9000, 10, (1, .97, .92))
    crumbs([(21.6, -7, 11.5, 1.2), (24.5, -5, 17, 1.0), (20.5, -9, 9, 1.1), (15, -5, 21.5, 1.1), (2.4, -7, 12, 1.0),
            (18.6, -10, 4.6, 1.2), (1, -9, 7, .8)], (ORANGE, LIME, GREEN), 2)
    rnd = random.Random(8)
    for x, y, z, r in ((27.4, -6, 19.6, 1.3), (1.6, -8, 15.4, 1.2), (19.4, -10, 7.4, 1.2), (3.4, -10, 4.4, 1.2), (24.2, -9, 1.9, 1.2)):
        coin((x, y, z), r, rnd)
    camera((2.6, 0, 12.2), 74, 0, 8, 46)
    raw = f"{out}/.thumb-raw.png"
    render(raw, w, h)
    img = bloom(Image.open(raw).convert("RGBA"), w * .01, .4).convert("RGBA")
    os.remove(raw)
    logo = Image.open(LOGO).convert("RGBA")
    img = ImageEnhance.Color(img).enhance(1.15)
    lw = int(w * .5)
    logo = logo.resize((lw, int(lw * logo.height / logo.width)), Image.LANCZOS)
    img.alpha_composite(logo, (int(w * .005), int(h * -.0)))
    return img


if __name__ == "__main__":
    mode, data, folder = sys.argv[1:4]
    size = float(sys.argv[4]) if len(sys.argv) > 4 else 1
    count = int(sys.argv[5]) if len(sys.argv) > 5 else 96
    catalog = {m["id"]: m for m in json.load(open(data))}
    if mode == "icon":
        big = icon(catalog, folder, size, count)
        save(big, f"{folder}/icon-1024.png")
        save(big.resize((512, 512), Image.LANCZOS), f"{folder}/icon-512.png")
    else:
        save(thumb(catalog, folder, size, count), f"{folder}/thumbnail-1920x1080.png")
