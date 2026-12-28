"""Builds <library>/library.blend from a finished hammer scene. The source file is only read.

blender -b <source.blend> --python make_library.py -- --library <folder>"""
import argparse
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path[:0] = [HERE, os.path.join(REPO, "art", "source")]
import toy  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
p = argparse.ArgumentParser()
p.add_argument("--library", required=True)
LIBRARY = os.path.abspath(p.parse_args(argv).library)
s = bpy.context.scene


def new(name, objects=()):
    c = bpy.data.collections.new(name)
    s.collection.children.link(c)
    for o in objects:
        for old in list(o.users_collection):
            old.objects.unlink(o)
        c.objects.link(o)
    c.asset_mark()
    return c


def tree(o):
    return [o, *o.children_recursive]


def top(o):
    while o.parent:
        o = o.parent
    return o.name.split(".")[0]


every = list(s.collection.all_objects)
for o in every:
    o.pass_index = 0
rig = bpy.data.objects["AvatarRig"]
hair = bpy.data.objects["Hair"]
hammer = bpy.data.objects["Hammer"]
camera = s.camera
lights = [o for o in every if o.type == "LIGHT" and top(o) not in ("bitelight", "breaklight")]
room, shot, broken, chunks = [], [], [], []
coins = [o for o in every if o.name == "Coin" or top(o) == "Coin"]
for o in every:
    if o in lights or o is camera or top(o) in ("AvatarRig", "Hammer", "Coin"):
        continue
    if top(o) == "DozerDino":
        broken.append(o)
    elif top(o) == "Chunk":
        chunks.append(o)
    elif top(o) in ("machine", "toy"):
        room.append(o)
    else:
        m = o.active_material.name if o.type == "MESH" and o.active_material else ""
        middle = o.matrix_world @ (sum((Vector(v) for v in o.bound_box), Vector()) / 8)
        loose = o.name.startswith("b.") and middle.z > .2 and middle.y < 8 and not m.startswith("ST_pad")
        if o.name.startswith(("ray", "contact", "bitelight", "breaklight")) or m.startswith("ST_pad") or loose:
            shot.append(o)
        else:
            room.append(o)

# one coin stays as the prototype, at the origin with radius 1
first = next(o for o in coins if o.type == "EMPTY" and o.children)
proto = list(first.children)
first.location, first.scale, first.rotation_euler = (0, -40, 0), (1, 1, 1), (0, 0, 0)
bpy.data.batch_remove([o for o in coins if o is not first and o not in proto] + shot)
for name in ("ST_hero",):
    c = bpy.data.collections.get(name)
    if c:
        bpy.data.collections.remove(c)

new("Rig", [rig, *(o for o in rig.children if o is not hair)])
new("Hair", [hair])
new("Hammer", tree(hammer))
new("Arcade", room)
new("Lights", lights)
new("Camera", [camera])
new("Coin_proto", [first, *proto])
new("DinoToy_broken", broken)
new("Chunks_sample", chunks)

# the whole toy, loaded by the same script that loads any toy
before = set(s.collection.all_objects)
toy.build(os.path.join(REPO, "src", "shared", "Toys", "dozer_dino.json"), (0, -40, 0), 5.0)
new("DinoToy_whole", [o for o in s.collection.all_objects if o not in before])


def puffs():
    """Our own hair: a voxel cap with two round puffs, built round the rig's head."""
    centre = bpy.data.objects["Head"].data
    V = [v.co for v in centre.vertices]
    mid = sum(V, Vector()) / len(V)
    mid = Vector(((min(v.x for v in V) + max(v.x for v in V)) / 2, (min(v.y for v in V) + max(v.y for v in V)) / 2,
                  (min(v.z for v in V) + max(v.z for v in V)) / 2))
    rx = (max(v.x for v in V) - min(v.x for v in V)) / 2
    rz = (max(v.z for v in V) - min(v.z for v in V)) / 2
    cell = rx / 5
    bm = bmesh.new()

    def add(p):
        made = bmesh.ops.create_cube(bm, size=cell * 1.02)
        bmesh.ops.translate(bm, verts=made["verts"], vec=p)

    n = 14
    for i in range(-n, n + 1):
        for j in range(-n, n + 1):
            for k in range(-n, n + 1):
                d = Vector((i, j, k)) * cell
                cap = 1.0 <= math.hypot(d.x / rx, d.y / rx) ** 2 + (d.z / rz) ** 2 * .9 < 1.5
                face = d.y < -rx * .45 and d.z < rz * .62
                if cap and not face and (d.z > rz * .05 or d.y > rx * .2) and d.z > -rz * .45:
                    add(mid + d)
                elif any((d - Vector((sx * rx * .95, rx * .12, rz * 1.12))).length < rx * .56 for sx in (-1, 1)):
                    add(mid + d)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=cell * .03)
    me = bpy.data.meshes.new("Hair_puffs")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(toy.flat("TK_hair_puffs", (48, 30, 74), .55))
    o = bpy.data.objects.new("Hair_puffs", me)
    s.collection.objects.link(o)
    g = o.vertex_groups.new(name="Head")
    g.add(range(len(me.vertices)), 1.0, "REPLACE")
    o.modifiers.new("rig", "ARMATURE").object = rig
    o.parent = rig
    o.modifiers.new("soft", "BEVEL").width = cell * .12
    return o


# built in the rest pose, so the armature can carry it anywhere
for bone in rig.pose.bones:
    bone.matrix_basis.identity()
bpy.context.view_layer.update()
new("Hair_puffs", [puffs()])

text = bpy.data.texts.new("outline_setup")
text.write("Lines are drawn after the render by thumbkit/outline.py.\n"
           "pass_index: 1 player and tool, 2 toy, 3 big chunks, 4 small cubes, 9 coins.\n")
for coll_ in ("Outline",):
    new(coll_)
bpy.ops.outliner.orphans_purge(do_recursive=True)
os.makedirs(LIBRARY, exist_ok=True)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(LIBRARY, "library.blend"), compress=True)
print("LIBRARY", [(c.name, len(c.all_objects)) for c in s.collection.children])
