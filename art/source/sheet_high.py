import json,sys,voxlib
from PIL import Image, ImageDraw, ImageFont
import toys_high as t
C={"Legendary":(255,180,40),"Mythic":(255,85,200),"Divine":(85,240,255)}
def font(s,b=True): return ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/DejaVuSans{'-Bold' if b else ''}.ttf",s)
ids=[f.__name__ for f in t.ALL]; CW,CH=520,620
rows=[ids[0:3],ids[3:7],ids[7:]]
img=Image.new("RGB",(CW*4+40,CH*3+130),(24,21,45)); g=ImageDraw.Draw(img)
g.text((32,24),"Smash a Toy: Legendary, Mythic and Divine",font=font(46),fill=(255,255,255))
g.text((32,84),"Blender renders of the game's own toy files (not a Roblox Studio screenshot)",font=font(22,False),fill=(170,165,205))
for r,row in enumerate(rows):
    off=(4-len(row))*CW//2
    for n,i in enumerate(row):
        d=json.load(open(f"../../src/shared/Toys/{i}.json")); x=20+off+n*CW; y=120+r*CH; c=C[d["rarity"]]
        g.rounded_rectangle((x+8,y+8,x+CW-8,y+CH-8),26,fill=(52,46,90),outline=c,width=5)
        im=Image.open(f"/tmp/r/{i}.png").convert("RGBA").resize((500,500),Image.LANCZOS)
        img.paste(im,(x+10,y+16),im)
        g.text((x+CW/2,y+CH-80),d["name"],font=font(30),fill=(255,255,255),anchor="mm")
        g.text((x+CW/2,y+CH-40),d["rarity"],font=font(24),fill=c,anchor="mm")
img.save("../previews/toys-high.png")
