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


def piano(midi, hold, vel):
    """A soft upright piano: strings a little sharp in their overtones, felt on the hammers."""
    t, f = secs(hold + 0.4), hz(midi)
    out = np.zeros((len(t), 2))
    for k in range(1, 13):
        fk = f * k * np.sqrt(1 + 0.0004 * k * k)
        if fk > 7000:
            break
        gain = np.exp(-(k - 1) * (0.75 - 0.3 * vel)) * np.exp(-t * (0.7 + 0.45 * k + f / 700))
        out[:, 0] += gain * np.sin(TAU * fk * t)
        out[:, 1] += gain * np.sin(TAU * fk * 1.0007 * t + 0.4)
    knock = band(np.random.default_rng(int(midi)).standard_normal(len(t)), 200, 1400) * np.exp(-t * 90) * 0.08
    return (out + knock[:, None]) * (envelope(t, hold, 0.003, 0.4) * vel)[:, None]


def reed(midi, hold, vel):
    """A breathy tenor: hollow, with air round the note and a slow wide vibrato at its end."""
    t, f = secs(hold + 0.22), hz(midi)
    wobble = 0.009 * np.clip((t - 0.35) / 0.6, 0, 1) * np.sin(TAU * 4.7 * t) - 0.02 * np.exp(-t * 16)
    phase = TAU * np.cumsum(f * (1 + wobble)) / SR
    weights = (1, 0.55, 0.62, 0.3, 0.26, 0.12, 0.1, 0.05)
    out = sum(w * np.sin(k * phase + k) / (1 + (f * k / 1900) ** 2) for k, w in enumerate(weights, 1))
    air = band(np.random.default_rng(int(midi)).standard_normal(len(t)), 700, 4500) * (0.05 + 0.12 * np.exp(-t * 9))
    return stereo((out * 0.75 + air) * envelope(t, hold, 0.06, 0.22) * vel)


def guitar(midi, hold, vel):
    """Nylon strings, plucked with the thumb: each overtone dies in its own time."""
    hold += 0.35
    t, f = secs(hold + 0.25), hz(midi)
    out = np.zeros(len(t))
    for k in range(1, 15):
        if f * k > 6000:
            break
        out += np.sin(np.pi * k * 0.22) / k * np.sin(TAU * f * k * t) * np.exp(-t * (1.6 + 0.9 * k + f / 500))
    thumb = band(np.random.default_rng(int(midi)).standard_normal(len(t)), 300, 2500) * np.exp(-t * 140) * 0.12
    return stereo((out * 1.7 + thumb) * envelope(t, hold, 0.002, 0.25) * vel)


def whistle(midi, hold, vel):
    """Somebody whistling to themselves."""
    t, f = secs(hold + 0.14), hz(midi)
    wobble = 0.007 * np.clip((t - 0.15) / 0.3, 0, 1) * np.sin(TAU * 5.6 * t) - 0.03 * np.exp(-t * 30)
    phase = TAU * np.cumsum(f * (1 + wobble)) / SR
    air = band(np.random.default_rng(int(midi)).standard_normal(len(t)), f * 0.8, min(f * 1.25, 9000)) * 0.12
    return stereo((np.sin(phase) + 0.05 * np.sin(2 * phase) + air) * envelope(t, hold, 0.05, 0.14) * vel * 0.8)


def flute(midi, hold, vel):
    """A wooden flute, more breath at the start of each note."""
    t, f = secs(hold + 0.18), hz(midi)
    shake = np.clip((t - 0.25) / 0.5, 0, 1) * np.sin(TAU * 5 * t)
    phase = TAU * np.cumsum(f * (1 + 0.003 * shake)) / SR
    air = band(np.random.default_rng(int(midi)).standard_normal(len(t)), 1200, 6000) * (0.05 + 0.2 * np.exp(-t * 18))
    tone = np.sin(phase) + 0.38 * np.sin(2 * phase) + 0.14 * np.sin(3 * phase) + 0.04 * np.sin(4 * phase)
    return stereo((tone * (1 + 0.1 * shake) + air) * envelope(t, hold, 0.045, 0.18) * vel * 0.8)


def celesta(midi, hold, vel):
    """A music box: small bright bars that ring on."""
    t, f = secs(1.6), hz(midi)
    out = sum(g * np.sin(TAU * f * r * t) * np.exp(-t * d) for r, g, d in ((1, 1, 2.6), (2, 0.35, 4), (4.1, 0.28, 9), (6.7, 0.08, 20)) if f * r < 14000)
    return stereo(out * envelope(t, 1.2, 0.002, 0.4) * vel)


def organ(midi, hold, vel):
    """Drawbars through a turning speaker, with a click as the key goes down."""
    t, f = secs(hold + 0.06), hz(midi)
    turn = np.sin(TAU * 6.1 * t + midi)
    w = TAU * f * t + 0.12 * turn
    bars = ((0.5, 0.7), (1, 1), (1.5, 0.55), (2, 0.35), (3, 0.14), (4, 0.1))
    out = sum(g * np.sin(r * w) for r, g in bars) * 0.5
    click = np.sin(TAU * f * 6 * t) * np.exp(-t * 170) * 0.22 * vel + 0.13 * np.sin(3 * w) * np.exp(-t * 9)
    return stereo((out + click) * (1 + 0.16 * turn), (out + click) * (1 - 0.16 * turn)) * (envelope(t, hold, 0.004, 0.06) * vel)[:, None]


