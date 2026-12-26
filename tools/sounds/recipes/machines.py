"""The three toy machines and their dice: claw, Toy Drop, Toy Cannon. Same way as smash.py: today's sound, quiet layers round it."""
import numpy as np
from make import SR, TAU, mix, secs
from polish import Polish, rise

C4, D4, E4, G4, A4, C5, D5, E5, G5, A5, C6 = 261.6, 293.7, 329.6, 392, 440, 523.3, 587.3, 659.3, 784, 880, 1046.5


def notes(up, body, ring, tail=0.4, trim=0.0, takes=1):
    """A little melody: a low note under it, a held chord behind it."""
    return Polish(up, (3400, 5), lambda k: [(-11, 0, k.low(body, body, 0.3, 12)), (-14, 0.05, k.pad(ring, 0.6, 90))], (-12, tail, 3200), takes=takes, trim=trim)


def knock(up, f, long, trim=0.0, takes=3, shelf=(3000, 5), tail=0.3):
    """Something touching something: a soft thud, a little grain, a crumb or two."""
    return Polish(up, shelf, lambda k: [(-12, 0, k.low(f, f * 0.65, long, 9)), (-15, 0.01, mix(k.grain(350, 1900, long * 0.7, 12), k.crumbs(2, 0.04, long, 480, 950) * 0.7))], (-13, tail, 2700), takes=takes, trim=trim)


def air(up, lo, hi, d, trim=0.0, takes=2):
    return Polish(up, (2600, 5), lambda k: [(-12, 0, rise(k.grain(lo, hi, d, d * 300), d * 300))], (-13, 0.3, 2400), takes=takes, trim=trim)


