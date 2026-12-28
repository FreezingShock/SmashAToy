"""A posable, glossy Roblox-style test dummy for store art, with drawn faces.
Local frame: x right, z up, front is -y, about 5.4 tall, feet on z = 0."""
import math, os, tempfile
import bpy, bmesh
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw, ImageFilter
from render import lin

SHELL = (200, 203, 212)


def blob(size, n=4.0, cuts=20, taper=0.0):
    """A soft-cornered box (superellipsoid). `taper` narrows the bottom."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2)
    bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=cuts, use_grid_fill=True)
    for v in bm.verts:
        d = v.co.normalized()
        p = d / (sum(abs(c) ** n for c in d) ** (1 / n))
        k = 1 - taper * (1 - p.z) / 2
        v.co = (p.x * size[0] / 2 * k, p.y * size[1] / 2 * k, p.z * size[2] / 2)
    me = bpy.data.meshes.new("blob")
    bm.to_mesh(me)
    bm.free()
    for f in me.polygons:
        f.use_smooth = True
    return me


def vinyl(name, rgb, image=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin(rgb), 1)
    b.inputs["Roughness"].default_value = .3
    b.inputs["Coat Weight"].default_value = .6
    b.inputs["Coat Roughness"].default_value = .08
    if image:  # a face stays readable under a bright light
        b.inputs["Coat Weight"].default_value, b.inputs["Roughness"].default_value = .12, .45
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(image)
        tex.extension = "CLIP"
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.inputs[6].default_value = (*lin(rgb), 1)
        nt.links.new(tex.outputs["Alpha"], mix.inputs[0])
        nt.links.new(tex.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    return m


def face(kind, look=(0, 0)):
    """Draws a face on a clear square and returns its file. kinds: scream, thrill, yell."""
    S = 1536
    im = Image.new("RGBA", (S, S), (20, 18, 30, 0))
    d = ImageDraw.Draw(im)
    ink, w = (20, 18, 30, 255), S // 60
    P = lambda *pts: [(x * S, y * S) for x, y in pts]

    def curve(a, b, c, steps=30):
        return [tuple((1 - t) ** 2 * p + 2 * t * (1 - t) * q + t * t * r for p, q, r in zip(a, b, c))
                for t in (i / steps for i in range(steps + 1))]

    def stroke(points, width):
        pts = P(*points)
        n = len(pts)
        for i, (x, y) in enumerate(pts):  # round brush, thinner at both ends
            r = width * S / 2 * (.45 + .55 * math.sin(math.pi * i / (n - 1)))
            d.ellipse((x - r, y - r, x + r, y + r), fill=ink)

    wide = {"scream": (.135, .15), "thrill": (.13, .15), "yell": (.13, .105)}[kind]
    for s in (-1, 1):
        cx, cy = .5 + s * .2, .40
        rx, ry = wide
        d.ellipse([v * S for v in (cx - rx, cy - ry, cx + rx, cy + ry)], fill=ink)
        k = .018
        d.ellipse([v * S for v in (cx - rx + k, cy - ry + k * 1.4, cx + rx - k, cy + ry - k)], fill=(255, 255, 255, 255))
        pr = {"scream": .042, "thrill": .075, "yell": .055}[kind]
        px, py = cx + look[0] * .06 - s * .012, cy + .01 + look[1] * .06
        d.ellipse([v * S for v in (px - pr, py - pr, px + pr, py + pr)], fill=ink)
        g = pr * .36
        d.ellipse([v * S for v in (px - pr * .35 - g, py - pr * .4 - g, px - pr * .35 + g, py - pr * .4 + g)], fill=(255, 255, 255, 255))
        X = lambda v: .5 + s * v
        if kind == "scream":
            stroke(curve((X(.05), .145), (X(.17), .15), (X(.36), .265)), .05)
            stroke(curve((X(.11), .585), (X(.2), .615), (X(.3), .575)), .014)
        elif kind == "thrill":
            stroke(curve((X(.07), .19), (X(.2), .09), (X(.36), .2)), .05)
        else:
            stroke(curve((X(.05), .32), (X(.16), .25), (X(.36), .19)), .062)
    if kind == "scream":
        mouth = curve((.31, .92), (.23, .59), (.5, .6)) + curve((.5, .6), (.77, .59), (.69, .92)) + curve((.69, .92), (.5, .99), (.31, .92))
    else:
        mouth = curve((.22, .62), (.5, .69), (.78, .62)) + curve((.78, .62), (.77, .95), (.5, .95)) + curve((.5, .95), (.23, .95), (.22, .62))
    m = Image.new("L", (S, S))
    ImageDraw.Draw(m).polygon(P(*mouth), fill=255)
    im.paste(Image.new("RGBA", (S, S), ink), (0, 0), m)
    inner = m.filter(ImageFilter.MinFilter(9)).resize((S // 4, S // 4)).filter(ImageFilter.MinFilter(9)).resize((S, S))
    art = Image.new("RGBA", (S, S), (122, 16, 38, 255))
    a = ImageDraw.Draw(art)
    a.ellipse([v * S for v in (.33, .82, .67, 1.08)], fill=(255, 92, 110, 255))
    teeth = .7 if kind == "scream" else .735
    a.rectangle((0, 0, S, teeth * S), fill=(255, 255, 255, 255))
    im.paste(art, (0, 0), inner)
    f = tempfile.NamedTemporaryFile(suffix=".png", delete=False).name
    im.save(f)
    return f


# offsets from the shoulder or hip: (elbow or knee, hand or foot), left is the viewer's right
POSES = {
    "stand": dict(armR=((-.35, 0, -.8), (-.45, -.3, -1.7)), armL=((.35, 0, -.8), (.45, -.3, -1.7)),
                  legR=((-.05, 0, -.95), (-.1, 0, -1.8)), legL=((.05, 0, -.95), (.1, 0, -1.8))),
    "run": dict(armR=((-.75, -.1, -.45), (-1.0, -.75, .5)), armL=((.7, .45, -.55), (1.15, -.2, -1.15)),
                legR=((-.05, -1.0, -.3), (-.1, -1.15, -1.45)), legL=((.1, .35, -1.0), (.12, 1.45, -1.1)), lean=14),
    "run2": dict(armR=((-.7, .45, -.55), (-1.15, -.2, -1.15)), armL=((.8, -.1, -.3), (1.1, -.7, .7)),
                 legR=((-.1, .35, -1.0), (-.12, 1.45, -1.1)), legL=((.05, -1.0, -.3), (.1, -1.15, -1.45)), lean=14),
}


def dummy(pose="stand", mood="scream", look=(0, 0), head=(0, 0, 0), lean=None, color=SHELL, big=1.28):
    """Adds one dummy at the origin. `head` = (nod, tilt, turn) degrees. Wrap in store.group to place it."""
    pose = dict(POSES[pose]) if isinstance(pose, str) else dict(pose)
    tilt = pose.get("lean", 0) if lean is None else lean
    skin = vinyl("skin", color)
    hip = Vector((0, 0, 1.95))
    T = Matrix.Translation(hip) @ Matrix.Rotation(math.radians(tilt), 4, "X") @ Matrix.Rotation(math.radians(pose.get("side", 0)), 4, "Y")
    parts = []

    def put(me, m):
        o = bpy.data.objects.new("part", me)
        me.materials.append(skin)
        bpy.context.collection.objects.link(o)
        o.matrix_world = m
        parts.append(o)
        return o

    def bone(a, b, w, d):
        v = b - a
        put(blob((w, d, v.length + w * .72), 3.4, 12), Matrix.Translation((a + b) / 2) @ v.to_track_quat("Z", "Y").to_matrix().to_4x4())

    put(blob((1.75, .98, 2.0), 4.2, 20, .2), T @ Matrix.Translation((0, 0, .98)))
    put(blob((1.42, .9, .7), 4), T @ Matrix.Translation((0, 0, .1)))
    for s, side in ((-1, "R"), (1, "L")):
        sh = T @ Vector((s * .92, 0, 1.6))
        e, h = (sh + Vector(v) for v in pose["arm" + side])
        bone(sh, e, .68, .68)
        bone(e, h, .62, .62)
        way = (h - e).normalized()
        q = way.to_track_quat("Z", "Y").to_matrix().to_4x4()
        put(blob((.74, .62, .8), 3.2, 12), Matrix.Translation(h + way * .28) @ q)
        thumb = Matrix.Translation(h + way * .3) @ q @ Matrix.Translation((-s * .4, -.05, .0)) @ Matrix.Rotation(math.radians(-s * 28), 4, "Y")
        put(blob((.28, .3, .52), 2.8, 8), thumb)
        hp = hip + Vector((s * .43, 0, 0))
        k, f = (hp + Vector(v) for v in pose["leg" + side])
        bone(hp, k, .8, .84)
        bone(k, f, .74, .78)
        way = (f - k).normalized()
        q = way.to_track_quat("Z", "Y").to_matrix().to_4x4()
        toe = Vector((0, -1, 0)) - way * way.dot(Vector((0, -1, 0)))
        toe = toe.normalized() if toe.length > .1 else Vector((0, 0, 1))
        put(blob((.8, .8, .5), 3.6, 12), Matrix.Translation(f + way * .25 + toe * .13) @ q)
    bpy.context.view_layer.update()
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    body = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    r = body.modifiers.new("r", "REMESH")
    r.mode, r.voxel_size, r.use_smooth_shade = "VOXEL", .04, True
    sm = body.modifiers.new("s", "SMOOTH")
    sm.factor, sm.iterations = .5, 7
    body.select_set(False)
    w, h = 1.5 * big, 1.32 * big
    me = blob((w, 1.32 * big, h), 3.7, 28)
    me.materials.append(vinyl("face" + mood, color, face(mood, look)))
    uv = me.uv_layers.new()
    for loop in me.loops:
        p = me.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = (p.x / (w * 1.04) + .5, p.z / (h * 1.0) + .5) if p.y < -.05 else (-5, -5)
    o = bpy.data.objects.new("head", me)
    bpy.context.collection.objects.link(o)
    H = Matrix.Rotation(math.radians(head[2]), 4, "Z") @ Matrix.Rotation(math.radians(head[0]), 4, "X") @ Matrix.Rotation(math.radians(head[1]), 4, "Y")
    o.matrix_world = Matrix.Translation(T @ Vector((0, 0, 1.92))) @ H @ Matrix.Translation((0, 0, h * .47))
    bpy.context.view_layer.update()
    return o
