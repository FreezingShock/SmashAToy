"""Roblox thumbnails with the test dummy, one big toy and one big threat, no words.
  lune run tools/dump_models /tmp/models.json
  python art/source/thumbs.py <hammer|claw|blackhole|blast> /tmp/models.json <out dir> [scale] [samples]
Needs bpy, numpy and Pillow."""
import json, math, os, random, sys
import bpy, bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector
from PIL import Image, ImageChops, ImageEnhance, ImageFilter
from render import area, box, lin, mat, render, reset, sun
from machines import add as add_model
from rig import blob, dummy, vinyl
from store import TOYS, bloom, coin, crumbs, group, toy

W, H = 1920, 1080
HEROES = []  # what gets the bright edge


def star_of(o):
    """Marks a group as a subject: the finish puts a soft bright edge round it."""
    HEROES.append(o)
    return o


# pieces -------------------------------------------------------------------------


def voxels(name):
    """[(center, look, is_inside)] for one toy, centred, standing on 0."""
    d = json.load(open(f"{TOYS}/{name}.json"))
    w, h, depth = d["grid"]
    cells = {}
    for x, y, z, bw, bh, bd, c in d["blocks"]:
        for i in range(x, x + bw):
            for j in range(y, y + bh):
                for k in range(z, z + bd):
                    cells[i, j, k] = c
    near = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))
    return [(Vector((i - w / 2 + .5, k - depth / 2 + .5, j + .5)), d["palette"][c - 1],
             all((i + a, j + b, k + e) in cells for a, b, e in near)) for (i, j, k), c in cells.items()]


def broken(name, move, skip_inside=True):
    """A toy whose every voxel goes through move(point, look, inside) -> None, "stay" or (point, rotation, size)."""
    for p, look, inside in voxels(name):
        to = move(p, look, inside)
        if to is None or (to == "stay" and inside and skip_inside):
            continue
        o = box(tuple(p - Vector((.5,) * 3)), (1, 1, 1), mat(look["color"], look["kind"]), bevel=.09, gap=.02)
        if to != "stay":
            o.location, o.rotation_euler, o.scale = to[0], to[1], (to[2],) * 3


def tube(points, radius, material, taper=None):
    c = bpy.data.curves.new("tube", "CURVE")
    c.dimensions, c.bevel_depth, c.bevel_resolution, c.use_fill_caps = "3D", radius, 6, True
    s = c.splines.new("POLY")
    s.points.add(len(points) - 1)
    for i, p in enumerate(points):
        s.points[i].co = (*p, 1)
        s.points[i].radius = taper(i / (len(points) - 1)) if taper else 1
    c.materials.append(material)
    o = bpy.data.objects.new("tube", c)
    bpy.context.collection.objects.link(o)
    return o


