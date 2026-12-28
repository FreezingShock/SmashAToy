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


def eye(d, side, ry=.085, look=0.0):
    x = .5 + side * .17
    oval(d, x, .43, .058, ry, INK)
    oval(d, x + .018 + look, .43 - ry * .42, .019, ry * .24, WHITE)  # the glint that keeps it alive at phone size


def open_mouth(d, top, depth, half=.21):
    a, b = (.5 - half, top), (.5 + half, top)
    shape = curve(a, (.5, top + .05), b) + curve(b, (.5, top + depth * 2), a)
    d.polygon(P(shape), fill=MOUTH)
    d.polygon(P(curve((.5 - half * .84, top + .022), (.5, top + .07), (.5 + half * .84, top + .022)) +
                curve((.5 + half * .72, top + .062), (.5, top + .11), (.5 - half * .72, top + .062))), fill=WHITE)
    oval(d, .5, top + depth * .80, half * .46, depth * .17, (232, 90, 100, 255))
    line(d, shape + [shape[0]], .024)


def smile(d):
    """The classic calm smile."""
    for side in (-1, 1):
        eye(d, side)
    line(d, curve((.32, .66), (.5, .84), (.68, .66)), .046)


def wow(d):
    """Happy and amazed: high brows, big eyes, a wide open grin."""
    for side in (-1, 1):
        eye(d, side, .11)
        line(d, curve((.5 + side * .27, .25), (.5 + side * .17, .19), (.5 + side * .08, .25)), .04)
    open_mouth(d, .62, .26, .23)


def smug(d):
    """One brow up, half-closed eyes looking aside, a lopsided grin with teeth."""
    for side in (-1, 1):
        x = .5 + side * .17
        oval(d, x, .45, .072, .07, INK)
        oval(d, x + .02, .43, .018, .016, WHITE)
        lid = .40 if side < 0 else .385
        d.rectangle([(x - .09) * S, .33 * S, (x + .09) * S, lid * S], fill=(0, 0, 0, 0))
        line(d, [(x - .085, lid), (x + .085, lid - .012 * side)], .03)
    line(d, curve((.24, .29), (.33, .27), (.43, .31)), .042)
    line(d, curve((.57, .25), (.68, .17), (.77, .24)), .042)
    shape = curve((.33, .68), (.52, .74), (.70, .62)) + curve((.70, .62), (.64, .86), (.33, .68))
    d.polygon(P(shape), fill=WHITE)
    line(d, shape + [shape[0]], .028)


def sad(d):
    """Brows up in the middle, wet eyes, a turned-down mouth and one tear."""
    for side in (-1, 1):
        x = .5 + side * .17
        oval(d, x, .46, .06, .078, INK)
        oval(d, x + .015, .43, .022, .025, WHITE)
        oval(d, x - .02, .49, .012, .013, WHITE)
        line(d, curve((.5 + side * .27, .34), (.5 + side * .19, .30), (.5 + side * .07, .25)), .042)
    line(d, curve((.36, .78), (.5, .64), (.64, .78)), .046)
    tear = curve((.26, .53), (.19, .66), (.255, .68)) + curve((.255, .68), (.32, .66), (.26, .53))
    d.polygon(P(tear), fill=(92, 196, 255, 255))
    line(d, tear, .012)


def angry(d):
    """Determined: brows down hard, clenched teeth."""
    for side in (-1, 1):
        eye(d, side, .075)
        line(d, [(.5 + side * .28, .27), (.5 + side * .07, .37)], .052)
    shape = [(.31, .65), (.69, .65)] + curve((.69, .65), (.68, .86), (.5, .85)) + curve((.5, .85), (.32, .86), (.31, .65))
    d.polygon(P(shape), fill=WHITE)
    line(d, shape + [shape[0]], .028)
    line(d, [(.33, .73), (.67, .73)], .014)
    for x in (.41, .5, .59):
        line(d, [(x, .66), (x, .83)], .012)


def boss(d):
    """Black sunglasses and a big confident grin."""
    line(d, [(.14, .37), (.86, .37)], .034)
    for side in (-1, 1):
        x = .5 + side * .185
        d.polygon(P([(x - .15, .36), (x + .15, .36), (x + .135, .47), (x + .06, .535), (x - .06, .535), (x - .135, .47)]), fill=INK)
        d.polygon(P([(x - .09, .385), (x - .03, .385), (x - .075, .48), (x - .115, .455)]), fill=(120, 170, 230, 255))
    line(d, curve((.24, .25), (.33, .20), (.43, .25)), .04)
    line(d, curve((.57, .22), (.68, .14), (.77, .21)), .04)
    shape = curve((.30, .66), (.52, .74), (.73, .60)) + curve((.73, .60), (.66, .90), (.30, .66))
    d.polygon(P(shape), fill=WHITE)
    line(d, shape + [shape[0]], .028)


DRAWN = (scared, shocked, smile, wow, smug, sad, angry, boss)


