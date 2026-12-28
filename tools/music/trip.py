"""The whole rebirth trip as one recording, mixed like the game does, to listen to or to lay under a film.

  python3 tools/music/trip.py <out.mp3 or .wav>      uses the files in art/; needs numpy and ffmpeg

Times are seconds from the button, then from GO BACK UP. Keep them like src/client/Rebirth.luau.
"""
import os, re, subprocess, sys
import numpy as np

SR = 44100
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
volumes = {i: float(v) for i, v in re.findall(r'id = "(\w+)".*?volume = ([\d.]+)', open(os.path.join(ROOT, "src/shared/Sounds.luau")).read())}
gains = {i: float(v) for i, v in re.findall(r'id = "(\w+)".*?gain = ([\d.]+)', open(os.path.join(ROOT, "src/shared/Songs.luau")).read())}
MUSIC = 0.3  # Songs.Volume at the setting's 50%

START, BACK = 3.0, 33.0
DOWN = [(0.15, "rebirth_apart"), (0.7, "rebirth_open"), (2.3, "rebirth_dive"), (3.2, "rebirth_title"), (4.7, "rebirth_arrive")]
UP = [(1.0, "rebirth_hatch"), (1.9, "rebirth_rise"), (6.2, "rebirth_rebuild"), (7.2, "rebirth_shut")]
BUYS = [(13.0, 1), (18.0, 2), (23.5, 3)]
length = BACK + 22


def read(path, speed=1.0):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(ROOT, "art", path), "-af", f"asetrate={int(SR * speed)},aresample={SR}", "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").reshape(-1, 2)


out = np.zeros((int(length * SR), 2))
t = np.arange(len(out)) / SR
duck = np.ones(len(out))


def add(at, x, gain):
    i = int(at * SR)
    x = x[:len(out) - i]
    out[i:i + len(x)] += x * (gain if np.isscalar(gain) else gain[i:i + len(x), None])


def effect(at, name, speed=1.0):
    add(at, read(f"sounds/{name}_C.ogg", speed), volumes[name])


for at, name in DOWN:
    effect(START + at, name)
for at, name in UP:
    effect(BACK + at, name)
for at, size in BUYS:
    for k in range(4):
        effect(at + 0.14 * k, "star_run", 0.8 + 0.12 * k)
    effect(at + 0.55, "star_gather")
    effect(at + 1.0, f"star_buy_{size}")
    for k in range(1 if size == 3 else 2):
        effect(at + 1.35 + 0.13 * k, "star_wake", 1.05 + 0.15 * k)
    share, held = ((0.6, 0.8), (0.5, 1.5), (0.3, 3))[size - 1]
    duck = np.minimum(duck, np.interp(t, (at + 1, at + 1.1, at + 1 + held, at + 1 + held + (1 - share) / 0.7), (1, share, share, 1)))
sine = lambda *points: np.sin(np.interp(t, *points) * np.pi / 2)
hall = read("music/corner_booth.ogg")[40 * SR:]
add(0, hall, MUSIC * sine((0, START + 0.5, START + 2.3), (1, 1, 0)))
add(START + 4.7, read("music/deep_shelf.ogg"), MUSIC * gains["deep_shelf"] * duck * sine((START + 4.7, START + 7.7, BACK + 1, BACK + 3.5), (0, 1, 1, 0)))
add(BACK + 1, read("music/ascension.ogg"), MUSIC * gains["ascension"])
add(BACK + 9.7, hall[int((START + 2) * SR):], MUSIC * sine((BACK + 9.7, BACK + 12.7, length - 3, length), (0, 1, 1, 0)))
peak = np.abs(out).max()
print(f"{length:.0f} s, peak {20 * np.log10(peak):.1f} dB")
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-b:a", "192k", sys.argv[1]], input=(out * min(1, 0.95 / peak)).astype("<f4").tobytes(), check=True)
