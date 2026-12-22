"""Contact sheet of all toy renders. Run: python sheet.py <toys dir> <renders dir> <out.png>"""
import json, sys, glob
from PIL import Image, ImageDraw, ImageFont
toys, ren, out = sys.argv[1:4]
from toys import ALL
ids = [f.__name__ for f in ALL]
RC = {"Common":(150,160,180),"Uncommon":(80,200,110),"Rare":(70,150,255),"Epic":(180,100,255),"Legendary":(255,180,40)}
def font(sz, b=True):
    return ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/DejaVuSans{'-Bold' if b else ''}.ttf", sz)
CW, CH = 480, 560
img = Image.new("RGB",(CW*4+50, CH*((len(ids)+3)//4)+140),(24,21,45)); g = ImageDraw.Draw(img)
g.text((30,26),"Toy set v2",font=font(44),fill=(255,255,255))
g.text((30,84),"Rendered in Blender from the same files the game loads",font=font(22,False),fill=(170,165,205))
for n,i in enumerate(ids):
    d=json.load(open(f"{toys}/{i}.json")); x=25+(n%4)*CW; y=130+(n//4)*CH; c=RC[d["rarity"]]
    g.rounded_rectangle((x+8,y+8,x+CW-8,y+CH-8),24,fill=(40,35,72),outline=c,width=4)
    r=Image.open(f"{ren}/{i}.png").convert("RGBA").resize((440,440),Image.LANCZOS)
    img.paste(r,(x+20,y+18),r)
    nv=sum(b[3]*b[4]*b[5] for b in d["blocks"])
    g.text((x+CW/2,y+CH-86),d["name"],font=font(30),fill=(255,255,255),anchor="mm")
    g.text((x+CW/2,y+CH-44),f"{d['rarity']}  ·  {nv} voxels",font=font(22,False),fill=c,anchor="mm")
img.save(out)
