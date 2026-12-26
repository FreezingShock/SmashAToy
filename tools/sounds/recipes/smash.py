"""Smashing: weapons in the hand, shots and bangs, and toys breaking by what they are made of. Started from approved.py.

Bodies are quieter and higher than the first hammer's, which Nate found a bit deep.
"""
import numpy as np
from make import SR, TAU, mix, secs, swept
from polish import Polish, rise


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
}


def _settle(i): return 10 ** (-min(3.5, 0.6 * i) / 20)


def combos():
    """Fists with their slam, nunchucks, the bat, the Marble Blaster, a bang, and the parts flying in."""
    out = [(0.1, "weapon_out", 1, 1)]
    for i in range(7):
        t = 0.35 + i * 0.25
        out += [(t - 0.07, "punch_air", 1, _settle(i)), (t, "hit_fists", (1, 0.97, 1.03)[i % 3], _settle(i))]
        if i % 4 == 1:
            out.append((t + 0.1, "squeak", 1.05 + 0.02 * i, 1))
        if i % 3 == 2:
            out.append((t, "hit_toy", 0.85, 0.6 * _settle(i)))
    out += [(2.15, "hit_fists", 1, 0.8), (2.15, "fist_slam", 1, 1), (2.75, "weapon_out", 1.1, 1)]
    for i in range(8):
        t = 3 + i * 0.25
        if i % 2 == 0:
            out.append((t - 0.1, "swing_light", (1, 1.06)[i % 4 // 2], _settle(i)))
        out.append((t, "hit_nunchucks", (1, 1.03, 0.97)[i % 3], _settle(i)))
        if i % 3 == 1:
            out.append((t, "break_metal", 0.9, 0.6 * _settle(i)))
        if i % 4 == 1:
            out.append((t + 0.1, "squeak", 1.1 + 0.02 * i, 1))
    out.append((5.05, "weapon_out", 0.9, 1))
    for i in range(3):
        t = 5.45 + i * 0.9
        out += [(t - 0.16, "swing", 0.95, 1), (t, "bat_crack", (1, 0.97, 1.03)[i], 1), (t + 0.012, "break_metal", 0.97, 0.8)]
    out.append((6.45, "squeak", 1.2, 1))
    for i in range(3):
        t = 8.1 + i * 0.7
        out += [(t, "blaster_fire", (1, 1.03, 0.97)[i], 1), (t + 0.2, "break_glass", 0.97, 0.8)]
        out += [(t + 0.2 + j * 0.09, "blaster_marble", 1 + j * 0.16, _settle(2 * j)) for j in range(3)]
    out += [(10.4, "boom", 1, 1), (10.42, "hit_toy", 0.72, 0.9), (10.55, "break_glass", 0.9, 0.6)]
    return out + [(11.1 + i * 0.11, "pickup", 0.9 * 2 ** (min(i + 1, 10) / 14), 10 ** (-min(4, 0.4 * i) / 20)) for i in range(12)]


SCENES = {"combos": combos}
