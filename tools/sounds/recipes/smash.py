"""Smashing: weapons in the hand, shots and bangs, and toys breaking by what they are made of. Started from approved.py.

Bodies are quieter and higher than the first hammer's, which Nate found a bit deep.
"""
import numpy as np
from make import SR, TAU, band, mix, secs, swept
from polish import Polish, rise
from recipes.approved import climb


# instruments of this area; `s` is the clean style that draws the core -----------------
def ring(s, f, parts, d, up=5):
    """A struck thing: parts are (pitch over f, loudness, how fast it dies). A little out of true each time."""
    t = secs(d * 1.6)
    return rise(sum(g * np.sin(TAU * f * q * (1 + s.rng.uniform(-0.006, 0.006)) * t + q) * np.exp(-t * k / d) for q, g, k in parts), up)


def bits(s, n, start, end, make):
    """n little things falling after it, thinning out."""
    out = [np.zeros(9)]
    for i in range(n):
        u = i / max(1, n - 1)
        out.append((start + (end - start) * u ** 1.2 + s.rng.uniform(0, 0.012), make(), (1 - 0.65 * u) * s.rng.uniform(0.6, 1)))
    return mix(*out)


def metal(s):
    """A tin toy: the wooden knock stays, with a short dull ring and small nuts falling."""
    nut = lambda: ring(s, s.rng.uniform(900, 1700), ((1, 1, 7), (2.76, 0.3, 13)), 0.07, 3)
    return mix(s.hit(0.5, 0.6) * 0.75, (0.002, ring(s, 430, ((1, 1, 5), (2.76, 0.55, 9), (5.4, 0.18, 18)), 0.26), 0.62), (0, bits(s, 5, 0.05, 0.3, nut), 0.42))


def glass(s):
    """A small clink and falling pieces, rounded off so it never stings."""
    shard = lambda: ring(s, s.rng.uniform(1250, 2500), ((1, 1, 6), (2.4, 0.2, 13)), s.rng.uniform(0.05, 0.1), 3)
    return mix(s.hit(0.42, 0.5, 0.14) * 0.7, (0.001, ring(s, 1150, ((1, 1, 6), (1.83, 0.5, 9), (2.9, 0.22, 14)), 0.16, 4), 0.42), (0, bits(s, 8, 0.04, 0.38, shard), 0.4))


def rubber(s):
    """A thick bounce and a second, smaller one. No rattle."""
    t = secs(0.3)
    p = swept((125 + 150 * np.exp(-t * 16)) * (1 + 0.09 * np.exp(-t * 9) * np.sin(TAU * 17 * t)))
    boing = (np.sin(p) + 0.35 * np.sin(2 * p) * np.exp(-t * 12) + 0.12 * np.sin(3 * p) * np.exp(-t * 20)) * np.exp(-t * 13)
    return mix(rise(boing, 7), (0, s.hit(0.6, 0.15, 0.12), 0.45), (0.12, ring(s, 190, ((1, 1, 6), (2, 0.3, 10)), 0.1, 10), 0.3))


