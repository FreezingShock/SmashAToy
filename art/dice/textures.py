"""Renders the surfaces of the nine kinds of dice in Blender: python art/dice/textures.py [kind ...]
(needs bpy, numpy and Pillow)

Every tile is a little relief of 32 x 32 voxels, seen from straight above, that repeats without a seam.
Upload the files in png/ to Roblox and put the ids in src/shared/DiceTextures.luau; without an id a die
shows its plain parts.
"""
import sys
from pathlib import Path
import bpy
import numpy as np

N, SIZE = 32, 256
OUT = Path(__file__).resolve().parent / "png"


def noise(seed, *waves):
    """Smooth noise from 0 to 1 that repeats after N cells; `waves` are (cells per tile, weight)."""
    rng, total = np.random.default_rng(seed), np.zeros((N, N))
    at = np.arange(N) / N
    for cells, weight in waves:
        grid = rng.random((cells, cells))
        x = at * cells
        i, f = np.floor(x).astype(int), x - np.floor(x)
        f = f * f * (3 - 2 * f)
        rows = grid[i % cells] * (1 - f)[:, None] + grid[(i + 1) % cells] * f[:, None]
        total += weight * (rows[:, i % cells] * (1 - f) + rows[:, (i + 1) % cells] * f)
    total -= total.min()
    return total / total.max()


def ramp(value, *stops):
    """Colors for values from 0 to 1; stops are (value, (r, g, b))."""
    at = [s[0] for s in stops]
    return np.stack([np.interp(value, at, [s[1][c] / 255 for s in stops]) for c in range(3)], -1)


def spots(seed, count):
    rng, out = np.random.default_rng(seed), np.zeros((N, N))
    out[rng.integers(0, N, count), rng.integers(0, N, count)] = 1
    return out


# each kind gives heights (cells), colors (0 to 1) and how strongly each voxel shines by itself
def oak():
    y, x = np.mgrid[0:N, 0:N]
    grain = noise(1, (4, 1), (16, .7))
    ring = (np.sin((x + 5 * noise(2, (2, 1))) * 2 * np.pi / 8) + 1) / 2
    v = .55 * ring + .45 * grain
    seam = (y % 8 == 0)
    return np.where(seam, 0, .5 + v * .6), ramp(np.where(seam, 0, .2 + .8 * v), (0, (58, 30, 14)), (.4, (140, 84, 44)), (1, (206, 142, 84))), np.zeros((N, N))


def frost():
    v = noise(3, (4, 1), (8, .6), (16, .3))
    crack = np.abs(noise(4, (4, 1), (8, .4)) - .5) < .035
    return v * 1.6, np.where(crack[..., None], 1, ramp(v, (0, (56, 140, 214)), (.5, (128, 208, 250)), (1, (236, 252, 255)))), np.where(crack, .8, .1)


def inferno():
    v = noise(5, (4, 1), (8, .6), (16, .25))
    hot = np.clip((np.abs(v - .5) * -9 + 1.25), 0, 1)
    return (1 - hot) * 1.8, ramp(hot, (0, (40, 24, 28)), (.35, (120, 26, 10)), (.65, (255, 90, 14)), (1, (255, 226, 96))), hot * 1.4


def thunder():
    v = noise(6, (3, 1), (8, .5), (16, .3))
    bolt = np.zeros((N, N))
    rng = np.random.default_rng(8)
    for start in (6, 20):
        x = start
        steps = list(rng.integers(-2, 3, N - 1))
        steps.append(-sum(steps))
        for y in range(N):
            for k in range(0, steps[y] + (1 if steps[y] >= 0 else -1), 1 if steps[y] >= 0 else -1):
                bolt[y, (x + k) % N] = 1
            x += steps[y]
    return v * 2, np.where(bolt[..., None] > 0, np.array([1, .95, .45]), ramp(v, (0, (14, 20, 66)), (.6, (46, 72, 170)), (1, (130, 160, 236)))), bolt * 2.2


