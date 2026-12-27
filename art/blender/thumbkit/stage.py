"""A thumbnail scene from one JSON file, rendered as see-through layers for the finishing tools.

python stage.py <scene.json ...> --library <thumb-kit> --out <folder> [--draft] [--sheet]
Each scene writes <out>/<name>/: back.png, the other layers, shot.json and preview.png (layers stacked,
no outlines and no words: those are added afterwards). --draft is a third of the size and fast.
--sheet puts the previews of all the scenes given into <out>/sheet.png.
Needs bpy, numpy and Pillow; lune for the game's models (see README). The scene format is in README."""
import argparse, contextlib, json, math, os, random, shutil, subprocess, sys, tempfile, time

import bpy
from bpy_extras.object_utils import world_to_camera_view
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path[:0] = [HERE, os.path.join(REPO, "art", "source")]
import render as voxels  # noqa: E402
import storefront as sf  # noqa: E402
import store  # noqa: E402
import people  # noqa: E402
import rig  # noqa: E402
import thumb as kit  # noqa: E402
from render import area, box, mat, sun  # noqa: E402

FRONT = ("mid", "toy", "player", "front")  # layers over the back one, in order
ROLES = {"back": "back", "mid": "scenery", "toy": "toy", "player": "player", "front": "front"}


# the game's models -----------------------------------------------------------------

def game_files(folder):
    """models.json and props.json, written by the game's own code on the mock engine."""
    os.makedirs(folder, exist_ok=True)
    lune = shutil.which("lune") or os.environ.get("LUNE", "lune")
    paints = sorted({f'{i["name"]}:{i["paint"]}' for s in sf.OPT.scenes for items in s["layers"].values() for i in items if i.get("paint")})
    for tool, extra in (("dump_models", []), ("dump_props", paints)):
        path = os.path.join(folder, tool[5:] + ".json")
        if extra or not os.path.exists(path):
            subprocess.run([lune, "run", "tools/" + tool, path, *extra], cwd=REPO, check=True, stdout=subprocess.DEVNULL)
    sf.OPT.lune, sf.OPT.game = lune, folder
    crew = sorted({i["worker"] for s in sf.OPT.scenes for items in s["layers"].values() for i in items if i["kind"] == "worker"})
    if crew:
        path = os.path.join(folder, "looks.json")
        subprocess.run([lune, "run", "tools/dump_looks", path, *crew], cwd=REPO, check=True, stdout=subprocess.DEVNULL)
        sf.OPT.looks = json.load(open(path))
        sf.OPT.wardrobe = os.path.join(sf.OPT.library, "catalog")
        sf.OPT.items = people.catalog(sf.OPT.wardrobe, list(sf.OPT.looks.values()), lune)
    sf.OPT.models = os.path.join(folder, "models.json")
    return {m["id"]: m for m in json.load(open(sf.OPT.models))}


# the player and other people ---------------------------------------------------------

GAME_HEAD = 1.95  # studs from the hand's middle to the head's in shared/Models/Tools/hammer


def game_hammer(tier, way, strike, head, size):
    """The game's own hammer with its head's middle at `head`, `size` studs scale, `way` from the butt to the head."""
    way = Vector(way).normalized()
    ahead = Vector(strike)
    ahead = (ahead - way * ahead.dot(way)).normalized()
    sf.held(sf.props()["tools"]["hammer"][tier], Vector(head) - way * GAME_HEAD * size, ahead, ahead.cross(way), size)


