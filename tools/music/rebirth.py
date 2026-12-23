"""Everything heard on the rebirth trip, as art/music/<id>.ogg and art/sounds/<id>_C.ogg.

  python3 tools/music/rebirth.py [id ...]      needs numpy, scipy and ffmpeg; about a minute for all

Two pieces of music (the galaxy room's endless loop, the way back up), three stings for buying an upgrade
and the sounds of the trip. All of it is in D and shares one rising call, D A C E, so a sting or a
sound fits over any bar of the loop. CUES says when things happen on the way up: change it when the
camera changes, and record the ascension again.
"""
import os, re, subprocess, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from synth import PITCHED, SR, TAU, band, drum, envelope, hz, secs, stereo

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art")
CALL = (62, 69, 72, 76)  # D A C E

# The trip as src/client/Rebirth.luau times it. Down: seconds after the seam of light cracks the pad.
DOORS, DOWN = 0.45, 1.75  # the doors jolt, and hang open
# Back up: seconds after the hatch starts to open. At "whole" the body is done and the pad slams shut.
CUES = {"rise": 0.9, "out": 3.8, "rebuild": 5.2, "whole": 6.2}
RUN, GATHER = 0.5, 0.45  # buying: light runs up the branch, then voxels rush together


class Tape:
    """Something to record on. An endless one wraps round, tails and echoes too, so its end runs into its start."""
    def __init__(self, seconds, endless=False):
        self.n, self.endless = int(seconds * SR), endless
        self.dry, self.wet = np.zeros((self.n, 2)), np.zeros((self.n, 2))

    def put(self, at, x, gain=1.0, pan=0.0, room=0.3):
        if x.ndim == 1:
            x = stereo(x)
        x = x * np.array([np.sqrt((1 - pan) / 2), np.sqrt((1 + pan) / 2)]) * gain * 1.414
        i = int(at * SR)
        if self.endless:
            where = np.arange(i, i + len(x)) % self.n
            np.add.at(self.dry, where, x * (1 - room))
            np.add.at(self.wet, where, x * room)
        else:
            i = max(i, 0)
            x = x[:max(0, self.n - i)]
            self.dry[i:i + len(x)] += x * (1 - room)
            self.wet[i:i + len(x)] += x * room

    def play(self, who, at, notes, hold, vel=0.6, gain=1.0, pan=0.0, room=0.3, spread=0.0):
        for k, midi in enumerate(notes if isinstance(notes, (tuple, list)) else (notes,)):
            self.put(at + k * spread, PITCHED[who](midi, hold, vel), gain, pan, room)

    def master(self, size=3.0, wet=1.0, dark=3500, drive=1.0):
        t, rng = secs(size), np.random.default_rng(3)
        hall = band(rng.standard_normal((len(t), 2)), 140, dark) * (np.exp(-t * 6.9 / size) * np.clip(t / 0.03, 0, 1))[:, None]
        hall /= np.sqrt((hall ** 2).sum(0))
        n = self.n if self.endless else self.n + len(t)
        out = np.fft.irfft(np.fft.rfft(self.wet, n, 0) * np.fft.rfft(hall, n, 0), n, 0)[:self.n] * wet + self.dry
        out -= out.mean(0)
        return np.tanh(out * drive * 0.5 / np.percentile(np.abs(out), 99.9)) / drive


def rush(d, f0, f1, shape, seed=1):
    """Air whose color moves from f0 to f1 Hz, a little different in each ear. `shape`: loudness over 0 to 1."""
    t, rng, out = secs(d), np.random.default_rng(seed), 0
    x = t / d
    for i in range(10):
        f = f0 * (f1 / f0) ** (i / 9)
        out = out + band(rng.standard_normal((len(t), 2)), f * 0.75, f * 1.3) / np.sqrt(f) * 26 * np.exp(-((x * 9 - i) / 1.2) ** 2)[:, None]
    return out * (shape(x) * np.clip(t / 0.01, 0, 1) * np.clip((d - t) / 0.05, 0, 1))[:, None]


def glide(f0, f1, d, shape, bend=1.0):
    """A pure low tone sliding from f0 to f1 Hz."""
    t = secs(d)
    x = t / d
    w = TAU * np.cumsum(f0 * (f1 / f0) ** (x ** bend)) / SR
    return (np.sin(w) + 0.25 * np.sin(2 * w) + 0.08 * np.sin(3 * w)) * shape(x) * np.clip(t / 0.01, 0, 1) * np.clip((d - t) / 0.05, 0, 1)


