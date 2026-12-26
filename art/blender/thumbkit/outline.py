"""Sticker outlines, drawn after the render with numpy (inside Blender, or any Python that has numpy).

Each object carries a group number in `pass_index`. One cheap extra render gives, for every pixel,
the group and the distance from the camera; the lines are grown from that, outside each group's
silhouette, and never over something that stands in front.

Groups: 0 background (never covers a line), 1 player and tool, 2 toy, 3 big chunks,
4 small cubes, 9 loose things that can stand in front (coins)."""
import struct
import zlib

import numpy as np

PLAYER, TOY, CHUNKS, CUBES, OCCLUDER = 1, 2, 3, 4, 9
# widths are pixels at 1920 wide; they scale with the picture
DEFAULTS = {
    "player": {"color": [255, 255, 255], "width": 24},
    "toy": {"color": [255, 30, 30], "width": 14},
    "chunks": {"color": [255, 30, 30], "width": 10},
    "cubes": {"color": [255, 30, 30], "width": 5},
}
ORDER = (("cubes", CUBES), ("chunks", CHUNKS), ("toy", TOY), ("player", PLAYER))  # last is on top


# pictures -------------------------------------------------------------------------

def load(path):
    """A picture as float RGBA, top row first, values exactly as stored."""
    import bpy
    im = bpy.data.images.load(path, check_existing=False)
    w, h = im.size
    a = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(a)
    bpy.data.images.remove(im)
    return a.reshape(h, w, 4)[::-1]


def save_png(path, rgb):
    """8-bit RGB PNG, smallest zlib setting, no colour management."""
    a = (np.clip(rgb[..., :3], 0, 1) * 255 + .5).astype(np.uint8)
    h, w = a.shape[:2]
    # "up" filter: each row minus the one above
    d = a.reshape(h, w * 3).astype(np.int16)
    d[1:] -= a.reshape(h, w * 3)[:-1]
    raw = np.concatenate([np.full((h, 1), 2, np.uint8), (d & 255).astype(np.uint8)], axis=1).tobytes()

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


# the group and depth render ---------------------------------------------------------

def id_render(path, width, height):
    """Renders group (red) and camera distance / 100 (green) at twice the size, one sample."""
    import bpy
    s = bpy.context.scene
    r, c, im, vs = s.render, s.cycles, s.render.image_settings, s.view_settings
    m = bpy.data.materials.new("TK_id")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    info, cam = nt.nodes.new("ShaderNodeObjectInfo"), nt.nodes.new("ShaderNodeCameraData")
    div = nt.nodes.new("ShaderNodeMath")
    div.operation, div.inputs[1].default_value = "DIVIDE", 100.0
    mix = nt.nodes.new("ShaderNodeCombineColor")
    emit, out = nt.nodes.new("ShaderNodeEmission"), nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(info.outputs["Object Index"], mix.inputs[0])
    nt.links.new(cam.outputs["View Z Depth"], div.inputs[0])
    nt.links.new(div.outputs[0], mix.inputs[1])
    nt.links.new(mix.outputs[0], emit.inputs[0])
    nt.links.new(emit.outputs[0], out.inputs[0])

    dof = s.camera.data.dof.use_dof
    keep = (r.resolution_x, r.resolution_y, r.resolution_percentage, r.filepath, r.use_compositing, r.film_transparent,
            r.filter_size, c.samples, c.use_denoising, c.use_adaptive_sampling, im.file_format, im.color_mode,
            im.color_depth, vs.view_transform, vs.exposure)
    layer = bpy.context.view_layer
    layer.material_override = m
    s.camera.data.dof.use_dof = False
    r.resolution_x, r.resolution_y, r.resolution_percentage = width * 2, height * 2, 100
    r.use_compositing, r.film_transparent, r.filter_size = False, True, .01
    c.samples, c.use_denoising, c.use_adaptive_sampling = 1, False, False
    im.file_format, im.color_mode, im.color_depth = "OPEN_EXR", "RGBA", "32"
    vs.view_transform, vs.exposure = "Raw", 0
    r.filepath = path
    bpy.ops.render.render(write_still=True)
    layer.material_override = None
    s.camera.data.dof.use_dof = dof
    (r.resolution_x, r.resolution_y, r.resolution_percentage, r.filepath, r.use_compositing, r.film_transparent,
     r.filter_size, c.samples, c.use_denoising, c.use_adaptive_sampling, im.file_format, im.color_mode,
     im.color_depth) = keep[:13]
    vs.view_transform, vs.exposure = keep[13:]
    bpy.data.materials.remove(m)
    a = load(path)
    ids = np.where(a[..., 3] > .5, np.rint(a[..., 0]), 0).astype(np.uint8)
    depth = np.where(a[..., 3] > .5, a[..., 1] * 100, 1e6).astype(np.float32)
    return ids, depth


# shapes ---------------------------------------------------------------------------

