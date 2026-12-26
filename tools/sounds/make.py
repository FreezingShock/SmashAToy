"""Draws every game sound from scratch, in four styles, as art/sounds/<id>_<style>.ogg.

  python3 tools/sounds/make.py [id ...]      needs numpy and ffmpeg

Everything is computed here from sines and noise, so the sounds are ours. A recipe says what happens
(a knock, a rise, three notes); the four instruments below decide what that is made of:
  A Arcade: chip beeps    B Toybox: wood, plastic, mallets    C Punchy: deep and clean    D Silly: rubber, slides
The ids are the ones in src/shared/Sounds.luau; tests/sounds.luau compares the two.
"""
import os, subprocess, sys, zlib
from concurrent.futures import ThreadPoolExecutor
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "sounds")
TAU = 2 * np.pi


def secs(d): return np.arange(int(SR * d)) / SR
def swept(freq): return TAU * np.cumsum(freq) / SR


def band(x, lo, hi):
    """Keeps lo..hi Hz, with soft edges."""
    spec, f = np.fft.rfft(x), np.fft.rfftfreq(len(x), 1 / SR)
    gain = 1 / (1 + (lo / np.maximum(f, 1)) ** 6) / (1 + (f / hi) ** 6)
    return np.fft.irfft(spec * gain, len(x))


def mix(*layers):
    """Layers are arrays, or (start seconds, array, gain)."""
    layers = [(0, l, 1) if isinstance(l, np.ndarray) else (tuple(l) + (1,))[:3] for l in layers]
    out = np.zeros(max(int(at * SR) + len(x) for at, x, _ in layers))
    for at, x, gain in layers:
        i = int(at * SR)
        out[i:i + len(x)] += x * gain
    return out


