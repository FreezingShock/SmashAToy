"""Cycles renders of toy JSON files. Run: python render.py <toy.json> <out.png> [size] [azimuth]"""
import bpy, json, math, sys
from mathutils import Vector

def lin(c): return tuple(((x/255)/12.92 if x/255 <= 0.04045 else (((x/255)+0.055)/1.055)**2.4) for x in c)

def mat(rgb, kind="Plastic"):
    key = f"{kind}{rgb}"
    if key in bpy.data.materials: return bpy.data.materials[key]
    m = bpy.data.materials.new(key); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    col = (*lin(rgb), 1)
    b.inputs["Base Color"].default_value = col
    b.inputs["Roughness"].default_value = {"Metal":0.28,"Rubber":0.75,"Glass":0.08,"Gem":0.05,"Trim":0.45}.get(kind,0.35)
    if kind == "Metal": b.inputs["Metallic"].default_value = 0.85
    if kind in ("Glass","Gem","Neon"):
        b.inputs["Emission Color"].default_value = col
        b.inputs["Emission Strength"].default_value = {"Glass":0.35,"Gem":1.2,"Neon":3.0}[kind]
    return m

_mesh = {}
def box(pos, size, material, bevel=0.07, gap=0.0):
    """Box from min corner, in Blender coordinates."""
    s = tuple(round(v-gap, 3) for v in size)
    key = (s, bevel)
    if key not in _mesh:
        hx,hy,hz = (v/2 for v in s)
        vs=[(x,y,z) for x in (-hx,hx) for y in (-hy,hy) for z in (-hz,hz)]
        fs=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
        me=bpy.data.meshes.new("b"); me.from_pydata(vs,[],fs); me.materials.append(None); _mesh[key]=me
    o = bpy.data.objects.new("b", _mesh[key]); bpy.context.collection.objects.link(o)
    o.location = [p+v/2 for p,v in zip(pos,size)]
    o.material_slots[0].link = "OBJECT"; o.material_slots[0].material = material
    if bevel:
        mod=o.modifiers.new("bv","BEVEL"); mod.width=bevel; mod.segments=2
    return o

def add_toy(path, origin=(0,0,0), scale=1.0):
    """One beveled cube per surface voxel, toy centred on origin (x,y), standing on origin z.
    Toy (x right, y up, z back) maps to Blender (x, y=z, z=y)."""
    d = json.load(open(path)); W,H,D = d["grid"]
    cells = {}
    for x,y,z,w,h,dp,c in d["blocks"]:
        for i in range(x,x+w):
            for j in range(y,y+h):
                for k in range(z,z+dp): cells[i,j,k]=c
    for (i,j,k),c in cells.items():
        if all((i+a,j+b,k+e) in cells for a,b,e in ((1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1))): continue
        p = d["palette"][c-1]
        box((origin[0]+(i-W/2)*scale, origin[1]+(k-D/2)*scale, origin[2]+j*scale), (scale,)*3, mat(p["color"],p["kind"]), bevel=0.07*scale, gap=0.015*scale)
    return d

def reset(bg=(30,26,56), strength=1.0):
    bpy.ops.wm.read_factory_settings(use_empty=True); _mesh.clear()
    bpy.ops.preferences.addon_enable(module="cycles")
    s = bpy.context.scene; s.render.engine = "CYCLES"
    s.cycles.samples = 40; s.cycles.use_denoising = True; s.cycles.max_bounces = 4
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes=True
    n = w.node_tree.nodes["Background"]; n.inputs[0].default_value=(*lin(bg),1); n.inputs[1].default_value=strength
    s.view_settings.view_transform = "Standard"
    return s

def sun(rot, energy, color=(1,1,1), angle=20):
    l=bpy.data.lights.new("s","SUN"); l.energy=energy; l.color=color; l.angle=math.radians(angle)
    o=bpy.data.objects.new("s",l); bpy.context.collection.objects.link(o); o.rotation_euler=[math.radians(a) for a in rot]

def area(pos, target, energy, size, color=(1,1,1)):
    l=bpy.data.lights.new("a","AREA"); l.energy=energy; l.size=size; l.color=color
    o=bpy.data.objects.new("a",l); bpy.context.collection.objects.link(o); o.location=pos
    o.rotation_euler=(Vector(target)-Vector(pos)).to_track_quat("-Z","Y").to_euler()

def camera(target, dist, az, el, lens=80):
    """az 0 looks at the front (-Z face of the toy)."""
    cam=bpy.data.cameras.new("c"); cam.lens=lens
    o=bpy.data.objects.new("c",cam); bpy.context.collection.objects.link(o)
    a,e=math.radians(az),math.radians(el); t=Vector(target)
    o.location=t+Vector((math.sin(a)*math.cos(e), -math.cos(a)*math.cos(e), math.sin(e)))*dist
    o.rotation_euler=(t-o.location).to_track_quat("-Z","Y").to_euler()
    bpy.context.scene.camera=o
    return o

def render(out, w, h, transparent=False):
    s=bpy.context.scene; s.render.resolution_x=w; s.render.resolution_y=h
    s.render.film_transparent=transparent; s.render.filepath=out
    bpy.ops.render.render(write_still=True)

def icon(path, out, size=640, az=32, el=20):
    reset((150,160,200), 0.55)
    d = add_toy(path)
    sun((45,0,35), 2.6, (1,0.95,0.88)); sun((60,0,-60), 0.8, (0.7,0.8,1)); sun((-50,0,160), 1.8, (0.85,0.75,1))
    W,H,D = d["grid"]; r = math.sqrt(W*W+H*H+D*D)
    camera((0,0,H/2), r*2.25, az, el)
    render(out, size, size, True)

if __name__ == "__main__":
    a = sys.argv
    icon(a[1], a[2], int(a[3]) if len(a)>3 else 640, float(a[4]) if len(a)>4 else 32)
