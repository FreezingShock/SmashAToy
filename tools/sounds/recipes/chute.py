"""The Worker Chute's ride, hitting a toy together, and turning the cannon."""
import numpy as np
from make import mix
from polish import Polish, rise

G4, C5, E5, G5 = 392, 523.3, 659.3, 784

RECIPES = {
    "ride_wind": Polish(40, (2400, 5), lambda k: [(-12, 0, rise(k.grain(180, 560, 0.42, 120), 120))], (-13, 0.3, 1900), takes=2, style="C",
                        core=lambda s: rise(s.air(0.42, 420, 1300), 110)),
    "ride_land": Polish(7, (3000, 5), lambda k: [(-12, 0, k.low(230, 160, 0.2, 10)), (-14, 0.02, k.crumbs(3, 0.05, 0.22, 420, 900))], (-13, 0.35, 2600), style="B",
                        core=lambda s: mix(rise(s.hit(0.5, 0.4, 0.14), 5), (0.11, rise(s.hit(0.3, 0.4, 0.08), 5), 0.4))),
    "ride_fan": Polish(50, (2400, 5), lambda k: [(-12, 0, rise(k.grain(220, 800, 0.5, 120), 120)), (-14, 0.05, k.pad([G4, C5], 0.6, 110))], (-12, 0.4, 2400), takes=1, style="B",
                       core=lambda s: mix(rise(s.air(0.48, 350, 1700), 90), *[(0.05 + 0.07 * i, s.note(f, 0.2), 0.22) for i, f in enumerate((G4, C5, E5, G5))])),
    "ride_door": Polish(7, (2800, 5), lambda k: [(-12, 0.05, k.low(210, 130, 0.24, 14))], (-13, 0.35, 2300), takes=2, style="B",
                        core=lambda s: mix(rise(s.hit(0.35, 0.4, 0.08), 5) * 0.7, (0.04, rise(s.air(0.26, 900, 320), 40), 0.5), (0.24, rise(s.hit(0.4, 0.25, 0.1), 6), 0.5))),
    "ride_dive": Polish(60, (2400, 5), lambda k: [(-12, 0, k.low(240, 120, 0.8, 120)), (-14, 0.2, k.crumbs(5, 0.05, 0.6, 380, 800))], (-11, 0.7, 2000), takes=1, style="C",
                        core=lambda s: rise(s.air(0.75, 1300, 260), 120)),
    "team_hit": Polish(7, (3000, 5), lambda k: [(-13, 0, k.low(G4, G4, 0.16, 9))], (-13, 0.35, 3000), style="B", trim=-1,
                       core=lambda s: mix(s.note(G5, 0.14), (0.05, s.note(1046.5, 0.16), 0.7))),
    "cannon_turn": Polish(6, (2600, 6), lambda k: [(-12, 0, k.low(300, 240, 0.08, 8))], (-15, 0.18, 2200), style="B", trim=-1,
                          core=lambda s: rise(s.hit(0.25, 0.25, 0.05), 5)),
}


def chute():
    """Five floors: the fall, the landing, what the door gives, the door opening; one turn of the fan; then the dive."""
    out, t = [(0, "claw_start", 1, 1)], 0.7
    for n, gift in enumerate((("beat_good", 1.05), ("beat_perfect", 1.1), ("reveal_step", 1.13), ("arrow_gold", 1.2), ("beat_perfect", 1.25)), 1):
        out += [(t, "ride_wind", 1 + 0.03 * n, 1), (t + 0.4, "ride_land", 1 + n * 0.04, 1)]
        t += 0.75
        if n == 3:
            out += [(t, "ride_fan", 1, 1), (t + 0.4, "ride_wind", 1.1, 1), (t + 0.8, "ride_land", 1.12, 1)]
            t += 1.15
        out += [(t, gift[0], gift[1], 1), (t + 0.02, "ride_door", 1, 1)]
        t += 0.4  # through, and now and then a card to read
    return out + [(t, "ride_dive", 1, 1), (t + 0.75, "reveal_land", 1, 1)]


def together():
    """Two players on one toy; every other blow lands together."""
    out = []
    for i in range(10):
        t = 0.2 + i * 0.55
        out += [(t - 0.14, "swing", 1, 1), (t, "hit_hammer", 1, 1), (t + 0.1, "squeak", 1.1, 1), (t + 0.3, "parts_land", 1, 1)] + ([(t + 0.03, "team_hit", 1, 1)] if i % 2 else [])
    return out


SCENES = {"chute": chute, "together": together}