def dilate(m, r):
    """Grows a mask with a round brush of radius r."""
    n = int(r)
    h, w = m.shape
    total = np.zeros((h, w + 1), np.int32)
    np.cumsum(m, axis=1, out=total[:, 1:])
    x = np.arange(w)
    out = np.zeros_like(m)
    for dy in range(-n, n + 1):
        half = int((r * r - dy * dy) ** .5)
        row = total[:, np.minimum(x + half + 1, w)] - total[:, np.maximum(x - half, 0)] > 0
        out[max(dy, 0):h + min(dy, 0)] |= row[max(-dy, 0):h + min(-dy, 0)]
    return out


def close(m, r):
    """Fills slivers and pinholes narrower than 2r, keeping the outer size."""
    n = int(r) + 2
    p = np.pad(m, n)
    return (~dilate(~dilate(p, r), r))[n:-n, n:-n]


def fill_holes(m):
    """Everything the outside cannot reach belongs to the shape."""
    free = np.pad(~m, 1, constant_values=True)
    seen = np.zeros_like(free)
    seen[0], seen[-1], seen[:, 0], seen[:, -1] = True, True, True, True
    count = 0
    while True:
        # sweep runs of free pixels both ways until nothing changes
        for axis in (1, 0):
            f, s = (free, seen) if axis else (free.T, seen.T)
            run = np.cumsum(~f, axis=1, dtype=np.int32)  # same number = same unbroken run
            run += np.arange(f.shape[0], dtype=np.int32)[:, None] * (f.shape[1] + 1)
            hit = np.zeros(f.shape[0] * (f.shape[1] + 1) + 1, bool)
            hit[run[s & f]] = True
            s |= hit[run] & f
        now = int(seen.sum())
        if now == count:
            return ~seen[1:-1, 1:-1]
        count = now


def halve(m):
    """A double-size mask to smooth coverage at the picture's size."""
    h, w = m.shape
    return m.reshape(h // 2, 2, w // 2, 2).mean(axis=(1, 3), dtype=np.float32)


def nearest_depth(depth, shape, r):
    """For pixels around a shape: roughly how far away the closest part of the shape is."""
    far = np.where(shape, depth, 1e6).astype(np.float32)
    step = max(1, int(r / 3))
    for _ in range(4):
        for dy, dx in ((0, step), (0, -step), (step, 0), (-step, 0), (step, step), (step, -step), (-step, step), (-step, -step)):
            np.minimum(far, np.roll(far, (dy, dx), (0, 1)), out=far)
    return far


def cover(ids, depth, group, width, players_on_top=True):
    """Line coverage (0..1, picture size) for one group; `width` in picture pixels."""
    own = ids == group
    if not own.any():
        return np.zeros((ids.shape[0] // 2, ids.shape[1] // 2), np.float32)
    r = width * 2
    pad = int(r) + 16
    ys, xs = np.where(own)
    y0, y1 = max(ys.min() - pad, 0) // 2 * 2, min(ys.max() + pad, ids.shape[0]) // 2 * 2
    x0, x1 = max(xs.min() - pad, 0) // 2 * 2, min(xs.max() + pad, ids.shape[1]) // 2 * 2
    box = (slice(y0, y1), slice(x0, x1))
    i, z, mine = ids[box], depth[box], own[box]
    if group == CUBES:  # a cube seen through a gap in something nearer gets no ring of its own (a stray dot)
        mine = mine & dilate(~dilate(~mine, 8), 8)
    solid = fill_holes(close(mine, 12))
    ring = dilate(solid, r) & ~(~dilate(~solid, 1))  # tucked half a pixel under, so there is no seam
    ref = nearest_depth(z, mine, r)
    front = (i != 0) & (i != group) & (z < ref - .15)
    if players_on_top and group != PLAYER:
        front |= i == PLAYER
    ring &= ~front
    out = np.zeros(ids.shape, bool)
    out[box] = ring
    return halve(out)


def subject_mask(ids, depth):
    """The mask finish.py reads, at the picture's size: red = player and tool, green = the toy and its pieces,
    blue = loose things (coins) that stand in front of the player or the toy."""
    player = ids == PLAYER
    obj = np.isin(ids, (TOY, CHUNKS, CUBES))
    near = depth[player | obj]
    front = (ids == OCCLUDER) & (depth < (np.median(near) if near.size else 1e6))
    return np.dstack([halve(player), halve(obj), halve(front)])


def draw(rgb, ids, depth, settings=None, only=None, protect=None):
    """Lays the lines on `rgb` (picture size). `protect` is coverage no line may paint over."""
    out = rgb.copy()
    scale = rgb.shape[1] / 1920
    covers = {}
    for name, group in ORDER:
        if only and name not in only:
            continue
        look = {**DEFAULTS[name], **(settings or {}).get(name, {})}
        if not look["width"]:
            continue
        c = cover(ids, depth, group, look["width"] * scale)
        if protect is not None:
            c = c * (1 - protect)
        covers[name] = c
        out[..., :3] += (np.array(look["color"], np.float32) / 255 - out[..., :3]) * c[..., None]
    return out, covers
