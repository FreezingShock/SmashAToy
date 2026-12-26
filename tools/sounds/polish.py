"""Polishes the game's sounds: the sound Nate already likes stays as the core, and quiet layers go around it.

  python3 tools/sounds/polish.py [id ...]      needs numpy and ffmpeg; writes art/sounds/<id>_P1.ogg, _P2, _P3

core     make.py's own recipe for the version Nate picked: same seed, pitch and material. The distortion (tanh) goes,
         though its loudness curve stays, and so does the cut-off end. A few ms to come in.
body     a soft low tone that belongs to the core's pitch
texture  a little of the material moving: grain, crumbs, a breath
tail     a warm room that dies away by itself, so one sound leads into the next

The recipes are in recipes/, one file per area. How to write one: docs/reference/sounds.md.
"""
import importlib, json, os, pkgutil, re, shutil, subprocess, sys, tempfile, zlib
from dataclasses import dataclass
from typing import Callable, Optional
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
ART = os.path.join(ROOT, "art", "sounds")
sys.path.insert(0, HERE)
import make
from make import SR, TAU, Style, band, mix, secs, swept

QUIET = 6.02  # dB that the Sound effects setting takes off at its default, 50%
LIFT = 1.4  # polished files are drawn this much softer and played this much louder, so peaks fit. Fx.luau has the same number


# shaping ----------------------------------------------------------------------------
def rise(x, ms):
    """Comes in over `ms` instead of at full force."""
    n = min(len(x), int(SR * ms / 1000))
    y = x.copy()
    y[:n] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, n))
    return y


def fall(x, part=0.35):
    """The last `part` fades to nothing."""
    n = int(len(x) * part)
    y = x.copy()
    y[len(x) - n:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, n))
    return y


def shelf(x, above, db):
    """`db` less treble above about `above` Hz."""
    spec, f = np.fft.rfft(np.pad(x, (0, 2000))), np.fft.rfftfreq(len(x) + 2000, 1 / SR)
    return np.fft.irfft(spec * 10 ** (-db / 20 / (1 + (above / np.maximum(f, 1)) ** 4)), len(x) + 2000)[:len(x)]


def thick(x, drive):
    """What tanh(drive * x) does to loudness, without the grit it adds to the wave."""
    w = np.hanning(int(0.03 * SR))
    level = np.sqrt(2 * np.convolve(np.pad(x, len(w)) ** 2, w / w.sum(), "same")[len(w):-len(w)]) + 1e-6
    return x * np.tanh(drive * level) / level


def fast(x, rate):
    n = int(len(x) / rate)
    return np.interp(np.arange(n) * rate, np.arange(len(x)), x)


def rms(x):
    n = int(0.05 * SR)
    return np.sqrt(np.convolve(x ** 2, np.ones(n) / n).max())


def loud(x, window=0.1):
    """The loudest 0.1 s in dB, weighted like an ear (K-weighting)."""
    n = max(len(x) + SR // 2, SR)
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1e-3)
    s = 1j * f
    head = (1.585 * s ** 2 + 1.79 * 1500 * s + 1500 ** 2) / (s ** 2 + 1.414 * 1500 * s + 1500 ** 2)
    low = s ** 2 / (s ** 2 + 2 * 38.1 * s + 38.1 ** 2)
    y = np.fft.irfft(np.fft.rfft(x, n) * head * low, n)
    w = int(SR * window)
    total = np.cumsum(np.r_[0, np.pad(y, (0, w)) ** 2])
    return 10 * np.log10(np.max(total[w:] - total[:-w]) / w + 1e-12)