def thump(low=42, high=120, d=0.7, grit=0.35, seed=1):
    """A deep, round hit with some wood on it."""
    t = secs(d)
    noise = np.random.default_rng(seed).standard_normal(len(t))
    body = np.sin(TAU * np.cumsum(low + (high - low) * np.exp(-t * 26)) / SR) * np.exp(-t * 4.5 / d)
    wood = np.sin(TAU * 310 * t) * np.exp(-t * 38) * 0.35 + band(noise, 250, 2600) * np.exp(-t * 45) * grit
    return np.tanh(1.8 * (body + wood)) * np.clip((d - t) / 0.08, 0, 1)


def block(f, seed):
    """One wooden cube clicking onto another."""
    t = secs(0.16)
    noise = np.random.default_rng(seed).standard_normal(len(t))
    return (np.sin(TAU * f * t) * np.exp(-t * 42) + 0.45 * np.sin(TAU * f * 2.7 * t) * np.exp(-t * 80) + band(noise, 900, 6000) * np.exp(-t * 170) * 0.5) * np.clip((0.16 - t) / 0.02, 0, 1)


def star(midi, d=1.6):
    """A small bright point that rings."""
    t, f = secs(d), hz(midi)
    out = sum(g * np.sin(TAU * f * r * t + r) * np.exp(-t * k) for r, g, k in ((1, 1, 3.2), (2.01, 0.3, 5), (3.02, 0.12, 8)) if f * r < 13000)
    return out * np.clip(t / 0.003, 0, 1) * np.clip((d - t) / 0.2, 0, 1)


def choir(midi, hold, vel=0.5, rise=1.0):
    """Far voices singing "ooh": many sines that never quite agree."""
    t, f = secs(hold + 2.0), hz(midi)
    rng, out = np.random.default_rng(int(midi)), np.zeros((len(t), 2))
    for _ in range(5):
        drift = 1 + 0.0035 * np.sin(TAU * rng.uniform(0.15, 0.4) * t + rng.uniform(0, TAU)) + rng.uniform(-0.003, 0.003) + 0.003 * np.sin(TAU * rng.uniform(4.2, 5.4) * t)
        w = TAU * np.cumsum(f * drift) / SR
        tone = sum(np.sin(k * w) / k ** 1.4 / (1 + (f * k / 900) ** 2) for k in range(1, 6))
        side = rng.uniform(0.15, 0.85)
        out += stereo(tone * np.sqrt(1 - side), tone * np.sqrt(side))
    return out * (envelope(t, hold, min(rise, hold), 2.0) * vel * 0.4)[:, None]


