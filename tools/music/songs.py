"""Every song: its chords, its tunes and who plays in each part. Original, written for Smash a Toy.

Chords: one bar between bars, "Am9 D13" is two in one bar. Tunes: note/eighths, - is a rest, 8 to a bar.
A part of the form may set: lead (instrument), solo (lowest and highest note), double (second voice),
pad, chip and level (loudness 0 to 1), keys, bass ("long" holds) and drums (off, or a loudness), bars.
"""
def intro(part="A", bars=4): return [
    {"part": part, "bars": bars, "pad": 0.9, "chip": 0.7, "drums": False, "bass": False, "level": 0.75}]
def outro(part="A", bars=4): return [
    {"part": part, "bars": bars, "pad": 0.9, "chip": 0.6, "drums": False, "bass": "long", "level": 0.7}]
def quiet(part, lead): return {"part": part, "lead": lead, "pad": 1, "chip": 0.7, "drums": 0.4, "bass": "long", "level": 0.75}

SONGS = [
    {"id": "token_lounge", "bpm": 84, "swing": 0.61, "feel": "hop", "last": "Fmaj9",
     "parts": {
         "A": ("Fmaj9 | Dm9 | Gm9 | C13 | Am9 | D7b9 | Gm9 | C13",
               "A4/3 C5/1 E5/4 | D5/3 C5/1 A4/4 | Bb4/3 D5/1 F5/2 E5/2 | D5/6 -/2 | C5/3 E5/1 G5/4 | F#5/2 Eb5/2 C5/2 A4/2 | Bb4/2 A4/1 G4/3 D5/2 | E5/5 -/3"),
         "B": ("Bbmaj9 | Bbm6 | Am9 | D7alt | Gm9 | C13 | Fmaj9 | C7alt",
               "D5/2 F5/2 A5/4 | G5/3 F5/1 Db5/4 | C5/2 E5/2 B4/4 | Bb4/2 C5/2 F#4/4 | A4/2 Bb4/2 D5/2 F5/2 | E5/3 D5/1 A4/4 | G4/2 A4/2 C5/4 | Bb4/4 -/4")},
     "form": intro() + [
         {"part": "A", "lead": "horn"}, {"part": "A", "lead": "horn", "double": "vibes", "pad": 0.5}, {"part": "B", "lead": "glass", "pad": 0.7},
         {"part": "A", "lead": "vibes", "solo": (65, 84)}, {"part": "B", "lead": "vibes", "solo": (67, 86), "pad": 0.5},
         quiet("B", "glass"), {"part": "A", "lead": "horn", "double": "vibes", "pad": 0.6}] + outro()},

    {"id": "neon_after_closing", "bpm": 70, "swing": 0.63, "feel": "ballad", "last": "Eb69",
     "parts": {
         "A": ("Ebmaj9 | Abmaj9 | Gm9 | C7alt | Fm9 | Abm6 | Ebmaj9 | Bbsus13",
               "G5/6 F5/2 | Eb5/4 C5/4 | D5/3 F5/1 Bb4/4 | Bb4/2 Ab4/2 E4/4 | G4/2 Ab4/2 C5/2 Eb5/2 | F5/4 Eb5/2 B4/2 | D5/3 Bb4/1 G4/4 | -/8"),
         "B": ("Cm9 | F13 | Bbmaj9 | Gm9 | Am7b5 | D7b9 | Gm9 | Bbsus13",
               "Eb5/3 D5/1 G4/4 | A4/3 C5/1 D5/4 | F5/3 D5/1 C5/4 | Bb4/4 A4/2 F4/2 | G4/2 C5/2 Eb5/4 | D5/2 C5/2 F#4/4 | A4/3 Bb4/1 D5/4 | C5/4 -/4")},
     "form": intro() + [
         {"part": "A", "lead": "horn", "pad": 0.4}, {"part": "B", "lead": "vibes", "pad": 0.6}, {"part": "A", "lead": "horn", "double": "glass", "pad": 0.5},
         {"part": "A", "lead": "keys", "solo": (67, 86), "keys": True, "pad": 0.6}, quiet("B", "vibes"),
         {"part": "A", "lead": "horn", "pad": 0.6}] + outro()},

    {"id": "corner_booth", "bpm": 74, "swing": 0.6, "feel": "hop", "last": "Dmaj9",
     "parts": {
         "A": ("Gmaj9 | F#m9 | Em9 | A13 | Gmaj9 | F#7alt | Bm9 | E13",
               "B4/2 D5/2 F#5/4 | E5/3 C#5/1 A4/4 | G4/2 B4/2 D5/2 F#5/2 | E5/5 -/3 | D5/2 B4/2 A4/4 | A#4/2 D5/1 E5/1 D5/4 | C#5/3 D5/1 F#5/4 | G#4/2 C#5/2 -/4"),
         "B": ("Em9 | A13 | Dmaj9 | Bm9 | Em9 | Gm6 | Dmaj9 | Asus13",
               "G5/3 F#5/1 D5/4 | C#5/3 B4/1 F#4/4 | A4/2 C#5/2 E5/4 | D5/3 C#5/1 B4/4 | B4/2 D5/2 G5/4 | E5/2 D5/2 Bb4/4 | A4/3 F#4/1 E4/4 | -/8")},
     "form": intro() + [
         {"part": "A", "lead": "vibes"}, {"part": "B", "lead": "vibes", "pad": 0.6}, {"part": "A", "lead": "glass", "pad": 0.5},
         {"part": "B", "lead": "keys", "solo": (66, 85), "pad": 0.5}, quiet("A", "glass"),
         {"part": "B", "lead": "vibes", "double": "glass", "pad": 0.7}] + outro("B")},

    {"id": "slow_quarters", "bpm": 85, "swing": 0.5, "feel": "bossa", "last": "Bb69",
     "parts": {
         "A": ("Bbmaj9 | Bb69 | Cm9 | F13 | Dm9 | Dbdim7 | Cm9 | F7b9",
               "D5/3 F5/3 A5/2 | G5/5 F5/3 | Eb5/3 D5/3 Bb4/2 | A4/5 -/3 | C5/3 E5/3 F5/2 | E5/3 Db5/3 Bb4/2 | D5/3 C5/3 G4/2 | A4/3 Gb4/2 -/3"),
         "B": ("Ebmaj9 | Ab13 | Dm9 | G7alt | Cm9 | F13 | Bbmaj9 | F13",
               "G5/3 F5/3 D5/2 | C5/3 Bb4/2 F5/3 | E5/3 C5/3 A4/2 | B4/3 Eb5/3 F5/2 | D5/3 Eb5/3 G5/2 | D5/3 C5/3 A4/2 | Bb4/2 C5/1 D5/5 | -/8")},
     "form": intro() + [
         {"part": "A", "lead": "glass"}, {"part": "A", "lead": "glass", "double": "vibes", "pad": 0.4}, {"part": "B", "lead": "horn", "pad": 0.5},
         {"part": "A", "lead": "vibes", "solo": (65, 84)}, {"part": "B", "lead": "vibes", "solo": (65, 86), "pad": 0.5},
         quiet("A", "horn"), {"part": "B", "lead": "glass", "double": "vibes", "pad": 0.6}] + outro()},

    {"id": "loose_change", "bpm": 104, "swing": 0.64, "feel": "swing", "last": "Cm6",
     "parts": {
         "A": ("Cm9 | Fm9 | Cm9 | Cm6 | Fm9 | Fm9 | Cm9 | Cm6 | Ab13 | G7alt | Cm9 | G7alt",
               "-/1 G4/1 C5/1 Eb5/2 D5/1 C5/2 | -/1 Ab4/1 C5/1 F5/2 Eb5/1 C5/2 | -/1 G4/1 C5/1 Eb5/2 D5/1 Bb4/2 | G4/4 -/4 |"
               "-/1 Ab4/1 C5/1 Eb5/2 F5/1 G5/2 | F5/3 Eb5/1 C5/4 | -/1 G4/1 Bb4/1 D5/2 Eb5/1 D5/2 | C5/4 -/4 |"
               "Gb5/3 F5/1 C5/4 | B4/2 Eb5/2 F5/2 Ab5/2 | G5/3 Eb5/1 C5/4 | -/8"),
         "B": ("Fm9 | Bb13 | Ebmaj9 | Abmaj9 | Dm7b5 | G7b9 | Cm9 | G7alt",
               "Ab4/2 C5/2 Eb5/2 G5/2 | F5/3 D5/1 C5/4 | D5/2 F5/2 Bb5/4 | G5/3 Eb5/1 C5/4 | F5/2 Ab5/2 F5/2 C5/2 | B4/2 D5/2 F5/4 | Eb5/3 D5/1 G4/4 | -/8")},
     "form": intro() + [
         {"part": "A", "lead": "vibes"}, {"part": "A", "lead": "horn", "double": "vibes"}, {"part": "B", "lead": "horn", "pad": 0.5},
         {"part": "A", "lead": "keys", "solo": (65, 86)}, {"part": "A", "lead": "vibes", "solo": (65, 86), "pad": 0.4},
         quiet("B", "glass"), {"part": "A", "lead": "horn", "double": "vibes", "pad": 0.4}] + outro()},

    {"id": "happy_little_pieces", "bpm": 108, "swing": 0.63, "feel": "swing", "last": "G69",
     "parts": {
         "A": ("Gmaj9 | E7b9 | Am9 | D13 | Bm9 | E7alt | Am9 D13 | G69",
               "B4/1 D5/2 F#5/1 -/1 E5/1 D5/2 | F5/2 D5/2 B4/2 G#4/2 | A4/1 C5/2 E5/1 -/1 G5/1 E5/2 | F#5/3 E5/1 B4/4 |"
               "D5/1 F#5/2 A5/1 -/1 F#5/1 D5/2 | G#4/2 C5/2 F5/4 | E5/1 C5/2 A4/1 F#4/2 C5/2 | B4/4 -/4"),
         "B": ("Cmaj9 | F13 | Bm9 | Bb13 | Am9 | D13 | G69 | D13",
               "E5/2 G5/2 B5/4 | A5/3 G5/1 Eb5/4 | D5/1 F#5/2 D5/1 -/1 C#5/1 A4/2 | C5/2 D5/2 G5/4 | E5/3 C5/1 B4/4 | A4/2 B4/2 E5/2 F#5/2 | D5/4 B4/2 A4/2 | -/8")},
     "form": intro() + [
         {"part": "A", "lead": "vibes"}, {"part": "A", "lead": "vibes", "double": "glass", "pad": 0.4}, {"part": "B", "lead": "horn", "pad": 0.5}, {"part": "A", "lead": "horn"},
         {"part": "A", "lead": "keys", "solo": (67, 86)}, {"part": "B", "lead": "vibes", "solo": (67, 86), "pad": 0.4},
         quiet("B", "glass"), {"part": "A", "lead": "horn", "pad": 0.4}, {"part": "A", "lead": "vibes", "double": "glass", "pad": 0.5}] + outro()},

    {"id": "steady_hands", "bpm": 96, "swing": 0.5, "feel": "bossa", "last": "Am6",
     "parts": {
         "A": ("Am9 | Am6 | D13 | D13 | Gmaj9 | Cmaj9 | Bm7b5 | E7alt",
               "E5/3 C5/3 B4/2 | -/2 A4/1 C5/2 E5/3 | F#5/3 E5/3 B4/2 | -/2 A4/1 B4/2 F#4/3 | B4/3 D5/3 F#5/2 | E5/5 D5/3 | D5/3 F5/3 A5/2 | G#5/5 -/3"),
         "B": ("Dm9 | G13 | Cmaj9 | Fmaj9 | Bm7b5 | E7b9 | Am6 | E7alt",
               "F5/3 E5/3 C5/2 | B4/3 D5/2 E5/3 | G5/3 E5/3 B4/2 | A4/5 C5/3 | D5/2 F5/3 A5/3 | G#5/3 F5/3 D5/2 | E5/3 C5/3 F#4/2 | -/8")},
     "form": intro() + [
         {"part": "A", "lead": "glass"}, {"part": "A", "lead": "glass", "double": "vibes", "pad": 0.4}, {"part": "B", "lead": "horn", "pad": 0.5}, {"part": "A", "lead": "horn"},
         {"part": "A", "lead": "vibes", "solo": (64, 84)}, {"part": "B", "lead": "vibes", "solo": (65, 86), "pad": 0.4},
         quiet("A", "glass"), {"part": "B", "lead": "horn", "double": "vibes", "pad": 0.6}] + outro()},
]