# instruments ------------------------------------------------------------------------
class Clean(Style):
    """make.py's instruments, undistorted and with room to ring out. The first noise is the old file's."""

    def long(self, n, more): return np.r_[self.noise(n), np.zeros(more)]

    def note(self, f, d=0.25):
        if self.key != "B":
            return super().note(f, d)
        n, more = len(secs(d + 0.05)), int(d * 0.9 * SR)
        t = np.arange(n + more) / SR
        bar = sum(g * np.sin(TAU * f * r * t) * np.exp(-t * k / d) for r, g, k in ((1, 1, 5), (3.93, 0.45, 16), (9.2, 0.18, 40)) if f * r < 16000)
        return bar + band(self.long(n, more), 1500, 7000) * np.exp(-t * 400) * 0.35

    def hit(self, weight=0.5, bright=0.5, d=None):
        if self.key != "C":
            return super().hit(weight, bright, d)
        d = d or 0.1 + 0.25 * weight
        n, more = len(secs(d + 0.08)), int(d * 0.5 * SR)
        t = np.arange(n + more) / SR
        sub = np.sin(swept((260 - 120 * weight) * np.exp(-t * 28) + 42 + 40 * (1 - weight)))
        crunch = band(self.long(n, more), 250, 1500 + 7000 * bright) * np.exp(-t * (30 - 16 * weight))
        return self.room(thick(sub * np.exp(-t * 5 / d) + crunch * (0.35 + 0.45 * bright), 2.2), 0.12 + 0.3 * weight, 0.2)

    def boom(self, size=0.6):
        if self.key != "C":
            return super().boom(size)
        d = 0.5 + 1.3 * size
        t = secs(d * 1.3)
        body = np.sin(swept(150 * np.exp(-t * 9) + 34 + 14 * (1 - size))) * np.exp(-t * 3.2 / d)
        rubble = band(self.noise(len(t)), 40, 900) * np.exp(-t * 4 / d) * 1.6 + band(self.noise(len(t)), 900, 6000) * np.exp(-t * 14) * 0.9
        return self.room(thick(body + rubble * 0.7, 2.6), 0.6 + 0.8 * size, 0.35)


class Layers:
    """What can go around a core. Every method returns an array; the take decides its chance details."""

    def __init__(self, name, take): self.r = np.random.default_rng(zlib.crc32(f"polish {name}{take}".encode()))

    def near(self, x, share=0.05): return x * (1 + self.r.uniform(-share, share))

    def low(self, f0, f1, d, up=10):
        """Body: a soft tone sinking from f0 to f1 Hz, with the octave a phone can play."""
        t = secs(d)
        p = swept(f1 + (f0 - f1) * np.exp(-t / 0.04))
        return fall(rise((np.sin(p) + 0.4 * np.sin(2 * p) * np.exp(-t * 5 / d) + 0.15 * np.sin(3 * p) * np.exp(-t * 9 / d)) * np.exp(-t * 5 / d), up))

    def grain(self, lo, hi, d, up=18):
        """Texture: noise between lo and hi Hz that swells in behind the core."""
        t = secs(d)
        return fall(rise(band(self.r.standard_normal(len(t)), lo, hi) * np.exp(-t * 5 / d), up))

    def crumbs(self, n, start, end, lo, hi):
        """Texture: n little wood taps, thinning out and getting quieter."""
        out = [np.zeros(9)]
        for i in range(n):
            u, f, t = i / max(1, n - 1), self.r.uniform(lo, hi), secs(0.09)
            tap = rise((np.sin(TAU * f * t) + 0.4 * np.sin(TAU * 2.32 * f * t + 1) * np.exp(-t * 60)) * np.exp(-t * 60), 4)
            out.append((start + (end - start) * u ** 1.2 + self.r.uniform(0, 0.012), tap, (1 - 0.7 * u) * self.r.uniform(0.6, 1)))
        return mix(*out)

    def shine(self, f, d, up=8):
        """Texture: one pure high tone, for metal, glass and coins."""
        t = secs(d)
        return fall(rise(np.sin(TAU * f * t) * np.exp(-t * 4.5 / d), up))

    def pad(self, notes, d, up=60):
        """Texture: a held chord that swells and fades."""
        t = secs(d)
        return fall(rise(sum(np.sin(TAU * f * t) + 0.25 * np.sin(TAU * 2 * f * t) for f in notes) * np.exp(-t * 3.2 / d), up), 0.5)

    def tail(self, x, size, top):
        """The room alone: starts 8 ms late and darkens as it goes."""
        t = secs(size)
        room = band(self.r.standard_normal(len(t)), 160, top) * np.exp(-t * 7 / size) + 0.8 * band(self.r.standard_normal(len(t)), 160, top * 0.4) * np.exp(-t * 4.5 / size)
        room = fall(room * np.minimum(1, t / 0.015), 0.4)
        n = len(x) + len(room)
        return np.r_[np.zeros(int(0.008 * SR)), np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(room, n), n)]


