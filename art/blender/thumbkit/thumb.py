"""One thumbnail (or a contact sheet of several) from recipes and the asset library.

blender -b --python thumb.py -- recipes/hammer-a.json --library <folder> --mode preview --out out.png
modes: preview (480x270), check (960x540), sheet (several recipes, one picture), final (1920x1080).
The library folder can also come from THUMBKIT_LIBRARY."""
import argparse
import json
import math
import os
import random
import subprocess
import sys
import tempfile
import time

import bpy
import numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path[:0] = [HERE, os.path.join(REPO, "art", "source")]
import outline  # noqa: E402
import render as voxels  # noqa: E402
import rig  # noqa: E402
import toy  # noqa: E402
from render import box, mat  # noqa: E402

SIZES = {"preview": (480, 270, 24), "check": (960, 540, 40), "final": (1920, 1080, 192)}


def data(name):
    with open(os.path.join(HERE, name), encoding="utf-8") as f:
        return json.load(f)


def coll(name):
    return bpy.data.collections.get(name)


def drop(name):
    c = coll(name)
    if c:
        bpy.data.batch_remove(list(c.all_objects))
        bpy.data.collections.remove(c)


def link(o):
    bpy.context.scene.collection.objects.link(o)
    return o


def group(objects, number):
    for o in objects:
        o.pass_index = number


# screen space ------------------------------------------------------------------------

class Screen:
    """Positions given in pixels of a 1920x1080 frame, at a distance from the camera."""

    def __init__(self, cam):
        self.cam = cam
        self.f = cam.data.lens / cam.data.sensor_width * 1920

    def point(self, x, y, depth):
        R = self.cam.rotation_euler.to_matrix()
        return self.cam.location + R @ Vector(((x - 960) / self.f * depth, (540 - y) / self.f * depth, -depth))

    def pixel(self, p):
        bpy.context.view_layer.update()
        q = world_to_camera_view(bpy.context.scene, self.cam, p)
        return q.x * 1920, (1 - q.y) * 1080, q.z

    def size(self, px, depth):
        return px / self.f * depth

    def box(self, objects):
        dg = bpy.context.evaluated_depsgraph_get()
        P = []
        for o in objects:
            e = o.evaluated_get(dg)
            P += [self.pixel(e.matrix_world @ Vector(c)) for c in e.bound_box]
        return min(p[0] for p in P), min(p[1] for p in P), max(p[0] for p in P), max(p[1] for p in P)


# the character -------------------------------------------------------------------------

def image_node(material, prefix=""):
    return next((n for n in material.node_tree.nodes if n.type == "TEX_IMAGE" and n.image and n.image.name.startswith(prefix)), None)


def picture(path):
    if not os.path.exists(path):
        raise SystemExit(f"missing library file: {os.path.basename(path)} (see README)")
    return bpy.data.images.load(path, check_existing=True)


def dress(library, parts, look):
    """Face, outfit, skin and hair on the library's rig."""
    head = parts["Head"].active_material
    face = next(n for n in head.node_tree.nodes if n.type == "TEX_IMAGE")
    face.image = picture(os.path.join(library, "textures", "faces", look.get("face", "grin") + ".png"))
    skin = look.get("skin", [234, 184, 146])
    mix = next(n for n in head.node_tree.nodes if n.type == "MIX")
    mix.inputs[6].default_value = (*toy.lin(skin), 1)
    outfit = look.get("outfit", "red")
    for name, o in parts.items():
        if name == "Head":
            continue
        kind = "Torso" if "Torso" in name else ("LeftLeg" if name.startswith("Left") else "RightLeg") if ("Leg" in name or "Foot" in name) \
            else ("LeftArm" if name.startswith("Left") else "RightArm")
        image_node(o.active_material).image = picture(os.path.join(library, "textures", "outfits", outfit, kind + ".png"))
    hair = look.get("hair", "pal")
    for key, c in (("pal", "Hair"), ("puffs", "Hair_puffs")):
        if key != hair:
            drop(c)
    chosen = list(coll("Hair" if hair == "pal" else "Hair_puffs").all_objects)
    if look.get("hair_color"):
        for o in chosen:
            m = o.active_material.copy()
            o.data.materials[0] = m
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            for link_ in list(b.inputs["Base Color"].links):
                m.node_tree.links.remove(link_)
            b.inputs["Base Color"].default_value = (*toy.lin(look["hair_color"]), 1)
    return chosen


