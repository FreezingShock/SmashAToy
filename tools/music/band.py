"""The players. Given a song's chords and tunes they decide who plays what and when, then record it.

Time is counted in beats, four to a bar. Everything random comes from the song's name, so a song is the
same every time it is made.
"""
import re, zlib
import numpy as np
from scipy.signal import fftconvolve
from synth import SR, PITCHED, band, drum, secs

NOTES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
# notes above the root: the four the piano plays, and the scale a solo may use
CHORDS = {
    "maj9": ((4, 7, 11, 14), (0, 2, 4, 7, 9, 11)),
    "69": ((4, 7, 9, 14), (0, 2, 4, 7, 9)),
    "m9": ((3, 7, 10, 14), (0, 2, 3, 5, 7, 9, 10)),
    "m6": ((3, 7, 9, 14), (0, 2, 3, 5, 7, 9, 11)),
    "13": ((4, 10, 14, 21), (0, 2, 4, 7, 9, 10)),
    "sus13": ((5, 10, 14, 21), (0, 2, 5, 7, 9, 10)),
    "7b9": ((4, 7, 10, 13), (0, 1, 4, 7, 8, 10)),
    "7alt": ((4, 10, 15, 20), (0, 1, 3, 4, 6, 8, 10)),
    "m7b5": ((3, 6, 10, 12), (0, 3, 5, 6, 8, 10)),
    "dim7": ((0, 3, 6, 9), (0, 2, 3, 5, 6, 8, 9, 11)),
}


def pitch(name):
    letter, sign, octave = re.fullmatch(r"([A-G])([#b]?)(\d)", name).groups()
    return NOTES[letter] + {"#": 1, "b": -1, "": 0}[sign] + 12 * (int(octave) + 1)


class Chord:
    def __init__(self, name):
        letter, sign, kind = re.fullmatch(r"([A-G])([#b]?)(.+)", name).groups()
        self.name = name
        self.root = (NOTES[letter] + {"#": 1, "b": -1, "": 0}[sign]) % 12
        self.tones, self.scale = CHORDS[kind]
        self.scale = {(self.root + s) % 12 for s in self.scale}
        self.chord = {(self.root + s) % 12 for s in self.tones}

    def voicing(self, before):
        """The four notes close together, wherever the hand has to move least."""
        classes = sorted((self.root + s) % 12 for s in self.tones)
        best = None
        for turn in range(4):
            order = classes[turn:] + classes[:turn]
            for low in range(50, 62):
                if low % 12 != order[0]:
                    continue
                notes = [low]
                for c in order[1:]:
                    notes.append(notes[-1] + (c - notes[-1]) % 12)
                cost = sum(abs(a - b) for a, b in zip(notes, before)) + 3 * max(0, notes[-1] - 72)
                cost += 6 * (notes[1] - notes[0] == 1) + 4 * (notes[3] - notes[2] == 1)  # no rub at the bottom or top
                if best is None or cost < best[0]:
                    best = (cost, notes)
        return best[1]


def chart(text):
    """"Dm9 | G13 Cmaj9" to one list of (beat in the bar, Chord) for each bar."""
    bars = []
    for bar in text.split("|"):
        names = bar.split()
        bars.append([(i * 4 / len(names), Chord(n)) for i, n in enumerate(names)])
    return bars


def tune(text):
    """"E5/3 -/1 D5/4 | ..." (lengths in eighths) to (beat, note, beats) from the start of the tune."""
    out = []
    for i, bar in enumerate(text.split("|")):
        at = 0
        for word in bar.split():
            name, length = word.split("/")
            if name != "-":
                out.append((i * 4 + at / 2, pitch(name), int(length) / 2))
            at += int(length)
        assert at == 8, f"bar {i + 1} is {at} eighths long: {bar}"
    return out


