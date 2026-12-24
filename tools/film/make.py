"""A new video in two commands. The script is shown first; nothing is voiced or cut until it is approved.

    python tools/film/make.py script <id>              the whole script, what must be filmed, and an approval code
    python tools/film/make.py build <id> --ok <code>   voices the new lines, cuts, writes the cover and captions
    python tools/film/make.py setup --takes D:/takes --voices D:/voices --clips D:/clips --voice-python D:/v/env/Scripts/python.exe

<id> is a file in videos/. `setup` is run once on a computer and remembered in film/paths.json."""
import argparse, hashlib, json, os, re, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE))
import voice

PATHS = ROOT / "film/paths.json"
KEYS = ("takes", "voices", "clips", "voice_python")


def paths():
    found = {"takes": str(ROOT / "film/takes"), "voices": str(ROOT / "film/voices"), "clips": str(ROOT / "film/clips"), "voice_python": None}
    if PATHS.exists():
        found.update(json.loads(PATHS.read_text(encoding="utf-8")))
    for key in KEYS:
        found[key] = os.environ.get(f"FILM_{key.upper()}", found[key])
    return found


def video(name):
    path = HERE / "videos" / f"{name}.json"
    if not path.exists():
        raise SystemExit(f'no video "{name}"; there are {", ".join(sorted(p.stem for p in path.parent.glob("*.json")))}')
    return path, voice.load(path)


def code(spec):
    """Changes whenever a spoken line, a shot, a word on screen or a caption does."""
    return hashlib.sha1(json.dumps(spec, sort_keys=True, ensure_ascii=False).encode()).hexdigest()[:8]


def shots():
    text = (ROOT / "src/shared/FilmShots.luau").read_text(encoding="utf-8")
    return {a or b: about for a, b, about in re.findall(r'^\t(?:(\w+)|\["([^"]+)"\]) = \{ about = "([^"]*)"', text, re.M)}


def filmed(folder):
    """The shots that have a take, or None when there is no takes folder here to look in."""
    if not Path(folder).is_dir():
        return None
    import takes
    return {t["shot"] for t in takes.load(folder).values()}


def missing(spec, folder):
    have = filmed(folder)
    wanted = [c["shot"] for c in spec["cuts"] if c.get("shot")]
    return None if have is None else sorted(set(wanted) - have)


def script(spec, folder):
    """The whole script, as Markdown."""
    about = shots()
    said = dict(voice.lines(spec))
    plain = lambda text: voice.spoken(text) if text else ""
    out = [f"**{spec['title']}** (`{spec['id']}`, music: {spec.get('music', 'none')})", "",
           f"**Opening words on screen:** {plain(spec['hook'])}", f"**She says:** \"{said['hook']}\"", "",
           "| # | What you see | She says | Also on screen |", "|---|---|---|---|"]
    for i, cut in enumerate(spec["cuts"], 1):
        seen = about.get(cut.get("shot"), cut.get("film") or cut.get("take", "?"))
        extra = [f"item card: {cut['card']['title']}" if cut.get("card") else "", "game logo" if cut.get("title") else "",
                 "coin counter" if cut.get("counter") else "", f"banner: {cut['ribbon']['text']}" if cut.get("ribbon") else ""]
        words = said.get(f"{i:02}", "")
        out.append(f"| {i} | {seen} | {words} | {', '.join(x for x in extra if x)} |")
    if spec.get("outro"):
        out += ["", f"**Ending on screen:** {plain(spec['outro']['line'])}", f"**She says:** \"{said['outro']}\""]
    out += ["", f"**Cover:** {plain(spec['cover'].get('text'))} / {plain(spec['cover'].get('tag'))}", "", "**Captions**"]
    tube = spec["captions"]["youtube"]
    for app, text in (("TikTok", spec["captions"]["tiktok"]), ("Instagram", spec["captions"]["instagram"]), ("YouTube", tube["title"] + "\n" + tube["description"])):
        out += [f"{app}:", "```", text, "```"]
    return "\n".join(out)


def faults(spec):
    said = " ".join(t for _, t in voice.lines(spec)[:-1 if spec.get("outro") else None])
    return [] if re.search(r"\bdears?\b", said, re.I) else ['no line before the ending says "dear"']


def record_steps(shots_wanted):
    names = ", ".join(f'"{s}"' for s in shots_wanted)
    return ("Film these first (docs/guides/film.md, part 1): run record.py, then in Studio\n"
            f'    Kit.run({{{{"film", {names}}}}})')


def unvoiced(spec, folder):
    """Lines that have no up-to-date mp3."""
    home = Path(folder) / spec["id"] / spec.get("voice", voice.USUAL)
    book = home / "lines.json"
    had = json.loads(book.read_text(encoding="utf-8")) if book.exists() else {}
    return [n for n, t in voice.lines(spec) if had.get(n) != t or not (home / f"{n}.mp3").exists()]


def build(path, spec, ok):
    at = paths()
    if ok != code(spec):
        raise SystemExit(f"not approved: show `make.py script {spec['id']}` to the user, then use the code it prints ({'it changed since' if ok else 'none given'})")
    if faults(spec):
        raise SystemExit("; ".join(faults(spec)))
    gone = missing(spec, at["takes"])
    if gone is None:
        raise SystemExit(f"no takes folder at {at['takes']}; run `make.py setup --takes <folder>`")
    if gone:
        raise SystemExit(record_steps(gone))
    if unvoiced(spec, at["voices"]):
        if not at["voice_python"]:
            raise SystemExit("new lines to voice: run `make.py setup --voice-python <voice folder>/env/Scripts/python.exe` once")
        subprocess.run([at["voice_python"], str(HERE / "voice.py"), "--out", at["voices"], "--video", spec["id"]], check=True)
    done = subprocess.run([sys.executable, str(HERE / "edit.py"), str(path), "--takes", at["takes"], "--voices", at["voices"], "--out", at["clips"]])
    if not done.returncode:
        print(f"ready: {Path(at['clips']) / spec['id']} (video.mp4, cover.jpg, captions); copy it and index.json into the gallery folder")
    return done.returncode


def main():
    args = argparse.ArgumentParser()
    args.add_argument("what", choices=["script", "build", "setup"])
    args.add_argument("video", nargs="?")
    args.add_argument("--ok", help="the code `script` printed, after the user said yes")
    for key in KEYS:
        args.add_argument("--" + key.replace("_", "-"))
    args = args.parse_args()
    if args.what == "setup":
        new = {k: str(Path(getattr(args, k)).resolve()) for k in KEYS if getattr(args, k)}
        PATHS.parent.mkdir(exist_ok=True)
        old = json.loads(PATHS.read_text(encoding="utf-8")) if PATHS.exists() else {}
        PATHS.write_text(json.dumps({**old, **new}, indent=1), encoding="utf-8")
        return print(json.dumps(paths(), indent=1))
    if not args.video:
        raise SystemExit("which video?")
    path, spec = video(args.video)
    if args.what == "build":
        return build(path, spec, args.ok)
    print(script(spec, paths()["takes"]))
    gone = missing(spec, paths()["takes"])
    print("\nFootage: " + ("not checked, no takes folder here" if gone is None else record_steps(gone) if gone else "all filmed already"))
    for fault in faults(spec):
        print(f"FIX: {fault}")
    print(f"Approval code: {code(spec)}")


if __name__ == "__main__":
    sys.exit(main())