def character(spec, number):
    """One Roblox rig from the library, dressed and posed. Returns (meshes, head box corners, hands)."""
    want = ["Rig", "Hair", "Hair_puffs", "Hammer"]
    with bpy.data.libraries.load(os.path.join(sf.OPT.library, "library.blend")) as (src, dst):
        dst.collections = [c for c in src.collections if c in want]
    colls = dict(zip(want, sorted(dst.collections, key=lambda c: want.index(c.name.split(".")[0]))))
    for c in colls.values():
        bpy.context.scene.collection.children.link(c)
    armature = next(o for o in colls["Rig"].all_objects if o.type == "ARMATURE")
    parts = {o.name.split(".")[0]: o for o in colls["Rig"].all_objects if o.type == "MESH"}
    look = {"face": "grin", "outfit": "bacon", "hair": "pal", **spec.get("look", {})}
    hair = kit.dress(sf.OPT.library, parts, look)  # takes the collections by their plain names
    pose = {**kit.data("poses.json")[spec.get("pose", "stand")], **spec.get("change", {})}
    grip_name = spec.get("grip", "free")
    solved, butt, way, miss = rig.solve(pose, kit.data("grips.json")[grip_name], parts)
    short = {k: round(v, 2) for k, v in miss.items() if v > .15}
    if short:
        print("WARNING", spec.get("id", number), "limbs short of their targets:", short)
    placed, butt, way = rig.place(solved, butt, way, spec.get("mirror", False), 0, (0, 0))
    rig.apply(placed, armature)
    rig.grow_head(armature, spec.get("head", 1.14))
    hammer = next(o for o in colls["Hammer"].all_objects if o.name.split(".")[0] == "Hammer")
    meshes = [*parts.values(), *hair]
    if grip_name != "free" and "game_hammer" in spec:
        game = way.normalized()
    else:
        game = None
    if grip_name != "free" and spec.get("tool", "hammer") == "hammer" and game is None:
        rig.hold(hammer, butt, way, 5.5, spec.get("tool_size", .5))
        meshes += [o for o in hammer.children_recursive if o.type == "MESH"]
    else:
        for o in (hammer, *hammer.children_recursive):
            o.hide_render = True
    root = bpy.data.objects.new("Person", None)
    bpy.context.scene.collection.objects.link(root)
    armature.parent = root
    if hammer.parent is None:
        hammer.parent = root
    size = spec.get("size", 4)
    root.location, root.scale = spec["at"], (size,) * 3
    root.rotation_euler = [math.radians(a) for a in (spec.get("tilt", 0), spec.get("lean", 0), spec.get("turn", 0))]
    bpy.context.view_layer.update()
    for key in want:  # so the next load gets the plain names again (dress drops the hair it did not use)
        if kit.coll(key):
            kit.coll(key).name = f"{key}#{number}"
    world = root.matrix_world
    if game is not None:
        tool = spec.get("tool_size", .5)
        turn = world.to_3x3().normalized()
        game_hammer(spec["game_hammer"], turn @ game, turn @ Vector((0, 0, -1)), world @ (butt + game * 5.5 * tool) + Vector(spec.get("tool_nudge", (0, 0, 0))),
                    size * tool * 1.6)
    top = placed.P["Head"]
    up, side = placed.R["Head"] @ Vector((0, 0, 1)), .66 * spec.get("head", 1.14)
    head = [world @ (top + up * (side * z) + Vector((side * x, side * y, 0))) for x in (-1, 1) for y in (-1, 1) for z in (0, 2.1)]
    hands = {n: world @ placed.P[n + "Hand"] for n in ("Right", "Left")}
    return [o.name for o in meshes], head, hands


def worker(spec):
    """One of the game's workers in their own clothes, with one of the game's weapons."""
    root, meshes, corners, hand = people.build(sf.OPT.looks[spec["worker"]], sf.OPT.items, sf.OPT.wardrobe, spec.get("pose", "stand"), spec.get("change"))
    size = spec.get("size", 4)
    root.location, root.scale, root.rotation_euler = spec["at"], (size,) * 3, (0, 0, math.radians(spec.get("turn", 0)))
    bpy.context.view_layer.update()
    if spec.get("tool"):  # its handle stands across the hand, as Roblox holds a tool
        h = root.matrix_world @ hand
        ahead, up = (h.to_3x3() @ Vector((0, -1, 0))).normalized(), (h.to_3x3() @ Vector((0, 0, -1))).normalized()
        parts = sf.props()["tools"][spec["tool"]][spec.get("tier", 0)]
        sf.held(parts, h.translation - up * size * spec.get("grip_at", .2), ahead, ahead.cross(up), size * spec.get("tool_size", 1.3))
    return [root.matrix_world @ c for c in corners]


# things ---------------------------------------------------------------------------

@contextlib.contextmanager
def without_base(name, rows):
    """While open, the toy `name` has lost its bottom `rows` and whatever then hangs loose: only the animal is left."""
    d = json.load(open(os.path.join(store.TOYS, name + ".json")))
    cells = {}
    for x, y, z, bw, bh, bd, c in d["blocks"]:
        cells.update({(i, j, k): c for i in range(x, x + bw) for j in range(y, y + bh) for k in range(z, z + bd) if j >= rows})
    left, biggest = set(cells), set()
    while left:
        piece, edge = set(), [left.pop()]
        while edge:
            x, y, z = edge.pop()
            piece.add((x, y, z))
            for n in ((x + 1, y, z), (x - 1, y, z), (x, y + 1, z), (x, y - 1, z), (x, y, z + 1), (x, y, z - 1)):
                if n in left:
                    left.remove(n)
                    edge.append(n)
        biggest = max(biggest, piece, key=len)
    d["blocks"] = [[x, y, z, 1, 1, 1, cells[x, y, z]] for x, y, z in sorted(biggest)]
    was = store.TOYS
    with tempfile.TemporaryDirectory() as folder:
        with open(os.path.join(folder, name + ".json"), "w") as f:
            json.dump(d, f)
        store.TOYS = folder
        try:
            yield
        finally:
            store.TOYS = was