RECIPES = {
    # in the hand
    "hit_fists": Polish(7, (2600, 7), lambda k: [
        (-12, 0, k.low(230, 150, 0.18, 9)),
        (-14, 0.006, mix(k.grain(350, 1900, 0.12, 10), k.crumbs(2, 0.04, 0.12, 480, 900) * 0.6)),
    ], (-14, 0.26, 2600), trim=-0.6),
    "fist_slam": Polish(7, (3200, 4), lambda k: [
        (-12, 0, k.low(170, 95, 0.34, 12)),
        (-13, 0.03, mix(k.grain(280, 1700, 0.3, 24), k.crumbs(6, 0.08, 0.42, 380, 900))),
    ], (-12, 0.55, 2400), takes=2, bass=2, trim=0.6),
    "hit_nunchucks": Polish(6, (2600, 7), lambda k: [
        (-13, 0, k.low(300, 210, 0.14, 8)),
        (-15, 0.05, mix(k.grain(500, 2200, 0.1, 10), k.crumbs(2, 0.03, 0.12, 560, 1100) * 0.7)),
    ], (-14, 0.24, 3000), trim=-0.6),
    "bat_crack": Polish(6, (2800, 6), lambda k: [
        (-12, 0, k.low(240, 140, 0.24, 9)),
        (-13, 0.012, mix(k.grain(450, 2400, 0.18, 12), k.crumbs(4, 0.06, 0.26, 480, 1050) * 0.9)),
    ], (-13, 0.42, 3000), trim=-0.4),
    "swing_light": Polish(14, (2200, 4), lambda k: [
        (-10, 0, rise(k.grain(260, 620, 0.2, 50), 50)),
    ], (-13, 0.2, 2200), core=lambda s: s.air(0.19, 620, 2100), style="C", trim=3.4),
    "punch_air": Polish(16, (2000, 4), lambda k: [
        (-12, 0, rise(k.grain(200, 480, 0.14, 40), 40)),
    ], (-13, 0.16, 1700), core=lambda s: s.air(0.13, 340, 950), style="C", trim=3),
    "weapon_out": Polish(12, (3000, 4), lambda k: [
        (-11, 0.09, k.low(240, 165, 0.18, 9)),
        (-14, 0.1, k.grain(500, 1800, 0.08, 10)),
    ], (-13, 0.28, 2600), takes=2, core=lambda s: mix(s.air(0.16, 500, 1500) * 0.25, (0.09, rise(s.hit(0.42, 0.3, 0.13), 5)), (0.15, rise(s.hit(0.15, 0.35, 0.06), 5), 0.35)), style="B", trim=2.5),
    # shots, bangs and the toy's own voice
    "blaster_fire": Polish(5, (3200, 4), lambda k: [
        (-12, 0, k.low(210, 130, 0.2, 9)),
        (-14, 0.01, k.grain(400, 1900, 0.2, 14)),
    ], (-13, 0.32, 2600), trim=0.5),
    "blaster_marble": Polish(6, (3000, 6), lambda k: [
        (-9, 0, k.low(1050, 1047, 0.09, 6)),
        (-15, 0.02, k.crumbs(2, 0.02, 0.09, 700, 1300)),
    ], (-14, 0.22, 3400), trim=-1.2),
    "boom": Polish(9, (3000, 4), lambda k: [
        (-12, 0, k.low(150, 82, 0.6, 14)),
        (-13, 0.08, mix(k.grain(220, 1500, 0.75, 60), k.crumbs(9, 0.15, 0.95, 340, 900))),
    ], (-12, 0.95, 2200), takes=2, trim=0.6),
    "squeak": Polish(10, (3000, 6), lambda k: [
        (-13, 0, k.low(560, 520, 0.12, 14)),
        (-20, 0.01, k.grain(1200, 2600, 0.1, 20)),
    ], (-14, 0.22, 2800), trim=0.3),
    # a chunk coming off, by what the toy is made of; plastic keeps hit_toy
    "break_metal": Polish(5, (3000, 4), lambda k: [
        (-11, 0, k.low(230, 150, 0.22, 10)),
        (-16, 0.01, mix(k.grain(500, 2600, 0.16, 14), k.crumbs(3, 0.06, 0.28, 700, 1300) * 0.8)),
    ], (-13, 0.42, 3400), core=metal, style="B", trim=1.4),
    "break_glass": Polish(5, (3000, 6), lambda k: [
        (-11, 0, k.low(260, 180, 0.18, 9)),
        (-16, 0.03, k.crumbs(5, 0.03, 0.34, 1100, 2000)),
    ], (-13, 0.46, 3600), core=glass, style="B", trim=0.9),
    "break_rubber": Polish(6, (3000, 4), lambda k: [
        (-12, 0, k.low(190, 130, 0.2, 10)),
        (-15, 0.004, k.grain(300, 1300, 0.1, 12)),
    ], (-13, 0.3, 2200), core=rubber, style="B", trim=1.4),
    # thrown, dropped and called down
    "dynamite_throw": Polish(14, (2600, 4), lambda k: [(-12, 0, rise(k.grain(220, 560, 0.3, 80), 80)), (-16, 0.05, k.crumbs(2, 0.02, 0.2, 480, 800))], (-13, 0.3, 2200), takes=1),
    "dynamite_stick": Polish(6, (3000, 5), lambda k: [(-12, 0, k.low(300, 190, 0.16, 9)), (-14, 0.01, mix(k.grain(400, 1800, 0.1, 10), k.crumbs(2, 0.04, 0.12, 500, 900) * 0.7))], (-13, 0.28, 2600), takes=1),
    "dynamite_fuse": Polish(6, (3000, 6), lambda k: [(-15, 0, rise(k.grain(900, 2600, 0.75, 120), 120)), (-14, 0.02, k.low(500, 498, 0.5, 60))], (-14, 0.3, 3000), takes=1, trim=-1,
                            core=lambda s: mix(band(s.noise(int(SR * 0.7)), 3500, 9000) * 0.12, *[(0.75 * (1 - (1 - i / 7) ** 1.6), rise(s.note(1000 * (1 + i * 0.09), 0.05), 4), 0.8) for i in range(7)])),
    "anvil_call": Polish(6, (3200, 4), lambda k: [(-11, 0, k.low(165, 165, 0.35, 14)), (-16, 0.02, k.pad([330, 495], 0.5, 80))], (-13, 0.5, 2800), takes=1),
    "anvil_fall": Polish(7, (2800, 5), lambda k: [(-14, 0.05, rise(k.grain(300, 1100, 0.55, 200), 200))], (-13, 0.35, 2800), takes=1, trim=-0.5),
    "anvil_land": Polish(6, (2800, 5), lambda k: [(-13, 0, k.low(190, 110, 0.35, 11)), (-14, 0.02, mix(k.grain(300, 1700, 0.35, 20), k.crumbs(5, 0.08, 0.45, 420, 950))), (-17, 0.01, k.shine(830, 0.9, 20))], (-12, 0.8, 2600), takes=2, bass=2, trim=0.6),
    "zapper_charge": Polish(12, (2600, 5), lambda k: [(-13, 0, rise(k.grain(260, 900, 0.36, 120), 120))], (-13, 0.3, 2600), takes=1),
    "zapper_strike": Polish(6, (2400, 7), lambda k: [(-12, 0, k.low(210, 125, 0.3, 10)), (-14, 0.03, k.grain(400, 1800, 0.35, 24))], (-12, 0.55, 2600), takes=2, trim=-0.6),
    "zapper_crawl": Polish(5, (2200, 7), lambda k: [(-14, 0, k.low(520, 380, 0.08, 7))], (-14, 0.22, 2600), trim=-1.5),
    "chompers_wind": Polish(5, (3000, 5), lambda k: [(-14, 0, k.low(225, 225, 0.32, 30)), (-15, 0.02, k.crumbs(4, 0.02, 0.28, 600, 1100))], (-14, 0.24, 2800), takes=1, trim=-0.8),
    "chompers_bite": Polish(6, (2800, 5), lambda k: [(-12, 0, k.low(260, 180, 0.14, 9)), (-15, 0.07, k.crumbs(2, 0.0, 0.08, 520, 950))], (-14, 0.24, 2800), trim=-0.8,
                            core=lambda s: mix(rise(s.hit(0.2, 1, 0.06), 4), (0.07, rise(s.hit(0.3, 0.7, 0.08), 5)))),
    "disc_throw": Polish(14, (2600, 5), lambda k: [(-12, 0, rise(k.grain(300, 800, 0.34, 90), 90))], (-13, 0.3, 2600), takes=2),
    "disc_cut": Polish(5, (2800, 5), lambda k: [(-12, 0, k.low(450, 330, 0.1, 8)), (-15, 0.01, k.grain(600, 2200, 0.08, 9))], (-14, 0.22, 2800), trim=-1),
    "disc_catch": Polish(6, (2800, 6), lambda k: [(-11, 0, k.low(325, 240, 0.14, 9)), (-16, 0.01, k.shine(650, 0.18))], (-13, 0.28, 2800), takes=2),
    "rocket_launch": Polish(9, (2400, 6), lambda k: [(-12, 0, k.low(200, 120, 0.4, 14)), (-13, 0.08, rise(k.grain(260, 1100, 0.75, 160), 160))], (-12, 0.6, 2400), takes=1, trim=-0.4),
    "blackhole_throw": Polish(12, (2200, 6), lambda k: [(-12, 0, k.low(350, 131, 0.36, 24)), (-15, 0.04, k.grain(240, 800, 0.34, 80))], (-12, 0.45, 2200), takes=1, trim=-0.6),
    "blackhole_hum": Polish(40, (2600, 4), lambda k: [(-14, 0.1, rise(k.grain(200, 800, 0.95, 400), 400))], (-12, 0.6, 1900), takes=1, bass=3),
    "blackhole_snap": Polish(9, (2300, 6), lambda k: [(-13, 0.05, k.low(170, 95, 0.4, 13)), (-14, 0.08, k.grain(240, 1400, 0.45, 40))], (-11, 0.9, 2100), takes=1, bass=2, trim=0.4,
                             core=lambda s: mix(s.air(0.1, 600, 3500) * 0.7, (0.05, rise(s.boom(0.3), 7)), (0.05, rise(s.hit(1, 0.4), 7), 0.8))),
    "nuke_call": Polish(8, (3200, 4), lambda k: [(-12, 0, k.pad([110, 138.5], 0.6, 80))], (-12, 0.55, 2600), takes=1),
    "nuke_alarm": Polish(14, (2400, 5), lambda k: [(-13, 0, k.pad([247.5, 330], 1.2, 120))], (-13, 0.5, 2400), takes=1, trim=-1),
    "nuke_fall": Polish(14, (2600, 5), lambda k: [(-13, 0.1, rise(k.grain(220, 1000, 1.05, 500), 500))], (-13, 0.4, 2600), takes=1, trim=-0.5),
    "nuke_boom": Polish(10, (2800, 4), lambda k: [(-11, 0, k.low(130, 66, 1.0, 16)), (-12, 0.1, mix(k.grain(180, 1300, 1.5, 90), k.crumbs(16, 0.2, 1.9, 320, 850)))], (-11, 1.6, 2000), takes=1, trim=1.5),
    "weapon_ready": Polish(8, (3200, 4), lambda k: [(-11, 0, k.low(262, 262, 0.2, 10))], (-13, 0.35, 3000), takes=1, core=lambda s: mix(s.note(523.3, 0.12), (0.07, s.note(784, 0.16), 0.8)), style="B", trim=-1),
    # loose parts and the finishing blow
    "parts_land": Polish(6, (2800, 5), lambda k: [(-13, 0, k.low(210, 160, 0.12, 9)), (-14, 0.01, k.grain(300, 1400, 0.3, 60))], (-13, 0.3, 2400),
                         core=lambda s: mix(*[(0.03 + 0.5 * u ** 1.4 + s.rng.uniform(0, 0.02), rise(s.hit(s.rng.uniform(0.15, 0.5), 0.25, 0.07), 4), (1 - 0.7 * u) * s.rng.uniform(0.5, 1)) for u in np.linspace(0, 1, 9)]), style="B", trim=0),
    "parts_pile": Polish(8, (2800, 5), lambda k: [(-12, 0.1, k.low(230, 170, 0.18, 12))], (-13, 0.3, 2400), takes=2,
                         core=lambda s: mix(*[(0.045 * i, rise(s.hit(0.45 - 0.06 * i, 0.2, 0.07), 5), 0.5 + 0.12 * i) for i in range(5)]), style="B", trim=0),
    "core": Polish(8, (3000, 5), lambda k: [(-12, 0, k.low(200, 131, 0.3, 11)), (-13, 0.1, k.pad([261.6, 392], 0.95, 110))], (-11, 0.8, 3200), takes=1),
    "core_grab": Polish(7, (3400, 5), lambda k: [(-11, 0, k.low(262, 196, 0.22, 10)), (-14, 0.1, k.pad([392, 523.3], 0.7, 90)), (-19, 0.2, k.shine(2093, 0.35))], (-12, 0.7, 3400), takes=1,
                        core=lambda s: mix(s.hit(0.4, 0.4, 0.14) * 0.6, (0.03, s.run([523.3, 784, 1046.5], 0.06, 0.32))), style="B", trim=0.5),
    "finish_boom": Polish(16, (2000, 5), lambda k: [(-12, 0.1, rise(k.grain(180, 900, 1.2, 200), 200)), (-14, 0.2, k.crumbs(10, 0.1, 1.2, 320, 800))], (-10, 1.3, 1800), takes=1,
                          core=lambda s: mix(s.boom(0.5), (0.0, s.slide(196, 98, 0.9) * 0.18)), style="C", bass=3, trim=1.5),
    # the smash meter
    "meter_hot": Polish(12, (3000, 5), lambda k: [(-12, 0, k.pad([196, 294], 0.5, 90))], (-12, 0.4, 2800), takes=1,
                        core=lambda s: s.run([392, 440, 587.3], 0.08, 0.2), style="B", trim=0),
    "news_frenzy": Polish(14, (2600, 5), lambda k: [(-13, 0.3, k.low(200, 131, 0.4, 12)), (-13, 0.33, k.pad([261.6, 392, 523.3], 1.1, 90))], (-11, 0.9, 3000), takes=1, bass=2),
    "frenzy_tick": Polish(6, (3000, 5), lambda k: [(-11, 0, k.low(294, 294, 0.14, 9))], (-13, 0.3, 2800), takes=1, core=lambda s: mix(s.hit(0.3, 0.3, 0.08), s.note(587.3, 0.1) * 0.6), style="B", trim=0),
    "frenzy_over": Polish(10, (2800, 5), lambda k: [(-12, 0, k.pad([147, 220], 0.7, 90)), (-14, 0.1, k.grain(240, 900, 0.5, 90))], (-12, 0.6, 2400), takes=1,
                          core=lambda s: s.run([587.3, 440, 293.7], 0.11, 0.3), style="B", trim=0),
}