# recipes ----------------------------------------------------------------------------
@dataclass
class Polish:
    rise: float  # ms the core takes to come in: 4 to 7 for a knock or a note, 12 for air
    shelf: tuple  # (Hz, dB): how much treble goes above what
    layers: Callable  # Layers -> [(dB under the core, seconds after it, array), ...]
    tail: tuple  # (dB under the core, seconds, top Hz)
    takes: int = 3  # files to take turns; 1 for what never repeats
    under: Optional[tuple] = None  # (pitch, loudness) of the second lower copy; None: as Sounds.luau has it
    core: Optional[Callable] = None  # Clean -> array, for a sound make.py has no recipe for
    style: Optional[str] = None  # the instrument for that; None: the version Nate picked
    trim: float = 0  # dB louder or softer than the sound was
    loop: bool = False  # goes round without a seam, for the middle of a held sound: no tail, no fades
    bass: float = 0  # dB less below about 140 Hz in the core, for one that is too deep


RECIPES: dict = {}
SCENES: dict = {}  # name -> function returning every sound the game asks for, [(seconds, id, pitch, loudness)]
# A pitch may be a function of how many of that sound were heard before, for a row that climbs.


def load():
    """Gathers RECIPES and SCENES of every file in recipes/."""
    import recipes
    if not RECIPES:
        for found in pkgutil.iter_modules(recipes.__path__):
            part = importlib.import_module("recipes." + found.name)
            twice = RECIPES.keys() & part.RECIPES.keys()
            assert not twice, f"{found.name}: {twice} already has a recipe"
            RECIPES.update(part.RECIPES)
            SCENES.update(getattr(part, "SCENES", {}))
    return RECIPES


def game():
    """id -> (volume, under, picked style), read from Sounds.luau."""
    text = open(os.path.join(ROOT, "src/shared/Sounds.luau")).read()
    picks = dict(re.findall(r'^\t(\w+) = "(\w)",$', text, re.M))
    out = {}
    for line in re.findall(r"\{ id = \"\w+\", name = .*volume = .*", text):
        under = re.search(r"under = \{ ([\d.]+), ([\d.]+) \}", line)
        name = re.search(r'id = "(\w+)"', line)[1]
        out[name] = (float(re.search(r"volume = ([\d.]+)", line)[1]), under and (float(under[1]), float(under[2])), picks.get(name, "C"))
    return out


GAME = game()
_cores, _old = {}, {}


def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").astype(float)


def before(name):
    """The sound as the game played it before polishing, second copy and volume included. None: it is new."""
    if name not in _old:
        volume, under, style = GAME[name]
        path = os.path.join(ART, f"{name}_{style}.ogg")
        x = read(path) if os.path.exists(path) else None
        _old[name] = None if x is None else (mix(x, fast(x, under[0]) * under[1]) if under else x) * volume
    return _old[name]


def core(name):
    if name not in _cores:
        p, (_, under, style) = load()[name], GAME[name]
        x = (p.core or make.RECIPES[name])(Clean(p.style or style, name))
        x = x[max(0, np.flatnonzero(np.abs(x) > np.abs(x).max() * 0.004)[0] - 20):]
        x = shelf(band(np.pad(x, (0, 800)), 30, 15000), *p.shelf)
        x = shelf(x, 140, -p.bass) * 10 ** (-p.bass / 20)
        under = p.under or under
        x = mix(x, fast(x, under[0]) * under[1]) if under else x
        _cores[name] = x if p.loop else fall(rise(x, p.rise), 0.3)
    return _cores[name]


