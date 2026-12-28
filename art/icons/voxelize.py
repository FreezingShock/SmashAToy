"""Turns the claw machines' part lists into the voxel grids claw.py draws its icons from.

    lune run tools/dump_models /tmp/models.json && python3 art/icons/voxelize.py /tmp/models.json

Run it again after changing a machine, then build.py. Writes machines.npz beside this file.
"""
import json
import pathlib
import sys

import numpy as np

from voxicon import RAMP

N = 44       # voxels each way
STAGE = 3    # the grandest look is the easiest to tell apart when small
HERE = pathlib.Path(__file__).parent


def grids(parts):
    solid = [p for p in parts if p.get('transparency', 0) < .3]
    corners = []
    for p in solid:
        m, half = np.abs(np.array(p['matrix']).reshape(3, 3)), np.array(p['size']) / 2
        corners += [np.array(p['pos']) - m @ half, np.array(p['pos']) + m @ half]
    low, high = np.min(corners, 0), np.max(corners, 0)
    step = max(high - low) / (N - 1)
    axis = (np.arange(N) - N / 2 + .5) * step
    x, y, z = np.meshgrid(axis, axis, axis, indexing='ij')
    at = np.stack([x, y, z], -1) + (low + high) / 2
    color, neon = np.zeros((N, N, N), np.uint8), np.zeros((N, N, N), bool)
    # small parts are drawn last and at least one voxel thick, so faces and lights survive
    for p in sorted(solid, key=lambda p: -np.prod(p['size'])):
        local = (at - p['pos']) @ np.array(p['matrix']).reshape(3, 3)
        half = np.maximum(np.array(p['size']) / 2, step * .5)
        if p.get('shape') == 'Ball':
            inside = np.sum((local / half) ** 2, -1) <= 1
        elif p.get('shape') == 'Cylinder':
            inside = (np.abs(local[..., 0]) <= half[0]) & (np.sum((local[..., 1:] / half[1:]) ** 2, -1) <= 1)
        else:
            inside = np.all(np.abs(local) <= half, -1)
        near = np.argmin(np.sum((RAMP[:, 1] - np.array(p['color'])) ** 2 * [.3, .59, .11], -1))
        color[inside], neon[inside] = near + 1, p.get('material') == 'Neon'
    return color, neon


if __name__ == '__main__':
    out = {}
    for model in json.load(open(sys.argv[1])):
        name, _, stage = model['id'].rpartition('_')
        if name.startswith('claw_') and stage == str(STAGE):
            out[name], out[name + '_neon'] = grids(model['parts'])
    np.savez_compressed(HERE / 'machines.npz', **out)
    print(len(out) // 2, 'machines')
