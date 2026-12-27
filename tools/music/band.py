"""The players. Given a song's chords and tunes they decide who plays what and when, then record it.

Time is counted in beats, four to a bar or three in a waltz. Everything random comes from the song's name, so a song is the
same every time it is made.
"""
import re, zlib
import numpy as np
from scipy.signal import fftconvolve
from synth import SR, PITCHED, band, drum, secs

NOTES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
# notes above the root: the four the piano plays, and the scale a solo may use
CHORDS = {
    "maj7": ((0, 4, 7, 11), (0, 2, 4, 7, 9, 11)),
    "6": ((0, 4, 7, 9), (0, 2, 4, 7, 9, 11)),
    "m7": ((0, 3, 7, 10), (0, 2, 3, 5, 7, 9, 10)),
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
    def __init__(self, name, up=0):
        letter, sign, kind = re.fullmatch(r"([A-G])([#b]?)(.+)", name).groups()
        self.name = name
        self.root = (NOTES[letter] + {"#": 1, "b": -1, "": 0}[sign] + up) % 12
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


def chart(text, up=0):
    """"Dm9 | G13 Cmaj9" to one list of (beat in the bar, Chord) for each bar."""
    bars = []
    for bar in text.split("|"):
        names = bar.split()
        bars.append([(i * 4 / len(names), Chord(n, up)) for i, n in enumerate(names)])
    return bars


def tune(text, meter=4):
    """"E5/3 -/1 D5/4 | ..." (lengths in eighths) to (beat, note, beats) from the start of the tune."""
    out = []
    for i, bar in enumerate(text.split("|")):
        at = 0
        for word in bar.split():
            name, length = word.split("/")
            if name != "-":
                out.append((i * meter + at / 2, pitch(name), int(length) / 2))
            at += int(length)
        assert at == meter * 2, f"bar {i + 1} is {at} eighths long: {bar}"
    return out


# how each feel is played: the chords as (beat, beats held, loudness)
COMPS = {
    "hop": [[(0, 2.4, 0.8), (2.5, 1.2, 0.6)], [(0, 1.4, 0.8), (1.5, 2.2, 0.65)], [(0.5, 3, 0.7)], [(0, 3.6, 0.75)]],
    "ballad": [[(0, 3.7, 0.7)], [(0, 1.9, 0.7), (2, 1.8, 0.5)], [(0, 2.9, 0.7), (3, 0.9, 0.45)]],
    "bounce": [[(0, 0.6, 0.8), (1.5, 0.4, 0.7), (2.5, 0.9, 0.7)], [(0, 0.6, 0.8), (1.5, 0.4, 0.7), (3, 0.3, 0.6), (3.5, 0.4, 0.7)]],
    "pluck": [[(0, 3.6, 0.6)]],
    "dusty": [[(0, 3.8, 0.7)]],  # only for its length: the guitar picks (see `pick`)
    "waltz": [[(1, 0.7, 0.5), (2, 0.7, 0.42)], [(1, 1.6, 0.5)], [(0.5, 0.4, 0.4), (1, 0.7, 0.5), (2, 0.7, 0.4)]],
    "shuffle": [[(1.5, 0.25, 0.8), (3.5, 0.25, 0.65)], [(0, 0.3, 0.7), (1.5, 0.9, 0.7)], [(2.5, 0.25, 0.75), (3.5, 0.25, 0.7)], [(0, 3.4, 0.5)]],
    "skip": [[(b + 0.5, 0.22, 0.75) for b in range(4)], [(0.5, 0.22, 0.75), (1.5, 0.22, 0.7), (2.5, 0.22, 0.75), (3, 0.22, 0.6), (3.5, 0.22, 0.7)]],
    "latin": [[(0, 0.2, 0.8), (0.5, 0.2, 0.45), (1.5, 0.2, 0.7), (2.5, 0.2, 0.75), (3, 0.2, 0.45)], [(0.5, 0.2, 0.7), (1, 0.2, 0.45), (2, 0.2, 0.75), (3, 0.2, 0.7), (3.5, 0.2, 0.45)]],
}
# rhythms a solo is made of, as (beat, beats held), two bars each
LICKS = {
    "easy": [
        [(0.5, 0.5), (1, 0.5), (1.5, 1), (3, 0.5), (3.5, 1.5), (5.5, 0.5), (6, 1.5)],
        [(0, 1.5), (1.5, 0.5), (2, 1), (3.5, 0.5), (4, 2.5)],
        [(1.5, 0.5), (2, 1.5), (3.5, 0.5), (4, 1), (5, 0.5), (5.5, 1.5)]],
    "sparse": [[(1, 1), (2, 2.5)], [(0.5, 0.5), (1, 2.5), (5, 1), (6, 1.5)], [(2, 0.5), (2.5, 0.5), (3, 3)]],
    "busy": [
        [(i / 2, 0.5) for i in range(1, 9)] + [(4.5, 1.5)],
        [(0, 0.5), (0.5, 0.5), (1, 0.5), (2, 0.5), (2.5, 0.5), (3, 0.5), (4, 0.5), (4.5, 0.5), (5, 0.5), (5.5, 1.5)],
        [(0.5, 0.5), (1.5, 0.5), (2.5, 0.5), (3.5, 1.5), (5, 0.5), (5.5, 0.5), (6, 0.5), (6.5, 1)]],
    "riff": [[(0, 0.4), (0.5, 0.4), (1.5, 0.4), (3.5, 0.9), (5.5, 0.4), (6, 0.9)], [(1.5, 0.4), (2, 0.4), (2.5, 0.9), (5.5, 0.4), (6, 0.4), (6.5, 0.9)], [(0, 2.5), (3, 0.4), (3.5, 0.4), (4, 2.5)]],
    "waltz": [[(0, 1), (1, 0.5), (1.5, 0.5), (2, 1), (3, 2.5)], [(0.5, 0.5), (1, 0.5), (1.5, 0.5), (2, 0.5), (2.5, 0.5), (3, 1.5), (4.5, 1)], [(0, 2), (2, 1), (3, 1), (4, 1.5)]],
}
# loudness, place left (-1) to right (1), and how much of the room each has
MIX = {
    "keys": (0.12, -0.12, 0.22), "pad": (0.09, 0, 0.4), "bass": (0.34, 0, 0.03), "vibes": (0.24, 0.2, 0.4),
    "horn": (0.165, 0.08, 0.38), "glass": (0.19, 0.1, 0.42), "chip": (0.14, -0.35, 0.5), "drums": (0.6, 0, 0.12),
    "piano": (0.14, -0.15, 0.35), "reed": (0.165, 0.1, 0.45), "guitar": (0.21, -0.1, 0.25), "whistle": (0.12, 0.2, 0.5),
    "flute": (0.17, 0.12, 0.45), "celesta": (0.13, -0.25, 0.45), "organ": (0.13, -0.05, 0.15), "marimba": (0.3, 0.2, 0.2), "poly": (0.095, -0.1, 0.25),
    "square": (0.17, 0.1, 0.35), "synbass": (0.3, 0, 0.04), "mute": (0.15, -0.3, 0.2),
}
# one hand alone is lost under a whole chord, so these play their tunes this much louder
SOLO = {"piano": 2.4, "keys": 2.1, "celesta": 1.8, "organ": 1.9, "chip": 2, "guitar": 1.15}


class Band:
    def __init__(self, song):
        self.song = song
        self.meter = song.get("meter", 4)
        self.rng = np.random.default_rng(zlib.crc32(song["id"].encode()))
        self.events = []  # (instrument, beat, midi or drum, beats held, loudness)
        self.tune = []  # the notes of tunes and solos only, which make.py checks against the chords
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
        form = song["form"]
        def part_of(s): return chart(song["parts"][s["part"]][0], s.get("up", 0))
        for i, s in enumerate(form):
            start = s.get("start", 0)
            bars = part_of(s)[start:start + s.get("bars", 99)]
            melody = [(b - start * self.meter, n + s.get("up", 0), h) for b, n, h in tune(song["parts"][s["part"]][1], self.meter)]
            after = part_of(form[i + 1])[form[i + 1].get("start", 0)][0][1] if i + 1 < len(form) else Chord(song["last"])
            self.section(s, bars, [n for n in melody if 0 <= n[0] < len(bars) * self.meter], at, after)
            self.bars += bars
            at += len(bars) * self.meter
        self.ending(at, Chord(song["last"]))
        self.beats = at + 8

    def add(self, *event): self.events.append(event)

    def section(self, s, bars, melody, at, following):
        full, meter = s.get("level", 1), self.meter
        feel = COMPS[self.song["feel"]]
        comp = s.get("comp", self.song["comp"])
        for i, bar in enumerate(bars):
            start, last = at + i * meter, i == len(bars) - 1
            pattern = feel[self.rng.integers(len(feel))]
            for j, (beat, chord) in enumerate(bar):
                beat = beat * meter / 4
                end = bar[j + 1][0] * meter / 4 if j + 1 < len(bar) else meter
                self.hand = chord.voicing(self.hand)
                if comp and s.get("pick", self.song.get("pick")):
                    self.pick(comp, start + beat, end - beat, i, full)
                elif comp:
                    self.comp(comp, pattern, start, beat, end, full)
                if s.get("pad"):
                    for note in self.hand[:3]:
                        self.add("pad", start + beat, note, end - beat, s["pad"])
                if s.get("chip"):
                    self.sparkle(start + beat, end - beat, i, s["chip"])
                if s.get("bass", True):
                    after = bar[j + 1][1] if j + 1 < len(bar) else (following if last else bars[i + 1][0][1])
                    self.walk(chord, after, start + beat, end - beat, s.get("bass", True), full)
            if s.get("drums", True):
                self.beat(start, i, last, s.get("drums", True))
        leads = s.get("lead")
        if not leads:
            return
        leads = [leads] if isinstance(leads, str) else leads  # several take turns, two bars each
        if s.get("solo"):
            melody = self.solo(bars, s["solo"], s.get("licks", self.song["licks"]))
        for beat, note, held in melody:
            lead = leads[int(beat // (2 * meter)) % len(leads)]
            note += s.get("octave", 0) * 12
            event = (lead, at + beat, note, held * 0.94, (0.85 if beat % 2 == 0 else 0.73) * full * SOLO.get(lead, 1))
            self.add(*event)
            self.tune.append(event)
            if s.get("double") and held >= 1.5:  # a second voice underneath, on the long notes
                chord = self.chord_at(bars, beat)
                under = next(n for n in range(note - 3, note - 13, -1) if n % 12 in chord.chord)
                self.add(s["double"], at + beat, under, held * 0.94, 0.45 * full)

    def chord_at(self, bars, beat):
        return next(c for b, c in reversed(bars[int(beat // self.meter)]) if b * self.meter / 4 <= beat % self.meter)

    def comp(self, name, pattern, start, beat, end, full):
        placed = [(b, h, v) for b, h, v in pattern if beat <= b < end] or [(beat, end - beat, 0.65)]
        notes = self.hand if name != "mute" else self.hand[1:]
        for b, held, vel in placed:
            for k, note in enumerate(notes):
                # the hand rolls very slightly from the bottom up
                self.add(name, start + b + k * 0.012, note, min(held, end - b), vel * full * (0.9 + 0.2 * self.rng.random()))

    def pick(self, name, start, length, bar, full):
        """The chord one note at a time, in eighths."""
        up = 12 if name == "celesta" else 0
        shapes = ((0, 2, 1, 3, 2, 1), (0, 1, 2, 3, 2, 1)) if self.meter == 3 else ((0, 2, 3, 1, 2, 3, 1, 2), (0, 2, 1, 3, 2, 1, 3, 1))
        shape = shapes[bar % 2]
        for i in range(int(length * 2)):
            if i and self.rng.random() < 0.14:
                continue
            self.add(name, start + i / 2, self.hand[shape[i % len(shape)]] + up, 0.9, full * (0.62 if i == 0 else 0.42) * (0.85 + 0.3 * self.rng.random()))

    def sparkle(self, start, length, bar, vel):
        """High beeps climbing through the chord, with gaps, as from a machine across the room."""
        shape = [(0, 0), (0.5, 1), (1, 2), (1.5, 3), (2.5, 2), (3, 1)] if bar % 2 == 0 else [(0.5, 3), (1.5, 2), (2, 1)]
        for beat, k in shape:
            if beat < length:
                self.add("chip", start + beat, self.hand[k] + 12, 0.25, vel * (0.75 + 0.25 * self.rng.random()))

    def near(self, pitch_class, to):
        return min((n for n in range(29, 51) if n % 12 == pitch_class % 12), key=lambda n: abs(n - to))

    def walk(self, chord, after, start, length, kind, full):
        root = self.near(chord.root, self.low)
        flat = (chord.root + 7) % 12 not in chord.scale and (chord.root + 6) % 12 in chord.scale
        fifth = self.near(chord.root + (6 if flat else 7), root + 4)
        target = self.near(after.root, root)
        feel = self.song["feel"] if kind is True else kind
        side = 1 if self.rng.random() < 0.5 else -1
        if feel == "long":
            notes = [(0, root, length * 0.95, 0.75)]
        elif feel == "shuffle" and length >= 2:  # walks: chord and scale steps on the way to the next root
            step = 1 if target >= root else -1
            line = [root]
            while len(line) < int(length) - 1:
                wish = int(np.clip(line[-1] + step * int(self.rng.integers(2, 5)), 30, 49))
                choices = [n for n in range(29, 51) if n % 12 in chord.scale and n != line[-1]]
                line.append(min(choices, key=lambda n: abs(n - wish)))
            side = -1 if line[-1] < target else 1
            line.append(target + side if target + side != line[-1] else target - side)  # a half step from the next root
            notes = [(i, n, 0.92, 0.85 if i % 2 == 0 else 0.78) for i, n in enumerate(line)]
        elif feel == "hop":
            notes = [(0, root, 1.4, 0.95), (1.5, root, 0.4, 0.55), (2.5, fifth, 1, 0.75), (3.5, target + side, 0.45, 0.6)]
        elif feel == "dusty":
            notes = [(0, root, 2.3, 0.95), (2.5, root, 1.3, 0.7)]
        elif feel == "bounce":  # hops up an octave off the beat
            notes = [(0, root, 0.7, 0.95), (1.5, root + 12, 0.35, 0.6), (2, root, 0.45, 0.8), (2.5, root + 12, 0.35, 0.6), (3.5, fifth, 0.4, 0.7)]
        elif feel == "pluck":
            notes = [(0, root, 0.9, 0.9), (1.5, root, 0.4, 0.6), (2.5, fifth, 0.4, 0.65), (3, root, 0.8, 0.7)]
        elif feel == "waltz":
            notes = [(0, root, 1.9, 0.85)] + ([(2, fifth, 0.9, 0.55)] if self.rng.random() < 0.5 else [])
        elif feel == "skip":  # two to the bar, short
            notes = [(0, root, 0.6, 0.9), (2, fifth, 0.6, 0.8), (3.5, target + side, 0.35, 0.5)]
        elif feel == "latin":  # the same riff all through, ahead of the beat
            notes = [(0, root, 0.9, 0.9), (1.5, fifth, 0.45, 0.7), (2, self.near(chord.root + 10 if (chord.root + 10) % 12 in chord.scale else chord.root + 9, fifth), 0.9, 0.7), (3, root, 0.9, 0.85)]
        else:  # ballad
            notes = [(0, root, 1.9, 0.85), (2, fifth, 1.8, 0.65)]
        for beat, note, held, vel in notes:
            if beat < length:
                self.add(self.song.get("bassist", "bass"), start + beat, int(note), min(held, length - beat), vel * (0.6 + 0.4 * full))
        self.low = root * 0.6 + 38 * 0.4

    def beat(self, start, bar, last, level):
        level = 1 if level is True else level
        feel, r = self.song["feel"], self.rng
        def hit(kind, vel, *beats):
            for b in beats:
                self.add("drums", start + b, kind, 0, vel * level * (0.88 + 0.24 * r.random()))
        if feel == "hop":  # a jazz-hop kit
            hit("kick", 0.65, 0), hit("kick", 0.45, *((2.5,) if bar % 2 == 0 else (1.5, 2.5)))
            hit("snare", 0.5, 1, 3), hit("hat", 0.17, 0, 1, 2, 3), hit("hat", 0.1, 0.5, 1.5, 2.5, 3.5)
            if last:
                hit("snare", 0.2, 2.5), hit("snare", 0.3, 3.5)
        elif feel == "bounce":  # a little drum machine
            hit("kick", 0.62, 0, 2), hit("kick", 0.4, *((1.5,) if bar % 2 == 0 else (1.5, 3.5)))
            hit("clap", 0.3, 1, 3), hit("snare", 0.25, 1, 3), hit("hat", 0.24, 0.5, 1.5, 2.5, 3.5), hit("hat", 0.1, 0, 1, 2, 3)
            if last:
                hit("rim", 0.3, 2.5, 3.5)
        elif feel == "pluck":  # soft and small
            hit("kick", 0.5, 0, 2), hit("snap", 0.24, 1, 3), hit("tick", 0.14, 0.5, 1.5, 2.5, 3.5)
        elif feel == "dusty":  # fingers and a heartbeat
            hit("kick", 0.6, 0, 2.5), hit("snap", 0.3, 1, 3), hit("shaker", 0.1, 0.5, 1.5, 2.5, 3.5)
        elif feel == "ballad":  # brushes only
            hit("swirl", 0.22, 0, 1, 2, 3), hit("brush", 0.32, 1, 3), hit("kick", 0.25, 0)
            if r.random() < 0.4:
                hit("brush", 0.15, 3.5)
        elif feel == "waltz":  # hardly there
            hit("kick", 0.3, 0), hit("tick", 0.12, 1, 2), hit("brush", 0.16, 1, 2)
            if bar % 2:
                hit("tick", 0.08, 2.5)
        elif feel == "shuffle":  # ride cymbal and a snare that answers
            hit("ride", 0.32, 0, 2), hit("ride", 0.44, 1, 3), hit("ride", 0.22, 1.5, 3.5)
            hit("foot", 0.36, 1, 3), hit("kick", 0.24, 0, 1, 2, 3)
            hit("snare", 0.2, *[b for b in (0.5, 1.5, 2.5, 3.5) if r.random() < 0.3])
            if last:
                hit("snare", 0.3, 2.5, 3, 3.5)
        elif feel == "skip":  # claps and wood blocks
            hit("kick", 0.55, 0, 2), hit("clap", 0.32, 1, 3), hit("hat", 0.18, 0.5, 1.5, 2.5, 3.5)
            hit("rim", 0.22, *((0, 0.5, 1.5) if bar % 2 == 0 else (1.5, 2.5, 3)))
        elif feel == "latin":  # hands on drums, no kit
            hit("slap", 0.4, 1), hit("conga", 0.42, 3, 3.5), hit("tumba", 0.36, *((2.5,) if bar % 2 == 0 else (0, 2.5)))
            hit("conga", 0.14, 0, 0.5, 1.5, 2), hit("shaker", 0.17, 0, 1, 2, 3), hit("shaker", 0.1, 0.5, 1.5, 2.5, 3.5)
            hit("clave", 0.2, *((0, 1.5, 3) if bar % 2 == 0 else (1, 2)))

    def solo(self, bars, where, licks):
        """Phrases of two bars. A rhythm comes back before a new one starts, so it sounds meant."""
        rng, (low, high) = self.rng, where
        out, note, lick = [], (low + high) // 2, None
        for i in range(0, len(bars), 2):
            if i % 4 == 0 or lick is None:
                lick = LICKS[licks][rng.integers(len(LICKS[licks]))]
                rise = 1 if note < (low + high) / 2 else -1
            else:
                rise = -rise  # the answer goes the other way
            for j, (beat, held) in enumerate(lick):
                if i + int(beat // self.meter) >= len(bars):
                    break
                chord = self.chord_at(bars, i * self.meter + beat)
                final = j == len(lick) - 1
                strong = beat % 1 == 0 or held >= 0.9 or final
                allowed = chord.chord if strong else chord.scale
                turn = rise if j < len(lick) * 0.6 else -rise
                wish = note + turn * (int(rng.integers(1, 4)) if rng.random() < 0.8 else 5)
                if not low <= wish <= high:
                    wish = note - turn * 3
                choices = [n for n in range(low, high + 1) if n % 12 in allowed and n != note]
                note = min(choices, key=lambda n: (abs(n - wish), n))
                out.append((i * self.meter + beat, note, held))
        return out

    def ending(self, at, chord):
        """The last chord, left to ring until it is gone."""
        comp, top = self.song["comp"], self.song["top"]
        self.hand = chord.voicing(self.hand)
        self.add(self.song.get("bassist", "bass"), at, self.near(chord.root, self.low), 5, 0.8)
        for k, note in enumerate(self.hand):
            self.add(comp if comp != "mute" else "keys", at + k * 0.14, note, 5, 0.6)
            self.add("pad", at, note, 3.5, 0.55)
            self.add(top, at + 1 + k * 0.5, note + 12, 1.2, 0.4)

    # recording ------------------------------------------------------------------------
    def record(self):
        song, rng = self.song, np.random.default_rng(1)
        length = int((self.seconds(self.beats) + 3) * SR)
        buses = {name: np.zeros((length, 2)) for name in MIX}
        taps = {}
        for name, beat, what, held, vel in self.events:
            start = self.seconds(beat) + rng.normal(0, 0.004)
            if name in ("horn", "reed", "whistle"):
                start += 0.012  # the lead leans back
            if name == "drums":
                taps[what] = taps.get(what, 0) + 1
                sound = drum(what, taps[what] % 4) * vel
            else:
                hold = max(0.08, self.seconds(beat + held) - self.seconds(beat))
                sound = PITCHED[name](what, hold, min(1, vel)) * max(1, vel)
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
        out = dry + self.room(wet)
        middle = out.mean(1, keepdims=True)
        out = band(middle + 0.7 * (out - middle), 32, song.get("bright", 12500))  # not too wide, so a phone's one speaker loses nothing
        if song.get("dust"):  # an old record: soft pops
            pops = np.zeros(length)
            at = rng.integers(0, length, length // SR * 7)
            pops[at] = rng.uniform(-1, 1, len(at)) ** 3
            out += band(pops, 700, 5000)[:, None] * song["dust"]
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

    def room(self, x):
        """The place they play in. `room` in the song is how long it rings and how much of it there is."""
        ring, amount = self.song["room"]
        t, rng = secs(ring), np.random.default_rng(7)
        tail = rng.standard_normal((len(t), 2)) * (np.exp(-t * 7 / ring) * np.clip(t / 0.012, 0, 1))[:, None]
        tail = band(tail, 220, 4200)
        tail /= np.sqrt(np.sum(tail ** 2, axis=0))
        return amount * np.stack([fftconvolve(x[:, s], tail[:, s])[:len(x)] for s in (0, 1)], 1)
