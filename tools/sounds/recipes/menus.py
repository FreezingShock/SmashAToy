"""Menus, money and news, then the world's own sounds. Bodies are light here: Nate found the hammer "a bit deep"."""
from make import A4, B5, C5, C6, D5, E5, E6, G4, G5, mix
from polish import Polish, rise

E4, C4 = 329.6, 261.6


def pour(s):
    """Blocks tumbling out of a bag onto the counter."""
    return mix(*[(0.55 * (i / 9) ** 0.85 + s.rng.uniform(0, 0.02), s.hit(s.rng.uniform(0.15, 0.45), 0.4, 0.07), s.rng.uniform(0.4, 0.8) * (1 - 0.05 * i)) for i in range(10)])


def lid(s):
    """A chest: the latch, then the lid knocking back, then three notes out of it."""
    return mix(s.hit(0.1, 0.4, 0.05) * 0.5, (0.09, rise(s.hit(0.45, 0.4, 0.14), 6), 0.7), (0.2, s.run([G4, C5, E5], 0.075, 0.4), 0.6))


def rattle(s):
    """The chest shaking before it opens: loose things knocking inside, closer and closer."""
    return mix(*[(0.62 * (1 - (1 - i / 7) ** 1.5), rise(s.hit(s.rng.uniform(0.15, 0.4), 0.25, 0.06), 5), 0.45 + 0.07 * i) for i in range(8)])