# shot dressing ----------------------------------------------------------------------------

def contact_disc(at, rx, ry, strength):
    """A soft dark patch just above the ground."""
    m = bpy.data.materials.new("TK_contact")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    co, grad = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeTexGradient")
    grad.gradient_type = "SPHERICAL"
    fall = nt.nodes.new("ShaderNodeMath")
    fall.operation, fall.use_clamp, fall.inputs[1].default_value = "MULTIPLY", True, strength
    clear, dark = nt.nodes.new("ShaderNodeBsdfTransparent"), nt.nodes.new("ShaderNodeEmission")
    dark.inputs[0].default_value = (.012, .006, .05, 1)
    mix, out = nt.nodes.new("ShaderNodeMixShader"), nt.nodes.new("ShaderNodeOutputMaterial")
    for a, b in ((co.outputs["Object"], grad.inputs[0]), (grad.outputs["Fac"], fall.inputs[0]), (fall.outputs[0], mix.inputs[0]),
                 (clear.outputs[0], mix.inputs[1]), (dark.outputs[0], mix.inputs[2]), (mix.outputs[0], out.inputs[0])):
        nt.links.new(a, b)
    me = bpy.data.meshes.new("TK_contact")
    me.from_pydata([(-1, -1, 0), (1, -1, 0), (1, 1, 0), (-1, 1, 0)], [], [(0, 1, 2, 3)])
    me.materials.append(m)
    o = link(bpy.data.objects.new("contact", me))
    o.location, o.scale = at, (rx, ry, 1)
    o.visible_shadow = o.visible_diffuse = o.visible_glossy = False
    o["hide_from_ids"] = True


def pad(x, y, z):
    """The hazard-striped plate the toy stands on."""
    edge, dark = toy.flat("TK_padedge", (255, 200, 24), .4), toy.flat("TK_paddark", (40, 30, 74), .45)
    box((x - 3.1, y - 2.7, z), (6.2, 5.0, .1), edge, bevel=.04)
    for i in range(14):
        box((x - 3.0 + i * .44, y - 2.66, z + .02), (.22, .34, .1), dark, bevel=.02)
    for i in range(11):
        for px in (x - 3.06, x + 2.72):
            box((px, y - 2.2 + i * .42, z + .02), (.34, .2, .1), dark, bevel=.02)
    box((x - 2.7, y - 2.3, z + .02), (5.4, 4.2, .11), toy.flat("TK_padface", (118, 70, 196), .35), bevel=.04)


def star(screen, at, depth, radius, colour, power, seed):
    rnd = random.Random(seed)
    cx, cy = at
    V = []
    for i in range(24):
        a = i / 24 * 2 * math.pi
        r = radius * rnd.uniform(.72, 1.15) if i % 2 == 0 else radius * .22
        V.append(screen.point(cx + math.cos(a) * r, cy + math.sin(a) * r, depth))
    me = bpy.data.meshes.new("TK_ray")
    me.from_pydata(V, [], [list(range(len(V)))[::-1]])
    me.materials.append(toy.glow(colour, power))
    link(bpy.data.objects.new("ray", me))


def put_coin(protos, at, radius, rot):
    root = link(bpy.data.objects.new("Coin", None))
    root.location, root.scale, root.rotation_euler = at, (radius,) * 3, rot
    for me in protos:
        o = link(bpy.data.objects.new("Coin", me))
        o.parent, o.pass_index = root, outline.OCCLUDER