def drum(r, depth, z, material, bevel=.12):
    """A rounded cylinder along z."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=64, radius1=r, radius2=r, depth=depth)
    rims = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-4]
    bmesh.ops.bevel(bm, geom=rims, offset=bevel, segments=4, affect="EDGES", profile=.5)
    me = bpy.data.meshes.new("drum")
    bm.to_mesh(me)
    bm.free()
    for f in me.polygons:
        f.use_smooth = len(f.vertices) < 10
    me.materials.append(material)
    o = bpy.data.objects.new("drum", me)
    o.location.z = z
    bpy.context.collection.objects.link(o)
    return o


def mallet():
    """The starter hammer, close up. Head along z at the origin, handle down local -x, about 9 long."""
    red, gold, steel = vinyl("hred", (236, 34, 58)), mat((255, 186, 40), "Metal"), mat((214, 222, 238), "Metal")
    drum(1.55, 3.0, 0, red, .2)
    for s in (-1, 1):
        drum(1.78, .42, s * 1.55, gold, .1)
        drum(1.68, .5, s * 1.95, steel, .16)
    wood = vinyl("hwood", (206, 122, 58))
    tube([(-1.2, 0, 0), (-8.6, 0, 0)], .36, wood)
    tube([(-6.0, 0, 0), (-8.8, 0, 0)], .46, vinyl("hgrip", (96, 52, 200)))
    tube([(-8.7, 0, 0), (-9.1, 0, 0)], .56, gold)


def glow_plane(img, at, size, strength, turn=(90, 0, 0), alpha=False):
    """A lit picture standing in the scene."""
    path = os.path.join(bpy.app.tempdir or "/tmp", f"plane{len(bpy.data.images)}.png")
    img.save(path)
    m = bpy.data.materials.new("plane")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out, em, tex = (nt.nodes.new(n) for n in ("ShaderNodeOutputMaterial", "ShaderNodeEmission", "ShaderNodeTexImage"))
    tex.image = bpy.data.images.load(path)
    em.inputs[1].default_value = strength
    nt.links.new(tex.outputs[0], em.inputs[0])
    if alpha:
        mix, clear = nt.nodes.new("ShaderNodeMixShader"), nt.nodes.new("ShaderNodeBsdfTransparent")
        nt.links.new(tex.outputs[1], mix.inputs[0])
        nt.links.new(clear.outputs[0], mix.inputs[1])
        nt.links.new(em.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs[0])
    else:
        nt.links.new(em.outputs[0], out.inputs[0])
    bpy.ops.mesh.primitive_plane_add(size=1, location=at, rotation=[math.radians(a) for a in turn])
    o = bpy.context.object
    o.scale = (*size, 1)
    o.data.materials.append(m)
    return o


def noise(w, h, cells, seed, octaves=5):
    """Cloudy noise 0..1, wrapping left to right."""
    rnd = np.random.default_rng(seed)
    total, amp, out = 0, 1.0, np.zeros((h, w), np.float32)
    for o in range(octaves):
        cx, cy = cells[0] * 2 ** o, cells[1] * 2 ** o
        g = rnd.random((cy + 1, cx)).astype(np.float32)
        g = np.concatenate([g, g[:, :1]], 1)
        x, y = np.linspace(0, cx, w, endpoint=False), np.linspace(0, cy, h, endpoint=False)
        i, j = x.astype(int), y.astype(int)
        fx, fy = x - i, (y - j)[:, None]
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        a = g[j][:, i] * (1 - fx) + g[j][:, i + 1] * fx
        b = g[j + 1][:, i] * (1 - fx) + g[j + 1][:, i + 1] * fx
        out += amp * (a * (1 - fy) + b * fy)
        total += amp
        amp *= .55
    return out / total


def ramp(t, stops):
    xs = [s[0] for s in stops]
    return np.stack([np.interp(t, xs, [s[1][c] for s in stops]) for c in range(3)], -1)


def camera(at, target, lens, focus=None, fstop=2.0):
    c = bpy.data.cameras.new("c")
    c.lens = lens
    o = bpy.data.objects.new("c", c)
    bpy.context.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector(target) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    if focus:
        c.dof.use_dof, c.dof.focus_distance, c.dof.aperture_fstop = True, (Vector(focus) - Vector(at)).length, fstop
    bpy.context.scene.camera = o


def floor(a, b, size=6, gloss=.16, y=(-8, 12), x=(-14, 14)):
    mats = []
    for rgb in (a, b):
        m = mat(rgb).copy()
        m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = gloss
        mats.append(m)
    for i in range(*x):
        for j in range(*y):
            box((i * size, j * size, -.5), (size, size, .5), mats[(i + j) % 2], bevel=.08)


def hall(models, wall, names, y=34, scale=1.9, gap=24, neon=((255, 60, 190), (60, 225, 255))):
    """The arcade: a wall, neon strips and a row of the game's own machines."""
    box((-120, y + 12, -1), (240, 1, 100), mat(wall), bevel=0)
    for z, c in zip((40, 43), neon):
        box((-120, y + 11, z), (240, .8, .8), mat(c, "Neon"), bevel=.1)
    for n, name in enumerate(names):
        x = (n - (len(names) - 1) / 2) * gap
        group(lambda: add_model(models[name]), (x, y, 0), (0, 0, 0), scale)
        area((x, y - 18, 34), (x, y, 14), 5000, 8)


def placed(rig_point, spot, turn, size):
    """Where to put a dummy so a point in its own frame lands on `spot`. `turn` in degrees."""
    q = Vector(rig_point) * size
    q.rotate(Euler([math.radians(a) for a in turn]))
    return tuple(Vector(spot) - q)


def swing(head, hand, face_to, size):
    """The mallet with its head at `head`, handle running to `hand`, striking face turned toward `face_to`."""
    x = (Vector(head) - Vector(hand)).normalized()
    z = Vector(face_to) - Vector(head)
    z = (z - x * z.dot(x)).normalized()
    o = group(mallet, head, (0, 0, 0), size)
    o.rotation_euler = Matrix((x, z.cross(x), z)).transposed().to_euler()
    star_of(o)