# music ------------------------------------------------------------------------------
def deep_shelf():
    """The galaxy room: 56 bars at 72, slow and wide, that never start and never end."""
    bar = 4 * 60 / 72
    x = Tape(56 * bar, endless=True)
    # two bars each: root, then the voices above it
    Dm, Bb, F, C, Gm, Am = (38, (57, 60, 64, 65)), (34, (57, 60, 62, 65)), (41, (55, 57, 60, 64)), (36, (55, 57, 62, 64)), (43, (57, 58, 62, 65)), (45, (55, 60, 62, 64))
    parts = [
        ("open", (Dm, Bb, F, C, Dm, Bb, Gm, C)),  # only the room
        ("drift", (Dm, Bb, F, C, Dm, Gm, Bb, C)),  # a slow turning figure and the call
        ("deep", (Dm, Dm, Bb, Bb, Gm, Am)),  # nearly nothing
        ("lights", (F, C, Dm, Bb, F, Am)),  # the stars answer each other
    ]
    rng = np.random.default_rng(11)
    at = 0.0
    for part, chords in parts:
        for i, (root, voices) in enumerate(chords):
            d = 2 * bar
            x.play("pad", at, voices, d * 0.95, 0.5, 0.17 if part != "deep" else 0.1, 0, 0.6)
            x.put(at, choir(voices[2] + (12 if part in ("lights", "drift") else 0), d * 0.8, 0.5, 3), 0.2, 0.2, 0.75)
            if part == "deep":
                x.put(at, choir(voices[0], d * 0.9, 0.5, 3), 0.3, -0.3, 0.75)
            # a floor you feel more than hear
            t = secs(d + 1)
            x.put(at, np.sin(TAU * hz(root) * t) * envelope(t, d, 1.6, 1.0) + 0.3 * np.sin(TAU * 2 * hz(root) * t) * envelope(t, d, 2.5, 1.0), 0.16, 0, 0.05)
            x.play("bass", at, root + 12, 1.8, 0.5, 0.2, 0, 0.35)
            if part != "deep":  # a heart, far down
                for b in (0, 1):
                    x.put(at + b * bar, drum("kick", 0), 0.22, 0, 0.35)
                    x.put(at + b * bar + 0.42, drum("kick", 0), 0.1, 0, 0.35)
            if part in ("drift", "lights"):
                order = (0, 2, 1, 3, 2, 1, 3, 2)
                for s in range(16):
                    tide = 0.55 + 0.45 * np.sin(TAU * (s / 16 + i / 4))
                    x.play("keys", at + s * bar / 8, voices[order[s % 8]] + 12, 0.35, 0.4, 0.09 * tide, 0.55 * np.sin(s * 1.3), 0.5)
                for b in range(8):
                    x.put(at + b * bar / 4 + bar / 8, drum("shaker", b % 3), 0.035, 0.4 * (-1) ** b, 0.4)
            # single stars, on notes of the chord, each with two echoes on the other side
            for _ in range({"open": 3, "drift": 2, "deep": 2, "lights": 6}[part]):
                beat = rng.integers(0, 16) / 16 * d
                note, side = int(rng.choice(voices)) + int(rng.choice((24, 24, 12))), rng.uniform(-0.8, 0.8)
                for e in range(3):
                    x.put(at + beat + e * bar * 3 / 16, star(note, 2.2), 0.08 * 0.5 ** e, side * (-1) ** e, 0.65)
            at += d
    # the call, never twice alike: (bar, notes as (beat, midi, beats held), who)
    calls = [
        (6, ((0, 62, 2), (2, 69, 4)), "glass"),
        (14, ((0, 62, 1.5), (1.5, 69, 1.5), (3, 72, 1), (4, 74, 4)), "glass"),
        (18, ((0, 74, 1.5), (1.5, 72, 1.5), (3, 69, 5)), "flute"),
        (22, ((0, 67, 1.5), (1.5, 69, 1.5), (3, 72, 1), (4, 76, 4)), "flute"),
        (26, ((0, 74, 1.5), (1.5, 70, 1.5), (3, 69, 1), (4, 65, 4)), "vibes"),
        (30, ((0, 64, 1.5), (1.5, 67, 1.5), (3, 72, 5)), "glass"),
        (34, ((0, 62, 3), (3, 69, 5)), "vibes"),
        (42, ((0, 64, 2), (2, 62, 2), (4, 60, 4)), "vibes"),
        (45, ((0, 72, 1.5), (1.5, 76, 1.5), (3, 79, 5)), "glass"),
        (49, ((0, 74, 1.5), (1.5, 77, 1.5), (3, 81, 5)), "flute"),
        (53, ((0, 76, 2), (2, 72, 2), (4, 69, 4)), "glass"),
    ]
    for start, notes, who in calls:
        for beat, midi, held in notes:
            for e in range(3):
                x.play(who, start * bar + beat * bar / 4 + e * bar * 3 / 16, midi, held * bar / 4 * 0.95, 0.5, 0.21 * 0.38 ** e, (0.1, -0.6, 0.6)[e], 0.55)
    # wind between the stars, one slow breath every four bars
    for i in range(14):
        x.put(i * 4 * bar, rush(5 * bar, 260, 1100 if i % 2 else 650, lambda u: np.sin(np.pi * u) ** 2, 20 + i), 0.05, 0.3 * (-1) ** i, 0.5)
    return x.master(6.0, 1.1, 3000)


