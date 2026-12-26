"""The game page set: icons and thumbnails, each with the SMASH A TOY words and without.
  lune run tools/dump_models /tmp/models.json
  lune run tools/dump_props /tmp/props.json boba_axolotl:rainbow boba_axolotl:golden     (next to models.json; shots 6 on)
  python art/source/storefront.py <shot|all> /tmp/models.json <out dir> --library <thumb-kit> [--scale .3] [--samples 12] [--words both|yes|no]
Shots: see SHOTS at the bottom. Each picture is rendered in layers (hall, toy, player), so every layer gets its own
sticker line. The player is a Roblox rig from the thumb-kit library, which is not in this repo (art/blender/thumbkit/README.md).
Needs bpy, numpy and Pillow."""
import argparse, ast, contextlib, json, math, os, random, sys
import bpy
from mathutils import Euler, Matrix, Vector
from PIL import Image, ImageChops, ImageEnhance, ImageFilter, ImageOps

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "../blender/thumbkit")
sys.path[:0] = [KIT, HERE]  # both folders have a rig.py; the kit's is the one with the Roblox player
from machines import AXES, add as add_model  # noqa: E402
from render import area, box, camera, mat, render, reset, sun  # noqa: E402
from store import INK, bloom, crumbs, flash, group, smashed_toy, spikes, sunburst, toy  # noqa: E402
import rig  # noqa: E402
import thumb as kit  # noqa: E402

PINK, WHITE, RED = (255, 60, 200), (255, 255, 255), (255, 34, 48)
OPT = None
LAYERS = {}
SEEN = ("MESH", "FONT")  # machine signs are text objects


# layers ----------------------------------------------------------------------------

@contextlib.contextmanager
def layer(name):
    """Everything made inside belongs to this layer."""
    before = set(bpy.data.objects)
    yield
    LAYERS.setdefault(name, []).extend(o.name for o in set(bpy.data.objects) - before if o.type in SEEN)


