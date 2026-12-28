"""Any toy from src/shared/Toys, whole or with a bite out of one top corner, plus what flies out of it."""
import json
import math
import random

import bpy
from mathutils import Vector

from render import box, lin, mat  # art/source/render.py

NEAR = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))
DARK = ((35, 36, 51), (255, 255, 255))  # eyes and teeth keep their colour beside a break


CRIMSON = (120, 9, 27)


def filling(rgb, shade=1.0):
    """The inside of a broken toy: a matte colour with a little light of its own, so warm lamps do not shift it."""
    c = tuple(min(255, round(v * shade)) for v in rgb)
    name = f"TK_fill{c}"
    m = bpy.data.materials.get(name)
    if not m:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*lin(c), 1)
        b.inputs["Emission Color"].default_value = (*lin(c), 1)
        b.inputs["Emission Strength"].default_value = .22
        b.inputs["Roughness"].default_value = .55
        b.inputs["Specular IOR Level"].default_value = .2
    return m


def glow(rgb, power=1.2):
    name = f"TK_glow{tuple(rgb)}{power}"
    m = bpy.data.materials.get(name)
    if not m:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*lin([c * .25 for c in rgb]), 1)
        b.inputs["Emission Color"].default_value = (*lin(rgb), 1)
        b.inputs["Emission Strength"].default_value = power
    return m


def flat(name, rgb, rough=.7):
    m = bpy.data.materials.get(name)
    if not m:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*lin(rgb), 1)
        b.inputs["Roughness"].default_value = rough
    return m


def pivot(name, at=(0, 0, 0), scale=1.0, turn=(0, 0, 0), group=0):
    o = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(o)
    o.location, o.scale, o.rotation_euler = at, (scale,) * 3, [math.radians(a) for a in turn]
    o["group"] = group
    return o


def cube(parent, p, material, group, size=1.0, gap=.05):
    o = box(tuple(Vector(p) - Vector((size / 2,) * 3)), (size,) * 3, material, bevel=.09 * size, gap=gap)
    o.parent = parent
    o.pass_index = group
    return o


def read(path):
    d = json.load(open(path))
    cells = {}
    for x, y, z, w, h, dp, c in d["blocks"]:
        for i in range(x, x + w):
            for j in range(y, y + h):
                for k in range(z, z + dp):
                    cells[i, j, k] = c
    return d, cells


def build(path, at, height, turn=(0, 0, 0), bite=None, inner=CRIMSON, group=2):
    """The toy standing on `at`, `height` units tall. `bite` = {"side": -1 left or 1 right, "across": 0..1, "down": 0..1}.
    Returns {root, unit, removed: [(position, colour)], mouth: world point of the break}."""
    d, cells = read(path)
    w = max(i for i, _, _ in cells) + 1
    h = max(j for _, j, _ in cells) + 1
    depth = d["grid"][2]
    unit = height / h
    root = pivot("Toy", at, unit, turn, group)
    local = lambda i, j, k: Vector((i - w / 2 + .5, k - depth / 2 + .5, j + .5))
    gone = set()
    if bite:
        side = bite.get("side", 1)
        xs = [i for i, _, _ in cells]
        edge = max(xs) if side > 0 else min(xs)
        top = max(j for i, j, _ in cells)
        bw, bh = bite.get("across", .62) * (max(xs) - min(xs) + 1), bite.get("down", .45) * h
        # measure the drop from the highest voxel near that edge, so round heads still lose a corner
        top = max(j for i, j, _ in cells if abs(i - edge) < bw / 2)
        gone = {c for c in cells if abs(c[0] - edge) / bw + max(top - c[1], 0) / bh < 1}
    columns = {(i, j) for i, j, _ in gone}
    front = {}
    for i, j, k in cells:
        front[i, j] = min(k, front.get((i, j), k))
    rnd = random.Random(4)
    # eyes and teeth keep their colour; white does not count on a toy that is mostly white
    white = sum(tuple(d["palette"][c - 1]["color"]) == (255, 255, 255) for c in cells.values()) / len(cells)
    keep = DARK if white < .15 else DARK[:1]
    mouth = []
    for (i, j, k), c in cells.items():
        if (i, j, k) in gone:
            continue
        around = [(i + a, j + b, k + e) for a, b, e in NEAR]
        broken = any(n in gone for n in around)
        if all(n in cells for n in around) and not broken:
            continue
        look = d["palette"][c - 1]
        cut_face = k == front[i, j] and any((i + a, j + b) in columns for a, b in ((1, 0), (-1, 0), (0, 1), (1, 1), (-1, 1)))
        if (broken or cut_face) and tuple(look["color"]) not in keep:
            m = filling(inner, (.87, 1.0, 1.13)[rnd.randrange(3)])
            mouth.append(local(i, j, k))
        else:
            m = mat(look["color"], look["kind"])
        cube(root, local(i, j, k), m, group)
    # a dark line along the stepped cut, laid on the front
    ink = flat("TK_ink", (48, 14, 20))
    for (i, j), k in front.items():
        if (i, j) in columns:
            continue
        p = local(i, j, k)
        for a, b in ((1, 0), (-1, 0), (0, 1)):
            if (i + a, j + b) in columns:
                size = (.34, .3, 1.02) if a else (1.02, .3, .34)
                o = box((p.x + a * .42 - size[0] / 2, p.y - .62, p.z + b * .42 - size[2] / 2), size, ink, bevel=.05)
                o.parent, o.pass_index = root, group
    removed = [(c, d["palette"][cells[c] - 1]) for c in sorted(gone)]
    mid = sum(mouth, Vector()) / len(mouth) if mouth else Vector((0, 0, h * .7))
    bpy.context.view_layer.update()
    return {"root": root, "unit": unit, "removed": removed, "mouth": root.matrix_world @ mid, "inner": inner, "local": local}


def chunk(toy, seed, at, turn, size=(3, 3, 2), group=3):
    """A still-joined piece of the missing corner, in its own colours, torn side showing the filling."""
    removed = {c: look for c, look in toy["removed"]}
    if not removed:
        return None
    rnd = random.Random(seed)
    start = rnd.choice(sorted(removed))
    root = pivot("Chunk", at, toy["unit"] * 1.1, turn, group)
    torn = filling(toy["inner"])
    for i in range(size[0]):
        for j in range(size[1]):
            for k in range(size[2]):
                c = min(removed, key=lambda r: (r[0] - start[0] - i) ** 2 + (r[1] - start[1] - j) ** 2 + (r[2] - start[2] - k) ** 2)
                look = removed[c]
                p = Vector((i - size[0] / 2 + .5, k - size[2] / 2 + .5, j - size[1] / 2 + .5))
                cube(root, p, torn if j == 0 else mat(look["color"], look["kind"]), group, gap=.07)
    return root
