"""Faces and outfits into <library>/textures (system Python, Pillow + NumPy).

python make_textures.py --library <folder> --assets <folder with face_grin.png and the atlases>
Faces are our own drawings. Outfits are recolours of atlases already baked on this computer."""
import argparse
import os
import shutil

import numpy as np
from PIL import Image, ImageDraw

S = 2048
INK = (30, 24, 28, 255)
WHITE = (255, 255, 255, 255)
MOUTH = (92, 22, 34, 255)


def P(points):
    return [(x * S, y * S) for x, y in points]


def curve(a, b, c, n=40):
    return [tuple((1 - t) ** 2 * p + 2 * t * (1 - t) * q + t * t * r for p, q, r in zip(a, b, c))
            for t in (i / n for i in range(n + 1))]


def line(d, points, width):
    pts = P(points)
    d.line(pts, fill=INK, width=int(width * S), joint="curve")
    for x, y in (pts[0], pts[-1]):
        d.ellipse((x - width * S / 2, y - width * S / 2, x + width * S / 2, y + width * S / 2), fill=INK)


def oval(d, cx, cy, rx, ry, fill):
    d.ellipse([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], fill=fill)


def scared(d):
    """Raised, pinched brows, wide white eyes with small pupils, a wobbling open mouth."""
    for side in (-1, 1):
        x = .5 + side * .175
        oval(d, x, .42, .095, .12, INK)
        oval(d, x, .42, .072, .097, WHITE)
        oval(d, x - side * .01, .43, .034, .045, INK)
        line(d, curve((.5 + side * .29, .285), (.5 + side * .17, .235), (.5 + side * .07, .2)), .042)
    top = [(.33, .72), (.40, .665), (.46, .70), (.54, .655), (.60, .70), (.67, .67)]
    shape = top + curve((.67, .67), (.66, .9), (.5, .89)) + curve((.5, .89), (.34, .9), (.33, .72))
    d.polygon(P(shape), fill=MOUTH)
    line(d, shape + [shape[0]], .024)


def shocked(d):
    """High arched brows, round eyes, a big O."""
    for side in (-1, 1):
        x = .5 + side * .17
        oval(d, x, .43, .082, .105, INK)
        oval(d, x, .43, .060, .083, WHITE)
        oval(d, x, .445, .030, .040, INK)
        line(d, curve((.5 + side * .27, .26), (.5 + side * .17, .17), (.5 + side * .08, .25)), .038)
    oval(d, .5, .76, .125, .145, INK)
    oval(d, .5, .76, .100, .120, MOUTH)
    oval(d, .5, .83, .070, .048, (232, 90, 100, 255))


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--library", required=True)
    p.add_argument("--assets", required=True)
    a = p.parse_args()
    faces = os.path.join(a.library, "textures", "faces")
    os.makedirs(faces, exist_ok=True)
    shutil.copy(os.path.join(a.assets, "face_grin.png"), os.path.join(faces, "grin.png"))
    for draw in (scared, shocked):
        im = Image.new("RGBA", (S, S), (30, 24, 28, 0))
        draw(ImageDraw.Draw(im))
        im.resize((1024, 1024), Image.LANCZOS).save(os.path.join(faces, draw.__name__ + ".png"))

    red = {"Torso": "atlas_red_Torso", "LeftArm": "atlas_red_LeftArm", "RightArm": "atlas_red_RightArm",
           "LeftLeg": "atlas2_LeftLeg", "RightLeg": "atlas2_RightLeg"}
    # name: jacket, trousers, skin
    looks = {"red": None, "teal": ((20, 196, 186), (66, 56, 122), (141, 92, 66))}
    for name, colours in looks.items():
        out = os.path.join(a.library, "textures", "outfits", name)
        os.makedirs(out, exist_ok=True)
        for kind, source in red.items():
            im = Image.open(os.path.join(a.assets, source + ".png")).convert("RGBA")
            if colours:
                jacket, trousers, skin = colours
                px = np.array(im).astype(float)
                rgb = px[..., :3]
                lum = rgb @ [.3, .59, .11]
                is_skin = np.abs(rgb - [234, 184, 146]).sum(-1) < 45
                is_red = (rgb[..., 0] > 70) & (rgb[..., 0] > rgb[..., 1] * 1.8) & (rgb[..., 0] > rgb[..., 2] * 1.6) & ~is_skin
                dark = (lum < 60) & ~is_red & kind.endswith("Leg")
                rgb[is_red] = np.clip(np.array(jacket) * (lum[is_red] / 90)[:, None], 0, 255)
                rgb[dark] = np.clip(np.array(trousers) * (.55 + lum[dark] / 60)[:, None], 0, 255)
                rgb[is_skin] = np.clip(np.array(skin) * (lum[is_skin] / 195)[:, None], 0, 255)
                px[..., :3] = rgb
                im = Image.fromarray(px.astype(np.uint8))
            im.save(os.path.join(out, kind + ".png"))
    print("textures written")


if __name__ == "__main__":
    main()