def combos():
    """Fists with their slam, nunchucks, the bat, the Marble Blaster, a bang, and the parts flying in."""
    out = [(0.1, "weapon_out", 1, 1), (2.15, "hit_fists", 1, 1), (2.15, "fist_slam", 1, 1), (2.75, "weapon_out", 1.1, 1), (5.05, "weapon_out", 0.9, 1)]
    for i in range(7):
        t = 0.35 + i * 0.25
        out += [(t - 0.07, "punch_air", 1, 1), (t, "hit_fists", (1, 0.97, 1.03)[i % 3], 1), (t + 0.1, "squeak", 1.05 + 0.02 * i, 1)]
        out += [(t, "hit_toy", 0.85, 0.6)] if i % 3 == 2 else []
    for i in range(8):
        t = 3 + i * 0.25
        out += [(t - 0.1, "swing_light", (1, 1.06, 0.95)[i % 3], 1), (t, "hit_nunchucks", (1, 1.03, 0.97)[i % 3], 1), (t + 0.1, "squeak", 1.1 + 0.02 * i, 1)]
        out += [(t, "break_metal", 0.85, 0.6)] if i % 3 == 1 else []
    for i in range(3):
        t = 5.45 + i * 0.9
        out += [(t - 0.16, "swing", 0.95, 1), (t, "bat_crack", (1, 0.97, 1.03)[i], 1), (t, "break_metal", 0.97, 1), (t + 0.1, "squeak", 1.3, 1)]
    for i in range(3):
        t = 8.1 + i * 0.7
        out += [(t, "blaster_fire", (1, 1.03, 0.97)[i], 1), (t + 0.2, "break_glass", 0.97, 1), (t + 0.3, "squeak", 1.4, 1)]
        out += [(t + 0.2 + j * 0.045, "blaster_marble", 1 + j * 0.08, 1) for j in range(5)]
    out += [(10.4, "boom", 1, 1), (10.42, "break_glass", 0.72, 0.9)]
    return out + [(11.1 + i * 0.05, "pickup", climb, 1) for i in range(26)]


