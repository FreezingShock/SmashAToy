"""Builds a page for Nate to judge polished sounds by ear: each scene and sound before and after, alone and in a row.

  python3 tools/sounds/listen.py <out folder> "<title>" <id or scene> ... [--layers id,id]

--layers: sounds whose layers can be added one at a time, for when a sound is off and nobody knows why.
Needs numpy and ffmpeg. Publish index.html, sounds.wav and music.mp3 together.
"""
import argparse, html, json, os, re, subprocess
import numpy as np
from polish import GAME, HERE, QUIET, ROOT, SCENES, SR, STEPS, asked, before, heard, load, stack

args = argparse.ArgumentParser()
args.add_argument("out")
args.add_argument("title")
args.add_argument("names", nargs="+")
args.add_argument("--layers", default="")
args = args.parse_args()
recipes, down = load(), 10 ** (-QUIET / 20)
text = open(os.path.join(ROOT, "src/shared/Sounds.luau")).read()
about = {i: (n, a) for i, n, a in re.findall(r'id = "(\w+)", name = "([^"]*)", about = "([^"]*)"', text)}
gap, at, parts, bank = int(0.1 * SR), int(0.1 * SR), [np.zeros(int(0.1 * SR))], {}


def put(key, x):
    global at
    if key not in bank:
        bank[key] = [round(at / SR, 5), round(len(x) / SR, 5)]
        parts.extend([x, np.zeros(gap)])
        at += len(x) + gap


def both(events, thinned, down=down):
    """The events before and the thinned ones after, takes going round, as [seconds, clip, pitch, loudness]."""
    now, new, turn = [], [], {}
    for t, name, pitch, gain in events:
        if before(name) is not None:
            put(name + ":now", before(name))
            now.append([round(t, 4), name + ":now", round(pitch, 4), round(gain, 4)])
    for t, name, pitch, gain in thinned:
        if name in recipes:
            take = turn[name] = (turn.get(name, -1) + 1) % recipes[name].takes
            clip = f"{name}:new{take}"
            put(clip, stack(name, take))
        elif before(name) is not None:
            clip = name + ":now"
        else:
            continue
        new.append([round(t, 4), clip, round(pitch, 4), round(gain * down, 4)])
    return now, new


cards, scenes, layered = [], {}, args.layers.split(",")
for name in args.names:
    if name in SCENES:
        now, new = both(asked(SCENES[name]()), heard(SCENES[name]()))
        scenes[name.replace("_", " ").capitalize()] = {"now": now, "new": new}
        continue
    p = recipes[name]
    assert name in GAME, f"{name} has no line in Sounds.luau"
    times = [(i * 0.5, name, r, 1) for i, r in enumerate((1, 0.97, 1.03, 0.985) if p.takes > 1 else (1, 1))]
    now, new = both(times, times, 1)
    card = {"id": name, "name": about[name][0], "what": about[name][1], "old": bool(now), "g": 1, "rows": [now, new]}
    if name in layered:
        for i in range(1, len(STEPS)):
            put(f"{name}:step{i}", stack(name, 0, i))
        card["steps"] = [f"{name}:step{i}" for i in range(1, len(STEPS))] + [name + ":new0"]
    cards.append(card)

os.makedirs(args.out, exist_ok=True)
raw = np.concatenate(parts)
assert np.abs(raw).max() < 1, "a sound is over full scale"


def ffmpeg(*rest, **more): subprocess.run(["ffmpeg", "-v", "error", "-y", *rest], check=True, **more)


ffmpeg("-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", os.path.join(args.out, "sounds.wav"), input=(raw * 32767).astype("<i2").tobytes())
ffmpeg("-ss", "40", "-t", "16", "-i", os.path.join(ROOT, "art/music/loose_change.ogg"), "-ac", "1", "-b:a", "112k", os.path.join(args.out, "music.mp3"))
data = json.dumps({"clips": bank, "cards": cards, "scenes": scenes}).replace("</", "<\\/")
page = open(os.path.join(HERE, "listen.html")).read()
for mark, value in (("/*DATA*/", data), ("/*TITLE*/", html.escape(args.title)), ("/*KEY*/", re.sub(r"\W+", "-", args.title.lower())),
                    ("/*INTRO*/", "Orange is how it sounded before, blue is polished. Scenes play at the volume a new player hears; single sounds play before and after equally loud.")):
    page = page.replace(mark, value)
open(os.path.join(args.out, "index.html"), "w").write(page)
print(f"{args.out}: {len(cards)} sounds, {len(scenes)} scenes, {at / SR:.0f} s of audio")
