"""Big ad-style words set behind the subjects (system Python, needs Pillow).

python title.py <picture> <protect mask> <out> <settings.json>
The mask is white wherever the picture must stay in front of the letters."""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

DEFAULTS = {
    "font": None,  # path to a .ttf; else <library>/fonts/LuckiestGuy-Regular.ttf
    "size": 230,  # both words share it, pixels at 1920 wide
    "margin": 40,
    "fill": [255, 226, 26],
    "ink": [22, 10, 46],
    "rim": [255, 255, 255],
    "ink_width": 14,
    "rim_width": 10,
    "depth": 14,
    # corner: top_left or top_right
    "words": [{"text": "SMASH", "corner": "top_left", "tilt": 4}, {"text": "TOYS!", "corner": "top_right", "tilt": -4}],
    # boxes [x0, y0, x1, y1] at 1920 wide where the letters go over whatever is there (hair, say)
    "over": [],
}


def word(text, font, s, scale):
    """One word with its depth, dark line and outer line, cropped to what it covers."""
    ink, rim, depth = (round(s[k] * scale) for k in ("ink_width", "rim_width", "depth"))
    pad = ink + rim + depth + 8
    box = font.getbbox(text)
    size = (box[2] - box[0] + pad * 2, box[3] - box[1] + pad * 2)
    at = (pad - box[0], pad - box[1])
    im = Image.new("RGBA", size)
    d = ImageDraw.Draw(im)

    def layer(colour, width, drop):
        for dy in range(drop, -1, -1):
            d.text((at[0], at[1] + dy), text, font=font, fill=tuple(colour), stroke_width=width, stroke_fill=tuple(colour))

    layer(s["rim"], ink + rim, depth)
    layer(s["ink"], ink, depth)
    fill = s["fill"]
    if isinstance(fill[0], (list, tuple)):  # two colours, top to bottom
        letters = Image.new("L", size)
        ImageDraw.Draw(letters).text(at, text, font=font, fill=255)
        ramp = Image.linear_gradient("L").resize((size[0], max(1, box[3] - box[1])))
        shade = Image.new("L", size, 0)
        shade.paste(255, (0, pad + ramp.height, size[0], size[1]))
        shade.paste(ramp, (0, pad))
        colour = Image.composite(Image.new("RGB", size, tuple(fill[1])), Image.new("RGB", size, tuple(fill[0])), shade)
        im.paste(colour, (0, 0), letters)
    else:
        d.text(at, text, font=font, fill=tuple(fill))
    return im


def draw(picture, protect, settings, library=None):
    s = {**DEFAULTS, **settings}
    scale = picture.width / 1920
    path = s["font"] or os.path.join(library or os.environ.get("THUMBKIT_LIBRARY", "."), "fonts", "LuckiestGuy-Regular.ttf")
    if not os.path.exists(path):  # the same font, kept here (fonts/)
        path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fonts", "LuckiestGuy-Regular.ttf")
    layer = Image.new("RGBA", picture.size)
    for w in s["words"]:
        font = ImageFont.truetype(path, round(w.get("size", s["size"]) * scale))
        im = word(w["text"], font, s, scale).rotate(w.get("tilt", 0), Image.BICUBIC, expand=True)
        im = im.crop(im.getbbox())
        m = round(s["margin"] * scale)
        x = m if w["corner"] == "top_left" else picture.width - m - im.width
        dx, dy = w.get("nudge", (0, 0))
        layer.alpha_composite(im, (x + round(dx * scale), m + round(dy * scale)))
    a = layer.getchannel("A")
    front = protect.convert("L").resize(picture.size)
    for box in s["over"]:
        front.paste(0, tuple(round(v * scale) for v in box))
    keep = Image.composite(Image.new("L", picture.size, 0), a, front)
    out = picture.convert("RGB")
    out.paste(layer.convert("RGB"), (0, 0), keep)
    hidden = sum(Image.composite(a, Image.new("L", a.size), front).histogram()[128:])
    return out, hidden / max(1, sum(a.histogram()[128:]))


if __name__ == "__main__":
    picture, mask, out, cfg = sys.argv[1:5]
    with open(cfg) as f:
        image, share = draw(Image.open(picture), Image.open(mask), json.load(f))
    image.save(out, optimize=True)
    print(f"title: {share:.1%} of the letters sit behind something")
