"""The game's workers as they look in the game: R6 bodies in their own Roblox catalog clothes.

`dress` downloads what a worker wears (shirt, trousers, face, hat, hair, accessories) into <library>/catalog once.
Those items are Roblox's: they stay in the library folder and never go in the repo, like the rest of the kit.
`build` makes one standing on z = 0 and facing the camera, 1 unit a stud, and returns its right hand."""
import json, math, os, re, struct, subprocess, urllib.request

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
# Roblox (x right, y up, -z front) -> Blender (-y front, z up)
AXES = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
SLOTS = ("hat", "hair", "neck", "back", "shoulders", "aura")
# where Roblox's R6 body holds accessories
PLACES = {"HatAttachment": ("Head", (0, .6, 0)), "HairAttachment": ("Head", (0, .6, 0)), "FaceFrontAttachment": ("Head", (0, 0, -.6)),
          "FaceCenterAttachment": ("Head", (0, 0, 0)), "NeckAttachment": ("Torso", (0, 1, 0)), "BodyFrontAttachment": ("Torso", (0, 0, -.5)),
          "BodyBackAttachment": ("Torso", (0, 0, .5)), "LeftCollarAttachment": ("Torso", (-1, 1, 0)), "RightCollarAttachment": ("Torso", (1, 1, 0)),
          "LeftShoulderAttachment": ("Left Arm", (0, 1, 0)), "RightShoulderAttachment": ("Right Arm", (0, 1, 0)),
          "WaistFrontAttachment": ("Torso", (0, -1, -.5)), "WaistBackAttachment": ("Torso", (0, -1, .5)), "WaistCenterAttachment": ("Torso", (0, -1, 0))}
# joint in the torso, then from the joint to the limb's middle
LIMBS = {"Right Arm": ((1, .5, 0), (.5, -.5, 0)), "Left Arm": ((-1, .5, 0), (-.5, -.5, 0)),
         "Right Leg": ((.5, -1, 0), (0, -1, 0)), "Left Leg": ((-.5, -1, 0), (0, -1, 0))}
# Roblox's classic clothing layout, 585 x 559: x, y, w, h of each side
TORSO = {"front": (231, 74, 128, 128), "right": (165, 74, 64, 128), "left": (361, 74, 64, 128), "back": (427, 74, 128, 128), "top": (231, 8, 128, 64), "bottom": (231, 204, 128, 64)}
RIGHT = {"front": (217, 355, 64, 128), "right": (151, 355, 64, 128), "left": (19, 355, 64, 128), "back": (85, 355, 64, 128), "top": (217, 289, 64, 64), "bottom": (217, 485, 64, 64)}
LEFT = {"front": (308, 355, 64, 128), "right": (506, 355, 64, 128), "left": (374, 355, 64, 128), "back": (440, 355, 64, 128), "top": (308, 289, 64, 64), "bottom": (308, 485, 64, 64)}
# limb angles in degrees about Roblox's x, y, z; an arm at x 90 points forward, at 170 up
POSES = {
    "stand": {},
    "raise": {"Right Arm": (158, 0, -14), "Left Arm": (62, 0, 18), "Right Leg": (-20, 0, 0), "Left Leg": (24, 0, 0), "Torso": (6, -10, 0)},
    "hit": {"Right Arm": (100, 0, 6), "Left Arm": (74, 0, 24), "Right Leg": (-30, 0, 0), "Left Leg": (32, 0, 0), "Torso": (-14, 12, 0)},
    "carry": {"Right Arm": (76, 0, -10), "Left Arm": (76, 0, 10), "Right Leg": (16, 0, 0), "Left Leg": (-16, 0, 0)},
}


def number(link):
    found = re.findall(r"\d+", link or "")
    return found[-1] if found else None


def fetch(folder, name, asset):
    path = os.path.join(folder, name)
    if not os.path.exists(path):
        request = urllib.request.Request(f"https://assetdelivery.roblox.com/v1/asset/?id={asset}", headers={"User-Agent": "Roblox/WinInet"})
        with urllib.request.urlopen(request, timeout=60) as r:
            body = r.read()
        if body[:2] == b"\x1f\x8b":
            import gzip
            body = gzip.decompress(body)
        with open(path, "wb") as f:
            f.write(body)
    return path


def items(outfit):
    return [str(i) for i in [outfit["shirt"], outfit["pants"], outfit["face"], *(outfit[s] for s in SLOTS), *(outfit["faceWear"] or [])] if i]


def catalog(folder, outfits, lune):
    """Everything the outfits wear, downloaded and read. Returns {id: item}."""
    os.makedirs(folder, exist_ok=True)
    ids = sorted({i for o in outfits for i in items(o)})
    for i in ids:
        fetch(folder, i + ".item", i)
    subprocess.run([lune, "run", os.path.join(HERE, "catalog.luau"), folder, *ids], check=True, stdout=subprocess.DEVNULL)
    return json.load(open(os.path.join(folder, "catalog.json")))