def coat(item):
    """A trait's paint for a toy, with its eyes left dark and white so the face still reads.
    `light_eyes` = the color its eyes glow in, for a dark coat such as galaxy; the toy's own whites stay too.
    `shape` = 0 to 1.2, how much of the toy's own light and dark shows through the coat; `shape_light` = the coat's light color.
    `cover_dark` = true paints black patches too, for a toy whose face is laid over its own (icon.py).
    `ramp` = [dark, middle, light] repaints the coat by brightness, for a deeper gold than the daylight washes out."""
    paint = sf.props()["toys"][f'{item["name"]}:{item["paint"]}']
    d = json.load(open(os.path.join(REPO, "src", "shared", "Toys", item["name"] + ".json")))
    eyes, dark, whites = set(), set(), set()
    over = item.get("cover_dark")
    for x, y, z, bw, bh, bd, c in d["blocks"]:
        tint = d["palette"][c - 1]["color"]
        if min(tint) > 215:
            whites |= {f"{i},{j},{k}" for i in range(x, x + bw) for j in range(y, y + bh) for k in range(z, z + bd)}
        if max(tint) < 90 and not over or item.get("light_eyes") and min(tint) > 215:
            cells = {f"{i},{j},{k}" for i in range(x, x + bw) for j in range(y, y + bh) for k in range(z, z + bd)}
            eyes |= cells
            if max(tint) < 90 and not over:
                dark |= cells
    paint = {k: v for k, v in paint.items() if k not in eyes}
    if over:  # brighter where the patches were, or they stay dim holes
        for x, y, z, bw, bh, bd, c in d["blocks"]:
            if max(d["palette"][c - 1]["color"]) < 90:
                for k in (f"{i},{j},{l}" for i in range(x, x + bw) for j in range(y, y + bh) for l in range(z, z + bd)):
                    if k in paint:
                        up = 250 / max(1, *paint[k][:3])
                        paint[k] = [min(255, round(v * up)) for v in paint[k][:3]] + list(paint[k][3:])
    if item.get("shape"):  # the toy's own light and dark show through the coat, so its face, ears and mane still read
        own = {}
        for x, y, z, bw, bh, bd, c in d["blocks"]:
            tint = d["palette"][c - 1]["color"]
            if over and max(tint) < 90:
                continue
            light = (.3 * tint[0] + .59 * tint[1] + .11 * tint[2]) / 255
            own.update({f"{i},{j},{k}": light for i in range(x, x + bw) for j in range(y, y + bh) for k in range(z, z + bd)})
        for k in [k for k, v in paint.items() if min(v[:3]) > 125 and sum(map(ord, k)) % 4]:  # three pale specks in four take their neighbours' color
            x, y, z = map(int, k.split(","))
            around = [paint.get(f"{x + i},{y + j},{z + l}") for i in (-1, 0, 1) for j in (-1, 0, 1) for l in (-1, 0, 1)]
            around = [v for v in around if v and min(v[:3]) <= 125]
            if around:
                paint[k] = [round(sum(v[c] for v in around) / len(around)) for c in range(3)] + list(around[0][3:])
        bright = item.get("shape_light", (255, 255, 255))
        low, high = np.percentile([own[k] for k in paint if k in own] or [0, 1], (5, 95))
        for k, v in paint.items():
            t = min(1, max(0, (own.get(k, .5) - low) / max(.05, high - low))) - .5
            much = item["shape"] * t
            paint[k] = [round(c + (b - c) * much if much > 0 else c * (1 + much)) for c, b in zip(v, bright)] + list(v[3:])
        beside = {f"{x + i},{y + j},{z + l}" for x, y, z in (map(int, k.split(",")) for k in dark) for i in (-1, 0, 1) for j in (-1, 0, 1) for l in (-1, 0, 1)}
        paint = {k: v for k, v in paint.items() if not (k in whites and k in beside)}  # the glint in an eye stays white
        paint.update({k: [12, 8, 26, "SmoothPlastic"] for k in dark})
    if item.get("light_eyes"):  # glowing eyes, deep darks and fewer pale specks, so the face reads out of a busy coat
        cells = {tuple(map(int, k.split(","))) for k in dark}
        patches = []
        while cells:  # touching dark voxels; the small patches are the eyes, the large ones a base or a hood
            patch, edge = set(), [cells.pop()]
            while edge:
                x, y, z = edge.pop()
                patch.add((x, y, z))
                for n in ((x + 1, y, z), (x - 1, y, z), (x, y + 1, z), (x, y - 1, z), (x, y, z + 1), (x, y, z - 1)):
                    if n in cells:
                        cells.remove(n)
                        edge.append(n)
            patches.append(patch)
        near = set()
        for patch in patches:
            eye = len(patch) <= 24
            paint.update({f"{x},{y},{z}": [*(item["light_eyes"] if eye else (7, 6, 16)), "Neon" if eye else "SmoothPlastic"] for x, y, z in patch})
            if eye:
                near.update(f"{x + i},{y + j},{z + k}" for x, y, z in patch for i in range(-3, 4) for j in range(-3, 4) for k in (-1, 0, 1))
        calm = [v for k, v in paint.items() if k not in dark and min(v[:3]) < 120]
        for k in paint.keys() - dark:
            n = sum(map(ord, k)) * 7 + ord(k[0])
            if min(paint[k][:3]) > 150 and (k in near or n % 2):
                paint[k] = calm[n % len(calm)]
    if item.get("ramp"):
        light = {k: .3 * v[0] + .59 * v[1] + .11 * v[2] for k, v in paint.items()}
        low, high = min(light.values()), max(light.values())
        stops = item["ramp"]
        for k, v in paint.items():
            t = (light[k] - low) / max(1, high - low) * (len(stops) - 1)
            i = min(int(t), len(stops) - 2)
            paint[k] = [round(a + (b - a) * (t - i)) for a, b in zip(stops[i], stops[i + 1])] + ["Metal"]
    return paint