def marimba(midi, hold, vel):
    """Wooden bars and a soft mallet. Short and round."""
    t, f = secs(0.75), hz(midi)
    out = np.sin(TAU * f * t) * np.exp(-t * (4.5 + f / 260)) + 0.3 * vel * np.sin(TAU * 3.93 * f * t) * np.exp(-t * 20) * (f * 3.93 < 14000)
    tap = band(np.random.default_rng(int(midi)).standard_normal(len(t)), 500, 3000) * np.exp(-t * 160) * 0.15
    return stereo((out + tap) * envelope(t, 0.5, 0.002, 0.25) * vel)


def mute(midi, hold, vel):
    """Guitar strings damped with the side of the hand."""
    t, f = secs(0.3), hz(midi)
    out = sum(np.sin(np.pi * k * 0.3) / k * np.sin(TAU * f * k * t) * np.exp(-t * (13 + 5 * k)) for k in range(1, 10))
    return stereo(out * 1.6 * envelope(t, 0.2, 0.002, 0.1) * vel)


def poly(midi, hold, vel):
    """A soft synth stab: two saws whose top shuts quickly."""
    t, f = secs(hold + 0.12), hz(midi)
    out = np.zeros((len(t), 2))
    for k in range(1, 16):
        if f * k > 6000:
            break
        gain = np.exp(-t * k * 1.5) / k / (1 + (f * k / 2400) ** 2)
        for side, cents in ((0, -6), (1, 6)):
            out[:, side] += gain * np.sin(TAU * f * k * 2 ** (cents / 1200) * t + k)
    return out * (envelope(t, hold, 0.005, 0.12) * vel)[:, None]


def square(midi, hold, vel):
    """A round, cheerful square lead with a little vibrato."""
    t, f = secs(hold + 0.08), hz(midi)
    phase = TAU * np.cumsum(f * (1 + 0.005 * np.clip((t - 0.2) / 0.2, 0, 1) * np.sin(TAU * 5.5 * t))) / SR
    out = sum(np.sin(k * phase) / k / (1 + (f * k / 1700) ** 2) for k in (1, 3, 5, 7, 9) if f * k < 9000)
    return stereo(out * envelope(t, hold, 0.008, 0.08) * (0.7 + 0.3 * np.exp(-t * 6)) * vel)


def synbass(midi, hold, vel):
    """A plucky synth bass: a square whose top shuts at once."""
    t, f = secs(hold + 0.05), hz(midi)
    out = sum(np.sin(TAU * f * k * t) / k * np.exp(-t * (k - 1) * 3.5) for k in range(1, 12) if k % 2 or k == 2)
    return stereo(np.tanh(1.2 * out) * np.exp(-t * 1.2) * envelope(t, hold, 0.004, 0.05) * vel)


PITCHED = {f.__name__: f for f in (keys, pad, bass, vibes, horn, glass, chip, piano, reed, guitar, whistle, flute, celesta, organ, marimba, mute, poly, square, synbass)}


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
    if kind == "snap":  # fingers
        t = secs(0.16)
        return stereo((band(noise(t), 1500, 4200) * np.exp(-t * 55) + 0.35 * np.sin(TAU * 2100 * t) * np.exp(-t * 90)) * envelope(t, 0.1, 0.001, 0.06))
    if kind == "clap":  # a few hands, not quite together
        t = secs(0.24)
        hands = sum(np.where(t > at, np.exp(-(t - at) * 60), 0) for at in (0, 0.009, 0.021))
        return stereo(band(noise(t), 900, 3800) * hands * envelope(t, 0.15, 0.001, 0.09) * 0.5)
    if kind in ("conga", "tumba", "slap"):
        t = secs(0.36)
        f, d = {"conga": (262, 15), "tumba": (176, 11), "slap": (330, 34)}[kind]
        skin = np.sin(TAU * np.cumsum(f * (1 + 0.14 * np.exp(-t * 50))) / SR) * np.exp(-t * d)
        return stereo((skin + band(noise(t), 500, 3500) * np.exp(-t * 110) * (1.1 if kind == "slap" else 0.3)) * envelope(t, 0.25, 0.001, 0.1) * 0.7)
    if kind == "clave":
        t = secs(0.12)
        return stereo(np.sin(TAU * 1180 * t) * np.exp(-t * 48) * envelope(t, 0.08, 0.0006, 0.04) * 0.6)
    if kind == "tick":  # a cymbal's edge, tiny
        t = secs(0.4)
        return stereo((band(noise(t), 7000, 12000) * 0.5 + np.sin(TAU * 5230 * t) * 0.3) * np.exp(-t * 13) * envelope(t, 0.3, 0.001, 0.1))
    raise ValueError(kind)
