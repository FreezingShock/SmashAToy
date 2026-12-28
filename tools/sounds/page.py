"""Makes the web page for listening to the sounds and choosing them without Studio.

  lune run tools/sounds/list /tmp/sounds.json && python3 tools/sounds/page.py /tmp/sounds.json <out folder>

Each group's clips go in one .mp3 beside index.html, cut up by the page. The choices come out as the
same text the picker in Studio takes.
"""
import json, os, subprocess, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "..", "..", "art", "sounds")
SR, REST = 44100, 0.12  # quiet between clips, so an mp3's small shift never cuts one


def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "s16le", "-ac", "1", "-ar", str(SR), "-"], capture_output=True, check=True)
    return np.frombuffer(raw.stdout, "<i2")


groups, out = json.load(open(sys.argv[1])), sys.argv[2]
os.makedirs(out, exist_ok=True)
for group in groups:
    parts, at = [np.zeros(int(SR * REST), "<i2")], REST
    for sound in group["list"]:
        sound["at"] = {}
        for key in "ABCD":
            clip = read(os.path.join(ART, f"{sound['id']}_{key}.ogg"))
            sound["at"][key] = [round(at, 4), round(len(clip) / SR, 4)]
            parts += [clip, np.zeros(int(SR * REST), "<i2")]
            at += len(clip) / SR + int(SR * REST) / SR
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-b:a", "96k", os.path.join(out, group["id"] + ".mp3")],
                   input=np.concatenate(parts).tobytes(), check=True)
page = open(os.path.join(HERE, "page.html")).read().replace("/*DATA*/[]", json.dumps(groups))
open(os.path.join(out, "index.html"), "w").write(page)
