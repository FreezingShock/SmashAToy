"""Square game icons whose every part can be swapped: toy, hammer, player, background, lines, words.

python icon.py render icons/*.json --library <thumb-kit> --out <layers> [--draft] [--only toy:milk_cat]
    one see-through 1344x1344 picture (the middle 1024 is the icon) for each option of each slot, <layers>/<icon>/<slot>-<option>.png
python icon.py room --library <thumb-kit> --out <layers>
    the Arcade behind the icons, in grey; the page gives it any color
python icon.py page icons/*.json --out <layers> --page editor.html
    one self-contained page: the editor, and the only place where an icon is put together
Then `node icon_export.js editor.html <folder>` saves every icon from that page, so the files match what it shows.

Recipe: `camera`, `light` and `lights` as in stage.py; `slots` {name: {"options": {id: {"label", "items": [...]}}}};
an option with `from` ("smasher/player-grin") instead of `items` borrows another icon's layer. `design` is what the page starts with. Items are stage.py's and `mascot` (mascot.py), and a toy also takes
  eyes_at [x, y, z]: where the middle between its eyes goes, so any toy lands in the same place
  face: scared, wow, shocked, happy or none (its own eyes); face_size: 1.15 = 15% bigger
Rendering needs bpy, numpy, Pillow and lune (see README)."""
import argparse, base64, io, json, math, os, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
SIZE = 1024
ROOM = 1.3125  # a layer is drawn this much wider than the icon, so a part can be moved without showing a cut edge


# toys whose dark hat or patches run into their eyes
KNOWN_EYES = {"ramen_panda": (5.5, 10.5, 13), "sir_quackers": (5, 9, 12.5), "burger_frog": (4, 10, 14)}


def toy_cells(name):
    d = json.load(open(os.path.join(REPO, "src/shared/Toys", name + ".json")))
    cells = {}
    for x, y, z, w, h, dep, c in d["blocks"]:
        for i in range(x, x + w):
            for j in range(y, y + h):
                for k in range(z, z + dep):
                    cells[i, j, k] = d["palette"][c - 1]["color"]
    return d["grid"], cells


def eyes(name):
    """(left x, right x, height) of a toy's eyes in its own voxels: the highest pair of matching dark patches."""
    if name in KNOWN_EYES:
        return KNOWN_EYES[name]
    (w, _, depth), cells = toy_cells(name)
    front = {}
    for (i, j, k), c in cells.items():
        if (i, j) not in front or k < front[i, j][0]:
            front[i, j] = (k, c)
    dark = {p for p, (_, c) in front.items() if max(c) < 75}
    patches = []
    while dark:
        patch, edge = [], [dark.pop()]
        while edge:
            x, y = edge.pop()
            patch.append((x, y))
            for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if n in dark:
                    dark.remove(n)
                    edge.append(n)
        if 2 <= len(patch) <= 14:
            xs, ys = [p[0] for p in patch], [p[1] for p in patch]
            patches.append(((min(xs) + max(xs) + 1) / 2, (min(ys) + max(ys) + 1) / 2, len(patch)))
    pairs = [(a, b) for a in patches for b in patches if 2 < b[0] - a[0] < 9 and abs(a[1] - b[1]) <= 1 and abs(a[2] - b[2]) <= 2]
    if not pairs:
        raise SystemExit(f"no eyes found on {name}; give the item `eyes` [left x, right x, height]")
    a, b = max(pairs, key=lambda p: p[0][1] + min(p[0][2], 6) * .5)
    return a[0], b[0], (a[1] + b[1]) / 2