def faces_into(folder):
    os.makedirs(folder, exist_ok=True)
    for draw in DRAWN:
        im = Image.new("RGBA", (S, S), (30, 24, 28, 0))
        draw(ImageDraw.Draw(im))
        im.resize((1024, 1024), Image.LANCZOS).save(os.path.join(folder, draw.__name__ + ".png"))


# name: what the red jacket becomes. "bacon" is the classic black jacket over the blue tee.
JACKETS = {"bacon": (44, 46, 56), "blue": (38, 108, 235), "green": (40, 170, 72), "purple": (140, 70, 220),
           "orange": (245, 130, 24), "gold": (245, 184, 30), "rags": (112, 92, 72),
           "suit": (34, 38, 58)}


def jackets_from_red(library):
    """More outfits from the red one the library already holds; the tee, trousers and skin stay."""
    red = os.path.join(library, "textures", "outfits", "red")
    for name, colour in JACKETS.items():
        out = os.path.join(library, "textures", "outfits", name)
        os.makedirs(out, exist_ok=True)
        for part in os.listdir(red):
            px = np.array(Image.open(os.path.join(red, part)).convert("RGBA")).astype(float)
            r, g, b = px[..., 0], px[..., 1], px[..., 2]
            skin = np.abs(px[..., :3] - [234, 184, 146]).sum(-1) < 45
            is_red = (r > 60) & (r > g * 1.8) & (r > b * 1.6) & ~skin
            shade = np.clip((r[is_red] / 190) ** 1.3, .25, 1.35)[:, None]
            px[..., :3][is_red] = np.clip(np.array(colour) * shade, 0, 255)
            im = Image.fromarray(px.astype(np.uint8))
            if name in EXTRAS and part == "Torso.png":
                EXTRAS[name](im)
            im.save(os.path.join(out, part))


# The torso picture's front is x 0 to 395, y 215 to 600; the tee shows between x 100 and 295.
def shirt_and_tie(im):
    """A white shirt and a red tie where the tee was, a gold pin on the lapel."""
    px = np.array(im)
    front = px[215:602, 0:396]
    rgb = front[..., :3].astype(int)
    y, x = np.mgrid[215:602, 0:396]
    skin = (np.abs(rgb - [234, 184, 146]).sum(-1) < 45) & (y < 246)  # the neck
    front[~skin & (rgb.min(-1) > 110)] = (*JACKETS["suit"], 255)  # the old jacket's pale collar and pins
    half = np.interp(y, [215, 602], [78, 104])  # a clean opening, a little wider at the belt
    inside = (np.abs(x - 197) < half) & ~skin
    front[inside] = (244, 246, 252, 255)
    front[(np.abs(np.abs(x - 197) - half) < 4) & ~skin] = (16, 18, 30, 255)  # the lapel's edge
    im.paste(Image.fromarray(px))
    d = ImageDraw.Draw(im)
    d.polygon([(178, 236), (216, 236), (210, 268), (184, 268)], fill=(168, 14, 30, 255))
    d.polygon([(185, 268), (209, 268), (222, 505), (197, 540), (172, 505)], fill=(222, 24, 44, 255))
    for y in range(300, 500, 48):
        d.line([(178, y + 26), (216, y)], fill=(255, 196, 60, 255), width=9)
    d.ellipse((318, 330, 346, 358), fill=(255, 200, 40, 255), outline=(150, 96, 0, 255), width=4)


def patches(im):
    """Stitched patches, a tear and dirt."""
    d = ImageDraw.Draw(im)
    for x, y, w, h, c in ((22, 420, 74, 70, (150, 96, 60)), (300, 300, 66, 62, (92, 104, 118)), (150, 470, 70, 60, (122, 82, 56))):
        d.rectangle((x, y, x + w, y + h), fill=(*c, 255))
        for k in range(0, w, 16):
            d.line([(x + k, y - 7), (x + k + 5, y + 7)], fill=(240, 226, 196, 255), width=4)
            d.line([(x + k, y + h - 7), (x + k + 5, y + h + 7)], fill=(240, 226, 196, 255), width=4)
    d.polygon([(200, 330), (232, 352), (214, 372), (246, 402), (204, 384), (216, 362)], fill=(40, 34, 34, 255))


EXTRAS = {"suit": shirt_and_tie, "rags": patches}


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--library", required=True)
    p.add_argument("--assets", help="without it, only the drawn faces and the recoloured jackets are written")
    a = p.parse_args()
    faces_into(os.path.join(a.library, "textures", "faces"))
    if not a.assets:
        jackets_from_red(a.library)
        print("faces and jackets written")
        return
    faces = os.path.join(a.library, "textures", "faces")
    os.makedirs(faces, exist_ok=True)
    shutil.copy(os.path.join(a.assets, "face_grin.png"), os.path.join(faces, "grin.png"))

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
    jackets_from_red(a.library)
    print("textures written")


if __name__ == "__main__":
    main()
