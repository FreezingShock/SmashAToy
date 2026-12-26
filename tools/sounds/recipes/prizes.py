"""A toy's way to the player: the ticket going in, the reveal by rarity, the cards, the chutes and the rail."""
import numpy as np
from make import SR, TAU, mix, secs
from polish import Polish, rise
from recipes.machines import air, knock, notes

C4, E4, G4, A4, C5, E5, G5, A5, B5, C6, E6, G6, C7 = 261.6, 329.6, 392, 440, 523.3, 659.3, 784, 880, 987.8, 1046.5, 1318.5, 1568, 2093


def reveal(weight, run, chord, long, tail, trim, extra=None, wait=0.0, boom=0.0, sparkle=0):
    """The big moment. Every rarity has the notes of today's reveal, more of them and longer the rarer it is."""
    def core(s):
        parts = [(wait, rise(s.hit(weight, 0.55), 6), 0.8), (wait, s.run(run, 0.07, 0.3 + long * 0.25))]
        if chord:
            parts.append((wait + 0.07 * len(run) + 0.02, s.chord(chord, long), 0.8))
        if boom:
            parts.append((wait, rise(s.boom(boom), 8), 0.35))
        return mix(*parts, *(extra(s) if extra else []))

    def layers(k):
        out = [(-12, wait, k.low(200, 131, 0.3 + long * 0.1, 11)), (-13, wait + 0.15, k.pad([C4, G4, C5] if chord else [C4, G4], 0.5 + long, 120))]
        if sparkle:
            out.append((-15, wait + 0.35, mix(*[(long * 1.1 * i / sparkle + k.r.uniform(0, 0.05), k.shine(k.r.choice([C6, E6, G6, C7]), 0.3), k.r.uniform(0.4, 1) * (1 - 0.6 * i / sparkle)) for i in range(sparkle)])))
        return out
    return Polish(8, (3000, 5), layers, (-11, tail, 3200), takes=1, core=core, style="C", trim=trim, bass=2)