# whole attacks, with the times their shots have in src/shared/Shots -------------------
ATTACKS = {
    "dynamite": [(0, "dynamite_throw", 1, 1), (0.38, "dynamite_stick", 1, 1), (0.45, "dynamite_fuse", 1, 1), (1.3, "boom", 1, 1)],
    "anvil": [(0, "anvil_call", 1, 1), (0.28, "anvil_fall", 1, 1), (0.8, "anvil_land", 1, 1)],
    "zapper": [(0, "zapper_charge", 1, 1), (0.35, "zapper_strike", 1, 1)] + [(0.4 + i * 0.05, "zapper_crawl", 1 + i * 0.05, 1) for i in range(12)],
    "chompers": [(0, "chompers_wind", 1, 1)] + [(0.5 + i * 0.25, "chompers_bite", (0.95, 1.05, 1)[i % 3], 1) for i in range(5)] + [(1.75, "chompers_bite", 0.62, 1)],
    "disc": [(0, "disc_throw", 1, 1)] + [(0.35 + i * 0.045, "disc_cut", 1 - i * 0.08, 1) for i in range(4)] + [(0.85, "disc_catch", 1, 1)],
    "rocket": [(0, "rocket_launch", 1, 1), (0.6, "boom", 1, 1)],
    "blackhole": [(0, "blackhole_throw", 1, 1), (0.32, "blackhole_hum", 1, 1), (1.36, "blackhole_snap", 1, 1)],
    "nuke": [(0, "nuke_call", 1, 1), (0.2, "nuke_alarm", 1, 1), (1.4, "nuke_fall", 1, 1), (2.5, "nuke_boom", 1, 1)],
}


