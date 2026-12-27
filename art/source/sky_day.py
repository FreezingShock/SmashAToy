"""The day and night sky's pictures, from Nate's Orvale sky pack (orvale-sky.zip, unpacked).

    python -I art/source/sky_day.py <unpacked folder>

Writes art/sky/day/<time>_<face>.jpg, seen from inside the cube, and the moon. JPEG at 94, because the
pack's PNGs are 120 MB and Roblox packs a picture again anyway; the difference is under 1 step in 255 on average.

Roblox's tone curve and the winter color grade darken what is dark and strengthen its color. Both were measured in
Studio on the test faces (2026-12-26; the fit below is within 2 steps in 255 on all five). So the pictures are bent the
other way here and come out on screen like the pack's. White can only reach about 220, so highlights are eased into
that, which left the day pale and flat. The day therefore has a second set, <time>_bright_<face>.jpg, made to be shown
at twice the brightness, where white reaches about 240. The plain ones stay for the real Sky, which has no brightness.
The test faces stay as they are: they are what a change of the grade is measured with.
"""
import json
import os
import shutil
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sky", "day")
FACES = ["px", "nx", "py", "ny", "pz", "nz"]

CURVE = (1.53905777, 0.0272047, 1.32580232, 0.68069597, 0.14)  # Roblox's tone curve, in linear light
CONTRAST, SATURATION, TINT = 0.02, 0.12, (240 / 255, 246 / 255, 1)  # `bluehour` in LightLooks
KNEE = 0.7  # brighter than this eases toward the most the screen can show
GAIN, BRIGHT_KNEE = 2, 0.86  # of the second set. GAIN is `DaySky.Gain`; past 2 the look's bloom would wash it out
BRIGHT = ["morning", "morning-to-noon", "noon", "noon-to-afternoon", "afternoon"]  # the others lose nothing


def on_screen(value, gain=1):
    a, b, c, d, e = CURVE
    x = np.where(value <= 0.04045, value / 12.92, ((value + 0.055) / 1.055) ** 2.4) * gain
    y = x * (a * x + b) / (x * (c * x + d) + e)
    return np.where(y <= 0.0031308, y * 12.92, 1.055 * np.maximum(y, 0.0031308) ** (1 / 2.4) - 0.055)


STEPS = np.linspace(0, 1, 4096)


def corrected(picture, gain=1, knee=KNEE):
    shown = on_screen(STEPS, gain)
    want = np.asarray(picture).astype(np.float32) / 255 / np.array(TINT, np.float32)
    grey = (want @ np.array([0.299, 0.587, 0.114], np.float32))[..., None]
    want = grey + (want - grey) / (1 + SATURATION)
    want = (want - 0.5) / (1 + CONTRAST) + 0.5
    room = shown[-1] - knee
    # all three channels by the same share, or a warm horizon would turn grey
    top = np.maximum(want.max(axis=2, keepdims=True), 1e-4)
    want = want * np.where(top > knee, knee + room * (1 - np.exp(-(top - knee) / room)), top) / top
    return Image.fromarray((np.interp(want, shown, STEPS) * 255 + 0.5).astype(np.uint8))


pack = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
with open(os.path.join(pack, "sky.json")) as f:
    names = ["test"] + [time["name"] for time in json.load(f)["times"]]
for name in names:
    for face in FACES:
        picture = Image.open(os.path.join(pack, name, f"{face}.png")).convert("RGB")
        if name in BRIGHT:
            bright = corrected(picture, GAIN, BRIGHT_KNEE)
            bright.save(os.path.join(OUT, f"{name.replace('-', '_')}_bright_{face}.jpg"), quality=94, subsampling=0)
        if name != "test":
            picture = corrected(picture)
        picture.save(os.path.join(OUT, f"{name.replace('-', '_')}_{face}.jpg"), quality=94, subsampling=0)
        if face == "py":
            # a Roblox Sky draws its top picture a quarter turn round (Studio, 2026-12-26), so it gets one turned back
            turned = picture.transpose(Image.Transpose.ROTATE_270)  # clockwise
            turned.save(os.path.join(OUT, f"{name.replace('-', '_')}_up.jpg"), quality=94, subsampling=0)
shutil.copy(os.path.join(pack, "sun-and-moon", "moon_glow.png"), OUT)
