"""Every song: its chords, its tunes and who plays in each part. Original, written for Smash a Toy.

No two songs share a lead instrument, a beat or a shape (Nate wants them distinct). They have the
habits of the day themes of the Roblox game 3008 (Nate's reference), and none of their notes:
94 beats a minute, or 88 for the calm ones; rich seventh chords in a short loop that seldom rests on
the home chord; over them a simple hook that moves by step within about an octave and keeps coming back.

Chords: one bar between bars, "Am7 D13" is two in one bar. Tunes: note/eighths, - is a rest, 8 to a bar
(6 with meter 3). A song has: comp (who plays the chords; `pick` one note at a time), bassist, top (who
ends it), licks (what solos are made of), room (seconds, amount), bright (Hz), dust (an old record's pops).
A part of the form may set: lead (instrument, or several that take turns), solo (lowest and highest
note), octave, double (second voice), up (half steps), start and bars, level, pad and chip (loudness),
comp, pick, bass ("long" holds) and drums (off, or a loudness).
"""
SONGS = [
    # hall: the arcade's own tune. Square lead, synth stabs, a drum machine and a bass that hops.
    {"id": "token_lounge", "bpm": 94, "swing": 0.57, "feel": "bounce", "last": "F6",
     "comp": "poly", "bassist": "synbass", "top": "square", "licks": "easy", "room": (1.4, 1),
     "parts": {
         "A": ("Bbmaj7 Bb6 | Am7 | Dm7 | Dm7 | Gm7 | C13 | Fmaj7 F6 | F6",
               "D5/3 C5/1 -/2 D5/2 | C5/3 A4/1 -/4 | D5/3 C5/1 -/2 A4/2 | F4/2 G4/2 A4/4 | Bb4/3 A4/1 -/2 Bb4/2 | A4/3 G4/1 E4/4 | F4/2 G4/2 A4/2 C5/2 | A4/6 -/2"),
         "B": ("Gm7 | Am7 | Bbmaj7 Bb6 | C13 | Gm7 | Am7 | Bbmaj7 | C13",
               "D5/4 Bb4/4 | C5/3 D5/1 E5/4 | D5/2 F5/2 D5/4 | E5/6 -/2 | D5/4 Bb4/4 | C5/3 A4/1 G4/4 | F4/2 G4/2 A4/2 Bb4/2 | C5/6 -/2")},
     "form": [
         {"part": "A", "bars": 4, "drums": 0.6, "bass": False, "level": 0.8}, {"part": "A", "start": 4, "bars": 4}, {"part": "A", "lead": "square"},
         {"part": "A", "lead": "square", "double": "horn"}, {"part": "B", "lead": "horn", "pad": 0.6}, {"part": "A", "lead": "square"},
         {"part": "B", "pad": 0.7, "chip": 0.8, "drums": 0.7}, {"part": "A", "lead": "square", "solo": (65, 82)}, {"part": "B", "lead": "horn", "pad": 0.6},
         {"part": "A", "lead": "square", "double": "horn", "pad": 0.4}, {"part": "A", "drums": False, "bass": "long", "level": 0.75, "pad": 0.6}]},

    # title: the calm one. Piano by itself, then a breathy tenor and brushes in a big empty room.
    {"id": "neon_after_closing", "bpm": 88, "swing": 0.6, "feel": "ballad", "last": "Eb6",
     "comp": "piano", "top": "piano", "licks": "sparse", "room": (3, 1.4),
     "parts": {
         "A": ("Abmaj7 Ab6 | Ebmaj7 Eb6 | Fm7 | Cm7 | Abmaj7 Ab6 | Ebmaj7 | Fm7 | Bb13",
               "C5/4 Eb5/4 | D5/6 Bb4/2 | C5/4 Ab4/2 Bb4/2 | G4/6 -/2 | C5/4 Eb5/4 | D5/3 Eb5/1 Bb4/4 | Ab4/2 Bb4/2 C5/4 | Bb4/6 -/2"),
         "B": ("Cm7 | Gm7 | Abmaj7 | Bb13 | Cm7 | Gm7 | Abmaj7 | Bb13",
               "Eb5/3 D5/1 C5/4 | D5/6 -/2 | C5/3 Bb4/1 Ab4/4 | Bb4/6 -/2 | Eb5/3 F5/1 G5/4 | F5/2 D5/2 Bb4/4 | C5/2 Bb4/2 Ab4/2 C5/2 | D5/6 -/2")},
     "form": [
         {"part": "A", "lead": "piano", "bass": False, "drums": False, "level": 0.8}, {"part": "A", "lead": "reed", "octave": -1},
         {"part": "A", "lead": "reed", "octave": -1, "pad": 0.4}, {"part": "B", "lead": "piano", "pad": 0.5}, {"part": "A", "lead": "reed", "octave": -1},
         {"part": "B", "lead": "reed", "octave": -1, "pad": 0.6}, {"part": "A", "lead": "piano", "solo": (68, 87), "level": 0.9},
         {"part": "A", "lead": "reed", "octave": -1, "pad": 0.4}, {"part": "A", "lead": "piano", "bass": "long", "drums": False, "level": 0.7}]},

    # Arcade: a tape loop. Picked nylon guitar, finger snaps, somebody whistling, dust on the record.
    {"id": "corner_booth", "bpm": 94, "swing": 0.58, "feel": "dusty", "last": "D6",
     "comp": "guitar", "pick": True, "top": "guitar", "licks": "sparse", "room": (0.9, 0.8), "bright": 5200, "dust": 0.15,
     "parts": {
         "A": ("Gmaj7 G6 | Bm7 | Em7 | A13", "B4/3 A4/1 -/1 B4/1 D5/2 | D5/2 B4/2 A4/4 | G4/3 A4/1 -/1 B4/1 G4/2 | A4/6 -/2"),
         "B": ("Bm7 | F#m7 | Gmaj7 | A13 | Bm7 | F#m7 | Em7 | A13",
               "D5/4 F#5/4 | E5/3 C#5/1 A4/4 | B4/4 D5/4 | C#5/6 -/2 | D5/4 F#5/4 | E5/3 F#5/1 C#5/4 | B4/2 A4/2 G4/4 | A4/6 -/2")},
     "form": [
         {"part": "A", "bass": False, "drums": False}, {"part": "A", "drums": 0.6}, {"part": "A", "lead": "guitar"}, {"part": "A", "lead": "guitar"},
         {"part": "A", "lead": "whistle", "pad": 0.4}, {"part": "A", "lead": "whistle", "pad": 0.4}, {"part": "B", "lead": "whistle", "pad": 0.6},
         {"part": "A", "lead": "guitar"}, {"part": "A", "bass": False, "drums": 0.6}, {"part": "A", "lead": "guitar", "solo": (59, 78)},
         {"part": "B", "lead": "whistle", "pad": 0.6}, {"part": "A", "drums": False, "bass": "long", "pad": 0.6}, {"part": "A", "lead": "guitar", "pad": 0.4},
         {"part": "A", "lead": "whistle", "pad": 0.4}, {"part": "B", "lead": "guitar", "pad": 0.4}, {"part": "A", "lead": "guitar"}, {"part": "A", "bass": False, "drums": 0.5}]},

    # Arcade: a music box. Celesta picks the chords, a wooden flute has the tune, tiny drums.
    {"id": "slow_quarters", "bpm": 88, "swing": 0.5, "feel": "pluck", "last": "Bb6",
     "comp": "celesta", "pick": True, "bassist": "synbass", "top": "celesta", "licks": "easy", "room": (2, 1.1), "mix": {"synbass": 0.85},
     "parts": {
         "A": ("Ebmaj7 Eb6 | F13 | Dm7 | Gm7 | Cm7 | F13 | Bbmaj7 Bb6 | Bb6",
               "G4/2 Bb4/2 D5/4 | C5/3 D5/1 A4/4 | F4/2 A4/2 C5/4 | Bb4/6 -/2 | Eb5/2 D5/2 C5/4 | D5/3 C5/1 A4/4 | Bb4/2 C5/2 D5/2 F5/2 | D5/6 -/2"),
         "B": ("Gm7 | Dm7 | Ebmaj7 | Bbmaj7 | Gm7 | Dm7 | Cm7 | F13",
               "D5/2 D5/2 Bb4/4 | C5/2 C5/2 A4/4 | Bb4/2 Bb4/2 G4/4 | A4/3 Bb4/1 D5/4 | D5/2 D5/2 F5/4 | F5/2 D5/2 C5/4 | Eb5/2 D5/2 C5/2 Bb4/2 | C5/6 -/2")},
     "form": [
         {"part": "A", "lead": "celesta", "octave": 1, "pick": False, "bass": False, "drums": False, "comp": None}, {"part": "A", "lead": "flute"},
         {"part": "B", "lead": "flute", "pad": 0.5}, {"part": "A", "lead": "flute", "pad": 0.4}, {"part": "B", "pad": 0.8, "drums": 0.7},
         {"part": "A", "lead": "celesta", "octave": 1, "comp": None, "pad": 0.8}, {"part": "B", "lead": "flute", "pad": 0.5},
         {"part": "A", "lead": "flute", "double": "celesta", "pad": 0.5}, {"part": "A", "lead": "celesta", "octave": 1, "comp": None, "bass": False, "drums": False, "level": 0.8}]},

    # smashing: the moody one. An organ mutters low over a shuffle, and the walking bass gets a turn.
    {"id": "loose_change", "bpm": 94, "swing": 0.66, "feel": "shuffle", "last": "Cm6",
     "comp": "organ", "top": "organ", "licks": "riff", "room": (1, 0.8),
     "parts": {
         "A": ("Cm7 | Cm7 Cm6 | Fm7 | Cm7 | Abmaj7 | G7b9 | Cm7 | G7b9",
               "G4/1 -/1 G4/1 F4/1 Eb4/4 | -/2 C4/1 D4/1 Eb4/4 | Ab4/1 -/1 Ab4/1 G4/1 F4/4 | -/2 Eb4/1 F4/1 G4/4 |"
               "C5/3 Bb4/1 Ab4/4 | B4/2 Ab4/2 F4/4 | G4/1 -/1 F4/1 Eb4/1 C4/4 | D4/6 -/2"),
         "B": ("Abmaj7 | Bb13 | Cm7 | Cm7 | Fm7 | G7b9 | Cm7 | G7b9",
               "C5/3 Bb4/1 Ab4/4 | D5/3 C5/1 Bb4/4 | Eb5/2 D5/2 C5/4 | -/8 | C5/3 Bb4/1 Ab4/4 | B4/2 Ab4/2 G4/4 | Eb4/2 F4/2 G4/4 | G4/2 F4/2 D4/4")},
     "form": [
         {"part": "A", "bars": 4, "comp": None, "drums": False}, {"part": "A", "start": 4, "bars": 4, "comp": None, "drums": 0.7},
         {"part": "A", "lead": "organ", "octave": 1}, {"part": "A", "lead": "organ", "octave": 1}, {"part": "B", "lead": "organ", "octave": 1, "pad": 0.4},
         {"part": "A", "lead": "organ", "octave": 1}, {"part": "A", "lead": "bass", "solo": (40, 57), "bass": False, "comp": None, "pad": 0.7, "drums": 0.9},
         {"part": "A", "lead": "organ", "solo": (63, 82)}, {"part": "B", "lead": "organ", "octave": 1, "pad": 0.4}, {"part": "A", "lead": "organ", "octave": 1},
         {"part": "A", "level": 0.8, "drums": 0.5}]},

    # smashing: the busy one. Marimba and game beeps take turns over claps, and it goes up a level.
    {"id": "happy_little_pieces", "bpm": 94, "swing": 0.56, "feel": "skip", "last": "A6",
     "comp": "piano", "bassist": "synbass", "top": "marimba", "licks": "busy", "room": (0.7, 0.7), "mix": {"chip": 1.9, "piano": 0.7},
     "parts": {
         "A": ("Em7 | Cmaj7 C6 | Gmaj7 G6 | D13 | Em7 | Cmaj7 | Am7 D13 | G6",
               "B4/1 B4/2 A4/1 G4/2 E4/2 | -/1 G4/2 A4/1 B4/4 | D5/1 D5/2 B4/1 A4/2 G4/2 | A4/6 -/2 |"
               "B4/1 B4/2 A4/1 G4/2 E4/2 | -/1 G4/2 B4/1 E5/4 | C5/2 B4/2 A4/2 F#4/2 | G4/6 -/2"),
         "B": ("Cmaj7 | D13 | Bm7 | Em7 | Cmaj7 | D13 | G6 | G6",
               "E5/3 D5/1 C5/4 | D5/3 E5/1 F#5/4 | F#5/2 D5/2 B4/4 | G5/6 -/2 | E5/3 D5/1 C5/4 | D5/2 C5/2 A4/4 | B4/2 A4/2 G4/4 | -/8")},
     "form": [
         {"part": "A", "bars": 4, "lead": "marimba", "comp": None, "bass": False, "drums": False}, {"part": "A", "start": 4, "bars": 4, "lead": "marimba", "comp": None, "drums": 0.6},
         {"part": "A", "lead": "marimba"}, {"part": "B", "lead": "chip"}, {"part": "A", "lead": "marimba", "double": "chip"},
         {"part": "A", "lead": ["marimba", "chip"], "solo": (67, 88)}, {"part": "B", "lead": "marimba", "drums": 0.4, "comp": None, "chip": 0.5},
         {"part": "A", "lead": "marimba", "up": 2}, {"part": "B", "lead": "chip", "up": 2}, {"part": "A", "lead": ["marimba", "chip"], "up": 2},
         {"part": "A", "start": 4, "bars": 4, "lead": "marimba", "up": 2, "drums": False, "bass": "long", "level": 0.8}]},

    # claw: cool and careful, like a heist. One bass riff, hand drums, damped guitar, few vibes notes.
    {"id": "steady_hands", "bpm": 94, "swing": 0.5, "feel": "latin", "last": "Am6",
     "comp": "mute", "bassist": "synbass", "top": "vibes", "licks": "sparse", "room": (1.9, 1.2),
     "parts": {
         "A": ("Am7 | Am7 | Dm7 | Bm7b5 | Fmaj7 F6 | E7b9 | Am7 | E7b9",
               "E4/2 -/1 E4/1 G4/4 | -/4 A4/1 G4/1 E4/2 | F4/2 -/1 F4/1 A4/4 | -/4 B4/1 A4/1 F4/2 | C5/4 A4/4 | B4/3 G#4/1 E4/4 | G4/2 E4/2 C4/4 | -/8"),
         "B": ("Fmaj7 | Em7 | Dm7 | Cmaj7 | Bm7b5 | E7b9 | Am7 | Am7",
               "C5/4 A4/4 | B4/4 G4/4 | A4/4 F4/4 | G4/3 E4/1 C4/4 | D4/2 F4/2 A4/4 | G#4/3 F4/1 D4/4 | E4/2 G4/2 A4/4 | -/8")},
     "form": [
         {"part": "A", "bars": 2, "comp": None, "bass": False}, {"part": "A", "bars": 4, "comp": None}, {"part": "A", "lead": "vibes", "octave": 1},
         {"part": "A", "lead": "vibes", "octave": 1}, {"part": "B", "lead": "vibes", "octave": 1, "pad": 0.6}, {"part": "A", "pad": 0.5},
         {"part": "A", "bars": 4, "comp": None, "bass": False}, {"part": "A", "lead": "vibes", "solo": (67, 86), "pad": 0.4},
         {"part": "B", "lead": "vibes", "octave": 1, "pad": 0.7}, {"part": "A", "lead": "vibes", "octave": 1}, {"part": "A", "bars": 6, "comp": None, "drums": 0.7, "level": 0.8}]},
]