def shoot(w, h, *names):
    """One see-through picture per layer. The other layers still cast shadows and light on it."""
    out = {}
    s = bpy.context.scene
    for name in names:
        mine = set(LAYERS.get(name, ()))
        for o in s.objects:
            if o.type in SEEN:
                o.visible_camera = o.name in mine
        path = f"{OPT.out}/.{os.getpid()}-{name}.png"
        s.cycles.samples = max(6, OPT.samples // 3) if name == "hall" else OPT.samples
        k = 2 if name == "hall" else 1  # it ends up blurred, so half size looks the same and takes a quarter of the time
        render(path, w // k, h // k, True)
        out[name] = Image.open(path).convert("RGBA").resize((w, h), Image.BICUBIC)
        os.remove(path)
    return out


def sticker(im, *lines, glow=None, glow_size=0):
    """Solid lines round a cut-out picture, inner first: (width, colour), then a soft glow outside them."""
    alpha = im.getchannel("A").point(lambda v: 255 if v > 110 else 0)
    total, shapes = 0, []
    for width, colour in lines:
        total += width
        shapes.append((grow(alpha, total), colour))
    out = Image.new("RGBA", im.size)
    if glow:
        halo = (shapes[-1][0] if shapes else alpha).filter(ImageFilter.GaussianBlur(glow_size)).point(lambda v: min(255, int(v * 1.5)))
        out.paste(Image.new("RGBA", im.size, (*glow, 255)), (0, 0), halo)
    for shape, colour in reversed(shapes):
        out.alpha_composite(Image.merge("RGBA", [*Image.new("RGB", im.size, colour).split(), shape]))
    out.alpha_composite(im)
    return out


def grow(mask, r):
    """A round, smooth-edged thicker copy of a mask. Works at half size when the line is wide."""
    k = 2 if r > 8 else 1
    m = mask.resize((mask.width // k, mask.height // k), Image.BILINEAR) if k > 1 else mask
    left = r / k
    while left > .5:
        step = min(left, 4)
        # an octagon step: square then diamond-ish blur keeps corners round
        m = m.filter(ImageFilter.GaussianBlur(step * .75)).point(lambda v: min(255, max(0, (v - 20) * 6)))
        left -= step
    return m.resize(mask.size, Image.BICUBIC) if k > 1 else m


# things in the scene -----------------------------------------------------------------

def base(sky=(150, 140, 225), strength=1.0):
    LAYERS.clear()
    s = reset(sky, strength)
    s.render.threads_mode, s.render.threads = "FIXED", OPT.threads
    s.render.use_persistent_data = True
    return s


def lights(k=1.0):
    sun((42, 0, 25), 3.0 * k, (1, .96, .88))
    area((-34, -28, 30), (0, 0, 12), 11000 * k, 12, (1, .45, .82))
    area((38, -4, 34), (4, 0, 12), 14000 * k, 10, (.4, .85, 1))
    area((4, -46, 26), (4, 0, 12), 9000 * k, 14, (1, .97, .92))


def library():
    """The rig, hair, hammer and star coin from the thumb-kit library, added to this scene."""
    path = os.path.join(OPT.library, "library.blend")
    want = ["Rig", "Hair", "Hair_puffs", "Hammer", "Coin_proto"]
    with bpy.data.libraries.load(path) as (src, dst):
        dst.collections = [c for c in src.collections if c in want]
    for c in dst.collections:
        bpy.context.scene.collection.children.link(c)
    protos = [o.data for o in kit.coll("Coin_proto").all_objects if o.type == "MESH"]
    for me in protos:
        me.use_fake_user = True
        for m in me.materials:  # the kit's gold mirrors a dark room; here it has to stay bright
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            for name, value in (("Metallic", .45), ("Roughness", .3), ("Emission Strength", .16), ("Emission Color", (1, .42, .01, 1))):
                b.inputs[name].default_value = value
            for old in list(b.inputs["Base Color"].links):
                m.node_tree.links.remove(old)
            b.inputs["Base Color"].default_value = (1, .45, .015, 1)
    kit.drop("Coin_proto")
    return protos


def avatar(at, size, turn, pose, look, grip="two_hand", mirror=False, tool=(5.5, .5), change=None):
    """The player, posed by the thumb-kit rig, `size` scene units per stud."""
    armature = bpy.data.objects["AvatarRig"]
    parts = {o.name: o for o in kit.coll("Rig").all_objects if o.type == "MESH"}
    kit.dress(OPT.library, parts, look)
    p = {**kit.data("poses.json")[pose], **(change or {})}
    solved, butt, way, _ = rig.solve(p, kit.data("grips.json")[grip], parts)
    placed, butt, way = rig.place(solved, butt, way, mirror, 0, (0, 0))
    rig.apply(placed, armature)
    hammer = bpy.data.objects["Hammer"]
    rig.hold(hammer, butt, way, *tool)
    root = bpy.data.objects.new("Player", None)
    bpy.context.collection.objects.link(root)
    armature.parent = hammer.parent = root
    root.location, root.scale, root.rotation_euler = at, (size,) * 3, (0, 0, math.radians(turn))
    bpy.context.view_layer.update()
    return root


def free_hammer(head, way, strike, size, length=8.3):
    """The library hammer on its own: head centre, direction from grip to head, side that strikes."""
    for c in ("Rig", "Hair", "Hair_puffs"):  # an unused player would stand inside the toy and shade it
        kit.drop(c)
    h = bpy.data.objects["Hammer"]
    way = Vector(way).normalized()
    rig.hold(h, Vector(head) - way * length * size, way, length, size, strike)
    bpy.context.view_layer.update()
    return lambda t: Vector(head) - way * t * size  # a point on the handle, t units from the head


def blocky_arm(hand, elbow, up, size, skin=(226, 158, 112), sleeve=(214, 30, 44)):
    """A square Roblox arm in first person: the hand round `hand`, the sleeve running to `elbow` and past it."""
    x = (Vector(elbow) - Vector(hand)).normalized()
    z = (Vector(up) - x * Vector(up).dot(x)).normalized()

    def build():
        s = size
        box((-.62 * s, -.5 * s, -.5 * s), (1.12 * s, s, s), mat(skin, "Trim"), bevel=.07 * s)
        box((.5 * s, -.56 * s, -.56 * s), (.3 * s, 1.12 * s, 1.12 * s), mat(tuple(int(c * .72) for c in sleeve), "Trim"), bevel=.07 * s)
        box((.8 * s, -.53 * s, -.53 * s), (6 * s, 1.06 * s, 1.06 * s), mat(sleeve, "Trim"), bevel=.07 * s)
    g = group(build)
    g.rotation_euler = Matrix((x, z.cross(x), z)).transposed().to_euler()
    g.location = hand


def star_coin(protos, at, r, rot):
    root = bpy.data.objects.new("Coin", None)
    bpy.context.collection.objects.link(root)
    root.location, root.scale, root.rotation_euler = at, (r,) * 3, [math.radians(a) for a in rot]
    for me in protos:
        o = bpy.data.objects.new("Coin", me)
        bpy.context.collection.objects.link(o)
        o.parent = root


def star_coins(protos, spots, seed=1):
    """Coins in the air, faces turned roughly to the front."""
    rnd = random.Random(seed)
    for x, y, z, r in spots:
        star_coin(protos, (x, y, z), r, (90 + rnd.uniform(-38, 38), rnd.uniform(-20, 20), rnd.uniform(-45, 45)))


def coin_heap(protos, middle, rx, ry, height, count, r, seed=1):
    rnd = random.Random(seed)
    for _ in range(count):
        a, d = rnd.uniform(0, 2 * math.pi), math.sqrt(rnd.random())
        z = height * (1 - d) ** .8 * rnd.uniform(.75, 1)
        star_coin(protos, (middle[0] + math.cos(a) * d * rx, middle[1] + math.sin(a) * d * ry, middle[2] + z + r * .2), r * rnd.uniform(.85, 1.1),
                  (rnd.uniform(-28, 28), rnd.uniform(-28, 28), rnd.uniform(0, 360)))


def hall(models, row=("claw_rare_3", "drop_machine", "claw_machine", "cannon_machine", "claw_epic_3"), y=34, glow=1.0):
    """The arcade behind everything: tiles, wall, neon and the machines. Only machines that stand in the game: no vending machines."""
    tiles = (mat((58, 60, 190)), mat((78, 92, 226)))
    for i in range(-14, 15):
        for j in range(-6, 8):
            box((i * 6 - 3, j * 6 - 3, -.5), (6, 6, .5), tiles[(i + j) % 2], bevel=.08)
    box((-110, y + 12, -1), (220, 1, 80), mat((74, 34, 168)), bevel=0)
    for z, color in ((37, (255, 60, 190)), (39.6, (60, 225, 255))):
        box((-110, y + 11, z), (220, .8, .8), mat(color, "Neon"), bevel=.1)
    for n, name in enumerate(row):
        x = (n - (len(row) - 1) / 2) * 23
        group(lambda: add_model(models[name]), (x, y, 0), (0, 0, 0), 1.55)
        area((x, y - 17, 32), (x, y - 4, 14), 3200 * glow, 6)


def pad(x, y, w=20, d=19):
    box((x - w / 2, y - d / 2, 0), (w, d, .9), mat((34, 24, 70)), bevel=.2)
    for a in ((-w / 2 - .4, -d / 2 - .4, w + .8, .7), (-w / 2 - .4, d / 2 - .3, w + .8, .7), (-w / 2 - .4, -d / 2 - .4, .7, d + .8), (w / 2 - .3, -d / 2 - .4, .7, d + .8)):
        box((x + a[0], y + a[1], .3), (a[2], a[3], .8), mat((255, 214, 60), "Neon"), bevel=.1)


def eyes_of(name):
    p = json.load(open(f"{HERE}/../../src/shared/Toys/{name}.json"))["palette"]
    return [c["color"] for c in p if max(c["color"]) < 70 or min(c["color"]) > 235]


def broken(name, at, scale, turn=0, tilt=0, lean=0, **how):
    how.setdefault("keep", eyes_of(name))
    return group(lambda: smashed_toy(name, **how), at, (tilt, lean, turn), scale)


def props():
    """Weapons, gloves and painted toys from tools/dump_props, written next to the models file."""
    return json.load(open(os.path.join(os.path.dirname(os.path.abspath(OPT.models)), "props.json")))


def held(parts, at, ahead, right, size):
    """A weapon from the game: its front points `ahead`, its right side `right`. Gives back weapon point -> scene point."""
    y = Vector(ahead).normalized()
    x = (Vector(right) - y * Vector(right).dot(y)).normalized()
    turn = Matrix((x, y, x.cross(y))).transposed()
    g = group(lambda: add_model({"parts": parts}))
    g.location, g.rotation_euler, g.scale = at, turn.to_euler(), (size,) * 3
    return lambda p: Vector(at) + turn @ (AXES @ Vector(p)) * size


def glove(parts, at, punch, back, size, elbow):
    """One of the game's gloves in first person: knuckles along `punch`, its front decoration toward `back`."""
    down, front = Vector(punch).normalized(), Vector(back)
    front = (front - down * front.dot(down)).normalized()
    turn = Matrix((front.cross(-down), front, -down)).transposed()
    blocky_arm(Vector(at) - down * size * .3, elbow, back, size * .98)
    g = group(lambda: add_model({"parts": parts}))
    g.location, g.rotation_euler, g.scale = at, turn.to_euler(), (size,) * 3


def whole(name, at, scale, turn=0, tilt=0, lean=0, paint=None):
    """An unbroken toy, with a trait's coat when given one."""
    return broken(name, at, scale, turn, tilt, lean, hit=(0, 0, -900), reach=1, power=0, paint=paint) if paint else toy(name, at, scale, turn, tilt, lean)


def no_player():
    for c in ("Rig", "Hair", "Hair_puffs", "Hammer"):
        kit.drop(c)


# the words ---------------------------------------------------------------------------

def glyphs():
    """The logo's own letters, read from the file that draws the logo in the game."""
    for node in ast.parse(open(f"{HERE}/../ui/scenes.py").read()).body:
        if isinstance(node, ast.Assign) and getattr(node.targets[0], "id", "") == "GLYPHS":
            return ast.literal_eval(node.value)
    raise SystemExit("GLYPHS not found in art/ui/scenes.py")


FIRE = ((255, 246, 170), (255, 236, 96), (255, 222, 40), (255, 200, 24), (255, 172, 24), (255, 138, 34), (255, 104, 60), (255, 78, 110), (255, 66, 152), (255, 62, 184))
BLOCKS = (("T", (30, 200, 255), 0), ("O", (84, 226, 48), .7), ("Y", (255, 62, 200), -.5))


def word(name, width):
    """One word of the logo as solid 3D blocks, on a clear ground, `width` pixels wide."""
    path = f"{OPT.out}/.word-{name}-{width}.png"
    if os.path.exists(path):
        return Image.open(path).convert("RGBA")
    G = glyphs()
    s = base((205, 200, 255), .95)
    s.cycles.samples = OPT.samples
    sun((38, 0, 22), 2.4, (1, .98, .94))
    if name == "SMASH":
        rnd = random.Random(11)
        for k, letter in enumerate("SMASH"):
            for j, row in enumerate(G[letter]):
                for i, ch in enumerate(row):
                    if ch != "#":
                        continue
                    x, z = k * 10.3 + i, 9 - j - (k % 2) * .8
                    loose = k == 4 and i >= 7 and j < 3
                    if loose:
                        x, z = x + rnd.uniform(.1, 1.5), z + rnd.uniform(.3, 1.9)
                    o = box((x, 0, z), (1, 3, 1), mat(FIRE[j]), bevel=.08)
                    if loose:
                        o.rotation_euler = [rnd.uniform(-.5, .5) for _ in range(3)]
        mid, wide, tall = (25.2, 0, 5), 53.5, 15
    elif name == "TOY":
        for k, (letter, colour, lift) in enumerate(BLOCKS):
            x = k * 12.6
            box((x, 0, lift), (12, 6, 12), mat(colour), bevel=.9)
            for j, row in enumerate(G[letter]):
                for i, ch in enumerate(row):
                    if ch == "#":
                        box((x + 2 + i, -.9, lift + 9 - j), (1, 1, 1), mat(WHITE), bevel=.05)
        mid, wide, tall = (18.6, 0, 6), 42, 17
    else:
        for j, row in enumerate(G["a"]):
            for i, ch in enumerate(row):
                if ch == "#":
                    box((i, 0, 4 - j), (1, 2.2, 1), mat(WHITE), bevel=.06)
        mid, wide, tall = (2.5, 0, 2.5), 7.4, 8
    cam = camera(mid, 150, -9, 10, 100)
    cam.data.type, cam.data.ortho_scale = "ORTHO", wide
    part = path.replace(".png", f"-{os.getpid()}.png")
    render(part, width, int(width * tall / wide), True)
    os.replace(part, path)  # several shots may run at once
    return Image.open(path).convert("RGBA")


def no_pockets(shape):
    """Fills what the outside cannot reach, so no white slivers show inside the letters."""
    from PIL import ImageDraw
    wide = ImageOps.expand(shape.point(lambda v: 255 if v > 127 else 0), 1, 0)
    ImageDraw.floodfill(wide, (0, 0), 128)
    inside = wide.point(lambda v: 255 if v == 0 else 0).crop((1, 1, wide.width - 1, wide.height - 1))
    return ImageChops.lighter(shape, inside.filter(ImageFilter.MaxFilter(7)))


def lettering(rows, w, line, glow=PINK):
    """The words laid out on a clear picture as wide as `w`, with ink, white rim and glow.
    rows: (word, width, centre x, centre y, tilt) in parts of `w`."""
    im = Image.new("RGBA", (w, w))
    for name, width, x, y, tilt in rows:
        part = word(name, int(w * width)).rotate(tilt, Image.BICUBIC, expand=True)
        im.alpha_composite(part, (max(0, int(w * x - part.width / 2)), max(0, int(w * y - part.height / 2)))) if y * w - part.height / 2 >= 0 and x * w - part.width / 2 >= 0 \
            else im.paste(part, (int(w * x - part.width / 2), int(w * y - part.height / 2)), part)
    ink = no_pockets(grow(im.getchannel("A").point(lambda v: 255 if v > 110 else 0), line))
    solid = Image.merge("RGBA", [*Image.new("RGB", im.size, INK).split(), ink])
    solid.alpha_composite(im)
    return sticker(solid, (line * .62, WHITE), glow=glow, glow_size=line * 1.3)


# finishing -----------------------------------------------------------------------------

def soften(im, r):
    return im.filter(ImageFilter.GaussianBlur(r))


def streaks(size, cx, cy, inner, colour, alpha, count, seed):
    """Speed lines that point at the action."""
    from PIL import ImageDraw
    rnd = random.Random(seed)
    im = Image.new("RGBA", size)
    d, far = ImageDraw.Draw(im), math.hypot(*size)
    for i in range(count):
        a = (i + rnd.random() * .8) / count * 2 * math.pi
        r0, half = inner * rnd.uniform(.9, 1.7), rnd.uniform(.006, .02)
        d.polygon([(cx + math.cos(a) * r0, cy + math.sin(a) * r0), (cx + math.cos(a - half) * far, cy + math.sin(a - half) * far),
                   (cx + math.cos(a + half) * far, cy + math.sin(a + half) * far)], fill=(*colour, alpha))
    return im


def finish(im, color=1.16, glow=.35):
    im = bloom(im, im.width * .012, glow)
    return ImageEnhance.Color(im).enhance(color)


def save(im, name):
    im = im.convert("RGB")
    path = f"{OPT.out}/{name}.png"
    im.save(path)
    if os.path.getsize(path) > 2.9e6:  # Roblox takes pictures under 3 MB
        os.remove(path)
        path = path[:-3] + "jpg"
        im.save(path, quality=95, subsampling=0)
    print("SAVED", path, im.size, f"{os.path.getsize(path) / 1e6:.2f} MB", flush=True)


# shots -----------------------------------------------------------------------------------
# Every shot returns {words?: picture}. The words never cover a face, a hand or the hit, and nothing that matters
# sits on the bottom edge, where Roblox lays the player count.

GREEN, LIME, ORANGE = (72, 210, 72), (190, 245, 90), (255, 140, 40)
HERO_LOOK = {"face": "grin", "outfit": "red", "hair": "pal"}
LOCKUP = (("SMASH", .47, .252, .1, 3), ("TOY", .3, .285, .232, 3), ("A", .056, .098, .215, 3))
SPLIT = (("SMASH", .43, .232, .085, 4), ("TOY", .27, .845, .094, -4), ("A", .05, .678, .1, -4))
HEADER = (("SMASH", .42, .27, .082, 2), ("TOY", .25, .72, .084, -3), ("A", .055, .535, .092, 4))  # one line, for scenes with a face on the left
ICON_WORDS = (("SMASH", .93, .495, .15, 2.5), ("TOY", .64, .59, .865, -2.5), ("A", .13, .175, .872, 4))


def wants():
    return {"both": (False, True), "yes": (True,), "no": (False,)}[OPT.words]


def frame(cam, zoom=1.0, x=0.0, y=0.0, lens=[None]):
    """Moves the picture without moving the camera: x and y in parts of the width."""
    if "lens" not in cam:
        cam["lens"] = cam.data.lens
    cam.data.lens, cam.data.shift_x, cam.data.shift_y = cam["lens"] * zoom, x, y


def dino_parts():
    smashed = dict(hit=(6.6, 2.4, 13.4), reach=5.9, power=8, drift=(.8, -.35, .15), lift=(16, (-2.6, -1, 2.2), (16, -24, 8)))
    broken("dozer_dino", (0, 0, 0), 1, **smashed)


def icon_layers(cam, frames, layers, back, over=()):
    n, out = int(1024 * OPT.scale), {}
    for words in wants():
        frame(cam, *frames[words])
        got = shoot(n, n, *layers)
        im = back(n, words)
        for name in layers:
            line = [(n * .019, WHITE)] if name in ("player", "fist") else [(n * .012, INK)]
            im.alpha_composite(sticker(got[name], *line, glow=PINK, glow_size=n * .018))
        im = finish(im).convert("RGBA")
        if words:
            im.alpha_composite(lettering(ICON_WORDS, n, n * .013))
        out[words] = im
    return out


def rays(inner, outer, ray, cx, cy, star=None):
    def make(n, _words):
        im = sunburst(n, n, n * cx, n * cy, inner, outer, ray)
        if star:
            x, y, r = star
            im.alpha_composite(spikes((n, n), n * x, n * y, n * r * .58, n * r, 13, (255, 214, 20, 255), 3))
            im.alpha_composite(spikes((n, n), n * x, n * y, n * r * .42, n * r * .74, 13, (255, 250, 190, 255), 5))
        return im
    return make


VIOLET = ((255, 120, 225), (72, 24, 190), (150, 60, 255))
AQUA = ((190, 250, 255), (0, 110, 235), (40, 190, 255))


def icon_dino(models):
    """Today's icon, kept and sharpened: the hammer just lifted off, more face, star coins."""
    base()
    coins = library()
    lights()
    with layer("toy"):
        dino_parts()
        crumbs([(9.6, -5, 9.2, 1.3), (10.2, -4, 12.6, .9), (3.6, -3, 21.6, 1.2), (7.4, -6, 6.0, .9), (-9.4, -5, 11.6, 1.0)], (ORANGE, LIME, GREEN), 2)
        star_coins(coins, [(-8.6, -5, 6.4, 1.7), (10.2, -8, 4.6, 1.8), (-9.4, -3, 15.4, 1.3)], 8)
    free_hammer((12.6, -1, 18.4), (-.66, .1, .62), (-.7, 0, -.72), 2.3)
    LAYERS["player"] = [o.name for o in bpy.data.objects["Hammer"].children_recursive]
    cam = camera((1.8, 0, 13.4), 54, 10, 12, 90)
    return icon_layers(cam, {False: (.94, .035, .01), True: (.72, 0, .0)}, ("toy", "player"), rays(*VIOLET, .56, .42, (.68, .36, .56)))


def icon_player(models):
    """The approved player, hammer cocked, over a toy that knows what is coming."""
    base()
    coins = library()
    lights()
    with layer("toy"):
        toy("boba_axolotl", (-5.6, -8, 0), .92, 18)
        star_coins(coins, [(12.5, -12, 4.2, 1.7), (-9.4, -8, 23, 1.5), (12.6, -6, 25.4, 1.4)], 5)
    avatar((4.6, 4, 0), 4.6, -4, "windup", HERO_LOOK, change={"head": [-14, 6, 6]})
    LAYERS["player"] = player_meshes()
    cam = camera((.8, 0, 15.6), 74, 0, 6, 80)
    return icon_layers(cam, {False: (.94, .035, -.03), True: (.8, .02, .0)}, ("player", "toy"), rays(*AQUA, .5, .45))


def player_meshes():
    names = [o.name for c in ("Rig", "Hair", "Hair_puffs", "Hammer") if kit.coll(c) for o in kit.coll(c).all_objects if o.type == "MESH"]
    return names


def pov(models):
    """Your own two hands, the hammer, and a panda coming apart. Shared by the icon and the thumbnail."""
    with layer("toy"):
        broken("ramen_panda", (-6, 4, .9), 1.12, 10, hit=(7.4, -2, 16.4), reach=7.6, power=9, drift=(.7, .1, .7), seed=6)
    way, head = Vector((-.26, .66, .70)), Vector((8.6, -3, 23.4))
    at = free_hammer(head, way, (-.8, .1, -.5), 2.35, 8.3)
    bpy.data.objects["butt"].hide_render = True  # it pokes through the lower sleeve
    LAYERS["player"] = [o.name for o in bpy.data.objects["Hammer"].children_recursive]
    with layer("player"):
        blocky_arm(at(4.9), at(4.9) + Vector((-5, -9, -12)), (0, 0, 1), 3.1)
        blocky_arm(at(6.9), at(6.9) + Vector((7, -8, -9)), (0, 0, 1), 3.1)


def icon_pov(models):
    base()
    coins = library()
    lights(.85)
    pov(models)
    with layer("toy"):
        crumbs([(12, -6, 13, 1.4), (-11, -4, 21, 1.2), (4, -6, 25, 1.1)], ((250, 250, 255), RED, (255, 214, 60)), 3)
        star_coins(coins, [(-11.5, -6, 13, 1.7), (-10, -8, 4.6, 1.9), (2.6, -4, 27, 1.4)], 4)
    cam = camera((.6, 0, 13.6), 56, 0, 17, 58)
    return icon_layers(cam, {False: (1.05, .01, 0), True: (.82, 0, 0)}, ("toy", "player"), rays((255, 246, 150), (255, 104, 20), (255, 190, 40), .5, .42, (.66, .3, .5)))


def icon_burst(models):
    """One rare toy popping open with its Core shining: no contact at all, so the safest one for Roblox's icon rules."""
    base()
    coins = library()
    lights(.72)
    for c in ("Rig", "Hair", "Hair_puffs", "Hammer"):
        kit.drop(c)
    with layer("toy"):
        broken("milk_cat", (-.6, 0, 0), 1.3, 8, hit=(6.6, 0, 13.6), reach=5.4, power=9, drift=(.8, -.1, .4), lift=(14, (-1.6, -.6, 2.4), (12, -20, 6)))
        crumbs([(10.5, -6, 15, 1.7), (-9.5, -5, 24, 1.3), (12, -5, 20, 1.3)], ((255, 92, 170), (60, 170, 255), (255, 214, 60)), 3)
        star_coins(coins, [(-11.6, -6, 5.6, 1.8), (12.2, -8, 6.6, 1.9), (-11, -3, 20, 1.4)], 3)
    cam = camera((.6, 0, 14.0), 62, 8, 9, 84)
    return icon_layers(cam, {False: (1, 0, 0), True: (.74, 0, 0)}, ("toy",), rays((255, 150, 235), (108, 20, 200), (196, 60, 255), .5, .45, (.64, .4, .56)))


def wide(cam, frames, layers, words_at, blur=.0035, lines=None, tint=None, toy_line=INK):
    """One 16:9 picture from its layers: soft hall, speed lines, toy, player, words."""
    w, h, out = int(1920 * OPT.scale), int(1080 * OPT.scale), {}
    for words in wants():
        frame(cam, *frames[words])
        got = shoot(w, h, *layers)
        im = Image.new("RGBA", (w, h), (70, 40, 170, 255))
        for name in layers:
            if name == "hall":
                im.alpha_composite(soften(got[name], w * blur))
                if tint:
                    im = ImageChops.screen(im.convert("RGB"), tint(w, h, words)).convert("RGBA")
                if lines:
                    im.alpha_composite(lines(w, h, words))
            elif name == "player":
                im.alpha_composite(sticker(got[name], (w * .0115, WHITE)))
            elif name in ("toy", "prize"):
                im.alpha_composite(sticker(got[name], (w * .0062, toy_line)))
            else:
                im.alpha_composite(got[name])
        im = finish(im).convert("RGBA")
        if words:
            im.alpha_composite(lettering(words_at, w, w * .0072).crop((0, 0, w, h)))
        out[words] = im
    return out


def burst_at(x, y, r, dx=0, dy=0):
    """A yellow and white impact star, in parts of the width; dx, dy move it in the version with words."""
    def make(w, h, words):
        cx, cy = w * (x + dx * words), w * (y + dy * words)
        im = streaks((w, h), cx, cy, w * r * .7, (255, 255, 255), 44, 26, 3)
        im.alpha_composite(spikes((w, h), cx, cy, w * r * .58, w * r, 13, (255, 214, 20, 255), 3))
        im.alpha_composite(spikes((w, h), cx, cy, w * r * .42, w * r * .74, 13, (255, 250, 190, 255), 5))
        return im
    return make


def thumb_hit(models):
    """Today's thumbnail, cleaner: one giant hit, the crowd smaller and softer behind it."""
    base((110, 90, 215), .85)
    coins = library()
    lights()
    with layer("hall"):
        hall(models)
        toy("boba_axolotl", (-25, 8, 0), .74, 24)
        toy("sir_quackers", (-13, 10, 0), .74, 12)
        toy("milk_cat", (29, 9, 0), .74, -22)
        pad(6, 0)
    with layer("toy"):
        group(dino_parts, (6, 0, .9), (0, 0, 4), 1.12)
        crumbs([(19.6, -7, 9.5, 1.5), (22.5, -5, 15, 1.2), (-4, -7, 22, 1.2), (14.6, -10, 4.6, 1.4), (-6, -9, 8, 1.1)], (ORANGE, LIME, GREEN), 2)
        star_coins(coins, [(25, -6, 8.6, 1.8), (-7.6, -8, 14.4, 1.7), (-10, -10, 4.4, 1.9), (21, -9, 3.4, 1.7), (30, -4, 17, 1.4)], 8)
    free_hammer((20.4, -1, 21.6), (-.72, .1, .5), (-.75, 0, -.66), 2.7)
    LAYERS["player"] = [o.name for o in bpy.data.objects["Hammer"].children_recursive]
    cam = camera((6, 0, 12.6), 78, 0, 8, 62)
    return wide(cam, {False: (.95, .03, .02), True: (.8, -.125, .01)}, ("hall", "toy", "player"), LOCKUP, lines=burst_at(.6, .2, .24, .115, .02))


def thumb_pov(models):
    """First person: the shot that did well for the games in the research, with this game's own hammer and toy."""
    base((110, 90, 215), .85)
    coins = library()
    lights(.85)
    with layer("hall"):
        hall(models)
        pad(-6, 4, 22, 20)
        coin_heap(coins, (-6, -12, 0), 20, 4, 1.6, 80, 1.3, 2)
    pov(models)
    with layer("toy"):
        crumbs([(13, -6, 12, 1.4), (-13, -4, 19, 1.3), (5, -6, 26, 1.1), (18, -2, 18, 1.2)], ((250, 250, 255), RED, (255, 214, 60)), 3)
        star_coins(coins, [(-17, -6, 13, 1.7), (-21, -2, 21, 1.5), (-13, -9, 6, 1.8), (25, 0, 12, 1.6), (30, 2, 21, 1.5), (-27, 0, 8, 1.6)], 4)
    cam = camera((0, 0, 13.4), 56, 0, 15, 40)
    return wide(cam, {False: (1.03, 0, .01), True: (.88, -.125, 0)}, ("hall", "toy", "player"), LOCKUP, blur=.005, lines=burst_at(.56, .17, .22, .1, .035))


def stage(models, k=.85, spot=(-6, 4), **row):
    """Hall, lights and coins for a first-person picture."""
    base((110, 90, 215), .85)
    coins = library()
    lights(k)
    with layer("hall"):
        hall(models, **row)
        pad(*spot, 22, 20)
        coin_heap(coins, (spot[0], -12, 0), 20, 4, 1.6, 80, 1.3, 2)
    return coins


POV_COINS = [(-17, -6, 13, 1.7), (-21, -2, 21, 1.5), (-15, -9, 6, 1.8), (25, 0, 12, 1.6), (30, 2, 21, 1.5), (-27, 0, 8, 1.6)]


def thumb_saw(models):
    """First person with the Buzz Saw: a burger sliced through its filling."""
    coins = stage(models)
    no_player()
    with layer("toy"):
        broken("burger_frog", (-5, 3, .9), 1.12, 6, hit=(7.4, -3, 9), reach=6.4, power=11, drift=(.7, -.5, .8), lift=(9, (-1.8, -.5, 2.4), (4, -15, 6)))
        crumbs([(12, -8, 16, 1.3), (-13, -5, 20, 1.2), (8, -8, 20, 1.0)], ((255, 196, 80), GREEN, RED), 3)
        star_coins(coins, POV_COINS, 4)
    with layer("player"):
        at = held(props()["tools"]["saw"][0], (13.8, -12.4, 13.6), (-.78, .62, -.1), (-.16, -.56, .81), 5.7)
        blocky_arm(at((0, 1.75, -.35)), at((0, 1.75, -.35)) + Vector((-3, -12, -9)), (0, 0, 1), 3.6)
        blocky_arm(at((0, -.1, .75)), at((0, -.1, .75)) + Vector((8, -9, -6)), (0, 0, 1), 3.6)
    cam = camera((0, 0, 13.4), 56, 0, 17, 40)
    return wide(cam, {False: (1.03, 0, .01), True: (.87, -.175, .01)}, ("hall", "toy", "player"), LOCKUP, blur=.005, lines=burst_at(.56, .3, .22, .14, .0))


def thumb_gloves(models):
    """First person with boxing gloves: a right hook to the jaw."""
    coins = stage(models)
    no_player()
    with layer("toy"):
        broken("sushi_sumo", (-5, 4, .9), 1.5, 12, hit=(7.4, -4, 8), reach=6.4, power=13, drift=(.7, 0, .8), seed=6, lift=(12, (-1.4, 0, 1.8), (0, -14, 0)))
        crumbs([(12, -6, 21, 1.4), (-14, -4, 19, 1.3), (6, -6, 25, 1.1)], ((255, 140, 90), WHITE, GREEN), 3)
        star_coins(coins, POV_COINS, 4)
    pair = props()["tools"]["glove"][2]
    with layer("player"):
        glove(pair, (8.4, -9, 13.2), (-.7, .7, .1), (.1, -.7, .75), 5.4, (24, -26, 7))
        glove(pair, (-14.5, -22, 9.6), (.35, .5, .8), (.2, -.8, .5), 3.9, (-19, -32, -4))
    cam = camera((0, 0, 13.4), 56, 0, 15, 40)
    return wide(cam, {False: (1.03, 0, .01), True: (.87, -.175, .01)}, ("hall", "toy", "player"), LOCKUP, blur=.005, lines=burst_at(.56, .24, .23, .14, .03))


def thumb_rainbow(models):
    """First person with the Slugger Bat: a Rainbow axolotl bursts into colours."""
    coins = stage(models, 1.02)
    no_player()
    kit_props = props()
    with layer("toy"):
        broken("boba_axolotl", (-5.5, 4, .9), 1.14, 6, hit=(8, -3, 8.6), reach=7.6, power=15, drift=(.7, -.2, .5), seed=6, paint=kit_props["toys"]["boba_axolotl:rainbow"])
        star_coins(coins, POV_COINS, 4)
    with layer("player"):
        along = Vector((-.66, .46, .6)).normalized()  # grip to barrel
        at = held(kit_props["tools"]["bat"][0], Vector((7.8, -5, 14.4)) - along * 2.5 * 6.4, (.1, -1, .4), Vector((.1, -1, .4)).cross(along), 6.4)
        for y, elbow in ((-.1, (7, -10, -8)), (.75, (-5, -11, -10))):
            blocky_arm(at((0, y, 0)), at((0, y, 0)) + Vector(elbow), (0, 0, 1), 3.3)
    cam = camera((0, 0, 13.4), 56, 0, 15, 40)
    return wide(cam, {False: (1.03, 0, .01), True: (.87, -.175, .01)}, ("hall", "toy", "player"), LOCKUP, blur=.005, lines=burst_at(.56, .26, .23, .14, .03))


def thumb_grab(models):
    """From inside the claw machine: the claw has the golden toy and its new owner is at the glass."""
    base((120, 90, 225), .95)
    coins = library()
    lights()
    gold = props()["toys"]["boba_axolotl:golden"]
    with layer("hall"):
        hall(models, y=52)
    avatar((-13, 15, 0), 4.3, 12, "victory", {"face": "shocked", "outfit": "red", "hair": "pal"}, grip="one_hand", mirror=True)
    for o in bpy.data.objects["Hammer"].children_recursive:
        o.hide_render = True
    LAYERS["player"] = player_meshes()
    with layer("toy"):
        for x in (-31, 29.6):
            box((x, 11, -4), (1.6, 1.6, 44), mat(PINK, "Neon"), bevel=.2)
        box((-32, 11, 31.4), (64, 1.6, 1.6), mat((60, 225, 255), "Neon"), bevel=.2)
        for name, x, y, z, s, t, lean in (("sir_quackers", -23, 1, -3, .85, 20, 12), ("milk_cat", -8, 1, -5, .95, 10, -8), ("burger_frog", 5, 3, -7, .9, -6, 6),
                                          ("ramen_panda", 24.5, 1, -4, .9, -20, -12), ("cactus_cowboy", 15, -3, -8, .95, -12, 10), ("moon_whale", -15.5, -5, -8.5, .8, 18, -10)):
            toy(name, (x, y, z), s, t, 0, lean)
        star_coins(coins, [(-25, -4, 20, 1.6), (24, -4, 17, 1.6), (-3, -4, 13, 1.3)], 4)
    with layer("prize"):
        big_claw((9, 0, 28.6), .74)
        whole("boba_axolotl", (9, 0, 9), .92, -8, 0, 5, gold)
    cam = camera((0, 0, 15), 66, 0, 7, 44)
    glow = lambda w, h, t: streaks((w, h), w * .62, h * .4, w * .1, (255, 236, 120), 100, 22, 5)
    return wide(cam, {False: (1, 0, 0), True: (.88, 0, .045)}, ("hall", "player", "toy", "prize"), HEADER, lines=glow)


def fireball(middle, r, count, seed=3, clear=(13, 18)):
    """A blast in cubes: white hot inside, then yellow, orange, pink and dark smoke at the rim."""
    rnd = random.Random(seed)
    for _ in range(count):
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
        far = rnd.random() ** .5
        colour = next(c for edge, c in ((.45, (255, 246, 190)), (.68, (255, 214, 50)), (.86, (255, 132, 24)), (.95, (255, 60, 70)), (2, (92, 40, 130))) if far + rnd.uniform(-.07, .07) < edge)
        s = r * rnd.uniform(.12, .24)
        spot = Vector(middle) + d * far * r * rnd.uniform(.9, 1.15)
        if spot.y < clear[0] and spot.z < clear[1]:  # a cube that cuts into the toy leaves a black patch on it
            continue
        o = box((-s / 2,) * 3, (s, s, s), mat(colour, "Plastic" if colour[0] < 100 else "Neon"), bevel=s * .06)
        o.location = spot
        o.active_material.cycles.emission_sampling = "NONE"  # hundreds of glowing cubes as real lights take far longer
        o.rotation_euler = [rnd.uniform(0, 3) for _ in range(3)]


def thumb_boom(models):
    """The Boom Bundle goes off inside a toy and the player runs for it."""
    base((110, 90, 215), .85)
    coins = library()
    lights(.9)
    with layer("hall"):
        hall(models)
    with layer("blast"):
        fireball((13, 8, 19), 18, 620)
    with layer("toy"):
        broken("volcano_tortoise", (13, 0, 1), 1.3, -10, hit=(1, 2, 15), reach=9, power=17, drift=(0, -.2, .5), seed=5)
        star_coins(coins, [(-4, -8, 24, 1.6), (30, -8, 22, 1.7), (28, -12, 6, 1.8), (-1, -10, 5, 1.6)], 4)
    avatar((-14, -10, 0), 3.5, 22, "victory", {"face": "scared", "outfit": "teal", "hair": "puffs", "skin": [150, 94, 60]}, grip="one_hand", mirror=True,
           change={"lean": 14, "front_reach": .9, "back_reach": .8, "at": [0, 0, 1.65]})
    for o in bpy.data.objects["Hammer"].children_recursive:
        o.hide_render = True
    LAYERS["player"] = player_meshes()
    cam = camera((1, 0, 14), 80, 0, 6, 56)
    lines = lambda w, h, t: streaks((w, h), w * .64, h * .48, w * .2, (255, 240, 170), 110, 30, 3)
    return wide(cam, {False: (1, 0, 0), True: (.88, 0, .05)}, ("hall", "blast", "toy", "player"), HEADER, lines=lines)


def thumb_giant(models):
    """Scale: a Colossal toy fills the hall and one small player squares up to it."""
    base((110, 90, 215), .85)
    coins = library()
    lights()
    with layer("hall"):
        hall(models, y=40)
    with layer("toy"):
        toy("geode_dragon", (13, 10, 0), 1.6, -16)
        star_coins(coins, [(-24, -6, 4, 1.5), (-5, -12, 3, 1.5)], 4)
    avatar((-14, -4, 0), 2.75, 10, "windup", HERO_LOOK, mirror=True)
    LAYERS["player"] = player_meshes()
    cam = camera((1, 0, 17.4), 92, 0, 1, 50)
    return wide(cam, {False: (1.03, 0, 0), True: (.98, -.04, 0)}, ("hall", "toy", "player"), LOCKUP, lines=lambda w, h, t: streaks((w, h), w * .64, h * .45, w * .2, (255, 255, 255), 40, 26, 3))


def big_claw(at, size, spread=26):
    """The machine's claw, large: a hub on a cable and four jointed fingers closing under the toy."""
    steel, gold, red = mat((206, 216, 236), "Metal"), mat((255, 190, 40), "Plastic"), mat((240, 52, 76))

    def build():
        box((-.5, -.5, 4), (1, 1, 40), mat((60, 50, 90)), bevel=.1)
        box((-3, -3, 1.6), (6, 6, 3), red, bevel=.5)
        box((-2.2, -2.2, 4.4), (4.4, 4.4, 1.4), gold, bevel=.4)
        box((-3.6, -3.6, .6), (7.2, 7.2, 1.2), steel, bevel=.4)
        for k in range(4):
            def finger():
                group(lambda: box((-.8, -.8, 0), (1.6, 1.6, 12.4), steel, bevel=.3), (3, 0, 1), (0, 180 - 58, 0))
                group(lambda: box((-.8, -.8, 0), (1.6, 1.6, 15), steel, bevel=.3), (13.2, 0, -5.4), (0, 180 + 6, 0))
                group(lambda: box((-1.2, -1.2, -1.2), (2.4, 2.4, 2.4), gold, bevel=.4), (13.2, 0, -5.4))
                group(lambda: box((-.8, -.8, 0), (1.6, 1.6, 7), gold, bevel=.3), (11.8, 0, -20), (0, 180 + 62, 0))
            group(finger, rot=(0, 0, 45 + 90 * k))
    return group(build, at, (0, 0, 8), size)


def thumb_claw(models):
    """The other half of the loop: the claw lifts a Divine toy and the player loses it."""
    base((120, 90, 225), .9)
    coins = library()
    lights()
    with layer("hall"):
        hall(models, ("claw_rare_3", "claw_epic_3", "claw_divine_3", "claw_mythic_3", "claw_legendary_3"))
        for n, (name, x, y, t) in enumerate((("milk_cat", -20, 8, 20), ("ramen_panda", 0, 14, 0), ("burger_frog", 14, 9, -8), ("dozer_dino", 30, 10, -20))):
            toy(name, (x, y, 0), .7, t)
    with layer("toy"):
        big_claw((10, 0, 26.4), .74)
        toy("honey_queen", (10, 0, 6.6), .86, -6, 0, 5)
        star_coins(coins, [(-4, -6, 24, 1.4), (24.5, -5, 23, 1.6), (26, -8, 7, 1.7), (-5, -8, 4, 1.7)], 4)
    avatar((-15, -6, 0), 2.9, 14, "victory", {"face": "shocked", "outfit": "teal", "hair": "puffs", "skin": [150, 94, 60]}, grip="one_hand", mirror=True)
    for o in bpy.data.objects["Hammer"].children_recursive:  # both hands up, nothing in them
        o.hide_render = True
    LAYERS["player"] = player_meshes()
    cam = camera((1, 0, 16), 80, 0, 5, 56)
    glow = lambda w, h, t: streaks((w, h), w * (.62 + .08 * t), h * .5, w * .1, (255, 236, 120), 90, 22, 5)
    return wide(cam, {False: (1, 0, 0), True: (.95, -.08, 0)}, ("hall", "toy", "player"), LOCKUP, lines=glow)


def thumb_payday(models):
    """The payoff: a toy bursts, coins pour, the player stands on the pile."""
    base((110, 90, 215), .85)
    coins = library()
    lights()
    with layer("hall"):
        hall(models)
    with layer("toy"):
        broken("boba_axolotl", (14, 2, 1), 1.3, -6, hit=(-8, -1, 18.5), reach=6.2, power=9, drift=(-.8, -.4, .6), seed=9)
        coin_heap(coins, (2, -4, 0), 34, 9, 5.5, 300, 1.55, 5)
        rnd = random.Random(12)
        spots = [(rnd.uniform(-34, 36), rnd.uniform(-8, 2), rnd.uniform(9, 31), rnd.uniform(1.3, 2)) for _ in range(44)]
        star_coins(coins, [c for c in spots if not 2 < c[0] < 27], 6)  # none over the toy's face
    avatar((-9, -5, 4.2), 3.5, 8, "victory", HERO_LOOK, grip="one_hand", mirror=False)
    LAYERS["player"] = player_meshes()
    cam = camera((1, 0, 15), 80, 0, 7, 58)
    return wide(cam, {False: (1, 0, 0), True: (.84, 0, .055)}, ("hall", "toy", "player"), SPLIT, lines=burst_at(.56, .27, .2, 0, .02))


SHOTS = {"icon-1-dino": icon_dino, "icon-2-player": icon_player, "icon-3-first-person": icon_pov, "icon-4-burst": icon_burst,
         "thumb-1-big-hit": thumb_hit, "thumb-2-first-person": thumb_pov, "thumb-3-giant": thumb_giant, "thumb-4-claw": thumb_claw,
         "thumb-5-payday": thumb_payday, "thumb-6-buzz-saw": thumb_saw, "thumb-7-boxing": thumb_gloves, "thumb-8-claw-grab": thumb_grab,
         "thumb-9-rainbow": thumb_rainbow, "thumb-10-boom": thumb_boom}


def main():
    global OPT
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("shot", choices=[*SHOTS, "all"])
    p.add_argument("models")
    p.add_argument("out")
    p.add_argument("--library", required=True)
    p.add_argument("--scale", type=float, default=1)
    p.add_argument("--samples", type=int, default=96)
    p.add_argument("--words", choices=("both", "yes", "no"), default="both")
    p.add_argument("--threads", type=int, default=os.cpu_count())
    OPT = p.parse_args()
    OPT.out = os.path.abspath(OPT.out)
    OPT.library = os.path.abspath(OPT.library)
    os.makedirs(OPT.out, exist_ok=True)
    models = {m["id"]: m for m in json.load(open(OPT.models))}
    for name in SHOTS if OPT.shot == "all" else [OPT.shot]:
        for words, im in SHOTS[name](models).items():
            save(im, f"{name}{'-title' if words else ''}")


if __name__ == "__main__":
    main()