def rnd_turn(r):
    return [r.uniform(0, 6.3) for _ in range(3)]


# scenes: each returns the objects that get the bright edge ------------------------


def hammer(models):
    """Mid-leap, about to finish off a giant toy. Tests: action and fun."""
    sun((50, 0, 35), 3.2, (1, .95, .86))
    area((26, 16, 26), (4, 0, 12), 16000, 8, (.6, .92, 1))
    area((-26, 14, 24), (-6, 0, 12), 20000, 8, (1, .45, .75))
    area((4, -34, 20), (2, 0, 10), 14000, 14, (1, .95, .88))
    floor((60, 176, 236), (104, 210, 250), y=(-8, 16))
    hall(models, (70, 178, 246), ("claw_epic_2", "vend_mythic_drop", "claw_rare_2", "claw_legendary_3"), y=62, gap=34,
         neon=((255, 255, 255), (255, 255, 255)))
    hit, r = Vector((7.4, -2.0, 17.5)), random.Random(4)
    eyes = lambda c: max(c) < 70 or min(c) > 235

    def move(p, look, inside):
        off = p - hit
        near = 1 - off.length / 7.4
        if near <= 0 or (eyes(look["color"]) and p.y < 0 and p.z < 19):
            return "stay"
        if inside and r.random() < .35:
            return None
        far = off.normalized() + Vector((1.0, -.3, .45))
        return p + far * (.4 + near * 10) * r.uniform(.3, 1.4), rnd_turn(r), r.uniform(.8, 1.15)
    star_of(group(lambda: broken("dozer_dino", move), (-8.8, 1, -1.5), (0, 0, 14), 1.14))
    star((1.2, 4.5, 21), 5.2, 12.5, 12, (255, 200, 20), 3)
    star((1.2, 4.2, 21), 3.4, 8.2, 12, (255, 250, 215), 5)
    pose = dict(armR=((-.75, -.2, .45), (-1.35, -.75, 1.2)), armL=((-.45, -1.05, -.5), (-1.35, -1.5, -.05)),
                legR=((-.35, -.95, -.3), (-.45, -.55, -1.4)), legL=((.45, .1, -.95), (.95, 1.0, -1.35)), lean=4, side=10)
    at, size, turn = Vector((11.6, -9, 1.6)), 2.5, (0, 8, -14)
    star_of(group(lambda: dummy(pose, "thrill", (-.35, .05), (-2, 4, 2)), at, turn, size))

    def world(p):
        q = Vector(p) * size
        q.rotate(Euler([math.radians(a) for a in turn]))
        return at + q
    low, high = world((-.5, -1.62, 3.6)), world((-2.2, -.9, 4.95))
    way = (high - low).normalized()
    swing(low + way * 12.2, low, (-8, -4, 12), 1.36)
    rc = random.Random(3)
    for x, y, z, s in ((-17.5, -8, 20, 1.2), (19.5, -6, 21, 1.3), (2.2, -15, 4.4, 1.0), (-15.5, -12, 6, 1.1), (19.5, -8, 6, 1.0), (15, -4, 24, 1)):
        coin((x, y, z), s, rc)
    camera((1.5, -40, 8), (1.4, 0, 12), 30, (3, -7, 12), .05)


def star(at, r1, r2, points, color, seed):
    from store import flash
    flash(at, r1, r2, points, color, seed)