RECIPES = {
    # going in
    "ticket_in": Polish(10, (3000, 5), lambda k: [(-12, 0.24, k.low(250, 170, 0.16, 9))], (-13, 0.28, 2800), takes=1, style="B",
                        core=lambda s: mix(rise(s.air(0.26, 1300, 2600), 40) * 0.5, (0.22, rise(s.hit(0.35, 0.4, 0.1), 5), 0.9), (0.3, s.note(G5, 0.18), 0.45))),
    "capsule_in": Polish(7, (3000, 5), lambda k: [(-12, 0.02, k.low(260, 180, 0.16, 9))], (-13, 0.3, 2800), takes=1, style="B",
                         core=lambda s: mix(rise(s.hit(0.25, 0.6, 0.08), 5), *[(0.09 + 0.06 * i, rise(s.hit(0.3, 0.4, 0.06), 4), 0.55 - 0.1 * i) for i in range(4)], (0.36, s.note(G5, 0.18), 0.45))),
    "fuse_in": Polish(10, (2600, 6), lambda k: [(-12, 0, k.low(230, 160, 0.16, 10)), (-13, 0.12, rise(k.grain(700, 2400, 0.4, 90), 90))], (-13, 0.3, 2600), takes=1, style="B",
                      core=lambda s: mix(rise(s.hit(0.4, 0.4, 0.1), 5), (0.1, rise(s.air(0.35, 900, 2200), 40), 0.4), (0.36, s.note(G5, 0.18), 0.45))),
    # the reveal
    "reveal_fall": Polish(7, (3000, 5), lambda k: [(-11, 0, k.low(250, 250, 0.14, 10))], (-12, 0.4, 2600), trim=-1),
    "reveal_land": Polish(7, (3000, 4), lambda k: [(-13, 0, k.low(170, 100, 0.34, 11)), (-14, 0.02, mix(k.grain(260, 1500, 0.3, 24), k.crumbs(4, 0.07, 0.35, 380, 850)))], (-12, 0.6, 2400), takes=2, bass=3, trim=0.4),
    "reveal_step": Polish(7, (3200, 4), lambda k: [(-11, 0, k.low(C4, C4, 0.3, 12)), (-15, 0.05, k.pad([C5, G5], 0.6, 90))], (-12, 0.6, 3000), takes=1),
    "reveal_dark": Polish(14, (2600, 4), lambda k: [(-13, 0.05, rise(k.grain(180, 700, 0.6, 180), 180))], (-11, 0.8, 1800), takes=1, bass=3),
    "reveal_1": reveal(0.55, [C5, G5], None, 0.2, 0.5, -4.5),
    "reveal_2": reveal(0.6, [C5, E5, G5], None, 0.35, 0.6, -3.5),
    "reveal_3": reveal(0.7, [C5, E5, G5, C6], None, 0.5, 0.75, -2.5, extra=lambda s: [(0.05, rise(s.air(0.5, 1500, 500), 60), 0.3)]),
    "reveal_show": Polish(8, (3000, 5), lambda k: [(-12, 0, k.low(200, 131, 0.35, 11)), (-13, 0.2, k.pad([C4, G4, C5], 1.4, 120))], (-11, 1.0, 3200), takes=1, bass=2, trim=0),
    "reveal_5": reveal(0.9, [C5, E5, G5, C6], [C6, E6, G6], 1.1, 1.2, 0.3, sparkle=10),
    "reveal_6": reveal(0.95, [C5, E5, G5, B5, C6], [C6, E6, G6, B5 * 2], 1.4, 1.4, 0.7, wait=0.28, extra=lambda s: [(0, rise(s.air(0.3, 300, 1800), 200), 0.7)], sparkle=8),
    "reveal_7": reveal(1, [C5, E5, G5, C6, E6, G6], [C6, E6, G6, C7], 2, 1.9, 1.2, boom=0.6, sparkle=16),
    # the cards
    "card_traits": notes(7, E4, [E5, B5], 0.45),
    "card_in": Polish(10, (3000, 5), lambda k: [(-12, 0.08, k.low(250, 165, 0.18, 9)), (-15, 0.09, k.grain(400, 1800, 0.1, 12))], (-13, 0.3, 2800),
                      core=lambda s: mix(s.air(0.12, 800, 2400) * 0.5, (0.08, rise(s.hit(0.35, 0.6, 0.12), 3)))),
    "card_count": Polish(4, (4200, 2), lambda k: [(-20, 0, k.low(A4, A4, 0.06, 6))], (-19, 0.22, 3600), trim=-1.4),
    "card_stamp": Polish(6, (3000, 5), lambda k: [(-13, 0, k.low(210, 140, 0.26, 10)), (-14, 0.06, k.pad([G4, C5], 0.8, 90))], (-12, 0.6, 3000), takes=2, bass=2),
    "card_plain": notes(7, G4, [G5], 0.4),
    # the way to the pad
    "shaft_ride": Polish(60, (2400, 5), lambda k: [(-12, 0, k.low(130, 196, 0.9, 200)), (-13, 0.05, k.crumbs(5, 0.1, 0.8, 400, 800))], (-12, 0.6, 2000), takes=1, style="C", core=lambda s: s.air(0.95, 260, 1300)),
    "chute_whoosh": Polish(24, (2400, 5), lambda k: [(-12, 0, rise(k.grain(200, 620, 0.5, 140), 140))], (-12, 0.45, 2000), takes=2, style="C", core=lambda s: mix(rise(s.hit(0.35, 0.3, 0.1), 7) * 0.5, s.air(0.5, 380, 1500))),
    "chute_pop": Polish(7, (3000, 5), lambda k: [(-12, 0, k.low(240, 150, 0.24, 10)), (-14, 0.02, k.crumbs(4, 0.05, 0.3, 450, 950))], (-12, 0.5, 2800), takes=2, style="B",
                        core=lambda s: mix(rise(s.hit(0.6, 0.5, 0.18), 5), (0.0, s.air(0.18, 1200, 400), 0.35), (0.05, s.run([G4, C5], 0.06, 0.22), 0.4))),
    "rail_move": Polish(16, (2400, 5), lambda k: [(-11, 0, k.low(175, 165, 0.4, 60)), (-14, 0, rise(k.grain(240, 850, 0.42, 90), 90))], (-13, 0.3, 1900), takes=2, style="B",
                        core=lambda s: mix(s.air(0.4, 300, 700) * 0.5, *[(0.02 + 0.11 * i, rise(s.hit(0.3, 0.25, 0.06), 5), 0.5) for i in range(3)], (0.4, rise(s.hit(0.5, 0.3, 0.12), 6), 0.9))),
}


def prize(tier):
    """A whole reveal of rarity `tier`, 1 to 7, with its cards, as Reveal and RevealCards time it."""
    out = [(i * 0.1, "reveal_fall", 1 + i * 0.2, 1) for i in range(9)] + [(0.92, "reveal_land", 1, 1)]
    out += [(1.55 + i * 0.25, "reveal_step", 1.13 ** i, 1) for i in range(tier)]
    t = 1.55 + tier * 0.25 + 0.17
    out += [(t, "reveal_dark", 1, 1), (t + 0.26, "reveal_show" if tier == 4 else f"reveal_{tier}", 1, 1)]
    t += 1.3
    out += [(t, "card_traits", 1, 1)] + [(t + 0.4 + i * 0.2, "card_in", 1 + i * 0.15, 1) for i in range(3)]
    return out + [(t + 1.1 + i * 0.06, "card_count", 0.8 + i * 0.03, 1) for i in range(12)] + [(t + 1.95, "card_stamp", 1, 1)]


def delivery(): return [(0, "shaft_ride", 1, 1), (1.0, "chute_whoosh", 1, 1), (1.6, "chute_pop", 1, 1), (2.5, "claw_grab", 1, 1), (3.0, "rail_move", 1, 1), (3.9, "claw_lower", 1, 1), (4.7, "claw_open", 1, 1), (4.8, "reveal_land", 1, 1)]


SCENES = {"legendary": lambda: prize(5) + [(8.3 - 2.0 + t, *rest) for t, *rest in delivery()]}