def ascension():
    """The way up: the floor of the galaxy, a climb that never stops, daylight, then a band that locks in as the body does."""
    c = CUES
    x = Tape(c["whole"] + 7.0)
    rise, out, rebuild, whole = c["rise"], c["out"], c["rebuild"], c["whole"]
    up = out - rise
    # the hatch: one held low D and voices that open with the light
    t = secs(out + 0.4)
    x.put(0, (np.sin(TAU * hz(38) * t) + 0.35 * np.sin(TAU * hz(50) * t)) * envelope(t, out, 0.5, 0.4), 0.26, 0, 0.1)
    for k, midi in enumerate((62, 69, 74)):
        x.put(0.1 + k * 0.12, choir(midi, out, 0.6, 1.0), 0.32, (-0.4, 0, 0.4)[k], 0.6)
    x.put(0.05, star(86, 2.5), 0.22, 0, 0.7)
    # the climb: B flat, C, D, each a step up, an arpeggio that speeds up over them and a drum underneath
    for k, (root, voices) in enumerate(((34, (58, 62, 65, 69)), (36, (60, 64, 67, 74)), (40, (61, 64, 69, 73)))):
        a = rise + up * (0, 0.42, 0.76)[k]
        d = up * (0.42, 0.34, 0.24)[k]
        x.play("pad", a, voices, d, 0.6, 0.2 + 0.06 * k, 0, 0.45)
        x.play("synbass", a, root, d * 0.95, 0.7, 0.3, 0, 0.1)
        x.play("horn", a, (voices[0], voices[2]), d * 0.95, 0.5, 0.14 + 0.05 * k, 0.2, 0.4)
    ladder = (62, 65, 69, 70, 74, 77, 81, 82, 86, 89, 93, 94)
    at, i = rise, 0
    while at < out - 0.05:
        u = (at - rise) / up
        step = 0.22 * (1 - u) + 0.075 * u
        note = ladder[min(len(ladder) - 1, int(u * 8) + (0, 2, 1, 3)[i % 4])]
        note = {70: 72, 82: 84, 94: 96}.get(note, note) if u > 0.42 else note
        note = {65: 64, 72: 73, 74: 73, 77: 76, 84: 85, 86: 85, 89: 88, 96: 97}.get(note, note) if u > 0.76 else note
        x.play("celesta", at, note, 0.2, 0.6, 0.09 + 0.12 * u, 0.6 * np.sin(i * 1.7), 0.4)
        x.play("marimba", at, note - 12, 0.2, 0.6, 0.12 + 0.12 * u, -0.4 * np.sin(i * 1.7), 0.25)
        x.put(at, drum("conga" if i % 3 else "tumba", i % 3), 0.08 + 0.2 * u, 0.2, 0.2)
        at, i = at + step, i + 1
    x.put(rise, rush(up, 200, 6000, lambda u: u ** 2.2), 0.2, 0, 0.3)
    # daylight: one breath of nothing, then D major as wide as it goes
    x.put(out, thump(36, 130, 1.4), 0.75, 0, 0.25)
    x.put(out, drum("ride", 0), 0.35, 0.3, 0.4)
    x.put(out, rush(1.6, 7000, 900, lambda u: (1 - u) ** 2, 5), 0.16, 0, 0.5)
    hold = rebuild - out
    x.play("pad", out, (62, 66, 69, 73, 76), hold + 0.4, 0.7, 0.24, 0, 0.45)
    x.play("bass", out, 38, hold, 0.8, 0.4, 0, 0.1)
    x.play("horn", out, (66, 69), hold, 0.6, 0.18, -0.2, 0.4)
    for k, midi in enumerate((74, 81, 85, 88)):  # the call, in major at last
        x.play("glass", out + 0.06 + k * min(0.16, hold / 6), midi, 0.5 if k < 3 else hold * 0.6, 0.7, 0.26, 0.1, 0.45)
        x.play("celesta", out + 0.06 + k * min(0.16, hold / 6), midi, 0.4, 0.7, 0.16, -0.3, 0.5)
    # the rebuild: the band finds its beat. Four steps to the last cube, with everyone a little louder each time.
    step = (whole - rebuild) / 4
    for k in range(4):
        a = rebuild + k * step
        chord = ((55, 59, 62, 66), (55, 59, 62, 66), (57, 61, 64, 67), (57, 61, 64, 70))[k]
        x.play("keys", a, chord, step * 0.7, 0.6, 0.13 + 0.02 * k, -0.2, 0.25)
        x.play("synbass", a, (43, 43, 45, 49)[k], step * 0.7, 0.7, 0.3, 0, 0.08)
        x.put(a, drum("kick", 0), 0.4, 0, 0.1)
        x.put(a + step / 2, drum("snare" if k > 1 else "clap", k % 3), 0.14 + 0.07 * k, 0.1, 0.2)
        x.put(a + step / 2, drum("hat", k % 3), 0.2, 0.4, 0.1)
        x.play("marimba", a, (74, 78, 81, 85)[k], 0.2, 0.8, 0.3, 0.3, 0.25)
        x.play("marimba", a + step / 2, (71, 74, 78, 82)[k], 0.2, 0.7, 0.24, 0.3, 0.25)
    # whole: a big warm chord, the call once more on the vibes, and a wink at the end
    x.put(whole, thump(40, 120, 1.1), 0.6, 0, 0.2)
    x.put(whole, drum("snare", 1), 0.35, 0, 0.3)
    x.put(whole, drum("ride", 1), 0.4, 0.3, 0.4)
    x.play("bass", whole, 38, 2.6, 0.8, 0.42, 0, 0.1)
    x.play("keys", whole, (54, 57, 61, 64), 3.0, 0.7, 0.2, -0.2, 0.3)
    x.play("pad", whole, (62, 66, 69, 73, 76), 3.2, 0.6, 0.2, 0, 0.45)
    x.play("horn", whole, (69, 74, 78), 1.6, 0.6, 0.17, 0.2, 0.4)
    beat = 60 / 94  # the songs' own tempo, so what follows feels like the same band
    for k, midi in enumerate((74, 81, 78, 76, 73, 76)):
        x.play("vibes", whole + beat * (1, 1.67, 2, 2.67, 3, 4)[k], midi, 0.5 if k < 5 else 1.6, 0.6, 0.24, 0.15, 0.4)
    for k in range(1, 5):
        x.put(whole + beat * k, drum("ride" if k % 2 else "rim", k % 3), 0.13, 0.3, 0.3)
    x.play("celesta", whole + beat * 5, (88, 90), 0.6, 0.5, 0.12, -0.3, 0.6, 0.09)
    return fade(x.master(2.4, 1.0, 5500, 1.2), 2.5)


