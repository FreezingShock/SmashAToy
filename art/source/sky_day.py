"""The day and night sky's pictures, from Nate's Orvale sky pack (orvale-sky.zip, unpacked).

    python -I art/source/sky_day.py <unpacked folder>

Writes art/sky/day/<time>_<face>.jpg, seen from inside the cube, and the sun and moon. JPEG at 94, because the
pack's PNGs are 120 MB and Roblox packs a picture again anyway; the difference is under 1 step in 255 on average.
"""
import json
import os
import shutil
import sys

from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sky", "day")
FACES = ["px", "nx", "py", "ny", "pz", "nz"]
BODIES = ["sun_glow", "sun_low_glow", "moon_glow"]

pack = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
with open(os.path.join(pack, "sky.json")) as f:
    names = ["test"] + [time["name"] for time in json.load(f)["times"]]
for name in names:
    for face in FACES:
        picture = Image.open(os.path.join(pack, name, f"{face}.png")).convert("RGB")
        picture.save(os.path.join(OUT, f"{name.replace('-', '_')}_{face}.jpg"), quality=94, subsampling=0)
for name in BODIES:
    shutil.copy(os.path.join(pack, "sun-and-moon", f"{name}.png"), OUT)