def after(t, events): return [(t + at, *rest) for at, *rest in events]


def frenzy():
    """The meter fills, a frenzy: every big weapon back to back, the toy bursts, its parts and Core, and the frenzy runs out."""
    out = [(0.1, "meter_hot", 1, 1), (0.7, "news_frenzy", 1, 1)]
    for t, name in ((1.4, "disc"), (2.3, "zapper"), (3.3, "dynamite"), (3.8, "anvil"), (5.2, "rocket"), (6.0, "blackhole")):
        out += after(t, ATTACKS[name])
    for t in (1.75, 2.65, 4.6, 5.8, 7.36):
        out += [(t, "hit_toy", 0.85, 0.6), (t + 0.1, "squeak", 1.2, 1), (t + 0.3, "parts_land", 1, 1)]
    out += [(t, "hit_hammer", 1, 1) for t in np.arange(1.5, 7.3, 0.55)] + [(t - 0.14, "swing", 1, 1) for t in np.arange(1.5, 7.3, 0.55)]
    out += [(t, "pickup", climb, 1) for t in np.arange(2.8, 5.5, 0.05)]
    out += [(7.7, "hit_toy", 0.72, 0.9), (7.7, "core", 1, 1), (7.72, "finish_boom", 1, 1), (8.4, "parts_land", 0.9, 1)]
    out += [(9.6 + i * 0.05, "pickup", climb, 1) for i in range(40)] + [(11.7, "core_grab", 1, 1), (12.2, "parts_pile", 1, 1)]
    return out + [(10 + i, "frenzy_tick", 1 + 0.06 * i, 1) for i in range(3)] + [(13, "frenzy_over", 1, 1)]