# buying an upgrade: 1 a small one, 2 a branch, 3 the biggest ---------------------------
def star_buy(size):
    x = Tape((1.9, 3.0, 5.0)[size - 1])
    gap = (0.075, 0.085, 0.1)[size - 1]
    notes = (CALL[:3], CALL + (81,), CALL + (81, 84, 88))[size - 1]
    x.put(0, thump((70, 50, 38)[size - 1], (180, 150, 130)[size - 1], (0.3, 0.6, 1.2)[size - 1]), (0.4, 0.6, 0.8)[size - 1], 0, 0.15)
    for k, midi in enumerate(notes):
        a = 0.02 + k * gap
        x.play("marimba", a, midi, 0.2, 0.8, 0.4, -0.2, 0.25)
        x.play("celesta", a, midi + 12, 0.4, 0.7, 0.24, 0.3, 0.4)
    last = 0.02 + (len(notes) - 1) * gap
    x.put(last, star(notes[-1] + 12, 1.8), 0.2, 0, 0.6)
    if size >= 2:
        d = (0, 0.8, 2.0)[size - 1]
        x.play("keys", last, (62, 69, 72, 76), d, 0.7, 0.18, 0, 0.35, 0.012)
        x.play("bass", last, 38, d, 0.8, 0.35, 0, 0.1)
        x.play("horn", last, (69, 76), d * 0.8, 0.6, 0.15, 0.2, 0.4)
        x.put(0, rush(last + 0.35, 500, 5000, lambda u: np.sin(np.pi * u ** 1.6)), 0.12, 0, 0.3)
    if size == 3:
        x.put(last, thump(36, 140, 1.6), 0.7, 0, 0.3)
        x.put(last, drum("ride", 0), 0.35, 0.2, 0.5)
        x.play("pad", last, (50, 57, 62, 69, 76), 2.0, 0.7, 0.22, 0, 0.5)
        for k, midi in enumerate((74, 81)):
            x.put(last, choir(midi, 1.6, 0.6, 0.2), 0.35, 0.4 * (-1) ** k, 0.6)
        for k in range(10):  # sparks coming down
            x.put(last + 0.25 + k * 0.13, star((100, 96, 93, 88, 86, 84, 81, 76, 74, 69)[k], 1.2), 0.1, 0.7 * np.sin(k * 2.1), 0.6)
    return fade(x.master((1.2, 1.8, 2.8)[size - 1], 0.8, 6000, 1.5), 0.5)


# the trip -----------------------------------------------------------------------------
def rebirth_open():
    """The pad: a catch lets go, the seam sings, then both doors jolt loose and fall open on their hinges."""
    x = Tape(DOWN + 1.0)
    for at, low in ((0, 66), (0.08, 52)):
        x.put(at, thump(low, 200, 0.3, 0.6, int(low)), 0.4, 0, 0.15)
    for k, midi in enumerate((62, 69, 74)):  # the line of light
        x.put(0.05, choir(midi, DOORS + 0.3, 0.6, 0.35), 0.3, 0.4 * (k - 1), 0.5)
        x.put(0.02 + 0.05 * k, star(midi + 24, 1.4), 0.1, 0.4 * (k - 1), 0.6)
    swing = DOWN - DOORS
    x.put(DOORS, thump(44, 150, 0.6, 0.6, 21), 0.75, 0, 0.25)
    for k, f in enumerate((415, 667, 1130)):  # iron
        x.put(DOORS, star(69 + 12 * np.log2(f / 440), 0.8), 0.09, 0.3 * (k - 1), 0.4)
    x.put(DOORS + 0.1, glide(95, 48, swing, lambda u: np.sin(np.pi * u) ** 0.8), 0.2, 0, 0.1)
    x.put(DOORS, rush(swing, 3200, 450, lambda u: (1 - u) ** 1.1, 3), 0.5, 0, 0.25)
    for k in range(11):  # the hinges, quicker as the doors fall
        x.put(DOORS + 0.12 + (swing - 0.2) * (k / 11) ** 0.75, block(420 - 18 * k, k), 0.36, 0.6 * (-1) ** k, 0.15)
    x.put(DOWN - 0.03, thump(38, 110, 0.8, 0.5, 9), 0.8, 0, 0.3)
    x.put(DOWN + 0.03, thump(46, 120, 0.5, 0.5, 10), 0.4, 0, 0.3)
    return fade(x.master(1.4, 0.7, 4000, 1.6), 0.4)