def coins(protos, spec, seed):
    if "spots" in spec:
        sf.star_coins(protos, spec["spots"], seed)
    if "heap" in spec:
        sf.coin_heap(protos, *spec["heap"], seed=seed)


def make(item, protos, models, people, number):
    """One entry of a layer. Returns face corners, when it has a face the words must not cover."""
    kind = item["kind"]
    if item.get("base"):
        with without_base(item["name"], item["base"]):
            return make({k: v for k, v in item.items() if k != "base"}, protos, models, people, number)
    at, turn = item.get("at", (0, 0, 0)), item.get("turn", 0)
    if kind == "person":
        names, head, hands = character(item, number)
        people[item.get("id", f"person{number}")] = hands
        return head, names
    if kind == "worker":
        return worker(item), None
    if kind == "toy":
        sf.whole(item["name"], at, item.get("size", 1), turn, item.get("tilt", 0), item.get("lean", 0),
                 coat(item) if item.get("paint") else None)
    elif kind == "broken":
        how = {k: item[k] for k in ("hit", "reach", "power", "seed", "drift", "lift") if k in item}
        if item.get("paint"):
            how["paint"] = coat(item)
        sf.broken(item["name"], at, item.get("size", 1), turn, item.get("tilt", 0), item.get("lean", 0), **how)
    elif kind == "model":
        store.group(lambda: sf.add_model(models[item["id"]]), at, (item.get("tilt", 0), 0, turn), item.get("size", 1.55))
    elif kind == "tool":
        parts = sf.props()["tools"][item["tool"]][item.get("tier", 0)]
        where = people[item["in"][0]][item["in"][1]] + Vector(item.get("nudge", (0, 0, 0))) if "in" in item else Vector(at)
        sf.held(parts, where, item.get("ahead", (-1, 0, 0)), item.get("right", (0, -1, 0)), item.get("size", 4))
    elif kind == "hammer" and "game_hammer" in item:
        game_hammer(item["game_hammer"], item["way"], item.get("strike", (0, 0, -1)), at, item.get("size", 2.3) * 1.6)
    elif kind == "hammer":
        with bpy.data.libraries.load(os.path.join(sf.OPT.library, "library.blend")) as (src, dst):
            dst.collections = ["Hammer"]
        c = dst.collections[0]
        bpy.context.scene.collection.children.link(c)
        h = next(o for o in c.all_objects if o.name.split(".")[0] == "Hammer")
        way = Vector(item["way"]).normalized()
        size = item.get("size", 2.3)
        rig.hold(h, Vector(at) - way * 8.3 * size, way, 8.3, size, item.get("strike", (0, 0, -1)))
        c.name = f"Hammer#{number}"
    elif kind == "hands":  # first person: two blocky arms from below the frame
        skin, sleeve = item.get("skin", (240, 200, 170)), item.get("sleeve", (44, 46, 56))
        for hand, elbow in item["arms"]:
            sf.blocky_arm(Vector(hand), Vector(elbow), item.get("up", (0, 0, 1)), item.get("size", 3), skin, sleeve)
    elif kind == "coins":
        coins(protos, item, item.get("seed", number + 1))
    elif kind == "crumbs":
        store.crumbs(item["spots"], [tuple(c) for c in item["colors"]], item.get("seed", 3))
    elif kind == "burst":
        sf.fireball(at, item.get("radius", 14), item.get("count", 400), item.get("seed", 3), tuple(item.get("clear", (-1e9, -1e9))))
    elif kind == "claw":
        sf.big_claw(at, item.get("size", .74))
    elif kind == "box":
        box(tuple(at), tuple(item["dims"]), mat(tuple(item["color"]), item.get("material", "Plastic")), bevel=item.get("bevel", .2))
    elif kind == "pad":
        sf.pad(at[0], at[1], item.get("w", 20), item.get("d", 19))
    else:
        raise SystemExit(f"unknown kind {kind}")
    return None, None


# backgrounds -------------------------------------------------------------------------

