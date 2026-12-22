"""The instruments. Every one is worked out from sines and noise, so nothing here is sampled or borrowed.

A pitched instrument takes (midi note, seconds held, loudness 0 to 1) and gives a stereo array.
"""
import functools
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
TAU = 2 * np.pi


def hz(midi): return 440.0 * 2 ** ((midi - 69) / 12)
def secs(d): return np.arange(int(SR * d)) / SR
def stereo(left, right=None): return np.stack([left, left if right is None else right], 1)


def band(x, lo=None, hi=None, order=2):
    """Keeps lo to hi Hz."""
    if lo:
        x = sosfilt(butter(order, lo, "highpass", fs=SR, output="sos"), x, axis=0)
    if hi:
        x = sosfilt(butter(order, hi, "lowpass", fs=SR, output="sos"), x, axis=0)
    return x


def envelope(t, hold, attack, release):
    """Up over `attack`, held, then down over `release` with a soft landing, so no note clicks."""
    down = np.clip(1 - (t - hold) / release, 0, 1)
    return np.clip(t / attack, 0, 1) ** 1.5 * down ** 2


def keys(midi, hold, vel):
    """An electric piano: a warm body, a bell at the front that grows with loudness."""
    t, f = secs(hold + 0.35), hz(midi)
    w = TAU * f * t
    fade = np.exp(-t * (0.7 + f / 900)) * envelope(t, hold, 0.004, 0.35)
    index = (0.35 + 1.1 * vel) * np.exp(-t * 3.2)
    tine = 0.16 * vel * np.exp(-t * 16) * np.sin(min(14 * TAU * f, TAU * 7000) * t)
    def side(cents):
        d = w * 2 ** (cents / 1200)
        return np.sin(d + index * np.sin(d)) + 0.22 * np.sin(2 * d) * np.exp(-t * 4) + tine
    sway = 0.13 * np.sin(TAU * 4.6 * t)
    return stereo(side(-4) * (1 + sway), side(4) * (1 - sway)) * (fade * vel)[:, None]


def pad(midi, hold, vel):
    """Slow strings: three saws a little out of tune, with the top taken off."""
    t, f = secs(hold + 1.4), hz(midi)
    out = np.zeros((len(t), 2))
    rng = np.random.default_rng(int(midi))
    for cents in (-7, 0, 8):
        for k in range(1, 12):
            if f * k > 3000:
                break
            gain = 1 / k / (1 + (f * k / 750) ** 2)
            for side in (0, 1):
                out[:, side] += gain * np.sin(TAU * f * k * 2 ** ((cents + side * 3) / 1200) * t + rng.uniform(0, TAU))
    breathe = 1 + 0.12 * np.sin(TAU * 0.23 * t + midi)
    return out * (envelope(t, hold, min(0.9, hold / 2), 1.4) * breathe * vel * 0.4)[:, None]


def bass(midi, hold, vel):
    """A round plucked bass that dies away like a string."""
    t, f = secs(hold + 0.09), hz(midi)
    phase = TAU * np.cumsum(f * (1 - 0.018 * np.exp(-t * 45))) / SR
    body = np.sin(phase) + 0.42 * np.sin(2 * phase) * np.exp(-t * 3) + 0.2 * np.sin(3 * phase) * np.exp(-t * 6) + 0.1 * np.sin(5 * phase) * np.exp(-t * 14)
    return stereo(np.tanh(1.3 * body) * np.exp(-t * 1.5) * envelope(t, hold, 0.006, 0.09) * vel)


def vibes(midi, hold, vel):
    """A vibraphone with its fan turning. It rings on past the note."""
    hold += 0.9
    t, f = secs(hold + 0.5), hz(midi)
    w = TAU * f * t
    tone = np.sin(w) * np.exp(-t * 1.5) + 0.3 * vel * np.sin(4 * w) * np.exp(-t * 6) + 0.08 * vel * np.sin(9.9 * w) * np.exp(-t * 30) * (f * 9.9 < 15000)
    fan = np.sin(TAU * 5.1 * t)
    return stereo(tone * (0.85 + 0.15 * fan), tone * (0.85 - 0.15 * fan)) * (envelope(t, hold, 0.003, 0.5) * vel)[:, None]


def horn(midi, hold, vel):
    """A muted synth horn: soft start, and vibrato that arrives late."""
    t, f = secs(hold + 0.16), hz(midi)
    wobble = 0.0055 * np.clip((t - 0.28) / 0.4, 0, 1) * np.sin(TAU * 5.2 * t)
    scoop = -0.012 * np.exp(-t * 28)
    phase = TAU * np.cumsum(f * (1 + wobble + scoop)) / SR
    bright = 0.55 + 0.45 * np.exp(-t * 2.5)
    out = sum(np.sin(k * phase) / k ** 1.25 * bright ** (k - 1) / (1 + (f * k / 1500) ** 2) for k in range(1, 9))
    air = band(np.random.default_rng(int(midi)).standard_normal(len(t)), 900, 3200) * 0.02
    return stereo((out + air) * envelope(t, hold, 0.035, 0.16) * vel * 0.9)