def add_face(name, mood, look, at_eyes, big=1):
    """Big blocky eyes, brows and a mouth over the toy's own, in its own voxel space."""
    from render import box, mat
    (w, _, depth), cells = toy_cells(name)
    left, right, high = at_eyes
    gap = right - left
    e = min(max(gap * .62, 2.6), 3.5) * big

    def surface(x, z, r):  # the nearest front voxel around a spot
        ks = [k for (i, j, k) in cells if abs(i + .5 - x) <= r and abs(j + .5 - z) <= r]
        return min(ks, default=0) - depth / 2

    def slab(x, y, z, sx, sz, deep, rgb, turn=0, bevel=.45):
        o = box((x - w / 2 - sx / 2, y - deep, z - sz / 2), (sx, deep, sz), mat(rgb), bevel=bevel)
        o.rotation_euler[1] = math.radians(turn)
        return o

    ink, white = (24, 18, 42), (255, 255, 255)
    y = min(surface(left, high, 1), surface(right, high, 1))
    tall = e * (1.1 if mood in ("happy", "shocked") else 1.2)
    for side, x in ((-1, left), (1, right)):
        x += side * (.15 + e * (big - 1) * .5)  # bigger eyes move apart, so their frames never touch
        slab(x, y + .1, high, e + .36, tall + .36, .5, ink)
        slab(x, y - .3, high, e, tall, .5, white)
        if mood in ("scared", "wow"):
            px, pz, p = x + look[0] * e * .24, high + look[1] * tall * .24, e * .46
            slab(px, y - .7, pz, p, p, .4, ink)
            slab(px - p * .18, y - 1, pz + p * .2, p * .34, p * .34, .2, white, bevel=.1)
            slab(x + side * .3, y - .3, high + tall * .5 + 1.15, e * .95, .85, .8, ink, side * (22 if mood == "scared" else 0))
        else:
            px, p = x + look[0] * e * .1, e * .74
            slab(px, y - .7, high - .1, p, tall * .78, .4, ink)
            slab(px - p * .16, y - 1, high + tall * .16, p * .42, p * .42, .2, white, bevel=.1)
            slab(px + p * .2, y - 1, high - tall * .2, p * .2, p * .2, .2, white, bevel=.1)
    mid, low = (left + right) / 2, high - tall * .5 - 1.75
    if mood == "shocked":  # the happy eyes over a mouth that hangs open
        low -= 1.1 * big
        y = surface(mid, low, 1.4)
        slab(mid, y + .1, low, e * 1.15, 4.4 * big, .5, ink)
        slab(mid, y - .3, low - 1.1 * big, e * .8, 1.5 * big, .3, (255, 92, 122), bevel=.2)
        slab(mid, y - .3, low + 1.75 * big, e * .9, .6, .3, white, bevel=.15)
        return
    y = surface(mid, low, 1.4)
    if mood == "scared":  # a wobbly open mouth with teeth
        slab(mid, y + .1, low, e * 1.25, 2.5, .5, ink)
        slab(mid, y - .3, low - .62, e * .75, .8, .3, (255, 92, 122), bevel=.2)
        slab(mid, y - .3, low + .82, e * 1.0, .62, .3, white, bevel=.15)
    else:
        slab(mid, y + .1, low + .1, e * 1.2, 2.3, .5, ink)
        slab(mid, y - .3, low - .4, e * .8, 1.0, .3, (255, 92, 122), bevel=.2)
        slab(mid, y - .3, low + .82, e * .95, .55, .3, white, bevel=.15)


def add_item(stage, item, protos, models, people, number):
    import storefront as sf, store
    from mathutils import Euler, Vector
    if item["kind"] == "mascot":
        import mascot
        return store.group(mascot.build, item.get("at", (0, 0, 0)), (item.get("tilt", 0), item.get("lean", 0), item.get("turn", 0)), item.get("size", 1))
    if item["kind"] not in ("toy", "broken"):
        return stage.make(item, protos, models, people, number)
    item = dict(item)
    found = item.get("eyes") or eyes(item["name"])
    size, turn, tilt, lean = (item.get(k, d) for k, d in (("size", 1), ("turn", 0), ("tilt", 0), ("lean", 0)))
    if "eyes_at" in item:  # a wide-eyed toy comes out smaller, so the faces are about one size
        size = item["size"] = size * (4 / (found[1] - found[0])) ** .6
        (w, _, depth), _ = toy_cells(item["name"])
        middle = Vector(((found[0] + found[1]) / 2 - w / 2, -depth / 2, found[2])) * size
        middle.rotate(Euler([math.radians(a) for a in (tilt, lean, turn)]))
        item["at"] = [a - b for a, b in zip(item["eyes_at"], middle)]
    stage.make(item, protos, models, people, number)
    if item.get("face", "none") != "none":
        store.group(lambda: add_face(item["name"], item["face"], item.get("look", (0, 0)), found, item.get("face_size", 1)), item["at"], (tilt, lean, turn), size)


def render(a):
    sys.path[:0] = [HERE]
    import bpy, stage
    import storefront as sf
    import render as voxels
    sf.OPT = a
    a.samples = a.samples or (10 if a.draft else 80)
    a.threads, a.scale, a.pack, a.plates, a.shot = os.cpu_count() or 4, 1, None, None, "icon"
    px = round((448 if a.draft else SIZE) * ROOM)
    recipes = {os.path.splitext(os.path.basename(p))[0]: json.load(open(p)) for p in a.recipes}
    jobs = [(icon, slot, key, r, opt["items"]) for icon, r in recipes.items() for slot, s in r["slots"].items() for key, opt in s["options"].items()
            if "items" in opt and (not a.only or f"{slot}:{key}" in a.only or slot in a.only or f"{icon}/{slot}" in a.only)]
    a.scenes = [{"layers": {"toy": items}} for *_, items in jobs]
    models = stage.game_files(a.cache)
    for icon, slot, key, r, items in jobs:
        t = time.time()
        s = sf.base((150, 160, 230), r.get("ambient", 1.0))
        stage.light(r)
        protos = stage.coin_protos()
        sf.LAYERS.clear()
        people = {}
        before = set(bpy.data.objects)
        for n, item in enumerate(items):
            add_item(stage, item, protos, models, people, n)
        sf.LAYERS["toy"] = [o.name for o in set(bpy.data.objects) - before if o.type in sf.SEEN and not o.hide_render]
        c = r["camera"]
        cam = voxels.camera(c["target"], c["dist"], c.get("az", 0), c.get("el", 6), c.get("lens", 80) / ROOM)
        s.render.resolution_x = s.render.resolution_y = px
        bpy.context.view_layer.update()
        im = stage.shoot(px, px, "toy")["toy"]
        os.makedirs(f"{a.out}/{icon}", exist_ok=True)
        im.save(f"{a.out}/{icon}/{slot}-{key}.png")
        print(f"LAYER {icon} {slot}:{key} {time.time() - t:.0f}s", flush=True)