def unit(shape):
    """One mesh a shape, one unit big, shared by every part of the room."""
    name = "unit" + shape
    if name in bpy.data.meshes:
        return bpy.data.meshes[name]
    import bmesh
    bm = bmesh.new()
    if shape in ("Ball", "Sphere", "Head"):
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=.5)
    elif shape == "Cylinder":
        bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=.5, radius2=.5, depth=1, matrix=Matrix.Rotation(math.pi / 2, 4, "Y"))
    elif shape == "Wedge":
        v = [bm.verts.new(p) for p in ((-.5, -.5, -.5), (.5, -.5, -.5), (.5, -.5, .5), (-.5, -.5, .5), (.5, .5, .5), (-.5, .5, .5))]
        for f in ((0, 1, 2, 3), (3, 2, 4, 5), (0, 5, 4, 1), (0, 3, 5), (1, 4, 2)):
            bm.faces.new([v[i] for i in f])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    else:
        bmesh.ops.create_cube(bm, size=1)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(None)
    return me


def room_parts(new):
    """Every part of an Arcade, built by the game's code: the finished one, stage by stage, or a new player's bare one."""
    folder = os.path.join(sf.OPT.game, "room-new" if new else "room")
    path = os.path.join(folder, "arcade.json")
    if not os.path.exists(path):
        os.makedirs(folder, exist_ok=True)
        subprocess.run([sf.OPT.lune, "run", "tools/arcade/export", folder, "plain", *(["new"] if new else ["Mythic", "3"])], cwd=REPO, check=True, stdout=subprocess.DEVNULL)
    return json.load(open(path))


def arcade(spec):
    """The game's Arcade behind the subjects, `scale` units a stud. `spot` is the room's point (x, z) where the
    subjects stand and `toward` the point the camera looks at past them; the door is at z 48, the Worker Stations at -47."""
    data, k = room_parts(spec.get("new", False)), spec.get("scale", 4)
    stage = spec.get("stage", 4)
    rows = list(data["fixed"])
    for stages in data["areas"].values():
        if stages and len(stages) >= stage:
            rows += stages[stage - 1] or []
    sx, sz = spec.get("spot", (0, 10))
    tx, tz = spec.get("toward", (0, -30))
    away = Vector((tx - sx, -(tz - sz), 0)).normalized()  # Roblox (x, y, z) is Blender (x, -z, y)
    to_scene = Matrix.Scale(k, 4) @ Matrix.Rotation(math.pi / 2 - math.atan2(away.y, away.x), 4, "Z") @ Matrix.Translation((-sx, sz, 0))
    clear, high = spec.get("clear", 26), spec.get("high", 99)
    for cf, size, colour, material, shape, see, _ in rows:
        r = Matrix((cf[3:6], cf[6:9], cf[9:12]))
        at = to_scene @ Vector((cf[0], -cf[2], cf[1]))
        reach = max(size) * k / 2
        floor = at.z + size[1] * k / 2 < 1.2 and size[1] < 3
        if see >= .6 or cf[1] > high or not floor and at.y - min(reach, 8) < clear:  # nothing between or beside the subjects
            continue
        o = bpy.data.objects.new("room", unit(shape))
        bpy.context.collection.objects.link(o)
        rgb = tuple(int(colour[i:i + 2], 16) for i in (1, 3, 5))
        m = sf_material({"color": rgb, "material": material, "transparency": see, "name": ""})
        o.material_slots[0].link, o.material_slots[0].material = "OBJECT", m
        o.matrix_world = to_scene @ Matrix.Translation((cf[0], -cf[2], cf[1])) @ (sf.AXES @ r).to_4x4() @ Matrix.Diagonal((*size, 1))
        o.visible_shadow = False  # the sun has to reach the subjects through the roof
        if material == "Neon":
            m.cycles.emission_sampling = "NONE"


def sf_material(part):
    from machines import material
    return material(part)


def tone(im, spec):
    """One colour behind the subjects: `color` over the room's own light and dark, `amount` 0 to 1, `level` brightness."""
    a = np.asarray(im.convert("RGB"), np.float32) / 255
    light = (a @ np.array([.3, .59, .11], np.float32))[..., None] ** spec.get("gamma", 1)
    c = np.array(spec["color"], np.float32) / 255
    flat = np.where(light < .5, c * .16 + (c - c * .16) * light * 2, c + (1 - c) * .75 * (light * 2 - 1))
    out = (a + (flat - a) * spec.get("amount", .75)) * spec.get("level", 1)
    return Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).convert("RGBA")