def read_mesh(path):
    """Vertices, faces and texture places of a Roblox mesh file, versions 1 to 5."""
    raw = open(path, "rb").read()
    line, _, rest = raw.partition(b"\n")
    version = line.decode().split()[1]
    if version.startswith("1."):
        text = rest.decode().split("\n", 1)[1]
        v = np.array([[float(x) for x in t.split(",")] for t in re.findall(r"\[([^\]]*)\]", text)]).reshape(-1, 3, 3)
        return v[:, 0] * (.5 if version == "1.00" else 1), np.arange(len(v)).reshape(-1, 3), v[:, 2, :2]
    if version.startswith("2."):
        head, stride, _, count, faces = struct.unpack_from("<HBBII", rest)
        lod = None
    elif version.startswith("3."):
        head, stride, _, _, lods, count, faces = struct.unpack_from("<HBBHHII", rest)
        lod = head + count * stride + faces * 12
    elif version[0] in "45":
        head, _, count, faces, lods, bones = struct.unpack_from("<HHIIHH", rest)
        stride, lod = 40, head + count * 40 + (count * 8 if bones else 0) + faces * 12
    else:
        raise SystemExit(f"mesh version {version} of {os.path.basename(path)} is not read yet")
    at = head + count * stride
    if version[0] in "45" and bones:
        at += count * 8
    v = np.frombuffer(rest, np.uint8, count * stride, head).reshape(count, stride)
    pos, uv = v[:, :12].copy().view("<f4"), v[:, 24:32].copy().view("<f4")
    f = np.frombuffer(rest, "<u4", faces * 3, at).reshape(-1, 3)
    if lod and lods > 1:  # only the finest level
        first, last = struct.unpack_from("<II", rest, lod)
        f = f[first:last]
    return pos, f, np.column_stack((uv[:, 0], 1 - uv[:, 1]))


def cloth(folder, info, asset):
    if not asset:
        return None
    pic = number(info[str(asset)].get("picture"))
    return Image.open(fetch(folder, pic + ".png", pic)).convert("RGBA").resize((585, 559)) if pic else None


def painted(image, name, rough=.6, clear=False):
    """A material that shows a PIL picture; `clear` lets its see-through parts show through."""
    image = image.convert("RGBA")
    im = bpy.data.images.new(name, *image.size, alpha=True)
    im.pixels.foreach_set((np.asarray(image, np.float32)[::-1] / 255).ravel())
    im.pack()
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b, tex = m.node_tree.nodes["Principled BSDF"], m.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = im
    m.node_tree.links.new(tex.outputs["Color"], b.inputs["Base Color"])
    if clear:
        m.node_tree.links.new(tex.outputs["Alpha"], b.inputs["Alpha"])
    b.inputs["Roughness"].default_value = rough
    return m


def new(name, verts, faces, uvs, material, smooth):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(AXES @ Vector(v)) for v in verts], [], [tuple(int(i) for i in f) for f in faces])
    layer = me.uv_layers.new()
    layer.data.foreach_set("uv", np.asarray(uvs, np.float32).ravel())
    me.materials.append(material)
    if smooth:
        me.shade_smooth()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def block(name, size, rects, material):
    """A body part with the clothing picture on its six sides."""
    x, y, z = (s / 2 for s in size)
    # corners of each side as a viewer sees it: top left, top right, bottom right, bottom left
    sides = {"front": ((x, y, -z), (-x, y, -z), (-x, -y, -z), (x, -y, -z)), "back": ((-x, y, z), (x, y, z), (x, -y, z), (-x, -y, z)),
             "right": ((x, y, z), (x, y, -z), (x, -y, -z), (x, -y, z)), "left": ((-x, y, -z), (-x, y, z), (-x, -y, z), (-x, -y, -z)),
             "top": ((x, y, z), (-x, y, z), (-x, y, -z), (x, y, -z)), "bottom": ((x, -y, -z), (-x, -y, -z), (-x, -y, z), (x, -y, z))}
    V, F, U = [], [], []
    for side, corners in sides.items():
        a, b, w, h = rects[side]
        a, b, w, h = a + .8, b + .8, w - 1.6, h - 1.6  # stay off the lines between the sides
        F.append([len(V) + i for i in (0, 3, 2, 1)])
        V += corners
        U += [(a / 585, 1 - b / 559), (a / 585, 1 - (b + h) / 559), ((a + w) / 585, 1 - (b + h) / 559), ((a + w) / 585, 1 - b / 559)]
    o = new(name, V, F, U, material, False)
    o.modifiers.new("join", "WELD").merge_threshold = .001
    soft = o.modifiers.new("soft", "BEVEL")
    soft.width, soft.segments = .045, 2
    return o


