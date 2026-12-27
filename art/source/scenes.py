"""Claw machine, store and key art. Run: python scenes.py <claw|store|smash|export> <toys dir> <out dir>"""
import bpy, bmesh, math, sys, random, json, os
from mathutils import Vector, Matrix
from render import *

PAL = {"body":(123,75,224),"trim":(255,79,176),"gold":(255,194,58),"teal":(31,167,160),"cream":(255,233,194),"dark":(43,49,66),
       "steel":(154,167,184),"neon":(53,242,208),"white":(244,246,255),"red":(226,61,78),"floor":(58,52,92),"floor2":(70,63,108),"wall":(40,34,72),"wood":(140,90,59),"green":(87,184,74),"blue":(79,139,255)}
def M(name, kind="Plastic"): return mat(PAL[name], kind)

def glassmat():
    if "pane" in bpy.data.materials: return bpy.data.materials["pane"]
    m=bpy.data.materials.new("pane"); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear()
    out=nt.nodes.new("ShaderNodeOutputMaterial"); mix=nt.nodes.new("ShaderNodeMixShader"); tr=nt.nodes.new("ShaderNodeBsdfTransparent"); gl=nt.nodes.new("ShaderNodeBsdfGlossy")
    tr.inputs[0].default_value=(0.93,0.97,1,1); gl.inputs["Roughness"].default_value=0.02; mix.inputs[0].default_value=0.07
    nt.links.new(tr.outputs[0],mix.inputs[1]); nt.links.new(gl.outputs[0],mix.inputs[2]); nt.links.new(mix.outputs[0],out.inputs[0]); return m

def tag(o, group): o["group"]=group; return o
def B(group, cx,cy,cz, sx,sy,sz, m, bev=0.12, rot=None):
    o=box((cx-sx/2,cy-sy/2,cz-sz/2),(sx,sy,sz),m,bevel=bev)
    if rot: o.rotation_euler=rot
    return tag(o,group)

def cyl(group, c, r, h, m, axis="z", seg=20):
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=seg,radius1=r,radius2=r,depth=h)
    me=bpy.data.meshes.new("c"); bm.to_mesh(me); bm.free(); me.materials.append(m)
    o=bpy.data.objects.new("c",me); bpy.context.collection.objects.link(o); o.location=c
    if axis=="x": o.rotation_euler=(0,math.pi/2,0)
    if axis=="y": o.rotation_euler=(math.pi/2,0,0)
    return tag(o,group)

def rod(group, a, b, t, m):
    a,b=Vector(a),Vector(b); d=b-a
    o=box((-t/2,-t/2,-d.length/2),(t,t,d.length),m,bevel=t*0.2); o.location=(a+b)/2
    o.rotation_euler=d.to_track_quat("Z","Y").to_euler(); return tag(o,group)

def text(s, pos, size, m, extrude=0.08):
    c=bpy.data.curves.new("t","FONT"); c.body=s; c.size=size; c.align_x="CENTER"; c.align_y="CENTER"; c.extrude=extrude
    c.font=bpy.data.fonts.load("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", check_existing=True)
    o=bpy.data.objects.new("t",c); bpy.context.collection.objects.link(o); o.location=pos; o.rotation_euler=(math.pi/2,0,0); c.materials.append(m); return o

def toy(toys, name, pos, scale, rz=0, tilt=0):
    before=set(bpy.context.collection.objects)
    add_toy(f"{toys}/{name}.json", (0,0,0), scale)
    e=bpy.data.objects.new("e",None); bpy.context.collection.objects.link(e)
    for o in set(bpy.context.collection.objects)-before-{e}: o.parent=e
    e.location=pos; e.rotation_euler=(tilt,0,rz); return e

