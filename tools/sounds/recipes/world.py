"""The world round the machines: walking, talking, travelling, workers, and the trip to the rebirth area."""
import os
import numpy as np
from make import C5, D5, E5, G4, SR, TAU, mix, secs
from polish import ART, Polish, read, rise

C4, D4, B4 = 261.6, 293.7, 493.9


def hum(s, f0, f1, d):
    """A small friendly 'mm': a warm tone with the two humps a mouth gives it."""
    t = secs(d)
    f = np.linspace(f0, f1, len(t))
    phase = TAU * np.cumsum(f) / SR
    out = sum(np.sin(phase * k) * np.exp(-((f0 * k - 480) / 260) ** 2) + 0.3 * np.sin(phase * k) * np.exp(-((f0 * k - 1150) / 300) ** 2) for k in range(1, 7)) + 0.5 * np.sin(phase)
    return out * np.sin(np.pi * np.minimum(1, t / d)) ** 0.8


def shoe(s):
    return mix(s.hit(0.95, 0.1, 0.06) * 0.6, (0.028, rise(s.hit(0.8, 0.1, 0.05), 5), 0.4))


RECIPES = {
    "step": Polish(5, (1200, 10), lambda k: [
        (-9, 0, k.low(k.near(200, 0.06), 160, 0.07, 6)),
        (-10, 0.004, k.grain(300, 1100, 0.06, 12)),
    ], (-17, 0.14, 1600), style="B", core=shoe),
    "jump": Polish(16, (2000, 6), lambda k: [
        (-13, 0, k.low(200, 260, 0.12, 14)),
    ], (-15, 0.2, 1800), takes=1, style="C", core=lambda s: s.air(0.16, 350, 900)),
    "land": Polish(6, (1200, 9), lambda k: [
        (-9, 0, k.low(210, 150, 0.14, 8)),
        (-11, 0.005, k.grain(250, 1000, 0.12, 14)),
    ], (-15, 0.2, 1600), takes=1, style="B", core=lambda s: mix(s.hit(0.95, 0.1, 0.1), (0.03, rise(s.hit(0.85, 0.1, 0.07), 5), 0.5))),
    "sprint_on": Polish(20, (2200, 6), lambda k: [
        (-14, 0.05, k.low(180, 240, 0.2, 30)),
        (-15, 0.04, k.grain(400, 1400, 0.25, 70)),
    ], (-14, 0.3, 2000), takes=1, style="C", core=lambda s: s.air(0.28, 350, 1500)),
    "talk": Polish(8, (2000, 8), lambda k: [
        (-12, 0, k.low(k.near(280, 0.05), 270, 0.08, 8)),
    ], (-17, 0.12, 2000), style="B", core=lambda s: hum(s, 285, 262, 0.085)),
    "teleport_out": Polish(18, (3000, 6), lambda k: [
        (-13, 0, k.low(150, 260, 0.6, 60)),
        (-13, 0.1, rise(k.pad([G4, D5], 0.8, 160), 120)),
    ], (-11, 0.7, 3000), takes=1, style="B",
        core=lambda s: mix(s.air(0.62, 300, 1900) * 0.5, *[(0.05 + 0.085 * i, rise(s.note(f, 0.22), 5), 0.4 + 0.03 * i) for i, f in enumerate((G4 / 2, C4, D4, G4, C5, D5))])),
    "teleport_in": Polish(14, (3000, 6), lambda k: [
        (-12, 0.42, k.low(220, 160, 0.3, 14)),
        (-13, 0.05, k.pad([C5, G4], 0.8, 140)),
    ], (-11, 0.7, 2800), takes=1, style="B",
        core=lambda s: mix(s.air(0.5, 1700, 300) * 0.45, *[(0.03 + 0.08 * i, rise(s.note(f, 0.2), 5), 0.5 - 0.04 * i) for i, f in enumerate((D5, C5, G4, D4, C4))], (0.43, rise(s.hit(0.7, 0.2, 0.12), 6), 0.5))),
    "courier": Polish(6, (2600, 7), lambda k: [
        (-12, 0, k.low(230, 190, 0.2, 12)),
        (-14, 0.2, k.pad([C5, E5], 0.6, 90)),
    ], (-12, 0.45, 2800), takes=1, style="B",
        core=lambda s: mix(s.hit(0.5, 0.25, 0.09) * 0.6, (0.12, rise(s.hit(0.5, 0.25, 0.09), 5), 0.5), (0.25, rise(s.note(C5, 0.2), 5), 0.55), (0.33, rise(s.note(E5, 0.28), 5), 0.55))),
    "whisper": Polish(10, (2800, 7), lambda k: [
        (-13, 0, k.low(B4 / 2, B4 / 2, 0.24, 20)),
        (-14, 0.1, k.pad([B4, E5], 0.7, 100)),
    ], (-12, 0.5, 2800), takes=1, style="B", core=lambda s: mix(s.note(E5, 0.18) * 0.6, (0.11, rise(s.note(B4, 0.26), 8), 0.6))),
}


