"""Winter meshes: one snowflake and three bunches of icicles, each a single mesh of one color.

    pip install bpy numpy
    python3 tools/winter/meshes.py <out folder>

Writes winter_flake.fbx, winter_icicles_1..3.fbx and sizes.json. 1 unit is 1 stud. In Studio each mesh is saved as
assets/models/<name>.rbxm; WinterKit then uses it in place of its parts (docs/areas/winter.md).
The flake is 4 studs across and faces Z. A bunch is 4 studs wide and its top middle is what it hangs by.
"""
import json
import math
import os
import random
import sys

import bpy
from mathutils import Matrix

Z_AXIS = "Y"  # Blender's Y is Roblox's depth


def box(size, frame):
    """A box of `size` (across, deep, tall), placed by `frame`, as vertices and faces."""
    corners = [frame @ Matrix.Translation((x * size[0] / 2, y * size[1] / 2, z * size[2] / 2)).to_translation()
               for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    return corners, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]


def move(x=0.0, y=0.0, z=0.0):
    return Matrix.Translation((x, y, z))


def turn(degrees, axis=Z_AXIS):
    return Matrix.Rotation(math.radians(degrees), 4, axis)


def mesh(name, boxes, bevel):
    points, faces = [], []
    for size, frame in boxes:
        corners, sides = box(size, frame)
        faces += [tuple(i + len(points) for i in side) for side in sides]
        points += corners
    data = bpy.data.meshes.new(name)
    data.from_pydata(points, [], faces)
    thing = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(thing)
    edge = thing.modifiers.new("edge", "BEVEL")
    edge.width, edge.segments, edge.limit_method = bevel, 1, "NONE"
    bpy.context.view_layer.objects.active = thing
    bpy.ops.object.select_all(action="DESELECT")
    thing.select_set(True)
    bpy.ops.object.modifier_apply(modifier="edge")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return thing


def flake():
    u = 4 / 17  # a voxel
    out = []
    for i in range(6):
        arm = turn(30 + i * 60)
        out.append(((u * 8.1, u * (0.9 + i * 0.03), u), arm @ move(x=u * 4.05)))
        out.append(((u * 1.5, u * 1.25, u * 1.5), arm @ move(x=u * 7.75) @ turn(45)))  # a diamond at the tip
        for side in (-1, 1):
            for far, long, deep in ((2.6, 1.7, 0.74), (4.3, 2.7, 0.8), (6, 1.7, 0.74)):
                out.append(((u * long, u * deep, u * 0.8), arm @ move(x=u * far) @ turn(side * 60) @ move(x=u * (long / 2 + 0.25))))
        # a six-sided ring round the middle
        out.append(((u * 2.15, u * 0.68, u * 0.62), turn(i * 60) @ move(z=u * 1.75)))
    return out


def icicles(seed):
    dice = random.Random(seed)
    out = []
    x = -1.9
    side = 1
    longest = 0
    spots = []
    while x < 1.9:
        spots.append(x)
        x += dice.uniform(0.32, 0.52)
    peak = dice.uniform(-0.9, 0.9)
    for x in spots:
        tall = max(0.45, 3 * math.exp(-((x - peak) / 1.15) ** 2) * dice.uniform(0.65, 1) + dice.uniform(0.1, 0.5))
        if abs(x - peak) < 0.3:
            tall = 3
        longest = max(longest, tall)
        wide = min(0.62, 0.22 + tall * 0.13)
        side = -side
        spot = move(x, side * dice.uniform(0.03, 0.13)) @ turn(dice.uniform(-35, 35), "Z")
        y, steps = 0.0, 3 if tall < 1.2 else 5
        shares = [1.0 / (i + 2.2) for i in range(steps)][::-1] if steps == 3 else [0.14, 0.19, 0.22, 0.23, 0.22]
        total = sum(shares)
        for i, share in enumerate(shares):
            block = tall * share / total
            w = wide * (1 - i / steps) ** 0.8
            out.append(((w, w, block + 0.02), spot @ move(dice.uniform(-0.02, 0.02), 0, y - block / 2)))
            y -= block
    # the crust of ice they grow from, in uneven lengths
    x = -2.0
    n = 0
    while x < 1.98:
        long = min(dice.uniform(0.5, 1.1), 2.0 - x)
        n += 1
        out.append(((long, 0.62 + 0.05 * (n % 3), dice.uniform(0.14, 0.26)), move(x + long / 2, 0, -0.07)))
        x += long
    return out


def main(folder):
    os.makedirs(folder, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "NONE"
    sizes = {}
    made = [mesh("winter_flake", flake(), 0.025)] + [mesh(f"winter_icicles_{i}", icicles(i * 7), 0.018) for i in (1, 2, 3)]
    for thing in made:
        low = [min(v.co[k] for v in thing.data.vertices) for k in range(3)]
        high = [max(v.co[k] for v in thing.data.vertices) for k in range(3)]
        thing.data.calc_loop_triangles()
        sizes[thing.name] = {
            "size": [round(high[k] - low[k], 4) for k in (0, 2, 1)],
            "middle": [round((high[k] + low[k]) / 2, 4) for k in (0, 2, 1)],
            "triangles": len(thing.data.loop_triangles),
        }
        bpy.ops.object.select_all(action="DESELECT")
        thing.select_set(True)
        bpy.ops.export_scene.fbx(filepath=f"{folder}/{thing.name}.fbx", use_selection=True, apply_scale_options="FBX_SCALE_UNITS",
                                 axis_forward="Z", axis_up="Y", bake_anim=False, mesh_smooth_type="FACE")
    with open(f"{folder}/sizes.json", "w") as f:
        json.dump(sizes, f, indent=1)
    print(json.dumps(sizes, indent=1))

    # a picture of all four, to look at before anyone imports them
    scene = bpy.context.scene
    for i, thing in enumerate(made):
        thing.location = ((i % 2) * 5.2, 0, -(i // 2) * 4.6 + (1.4 if i else 0))
        paint = bpy.data.materials.new(thing.name)
        paint.use_nodes = True
        shade = paint.node_tree.nodes["Principled BSDF"]
        shade.inputs["Base Color"].default_value = (0.32, 0.68, 1, 1) if i == 0 else (0.62, 0.84, 1, 1)
        shade.inputs["Roughness"].default_value = 0.25
        thing.data.materials.append(paint)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.rotation_euler = 4, (0.8, 0.2, 0.5)
    scene.collection.objects.link(sun)
    scene.world = bpy.data.worlds.new("dark")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.05, 0.12, 1)
    eye = bpy.data.objects.new("eye", bpy.data.cameras.new("eye"))
    eye.data.type, eye.data.ortho_scale = "ORTHO", 11.5
    eye.location, eye.rotation_euler = (2.6 + 3, 19, -2.2 + 3), (math.radians(81), 0, math.radians(171))
    scene.collection.objects.link(eye)
    scene.camera = eye
    scene.render.engine, scene.cycles.samples = "CYCLES", 24
    scene.render.resolution_x, scene.render.resolution_y = 1100, 900
    scene.render.filepath = f"{folder}/preview.png"
    bpy.ops.render.render(write_still=True)


main(sys.argv[1])