def claw(models):
    """Caught by the claw together with the prize. Tests: the claw as the hook."""
    sun((40, 0, 25), 2.6, (1, .95, .88))
    area((26, 18, 34), (0, 0, 16), 22000, 9, (.6, .92, 1))
    area((-26, 16, 30), (0, 0, 16), 24000, 9, (1, .4, .8))
    area((-4, -30, 26), (0, 0, 15), 9000, 14)
    # inside a machine: bright glowing back wall, glass corners, and a sea of prizes below
    y, x = np.mgrid[:540, :960].astype(np.float32)
    far = np.clip(np.hypot((x - 480) / 700, (y - 250) / 480), 0, 1)
    rays = (np.sin(np.arctan2(y - 250, x - 480) * 18) > 0) * .07 * (1 - far)
    img = ramp(far - rays, [(0, (255, 238, 120)), (.35, (255, 170, 40)), (.7, (255, 92, 60)), (1, (206, 36, 96))])
    glow_plane(Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)), (0, 46, 8), (150, 96), 2.0)
    names = ["burger_frog", "boba_axolotl", "milk_cat", "gumball_gus", "melon_piglet", "ramen_panda", "sushi_sumo", "popcorn_chick",
             "cupcake_pug", "sir_quackers", "biscuit_bot", "moonpop_rocket", "taco_tumbler", "toaster_pup", "dozer_dino", "bumble_blimp"]
    r = random.Random(11)
    n = 0
    for row, (py, count, gap) in enumerate(((2, 6, 11.5), (13, 8, 11), (25, 10, 11))):
        for i in range(count):
            toy(names[n % 16], ((i - (count - 1) / 2) * gap + r.uniform(-1, 1), py, -11 + row * 1.0 + r.uniform(-1, 1)), .62,
                r.uniform(-30, 30), r.uniform(-12, 12), r.uniform(-14, 14))
            n += 1
    box((-90, -10, -18), (180, 60, 1), mat((255, 96, 150)))

    def catch():
        group(lambda: toy("shark_truck", (0, 0, 0), 1.0), (0, 0, 0))
    chrome, red = mat((206, 216, 236), "Metal"), vinyl("clawred", (240, 40, 70))
    star_of(group(catch, (-5, 0, 6.4), (8, -9, -28), 1.0))
    # the claw
    top = Vector((-5, 1, 28.6))

    def head():
        drum(3.6, 2.6, 0, red, .4)
        drum(3.9, .6, -1.3, mat((255, 190, 40), "Metal"), .15)
        drum(2.0, 2.2, 2.2, chrome, .2)
        drum(.8, 30, 17, chrome, .1)
        for k in range(3):
            a = math.radians(-90 + 62 + k * 120)
            c, s = math.cos(a), math.sin(a)
            pts = [(2.6, -1.0), (8.6, -3.6), (13.2, -8.6), (14.2, -14.2), (12.4, -19.0), (8.6, -21.8)]
            fine = []
            for i in range(len(pts) - 1):
                p0, p1, p2, p3 = (Vector((*pts[min(max(i + q, 0), len(pts) - 1)], 0)) for q in (-1, 0, 1, 2))
                for t in np.linspace(0, 1, 8, endpoint=False):
                    fine.append(.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
            tube([(p.x * c, p.x * s, p.y) for p in fine], .95, chrome, lambda t: 1.15 - .55 * t)
            for q, rad in ((2, 1.5), (0, 1.3)):
                o = bpy.data.objects.new("joint", blob((rad * 2,) * 3, 2, 12))
                o.data.materials.append(red)
                o.location = (pts[q][0] * c, pts[q][0] * s, pts[q][1])
                bpy.context.collection.objects.link(o)
    star_of(group(head, top, (0, 0, 0), .95))
    # hanging off the bumper by one hand
    pose = dict(armR=((-.5, -.25, .75), (-.45, -.35, 1.75)), armL=((.95, -.45, .2), (1.35, -1.15, .85)),
                legR=((-.45, -.75, -.55), (-.75, -.2, -1.45)), legL=((.6, -.35, -.75), (1.15, .35, -1.35)), lean=-4, side=10)
    star_of(group(lambda: dummy(pose, "scream", (0, .1), (-10, -6, 0)), placed((-1.4, -.6, 5.5), (5.6, -10.5, 11.6), (0, 6, 4), 2.9), (0, 6, 4), 2.9))
    rr = random.Random(5)
    crumbs([(rr.uniform(-20, 20), rr.uniform(-14, -4), rr.uniform(-8, 24), rr.uniform(.6, 1.2)) for _ in range(16)],
           ((60, 130, 240), (255, 255, 255), (255, 220, 70), (70, 230, 255)), 6)
    camera((3, -47, 20), (1.0, 0, 13.0), 30, (3, -9, 10), .07)


def swirl(n, seed):
    """A black hole seen at a slant: hot ring, streaked arms, dark middle."""
    y, x = np.mgrid[:n, :n].astype(np.float32) / n * 2 - 1
    r = np.hypot(x, y) + 1e-4
    a = np.arctan2(y, x)
    tex = noise(2048, 1024, (10, 6), seed, 6)
    u = ((a + 3.4 * np.log(r)) / (2 * math.pi)) % 1
    v = np.clip(np.log(r / .1) / math.log(16), 0, .999)
    s = tex[(v * 1023).astype(int), (u * 2047).astype(int)]
    streak = np.clip((s - .3) * 2.2, 0, 1)
    heat = np.clip(1.25 - np.abs(r - .2) * 5.5, 0, 1.2) + streak * np.clip(1.15 - r, 0, 1) * .95
    img = ramp(np.clip(heat, 0, 1.3), [(0, (18, 6, 52)), (.25, (74, 20, 170)), (.5, (190, 40, 235)), (.75, (255, 110, 190)), (1, (255, 214, 130)), (1.3, (255, 255, 240))])
    dark = np.clip((r - .125) * 40, 0, 1)[..., None]
    return Image.fromarray(np.clip(img * dark, 0, 255).astype(np.uint8))


def blackhole(models):
    """The Pocket Black Hole rips a toy apart while a dummy hangs on. Tests: a giant threat."""
    hole = Vector((-3, 30, 21))
    glow_plane(swirl(1600, 5), hole, (120, 120), 1.7)
    glow_plane(Image.new("RGB", (8, 8), (18, 6, 52)), (0, 34, 12), (400, 200), 1)
    area(hole + Vector((0, -5, 0)), (4, -8, 8), 60000, 16, (1, .5, .85))
    sun((50, 0, 30), 2.6, (1, .95, .9))
    area((26, -4, 26), (8, -4, 8), 14000, 8, (.3, .9, 1))
    area((-2, -34, 18), (0, 0, 8), 13000, 14, (1, .95, .88))
    floor((34, 92, 176), (52, 140, 214), y=(-8, 5))
    r = random.Random(7)
    for i in range(-10, 11):  # floor tiles peeling up
        for j in range(3, 5):
            if r.random() < .3:
                o = box((i * 6 - 3, j * 6 - 6, r.uniform(1, 8)), (4, 4, .6), mat((52, 140, 214) if (i + j) % 2 else (34, 92, 176)), bevel=.1)
                o.rotation_euler = (r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-1, 1))
    at, size, turn = Vector((12.0, 2, 0)), 1.2, math.radians(-16)
    goal = (Matrix.Rotation(-turn, 3, "Z") @ (hole - at)) / size
    keep = lambda c: max(c) < 70 or min(c) > 235

    def move(p, look, inside):
        # upper left goes first
        edge = (-p.x * 1.0 + (p.z - 9) * .6 + r.uniform(-2.4, 2.4)) / 9
        if edge < .28 or (keep(look["color"]) and p.y < 0 and edge < 1.5):
            return "stay"
        if inside and r.random() < .3:
            return None
        s = min(.97, max(.03, (edge - .28) * r.uniform(.3, 1.35)))
        q = p.lerp(goal, s * .9)
        ang, rad = s * 5 + p.z * .16, math.sin(s * math.pi) * 6.5
        q += Vector((math.cos(ang) * rad, -abs(math.sin(ang)) * rad * .5, math.sin(ang) * rad))
        return q, rnd_turn(r), r.uniform(.8, 1.2) * (1 - s * .3)
    star_of(group(lambda: broken("burger_frog", move), at, (0, 0, -16), size))
    # a neon post in front, and a dummy stretched out from it
    gold, post = mat((255, 190, 40), "Metal"), Vector((-15.2, -9, 0))
    group(lambda: (drum(.6, 15, 7.5, mat((70, 235, 255), "Gem"), .1), drum(1.7, .8, .4, gold), drum(.9, .9, 15, gold)), post)
    pose = dict(armR=((-.35, -.4, .85), (.15, -.75, 1.75)), armL=((.55, -.3, .85), (.0, -.75, 2.0)),
                legR=((-.35, -.2, -.95), (-.9, .2, -1.7)), legL=((.4, -.1, -.9), (.75, .5, -1.7)), lean=0)
    turn, size = (0, -66, 6), 2.45
    star_of(group(lambda: dummy(pose, "scream", (.1, .1), (0, 40, 4)), placed((-.05, -.75, 5.75), post + Vector((0, 0, 9.4)), turn, size), turn, size))
    camera((1, -40, 9), (.4, 0, 11.4), 30, (-8, -11, 10), .08)