# how each feel is played: (beat, loudness) for drums, (beat, beats held, loudness) for the piano
COMPS = {
    "hop": [[(0, 2.4, 0.8), (2.5, 1.2, 0.6)], [(0, 1.4, 0.8), (1.5, 2.2, 0.65)], [(0.5, 3, 0.7)], [(0, 3.6, 0.75)]],
    "swing": [[(0, 1.3, 0.7), (1.5, 0.4, 0.6)], [(1.5, 0.5, 0.7), (3.5, 0.4, 0.55)], [(0, 0.5, 0.65), (2.5, 1.2, 0.7)], [(1, 0.4, 0.55), (2.5, 0.5, 0.65)]],
    "ballad": [[(0, 3.7, 0.7)], [(0, 1.9, 0.7), (2, 1.8, 0.5)], [(0, 2.9, 0.7), (3, 0.9, 0.45)]],
    "bossa": [[(0, 0.9, 0.7), (1.5, 0.9, 0.6), (3, 0.8, 0.6)], [(0.5, 0.9, 0.65), (2, 0.9, 0.65), (3.5, 0.4, 0.5)], [(0, 1.4, 0.7), (1.5, 1.4, 0.6)]],
}
# rhythms a solo is made of: two bars each, as (beat, beats held)
LICKS = [
    [(0.5, 0.5), (1, 0.5), (1.5, 1), (3, 0.5), (3.5, 1.5), (5.5, 0.5), (6, 1.5)],
    [(0, 1.5), (1.5, 0.5), (2, 1), (3.5, 0.5), (4, 2.5)],
    [(1, 0.5), (1.5, 0.5), (2, 0.5), (2.5, 0.5), (3, 0.5), (3.5, 2)],
    [(0, 0.5), (0.5, 1), (2, 0.5), (2.5, 1), (4, 0.5), (4.5, 0.5), (5, 2)],
    [(1.5, 0.5), (2, 1.5), (3.5, 0.5), (4, 1), (5, 0.5), (5.5, 1.5)],
    [(0.5, 1), (1.5, 0.5), (2, 0.5), (2.5, 1.5), (4.5, 0.5), (5, 0.5), (5.5, 0.5), (6, 1.5)],
]
# loudness, place left (-1) to right (1), and how much of the room each has
MIX = {
    "keys": (0.12, -0.12, 0.22), "pad": (0.09, 0, 0.4), "bass": (0.34, 0, 0.03), "vibes": (0.2, 0.25, 0.4),
    "horn": (0.165, 0.08, 0.38), "glass": (0.19, 0.1, 0.42), "chip": (0.14, -0.35, 0.5), "drums": (0.6, 0, 0.12),
}


