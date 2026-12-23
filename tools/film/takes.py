"""What was filmed: every take is a video with a .json of the same name beside it, written by record.py.

{"take": "S1-1", "shot": "S1", "slate": 1.52, "crop": [x, y, w, h],
 "marks": [{"name": "hit", "t": 2.31, "value": 45}, ...]}

`slate` is the second at which the magenta screen went away. A mark's `t` counts from there.

    python tools/film/takes.py <takes> <folder>      small copies, to look at and to plan cuts from elsewhere"""
import json, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path


def run(*args):
    done = subprocess.run([str(a) for a in args], capture_output=True)
    if done.returncode:
        raise SystemExit(f"{args[0]} failed: {done.stderr.decode(errors='replace')[-900:]}")
    return done


def probe(path):
    out = json.loads(run("ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", path).stdout)
    video = next(s for s in out["streams"] if s["codec_type"] == "video")
    return {"width": video["width"], "height": video["height"], "seconds": float(out["format"]["duration"]),
            "sound": any(s["codec_type"] == "audio" for s in out["streams"]), "frames": int(video.get("nb_frames", 0))}


def seconds(path):
    return float(run("ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path).stdout)


def magenta(r, g, b):
    return r > 200 and b > 200 and g < 70


def slate(path, rate=60, size=16):
    """(second the slate ends, or None; first frame that shows it). The first time the whole picture is
    that color for a moment: a pink toy in the middle of the screen later on is not a slate."""
    raw = run("ffmpeg", "-v", "error", "-i", path, "-vf", f"fps={rate},scale={size}:{size}:flags=area",
              "-pix_fmt", "rgb24", "-f", "rawvideo", "-").stdout
    step = size * size * 3
    seen = []
    near, far = size // 4, size * 3 // 4
    spots = [(y * size + x) * 3 for y in (near, size // 2, far) for x in (near, size // 2, far)]
    for i in range(len(raw) // step + 1):
        if len(raw) >= (i + 1) * step and all(magenta(*raw[i * step + s:i * step + s + 3]) for s in spots):
            seen.append(i)
        elif len(seen) >= rate // 10:
            break
        else:
            seen = []
    return ((seen[-1] + 1) / rate, seen[0]) if seen else (None, None)


def load(folder):
    out = {}
    for path in sorted(Path(folder).glob("*.json")) if folder else []:
        one = json.loads(path.read_text(encoding="utf-8"))
        if "take" in one and "slate" in one:
            one["file"] = path.with_name(one["file"]) if one.get("file") else path.with_suffix(".mp4")
            out[one["take"]] = one
    return out


def plain(value):
    return f"{value:g}" if isinstance(value, (int, float)) else value


def moment(take, words):
    """"hit-0.4", "hit2+1", "big-0.5" (the hit that broke most, or the finish), "last-1", "phase=carry" (a mark by its
    value), or plain seconds after the slate."""
    if isinstance(words, (int, float)):
        return float(words)
    found = re.fullmatch(r"([a-z]+)(?:=(\w+))?(\d*)\s*([+-]\s*[\d.]+)?", words.strip())
    if not found:
        raise SystemExit(f'cannot read the moment "{words}"')
    name, value, nth, shift = found.groups()
    marks = take["marks"]
    if name == "big":
        chosen = max((m for m in marks if m["name"] == "hit"), key=lambda m: m["value"] or 0, default=None) or next((m for m in marks if m["name"] == "finish"), None)
    elif name == "last":
        chosen = next((m for m in reversed(marks) if m["name"] != "end"), None)
    else:
        same = [m for m in marks if m["name"] == name and value in (None, plain(m.get("value")))]
        chosen = same[int(nth or 1) - 1] if len(same) >= int(nth or 1) else None
    if not chosen:
        raise SystemExit(f'take {take["take"]} has no "{words}"; it has {sorted({m["name"] for m in marks})}')
    return chosen["t"] + float((shift or "0").replace(" ", ""))


def copies(folder, out):
    """Every take at half size. The cuts fall in the same places, so a plan made with these fits the real ones."""
    out.mkdir(parents=True, exist_ok=True)

    def one(take):
        path = take["file"]
        run("ffmpeg", "-v", "error", "-y", "-i", path, "-vf", "scale=540:-2", "-c:v", "libx264", "-preset", "veryfast", "-crf", 26,
            "-c:a", "aac", "-b:a", "96k", out / path.name)
        shutil.copy(path.with_suffix(".json"), out)
        print(path.name, flush=True)
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(one, load(folder).values()))


if __name__ == "__main__":
    copies(Path(sys.argv[1]), Path(sys.argv[2]))