def midas():
    v = noise(9, (8, 1), (16, .8))
    y, x = np.mgrid[0:N, 0:N]
    brick = ((y % 8 == 0) | ((x + (y // 8 % 2) * 8) % 16 == 0))
    return np.where(brick, 0, .8 + .5 * v), ramp(np.where(brick, 0, .35 + .65 * v), (0, (140, 74, 4)), (.4, (232, 156, 26)), (1, (255, 230, 120))), np.where(v > .85, .5, .08)


def brilliant():
    y, x = np.mgrid[0:N, 0:N]
    facet = (np.abs((x % 16) - 7.5) + np.abs((y % 16) - 7.5)) / 15
    side = np.where((x % 16 < 8) ^ (y % 16 < 8), .25, 0)
    v = np.clip(1 - facet + side, 0, 1)
    return v * 3, ramp(v, (0, (34, 116, 190)), (.5, (104, 190, 226)), (1, (206, 246, 255))), np.where(v > .9, .6, .05)


def prism():
    y, x = np.mgrid[0:N, 0:N]
    h = ((x + y) / N) % 1
    wave = lambda o: np.clip(np.abs((h * 6 + o) % 6 - 3) - 1, 0, 1)
    c = np.stack([wave(0), wave(4), wave(2)], -1) * .85 + .15
    v = noise(10, (16, 1))
    return .5 + v, c * (.7 + .3 * v)[..., None], .45 + .3 * v


def galaxy():
    v = noise(11, (3, 1), (6, .6), (16, .25))
    w = noise(12, (4, 1), (8, .5))
    star = spots(13, 34)
    c = ramp(v, (0, (10, 6, 40)), (.45, (52, 22, 130)), (.75, (170, 50, 200)), (1, (255, 140, 230))) + ramp(w, (0, (0, 0, 0)), (.6, (0, 10, 40)), (1, (20, 90, 160)))
    return v * 1.2, np.where(star[..., None] > 0, 1, np.clip(c, 0, 1)), np.where(star > 0, 3, v ** 2 * .9)


def celestial():
    v = noise(14, (4, 1), (8, .5), (16, .25))
    vein = np.clip(1.3 - np.abs(v - .5) * 22, 0, 1)
    return .8 - vein * .5, ramp(np.maximum(vein, .22 * noise(15, (8, 1), (16, 1))), (0, (206, 198, 196)), (.4, (232, 190, 112)), (1, (236, 146, 26))), vein * .45


KINDS = dict(oak=oak, frost=frost, inferno=inferno, thunder=thunder, midas=midas, brilliant=brilliant, prism=prism, galaxy=galaxy, celestial=celestial)


def render(name):
    height, color, shine = KINDS[name]()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    # one mesh of boxes, laid out three tiles wide so that light and shadow run over the seams too
    pad = 6
    verts, faces, colors, glows = [], [], [], []
    for y in range(-pad, N + pad):
        for x in range(-pad, N + pad):
            h, c, g = height[y % N, x % N], color[y % N, x % N], shine[y % N, x % N]
            i, a = len(verts), .03
            for z in (-3, h):
                verts += [(x + a, y + a, z), (x + 1 - a, y + a, z), (x + 1 - a, y + 1 - a, z), (x + a, y + 1 - a, z)]
            for f in ((4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
                faces.append([i + k for k in f])
                colors.append(c)
                glows.append(g)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    tint = mesh.attributes.new("tint", "FLOAT_COLOR", "FACE")
    linear = np.power(np.clip(np.array(colors), 0, 1), 2.2)
    tint.data.foreach_set("color", np.concatenate([linear, np.ones((len(faces), 1))], 1).astype("f").ravel())
    glow = mesh.attributes.new("glow", "FLOAT", "FACE")
    glow.data.foreach_set("value", np.array(glows, "f"))
    thing = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(thing)
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = .35
    shader.inputs["Metallic"].default_value = .55 if name == "midas" else 0
    for attribute, socket, output in (("tint", "Base Color", "Color"), ("tint", "Emission Color", "Color"), ("glow", "Emission Strength", "Fac")):
        node = nodes.new("ShaderNodeAttribute")
        node.attribute_name = attribute
        links.new(node.outputs[output], shader.inputs[socket])
    mesh.materials.append(material)
    lamp = bpy.data.lights.new("sun", "SUN")
    lamp.energy, lamp.angle = 3.2, .3
    sun = bpy.data.objects.new("sun", lamp)
    sun.rotation_euler = (.7, -.5, 0)
    scene.collection.objects.link(sun)
    scene.world = bpy.data.worlds.new("sky")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.75, .8, 1, 1)
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = .9
    lens = bpy.data.cameras.new("eye")
    lens.type, lens.ortho_scale = "ORTHO", N
    eye = bpy.data.objects.new("eye", lens)
    eye.location = (N / 2, N / 2, 40)
    scene.collection.objects.link(eye)
    scene.camera = eye
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.use_denoising, scene.cycles.max_bounces = 48, False, 3
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x = scene.render.resolution_y = SIZE
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.filepath = str(OUT / name)
    bpy.ops.render.render(write_still=True)


for kind in sys.argv[1:] or KINDS:
    render(kind)
    print(kind)