def claw_machine(toys, x=0, y=0, body="body", trim="trim", fill=True, seed=3, claw_at=(1.2,-0.3,11.2)):
    """Front faces -Y. Footprint 10 x 9 studs, height 18. Base sits on z=0."""
    b,t=M(body),M(trim); P=lambda a,c,d:(x+a,y+c,d)
    for sx in (-4.4,4.4):
        for sy in (-3.9,3.9): B("Cabinet",*P(sx,sy,0.3),1.2,1.2,0.6,M("dark","Rubber"))
    B("Cabinet",*P(0,0.0,3.3),10,9,5.4,b,0.3)
    B("Cabinet",*P(0,0,5.95),10.4,9.4,0.5,t)
    # front: prize chute, control deck, stripes
    B("Cabinet",*P(-2.6,-4.55,2.3),3.2,0.25,2.6,M("gold","Metal")); B("Cabinet",*P(-2.6,-4.66,2.2),2.6,0.2,2.0,M("dark","Rubber"))
    B("Controls",*P(1.8,-4.9,4.7),5.4,1.4,0.5,M("dark"),0.15,(math.radians(14),0,0))
    cyl("Joystick",P(0.4,-5.0,5.45),0.16,1.1,M("steel","Metal")); cyl("Joystick",P(0.4,-5.0,6.1),0.45,0.5,M("red"))
    for k,(bx,col) in enumerate(((2.2,"neon"),(3.5,"gold"))): cyl("Buttons",P(bx,-5.0,5.15),0.45,0.35,M(col,"Glass"))
    for i in range(5): B("Lights",*P(-3.6+i*1.8,-4.55,0.95),0.9,0.15,0.35,M("neon" if i%2 else "gold","Glass"))
    # floor of the play area, chute hole rim
    B("Cabinet",*P(0,0,6.25),9.2,8.2,0.15,M("cream"),0.02)
    for dx,dy,w,h in ((-2.9,-1.4,2.8,0.3),(-1.5,-2.8,0.3,3.1)): B("Cabinet",*P(dx,dy,6.8),w,h,1.1,t)
    # posts and glass
    for sx in (-4.75,4.75):
        for sy in (-4.25,4.25): B("Frame",*P(sx,sy,10.6),0.5,0.5,9,M("steel","Metal"))
    for a,c,w,d in ((0,-4.3,9.0,0.06),(0,4.3,9.0,0.06),(-4.8,0,0.06,8.0),(4.8,0,0.06,8.0)):
        o=box(P(a-w/2,c-d/2,6.2),(w,d,8.8),glassmat(),bevel=0); tag(o,"Glass")
    # top and marquee
    B("Cabinet",*P(0,0,15.3),10.4,9.4,0.7,t)
    B("Marquee",*P(0,0,16.8),9.6,8.6,2.3,b,0.3)
    B("Marquee",*P(0,-4.4,16.8),8.4,0.2,1.7,M("dark"))
    text("SMASH A TOY", P(0,-4.6,16.8), 1.0, M("neon","Neon"))
    for i in range(11): cyl("Lights",P(-4.5+i*0.9,-4.45,18.05),0.2,0.2,M("gold" if i%2 else "white","Glass"),"y")
    B("Marquee",*P(0,0,18.15),10.0,9.0,0.35,t)
    # gantry + claw
    cx,cy,cz=claw_at
    for sy in (-3.6,3.6): B("Gantry",*P(0,sy,14.6),9.2,0.25,0.25,M("steel","Metal"),0.05)
    B("GantryBar",*P(cx,0,14.35),0.6,7.6,0.3,M("dark"),0.05)
    B("Trolley",*P(cx,cy,14.05),1.3,1.3,0.55,t)
    rod("Cable",P(cx,cy,14.0),P(cx,cy,cz+0.6),0.14,M("dark","Rubber"))
    cyl("ClawHub",P(cx,cy,cz+0.3),0.65,0.7,M("gold","Metal")); cyl("ClawHub",P(cx,cy,cz-0.15),0.35,0.35,M("steel","Metal"))
    for k in range(3):
        a=math.radians(90+120*k); R=lambda r,z:P(cx+math.cos(a)*r,cy+math.sin(a)*r,z)
        rod(f"Prong{k+1}",R(0.45,cz),R(1.55,cz-0.9),0.26,M("steel","Metal")); rod(f"Prong{k+1}",R(1.55,cz-0.9),R(1.15,cz-2.1),0.26,M("steel","Metal"))
        rod(f"Prong{k+1}",R(1.15,cz-2.1),R(0.75,cz-2.4),0.2,M("gold","Metal"))
    if fill:
        rnd=random.Random(seed)
        for n,(a,c,s) in zip(["sir_quackers","biscuit_bot","dozer_dino","taco_tumbler","moonpop_rocket","spore_cottage","dj_inkwell"],
                             ((0.2,-2.2,0.2),(2.9,-2.2,0.2),(3.0,1.0,0.17),(-2.6,1.6,0.17),(0.4,2.5,0.17),(2.6,3.0,0.14),(-3.3,-0.0,0.14))):
            toy(toys,n,P(a,c,6.33),s,rnd.uniform(-0.5,0.5))