def room(a):
    """The game's Arcade in grey, softly blurred."""
    sys.path[:0] = [HERE]
    import bpy, stage
    import storefront as sf
    import render as voxels
    from PIL import ImageFilter, ImageOps
    sf.OPT = a
    a.samples, a.threads, a.scale, a.pack, a.plates, a.shot, a.scenes = a.samples or 40, os.cpu_count() or 4, 1, None, None, "room", []
    stage.game_files(a.cache)
    s = sf.base()
    stage.light({"light": "punchy", "lights": .68})
    with sf.layer("back"):
        stage.arcade({"stage": 4, "spot": [0, 14], "toward": [-24, -30]})
    voxels.camera([0, 0, 22], 108, 0, 4, 40)
    s.render.resolution_x = s.render.resolution_y = SIZE
    bpy.context.view_layer.update()
    im = stage.shoot(SIZE, SIZE, "back")["back"].convert("RGB").convert("L")
    ImageOps.autocontrast(im.filter(ImageFilter.GaussianBlur(5)), 1).save(f"{a.out}/room.jpg", quality=88)


def page(a):
    from PIL import Image
    def uri(data, kind):
        return f"data:{kind};base64," + base64.b64encode(data).decode()
    def thumb(path):  # the button's picture: the part alone, small
        im, out = Image.open(path).convert("RGBA"), io.BytesIO()
        im = im.crop(im.getchannel("A").getbbox())
        im.thumbnail((150, 150), Image.LANCZOS)
        im.save(out, "WEBP", quality=88)
        return uri(out.getvalue(), "image/webp")
    def picture(path):
        im, out = Image.open(path).convert("RGBA"), io.BytesIO()
        if im.width != round(SIZE * ROOM):  # a draft
            im = im.resize((round(SIZE * ROOM),) * 2)
        im.save(out, "WEBP", quality=93, method=4)
        return uri(out.getvalue(), "image/webp")
    path = lambda name, slot, key, o: f"{a.out}/{o.get('from', f'{name}/{slot}-{key}')}.png"
    pics = {}  # each layer once, however many icons borrow it
    def keep(file):
        key = os.path.relpath(file, a.out)[:-4]
        if key not in pics:
            pics[key] = picture(file)
        return key
    icons = []
    for p in a.recipes:
        r, name = json.load(open(p)), os.path.splitext(os.path.basename(p))[0]
        slots = {s: {"label": v["label"], "options": [{"id": k, "label": o["label"], "src": keep(path(name, s, k, o)), "thumb": thumb(path(name, s, k, o))} for k, o in v["options"].items()]}
                 for s, v in r["slots"].items()}
        icons.append({"id": name, "name": r["name"], "idea": r["idea"], "slots": slots, "design": r["design"]})
    font = uri(open(f"{HERE}/fonts/LuckiestGuy-Regular.ttf", "rb").read(), "font/ttf")
    html = open(f"{HERE}/icon.html", encoding="utf-8").read()
    data = json.dumps({"icons": icons, "pics": pics, "room": uri(open(f"{a.out}/room.jpg", "rb").read(), "image/jpeg")})
    open(a.page, "w", encoding="utf-8").write(html.replace("/*FONT*/", font).replace("/*DATA*/null", data.replace("</", "<\\/")))
    print("PAGE", a.page, f"{os.path.getsize(a.page) / 1e6:.1f} MB")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("job", choices=("render", "room", "page"))
    p.add_argument("recipes", nargs="*")
    p.add_argument("--library", default=os.environ.get("THUMBKIT_LIBRARY"))
    p.add_argument("--out", required=True)
    p.add_argument("--draft", action="store_true")
    p.add_argument("--samples", type=int)
    p.add_argument("--only", nargs="*", help="slot, slot:option or icon/slot")
    p.add_argument("--page", default="icon-editor.html")
    p.add_argument("--cache", default="/tmp/thumbkit_game")
    a = p.parse_args()
    a.out = os.path.abspath(a.out)
    os.makedirs(a.out, exist_ok=True)
    {"render": render, "room": room, "page": page}[a.job](a)
