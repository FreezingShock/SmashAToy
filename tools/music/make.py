"""Plays and records the background music, as art/music/<id>.ogg.

  python3 tools/music/make.py [id ...]      needs numpy, scipy and ffmpeg; about a minute for all
  python3 tools/music/make.py --check       only reads the songs: lengths, and that every tune fits its chords

The songs are in songs.py, the players in band.py, the instruments in synth.py. Which song plays where
in the game: src/shared/Songs.luau.
"""
import os, re, subprocess, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from band import Band
from songs import SONGS
from synth import SR

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "music")
LOUDNESS, PEAK = -18.0, -1.5  # every song equally loud (LUFS), so one volume fits them all
LEADS = {"horn", "vibes", "glass"}


def problems(song):
    """What a listener would hear as wrong, found without listening."""
    b, out = Band(song), []
    length = b.seconds(b.beats)  # about where the last chord has died away
    if not 182 <= length <= 238:
        out.append(f"{length:.0f} seconds long, not 3 to 4 minutes")
    for name, beat, note, held, _ in b.events:
        bar = int(beat // 4)
        if name not in LEADS or bar >= len(b.bars) or held < 0.9:
            continue  # short notes may pass through anything
        chord = next(c for at, c in reversed(b.bars[bar]) if at <= beat % 4)
        if note % 12 not in chord.scale:
            out.append(f"bar {bar + 1}: {name} holds {note} over {chord.name}")
    return length, out


def ffmpeg(*args, data=None):
    return subprocess.run(["ffmpeg", "-hide_banner", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", *args], input=data, capture_output=True, check=True).stderr.decode()


def make(song):
    x = Band(song).record()
    x = x[:np.flatnonzero(np.abs(x).max(1) > 0.002)[-1]]  # no silence at the end: the game fades the next song in there
    n = int(SR * 2.5)
    x[-n:] *= np.linspace(1, 0, n)[:, None] ** 2
    loud = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", ffmpeg("-af", "ebur128", "-f", "null", "-", data=x.astype("<f4").tobytes()))[-1])
    x *= 10 ** ((LOUDNESS - loud) / 20)
    peak = 20 * np.log10(np.abs(x).max())
    if peak > PEAK:
        x *= 10 ** ((PEAK - peak) / 20)
    path = os.path.join(OUT, song["id"] + ".ogg")
    # bitexact: the same song gives the same file, so git sees no change
    ffmpeg("-c:a", "libvorbis", "-q:a", "3", "-fflags", "+bitexact", "-flags:a", "+bitexact", path, data=x.astype("<f4").tobytes())
    return f"{song['id']}: {len(x) / SR:.0f} s, {loud:.1f} LUFS before leveling, peak {min(peak, PEAK):.1f} dB, {os.path.getsize(path) / 1e6:.1f} MB"


if __name__ == "__main__":
    wanted = [a for a in sys.argv[1:] if a != "--check"]
    songs = [s for s in SONGS if not wanted or s["id"] in wanted]
    bad = 0
    for song in songs:
        length, wrong = problems(song)
        print(f"{song['id']}: {int(length // 60)}:{int(length % 60):02d}", *wrong, sep="\n  ")
        bad += len(wrong)
    if bad or "--check" in sys.argv:
        sys.exit(bad > 0)
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor() as pool:
        for line in pool.map(make, songs):
            print(line)