def coins(screen, protos, count, seed, depth, keep_clear, toy_at):
    """`count` coins in the air, clear of `keep_clear` pixel boxes and the bottom edge, plus a pile."""
    rnd = random.Random(seed)
    facing = screen.cam.rotation_euler.to_matrix()

    def turned():
        return (facing @ Matrix.Rotation(rnd.uniform(-.8, .8), 3, "Y") @ Matrix.Rotation(rnd.uniform(-.7, .7), 3, "X")).to_euler()

    placed, tries = [], 0
    while len(placed) < count and tries < 4000:
        tries += 1
        x, y, r = rnd.uniform(30, 1890), rnd.uniform(30, 860), rnd.uniform(26, 46)
        if any(a - r < x < c + r and b - r < y < d + r for a, b, c, d in keep_clear):
            continue
        if any((x - u) ** 2 + (y - v) ** 2 < (r + s + 30) ** 2 for u, v, s in placed):
            continue
        placed.append((x, y, r))
        d = depth + rnd.uniform(-.8, 1.6)
        put_coin(protos, screen.point(x, y, d), screen.size(r, d), turned())
    for x, y, r, off in ((44, 1040, 92, -8.0), (1786, 950, 100, -8.0), (1830, 190, 66, -5.5)):
        d = max(depth + off, 4.0)
        put_coin(protos, screen.point(x, y, d), screen.size(r, d), turned())
    for n, (x, y) in enumerate(((-2.3, -1.6), (-1.6, -2.1), (-.8, -2.4), (.2, -2.3), (1.1, -2.1), (1.9, -1.6), (2.5, -.9),
                                (-2.8, -.6), (-1.3, -3.0), (.7, -3.1), (2.0, -2.6), (-2.5, -2.7))):
        r = rnd.uniform(.26, .38)
        p = Vector((toy_at[0] + x, toy_at[1] + y, toy_at[2] - .16 + r * .13))
        put_coin(protos, p, r, (rnd.uniform(-.2, .2), rnd.uniform(-.2, .2), rnd.uniform(0, 6.3)))


# one recipe -----------------------------------------------------------------------------