def stage(bg=(34,28,66), amb=0.6):
    s=reset(bg,amb)
    sun((48,0,30),2.0,(1,0.93,0.85)); sun((55,0,-55),0.7,(0.65,0.75,1))

def scene_claw(toys,out):
    stage(); claw_machine(toys)
    for i in range(-6,7):
        for j in range(-6,5): box((i*5-2.5,j*5-2.5,-0.5),(5,5,0.5),M("floor" if (i+j)%2 else "floor2"),bevel=0.05)
    area((0,-1,14.6),(0,0,6),350,6,(1,0.9,0.95)); area((-14,-12,20),(0,0,8),1800,6,(1,0.6,0.85)); area((16,8,16),(0,0,8),2200,5,(0.45,0.8,1))
    camera((0,0,9.2),58,24,11,70); render(f"{out}/concept-claw-machine.png",1100,1300)

def scene_store(toys,out):
    stage((24,20,48),0.55)
    for i in range(-8,8):
        for j in range(-5,4): box((i*5,j*5,-0.5),(5,5,0.5),M("floor" if (i+j)%2 else "floor2"),bevel=0.05)
    box((-40,19,0),(80,1,26),M("wall"),bevel=0)
    for i in range(-39,40,6): B("Wall",i,18.8,11,0.6,0.4,22,M("body"))
    B("Sign",0,18.4,20.8,30,0.6,4.4,M("dark"),0.4); text("SMASH A TOY",(0,18,20.8),2.8,M("gold","Neon"),0.15)
    for x,body,trim,lab,sd in ((-27,"teal","cream","LV 1",1),(-13.5,"body","trim","LV 2",4),(0,"gold","red","LV 3",7)):
        claw_machine(toys,x,11.5,body,trim,seed=sd,claw_at=(1.0,-0.4,11.0+sd%3*0.4))
        text(lab,(x,6.55,2.6) if False else (x+2.2,6.7,2.4),1.0,M("white","Glass"))
    # shelves of won toys
    for k,z in enumerate((5,11)):
        B("Shelf",19,17.6,z,22,2.6,0.5,M("wood"))
        for n,nm in enumerate((("biscuit_bot","sir_quackers","dozer_dino","taco_tumbler"),("moonpop_rocket","spore_cottage","dj_inkwell","geode_dragon"))[k]):
            toy(toys,nm,(11+n*5.3,17.4,z+0.25),0.26,0.15)
    text("TROPHY SHELF",(19,18.3,17.3),1.4,M("neon","Neon"))
    # smash pad
    cyl("Pad",(-17,-7,0.3),7.2,0.6,M("red"),seg=40); cyl("Pad",(-17,-7,0.65),6.4,0.2,M("dark"),seg=40)
    toy(toys,"dozer_dino",(-17,-7,0.75),0.42,0.4)
    rnd=random.Random(5); cols=["green","gold","white","green","green"]
    for i in range(70):
        a=rnd.uniform(0,6.28); r=rnd.uniform(3.5,8.5); s=0.42
        B("Debris",-17+math.cos(a)*r,-7+math.sin(a)*r*0.8,0.9+max(0,rnd.gauss(0,1.2)) ,s,s,s,M(rnd.choice(cols)),0.05,(rnd.random(),rnd.random(),rnd.random()))
    text("SMASH PAD",(-17,-14.8,1.0),1.4,M("white","Glass"))
    # conveyor to the sell hopper
    B("Conveyor",0,-7,1.6,18,4,0.5,M("dark","Rubber"))
    for sy in (-9.2,-4.8): B("Conveyor",0,sy,1.9,18.4,0.45,1.0,M("steel","Metal"))
    for i in range(10): cyl("Conveyor",(-8.6+i*1.9,-7,1.55),0.35,4,M("steel","Metal"),"y")
    for x in (-8,0,8):
        for sy in (-8.8,-5.2): B("Conveyor",x,sy,0.7,0.5,0.5,1.4,M("steel","Metal"))
    for i in range(26):
        s=rnd.uniform(0.6,0.9); B("Parts",rnd.uniform(-8,8),rnd.uniform(-8.3,-5.7),2.2,s,s,s,M(rnd.choice(["green","gold","teal","trim","white","blue"])),0.08,(0,0,rnd.random()*2))
    B("Hopper",14.5,-7,3.0,9,8,6,M("green"),0.5)
    for a,c,w,d in ((0,-4.2,10,0.8),(0,4.2,10,0.8),(-4.6,0,0.8,7.6),(4.6,0,0.8,7.6)): B("Hopper",14.5+a,-7+c,6.6,w,d,1.4,M("gold","Metal"),0.2)
    text("SELL",(14.5,-11.15,3.6),2.6,M("white","Glass"),0.2)
    for i in range(40):
        a=rnd.uniform(0,6.28); r=rnd.uniform(0,3.5)
        cyl("Coins",(14.5+math.cos(a)*r,-7+math.sin(a)*r*0.8,6.3+rnd.random()*1.6*(1-r/4)),0.55,0.16,M("gold","Metal"),rnd.choice("zzx"),16)
    for x,col in ((-18,(255,120,200)),(0,(120,220,255)),(20,(255,210,120))):
        area((x,-2,27),(x,6,0),3500,8,tuple(c/255 for c in col))
    camera((-2,3,8.5),98,9,25,52); render(f"{out}/concept-store.png",1800,1100)