# rebirth_title loses 91 ms of near silence at its start, so its call has to come that much later. check.py compares the two
# unshifted and says LOOK; lined up they are 0.4 dB apart.
def trip(name, up=9, shelf=(3600, 4)):
    """The trip's sounds were cut to its camera (tools/music/rebirth.py): their own file is the core, softened, with a room."""
    RECIPES[name] = Polish(up, shelf, lambda k: [], (-13, 0.6, 2800), takes=1, core=lambda s: read(os.path.join(ART, f"{name}_C.ogg")))


for name in ("rebirth_apart", "rebirth_open", "rebirth_dive", "rebirth_title", "rebirth_arrive", "star_run", "star_gather", "star_buy_1", "star_buy_2",
             "star_buy_3", "star_wake", "rebirth_hatch", "rebirth_rise", "rebirth_rebuild", "rebirth_shut"):
    trip(name, *((3, (6000, 3)) if name == "rebirth_title" else ()))  # it opens with a hit


def stroll():
    """Walk through the hall, run, jump, talk to someone, a worker delivers, teleport home, and smash a toy there."""
    out = [(0.2 + i * 0.36, "step", 1, 1) for i in range(5)] + [(2.0, "sprint_on", 1, 1)] + [(2.2 + i * 0.25, "step", 1.06, 1) for i in range(5)]
    out += [(3.5, "jump", 1, 1), (4.05, "land", 1, 1), (4.4, "step", 1, 1), (4.76, "step", 1, 1), (5.2, "prompt", 1, 1)]
    out += [(5.5 + i * 0.105, "talk", 1 + 0.07 * ((i * 5) % 4 - 1.5), 1) for i in range(16)] + [(7.6, "button", 1, 1)]
    out += [(8.2, "courier", 1, 1), (9.4, "whisper", 1, 1), (10.4, "button", 1, 1), (10.55, "teleport_out", 1, 1), (11.9, "teleport_in", 1, 1)]
    out += [(12.8 + i * 0.36, "step", 1, 1) for i in range(3)]
    for i in range(4):
        out += [(13.9 + i * 0.5, "swing", 1, 1), (14.04 + i * 0.5, "hit_hammer", 1, 1)]
    return sorted(out + [(14.55, "hit_toy", 0.85, 0.6), (15.0, "courier", 1, 1)], key=lambda e: e[0])


def ascend():
    """The trip to the rebirth area, with the waiting taken out."""
    out = [(0.1, "rebirth_apart"), (1.4, "rebirth_open"), (3.4, "rebirth_dive"), (5.0, "rebirth_title"), (7.0, "rebirth_arrive")]
    out += [(9.6 + i * 0.16, "star_run", 1 + 0.12 * i) for i in range(5)] + [(10.5, "star_gather"), (11.2, "star_buy_2"), (12.6, "star_wake"), (12.8, "star_wake", 1.15)]
    out += [(14.0, "rebirth_hatch"), (15.4, "rebirth_rise"), (17.4, "rebirth_rebuild"), (18.8, "rebirth_shut")]
    return [(e[0], e[1], e[2] if len(e) > 2 else 1, 1) for e in out]


SCENES = {"stroll": stroll, "ascend": ascend}