def fire(name, seed):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    N = lambda t: nt.nodes.new("ShaderNode" + t)
    out, em, lw, nz, add, rp = N("OutputMaterial"), N("Emission"), N("LayerWeight"), N("TexNoise"), N("Math"), N("ValToRGB")
    lw.inputs[0].default_value = .42
    nz.inputs["Scale"].default_value, nz.inputs["Detail"].default_value = .2, 4
    geo = N("NewGeometry")
    nt.links.new(geo.outputs["Position"], nz.inputs["Vector"])
    add.operation = "MULTIPLY_ADD"
    nt.links.new(nz.outputs[0], add.inputs[0])
    add.inputs[1].default_value = 1.5
    sub = N("Math")
    sub.operation = "SUBTRACT"
    nt.links.new(lw.outputs["Facing"], sub.inputs[0])
    sub.inputs[1].default_value = .62
    nt.links.new(sub.outputs[0], add.inputs[2])
    nt.links.new(add.outputs[0], rp.inputs[0])
    e = rp.color_ramp.elements
    e[0].position, e[0].color = .05, (*lin((255, 250, 190)), 1)
    e[1].position, e[1].color = .95, (*lin((70, 14, 40)), 1)
    for pos, c in ((.25, (255, 214, 60)), (.45, (255, 134, 20)), (.68, (222, 46, 20))):
        x = e.new(pos)
        x.color = (*lin(c), 1)
    em.inputs[1].default_value = 2.4
    nt.links.new(rp.outputs[0], em.inputs[0])
    nt.links.new(em.outputs[0], out.inputs[0])
    return m