def scene_smash(toys,out):
    stage((44,24,70),0.7)
    d=json.load(open(f"{toys}/sir_quackers.json")); W,H,D=d["grid"]; cells={}
    for x,y,z,w,h,dp,c in d["blocks"]:
        for i in range(x,x+w):
            for j in range(y,y+h):
                for k in range(z,z+dp): cells[i,j,k]=c
    rnd=random.Random(11); hit=Vector((2.9,-1.6,6.3))
    for (i,j,k),c in cells.items():
        p=Vector((i-W/2+0.5,k-D/2+0.5,j+0.5)); off=p-hit; dist=off.length; pc=d["palette"][c-1]
        o=box(tuple(p-Vector((0.5,0.5,0.5))),(1,1,1),mat(pc["color"],pc["kind"]),bevel=0.08,gap=0.02)
        if dist<4.6:
            f=(1-dist/4.6); push=off.normalized()*(1.5+f*7)*rnd.uniform(0.6,1.3)
            o.location=p+push+Vector((rnd.uniform(-.6,.6),rnd.uniform(-.6,.6),rnd.uniform(0,1.6)))
            o.rotation_euler=(rnd.random()*3,rnd.random()*3,rnd.random()*3)
    # voxel hammer
    head=hit+Vector((3.6,-1.2,1.2)); tilt=(0,math.radians(-28),0)
    B("Hammer",head.x,head.y,head.z,3.2,3.2,4.4,M("red"),0.35,tilt); B("Hammer",head.x,head.y,head.z,3.4,3.4,0.8,M("gold","Metal"),0.1,tilt)
    rod("Hammer",head,head+Vector((7.5,-1,-3.4)),0.8,M("wood"))
    for i in range(34):
        a=rnd.uniform(0,6.28); r=rnd.uniform(5,11)
        cyl("Coins",(math.cos(a)*r,rnd.uniform(-3,4),6+math.sin(a)*r*0.8),0.6,0.18,M("gold","Metal"),rnd.choice("xy"),18).rotation_euler=(rnd.random()*3,rnd.random()*3,0)
    for i in range(-7,7):
        for j in range(-4,6): box((i*4,j*4,-1),(4,4,1),M("floor" if (i+j)%2 else "floor2"),bevel=0.08)
    area((-14,-10,18),(0,0,6),2500,6,(1,0.55,0.8)); area((14,6,14),(0,0,6),3000,4,(0.4,0.8,1))
    camera((1.0,0,6.4),52,8,10,65); render(f"{out}/concept-smash.png",1600,1000)