RECIPES = {
    "prompt": Polish(5, (3600, 5), lambda k: [
        (-11, 0, k.low(295, 293, 0.17, 9)),
        (-18, 0.004, k.grain(800, 2600, 0.05, 6)),
    ], (-13, 0.26, 3000), takes=1, trim=1),
    "coin_total": Polish(6, (3600, 5), lambda k: [
        (-13, 0.07, k.low(332, E4, 0.3, 14)),
        (-16, 0.08, k.pad([B5, E6], 0.6)),
    ], (-12, 0.55, 3600), takes=1),
    "news_info": Polish(7, (3400, 5), lambda k: [
        (-13, 0, k.low(296, D5 / 2, 0.26, 16)),
        (-16, 0.1, k.pad([G4, D5], 0.6, 90)),
    ], (-12, 0.5, 3200), takes=1, trim=1),
    "news_good": Polish(7, (3400, 5), lambda k: [
        (-13, 0, k.low(264, C4, 0.26, 16)),
        (-14, 0.12, k.pad([C5, C5 * 1.26, G5], 0.75, 100)),
    ], (-12, 0.6, 3400), takes=1, trim=1),
    # the buzz is at 147 Hz, which a phone cannot play: the body is the octave above it
    "news_no": Polish(12, (1600, 9), lambda k: [
        (-8, 0, k.low(302, 294, 0.24, 16)),
        (-17, 0.02, k.grain(300, 1200, 0.2, 24)),
    ], (-14, 0.3, 1800), takes=1),
    "news_coins": Polish(6, (3600, 6), lambda k: [
        (-13, 0, k.low(332, E4, 0.24, 12)),
        (-16, 0.14, mix(k.pad([B5, E6], 0.6, 80), (0.05, k.crumbs(5, 0, 0.28, 1300, 2100), 0.35))),
    ], (-12, 0.55, 3600), takes=1),
    "news_win": Polish(8, (3400, 6), lambda k: [
        (-13, 0.4, k.low(270, C4, 0.5, 22)),
        (-13, 0.38, k.pad([C4, E4, G4, C5], 1.4, 160)),
    ], (-11, 0.9, 3400), takes=1),
    # new: silent before, or borrowed the button's tap or the pickup note
    "window_open": Polish(14, (3000, 6), lambda k: [
        (-11, 0, k.low(196, 220, 0.2, 18)),
        (-15, 0, k.grain(350, 1300, 0.24, 90)),
    ], (-13, 0.32, 2600), takes=1, style="B",
        core=lambda s: mix(s.hit(0.1, 0.3, 0.06) * 0.35, (0, s.note(G4, 0.16), 0.55), (0.055, s.note(D5, 0.2), 0.6))),
    "window_shut": Polish(12, (2800, 6), lambda k: [
        (-10, 0.06, k.low(200, 160, 0.17, 14)),
        (-16, 0, k.grain(300, 1000, 0.2, 60)),
    ], (-14, 0.24, 2200), takes=1, style="B",
        core=lambda s: mix(s.note(D5, 0.12) * 0.5, (0.05, s.note(G4, 0.15), 0.5), (0.09, s.hit(0.25, 0.2, 0.07), 0.45))),
    "tab": Polish(5, (1900, 10), lambda k: [
        (-11, 0, k.low(330, 300, 0.1, 8)),
        (-17, 0.003, k.grain(700, 2200, 0.05, 6)),
    ], (-15, 0.16, 2600), takes=1, style="B", core=lambda s: mix(s.hit(0.05, 0.4, 0.04) * 0.7, s.note(G5, 0.07) * 0.4)),
    "switch": Polish(6, (1900, 10), lambda k: [
        (-11, 0.045, k.low(300, 330, 0.1, 8)),
        (-17, 0.003, k.grain(700, 2200, 0.05, 6)),
    ], (-15, 0.18, 2600), takes=1, style="B",
        core=lambda s: mix(s.hit(0.12, 0.4, 0.04) * 0.7, (0.045, rise(s.hit(0.02, 0.5, 0.035), 7), 0.8), (0.045, rise(s.note(E6, 0.06), 6), 0.25))),
    "hover": Polish(5, (1500, 14), lambda k: [
        (-9, 0, k.low(k.near(420, 0.03), 400, 0.07, 7)),
    ], (-16, 0.1, 2200), style="B", core=lambda s: s.hit(0.02, 0.15, 0.03)),
    "sale_pour": Polish(8, (2200, 8), lambda k: [
        (-11, 0.02, k.low(190, 130, 0.5, 30)),
        (-14, 0.02, mix(k.grain(400, 1600, 0.6, 60), k.crumbs(9, 0.05, 0.75, 480, 1000))),
    ], (-12, 0.45, 2600), takes=1, style="B", core=pour),
    # upgrades and building
    "up_crumble": Polish(6, (2800, 6), lambda k: [
        (-11, 0, k.low(240, 150, 0.32, 12)),
        (-14, 0.03, mix(k.grain(350, 1700, 0.5, 40), k.crumbs(7, 0.1, 0.6, 420, 950))),
    ], (-12, 0.45, 2600)),
    "up_swirl": Polish(8, (3200, 6), lambda k: [
        (-12, 0, k.low(221, A4 / 2, 0.3, 20)),
        (-14, 0, rise(k.grain(300, 1500, 0.4, 120), 120)),
    ], (-12, 0.5, 3000), takes=1),
    "up_word": Polish(7, (3200, 6), lambda k: [
        (-13, 0, k.low(264, C4, 0.45, 14)),
        (-13, 0.05, k.pad([C4, G4, C5, E5], 1.2, 140)),
    ], (-11, 0.8, 3400), takes=1),
    "up_cubes": Polish(5, (3800, 5), lambda k: [
        (-10, 0, k.low(k.near(330, 0.04), 290, 0.1, 7)),
        (-17, 0.003, k.grain(600, 2000, 0.05, 6)),
    ], (-14, 0.2, 2600), trim=-1),
    "up_built": Polish(6, (3400, 6), lambda k: [
        (-13, 0, k.low(264, C4, 0.4, 16)),
        (-13, 0.28, k.pad([C4, G4, C5, E5], 1.2, 150)),
    ], (-11, 0.8, 3400), takes=1),
    "up_cheer": Polish(9, (3400, 6), lambda k: [
        (-13, 0, k.low(264, C4, 0.4, 20)),
        (-13, 0.08, k.pad([C4, E4, G4], 1.1, 140)),
    ], (-11, 0.8, 3400), takes=1),
    # rewards, tickets, the BOOK and charms: new, they borrowed machine and coin sounds
    "chest_shake": Polish(7, (2200, 8), lambda k: [
        (-11, 0, k.low(210, 180, 0.4, 40)),
        (-15, 0, rise(k.grain(300, 1300, 0.7, 250), 250)),
    ], (-14, 0.3, 2200), takes=1, style="B", core=rattle),
    "chest_open": Polish(7, (3000, 6), lambda k: [
        (-12, 0.09, k.low(200, 165, 0.3, 14)),
        (-12, 0.24, mix(k.pad([G4, C5, E5], 1.1, 140), (0.2, k.crumbs(5, 0, 0.4, 1000, 1700), 0.25))),
    ], (-11, 0.8, 3200), takes=1, style="B", core=lid),
    "stamp": Polish(5, (2600, 7), lambda k: [
        (-10, 0, k.low(230, 160, 0.22, 9)),
        (-15, 0.01, k.grain(300, 1500, 0.14, 12)),
    ], (-13, 0.35, 2400), takes=1, style="B", core=lambda s: mix(s.hit(0.5, 0.35, 0.16), (0.03, s.note(G4, 0.18), 0.35))),
    "ticket": Polish(6, (3200, 6), lambda k: [
        (-13, 0, k.low(392, 392, 0.2, 10)),
        (-15, 0, rise(k.grain(700, 2200, 0.16, 50), 50)),
    ], (-12, 0.45, 3400), takes=1, style="B", core=lambda s: mix(s.note(G5, 0.14) * 0.6, (0.06, rise(s.note(C6, 0.24), 5), 0.6))),
    "page": Polish(14, (2400, 5), lambda k: [
        (-13, 0.1, k.low(k.near(280, 0.03), 250, 0.1, 10)),
        (-12, 0.02, rise(k.grain(300, 900, 0.18, 60), 60)),
    ], (-15, 0.2, 2200), style="B", core=lambda s: mix(s.air(0.16, 900, 1900) * 0.6, (0.12, rise(s.hit(0.15, 0.15, 0.05), 5), 0.25))),
    "charm_found": Polish(9, (3400, 6), lambda k: [
        (-13, 0, k.low(264, C4, 0.4, 24)),
        (-11, 0.1, mix(k.pad([C5, G5], 1.5, 200), (0.3, k.shine(2 * C6, 0.5, 30), 0.15))),
    ], (-10, 1.0, 3600), takes=1, style="B",
        core=lambda s: mix(*[(i * 0.085, rise(s.note(f, 0.4), 6), 0.75 - 0.05 * i) for i, f in enumerate((C5, E5, G5, C6, E6))])),
}