class Band:
    def __init__(self, song):
        self.song = song
        self.rng = np.random.default_rng(zlib.crc32(song["id"].encode()))
        self.events = []  # (instrument, beat, midi or drum, beats held, loudness)
        self.bars = []  # the chords of the whole song, bar by bar
        self.hand = [53, 57, 60, 64]
        self.low = 38
        self.write()

    def seconds(self, beat):
        """Where a beat falls; the "and" of a beat comes late when the song swings."""
        whole, part = np.floor(beat), beat % 1
        swing = self.song["swing"]
        part = part / 0.5 * swing if part <= 0.5 else swing + (part - 0.5) / 0.5 * (1 - swing)
        return (whole + part) * 60 / self.song["bpm"]

    # arranging ------------------------------------------------------------------------
    def write(self):
        song, at = self.song, 0
        parts = {name: (chart(c), tune(m)) for name, (c, m) in song["parts"].items()}
        for i, section in enumerate(song["form"]):
            bars, melody = parts[section["part"]]
            bars = bars[:section.get("bars", len(bars))]
            after = song["form"][i + 1] if i + 1 < len(song["form"]) else None
            following = parts[after["part"]][0][0][0][1] if after else bars[-1][-1][1]
            self.section(section, bars, [n for n in melody if n[0] < len(bars) * 4], at, following)
            self.bars += bars
            at += len(bars) * 4
        self.ending(at, Chord(song["last"]))
        self.beats = at + 8

    def section(self, s, bars, melody, at, following):
        rng, full = self.rng, s.get("level", 1)
        for i, bar in enumerate(bars):
            start = at + i * 4
            last = i == len(bars) - 1
            feel = COMPS[self.song["feel"]]
            pattern = feel[rng.integers(len(feel))]
            for j, (beat, chord) in enumerate(bar):
                end = bar[j + 1][0] if j + 1 < len(bar) else 4
                self.hand = chord.voicing(self.hand)
                if s.get("keys", True):
                    self.comp(chord, pattern, start, beat, end, full)
                if s.get("pad"):
                    for note in self.hand[:3]:
                        self.events.append(("pad", start + beat, note, end - beat, s["pad"]))
                if s.get("chip"):
                    self.sparkle(start + beat, end - beat, i, s["chip"])
                if s.get("bass", True):
                    after = bar[j + 1][1] if j + 1 < len(bar) else (following if last else bars[i + 1][0][1])
                    self.walk(chord, after, start + beat, end - beat, s.get("bass", True), full)
            if s.get("drums", True):
                self.beat(start, i, last, s.get("drums", True))
        if s.get("lead"):
            soloing = s.get("solo")
            if soloing:
                melody = self.solo(bars, soloing)
            for beat, note, held in melody:
                stress = 1 if beat % 2 == 0 else 0.86
                self.events.append((s["lead"], at + beat, note, held * 0.94, 0.85 * stress * full))
                if s.get("double"):  # a second voice underneath, on the long notes
                    chord = next(c for b, c in reversed(bars[int(beat // 4)]) if b <= beat % 4)
                    if held >= 1.5:
                        under = next(n for n in range(note - 3, note - 13, -1) if n % 12 in chord.chord)
                        self.events.append((s["double"], at + beat, under, held * 0.94, 0.45 * full))

    def comp(self, chord, pattern, start, beat, end, full):
        placed = [(b, h, v) for b, h, v in pattern if beat <= b < end] or [(beat, end - beat, 0.65)]
        for b, held, vel in placed:
            held = min(held, end - b)
            for k, note in enumerate(self.hand):
                # the hand rolls very slightly from the bottom up
                self.events.append(("keys", start + b + k * 0.012, note, held, vel * full * (0.9 + 0.2 * self.rng.random())))

    def sparkle(self, start, length, bar, vel):
        """High beeps climbing through the chord, with gaps, as from a machine across the room."""
        shape = [(0, 0), (0.5, 1), (1, 2), (1.5, 3), (2.5, 2), (3, 1)] if bar % 2 == 0 else [(0.5, 3), (1.5, 2), (2, 1)]
        for beat, k in shape:
            if beat < length:
                self.events.append(("chip", start + beat, self.hand[k] + 12, 0.25, vel * (0.75 + 0.25 * self.rng.random())))

    def near(self, pitch_class, to):
        note = min((n for n in range(29, 51) if n % 12 == pitch_class), key=lambda n: abs(n - to))
        return note

    def walk(self, chord, after, start, length, kind, full):
        root = self.near(chord.root, self.low)
        fifth = self.near((chord.root + (6 if 6 + chord.root in chord.scale and (chord.root + 7) % 12 not in chord.scale else 7)) % 12, root + 4)
        target = self.near(after.root, root)
        feel = self.song["feel"] if kind is True else kind
        if feel == "swing" and length >= 2:
            step = 1 if target >= root else -1
            line = [root]
            tones = sorted(chord.scale)
            while len(line) < int(length) - 1:  # chord and scale steps on the way there
                wish = line[-1] + step * int(self.rng.integers(2, 5))
                wish = int(np.clip(wish, 30, 49))
                choices = [n for n in range(29, 51) if n % 12 in tones and n != line[-1]]
                line.append(min(choices, key=lambda n: abs(n - wish)))
            side = -1 if line[-1] < target else 1
            line.append(target + side if target + side != line[-1] else target - side)  # a half step from the next root
            notes = [(i, n, 0.92, 0.85 if i % 2 == 0 else 0.78) for i, n in enumerate(line)]
        elif feel == "bossa":
            notes = [(0, root, 1.4, 0.9), (1.5, fifth, 0.45, 0.65), (2, fifth, 1.4, 0.8), (3.5, root, 0.45, 0.6)]
        elif feel == "hop":
            notes = [(0, root, 1.4, 0.95), (1.5, root, 0.4, 0.55), (2.5, fifth, 1, 0.75)]
            notes.append((3.5, target + (1 if self.rng.random() < 0.5 else -1), 0.45, 0.6))
        else:  # ballad, or held under a quiet part
            notes = [(0, root, 1.9, 0.85), (2, fifth, 1.8, 0.65)] if kind != "long" else [(0, root, length * 0.95, 0.75)]
        for beat, note, held, vel in notes:
            if beat < length:
                self.events.append(("bass", start + beat, int(note), min(held, length - beat), vel * (0.6 + 0.4 * full)))
        self.low = root * 0.6 + 38 * 0.4

    def beat(self, start, bar, last, level):
        level = 1 if level is True else level
        feel, r = self.song["feel"], self.rng
        def hit(kind, beat, vel):
            self.events.append(("drums", start + beat, kind, 0, vel * level * (0.88 + 0.24 * r.random())))
        if feel == "hop":
            for b in (0, 2.5) if bar % 2 == 0 else (0, 1.5, 2.5):
                hit("kick", b, 0.65 if b == 0 else 0.45)
            hit("snare", 1, 0.5), hit("snare", 3, 0.52)
            for b in np.arange(0, 4, 0.5):
                hit("hat", b, 0.17 if b % 1 == 0 else 0.1)
            if r.random() < 0.4:
                hit("snare", 3.5, 0.13)
        elif feel == "swing":
            for b, v in ((0, 0.3), (1, 0.4), (1.5, 0.2), (2, 0.3), (3, 0.4), (3.5, 0.2)):
                hit("ride", b, v)
            hit("foot", 1, 0.34), hit("foot", 3, 0.34)
            for b in range(4):
                hit("kick", b, 0.2)
            for b in (1.5, 2.5, 3.5):
                if r.random() < 0.28:
                    hit("brush", b, 0.3)
        elif feel == "ballad":
            for b in range(4):
                hit("swirl", b, 0.2)
            hit("brush", 1, 0.32), hit("brush", 3, 0.34), hit("kick", 0, 0.4)
            hit("foot", 1, 0.14), hit("foot", 3, 0.14)
            if r.random() < 0.5:
                hit("brush", 3.5, 0.16)
        elif feel == "bossa":
            for b in np.arange(0, 4, 0.5):
                hit("shaker", b, 0.26 if b % 1 == 0 else 0.15)
            for b in (0, 1.5, 2, 3.5):
                hit("kick", b, 0.5 if b in (0, 2) else 0.28)
            for b in (0, 1.5, 3) if bar % 2 == 0 else (1, 2.5):
                hit("rim", b, 0.33)
        if last:  # a small fill into the next part
            for b, v in ((2.5, 0.2), (3, 0.26), (3.5, 0.33)):
                hit("brush" if feel != "hop" else "snare", b, v)

    def solo(self, bars, where):
        """Phrases of two bars. A rhythm comes back before a new one starts, so it sounds meant."""
        rng, (low, high) = self.rng, where
        out, note, lick = [], (low + high) // 2, None
        for i in range(0, len(bars), 2):
            if i % 4 == 0 or lick is None:
                lick = LICKS[rng.integers(len(LICKS))]
                rise = 1 if note < (low + high) / 2 else -1
            else:
                rise = -rise  # the answer goes the other way
            for j, (beat, held) in enumerate(lick):
                bar = i + int(beat // 4)
                if bar >= len(bars):
                    break
                chord = next(c for b, c in reversed(bars[bar]) if b <= beat % 4)
                final = j == len(lick) - 1
                strong = beat % 1 == 0 or held >= 1 or final
                allowed = chord.chord if strong else chord.scale
                turn = rise if j < len(lick) * 0.6 else -rise
                wish = note + turn * (int(rng.integers(1, 4)) if rng.random() < 0.8 else 5)
                if not low <= wish <= high:
                    wish = note - turn * 3
                choices = [n for n in range(low, high + 1) if n % 12 in allowed and n != note]
                note = min(choices, key=lambda n: (abs(n - wish), n))
                out.append((i * 4 + beat, note, held))
        return out

    def ending(self, at, chord):
        """The last chord, left to ring until it is gone."""
        self.hand = chord.voicing(self.hand)
        self.events.append(("bass", at, self.near(chord.root, self.low), 5, 0.8))
        for k, note in enumerate(self.hand):
            self.events.append(("keys", at + k * 0.14, note, 6, 0.62))
            self.events.append(("pad", at, note, 4, 0.7))
            self.events.append(("vibes", at + 1 + k * 0.5, note + 12, 1.5, 0.34))
        self.events.append(("drums", at, "ride", 0, 0.2))

    # recording ------------------------------------------------------------------------
    def record(self):
        song, rng = self.song, np.random.default_rng(1)
        length = int((self.seconds(self.beats) + 3) * SR)
        buses = {name: np.zeros((length, 2)) for name in MIX}
        taps = {}
        for name, beat, what, held, vel in self.events:
            start = self.seconds(beat) + rng.normal(0, 0.004)
            if name in ("horn", "glass", "vibes"):
                start += 0.012  # the lead leans back
            if name == "drums":
                taps[what] = taps.get(what, 0) + 1
                sound = drum(what, taps[what] % 4) * vel
            else:
                hold = max(0.08, self.seconds(beat + held) - self.seconds(beat))
                sound = PITCHED[name](what, hold, min(1, vel))
            i = max(0, int(start * SR))
            sound = sound[:length - i]
            buses[name][i:i + len(sound)] += sound
        buses["chip"] = self.echo(buses["chip"])
        buses["glass"] = buses["glass"] + 0.35 * (self.echo(buses["glass"]) - buses["glass"])
        dry, wet = np.zeros((length, 2)), np.zeros((length, 2))
        for name, x in buses.items():
            gain, side, send = MIX[name]
            gain *= song.get("mix", {}).get(name, 1)
            x = x * gain * np.array([np.sqrt(1 - side), np.sqrt(1 + side)])
            dry += x
            wet += x * send
        out = dry + self.club(wet)
        middle = out.mean(1, keepdims=True)
        out = band(middle + 0.7 * (out - middle), 32, 12500)  # not too wide, so a phone's one speaker loses nothing
        rms = np.sqrt(np.mean(out ** 2))
        return np.tanh(out / rms * 0.16)  # rounds off the few loudest moments

    def echo(self, x):
        """Repeats that swap sides, a dotted eighth apart, duller each time."""
        out, tap = x.copy(), x
        step = int(0.75 * 60 / self.song["bpm"] * SR)
        for _ in range(4):
            tap = band(np.concatenate([np.zeros((step, 2)), tap[:-step, ::-1]]), None, 2600, 1) * 0.45
            out += tap
        return out

    def club(self, x):
        """A small dark room with soft walls."""
        t, rng = secs(1.7), np.random.default_rng(7)
        tail = rng.standard_normal((len(t), 2)) * (np.exp(-t * 4.2) * np.clip(t / 0.012, 0, 1))[:, None]
        tail = band(tail, 220, 4200)
        tail /= np.sqrt(np.sum(tail ** 2, axis=0))
        return np.stack([fftconvolve(x[:, s], tail[:, s])[:len(x)] for s in (0, 1)], 1)