def claw_grab(toys, hit_frac=True):
    """Claw holding Sir Quackers as it bursts apart. Centred on x=0, toy spans z 0..11."""
    d=json.load(open(f"{toys}/sir_quackers.json")); W,H,D=d["grid"]; cells={}
    for x,y,z,w,h,dp,c in d["blocks"]:
        for i in range(x,x+w):
            for j in range(y,y+h):
                for k in range(z,z+dp): cells[i,j,k]=c
    rnd=random.Random(4); hit=Vector((3.0,-1.0,0.3))
    for (i,j,k),c in cells.items():
        p=Vector((i-W/2+0.5,k-D/2+0.5,j+0.5)); off=p-hit; dist=off.length; pc=d["palette"][c-1]
        o=box(tuple(p-Vector((0.5,0.5,0.5))),(1,1,1),mat(pc["color"],pc["kind"]),bevel=0.09,gap=0.02)
        if dist<4.3 and j<4:
            f=1-dist/4.3; o.location=p+off.normalized()*(0.8+f*5)*rnd.uniform(0.7,1.3)
            o.rotation_euler=(rnd.random()*3,rnd.random()*3,rnd.random()*3)
    rod("Cable",(0,0,19),(0,0,30),0.5,M("dark","Rubber"))
    cyl("ClawHub",(0,0,18),1.8,2.0,M("gold","Metal"),seg=32); cyl("ClawHub",(0,0,16.7),1.0,0.7,M("steel","Metal"))
    for k in range(3):
        a=math.radians(90+120*k); R=lambda r,z:(math.cos(a)*r,math.sin(a)*r,z)
        rod("P",R(1.3,17.3),R(5.0,13.5),0.75,M("steel","Metal")); rod("P",R(5.0,13.5),R(5.0,8.6),0.75,M("steel","Metal")); rod("P",R(5.0,8.6),R(3.3,6.6),0.65,M("gold","Metal"))
    for i in range(22):
        a=rnd.uniform(0,6.28); r=rnd.uniform(6.5,10.5)
        cyl("Coins",(math.cos(a)*r,rnd.uniform(-2,4),7+math.sin(a)*r*0.75),0.65,0.2,M("gold","Metal"),"y",20).rotation_euler=(math.pi/2+rnd.uniform(-.8,.8),rnd.uniform(-.8,.8),0)

def key_light():
    area((-16,-16,20),(0,0,8),3500,8,(1,0.6,0.85)); area((18,4,16),(0,0,8),4000,5,(0.4,0.8,1))