RECIPES = {
    # the claw
    "claw_start": notes(6, C4, [C4, G4]),
    "claw_motor": Polish(12, (2400, 5), lambda k: [(-10, 0, k.low(196, 190, 0.16, 24)), (-14, 0, rise(k.grain(250, 900, 0.16, 40), 40))], (-13, 0.22, 1800), trim=-1.5),
    "claw_over": Polish(6, (3000, 6), lambda k: [(-11, 0, k.low(E5, E5, 0.1, 9))], (-13, 0.25, 3000), trim=-1.5),
    "claw_lined": notes(6, E5, [E5, G5], 0.35, -0.5),
    "claw_lower": Polish(14, (2600, 5), lambda k: [(-12, 0, rise(k.grain(240, 800, 0.42, 110), 110))], (-13, 0.35, 2400), takes=1, trim=-0.5),
    "claw_touch": knock(6, 230, 0.2),
    "claw_missed": knock(7, 200, 0.24, takes=1, tail=0.4),
    "claw_grab": knock(6, 230, 0.24, takes=2, tail=0.4),
    "claw_lift": Polish(5, (2800, 5), lambda k: [(-11, 0, k.low(310, 300, 0.11, 9))], (-14, 0.22, 2600), trim=-1.3),
    "claw_open": knock(6, 260, 0.16, takes=2),
    "claw_prize": notes(6, 196, [G4, C5], 0.5, 0.5),
    "circle_in": Polish(8, (3000, 6), lambda k: [(-12, 0, k.low(C4, C4, 0.12, 12))], (-13, 0.24, 2800), trim=-1),
    "beat_good": notes(6, G4 / 2, [G4], 0.4, takes=2),
    "beat_perfect": notes(6, C4, [C5, E5], 0.6, 0.5),
    "beat_miss": knock(7, 190, 0.22, takes=2, tail=0.35),
    # dice, and what they do
    "arrow_stop": Polish(6, (3200, 5), lambda k: [(-11, 0, k.low(E4, E4, 0.2, 10)), (-16, 0.01, k.crumbs(2, 0.03, 0.14, 500, 950))], (-13, 0.35, 3000)),
    "arrow_none": Polish(8, (3000, 4), lambda k: [(-14, 0.01, k.grain(300, 1200, 0.16, 20))], (-13, 0.35, 2400), takes=2),
    "arrow_gold": Polish(8, (3400, 5), lambda k: [(-12, 0, k.low(E5, E5, 0.25, 12)), (-14, 0.08, k.pad([E5, G5], 0.7, 90))], (-12, 0.6, 3600), takes=2),
    "arrow_fizzle": air(14, 220, 700, 0.24, takes=1),
    "arrow_fly": air(16, 260, 800, 0.26, -0.8, 3),
    "arrow_push": knock(7, 210, 0.22),
    "brace_good": notes(7, D4, [D4, A4], 0.4, takes=2),
    "brace_perfect": notes(7, D4, [D5, A4], 0.6, 0.3, 2),
    "brace_early": knock(9, 180, 0.18, takes=2, shelf=(2600, 5)),
    # new
    "dice_tumble": Polish(6, (2800, 5), lambda k: [(-14, 0, rise(k.grain(260, 1000, 0.5, 60), 60))], (-13, 0.28, 2600), style="B", trim=0,
                          core=lambda s: mix(*[(0.6 * u ** 1.15 + s.rng.uniform(0, 0.025), rise(s.hit(s.rng.uniform(0.2, 0.45), 0.35, 0.06), 4), s.rng.uniform(0.45, 1) * (1 - 0.4 * u)) for u in np.linspace(0, 1, 8)])),
    "clock_tick": Polish(6, (2800, 5), lambda k: [(-11, 0, k.low(G4, G4, 0.12, 9))], (-13, 0.25, 2600), takes=1, core=lambda s: mix(s.hit(0.35, 0.3, 0.07), s.note(G5, 0.06) * 0.35), style="B"),
    "drop_out": Polish(7, (3000, 5), lambda k: [(-12, 0, k.low(260, 170, 0.18, 10))], (-13, 0.32, 2800), takes=1,
                       core=lambda s: mix(s.hit(0.35, 0.5, 0.1), (0.05, s.slide(620, 330, 0.16) * 0.35), (0.02, s.air(0.2, 1400, 500) * 0.35)), style="B"),
    "drop_peg": Polish(5, (3200, 5), lambda k: [(-11, 0, k.low(G4, G4, 0.12, 8)), (-16, 0.01, k.crumbs(1, 0.03, 0.05, 600, 950))], (-13, 0.35, 3200), style="B",
                       core=lambda s: mix(s.hit(0.12, 0.45, 0.06) * 0.7, s.note(G5 * s.rng.uniform(0.995, 1.005), 0.12) * 0.6)),
    "drop_cups": Polish(14, (2600, 5), lambda k: [(-12, 0, rise(k.grain(240, 900, 0.36, 90), 90))], (-13, 0.3, 2400), takes=1, style="B",
                        core=lambda s: mix(s.air(0.34, 420, 900) * 0.6, *[(0.05 + 0.08 * i, rise(s.hit(0.3, 0.3, 0.06), 5), 0.4) for i in range(3)], (0.3, rise(s.hit(0.5, 0.3, 0.12), 6), 0.9))),
    "cannon_charge": Polish(8, (2800, 5), lambda k: [(-10, 0, k.low(165, 165, 0.16, 14)), (-15, 0, k.grain(250, 1000, 0.12, 24))], (-13, 0.24, 2400), style="B",
                            core=lambda s: mix(s.hit(0.4, 0.3, 0.07) * 0.7, s.note(E4, 0.09) * 0.7)),
    "cannon_fire": Polish(8, (2800, 5), lambda k: [(-12, 0, k.low(190, 100, 0.34, 12)), (-13, 0.04, rise(k.grain(260, 1300, 0.5, 60), 60))], (-11, 0.7, 2300), takes=2, bass=5, trim=1,
                          core=lambda s: mix(rise(s.hit(0.85, 0.45, 0.28), 6), (0.01, s.boom(0.25) * 0.5), (0.03, s.air(0.32, 1600, 500) * 0.5)), style="C"),
    "cannon_bonk": Polish(6, (2800, 5), lambda k: [(-12, 0, k.low(240, 170, 0.18, 10)), (-16, 0.01, k.shine(660, 0.22))], (-13, 0.35, 2600), takes=2, style="B",
                          core=lambda s: mix(s.hit(0.6, 0.3, 0.16), s.note(330, 0.2) * 0.45)),
    "roll_charge": Polish(30, (2600, 5), lambda k: [(-12, 0, rise(k.grain(220, 1000, 0.9, 500), 500)), (-13, 0, k.pad([196, 294], 1.0, 350))], (-12, 0.5, 2600), takes=1, style="B",
                          core=lambda s: mix(*[(0.8 * (1 - (1 - i / 9) ** 1.5), s.note(294 * 2 ** (i / 9), 0.14), 0.45 + 0.05 * i) for i in range(10)])),
}