def blast(models):
    """Two dummies flee the Mini Nuke as a toy goes up behind them. Tests: the runners formula."""
    sun((52, 0, 20), 2.4, (1, .95, .9))
    area((0, 14, 20), (0, -14, 8), 60000, 16, (1, .55, .15))
    area((-24, -8, 22), (0, -8, 8), 5000, 9, (.6, .92, 1))
    area((24, -8, 22), (0, -8, 8), 5000, 9, (.6, .92, 1))
    area((-6, -30, 32), (0, -10, 8), 18000, 14, (1, .95, .88))
    floor((40, 160, 190), (70, 200, 220), y=(-8, 16))
    hall(models, (40, 170, 210), ("claw_epic_2", "claw_rare_2"), y=60, gap=84,
         neon=((90, 255, 240), (90, 255, 240)))
    # mushroom cloud
    r, f = random.Random(2), fire("fire", 1)
    tex = bpy.data.textures.new("puff", "CLOUDS")
    tex.noise_scale, tex.noise_depth = 1.6, 2
    puffs = [(0, 0, 27, 9)]
    for k in range(13):
        a = k / 13 * 2 * math.pi
        puffs.append((math.cos(a) * 11, math.sin(a) * 7, 25 + r.uniform(-2, 2), r.uniform(5, 6.6)))
    for k in range(9):
        puffs.append((r.uniform(-7, 7), r.uniform(-4, 2), 33 + r.uniform(-1, 2), r.uniform(5, 6.5)))
    for k in range(9):
        puffs.append((r.uniform(-2, 2), r.uniform(-2, 2), 2 + k * 2.4, r.uniform(3.6, 4.8)))
    for k in range(16):
        a = k / 16 * 2 * math.pi
        puffs.append((math.cos(a) * r.uniform(12, 18), math.sin(a) * 6, r.uniform(0, 2.5), r.uniform(3.4, 5.4)))
    for x, y, z, s in puffs:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5, radius=s, location=(x, y + 22, z), rotation=rnd_turn(r))
        o = bpy.context.object
        o.data.materials.append(f)
        bpy.ops.object.shade_smooth()
        d = o.modifiers.new("d", "DISPLACE")
        d.texture, d.strength, d.texture_coords = tex, s * .55, "LOCAL"
    # the toy, coming apart from the middle
    mid = Vector((0, 3, 7))

    def move(p, look, inside):
        off = p - mid
        if p.z > 11.5:  # the head stays whole and pops off
            if inside:
                return None
            q = Euler((math.radians(-14), math.radians(14), 0))
            v = p - Vector((0, 0, 12))
            v.rotate(q)
            return Vector((-1.2, -3, 16.0)) + v * 1.3, q, 1.3
        if inside and r.random() < .75:
            return None
        if r.random() < .45 or max(look["color"]) - min(look["color"]) < 45 and r.random() < .7:
            return None
        k = r.uniform(.2, 1.0) ** 1.5
        q = p + (off.normalized() * Vector((1.5, 1, .6)) + Vector((0, -.2, -.15))) * k * 14
        return (q, rnd_turn(r), r.uniform(.8, 1.25)) if q.z > 0 else None
    star_of(group(lambda: broken("boba_axolotl", move), (0, 5, 1.0), (0, 0, 6), 1.0))
    star_of(group(lambda: dummy("run", "scream", (0, .05), (6, 5, 4)), (-9.4, -15, .4), (0, 0, 14), 2.15))
    star_of(group(lambda: dummy("run2", "scream", (0, .05), (4, -6, -4)), (8.6, -18, .8), (0, 0, -12), 2.35))
    camera((0, -43, 6.5), (0, 0, 12.2), 28, (0, -14, 8), .05)