SCENES = {"combos": combos, "frenzy": frenzy}


# held motors ---------------------------------------------------------------------------
# One motor cut in three: it spins up, goes round and winds down. The bites are in the loop, at the weapon's own pace.
MOTORS = {"drill": ("B", 150, 45, 0.25, 4), "saw": ("C", 420, 60, 0.15, 6)}  # style, pitch, roughness, seconds a bite, bites a round


def motor(kind, part):
    _, f, rough, every, bites = MOTORS[kind]
    long = {"start": 0.3, "loop": every * bites, "stop": 0.5}[part]

    def core(s):
        # the kit melts the last fifth of a loop into its start, and adds 800 samples first
        n = round(long * SR / 0.8) - 800 if part == "loop" else int(long * SR)
        t = np.arange(n) / SR
        bite = np.exp(-(t % every) * 9) * np.minimum(1, (t % every) / 0.02) if part == "loop" else np.zeros(n)
        speed = {"start": lambda: 0.45 + 0.55 * np.sin(np.pi / 2 * np.minimum(1, t / 0.22)), "loop": lambda: 1 - 0.05 * bite, "stop": lambda: 1 - 0.62 * np.minimum(1, t / 0.42) ** 0.8}[part]()
        turns, shakes = f * speed, rough * speed
        if part == "loop":  # whole turns in one round, so the two ends meet
            one = int(long * SR)
            turns, shakes = turns * 2 * round(turns[:one].sum() / SR / 2) / (turns[:one].sum() / SR), shakes * round(shakes[:one].sum() / SR) / (shakes[:one].sum() / SR)
        r = TAU * np.cumsum(shakes) / SR
        p = np.pi / 2 + TAU * np.cumsum(turns) / SR + 0.03 * f / rough * np.sin(r)
        voice = np.sin(p) + 0.25 * np.sin(2 * p) + 0.12 * np.sin(3 * p) if kind == "drill" else sum(np.sin(p * k) / k ** 1.35 for k in range(1, 10)) + 0.55 * np.sin(p / 2)
        low = 0.35 * np.sin(p if kind == "drill" else p / 2)
        grit = band(s.noise(n), 900, 4200) * (0.06 + 0.26 * bite) + band(s.noise(n), 260, 1100) * 0.09
        x = voice * (0.8 + 0.2 * np.sin(r)) * (0.62 + 0.38 * bite) + low + grit
        gain = {"start": lambda: np.minimum(1, t / 0.06) * np.cos(np.pi / 2 * np.clip((t - 0.2) / 0.1, 0, 1)), "loop": lambda: 1, "stop": lambda: np.minimum(1, t / 0.03) * np.cos(np.pi / 2 * np.minimum(1, t / 0.45)) ** 1.4}[part]()
        return x * gain
    return core


for kind, (style, *_) in MOTORS.items():
    RECIPES[f"{kind}_start"] = Polish(8, (3000, 4), lambda k: [], (-13, 0.2, 2600), takes=1, core=motor(kind, "start"), style=style, trim=-1, bass=8)
    RECIPES[f"{kind}_loop"] = Polish(1, (3000, 4), lambda k: [], (-99, 0.1, 2600), takes=1, core=motor(kind, "loop"), style=style, loop=True)
    RECIPES[f"{kind}_stop"] = Polish(8, (3000, 4), lambda k: [], (-13, 0.3, 2600), takes=1, core=motor(kind, "stop"), style=style, trim=-1, bass=8)
