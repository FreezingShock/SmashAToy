"""Previews of the catalogued models, built from the same parts the game uses.
  lune run tools/dump_models /tmp/models.json
  python art/source/machines.py /tmp/models.json art/previews [exterior|interior|one <id>]"""
import json, math, sys, bpy, bmesh
from mathutils import Matrix, Vector
from render import reset, mat, sun, area, camera, render, lin

# Roblox (x right, y up, z toward the front) -> Blender (x, -z, y)
AXES = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

def material(part):
    rgb, kind, t = part["color"], part.get("material", "SmoothPlastic"), part.get("transparency", 0)
    if t >= 0.6:  # glass panes and faint light shafts
        name = f"clear{rgb}{kind}{t}"
        if name in bpy.data.materials: return bpy.data.materials[name]
        m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial"); mix = nt.nodes.new("ShaderNodeMixShader")
        tr = nt.nodes.new("ShaderNodeBsdfTransparent")
        other = nt.nodes.new("ShaderNodeEmission" if kind == "Neon" else "ShaderNodeBsdfGlossy")
        other.inputs[0].default_value = (*lin(rgb), 1)
        if kind != "Neon": other.inputs["Roughness"].default_value = 0.03
        mix.inputs[0].default_value = 1 - t if kind == "Neon" else 0.06
        nt.links.new(tr.outputs[0], mix.inputs[1]); nt.links.new(other.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs[0]); return m
    if kind == "Neon": return mat(rgb, "Neon") if part["name"] in ("Sun", "HaloBead", "Orb") else mat(rgb, "Gem")
    return mat(rgb, {"Metal": "Metal", "Glass": "Glass", "Fabric": "Rubber", "Wood": "Trim",
                     "WoodPlanks": "Trim", "Slate": "Rubber", "Marble": "Plastic"}.get(kind, "Plastic"))

def mesh(shape, size):
    bm = bmesh.new()
    if shape == "Ball":
        bmesh.ops.create_icosphere(bm, subdivisions=3, radius=size[0] / 2)
    elif shape == "Cylinder":  # length along local X, like Roblox
        bmesh.ops.create_cone(bm, cap_ends=True, segments=28, radius1=size[1] / 2, radius2=size[1] / 2,
                              depth=size[0], matrix=Matrix.Rotation(math.pi / 2, 4, "Y"))
    else:
        bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=size, verts=bm.verts)
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(0.06, min(size) * 0.25), segments=2, affect="EDGES", profile=0.5)
    me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free()
    return me

def link(o):
    bpy.context.collection.objects.link(o); return o

def add(model, at=(0, 0, 0), skip=()):
    for p in model["parts"]:
        if p.get("transparency", 0) >= 1 or p["name"] in skip: continue
        x, y, z = p["pos"]; sx, sy, sz = p["size"]
        r = Matrix((p["matrix"][0:3], p["matrix"][3:6], p["matrix"][6:9]))
        shape = p.get("shape")
        # mesh in the part's own Roblox axes, then carried into Blender axes
        me = mesh(shape, (sx, sy, sz)); me.transform((AXES @ r).to_4x4()); me.materials.append(material(p))
        if shape:
            for f in me.polygons: f.use_smooth = shape == "Ball"
        o = link(bpy.data.objects.new(p["name"], me))
        o.location = Vector(at) + AXES @ Vector((x, y, z))
        if p.get("text"):
            c = bpy.data.curves.new("t", "FONT"); c.body = p["text"]; c.align_x = c.align_y = "CENTER"
            c.font = bpy.data.fonts.load(FONT, check_existing=True)
            c.size = min(sy * 0.62, sx / (len(p["text"]) * 0.74)); c.materials.append(mat(p["textColor"], "Gem"))
            t = link(bpy.data.objects.new("t", c))
            t.location = Vector(at) + AXES @ Vector((x, y, z + sz / 2 + 0.03)); t.rotation_euler = (math.pi / 2, 0, 0)
        if p.get("light"):
            l = bpy.data.lights.new("l", "POINT"); l.energy = p["light"] * 9; l.color = lin(p["color"]); l.shadow_soft_size = 0.4
            link(bpy.data.objects.new("l", l)).location = Vector(at) + AXES @ Vector((x, y - 0.3, z + 0.3))

def stage(samples):
    s = reset((34, 28, 66), 0.7); s.cycles.samples = samples
    sun((48, 0, 30), 2.2, (1, 0.93, 0.85)); sun((55, 0, -55), 0.8, (0.65, 0.75, 1))
    floor = {"name": "Floor", "size": [400, 1, 400], "pos": [0, -0.55, 0], "color": [58, 52, 92],
             "matrix": [1, 0, 0, 0, 1, 0, 0, 0, 1]}
    add({"parts": [floor]})

def one(model, out, interior, w=760, h=1000):
    stage(32)
    # the interior view takes the front glass off and moves in on the display
    add(model, skip=("Window", "GlassFront") if interior else ())
    if interior:
        camera((-0.9, 0, 7.3), 25, 8, 6, 80)
    else:
        area((-12, -14, 18), (0, 0, 8), 1200, 6, (1, 0.7, 0.9)); area((14, -6, 14), (0, 0, 8), 1400, 5, (0.55, 0.8, 1))
        camera((0, 0, 8.8), 66, 24, 9, 80)
    render(out, w, h)

def sheet(files, models, title, out, cell=(380, 500)):
    from PIL import Image, ImageDraw, ImageFont
    cols = 4; rows = math.ceil(len(files) / cols); cw, ch = cell
    img = Image.new("RGB", (cw * cols, ch * rows + 90), (24, 21, 45)); g = ImageDraw.Draw(img)
    g.text((24, 24), title, font=ImageFont.truetype(FONT, 38), fill=(255, 255, 255))
    for i, (f, m) in enumerate(zip(files, models)):
        x, y = (i % cols) * cw, 90 + (i // cols) * ch
        img.paste(Image.open(f).convert("RGB").resize((cw, ch), Image.LANCZOS), (x, y))
        g.text((x + cw / 2, y + ch - 26), f"{m['rarity']}  ·  {m['name']}", font=ImageFont.truetype(FONT, 21),
               fill=(255, 255, 255), anchor="mm", stroke_width=3, stroke_fill=(20, 14, 40))
    img.save(out)

if __name__ == "__main__":
    data, out = sys.argv[1], sys.argv[2]
    models = json.load(open(data))
    mode = sys.argv[3] if len(sys.argv) > 3 else "all"
    vending = [m for m in models if m.get("rarity")]
    if mode == "one":
        m = next(m for m in models if m["id"] == sys.argv[4])
        one(m, f"/tmp/{m['id']}.png", False); one(m, f"/tmp/{m['id']}-in.png", True)
    else:
        for interior, name, title in ((False, "vending-exteriors", "Vending machines: outside"),
                                      (True, "vending-interiors", "Vending machines: inside")):
            if mode not in ("all", "interior" if interior else "exterior"): continue
            files = []
            for m in vending:
                f = f"/tmp/{m['id']}{'-in' if interior else ''}.png"; one(m, f, interior); files.append(f)
            sheet(files, vending, title, f"{out}/{name}.png")