def overlay(path, lines, sub=None):
    """Flat lettering drawn over the render: (text, centre x, centre y, size, rgb)."""
    from PIL import Image, ImageDraw, ImageFont
    img=Image.open(path).convert("RGB"); g=ImageDraw.Draw(img); F="/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
    for s,x,y,size,col in lines:
        f=ImageFont.truetype(F,size); w=max(2,size//11); ink=(22,12,48)
        g.text((x,y+size//12),s,font=f,fill=ink,anchor="mm",stroke_width=w,stroke_fill=ink)
        g.text((x,y),s,font=f,fill=col,anchor="mm",stroke_width=w,stroke_fill=ink)
    img.save(path)

def scene_icon(toys,out):
    stage((92,52,190),0.75); claw_grab(toys); key_light()
    camera((0,0,6.0),58,22,8,85); p=f"{out}/icon-1024.png"; render(p,1024,1024)
    overlay(p,[("SMASH A TOY",512,930,104,(255,205,70))])

def scene_thumb(toys,out):
    stage((92,52,190),0.75); claw_grab(toys); key_light()
    cam=camera((0,0,8.6),72,18,7,75); cam.data.shift_x=-0.22
    p=f"{out}/thumbnail-1920x1080.png"; render(p,1920,1080)
    overlay(p,[("SMASH",520,330,230,(255,255,255)),("A TOY",520,590,230,(255,205,70)),("grab it  •  smash it  •  sell it",520,820,54,(255,255,255))])

def scene_export(toys,out):
    """Static claw machine as FBX. 1 Blender unit = 1 stud. One object per (moving group, material)."""
    reset(); claw_machine(toys,fill=False,claw_at=(0,0,11.5))
    for o in list(bpy.context.scene.objects):
        if o.type!="MESH": bpy.data.objects.remove(o)
    bpy.context.view_layer.update()
    groups={}
    for o in bpy.context.scene.objects:
        m=o.material_slots[0].material
        groups.setdefault((o["group"], m.name),[]).append(o)
    rows=[]; names={}
    for (g,mn),objs in groups.items():
        color = next((k for k,v in PAL.items() if str(v) in mn), "glass")
        kind = mn.split("(")[0] or "Plastic"
        base=f"{g}_{color}_{kind}"; names[base]=names.get(base,0)+1
        name=base if names[base]==1 else f"{base}{names[base]}"
        bm=bmesh.new()
        for o in objs:
            tmp=o.data.copy(); tmp.transform(o.matrix_world); bm.from_mesh(tmp); bpy.data.meshes.remove(tmp)
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
        me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.clear(); me.materials.append(objs[0].material_slots[0].material)
        for p in me.polygons: p.material_index=0
        for o in objs: bpy.data.objects.remove(o)
        n=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(n)
        assert len(me.polygons)<=20000, name
        rows.append((name,len(me.polygons),PAL.get(color,(220,240,255)),kind))
    bpy.context.scene.unit_settings.system="NONE"
    bpy.ops.export_scene.fbx(filepath=f"{out}/claw_machine.fbx",apply_scale_options="FBX_SCALE_UNITS",axis_forward="Z",axis_up="Y",bake_anim=False,mesh_smooth_type="FACE")
    with open(f"{out}/claw_machine-parts.md","w") as f:
        f.write("# claw_machine.fbx parts\n\nSize about 10.4 x 9.4 x 18.3 studs. Names are Group_color_Finish. Prong1-3, ClawHub, Trolley, Cable and GantryBar are the moving parts.\nThe marquee lettering is not included (use a SurfaceGui). If colours are lost on import, set them from this table.\n\n| Mesh | Triangles | RGB |\n|---|---|---|\n")
        for n,t,c,k in sorted(rows): f.write(f"| {n} | {t} | {c[0]}, {c[1]}, {c[2]} |\n")
    print(len(rows),"meshes",sum(r[1] for r in rows),"tris")

if __name__=="__main__":
    mode,toys,out=sys.argv[1:4]; os.makedirs(out,exist_ok=True)
    {"claw":scene_claw,"store":scene_store,"smash":scene_smash,"icon":scene_icon,"thumb":scene_thumb,"export":scene_export}[mode](toys,out)