SCENES = {"hammer": hammer, "claw": claw, "blackhole": blackhole, "blast": blast}


def edges(path, w, h):
    """How much of each pixel is a subject: a quick second render with everything else cut out."""
    keep = set()
    for o in HEROES:
        keep.update([o, *o.children_recursive])
    for o in bpy.context.scene.objects:
        if o.type in ("MESH", "CURVE", "FONT") and o not in keep:
            o.is_holdout = True  # still covers what it stands in front of
    s = bpy.context.scene
    s.cycles.samples, s.cycles.max_bounces, s.cycles.use_denoising = 8, 0, False
    render(path, w, h, True)
    mask = Image.open(path).convert("RGBA").getchannel("A")
    os.remove(path)
    return mask


def halo(img, mask, color=(225, 250, 255)):
    """A thin bright rim and a soft glow behind the subjects."""
    w = img.width
    k = max(3, w // 240) | 1
    mask = mask.filter(ImageFilter.MaxFilter(k)).filter(ImageFilter.MinFilter(k))  # no light between voxels
    wide = mask.resize((w // 4, img.height // 4)).filter(ImageFilter.GaussianBlur(w / 420)).resize(img.size, Image.BILINEAR)
    thin = mask.filter(ImageFilter.GaussianBlur(w / 640)).point(lambda v: min(255, v * 2))
    light = ImageChops.lighter(wide.point(lambda v: int(v * .7)), thin)
    light = ImageChops.multiply(light, ImageChops.invert(mask))
    out = img.convert("RGB")
    out.paste(Image.new("RGB", img.size, color), (0, 0), light)
    return out


def finish(img):
    """The crisp, bright look of the pictures that won: local contrast, color, glow, clean edges."""
    w = img.width
    img = img.convert("RGB")
    wide = img.resize((w // 4, img.height // 4), Image.BILINEAR).filter(ImageFilter.GaussianBlur(w / 160)).resize(img.size, Image.BILINEAR)
    detail = ImageChops.subtract(img, wide, 1, 128)
    img = ImageChops.add(img, detail.point(lambda v: int(128 + (v - 128) * .38)), 1, -128)
    img = ImageEnhance.Color(img).enhance(1.2)
    img = ImageEnhance.Contrast(img).enhance(1.06)
    img = bloom(img, w * .012, .4)
    return img.filter(ImageFilter.UnsharpMask(w / 960, 70, 2))


if __name__ == "__main__":
    name, data, folder = sys.argv[1:4]
    size = float(sys.argv[4]) if len(sys.argv) > 4 else 1
    count = int(sys.argv[5]) if len(sys.argv) > 5 else 96
    s = reset((206, 212, 226), .85)
    s.cycles.samples = count
    if os.environ.get("THREADS"):
        s.render.threads_mode, s.render.threads = "FIXED", int(os.environ["THREADS"])
    s.view_settings.view_transform, s.view_settings.exposure = "Khronos PBR Neutral", -.8
    SCENES[name]({m["id"]: m for m in json.load(open(data))})
    raw = f"{folder}/.{name}-raw.png"
    render(raw, int(W * size), int(H * size))
    out = f"{folder}/{name}.png"
    img = Image.open(raw).convert("RGB")
    finish(halo(img, edges(f"{folder}/.{name}-mask.png", *img.size))).save(out)
    os.remove(raw)
    print(out, os.path.getsize(out) / 1e6, "MB")