def claw():
    """One claw game: the pick, dice, the grab, the lift and the drop into the hole."""
    out = [(0.1, "claw_start", 1, 1), (2.6, "card_stamp", 1, 1), (3.6, "claw_lined", 1, 1)]
    out += [(0.6 + i * 0.09, "claw_motor", 1.3, 1) for i in range(20)] + [(t, "claw_over", 1, 1) for t in (0.8, 1.2, 1.5, 2.1)]
    out += [(2.8 + i * 0.09, "claw_motor", 1.4, 1) for i in range(9)] + [(3.7, "dice_tumble", 1, 1), (4.2, "dice_tumble", 0.95, 1)]
    out += [(4.7, "arrow_stop", 1, 1), (4.95, "arrow_gold", 1.07, 1), (5.2, "arrow_none", 1.14, 1)]
    for i, hit in enumerate(("arrow_push", "arrow_gold", "arrow_fizzle")):
        out += [(5.7 + i * 0.35, "arrow_fly", 1, 1), (5.95 + i * 0.35, hit, 1, 1)]
    out += [(7.1, "claw_lower", 1, 1), (7.55, "claw_touch", 1, 1), (7.75, "beat_perfect", 1, 1), (8.1, "claw_grab", 1, 1)]
    out += [(8.15 + i * 0.1, "claw_lift", 1 + i / 9, 1) for i in range(9)]
    return out + [(9.9, "claw_open", 1, 1), (10.25, "claw_prize", 1, 1)]


def drop():
    """Toy Drop: the chute slides, a capsule falls over eight pegs with a push, a gold peg, and bursts over a toy."""
    out = [(0.1 + i * 0.12, "claw_motor", 1.3, 1) for i in range(10)] + [(1.4, "claw_lower", 1, 1), (1.6, "dice_tumble", 1, 1), (2.3, "arrow_stop", 1, 1), (2.5, "arrow_gold", 1.07, 1)]
    out += [(2.9, "arrow_fly", 1, 1), (3.15, "drop_cups", 1, 1), (3.9, "drop_out", 1, 1)]
    out += [(4.25 + i * 0.36, "arrow_gold" if i == 5 else "drop_peg", 1 if i == 5 else 1.1 + i * 0.09, 1) for i in range(8)]
    return out + [(4.85, "brace_good", 1, 1), (5.95, "brace_perfect", 1, 1), (7.2, "claw_prize", 1.3, 1), (7.5, "claw_open", 1, 1)]


def cannon():
    """Toy Cannon: hold for power, a miss off the bumper as the clock runs out, then a hit."""
    out = []
    for t, end in ((0.2, "miss"), (4.2, "hit")):
        out += [(t, "claw_lined", 0.8, 1)] + [(t + 0.1 + i * 0.14, "cannon_charge", 0.8 + i * 0.11, 1) for i in range(8)] + [(t + 1.35, "cannon_fire", 1, 1)]
        out += [(t + 1.8, "cannon_bonk", 1, 1), (t + 2.3, "claw_missed", 1, 1)] if end == "miss" else [(t + 1.75, "arrow_gold", 1.2, 1), (t + 2.3, "claw_grab", 1.1, 1), (t + 2.7, "claw_prize", 1.2, 1)]
    return out + [(3 + i * 0.4, "clock_tick", 1 + 0.06 * i, 1) for i in range(3)]


SCENES = {"claw": claw, "drop": drop, "cannon": cannon}
