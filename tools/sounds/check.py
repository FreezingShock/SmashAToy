"""Measures polished sounds, because Claude cannot hear them. Nate's ears still decide.

  python3 tools/sounds/check.py [id or scene ...]      needs numpy and ffmpeg; `pip install scipy mosqito` adds sones

Limits come from the seven sounds Nate approved and the earlier rounds they turned down.
"""
import sys, warnings
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from polish import QUIET, SCENES, SR, before, core, fall, fast, heard, load, loud, mix, stack
warnings.filterwarnings("ignore")
try:
    from mosqito.sq_metrics import loudness_zwtv, sharpness_din_from_loudness
    from scipy.signal import resample_poly
except ImportError:
    loudness_zwtv = None


def env(x, ms=2):
    n = int(SR * ms / 1000)
    return np.sqrt(np.convolve(x ** 2, np.ones(n) / n, "same"))


def attack(x):
    """ms from a tenth to nine tenths of full force."""
    e = env(np.pad(x, 400))
    top = np.argmax(e > 0.9 * e.max())
    return np.argmax(e[:top + 1][::-1] < 0.1 * e.max()) / SR * 1000


def share(x, lo, hi):
    """Part of the energy between lo and hi Hz, in %."""
    s, f = np.abs(np.fft.rfft(np.pad(x, (0, SR)))) ** 2, np.fft.rfftfreq(len(x) + SR, 1 / SR)
    return 100 * s[(f >= lo) & (f < hi)].sum() / s[f > 40].sum()


def color(x):
    x, w = np.pad(x / np.sqrt(np.mean(x ** 2)), (0, SR))[:int(0.4 * SR)], 1024
    s = np.array([np.abs(np.fft.rfft(x[i:i + w] * np.hanning(w))) ** 2 for i in range(0, len(x) - w, 512)])
    edges, f = np.geomspace(60, 8000, 25), np.fft.rfftfreq(w, 1 / SR)
    m = np.array([[r[(f >= a) & (f < max(b, a + 45))].sum() for a, b in zip(edges[:-1], edges[1:])] for r in s])
    return np.maximum(10 * np.log10(m + 1e-9), 10 * np.log10(m.max()) - 50)


def apart(a, b):
    """How different two sounds are in their first 90 ms, in dB, where an ear decides what a sound is."""
    n = int(0.09 * SR)
    return float(np.abs(color(fall(a[:n], 0.2)) - color(fall(b[:n], 0.2))).mean())


def sones(x):
    if loudness_zwtv is None:
        return ""
    y = resample_poly(np.pad(x, (2000, 4000)), 160, 147) * 0.632  # -20 dBFS is 70 dB SPL
    n, spec, _, _ = loudness_zwtv(y, 48000, field_type="free")
    sharp = np.nan_to_num(sharpness_din_from_loudness(n, spec))
    return f", {np.percentile(n[n > 0.05 * n.max()], 95):.1f} sones, sharp {(sharp * n).sum() / n.sum():.2f}"


def row(x):
    e = env(x)
    return f"{len(x) / SR * 1000:5.0f} ms  attack {attack(x):5.1f}  loud {loud(x):6.1f}  bass<140 {share(x, 40, 140):4.0f}%  harsh {share(x, 2000, 5500):4.1f}%  end {20 * np.log10(e[-200:].max() / e.max() + 1e-9):5.0f} dB{sones(x)}"


def sound(name):
    new, old, bad = stack(name), before(name), []
    if load()[name].loop:
        seam = abs(new[0] - new[-1]) / np.abs(np.diff(new)).max()
        return "\n".join([name, "  loop     " + row(new)] + (["  LOOK: a click where it goes round"] if seam > 1 else []))
    e = env(new)
    if attack(new) < 2.4:
        bad.append("starts too suddenly: raise `rise`")
    if e[-200:].max() > e.max() * 0.004:
        bad.append("the end is cut")
    lines = [name]
    if old is not None:
        near, inner = apart(old, new), apart(old, core(name))
        lines += ["  before   " + row(old), "  polished " + row(new), f"  from the old one: core {inner:.1f} dB, whole {near:.1f} dB"]
        if inner > 2.6 or near > 4:
            bad.append("no longer the sound Nate likes: quieter layers, less shelf")
        if share(new, 2000, 5500) > share(old, 2000, 5500) + 1:
            bad.append("harsher than before")
    else:
        lines.append("  new      " + row(new))
    return "\n".join(lines + ["  LOOK: " + b for b in bad])


def play(events, now=False):
    """One recording of [(seconds, id, pitch, loudness)] at the default volume; takes go round."""
    clips, turn, out = {}, {}, [np.zeros(9)]
    for t, name, pitch, gain in events:
        take = turn[name] = (turn.get(name, -1) + 1) % (1 if now or name not in load() else load()[name].takes)
        if (name, take) not in clips:
            clips[name, take] = before(name) if now or name not in load() else stack(name, take)
        out.append((t, fast(clips[name, take], pitch), gain * (1 if now else 10 ** (-QUIET / 20))))
    return mix(*out)


def scene(name):
    wanted = SCENES[name]()
    events = heard(wanted)
    x = play(events)
    e = env(x, 30)
    busiest = max(sum(t <= at < t + 1 for t, *_ in events) for at in (t for t, *_ in events))
    text = f"scene {name}: {len(events)} of {len(wanted)} sounds, at most {busiest} in a second, loudest {loud(x, 0.4):.1f} dB, harsh {share(x, 2000, 5500):.1f}%, peak {np.abs(x).max():.2f}, quietest quarter {20 * np.log10(np.percentile(e, 25) / e.max() + 1e-9):.0f} dB down{sones(x)}"
    return text + ("\n  LOOK: hectic" if busiest > 15 else "") + ("\n  LOOK: clips" if np.abs(x).max() > 0.95 else "")


def job(name): return scene(name) if name in SCENES else sound(name)


if __name__ == "__main__":
    load()
    with ProcessPoolExecutor(4) as pool:
        for text in pool.map(job, sys.argv[1:] or [*load(), *SCENES]):
            print(text)