def rebirth_dive():
    """Down the shaft: air tears past, each square of light whips by closer to the last, and the bottom falls out."""
    x = Tape(5.0)  # the shaft is 2.4 long; a slow device stays in it longer, so the air goes on, thinning out
    def gust(u): return np.interp(u * 4.8, (0, 0.5, 1.1, 2.4, 4.8), (0, 0.45, 1, 0.75, 0))
    x.put(0, rush(4.8, 900, 1900, gust, 4), 0.75, 0, 0.2)
    x.put(0, glide(180, 34, 4.8, gust, 0.45), 0.24, 0, 0.1)
    at, k = 0.15, 0
    while at < 3.6:
        whip = rush(0.26, 2600, 700, lambda u: np.exp(-((u - 0.35) / 0.17) ** 2), 40 + k)
        side = np.linspace(-0.8, 0.8, len(whip)) * (-1) ** k
        x.put(at, whip * np.stack([1 - side, 1 + side], 1), 0.6 * gust(at / 4.8), 0, 0.25)
        x.put(at + 0.06, star(CALL[k % 4] + 12 * (1 + k // 4 % 2), 0.5), 0.17 * gust(at / 4.8), 0.6 * (-1) ** k, 0.5)
        at, k = at + max(0.1, 0.34 * 0.85 ** k), k + 1
    return fade(x.master(2.0, 0.8, 4500, 1.4), 0.5)


def rebirth_title():
    """REBIRTH: one grand chord, like a curtain going up in space."""
    x = Tape(4.5)
    x.put(0, rush(0.35, 400, 5000, lambda u: u ** 2, 6), 0.25, 0, 0.3)
    x.put(0.3, thump(34, 120, 1.6), 0.9, 0, 0.35)
    x.put(0.3, drum("ride", 2), 0.3, 0.2, 0.5)
    for k, midi in enumerate((38, 50, 57, 62, 69)):
        x.play("horn", 0.3 + 0.02 * k, midi, 1.7, 0.8, 0.2, 0.25 * (k - 2), 0.4)
    x.play("pad", 0.3, (50, 57, 62, 69, 76), 2.2, 0.8, 0.24, 0, 0.5)
    for k, midi in enumerate((74, 81)):
        x.put(0.3, choir(midi, 1.6, 0.6, 0.3), 0.4, 0.4 * (-1) ** k, 0.6)
    for k, midi in enumerate(CALL):
        x.put(0.75 + 0.15 * k, star(midi + 24, 2.0), 0.13, 0.5 * (-1) ** k, 0.6)
    return fade(x.master(3.2, 1.0, 5000, 1.5), 1.0)


def rebirth_arrive():
    """Out into the open: the noise stops, and the size of the place arrives slowly."""
    x = Tape(5.5)
    x.put(0, thump(32, 70, 1.8, 0.08), 0.6, 0, 0.5)
    x.put(0, rush(4.0, 1800, 300, lambda u: np.sin(np.pi * u ** 0.6) ** 2, 7), 0.14, 0, 0.6)
    x.play("pad", 0.2, (50, 57, 64, 69), 2.8, 0.7, 0.22, 0, 0.6)
    for k, midi in enumerate((74, 76, 81)):
        x.put(0.5 + 0.35 * k, choir(midi, 2.0, 0.6, 1.2), 0.35, 0.5 * (k - 1), 0.7)
    rng = np.random.default_rng(5)
    for k in range(14):  # the stars come on
        x.put(0.5 + 0.21 * k, star(int(rng.choice((81, 84, 86, 88, 93, 96, 98))), 1.8), 0.075, rng.uniform(-0.9, 0.9), 0.7)
    return fade(x.master(4.5, 1.1, 4500, 1.2), 1.2)


def rebirth_hatch():
    """Far above, the hatch: stone slides, and light comes through with a sound of its own."""
    x = Tape(2.6)
    x.put(0, thump(50, 160, 0.5, 0.5, 12), 0.5, 0, 0.45)
    x.put(0.05, rush(0.9, 300, 900, lambda u: np.sin(np.pi * u) ** 0.7, 8), 0.45, 0, 0.35)
    x.put(0.7, thump(58, 150, 0.4, 0.5, 13), 0.4, 0, 0.45)
    for k, midi in enumerate((74, 81, 86)):
        x.put(0.25 + 0.05 * k, choir(midi, 1.0, 0.6, 0.6), 0.4, 0.4 * (k - 1), 0.6)
        x.put(0.55, star(midi + 12, 1.8), 0.12, 0.4 * (k - 1), 0.6)
    return fade(x.master(2.6, 0.9, 5000, 1.4), 0.7)


def rebirth_rise():
    """Lifted: as long as the climb in CUES, faster and brighter to the top."""
    d = CUES["out"] - CUES["rise"]
    x = Tape(d + 0.8)
    x.put(0, rush(d, 350, 4500, lambda u: 0.15 + 0.85 * u ** 1.8, 9), 0.4, 0, 0.25)
    x.put(0, glide(45, 180, d, lambda u: 0.3 + 0.7 * u, 1.5), 0.3, 0, 0.1)
    at, k = 0.2, 0
    while at < d - 0.05:
        x.put(at, star(62 + (0, 7, 10, 14, 19, 22, 26, 31)[min(7, int(at / d * 8))], 0.7), 0.07 + 0.05 * at / d, 0.7 * np.sin(k * 2), 0.5)
        at, k = at + 0.2 - 0.11 * at / d, k + 1
    x.put(d - 0.05, rush(0.7, 5000, 700, lambda u: (1 - u) ** 2, 10), 0.35, 0, 0.35)
    return fade(x.master(1.8, 0.7, 6000, 1.4), 0.4)


def rebirth_rebuild():
    """The body: cubes click on, more and more of them, up the scale, and the last one shuts it with a knock."""
    d = CUES["whole"] - CUES["rebuild"]
    x = Tape(d + 0.9)
    rng, scale = np.random.default_rng(6), (62, 64, 66, 69, 71, 74, 76, 78, 81, 83, 86)  # D major, like the music by then
    n = int(d * 26)
    for k in range(n):
        u = (k / n) ** 0.72
        note = scale[min(len(scale) - 1, int(u * 9) + int(rng.integers(0, 3)))]
        x.put(u * d * 0.97, block(hz(note), k), 0.25 + 0.2 * u, rng.uniform(-0.7, 0.7), 0.12)
    x.put(0, rush(d, 600, 3000, lambda u: u ** 1.5 * 0.7, 11), 0.18, 0, 0.2)
    x.put(d, thump(52, 200, 0.5, 0.7, 14), 0.9, 0, 0.15)
    x.play("marimba", d, (62, 69, 74), 0.3, 0.9, 0.35, 0, 0.25)
    return fade(x.master(0.9, 0.6, 6000, 1.6), 0.3)


def rebirth_apart():
    """The body comes apart: a knock, then its cubes fly off, up and away."""
    x, rng, scale = Tape(1.5), np.random.default_rng(8), (57, 60, 62, 65, 69, 72, 74, 77, 81, 84)
    x.put(0, thump(60, 210, 0.3, 0.6, 15), 0.5, 0, 0.15)
    for k in range(20):
        u = (k / 20) ** 1.5
        x.put(0.02 + u * 0.7, block(hz(scale[min(9, int(u * 8) + int(rng.integers(0, 3)))]), 60 + k), 0.4 * (1 - 0.75 * u), rng.uniform(-0.9, 0.9), 0.2 + 0.4 * u)
    x.put(0, rush(0.9, 500, 3500, lambda u: np.sin(np.pi * u) ** 1.2, 16), 0.25, 0, 0.4)
    return fade(x.master(1.4, 0.8, 5000, 1.4), 0.4)


def rebirth_shut():
    """The pad slams shut, the two halves a hair apart, and the catch drops in."""
    x = Tape(1.7)
    x.put(0, thump(36, 150, 1.0, 0.8, 17), 0.9, -0.2, 0.25)
    x.put(0.035, thump(42, 160, 0.7, 0.8, 18), 0.6, 0.2, 0.25)
    for k, f in enumerate((298, 415, 667)):
        x.put(0, star(69 + 12 * np.log2(f / 440), 0.9), 0.1, 0.3 * (k - 1), 0.4)
    x.put(0, rush(0.5, 1800, 300, lambda u: (1 - u) ** 2, 19), 0.5, 0, 0.3)
    x.put(0.42, block(330, 90), 0.6, 0, 0.2)
    x.put(0.5, block(250, 91), 0.65, 0, 0.2)
    return fade(x.master(1.3, 0.7, 4000, 1.7), 0.4)


# in the tree
def star_run():
    """One step of the light on its way up the branch; the game raises the pitch each time."""
    x = Tape(0.7)
    x.play("marimba", 0, 74, 0.2, 0.7, 0.4, 0, 0.2)
    x.put(0, star(86, 0.6), 0.25, 0, 0.5)
    return fade(x.master(0.8, 0.6, 6000), 0.2)


def star_gather():
    """Voxels rush together: everything runs into one point, and stops there."""
    x = Tape(GATHER + 0.12)
    x.put(0, rush(GATHER + 0.05, 400, 5500, lambda u: u ** 2.4, 22), 0.5, 0, 0.15)
    x.put(0, glide(90, 420, GATHER + 0.03, lambda u: u ** 1.5, 1.6), 0.25, 0, 0.1)
    for k in range(14):
        u = 1 - (1 - k / 14) ** 1.8
        x.put(u * GATHER, block(500 + 60 * k, 100 + k), 0.12 + 0.2 * u, 0.9 * (1 - u) * (-1) ** k, 0.1)
    return fade(x.master(0.4, 0.4, 6000, 1.3), 0.04)


def star_wake():
    """The next upgrade lights up. Raised a little for each one."""
    x = Tape(1.4)
    x.play("celesta", 0, 81, 0.3, 0.7, 0.35, -0.2, 0.4)
    x.play("celesta", 0.07, 88, 0.3, 0.7, 0.35, 0.2, 0.4)
    x.put(0, block(700, 120), 0.2, 0, 0.1)
    return fade(x.master(1.2, 0.7, 7000), 0.4)


def fade(x, seconds):
    n = int(seconds * SR)
    x[-n:] *= (np.linspace(1, 0, n) ** 2)[:, None]
    return x


MUSIC = {"deep_shelf": (deep_shelf, -20.0), "ascension": (ascension, -15.0)}  # and how loud, in LUFS
SOUNDS = {
    **{f"star_buy_{n}": (lambda n=n: star_buy(n)) for n in (1, 2, 3)},
    **{f.__name__: f for f in (star_run, star_gather, star_wake, rebirth_apart, rebirth_open, rebirth_dive, rebirth_title, rebirth_arrive, rebirth_hatch, rebirth_rise, rebirth_rebuild, rebirth_shut)},
}


def ffmpeg(*args, data):
    return subprocess.run(["ffmpeg", "-hide_banner", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", *args], input=data.astype("<f4").tobytes(), capture_output=True, check=True).stderr.decode()


def make(name):
    if name in MUSIC:
        play, loud = MUSIC[name]
        x = play()
        x *= 10 ** ((loud - float(re.findall(r"I:\s+(-?[\d.]+) LUFS", ffmpeg("-af", "ebur128", "-f", "null", "-", data=x))[-1])) / 20)
        path = os.path.join(ART, "music", name + ".ogg")
    else:  # as loud at its loudest moment as the other effects
        x = SOUNDS[name]()
        n = int(SR * 0.05)
        power = np.convolve((x ** 2).mean(1), np.ones(n) / n, "valid").max() ** 0.5
        x *= 0.26 / power
        path = os.path.join(ART, "sounds", name + "_C.ogg")
    peak = np.abs(x).max()
    x *= min(1, 0.84 / peak)
    ffmpeg("-c:a", "libvorbis", "-q:a", "3", "-fflags", "+bitexact", "-flags:a", "+bitexact", path, data=x)
    return f"{name}: {len(x) / SR:.2f} s, peak {20 * np.log10(np.abs(x).max()):.1f} dB (was {20 * np.log10(peak):.1f}), largest step {np.abs(np.diff(x, axis=0)).max():.2f}, {os.path.getsize(path) / 1e6:.2f} MB"


if __name__ == "__main__":
    with ProcessPoolExecutor() as pool:
        for line in pool.map(make, sys.argv[1:] or [*MUSIC, *SOUNDS]):
            print(line, flush=True)