def glass(midi, hold, vel):
    """A round synth lead, between a flute and a soft square."""
    t, f = secs(hold + 0.25), hz(midi)
    phase = TAU * np.cumsum(f * (1 + 0.004 * np.clip((t - 0.2) / 0.4, 0, 1) * np.sin(TAU * 4.8 * t))) / SR
    def side(p): return np.sin(phase) + 0.17 * np.sin(3 * phase + p) + 0.06 * np.sin(5 * phase) + 0.12 * np.sin(2 * phase + p)
    return stereo(side(0), side(0.8)) * (envelope(t, hold, 0.025, 0.25) * (0.75 + 0.25 * np.exp(-t * 3)) * vel * 0.8)[:, None]


def chip(midi, hold, vel):
    """The arcade in the corner: a short pulse beep with the edges sanded off."""
    t, f = secs(0.5), hz(midi)
    out = sum(np.sin(np.pi * k * 0.25) / k * np.sin(TAU * f * k * t) / (1 + (f * k / 2200) ** 2) for k in range(1, 16) if f * k < 9000)
    return stereo(out * np.exp(-t * 11) * envelope(t, 0.4, 0.003, 0.1) * vel)


PITCHED = {"keys": keys, "pad": pad, "bass": bass, "vibes": vibes, "horn": horn, "glass": glass, "chip": chip}


# drums ------------------------------------------------------------------------------
@functools.lru_cache(None)
def drum(kind, take=0):
    """One hit, at full loudness. `take` makes each of a few hits a little different, like a hand does."""
    rng = np.random.default_rng(sum(map(ord, kind)) * 10 + take)
    def noise(t): return rng.standard_normal(len(t))
    if kind == "kick":
        t = secs(0.32)
        return stereo(np.sin(TAU * np.cumsum(46 + 75 * np.exp(-t * 38)) / SR) * np.exp(-t * 13) * envelope(t, 0.2, 0.002, 0.12))
    if kind == "snare":  # soft, in the middle of the head
        t = secs(0.28)
        wires = band(noise(t), 700, 5200) * np.exp(-t * 22) * 0.55
        return stereo((np.sin(TAU * 188 * t) * np.exp(-t * 26) * 0.6 + wires) * envelope(t, 0.2, 0.001, 0.08))
    if kind == "brush":  # a tap with wires
        t = secs(0.22)
        return stereo(band(noise(t), 900, 6500) * np.exp(-t * 24) * envelope(t, 0.14, 0.004, 0.08) * 0.6)
    if kind == "swirl":  # wires dragged round the head
        t = secs(0.62)
        s = np.sin(np.pi * t / 0.62) ** 2
        n = band(noise(t), 1400, 5200)
        return stereo(n * s * (0.7 + 0.3 * t / 0.62), n * s * (1 - 0.3 * t / 0.62)) * 0.3
    if kind == "rim":
        t = secs(0.09)
        return stereo((np.sin(TAU * 1720 * t) + 0.6 * np.sin(TAU * 2610 * t) + 0.5 * np.sin(TAU * 455 * t)) * np.exp(-t * 75) * envelope(t, 0.05, 0.0006, 0.04) * 0.5)
    if kind == "hat":
        t = secs(0.09)
        return stereo(band(noise(t), 6500, 12500) * np.exp(-t * 65) * envelope(t, 0.05, 0.001, 0.04))
    if kind == "foot":  # the hat shut with the pedal
        t = secs(0.12)
        return stereo(band(noise(t), 3800, 9000) * np.exp(-t * 48) * envelope(t, 0.06, 0.004, 0.06) * 0.9)
    if kind == "shaker":
        t = secs(0.11)
        return stereo(band(noise(t), 4800, 11000) * np.sin(np.pi * t / 0.11) ** 1.5 * 0.7)
    if kind == "ride":
        t = secs(1.1)
        metal = sum(np.sin(TAU * f * (1 + 0.002 * take) * t + i) * np.exp(-t * (3 + i * 0.5)) for i, f in enumerate((2630, 3470, 4210, 5390, 6120, 7480, 8810))) / 7
        wash = band(noise(t), 5000, 11000) * np.exp(-t * 5) * 0.22
        ping = np.sin(TAU * 3120 * t) * np.exp(-t * 26) * 0.35
        return stereo((metal + wash + ping) * envelope(t, 0.7, 0.001, 0.4) * 0.6)
    raise ValueError(kind)
