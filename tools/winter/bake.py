"""Turns lists of boxes into a few light meshes, in one FBX with one small color sheet.

    lune run tools/winter/dump /tmp/pieces.json
    python3 tools/winter/bake.py /tmp/pieces.json <out folder> <name> [--lua src/shared/Models/WinterMeshes.luau]

Needs `pip install bpy numpy pillow`. Writes <name>.fbx (the sheet inside it), <name>.png and <name>.json;
--lua also writes where each mesh sits, for server/WinterMesh. Faces nobody can see (inside another box, or on
the floor) are left out, and a model past Roblox's 20,000 triangles is cut into slices, `<model>_1` and up.
The input is what tools/winter/pieces.luau writes, so any set of parts can go through here.
"""
import argparse
import json
import math
import os

import bpy
import numpy as np
from PIL import Image

LIMIT = 19000  # triangles in one mesh; Roblox takes 20,000
SHEET, CELL = 16, 32  # 256 colors, each a 32 pixel square so its neighbours never bleed in

BOX = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)])
BOX_FACES = [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
WEDGE = np.array([[-.5, -.5, -.5], [.5, -.5, -.5], [-.5, -.5, .5], [.5, -.5, .5], [-.5, .5, .5], [.5, .5, .5]])
WEDGE_FACES = [[0, 1, 3, 2], [2, 3, 5, 4], [0, 4, 5, 1], [0, 2, 4], [1, 5, 3]]


def cylinder(n=12):  # Roblox's lies along X
    ring = [(math.cos(2 * math.pi * i / n) / 2, math.sin(2 * math.pi * i / n) / 2) for i in range(n)]
    verts = np.array([[-.5, a, b] for a, b in ring] + [[.5, a, b] for a, b in ring])
    faces = [list(range(n))[::-1], list(range(n, 2 * n))]
    faces += [[i, (i + 1) % n, (i + 1) % n + n, i + n] for i in range(n)]
    return verts, faces


def ball(n=12, rows=8):
    verts = [[0, -.5, 0]]
    for r in range(1, rows):
        a = math.pi * r / rows
        verts += [[math.sin(a) * math.cos(2 * math.pi * i / n) / 2, -math.cos(a) / 2, math.sin(a) * math.sin(2 * math.pi * i / n) / 2] for i in range(n)]
    verts.append([0, .5, 0])
    faces = [[0, 1 + i, 1 + (i + 1) % n] for i in range(n)]
    for r in range(rows - 2):
        a = 1 + r * n
        faces += [[a + i, a + n + i, a + n + (i + 1) % n, a + (i + 1) % n] for i in range(n)]
    a = 1 + (rows - 2) * n
    faces += [[a + i, len(verts) - 1, a + (i + 1) % n] for i in range(n)]
    return np.array(verts), faces


SHAPES = {"Block": (BOX, BOX_FACES), "Wedge": (WEDGE, WEDGE_FACES), "Cylinder": cylinder(), "Ball": ball()}


def outward(verts, face):
    """The same corners, wound so the face looks away from the middle."""
    p = verts[face]
    normal = np.cross(p[1] - p[0], p[2] - p[0])
    return face if np.dot(normal, p.mean(0) - verts.mean(0)) > 0 else face[::-1]


SHAPES = {k: (v, [outward(v, f) for f in fs]) for k, (v, fs) in SHAPES.items()}


def solve(pieces):
    """[corners, color] of every face somebody could see."""
    size = np.array([p["size"] for p in pieces], float)
    frame = np.array([p["frame"] for p in pieces], float)
    at, rot = frame[:, :3], frame[:, 3:].reshape(-1, 3, 3)
    radius = np.linalg.norm(size, axis=1) / 2
    blocks = np.array([p["shape"] == "Block" for p in pieces])
    out = []
    for i, p in enumerate(pieces):
        verts, faces = SHAPES[p["shape"]]
        world = (verts * size[i]) @ rot[i].T + at[i]
        near = np.nonzero(blocks & (np.linalg.norm(at - at[i], axis=1) < radius + radius[i]))[0]
        near = near[near != i]
        for face in faces:
            corners = world[face]
            if corners[:, 1].max() < 0.06:
                continue
            if len(near):
                mid = corners.mean(0)
                ring = np.concatenate([corners, (corners + np.roll(corners, -1, 0)) / 2])
                points = np.concatenate([mid + (ring - mid) * 0.98, mid + (ring - mid) * 0.5, mid[None]])
                local = np.einsum("kji,pkj->pki", rot[near], points[:, None, :] - at[near][None])
                inside = (np.abs(local) < size[near][None] / 2 - 0.002).all(2)
                if inside.any(1).all():
                    continue
            out.append((corners, p["color"]))
    return out


def slices(faces):
    """Cuts a heavy model into level bands of about the same weight."""
    weight = [len(c) - 2 for c, _ in faces]
    parts = math.ceil(sum(weight) / LIMIT)
    if parts <= 1:
        return [faces]
    order = sorted(range(len(faces)), key=lambda i: faces[i][0][:, 1].mean())
    goal, out, run, used = sum(weight) / parts, [], [], 0
    for i in order:
        if used + weight[i] > goal and len(out) < parts - 1:
            out.append(run)
            run, used = [], 0
        run.append(faces[i])
        used += weight[i]
    return out + [run]


def palette(models):
    count = {}
    for faces in models.values():
        for _, c in faces:
            count[tuple(c)] = count.get(tuple(c), 0) + 1
    colors = list(count)
    strip = Image.new("RGB", (len(colors), 1))
    strip.putdata(colors)
    if len(colors) > SHEET * SHEET:
        strip = strip.quantize(SHEET * SHEET, method=Image.Quantize.MAXCOVERAGE, dither=Image.Dither.NONE).convert("RGB")
    final = list(strip.getdata())
    unique = sorted(set(final))
    sheet = Image.new("RGB", (SHEET * CELL, SHEET * CELL))
    spot = {}
    for n, c in enumerate(unique):
        x, y = n % SHEET, n // SHEET
        sheet.paste(c, (x * CELL, y * CELL, (x + 1) * CELL, (y + 1) * CELL))
        spot[c] = ((x + .5) / SHEET, 1 - (y + .5) / SHEET)
    return sheet, {c: spot[f] for c, f in zip(colors, final)}


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("pieces"), ask.add_argument("folder"), ask.add_argument("name")
    ask.add_argument("--lua")
    args = ask.parse_args()
    os.makedirs(args.folder, exist_ok=True)
    base = os.path.join(args.folder, args.name)
    models = {m["name"]: solve(m["pieces"]) for m in json.load(open(args.pieces)) if m["pieces"]}
    sheet, spot = palette(models)
    sheet.save(base + ".png")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    material = bpy.data.materials.new(args.name)
    material.use_nodes = True
    nodes = material.node_tree
    picture = nodes.nodes.new("ShaderNodeTexImage")
    picture.image = bpy.data.images.load(os.path.abspath(base + ".png"))
    nodes.links.new(picture.outputs["Color"], nodes.nodes["Principled BSDF"].inputs["Base Color"])

    rows = {}
    for model, faces in models.items():
        bands = slices(faces)
        for n, band in enumerate(bands):
            name = model if len(bands) == 1 else f"{model}_{n + 1}"
            points = np.concatenate([c for c, _ in band])
            low, high = points.min(0), points.max(0)
            middle = (low + high) / 2
            verts, polys, at = [], [], 0
            for corners, _ in band:
                # Roblox's Y is up; Blender's Z is
                verts += [(x, -z, y) for x, y, z in corners - middle]
                polys.append(tuple(range(at, at + len(corners))))
                at += len(corners)
            mesh = bpy.data.meshes.new(name)
            mesh.from_pydata(verts, [], polys)
            uv = mesh.uv_layers.new(name="UVMap")
            uv.data.foreach_set("uv", [v for corners, color in band for _ in corners for v in spot[tuple(color)]])
            mesh.materials.append(material)
            mesh.update()
            bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, mesh))
            triangles = sum(len(c) - 2 for c, _ in band)
            rows.setdefault(model, []).append({"name": name, "at": middle.round(4).tolist(), "size": (high - low).round(4).tolist(), "triangles": triangles})
            print(f"{name}: {triangles} triangles")

    # laid flat where they are modelled: Studio keeps the size, and the game puts each where it belongs
    bpy.ops.export_scene.fbx(filepath=base + ".fbx", axis_forward="-Z", axis_up="Y", apply_unit_scale=True, apply_scale_options="FBX_SCALE_ALL",
        bake_space_transform=True, object_types={"MESH"}, mesh_smooth_type="FACE", path_mode="COPY", embed_textures=True, add_leaf_bones=False, bake_anim=False)
    json.dump(rows, open(base + ".json", "w"), indent=1)
    if args.lua:
        with open(args.lua, "w") as f:
            f.write("-- Made by tools/winter/bake.py: where each winter mesh sits on its model's floor centre, and its size.\n")
            f.write("-- Don't edit; run the bake again (docs/reference/winter-props.md).\nreturn {\n")
            for model, list_ in rows.items():
                f.write(f"\t{model} = {{\n")
                for r in list_:
                    f.write("\t\t{ name = \"%s\", at = { %s }, size = { %s } },\n" % (r["name"], ", ".join(f"{v:g}" for v in r["at"]), ", ".join(f"{v:g}" for v in r["size"])))
                f.write("\t},\n")
            f.write("} :: { [string]: { { name: string, at: { number }, size: { number } } } }\n")


main()