def build(recipe, library):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(library, "library.blend"))
    voxels._mesh.clear()  # cached meshes belong to the file that was open before
    for name in ("Coin_proto", "DinoToy_whole", "DinoToy_broken", "Chunks_sample"):
        if name == "Coin_proto":
            protos = [o.data for o in coll(name).all_objects if o.type == "MESH"]
            for me in protos:
                me.use_fake_user = True
        drop(name)
    s = bpy.context.scene
    seed = recipe.get("seed", 1)
    mirror = recipe.get("mirror", False)

    armature = bpy.data.objects["AvatarRig"]
    parts = {o.name: o for o in coll("Rig").all_objects if o.type == "MESH"}
    hair = dress(library, parts, recipe.get("character", {}))
    pose = data("poses.json")[recipe["pose"]]
    grip = data("grips.json")[recipe.get("grip", "two_hand")]
    solved, butt, way, miss = rig.solve(pose, grip, parts)
    placed, butt, way = rig.place(solved, butt, way, mirror, recipe.get("turn", 0), recipe.get("position", [2.4, 0]))
    rig.apply(placed, armature)
    tool = recipe.get("tool", {})
    hammer = bpy.data.objects["Hammer"]
    rig.hold(hammer, butt, way, tool.get("length", 5.5), tool.get("size", .5))
    bpy.context.view_layer.update()
    heroes = [*parts.values(), *hair, *(o for o in hammer.children_recursive if o.type == "MESH")]
    group(heroes, outline.PLAYER)
    short = {k: round(v, 2) for k, v in miss.items() if v > .12}
    if short:
        print("WARNING limbs short of their targets (units):", short)

    head = placed.P["Head"] + Vector((0, 0, .7))
    c = recipe["camera"]
    cam = s.camera
    cam.data.lens = c.get("lens", 36)
    cam.location = c["at"]
    cam.rotation_euler = (Vector(c["target"]) - Vector(c["at"])).to_track_quat("-Z", "Y").to_euler()
    cam.data.dof.use_dof, cam.data.dof.aperture_fstop = True, c.get("fstop", .2)
    cam.data.dof.focus_distance = (head - cam.location).length
    screen = Screen(cam)

    t = recipe["toy"]
    at = Vector(t["at"])
    pad(at.x, at.y, at.z - .32)
    made = toy.build(os.path.join(REPO, "src", "shared", "Toys", t["name"] + ".json"), at, t.get("height", 5.0),
                     t.get("turn", [6, 0, 0]), t.get("bite"), t.get("inner", list(toy.CRIMSON)))

    bpy.context.view_layer.update()
    mouth_px = screen.pixel(made["mouth"])
    toy_box = screen.box(list(made["root"].children))
    hero_box = screen.box(list(parts.values()))
    plane = screen.pixel(head)[2]
    titled = bool(recipe.get("title"))
    side = 1 if (toy_box[0] + toy_box[2]) / 2 < (hero_box[0] + hero_box[2]) / 2 else -1
    inner_edge = toy_box[2] if side > 0 else toy_box[0]

    # flying pieces: under the words when there are words, above the toy when not
    where = recipe.get("chunks")
    if where is None:
        if titled:
            where = [[inner_edge + side * 110, 566], [inner_edge + side * 265, 775]]
        else:
            where = [[mouth_px[0] - side * 190, 150], [mouth_px[0] - side * 20, 120]]
    for n, (x, y) in enumerate(where):
        toy.chunk(made, seed + n, screen.point(x, y, plane + .4), (22 + 8 * n, -24 + 40 * n, -28 + 50 * n))
    rnd = random.Random(seed + 9)
    spots = recipe.get("cubes")
    if spots is None:
        spots = [[mouth_px[0] + rnd.uniform(-430, 430), rnd.uniform(300 if titled else 90, 640), rnd.uniform(20, 38)]
                 for _ in range(9)]
    colours = [look for _, look in made["removed"] if tuple(look["color"]) not in toy.DARK] or [{"color": [255, 210, 63], "kind": "Plastic"}]
    scatter = toy.pivot("Cubes", group=outline.CUBES)
    for x, y, r in spots:
        look = colours[rnd.randrange(len(colours))]
        d = mouth_px[2] + rnd.uniform(-.3, .5)
        inside = toy.filling(made["inner"]) if rnd.random() < .34 else mat(look["color"], look["kind"])
        o = toy.cube(scatter, (0, 0, 0), inside, outline.CUBES, screen.size(r * 1.7, d), 0)
        o.location = screen.point(x, y, d)
        o.rotation_euler = [rnd.uniform(0, 6.3) for _ in range(3)]
    for radius, colour, power, extra, k in ((200, (255, 190, 20), 1.6, .55, 1), (124, (255, 250, 215), 2.4, .45, 2)):
        star(screen, mouth_px[:2], mouth_px[2] + extra + 1.2, radius, colour, power, seed + k)

    hx0, hy0, hx1, hy1 = hero_box
    tool_box = screen.box([o for o in hammer.children_recursive if o.type == "MESH"])
    clear = [(hx0 - 20, hy0 - 40, hx1 + 20, hy1), tool_box,
             (mouth_px[0] - 90, mouth_px[1] - 90, mouth_px[0] + 90, mouth_px[1] + 90),
             (toy_box[0] + 30, toy_box[1] + 30, toy_box[2] - 30, toy_box[3])]
    coins(screen, protos, recipe.get("coins", 26), seed + 21, plane, clear, at)

    # light: contact shadows, the warm light of the break, rims on the side they belong
    for foot in ("LeftFoot", "RightFoot"):
        V = [parts[foot].evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world @ Vector(v)
             for v in parts[foot].evaluated_get(bpy.context.evaluated_depsgraph_get()).bound_box]
        mid = sum(V, Vector()) / 8
        contact_disc((mid.x, mid.y, .012), 1.35, 1.05, 2.1)
        contact_disc((mid.x, mid.y - .12, .018), .98, .72, 6.0)
    contact_disc((at.x, at.y - .2, at.z - .18), 2.6, 2.0, 1.25)
    contact_disc((at.x, at.y - 1.6, at.z - .16), 2.5, 1.2, 4.0)
    for name, energy, colour, offset in (("break", 60, (1, .62, .2), (.1, -.9, .6)), ("bite", 65, (1, .45, .08), (side * .95, -1.25, -.35))):
        lamp = bpy.data.lights.new("TK_" + name, "POINT")
        lamp.energy, lamp.color, lamp.shadow_soft_size = energy, colour, .45
        o = link(bpy.data.objects.new(name + "light", lamp))
        o.location = made["mouth"] + Vector(offset)
        if name == "bite":
            only = bpy.data.collections.new("TK_hero")
            for x in heroes:
                only.objects.link(x)
            o.light_linking.receiver_collection = only
    if side < 0:
        for o in coll("Lights").all_objects:
            if o.data.type == "AREA" and abs(o.location.x) > 5:
                to = o.location + o.rotation_euler.to_matrix() @ Vector((0, 0, -10))
                o.location.x, to.x = -o.location.x, -to.x
                o.rotation_euler = (to - o.location).to_track_quat("-Z", "Y").to_euler()
    return s