STEPS = ["Core", "+ Body", "+ Grain", "+ Tail"]


def seamless(x, part=0.2):
    """The end melts into the start, so it can go round."""
    n = int(len(x) * part)
    turn = np.linspace(0, np.pi / 2, n)
    y = x[:len(x) - n].copy()
    y[:n] = y[:n] * np.sin(turn) + x[len(x) - n:] * np.cos(turn)
    return y


def stack(name, take=0, steps=None):
    """The polished sound at its level in the game with Sound effects at 100%. `steps`: only the first so many layers."""
    p, c = load()[name], core(name)
    kit, level, out = Layers(name, take), rms(c), [c]
    for db, at, x in p.layers(kit):
        out.append((at, x, level / rms(x) * 10 ** (db / 20)))
    whole = mix(*out)
    tail = kit.tail(whole, *p.tail[1:])
    full = whole if p.loop else mix(whole, tail * (level / rms(tail) * 10 ** (p.tail[0] / 20)))
    was = before(name)
    aim = loud(was) if was is not None else -15 + 20 * np.log10(GAME[name][0])
    y = full if steps is None or steps > len(out) else mix(*out[:steps])
    if p.loop:
        full = y = seamless(y[:len(c)])
    y = y * 10 ** ((aim - 0.8 + p.trim - loud(full)) / 20)
    if p.loop:
        return y
    return fall(y[:np.flatnonzero(np.abs(y) > np.abs(y).max() * 0.0008)[-1] + 1], 0.12)


def heard(events):
    """What is left of a scene once the game's SoundMix has thinned it out. Needs lune."""
    events = sorted(events, key=lambda e: e[0])
    if not shutil.which("lune"):
        sys.exit("lune is missing: it runs src/shared/SoundMix.luau. .github/workflows/checks.yml shows where to get it")
    with tempfile.TemporaryDirectory() as folder:
        ask, answer = os.path.join(folder, "in.json"), os.path.join(folder, "out.json")
        json.dump([[t, name, 0.3] for t, name, *_ in events], open(ask, "w"))
        subprocess.run(["lune", "run", "tools/sounds/mix", ask, answer], cwd=ROOT, check=True)
        shares = json.load(open(answer))
    out, count = [], {}
    for (t, name, pitch, gain), share in zip(events, shares):
        if share:
            n = count[name] = count.get(name, -1) + 1
            out.append((t, name, pitch(n) if callable(pitch) else pitch, gain * share))
    return out


def asked(events):
    """The same scene with nothing left out, as the game played it before."""
    count, out = {}, []
    for t, name, pitch, gain in sorted(events, key=lambda e: e[0]):
        n = count[name] = count.get(name, -1) + 1
        out.append((t, name, pitch(n) if callable(pitch) else pitch, gain))
    return out


def write(name):
    """Files are drawn so that the volume in Sounds.luau gives the right loudness."""
    volume, rows = GAME[name][0], []
    for take in range(load()[name].takes):
        x = stack(name, take) / volume / LIFT
        top = np.max(np.abs(x))
        assert top < 1, f"{name}: {top:.2f} is over full scale. Raise its volume in Sounds.luau or lower `trim`"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact",
                        "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "5", os.path.join(ART, f"{name}_P{take + 1}.ogg")],
                       input=(x * 32767).astype("<i2").tobytes(), check=True)
        rows.append(f"{len(x) / SR:.2f}s peak {top:.2f}")
    return f"{name.ljust(18)} {', '.join(rows)}"


if __name__ == "__main__":
    for name in sys.argv[1:] or load():
        print(write(name))
