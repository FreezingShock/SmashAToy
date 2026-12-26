"""The first seven, which Nate approved on 2026-12-26 ("these are all amazing"). Copy these when writing others."""
import numpy as np

from make import B5, mix
from polish import Polish, rise

G4 = 392

RECIPES = {
    # Nate: "a bit deep". The lower copy is quieter and higher than in the first version, and so is the body.
    "hit_hammer": Polish(6, (3200, 5), lambda k: [
        (-13, 0, k.low(230, 140, 0.26, 10)),
        (-15, 0.012, mix(k.grain(300, 1800, 0.2), k.crumbs(4, 0.05, 0.22, 420, 900) * 0.9)),
    ], (-13, 0.42, 2600), under=(0.72, 0.36), bass=3, trim=2.4),
    "hit_toy": Polish(6, (3200, 5), lambda k: [
        (-9, 0, k.low(230, 150, 0.24, 10)),
        (-14, 0.02, mix(k.grain(500, 2400, 0.18), k.crumbs(6, 0.05, 0.32, 420, 1100) * 1.1)),
    ], (-13, 0.36, 3000), trim=1.1),
    "swing": Polish(12, (2500, 4), lambda k: [
        (-10, 0, rise(k.grain(200, 520, 0.26, 70), 70)),
        (-15, 0.04, k.grain(700, 1600, 0.22, 60)),
    ], (-12, 0.28, 1800), trim=-0.3),
    "pickup": Polish(5, (4000, 5), lambda k: [
        (-11, 0, k.low(442, 440, 0.16, 8)),
        (-18, 0.004, mix(k.grain(900, 3000, 0.05, 6), k.crumbs(1, 0, 0, 500, 700) * 0.8)),
    ], (-13, 0.30, 3200), trim=-1.3),
    "coin_tick": Polish(5, (4000, 5), lambda k: [
        (-11, 0, k.low(495, 493.9, 0.15, 8)),
        (-17, 0.018, k.shine(2 * B5, 0.16)),
    ], (-13, 0.32, 3600), trim=-1.4),
    "button": Polish(4, (3200, 5), lambda k: [
        (-9, 0, k.low(262, 220, 0.13, 8)),
        (-17, 0.003, k.grain(700, 2600, 0.05, 6)),
    ], (-14, 0.20, 3000), takes=1),
    "bought": Polish(7, (3600, 5), lambda k: [
        (-10, 0, k.low(180, 98, 0.36, 14)),
        (-12, 0.06, k.pad([G4, G4 * 1.26, G4 * 1.498], 0.95, 110)),
    ], (-11, 0.75, 3600), takes=1, trim=2.5),
}


def climb(n): return 0.9 * 2 ** (min(n + 1, 10) / 14)  # as Voxels.luau does it


def fight():
    """A hammer fight, the parts, the sale, a purchase: the scene Nate listened to, as the game asks for it."""
    out = []
    for i in range(7):
        t = 0.1 + i * 0.5
        out += [(t, "swing", 1, 1), (t + 0.14, "hit_hammer", (1, 0.97, 1.03)[i % 3], 1)]
        if i % 2:
            out.append((t + 0.14, "hit_toy", 0.85, 0.6))
    out.append((3.55, "hit_toy", 0.72, 0.9))
    out += [(3.95 + i * 0.05, "pickup", climb, 1) for i in range(34)]
    out += [(6.5 + i * 0.06, "coin_tick", 1 + 0.025 * i, 1) for i in range(24)]
    return out + [(6.1, "button", 1, 1), (8.5, "button", 1, 1), (8.75, "bought", 1, 1)]


def pile_up():
    """The worst minute of a smash: blows, a toy breaking, a pile of parts, coins landing and a button, all at once."""
    out = [(t, "swing", 1, 1) for t in np.arange(0, 6, 0.5)] + [(t + 0.14, "hit_hammer", 1, 1) for t in np.arange(0, 6, 0.5)]
    out += [(t + 0.14, "hit_toy", 0.85, 0.6) for t in np.arange(0, 6, 0.5)]
    out += [(t, "pickup", climb, 1) for t in np.arange(0.4, 6, 0.05)] + [(t, "coin_tick", 1.2, 1) for t in np.arange(2, 5, 0.06)]
    return out + [(3, "button", 1, 1), (3.3, "bought", 1, 1), (4.2, "button", 1, 1)]


SCENES = {"fight": fight, "pile_up": pile_up}
