"""Labelled sheet of a batch of Legendary, Mythic and Divine toys, a row for each rarity.
Render the toys with render.py first. Run: python art/source/sheet_high.py <batch module> <renders dir> <out.png>"""
import importlib, json, pathlib, sys
from PIL import Image, ImageDraw, ImageFont
TOYS = pathlib.Path(__file__).resolve().parent.parent.parent / "src/shared/Toys"
module, renders, out = sys.argv[1:4]
C = {"Legendary": (255, 180, 40), "Mythic": (255, 85, 200), "Divine": (85, 240, 255)}
def font(s, b=True): return ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/DejaVuSans{'-Bold' if b else ''}.ttf", s)
toys = [json.loads((TOYS / f"{f.__name__}.json").read_text()) for f in importlib.import_module(module).ALL]
rows = [[d for d in toys if d["rarity"] == r] for r in C]
CW, CH, wide = 520, 620, max(map(len, rows))
img = Image.new("RGB", (CW * wide + 40, CH * len(rows) + 130), (24, 21, 45)); g = ImageDraw.Draw(img)
g.text((32, 24), "Smash a Toy: Legendary, Mythic and Divine", font=font(46), fill=(255, 255, 255))
g.text((32, 84), "Preview: Blender renders of the game's own toy files, not Roblox Studio", font=font(22, False), fill=(170, 165, 205))
for r, row in enumerate(rows):
    off = (wide - len(row)) * CW // 2
    for n, d in enumerate(row):
        x, y, c = 20 + off + n * CW, 120 + r * CH, C[d["rarity"]]
        g.rounded_rectangle((x + 8, y + 8, x + CW - 8, y + CH - 8), 26, fill=(52, 46, 90), outline=c, width=5)
        im = Image.open(f"{renders}/{d['id']}.png").convert("RGBA").resize((500, 500), Image.LANCZOS)
        img.paste(im, (x + 10, y + 16), im)
        g.text((x + CW / 2, y + CH - 80), d["name"], font=font(30), fill=(255, 255, 255), anchor="mm")
        g.text((x + CW / 2, y + CH - 40), d["rarity"], font=font(24), fill=c, anchor="mm")
img.save(out)