def sale():
    """Sell a bag, open UPGRADES, look round, buy, get refused, shut it."""
    db = lambda x: 10 ** (x / 20)
    out = [(0.1, "prompt", 1, 1), (0.5, "sale_pour", 1, 1)]
    out += [(0.62 + i * 0.2, "pickup", 0.9 * 2 ** (i / 7), db(-3 - 0.5 * i)) for i in range(6)]
    out += [(2 + i * 0.11, "coin_tick", 1 + 0.038 * i, db(-min(3, 0.3 * i))) for i in range(13)]
    out += [(3.46, "coin_total", 1, db(-2)), (3.6, "news_coins", 1, db(-2)), (4.7, "prompt", 1, db(-1)), (4.76, "window_open", 1, 1)]
    out += [(t, "hover", 1, 1) for t in (5.45, 5.62, 5.8, 6.4, 6.6, 8.45)] + [(6.05, "tab", 1, 1), (6.95, "button", 1, db(-3)), (7.05, "bought", 1, 1)]
    return sorted(out + [(7.42, "news_good", 1, db(-4)), (8.7, "button", 1, db(-3)), (8.8, "news_no", 1, 1), (9.8, "window_shut", 1, 1)])


def build():
    """Pay for a machine, watch it build itself, then open a chest and find a charm for the BOOK."""
    db = lambda x: 10 ** (x / 20)
    out = [(0.1, "prompt", 1, 1)] + [(0.2 + i * 0.09, "coin_tick", 1 + 0.03 * i, db(-0.4 * i)) for i in range(4)]
    out += [(0.5, "up_crumble", 1, db(-2))] + [(0.85 + i * 0.14, "up_cubes", 0.85 * 2 ** (i / 13), db(-4 - 0.2 * i)) for i in range(12)]
    out += [(2.9, "up_built", 1, 1), (3.35, "up_cheer", 1, db(-3)), (5.0, "button", 1, db(-3)), (5.2, "chest_shake", 1, 1), (5.95, "chest_open", 1, 1)]
    out += [(6.9, "ticket", 1, 1), (7.8, "charm_found", 1, 1), (9.6, "window_open", 1, 1), (10.2, "page", 1, 1), (10.8, "page", 1, 1), (11.4, "stamp", 1, 1)]
    return sorted(out)


SCENES = {"sale": sale, "build": build}