def glows(im, spots, edge):
    """A soft light behind each subject ([x, y, radius, colour, strength], parts of the width) and darker edges."""
    w, h = im.size
    q = 4
    y, x = np.mgrid[0:h // q, 0:w // q].astype(np.float32) * q
    a = np.asarray(im.convert("RGB"), np.float32) / 255
    big = lambda m: np.asarray(Image.fromarray(m).resize((w, h), Image.BICUBIC))[..., None]
    if edge:
        far = np.hypot((x - w / 2) / (w / 2), (y - h / 2) / (h / 2))
        a = a * (1 - edge * big(np.clip((far - .55) / .8, 0, 1) ** 1.4))
    for cx, cy, r, colour, strength in spots:
        d = np.clip(1 - np.hypot(x - cx * w, y - cy * w) / (r * w), 0, 1)
        k = strength * big(d * d * (3 - 2 * d))
        a = a + (1 - a) * k * np.array(colour, np.float32) / 255
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).convert("RGBA")


def gradient(w, h, top, bottom, horizon=.62):
    strip = Image.new("RGB", (1, h))
    for y in range(h):
        t = min(1, y / (h * horizon))
        strip.putpixel((0, y), tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)))
    return strip.resize((w, h)).convert("RGBA")


def clouds(w, h, seed, height=.5):
    """Flat puffy clouds, the sky most simulator pictures use."""
    rnd = random.Random(seed)
    im = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(im)
    for _ in range(7):
        x, y, r = rnd.uniform(0, w), rnd.uniform(h * .05, h * height), rnd.uniform(w * .03, w * .06)
        for dx, dy, k in ((0, 0, 1), (-1.1, .25, .66), (1.15, .2, .72), (.45, -.45, .68), (-.5, -.3, .6)):
            d.ellipse((x + (dx - k) * r, y + (dy - k * .72) * r, x + (dx + k) * r, y + (dy + k * .72) * r), fill=(255, 255, 255, 215))
    return im.filter(ImageFilter.GaussianBlur(w * .004))


def studs(color, half=260, cell=7):
    """A studded baseplate under everyone."""
    box((-half, -80, -2), (half * 2, half * 2, 2), mat(tuple(color)), bevel=0)
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=cell * .3, radius2=cell * .3, depth=cell * .14)
    me = bpy.data.meshes.new("stud")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat(tuple(min(255, int(c * 1.14)) for c in color)))
    for i in range(int(-half / cell), int(half / cell)):
        for j in range(int(-80 / cell), int(half / cell)):
            o = bpy.data.objects.new("stud", me)
            bpy.context.collection.objects.link(o)
            o.location = ((i + .5) * cell, j * cell, cell * .07)