class Style:
    def __init__(self, key, name):
        self.key, self.rng = key, np.random.default_rng(zlib.crc32((name + key).encode()))

    def noise(self, n): return self.rng.standard_normal(n)

    def room(self, x, size=0.25, wet=0.25):
        tail = self.noise(int(SR * size)) * np.exp(-secs(size) * 6 / size)
        tail /= np.sqrt(np.sum(tail ** 2))
        n = len(x) + len(tail)
        return mix(x, np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(band(tail, 200, 6000), n), n) * wet)

    # one tone whose pitch follows `freq` (an array), before its loudness is shaped
    def voice(self, freq):
        phase, top = swept(freq), 11000 / np.max(freq)
        if self.key == "A":  # narrow pulse, built from harmonics so it does not alias
            return sum(np.sin(np.pi * k * 0.25) / k * np.sin(phase * k) for k in range(1, 20) if k < top) * 0.9
        if self.key == "B":  # flute-like, some breath
            return np.sin(phase) + 0.25 * np.sin(2 * phase) + 0.12 * band(self.noise(len(freq)), 1500, 6000)
        if self.key == "C":  # warm saw, softened
            return sum(np.sin(phase * k) / k ** 1.6 for k in range(1, 9) if k < top) + 0.5 * np.sin(phase / 2)
        return np.sin(phase + 0.6 * np.sin(phase)) + 0.3 * np.sin(3 * phase) * (3 < top)

    def note(self, f, d=0.25):
        t = secs(d + 0.05)
        fade = np.exp(-t * 5 / d) * np.minimum(1, t / 0.002)
        if self.key == "A":
            return self.voice(np.full(len(t), f)) * fade * 0.8
        if self.key == "B":  # a struck bar: overtones die first
            bar = sum(g * np.sin(TAU * f * r * t) * np.exp(-t * k / d) for r, g, k in ((1, 1, 5), (3.93, 0.45, 16), (9.2, 0.18, 40)) if f * r < 16000)
            return bar + band(self.noise(len(t)), 1500, 7000) * np.exp(-t * 400) * 0.35
        if self.key == "C":  # a clean bell
            bell = np.sin(TAU * f * t + 1.8 * np.exp(-t * 14) * np.sin(TAU * f * 2 * t)) + 0.35 * np.sin(TAU * f / 2 * t)
            return self.room(bell * fade, 0.35, 0.2)
        return self.voice(f * (1 + 0.16 * np.exp(-t * 7 / d * 0.25) * np.sin(TAU * 13 * t))) * fade  # boing

    def hit(self, weight=0.5, bright=0.5, d=None):
        """A knock. weight 0 to 1 is how heavy, bright 0 to 1 how sharp."""
        d = d or 0.1 + 0.25 * weight
        t = secs(d + 0.08)
        fade = np.exp(-t * 5 / d)
        if self.key == "A":
            step = max(1, int(3 + 12 * weight - 3 * bright))  # held noise, like an old sound chip
            crunch = np.repeat(self.rng.uniform(-1, 1, len(t) // step + 1), step)[:len(t)]
            drop = (420 - 250 * weight) * np.exp(-t * 9 / d * 0.4) + 45
            return crunch * fade * (0.35 + 0.4 * bright) + self.voice(drop) * np.exp(-t * 7 / d) * 0.8
        if self.key == "B":
            f = 900 - 680 * weight + 300 * bright
            wood = sum(g * np.sin(TAU * f * r * t + p) * np.exp(-t * k / d) for r, g, k, p in ((1, 1, 7, 0), (2.32, 0.6, 12, 1), (3.87, 0.4 * bright + 0.1, 20, 2)))
            out = [wood, band(self.noise(len(t)), 800, 3000 + 6000 * bright) * np.exp(-t * 180) * 0.7]
            for _ in range(int(2 + 4 * bright)):  # plastic bits rattling after it
                bit = secs(0.03)
                out.append((self.rng.uniform(0.03, d), np.sin(TAU * self.rng.uniform(1800, 4200) * bit) * np.exp(-bit * 220), 0.22))
            return mix(*out)
        if self.key == "C":
            sub = np.sin(swept((260 - 120 * weight) * np.exp(-t * 28) + 42 + 40 * (1 - weight)))
            crunch = band(self.noise(len(t)), 250, 1500 + 7000 * bright) * np.exp(-t * (30 - 16 * weight))
            return self.room(np.tanh(2.2 * (sub * fade + crunch * (0.35 + 0.45 * bright))), 0.12 + 0.3 * weight, 0.2)
        wobble = 1 + 0.25 * np.exp(-t * 10) * np.sin(TAU * 24 * t)
        bonk = np.sin(swept(((720 - 480 * weight) * np.exp(-t * 14) + 130 - 60 * weight) * wobble))
        return bonk * fade * 1.2 + band(self.noise(len(t)), 500, 2500) * np.exp(-t * 130) * (0.3 + bright * 0.4)

    def slide(self, f0, f1, d, wave=0.0):
        """A glide from f0 to f1 Hz. `wave` adds a wobble."""
        t = secs(d)
        x = t / d
        if self.key == "A":
            x = np.floor(x * max(6, d * 28)) / max(6, d * 28)  # climbs in steps
        freq = f0 * (f1 / f0) ** x
        if self.key == "B" and not wave:  # a run along the bars
            n = max(3, int(d * 16))
            return mix(*[(d * i / n, self.note(f0 * (f1 / f0) ** (i / (n - 1)), 0.16), 0.8) for i in range(n)])
        if self.key == "D":
            wave = max(wave, 0.035)
        freq = freq * (1 + wave * np.sin(TAU * (9 if self.key == "D" else 7) * t))
        out = self.voice(freq) * np.minimum(1, t / 0.01) * np.minimum(1, (d - t) / 0.04) * 0.6
        return out + self.air(d, f0 * 2, f1 * 2, flat=True)[:len(out)] * 0.35 if self.key == "C" else out

    def air(self, d, f0=500, f1=2500, flat=False):
        """Rushing air whose color moves from f0 to f1 Hz."""
        t, out = secs(d), 0
        for i in range(8):
            f = f0 * (f1 / f0) ** (i / 7)
            out = out + band(self.noise(len(t)), f * 0.7, f * 1.4) / np.sqrt(f) * 30 * np.exp(-((t / d * 7 - i) / 1.1) ** 2)
        if self.key == "A":  # crushed
            out = np.repeat(out[::6], 6)[:len(t)]
        shape = np.minimum(1, t / 0.02) * np.minimum(1, (d - t) / 0.05) if flat else np.sin(np.pi * (t / d) ** 0.7)
        extra = self.voice(np.linspace(f0, f1, len(t)) * 0.4) * 0.35 if self.key == "D" else 0
        return (out + extra) * shape

    def boom(self, size=0.6):
        d = 0.5 + 1.3 * size
        t = secs(d)
        body = np.sin(swept(150 * np.exp(-t * 9) + 34 + 14 * (1 - size))) * np.exp(-t * 3.2 / d)
        rubble = band(self.noise(len(t)), 40, 900) * np.exp(-t * 4 / d) * 1.6 + band(self.noise(len(t)), 900, 6000) * np.exp(-t * 14) * 0.9
        if self.key == "A":
            rate = np.repeat(self.rng.uniform(-1, 1, len(t) // 14 + 1), 14)[:len(t)]
            return rate * np.exp(-t * 4.5 / d) + self.voice(300 * np.exp(-t * 6) + 40) * np.exp(-t * 5 / d) * 0.6
        if self.key == "B":  # a crate of blocks going over
            falls = [(self.rng.uniform(0.04, d * 0.6) ** 1.1, self.hit(self.rng.uniform(0.1, 0.7), 0.7), self.rng.uniform(0.2, 0.5)) for _ in range(int(8 + 16 * size))]
            return mix(self.hit(1, 0.6, 0.5) * 1.3, body * 0.7, rubble * 0.25, *falls)
        if self.key == "C":
            return self.room(np.tanh(2.6 * (body + rubble * 0.7)), 0.6 + 0.8 * size, 0.35)
        return mix(body * 0.9 + rubble * 0.35, (0.05, self.slide(420, 60, 0.3 + 0.3 * size, 0.12), 0.8), (0.35 + 0.3 * size, self.note(150, 0.5), 0.5))

    def run(self, notes, gap=0.08, d=0.25):
        return mix(*[(i * gap, self.note(f, d), 1) for i, f in enumerate(notes)])

    def chord(self, notes, d=0.6): return mix(*[(i * 0.012, self.note(f, d), 0.6) for i, f in enumerate(notes)])


C4, D4, E4, G4, A4, C5, D5, E5, G5, A5, B5, C6, E6, G6, C7 = (
    261.6, 293.7, 329.6, 392, 440, 523.3, 587.3, 659.3, 784, 880, 987.8, 1046.5, 1318.5, 1568, 2093)


def buzz(s, f, d, rough=30):
    t = secs(d)
    return s.voice(np.full(len(t), f) * (1 + 0.03 * np.sin(TAU * rough * t))) * (0.65 + 0.35 * np.sin(TAU * rough * t)) * np.minimum(1, t / 0.008) * np.minimum(1, (d - t) / 0.03)


def zaps(s, d, n):
    out = []
    for i in range(n):
        c = secs(s.rng.uniform(0.02, 0.06))
        out.append((d * i / n, s.noise(len(c)) * np.exp(-c * 60) * (1 if s.key != "A" else 0.7) + s.voice(np.linspace(s.rng.uniform(1500, 3200), 300, len(c))) * 0.6, s.rng.uniform(0.4, 1)))
    return mix(*out)


def ticks(s, times, f):
    return mix(*[(at, s.note(f * (1 + i * 0.09), 0.05), 0.8) for i, at in enumerate(times)])


# what each sound is; `s` is the style. The length that matters is the moment it has to fit in the game.
RECIPES = {
    # smashing
    "swing": lambda s: s.air(0.2, 400, 1800),
    "hit_hammer": lambda s: s.hit(0.65, 0.6),
    "hit_fists": lambda s: mix(s.hit(0.3, 0.75, 0.09), (0.012, s.hit(0.7, 0.3, 0.06), 0.45)),
    "fist_slam": lambda s: mix(s.hit(1, 0.45, 0.3) * 1.2, (0.02, s.boom(0.3), 0.55), (0.0, s.air(0.2, 2000, 300), 0.35)),
    "hit_nunchucks": lambda s: mix(s.hit(0.15, 0.8, 0.08), (0.055, s.hit(0.25, 0.6, 0.09), 0.8)),
    "bat_crack": lambda s: mix(s.hit(0.3, 1, 0.16) * 1.2, (0.01, s.note(1250, 0.12), 0.35), (0.04, s.air(0.25, 2500, 600), 0.4)),
    "hit_drill": lambda s: mix(buzz(s, 150, 0.2, 45) * 0.8, s.hit(0.2, 0.9, 0.08) * 0.7),
    "hit_saw": lambda s: mix(buzz(s, 420, 0.15, 60) * 0.6, band(s.noise(int(SR * 0.14)), 2500, 9000) * np.exp(-secs(0.14)[:int(SR * 0.14)] * 14) * 0.5),
    "hit_toy": lambda s: mix(s.hit(0.5, 0.8), *[(0.03 + 0.035 * i, s.hit(0.1, 0.9, 0.05), 0.4) for i in range(4)]),
    "squeak": lambda s: mix(s.slide(1100, 1900, 0.07, 0.01), (0.07, s.slide(1900, 1300, 0.09, 0.01))),
    "pickup": lambda s: s.note(A5, 0.07),
    "core": lambda s: mix(s.hit(0.7, 0.5) * 0.7, (0.03, s.run([C5, E5, G5, C6, E6], 0.06, 0.4))),
    # weapons
    "blaster_fire": lambda s: mix(s.hit(0.55, 0.8, 0.18), s.air(0.22, 2200, 400) * 0.6, s.slide(500, 140, 0.12) * 0.6),
    "blaster_marble": lambda s: mix(s.note(2100, 0.07), (0.02, s.hit(0.05, 0.8, 0.04), 0.5)),
    "dynamite_throw": lambda s: mix(s.air(0.3, 400, 1500), s.slide(300, 620, 0.22) * 0.4),
    "dynamite_stick": lambda s: s.hit(0.35, 0.3, 0.12),
    "dynamite_fuse": lambda s: mix(band(s.noise(int(SR * 0.7)), 3500, 9000) * 0.12, ticks(s, [0.75 * (1 - (1 - i / 7) ** 1.6) for i in range(7)], 1000)),
    "boom": lambda s: s.boom(0.5),
    "anvil_call": lambda s: s.note(330, 0.3),
    "anvil_fall": lambda s: s.slide(1900, 520, 0.5),
    "anvil_land": lambda s: mix(s.hit(1, 0.7, 0.4) * 1.2, *[(0.01, s.note(f, 0.9), 0.35) for f in (415, 667, 1130)]),
    "zapper_charge": lambda s: mix(s.slide(220, 1300, 0.34) * 0.7, zaps(s, 0.32, 7) * 0.35),
    "zapper_strike": lambda s: mix(zaps(s, 0.28, 12), s.hit(0.8, 1, 0.35)),
    "zapper_crawl": lambda s: zaps(s, 0.07, 2),
    "chompers_wind": lambda s: ticks(s, [i * 0.045 for i in range(7)], 900),
    "chompers_bite": lambda s: mix(s.hit(0.2, 1, 0.06), (0.07, s.hit(0.3, 0.7, 0.08))),
    "disc_throw": lambda s: mix(s.air(0.35, 900, 3000), s.slide(700, 1500, 0.3, 0.05) * 0.4),
    "disc_cut": lambda s: mix(buzz(s, 900, 0.09, 80) * 0.5, s.hit(0.1, 1, 0.07) * 0.8),
    "disc_catch": lambda s: mix(s.hit(0.2, 0.5, 0.08), s.note(1300, 0.2) * 0.35),
    "rocket_launch": lambda s: mix(s.hit(0.7, 0.6, 0.25), s.air(0.6, 500, 2600), s.slide(160, 520, 0.5) * 0.4),
    "blackhole_throw": lambda s: s.slide(700, 260, 0.35, 0.06),
    "blackhole_hum": lambda s: mix(buzz(s, 70, 0.9, 9), s.slide(110, 420, 0.9, 0.05) * 0.6, s.air(0.9, 200, 1400, True) * 0.4),
    "blackhole_snap": lambda s: mix(s.air(0.1, 600, 3500) * 0.7, (0.05, s.boom(0.3), 1), (0.05, s.hit(1, 0.4), 0.8)),
    "nuke_call": lambda s: mix(s.note(220, 0.3), (0.05, s.note(277, 0.35), 0.8)),
    "nuke_alarm": lambda s: mix(*[(i * 0.27, buzz(s, 660 if i % 2 == 0 else 495, 0.24, 24), 0.8) for i in range(4)]),
    "nuke_fall": lambda s: s.slide(2100, 380, 1.1, 0.012),
    "nuke_boom": lambda s: s.boom(1),
    # claw machine
    "claw_start": lambda s: s.run([C5, G5, C6], 0.09, 0.3),
    "claw_motor": lambda s: mix(buzz(s, 130, 0.09, 35) * 0.7, s.hit(0.1, 0.3, 0.04) * 0.5),
    "claw_over": lambda s: s.note(E6, 0.05),
    "claw_lined": lambda s: s.run([E6, G6], 0.05, 0.14),
    "claw_lower": lambda s: s.slide(620, 260, 0.4),
    "claw_touch": lambda s: s.hit(0.45, 0.4),
    "claw_missed": lambda s: mix(s.hit(0.6, 0.3), (0.1, s.slide(330, 150, 0.4), 0.7)),
    "claw_grab": lambda s: mix(s.hit(0.5, 0.7), (0.06, s.hit(0.2, 1, 0.07), 0.8), (0.1, s.note(G5, 0.2), 0.4)),
    "claw_lift": lambda s: mix(s.hit(0.08, 0.7, 0.04), s.note(620, 0.05) * 0.4),
    "claw_open": lambda s: mix(s.hit(0.3, 0.8, 0.1), s.slide(500, 800, 0.1) * 0.4),
    "claw_prize": lambda s: mix(s.hit(0.5, 0.4), (0.05, s.run([G5, C6], 0.08, 0.3), 0.8)),
    "beat_good": lambda s: mix(s.hit(0.3, 0.5, 0.1) * 0.7, s.note(G5, 0.2)),
    "beat_perfect": lambda s: mix(s.hit(0.4, 0.7, 0.12) * 0.7, s.chord([C6, E6, G6], 0.35)),
    "beat_miss": lambda s: mix(s.hit(0.5, 0.2), s.slide(240, 130, 0.22) * 0.7),
    "circle_in": lambda s: s.slide(520, 900, 0.07),
    # arrows that push the claw
    "arrow_stop": lambda s: mix(s.hit(0.2, 0.6, 0.07) * 0.6, s.note(E5, 0.18)),
    "arrow_none": lambda s: s.note(A4 / 2, 0.22),
    "arrow_gold": lambda s: s.run([E6, G6, C7], 0.05, 0.35),
    "arrow_fizzle": lambda s: mix(s.air(0.2, 1500, 300), s.slide(420, 180, 0.18) * 0.5),
    "arrow_fly": lambda s: s.air(0.25, 700, 3200),
    "arrow_push": lambda s: mix(s.hit(0.6, 0.5), s.air(0.2, 1800, 500) * 0.4),
    "brace_good": lambda s: mix(s.hit(0.35, 0.5, 0.1), s.note(D5, 0.25) * 0.8),
    "brace_perfect": lambda s: mix(s.hit(0.5, 0.7, 0.14), s.chord([D5, A5, D5 * 2], 0.4)),
    "brace_early": lambda s: mix(s.hit(0.3, 0.2), (0.02, buzz(s, 170, 0.16, 28), 0.7)),
    # prize reveal
    "reveal_fall": lambda s: s.note(500, 0.09),
    "reveal_land": lambda s: s.hit(0.95, 0.5),
    "reveal_step": lambda s: mix(s.note(C5, 0.35), s.hit(0.2, 0.4, 0.08) * 0.5),
    "reveal_dark": lambda s: mix(s.hit(1, 0.1, 0.5), s.slide(260, 60, 0.5) * 0.6),
    "reveal_show": lambda s: mix(s.hit(0.9, 0.6) * 0.8, s.run([C5, E5, G5, C6], 0.07, 0.6), (0.3, s.chord([C6, E6, G6], 0.9), 0.8)),
    "card_traits": lambda s: s.run([E5, B5], 0.06, 0.25),
    "card_in": lambda s: mix(s.air(0.12, 800, 2400) * 0.5, (0.08, s.hit(0.35, 0.6, 0.12))),
    "card_count": lambda s: s.note(A5, 0.05),
    "card_stamp": lambda s: mix(s.hit(0.7, 0.8) * 1.1, (0.04, s.chord([G5, C6, E6], 0.5), 0.7)),
    "card_plain": lambda s: s.note(G5, 0.25),
    # claw machine upgrade
    "up_crumble": lambda s: mix(s.hit(0.8, 0.8), *[(s.rng.uniform(0.03, 0.4), s.hit(s.rng.uniform(0, 0.4), 0.9, 0.08), 0.5) for _ in range(9)]),
    "up_swirl": lambda s: mix(s.note(A4, 0.3), s.air(0.25, 600, 2400) * 0.3),
    "up_word": lambda s: mix(s.hit(0.8, 0.8), s.chord([C5, G5, C6, E6], 0.8)),
    "up_cubes": lambda s: s.hit(0.08, 0.8, 0.05),
    "up_built": lambda s: s.run([G4, C5, E5, G5, C6], 0.075, 0.6),
    "up_cheer": lambda s: s.chord([C5, E5, G5, C6], 0.7),
    # coins, menus and news
    "coin_tick": lambda s: s.note(B5, 0.06),
    "coin_total": lambda s: s.run([B5, E6], 0.07, 0.4),
    "bought": lambda s: mix(s.hit(0.3, 0.9, 0.08) * 0.6, (0.06, s.run([G5, B5, E6, G6], 0.05, 0.35))),
    "prompt": lambda s: s.note(D5, 0.1),
    "button": lambda s: mix(s.hit(0.05, 0.5, 0.04), s.note(C6, 0.05) * 0.4),
    "news_info": lambda s: s.run([G5, D5 * 2], 0.09, 0.22),
    "news_good": lambda s: s.run([C5, E5, G5], 0.07, 0.25),
    "news_no": lambda s: mix(buzz(s, 185, 0.11, 26), (0.14, buzz(s, 147, 0.18, 26), 1)),
    "news_coins": lambda s: s.run([E6, B5, E6, G6], 0.05, 0.25),
    "news_win": lambda s: mix(s.run([C5, C5, C5, G5], 0.1, 0.25), (0.4, s.chord([C5, E5, G5, C6], 0.9), 0.9)),
    "news_frenzy": lambda s: mix(s.slide(260, 1040, 0.35, 0.03) * 0.8, (0.33, s.hit(0.8, 0.9)), (0.33, s.chord([C5, G5, C6], 0.7), 0.8)),
}


def finish(x):
    """No leading silence, a short fade at the end, and every clip about as loud as the next."""
    loud = np.flatnonzero(np.abs(x) > np.max(np.abs(x)) * 0.004)
    x = x[max(0, loud[0] - 20):loud[-1] + 1].copy()
    edge = min(len(x) // 4, 400)
    x[-edge:] *= np.linspace(1, 0, edge)
    x = band(np.pad(x, (0, 800)), 30, 15000)
    window = min(len(x), int(SR * 0.05))
    power = np.convolve(x ** 2, np.ones(window) / window, "valid").max() ** 0.5
    x = np.tanh(x / power * 0.26)
    return x * min(1, 0.92 / np.max(np.abs(x)))


def save(job):
    name, key = job
    x = finish(RECIPES[name](Style(key, name)))
    path = os.path.join(OUT, f"{name}_{key}.ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1",
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "3", path],
                   input=(x * 32767).astype("<i2").tobytes(), check=True)
    return name, key, len(x) / SR, float(np.max(np.abs(x))), os.path.getsize(path)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[1:] or list(RECIPES)
    with ThreadPoolExecutor(4) as pool:
        rows = list(pool.map(save, [(n, k) for n in names for k in "ABCD"]))
    for name in names:
        print(name.ljust(18), "  ".join(f"{k} {d:.2f}s" for n, k, d, _, _ in rows if n == name))
    print(f"{len(rows)} files, {sum(r[4] for r in rows) / 1e6:.1f} MB")