def head(skin, face):
    """Roblox's classic head, with the face on its front."""
    picture = Image.new("RGBA", (512, 512), (*skin, 255))
    if face:
        picture.alpha_composite(face.resize((512, 512), Image.LANCZOS))
    ring, V, F, U = 40, [], [], []
    outline = [(0, .6), (.44, .6), (.53, .565), (.585, .5), (.6, .42), (.6, -.42), (.585, -.5), (.53, -.565), (.44, -.6), (0, -.6)]
    for r, y in outline:
        V += [(r * math.sin(2 * math.pi * i / ring), y, -r * math.cos(2 * math.pi * i / ring)) for i in range(ring)]
    for n in range(len(outline) - 1):
        for i in range(ring):
            j = (i + 1) % ring
            f = (n * ring + i, (n + 1) * ring + i, (n + 1) * ring + j, n * ring + j)
            F.append(f)
            front = sum(V[k][2] for k in f) < -.35 and 3 < n < 6 or (sum(V[k][2] for k in f) < -.9)
            U += [(.5 - V[k][0] / 1.2, .5 + V[k][1] / 1.2) if front else (.01, .99) for k in f]
    return new("Head", V, F, U, painted(picture, "head", .5), True)


def build(outfit, info, folder, pose="stand", change=None):
    """One dressed worker. Returns (root, meshes, corners of the head, right hand matrix in the root's space)."""
    shirt, pants = cloth(folder, info, outfit["shirt"]), cloth(folder, info, outfit["pants"])
    root = bpy.data.objects.new("Worker", None)
    bpy.context.scene.collection.objects.link(root)

    def wear(colour, *layers):
        im = Image.new("RGBA", (585, 559), (*colour, 255))
        for layer in layers:
            if layer:
                im.alpha_composite(layer)
        return painted(im.resize((1170, 1118), Image.LANCZOS), "cloth")
    sleeves, trousers = wear(outfit["arms"], shirt), wear(outfit["legs"], pants)
    parts = {"Torso": block("Torso", (2, 2, 1), TORSO, wear(outfit["torso"], pants, shirt)), "Head": head(outfit["skin"], cloth(folder, info, outfit["face"]))}
    for limb in LIMBS:
        parts[limb] = block(limb, (1, 2, 1), RIGHT if limb.startswith("Right") else LEFT, sleeves if limb.endswith("Arm") else trousers)

    angles = {**POSES[pose], **(change or {})}
    turn = lambda name: Euler([math.radians(a) for a in angles.get(name, (0, 0, 0))]).to_matrix().to_4x4()
    move = lambda v: Matrix.Translation(Vector(v))
    torso = move((0, 3, 0)) @ turn("Torso")
    place = {"Torso": torso, "Head": torso @ move((0, 1, 0)) @ turn("Head") @ move((0, .55, 0))}
    for limb, (joint, middle) in LIMBS.items():
        place[limb] = torso @ move(joint) @ turn(limb) @ move(middle)
    basis = AXES.to_4x4()
    meshes = []
    for name, o in parts.items():
        o.parent, o.matrix_local = root, basis @ place[name] @ basis.inverted()
        meshes.append(o)
    for i in items(outfit):
        for h in info[i]["handles"] or []:
            limb, spot = PLACES.get(h.get("attachment"), ("Head", (0, .6, 0)))
            c = h.get("at") or [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]
            own = Matrix((c[3:6] + c[0:1], c[6:9] + c[1:2], c[9:12] + c[2:3], (0, 0, 0, 1)))
            asset, look = number(h["mesh"]), number(h.get("texture"))
            v, f, uv = read_mesh(fetch(folder, asset + ".mesh", asset))
            if h.get("fit"):
                v = v * (np.array(h["size"]) / np.ptp(v, axis=0))
            else:
                v = v * np.array(h["scale"]) + np.array(h["offset"])
            m = painted(Image.open(fetch(folder, look + ".png", look)), "worn", .5, True) if look else painted(Image.new("RGB", (4, 4), (163, 162, 165)), "worn")
            o = new("Accessory", v, f, uv[np.asarray(f).ravel()], m, True)
            o.parent, o.matrix_local = root, basis @ place[limb] @ move(spot) @ own.inverted() @ basis.inverted()
            meshes.append(o)
    lowest = min((basis @ place[l] @ Vector((x, -1, z))).z for l in ("Right Leg", "Left Leg") for x in (-.5, .5) for z in (-.5, .5))
    for o in meshes:  # feet on the floor whatever the legs do
        o.location.z -= lowest
    lift = Matrix.Translation((0, 0, -lowest))
    corners = [lift @ basis @ place["Head"] @ Vector((x, y, z)) for x in (-.6, .6) for y in (-.6, .6) for z in (-.6, .6)]
    return root, meshes, corners, lift @ basis @ place["Right Arm"] @ move((0, -1, 0))
