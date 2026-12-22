"""Every song: its chords, its tunes and who plays in each part. Original, written for Smash a Toy.

No two songs share a lead instrument, a beat or a shape (Nate wants them distinct).

Chords: one bar between bars, "Am9 D13" is two in one bar. Tunes: note/eighths, - is a rest, 8 to a bar
(6 in a waltz). A song has: comp (who plays the chords; `pick` one note at a time), top (who ends it),
licks (what solos are made of), room (seconds, amount), bright (Hz) and dust (an old record's pops).
A part of the form may set: lead (instrument, or several that take turns), solo (lowest and highest
note), octave, double (second voice), up (half steps), start and bars, level, pad and chip (loudness),
comp, pick, bass ("long" holds) and drums (off, or a loudness).
"""
SONGS = [
    # hall: a small club band. Muted horn, electric piano, jazz-hop kit. The beat starts it.
    {"id": "token_lounge", "bpm": 84, "swing": 0.61, "feel": "hop", "last": "Fmaj9",
     "comp": "keys", "top": "keys", "licks": "easy", "room": (1.7, 1),
     "parts": {
         "A": ("Fmaj9 | Dm9 | Gm9 | C13 | Am9 | D7b9 | Gm9 | C13",
               "A4/3 C5/1 E5/4 | D5/3 C5/1 A4/4 | Bb4/3 D5/1 F5/2 E5/2 | D5/6 -/2 | C5/3 E5/1 G5/4 | F#5/2 Eb5/2 C5/2 A4/2 | Bb4/2 A4/1 G4/3 D5/2 | E5/5 -/3"),
         "B": ("Bbmaj9 | Bbm6 | Am9 | D7alt | Gm9 | C13 | Fmaj9 | C7alt",
               "D5/2 F5/2 A5/4 | G5/3 F5/1 Db5/4 | C5/2 E5/2 B4/4 | Bb4/2 C5/2 F#4/4 | A4/2 Bb4/2 D5/2 F5/2 | E5/3 D5/1 A4/4 | G4/2 A4/2 C5/4 | Bb4/4 -/4")},
     "form": [
         {"part": "A", "bars": 4, "comp": None, "drums": 0.7, "level": 0.8}, {"part": "A", "lead": "horn"}, {"part": "A", "lead": "horn", "pad": 0.4},
         {"part": "B", "lead": "horn", "pad": 0.7}, {"part": "A", "lead": "horn"},
         {"part": "A", "lead": "keys", "solo": (69, 88), "octave": 0}, {"part": "B", "lead": "keys", "solo": (69, 88), "pad": 0.5},
         {"part": "B", "lead": "horn", "pad": 0.7}, {"part": "A", "bars": 4, "drums": 0.6, "level": 0.8, "pad": 0.7},
         {"part": "A", "start": 4, "bars": 4, "drums": False, "bass": "long", "level": 0.7, "pad": 0.7}]},

    # title: last set of the night. Piano alone, then a breathy tenor and brushes in a big empty room.
    {"id": "neon_after_closing", "bpm": 66, "swing": 0.64, "feel": "ballad", "last": "Eb69",
     "comp": "piano", "top": "piano", "licks": "sparse", "room": (3.2, 1.5),
     "parts": {
         "A": ("Ebmaj9 | Abmaj9 | Gm9 | C7alt | Fm9 | Abm6 | Ebmaj9 | Bbsus13",
               "G5/6 F5/2 | Eb5/4 C5/4 | D5/3 F5/1 Bb4/4 | Bb4/2 Ab4/2 E4/4 | G4/2 Ab4/2 C5/2 Eb5/2 | F5/4 Eb5/2 B4/2 | D5/3 Bb4/1 G4/4 | -/8"),
         "B": ("Cm9 | F13 | Bbmaj9 | Gm9 | Am7b5 | D7b9 | Gm9 | Bbsus13",
               "Eb5/3 D5/1 G4/4 | A4/3 C5/1 D5/4 | F5/3 D5/1 C5/4 | Bb4/4 A4/2 F4/2 | G4/2 C5/2 Eb5/4 | D5/2 C5/2 F#4/4 | A4/3 Bb4/1 D5/4 | C5/4 -/4")},
     "form": [
         {"part": "A", "lead": "piano", "bass": False, "drums": False, "level": 0.8}, {"part": "A", "lead": "reed", "octave": -1},
         {"part": "B", "lead": "reed", "octave": -1, "pad": 0.4}, {"part": "A", "lead": "piano", "solo": (70, 91), "level": 0.9},
         {"part": "B", "lead": "reed", "octave": -1, "pad": 0.5}, {"part": "A", "lead": "reed", "octave": -1, "pad": 0.3},
         {"part": "A", "start": 4, "bars": 4, "lead": "piano", "bass": "long", "drums": False, "level": 0.7}]},

    # Arcade: a tape loop. Picked nylon guitar, finger snaps, somebody whistling, dust on the record.
    {"id": "corner_booth", "bpm": 74, "swing": 0.58, "feel": "dusty", "last": "Dmaj9",
     "comp": "guitar", "pick": True, "top": "guitar", "licks": "sparse", "room": (0.9, 0.8), "bright": 5200, "dust": 0.15,
     "parts": {
         "A": ("Gmaj9 | F#m9 | Em9 | A13", "D4/2 F#4/2 B4/4 | A4/3 C#5/1 E4/4 | G4/2 B4/2 D5/4 | C#5/4 -/4"),
         "B": ("Em9 | A13 | Dmaj9 | Bm9 | Em9 | Gm6 | Dmaj9 | Asus13",
               "G5/3 F#5/1 D5/4 | C#5/3 B4/1 F#4/4 | A4/2 C#5/2 E5/4 | D5/3 C#5/1 B4/4 | B4/2 D5/2 G5/4 | E5/2 D5/2 Bb4/4 | A4/3 F#4/1 E4/4 | -/8")},
     "form": [
         {"part": "A", "bass": False, "drums": False}, {"part": "A", "drums": 0.6}, {"part": "A", "lead": "guitar"}, {"part": "A", "lead": "guitar", "pad": 0.4},
         {"part": "B", "lead": "whistle", "pad": 0.5}, {"part": "A", "lead": "guitar"}, {"part": "A"},
         {"part": "A", "bass": False, "drums": 0.6}, {"part": "B", "lead": "guitar", "solo": (57, 76), "pad": 0.4},
         {"part": "A", "lead": "guitar", "drums": False, "bass": "long", "pad": 0.6}, {"part": "B", "lead": "whistle", "pad": 0.6},
         {"part": "A", "lead": "guitar"}, {"part": "A", "bass": False, "drums": 0.5}]},

    # Arcade: a music box waltz. Flute over a celesta, almost no drums. The only one in three.
    {"id": "slow_quarters", "bpm": 104, "swing": 0.57, "meter": 3, "feel": "waltz", "last": "Bb69",
     "comp": "celesta", "pick": True, "top": "celesta", "licks": "waltz", "room": (2.2, 1.2), "mix": {"piano": 0.65},
     "parts": {
         "A": ("Bbmaj9 | Gm9 | Cm9 | F13 | Dm9 | G7b9 | Cm9 | F13 | Bbmaj9 | Bb13 | Ebmaj9 | Ab13 | Dm9 | G7b9 | Cm9 | F13",
               "D5/4 F5/2 | A5/3 G5/1 F5/2 | Eb5/4 D5/2 | C5/2 A4/4 | F5/4 E5/2 | D5/2 B4/2 Ab4/2 | G4/2 Bb4/2 D5/2 | C5/6 |"
               "D5/4 F5/2 | Ab5/3 G5/1 F5/2 | G5/4 D5/2 | F5/2 C5/4 | E5/4 C5/2 | B4/2 D5/2 F5/2 | Eb5/3 D5/1 Bb4/2 | A4/4 -/2"),
         "B": ("Ebmaj9 | Ebmaj9 | Dm9 | G7alt | Cm9 | F13 | Bb69 | F7b9",
               "G5/2 F5/2 D5/2 | Bb4/6 | F5/2 E5/2 C5/2 | B4/4 Eb5/2 | D5/2 C5/2 G4/2 | A4/2 C5/2 D5/2 | D5/3 C5/1 Bb4/2 | A4/4 -/2")},
     "form": [
         {"part": "B", "lead": "celesta", "octave": 1, "pick": False, "bass": False, "drums": False, "comp": None}, {"part": "A", "lead": "flute"},
         {"part": "B", "lead": "flute", "comp": "piano", "pick": False, "pad": 0.6}, {"part": "A", "lead": "flute", "pad": 0.5},
         {"part": "A", "lead": "celesta", "solo": (72, 90), "comp": "piano", "pick": False, "pad": 0.5},
         {"part": "B", "lead": "flute", "solo": (70, 88)}, {"part": "B", "lead": "flute", "octave": 0, "pad": 0.8, "drums": False, "bass": "long"},
         {"part": "A", "lead": "flute", "pad": 0.5}, {"part": "B", "lead": "celesta", "octave": 1, "comp": None, "bass": False, "drums": False, "pad": 0.5, "level": 0.8}]},

    # smashing: an organ trio playing a blues. The bass walks in alone and gets a turn of its own.
    {"id": "loose_change", "bpm": 106, "swing": 0.66, "feel": "shuffle", "last": "Cm6",
     "comp": "organ", "top": "organ", "licks": "riff", "room": (1, 0.8),
     "parts": {
         "A": ("Cm9 | Fm9 | Cm9 | Cm6 | Fm9 | Fm9 | Cm9 | Cm6 | Ab13 | G7alt | Cm9 | G7alt",
               "-/1 G4/1 C5/1 Eb5/2 D5/1 C5/2 | -/1 Ab4/1 C5/1 F5/2 Eb5/1 C5/2 | -/1 G4/1 C5/1 Eb5/2 D5/1 Bb4/2 | G4/4 -/4 |"
               "-/1 Ab4/1 C5/1 Eb5/2 F5/1 G5/2 | F5/3 Eb5/1 C5/4 | -/1 G4/1 Bb4/1 D5/2 Eb5/1 D5/2 | C5/4 -/4 |"
               "Gb5/3 F5/1 C5/4 | B4/2 Eb5/2 F5/2 Ab5/2 | G5/3 Eb5/1 C5/4 | -/8")},
     "form": [
         {"part": "A", "bars": 4, "comp": None, "drums": False}, {"part": "A", "start": 8, "bars": 4, "comp": None, "drums": 0.7},
         {"part": "A", "lead": "organ", "octave": 0}, {"part": "A", "lead": "organ"}, {"part": "A", "lead": "organ", "solo": (63, 82)},
         {"part": "A", "lead": "organ", "solo": (67, 87)}, {"part": "A", "lead": "bass", "solo": (40, 57), "bass": False, "comp": None, "pad": 0.7, "drums": 0.9},
         {"part": "A", "lead": ["organ", "bass"], "solo": (52, 72), "bass": False, "pad": 0.5, "drums": 0.9}, {"part": "A", "lead": "organ"},
         {"part": "A", "start": 8, "bars": 4, "lead": "organ", "level": 0.8, "drums": 0.5}]},

    # smashing: the arcade joins in. Marimba and game beeps take turns, claps, and it goes up a level.
    {"id": "happy_little_pieces", "bpm": 112, "swing": 0.6, "feel": "skip", "last": "A69",
     "comp": "piano", "top": "marimba", "licks": "busy", "room": (0.7, 0.7), "mix": {"chip": 1.3, "piano": 0.7},
     "parts": {
         "A": ("Gmaj9 | E7b9 | Am9 | D13 | Bm9 | E7alt | Am9 D13 | G69",
               "B4/1 D5/2 F#5/1 -/1 E5/1 D5/2 | F5/2 D5/2 B4/2 G#4/2 | A4/1 C5/2 E5/1 -/1 G5/1 E5/2 | F#5/3 E5/1 B4/4 |"
               "D5/1 F#5/2 A5/1 -/1 F#5/1 D5/2 | G#4/2 C5/2 F5/4 | E5/1 C5/2 A4/1 F#4/2 C5/2 | B4/4 -/4"),
         "B": ("Cmaj9 | F13 | Bm9 | Bb13 | Am9 | D13 | G69 | D13",
               "E5/2 G5/2 B5/4 | A5/3 G5/1 Eb5/4 | D5/1 F#5/2 D5/1 -/1 C#5/1 A4/2 | C5/2 D5/2 G5/4 | E5/3 C5/1 B4/4 | A4/2 B4/2 E5/2 F#5/2 | D5/4 B4/2 A4/2 | -/8")},
     "form": [
         {"part": "A", "bars": 4, "lead": "marimba", "comp": None, "bass": False, "drums": False}, {"part": "A", "start": 4, "bars": 4, "lead": "marimba", "comp": None, "drums": 0.6},
         {"part": "A", "lead": "marimba"}, {"part": "B", "lead": "chip"}, {"part": "A", "lead": "marimba", "double": "chip"},
         {"part": "A", "lead": ["marimba", "chip"], "solo": (69, 90)}, {"part": "B", "lead": ["chip", "marimba"], "solo": (71, 91)},
         {"part": "B", "lead": "marimba", "octave": -1, "drums": 0.4, "comp": None, "chip": 0.5},
         {"part": "A", "lead": "marimba", "up": 2}, {"part": "B", "lead": "chip", "up": 2}, {"part": "A", "lead": ["marimba", "chip"], "up": 2},
         {"part": "A", "start": 4, "bars": 4, "lead": "marimba", "up": 2, "drums": False, "bass": "long", "level": 0.8}]},

    # claw: cool and careful, like a heist. One bass riff, hand drums, damped guitar, few vibes notes.
    {"id": "steady_hands", "bpm": 98, "swing": 0.5, "feel": "latin", "last": "Am6",
     "comp": "mute", "top": "vibes", "licks": "sparse", "room": (1.9, 1.2),
     "parts": {
         "A": ("Am9 | Am6 | Am9 | Am6 | Dm9 | Dm9 | Am9 | E7alt",
               "E5/3 C5/1 B4/4 | -/4 A4/1 C5/1 F#4/2 | E5/3 C5/1 B4/4 | -/8 | A5/3 F5/1 E5/4 | -/4 D5/1 F5/1 C5/2 | B4/3 G4/1 E4/4 | G#4/3 C5/5"),
         "B": ("Dm9 | G13 | Cmaj9 | Fmaj9 | Bm7b5 | E7b9 | Am6 | E7alt",
               "F5/3 E5/3 C5/2 | B4/3 D5/2 E5/3 | G5/3 E5/3 B4/2 | A4/5 C5/3 | D5/2 F5/3 A5/3 | G#5/3 F5/3 D5/2 | E5/3 C5/3 F#4/2 | -/8")},
     "form": [
         {"part": "A", "bars": 2, "comp": None, "bass": False}, {"part": "A", "bars": 4, "comp": None}, {"part": "A", "lead": "vibes"},
         {"part": "A", "lead": "vibes"}, {"part": "B", "lead": "vibes", "pad": 0.6}, {"part": "A", "pad": 0.5},
         {"part": "A", "lead": "vibes", "solo": (69, 88)}, {"part": "A", "bars": 4, "comp": None, "bass": False},
         {"part": "A", "lead": "vibes", "solo": (64, 84), "pad": 0.4}, {"part": "B", "lead": "vibes", "pad": 0.7},
         {"part": "A", "lead": "vibes"}, {"part": "A", "bars": 4, "comp": None, "drums": 0.7, "level": 0.8}]},
]