def be_polite():
    """Renders at low priority, so whatever else the computer is doing stays smooth."""
    try:
        if os.name == "nt":
            import ctypes
            k = ctypes.windll.kernel32
            k.GetCurrentProcess.restype = ctypes.c_void_p  # a handle is pointer sized
            k.SetPriorityClass.argtypes = (ctypes.c_void_p, ctypes.c_uint32)
            k.SetPriorityClass(k.GetCurrentProcess(), 0x4000)  # below normal
        else:
            os.nice(5)
    except OSError:
        pass


def shoot(recipe, library, mode, out):
    start = time.time()
    s = build(recipe, library)
    built = time.time()
    w, h, samples = SIZES["preview" if mode == "sheet" else mode]
    s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = w, h, 100
    s.cycles.samples, s.cycles.use_denoising = samples, True
    s.render.threads_mode, s.render.threads = "FIXED", max(1, int((os.cpu_count() or 2) * recipe.get("cpu_share", .5)))
    s.view_settings.exposure += recipe.get("exposure", 0.0)
    work = tempfile.mkdtemp(prefix="thumbkit_")
    s.render.image_settings.file_format, s.render.image_settings.color_mode = "PNG", "RGB"
    s.render.filepath = os.path.join(work, "raw.png")
    bpy.ops.render.render(write_still=True)
    rendered = time.time()

    hidden = [o for o in s.collection.all_objects if o.get("hide_from_ids") or o.name.startswith("ray")]
    for o in hidden:
        o.hide_render = True
    ids, depth = outline.id_render(os.path.join(work, "id.exr"), w, h)
    image, covers = outline.draw(outline.load(os.path.join(work, "raw.png")), ids, depth, recipe.get("outline"))
    outline.save_png(out, image)

    if recipe.get("title"):
        front = [*covers.values(), *(outline.halve(ids == g) for g in (1, 2, 3, 4))]
        mask = np.max(front, axis=0)
        mask_path, cfg = os.path.join(work, "protect.png"), os.path.join(work, "title.json")
        outline.save_png(mask_path, np.dstack([mask] * 3))
        title = dict(recipe["title"])
        title.setdefault("font", os.path.join(library, "fonts", "LuckiestGuy-Regular.ttf"))
        with open(cfg, "w") as f:
            json.dump(title, f)
        plain = os.path.splitext(out)[0] + "-nowords.png"
        outline.save_png(plain, image)
        subprocess.run([os.environ.get("THUMBKIT_PYTHON", "python"), os.path.join(HERE, "title.py"), plain, mask_path, out, cfg], check=True)
    print(f"TIME build {built - start:.0f}s, render {rendered - built:.0f}s, lines and words {time.time() - rendered:.0f}s, "
          f"total {time.time() - start:.0f}s -> {os.path.basename(out)}")


def sheet(paths, out, columns=2):
    images = [outline.load(p)[..., :3] for p in paths]
    h, w = images[0].shape[:2]
    rows = (len(images) + columns - 1) // columns
    page = np.zeros((rows * (h + 8), columns * (w + 8), 3), np.float32)
    for n, im in enumerate(images):
        y, x = n // columns * (h + 8), n % columns * (w + 8)
        page[y:y + h, x:x + w] = im
    outline.save_png(out, page)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser(prog="thumb.py", description=__doc__)
    p.add_argument("recipes", nargs="+")
    p.add_argument("--library", default=os.environ.get("THUMBKIT_LIBRARY"))
    p.add_argument("--mode", choices=("preview", "check", "sheet", "final"), default="preview")
    p.add_argument("--out", required=True)
    a = p.parse_args(argv)
    be_polite()
    if not a.library:
        raise SystemExit("give --library or set THUMBKIT_LIBRARY")
    library, out = os.path.abspath(a.library), os.path.abspath(a.out)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    recipes = []
    for path in a.recipes:
        with open(path, encoding="utf-8") as f:
            recipes.append(json.load(f))
    if a.mode != "sheet":
        shoot(recipes[0], library, a.mode, out)
        return
    shots = []
    for n, recipe in enumerate(recipes):
        shots.append(f"{os.path.splitext(out)[0]}-{n + 1}.png")
        shoot(recipe, library, "preview", shots[-1])
    sheet(shots, out)


if __name__ == "__main__":
    main()