def backdrop(spec, w, h, plates):
    """The back layer: the rendered room, softened and toned, or a drawn sky or sunburst."""
    kind = spec.get("kind", "arcade")
    if kind == "split":  # two rooms side by side, for poor against rich
        left, right = (backdrop({"kind": "arcade", **spec[side]}, w, h, {"back": plates["back_" + side]}) for side in ("left", "right"))
        left.paste(right.crop((w // 2, 0, w, h)), (w // 2, 0))
        line = round(w * spec.get("line", .007) / 2)  # a white line keeps the two from running together
        left.paste((255, 255, 255, 255), (w // 2 - line, 0, w // 2 + line, h))
        return left
    if kind == "rays":
        inner, outer, ray = (tuple(spec.get(k, d)) for k, d in (("inner", (255, 250, 190)), ("outer", (255, 130, 20)), ("ray", (255, 200, 40))))
        cx, cy = spec.get("center", (.5, .45))
        im = store.sunburst(w, h, w * cx, h * cy, inner, outer, ray).convert("RGBA")
    else:
        im = gradient(w, h, spec.get("top", (20, 120, 240)), spec.get("bottom", (170, 225, 255)), spec.get("horizon", .62))
        if kind == "sky" and spec.get("clouds", True):
            im.alpha_composite(clouds(w, h, spec.get("seed", 4)))
    if plates.get("back"):
        im.alpha_composite(plates["back"])
    if kind != "sky" or plates.get("back"):
        soft = im.filter(ImageFilter.GaussianBlur(w * spec.get("blur", .004)))
        if spec.get("near"):  # the floor in front stays sharper than the far wall
            ramp = Image.new("L", (1, h))
            for y in range(h):
                ramp.putpixel((0, y), int(255 * min(1, max(0, (y / h - spec["near"]) / .2))))
            soft.paste(im.filter(ImageFilter.GaussianBlur(w * .0012)), (0, 0), ramp.resize((w, h)))
        im = soft
    if spec.get("tone"):
        im = tone(im, spec["tone"])
    if spec.get("rays"):  # faint beams from behind the prize, over the room
        x, y, colour, alpha = spec["rays"]
        im.alpha_composite(sf.streaks((w, h), w * x, w * y, w * .1, tuple(colour), alpha, 22, 5).filter(ImageFilter.GaussianBlur(w * .002)))
    return glows(im, spec.get("glow", []), spec.get("edge", .45))


def halves(im, grade):
    """`grade` = [[saturation, brightness] left, the same right], on every layer, to set poor against rich."""
    from PIL import ImageEnhance
    w, h = im.size
    out, alpha = im.convert("RGB"), im.getchannel("A") if im.mode == "RGBA" else None
    for k, (colour, light) in enumerate(grade):
        box_ = (k * w // 2, 0, (k + 1) * w // 2, h)
        out.paste(ImageEnhance.Brightness(ImageEnhance.Color(out.crop(box_)).enhance(colour)).enhance(light), box_)
    if alpha:
        out = out.convert("RGBA")
        out.putalpha(alpha)
    return out


# one scene ------------------------------------------------------------------------------

def screen(cam, p, w, h):
    q = world_to_camera_view(bpy.context.scene, cam, p)
    return q.x * w, (1 - q.y) * h


def bounds(points, w, h):
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    return [round(max(0, min(xs))), round(max(0, min(ys))), round(min(w, max(xs))), round(min(h, max(ys)))]


def light(scene):
    bright = scene.get("lights", 1.0)
    if scene.get("light") == "hall":
        sf.lights(bright)
    elif scene.get("light") == "punchy":  # a hard key for real shadows, little fill, two strong rims from behind
        sun((50, 0, 34), 3.3 * bright, (1, .94, .84), 5)
        sun((70, 0, -60), .35 * bright, (.65, .8, 1))
        sun((-62, 0, 142), 4.5 * bright, (.8, .92, 1), 4)
        sun((-62, 0, -142), 4.5 * bright, (1, .85, .7), 4)
    else:  # daylight: one warm sun, a soft fill, rims from both sides
        sun((48, 0, 28), 2.9 * bright, (1, .96, .9))
        sun((62, 0, -55), .8 * bright, (.75, .85, 1))
        sun((-45, 0, 155), 2.2 * bright, (1, .95, 1))


def coin_protos():
    with bpy.data.libraries.load(os.path.join(sf.OPT.library, "library.blend")) as (src, dst):
        dst.collections = ["Coin_proto"]
    c = dst.collections[0]
    protos = [o.data for o in c.all_objects if o.type == "MESH"]
    for me in protos:
        me.use_fake_user = True
        for m in me.materials:  # gold that stays bright under daylight
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            for key, value in (("Metallic", .45), ("Roughness", .3), ("Emission Strength", .2), ("Emission Color", (1, .42, .01, 1))):
                b.inputs[key].default_value = value
            for old in list(b.inputs["Base Color"].links):
                m.node_tree.links.remove(old)
            b.inputs["Base Color"].default_value = (1, .45, .015, 1)
    bpy.data.batch_remove(list(c.all_objects))
    bpy.data.collections.remove(c)
    return protos


def build(name, scene, out, models):
    start = time.time()
    sf.OPT.shot = name
    k = .34 if sf.OPT.draft else 1
    w, h = round(1920 * k), round(1080 * k)
    s = sf.base(tuple(scene.get("sky", (150, 160, 230))), scene.get("ambient", 1.0))
    s.cycles.samples = sf.OPT.samples
    light(scene)
    protos = coin_protos()

    back = scene.get("back", {})
    sf.LAYERS.clear()
    faces, people = [], {}
    kind = back.get("kind", "arcade")
    if kind == "split":
        for side in ("left", "right"):
            with sf.layer("back_" + side):
                arcade(back[side])
    else:
        with sf.layer("back"):
            if kind == "arcade":
                arcade(back)
            elif kind == "hall":
                sf.hall(models, **({"row": back["row"]} if "row" in back else {}), y=back.get("y", 34))
            elif back.get("floor"):
                studs(back["floor"])
    number = 0
    heads = []
    for layer in FRONT:
        for item in scene["layers"].get(layer, []):
            number += 1
            before = set(bpy.data.objects)
            head, _ = make(item, protos, models, people, number)
            sf.LAYERS.setdefault(layer, []).extend(o.name for o in set(bpy.data.objects) - before if o.type in sf.SEEN and not o.hide_render)
            if head and item.get("face", True):
                heads.append(head)
    cam_spec = scene["camera"]
    cam = voxels.camera(cam_spec["target"], cam_spec["dist"], cam_spec.get("az", 0), cam_spec.get("el", 6), cam_spec.get("lens", 80))
    cam.data.shift_x, cam.data.shift_y = cam_spec.get("shift", (0, 0))
    if cam_spec.get("fstop"):
        cam.data.dof.use_dof, cam.data.dof.aperture_fstop = True, cam_spec["fstop"]
        cam.data.dof.focus_distance = cam_spec["dist"]
    s.render.resolution_x, s.render.resolution_y = w, h
    bpy.context.view_layer.update()

    folder = os.path.join(out, name)
    os.makedirs(folder, exist_ok=True)
    names = [n for n in ("back", "back_left", "back_right", *FRONT) if sf.LAYERS.get(n)]
    got = {}
    for n in names:  # one at a time; shoot() sizes by the layer's name
        for side in ("back_left", "back_right"):  # the two rooms stand in the same place
            for o in sf.LAYERS.get(side, ()):
                bpy.data.objects[o].hide_render = n != side
        got.update(shoot(w, h, n))
    if sf.OPT.pack:
        print(f"PACKED {name}: {', '.join(names)}", flush=True)
        return None
    im = backdrop(back, w, h, got)
    if scene.get("halves"):
        im = halves(im, scene["halves"])
        got = {n: halves(x, scene["halves"]) for n, x in got.items()}
    im.convert("RGB").save(os.path.join(folder, "back.png"))
    meta = {"name": name, "size": [w, h], "layers": [{"file": "back.png", "role": "back"}], "faces": [], "focus": [],
            "words_room": [[round(v * w / 1920) for v in box_] for box_ in scene.get("words_room", [])]}
    for n in FRONT:
        if n in got:
            got[n].save(os.path.join(folder, n + ".png"))
            meta["layers"].append({"file": n + ".png", "role": ROLES[n]})
            box_ = got[n].getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox()
            if box_ and n in ("toy", "player"):
                meta["focus"].append(list(box_))
            im.alpha_composite(got[n])
    meta["faces"] = [bounds([screen(cam, p, w, h) for p in head], w, h) for head in heads] + \
        [[round(v * w / 1920) for v in f] for f in scene.get("faces", [])]
    with open(os.path.join(folder, "shot.json"), "w") as f:
        json.dump(meta, f, indent=1)
    im.convert("RGB").save(os.path.join(folder, "preview.png"))
    print(f"SHOT {name} {w}x{h} in {time.time() - start:.0f}s", flush=True)
    return os.path.join(folder, "preview.png")


def shoot(w, h, name):
    """storefront.shoot for one layer, the back one at full size."""
    s = bpy.context.scene
    mine = set(sf.LAYERS[name])
    for o in s.objects:
        if o.type in sf.SEEN:
            o.visible_camera = o.name in mine
    path = os.path.join(sf.OPT.out, f".{os.getpid()}-{name}.png")
    s.cycles.samples = max(6, sf.OPT.samples // 3) if name.startswith("back") else sf.OPT.samples
    plate = f"{sf.OPT.shot}.{name}"
    if sf.OPT.plates:  # rendered elsewhere, from --pack's files
        return {name: Image.open(os.path.join(sf.OPT.plates, plate + ".png")).convert("RGBA")}
    if sf.OPT.pack:
        s.render.resolution_x, s.render.resolution_y, s.render.film_transparent = w, h, True
        bpy.ops.file.pack_all()
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(sf.OPT.pack, plate + ".blend"), copy=True, compress=True)
        return {name: Image.new("RGBA", (w, h))}
    voxels.render(path, w, h, True)
    im = Image.open(path).convert("RGBA")
    os.remove(path)
    return {name: im}


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("scenes", nargs="+")
    p.add_argument("--library", default=os.environ.get("THUMBKIT_LIBRARY"), required=not os.environ.get("THUMBKIT_LIBRARY"))
    p.add_argument("--out", required=True)
    p.add_argument("--draft", action="store_true")
    p.add_argument("--sheet", action="store_true")
    p.add_argument("--samples", type=int)
    p.add_argument("--pack", metavar="FOLDER", help="write one self-contained .blend per layer for another computer, instead of rendering")
    p.add_argument("--plates", metavar="FOLDER", help="finish from the pictures render_pack.py made of those files")
    p.add_argument("--cache", default="/tmp/thumbkit_game", help="where the game's dumped models are kept")
    a = p.parse_args()
    sf.OPT = a
    a.library, a.out = os.path.abspath(a.library), os.path.abspath(a.out)
    a.samples = a.samples or (10 if a.draft else 96)
    a.threads, a.scale = os.cpu_count() or 4, .34 if a.draft else 1
    paths = [os.path.abspath(x) for x in a.scenes]
    a.scenes = [json.load(open(x, encoding="utf-8")) for x in paths]
    os.makedirs(a.out, exist_ok=True)
    if a.pack:
        a.pack = os.path.abspath(a.pack)
        os.makedirs(a.pack, exist_ok=True)
        shutil.copy(os.path.join(HERE, "render_pack.py"), a.pack)
    models = game_files(a.cache)
    done = [build(os.path.splitext(os.path.basename(x))[0], scene, a.out, models) for x, scene in zip(paths, a.scenes)]
    if a.sheet and not a.pack:
        ims = [Image.open(x) for x in done]
        w, h = ims[0].size
        page = Image.new("RGB", (2 * w + 8, (len(ims) + 1) // 2 * (h + 8)), "black")
        for i, im in enumerate(ims):
            page.paste(im, (i % 2 * (w + 8), i // 2 * (h + 8)))
        page.save(os.path.join(a.out, "sheet.png"))


if __name__ == "__main__":
    main()
