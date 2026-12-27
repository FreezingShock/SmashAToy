"""A new video in two commands. The script is shown first; nothing is voiced or cut until it is approved.

    python tools/film/make.py script <id>              the whole script, what must be filmed, and an approval code
    python tools/film/make.py build <id> --ok <code>   voices the new lines, cuts, writes the cover and captions
    python tools/film/make.py script <id> <id> ...     a batch: every script, and one code for all of them
    python tools/film/make.py build <id> <id> ... --ok <code> --start 2026-01-05
                                                       builds the batch and writes queue.csv, one video a day
    python tools/film/make.py setup --takes D:/takes --voices D:/voices --clips D:/clips --voice-python D:/v/env/Scripts/python.exe

<id> is a file in videos/. `setup` is run once on a computer and remembered in film/paths.json."""
import argparse, csv, datetime, hashlib, json, os, re, subprocess, sys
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


def batch_code(specs):
    """One video keeps its own code; a batch has one for all of its scripts."""
    return code(specs[0]) if len(specs) == 1 else code(specs)


def queue(specs, start, folder):
    """queue.csv in the clips folder: one video a day from `start`, with everything to paste into each app."""
    path = Path(folder) / "queue.csv"
    path.parent.mkdir(parents=True, exist_ok=True)
    # utf-8-sig so that Excel shows the emojis
    with path.open("w", newline="", encoding="utf-8-sig") as out:
        rows = csv.writer(out)
        rows.writerow(["date", "video", "cover", "tiktok", "instagram", "youtube_title", "youtube_description"])
        for day, spec in enumerate(specs):
            text, tube = spec["captions"], spec["captions"]["youtube"]
            rows.writerow([start + datetime.timedelta(days=day), f"{spec['id']}/video.mp4", f"{spec['id']}/cover.jpg",
                           text["tiktok"], text["instagram"], tube["title"], tube["description"]])
    return path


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
    about = {shot: seen["about"] for shot, seen in pictured().items()}
    said = dict(voice.lines(spec))
    plain = lambda text: voice.spoken(text) if text else ""
    out = [f"**{spec['title']}** (`{spec['id']}`, music: {spec.get('music', 'none')})", "",
           *([f"**Opening words on screen:** {plain(spec['hook'])}", f"**She says:** \"{said['hook']}\"", ""] if spec.get("hook") else []),
           "| # | What you see | She says | Also on screen |", "|---|---|---|---|"]
    for i, cut in enumerate(spec["cuts"], 1):
        seen = about.get(cut.get("shot"), cut.get("film") or cut.get("take", "?"))
        extra = [f"item card: {cut['card']['title']}" if cut.get("card") else "", "game logo" if cut.get("title") else "",
                 "coin counter" if cut.get("counter") else "", f"banner: {cut['ribbon']['text']}" if cut.get("ribbon") else ""]
        extra.append(f"big words: {plain(cut['plate'])}" if cut.get("plate") else "")
        words = said.get(f"{i:02}", "(same line)" if cut.get("more") else "")
        out.append(f"| {i} | {seen} | {words} | {', '.join(x for x in extra if x)} |")
    if spec.get("headline"):
        first = f", after the logo over the first {spec['title_for']:g} s" if spec.get("title_for") else ""
        out += ["", f"**Headline{first}:** {plain(spec['headline'])}"]
    if spec.get("outro"):
        card = " / ".join(plain(spec["outro"][k]) for k in ("line", "sub") if spec["outro"].get(k))
        out += ["", f"**Ending on screen:** {card}", f"**She says:** \"{said['outro']}\"" if "outro" in said else "(silent)"]
    out += ["", f"**Cover:** {plain(spec['cover'].get('text'))} / {plain(spec['cover'].get('tag'))}", "", "**Captions**"]
    tube = spec["captions"]["youtube"]
    for app, text in (("TikTok", spec["captions"]["tiktok"]), ("Instagram", spec["captions"]["instagram"]), ("YouTube", tube["title"] + "\n" + tube["description"])):
        out += [f"{app}:", "```", text, "```"]
    return "\n".join(out)


def faults(spec):
    lines = [t for n, t in voice.lines(spec) if n != "outro"]
    return story_faults(spec, lines) + caption_faults(spec) if spec.get("style") == "story" else []


def caption_faults(spec):
    """Each app gets words of its own, so a week of posts does not look like spam. The template of defaults.json is
    only for the older videos. Tag limits: Instagram 5 (its Help Center), TikTok 5 (reported), YouTube shows 3."""
    tube, out = spec["captions"]["youtube"], []
    texts = {"tiktok": spec["captions"]["tiktok"], "instagram": spec["captions"]["instagram"], "youtube": tube["description"]}
    if texts["tiktok"].startswith(voice.shared()["headline"]):
        return ["write its own `captions`: tiktok, instagram, youtube title and description"]
    for app, text in texts.items():
        if "Smash a Toy" not in text or "Roblox" not in text:
            out.append(f"the {app} caption does not name Smash a Toy and Roblox, so nobody can search for it")
        if "?" not in text:
            out.append(f"the {app} caption asks nothing to comment on")
        if text.count("#") > (3 if app == "youtube" else 5):
            out.append(f"the {app} caption has {text.count('#')} hashtags")
    if len(tube["title"]) > 70:
        out.append(f"the YouTube title has {len(tube['title'])} characters; 70 at most, or phones cut it")
    if len({opening(t) for t in (*texts.values(), tube["title"])}) < 4:
        out.append("two apps open with the same words")
    return out


def opening(text):
    return " ".join(re.findall(r"[a-z']+", text.lower())[:4])


PACE = 3.6  # words a second, measured on the velvet voice


def story_faults(spec, lines):
    """What makes a story slow or unclear. The numbers come from docs/reference/short-videos.md."""
    out, count = [], sum(len(t.split()) for t in lines)
    if spec.get("hook"):
        out.append("a story has no `hook`: its first line is the hook")
    if len(lines[0].split()) > 10:
        out.append(f"the first line has {len(lines[0].split())} words; 10 at most")
    if spec.get("voice") != "none" and not 15 <= count <= 110:
        out.append(f"{count} words; a story has 15 to 110 (about {count / PACE:.0f} seconds now)")
    if not any("?" in t for t in lines[-2:]):
        out.append("it does not end on a question")
    spoken_ = dict(voice.lines(spec))
    shown = []
    for i, cut in enumerate(spec["cuts"], 1):
        if cut.get("more"):
            shown[-1][1] += 1
        else:
            shown.append([i, 1])
    for i, pictures in shown:
        seconds = len(spoken_.get(f"{i:02}", "").split()) / PACE
        if seconds / pictures > 3.2:
            out.append(f"cut {i} would stand still for {seconds / pictures:.1f} s; give its line another picture with \"more\"")
    return out


# What a line can name, and the Tools.luau id whose picture has to be up while it is said.
WEAPONS = {"fists": "fists", "hammer": "hammer", "nunchucks": "nunchucks", "bat": "bat", "drill": "drill", "buzz saw": "saw", "blaster": "blaster",
           "boom bundle": "dynamite", "anvil": "anvil", "zap rod": "zapper", "chompers": "chompers", "disc": "disc", "rocket": "rocket",
           "black hole": "blackhole", "nuke": "nuke"}
# Words a line can use that only mean something if the shot is of that thing: word, then what the shot's `about` says.
PLACES = {"claw": "claw", "sell": "sold|sell", "toy drop": "Toy Drop", "rebirth": "rebirth"}
# The game's own words, each with words that would explain it to somebody who has never played.
TERMS = {"rebirth": "start over|again|stars", "frenzy": "faster|double|extra|more", "colossal": "huge|giant|biggest", "inked": "outline|drawn|lines",
         "inky": "outline|drawn|lines", "gold core": "coins|worth|money", "toy drop": "peg|ball|falls|machine", "toy cannon": "shoot|fire|blast",
         "keeper": "keep|saved", "codex": "book|collect", "charm": "luck|boost|power|help", "trait": "rare|extra|special"}


def said_in(words, text):
    return re.search(rf"\b(?:{words})s?\b", text, re.I)


def pictured():
    """What each filmed shot has in it: its weapon and toy, where FilmShots names them, and what it is about."""
    text = (ROOT / "src/shared/FilmShots.luau").read_text(encoding="utf-8")
    out = {}
    for block in re.split(r'^(?=\t(?:\w+|\["[^"]+"\]) = \{ about)', text, flags=re.M)[1:]:
        name = re.match(r'\t(?:(\w+)|\["([^"]+)"\])', block)
        tool, toy = re.search(r'\btool = "(\w+)"', block), re.search(r'\btoy = \{ id = "(\w+)"', block)
        out[name[1] or name[2]] = {"tool": tool and tool[1], "toy": toy and toy[1], "about": re.search(r'about = "([^"]*)"', block)[1]}
    # the one-line shots: hit("about", toy, "tool", seconds)
    for name, about, toy, tool in re.findall(r'^\t(\w+) = (?:hit|rung)\("([^"]*)", (.*?), "(\w+)", ', text, flags=re.M):
        toy = re.search(r'id = "(\w+)"', toy)
        out[name] = {"tool": tool, "toy": toy and toy[1], "about": about}
    return out


def untitled(spec):
    """A headline up from the first frame tells somebody scrolling past what this is."""
    words = len(re.sub(r"[*|]", " ", spec.get("headline") or "").split())
    if spec.get("style") != "story" or 3 <= words <= 8:
        return []
    return [f"the headline has {words} words; use 4 to 8" if words else "no `headline`: nobody scrolling past knows what this is"]


def unclear(spec):
    """Where the words and the picture part ways, or a game word goes by unexplained. Only warnings: read each."""
    if spec.get("style") != "story":
        return []
    in_shot, out = pictured(), []
    toys = {t["name"]: p.stem for p in (ROOT / "src/shared/Toys").glob("*.json") for t in [json.loads(p.read_text(encoding="utf-8"))]}
    groups = []  # each line with every picture it is said over
    for n, cut in enumerate(spec["cuts"], 1):
        if cut.get("more") and groups:
            groups[-1][1].append(in_shot.get(cut.get("shot"), {}))
        else:
            groups.append([n, [in_shot.get(cut.get("shot"), {})]])
    spoken_, told = dict(voice.lines(spec)), set()
    for i, (n, seen) in enumerate(groups):
        line = voice.spoken(spoken_.get(f"{n:02}", ""))
        tools = {s.get("tool") for s in seen} - {None}
        for word, tool in WEAPONS.items():
            if tools and said_in(word, line) and tool not in tools:
                out.append(f'cut {n} says "{word}" over the {", ".join(sorted(tools))}')
        shown = {s.get("toy") for s in seen} - {None}
        for name, toy in toys.items():
            if shown and said_in(re.escape(name), line) and toy not in shown:
                out.append(f'cut {n} names {name} over another toy')
        for word, about in PLACES.items():
            known = [s["about"] for s in seen if s.get("about")]
            if known and said_in(word, line) and not any(re.search(about, a, re.I) for a in known):
                out.append(f'cut {n} says "{word}" and the picture is something else')
        after = voice.spoken(spoken_.get(f"{groups[i + 1][0]:02}", "")) if i + 1 < len(groups) else ""
        for word, explained in TERMS.items():
            if word not in told and said_in(word, line):
                told.add(word)
                if not said_in(explained, f"{line} {after}"):
                    out.append(f'cut {n} says "{word}" and never says what it is')
    return out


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


def build(found, ok, start=None):
    """Every check runs on every video before the first one is voiced, so a batch does not stop halfway."""
    at = paths()
    specs = [spec for _, spec in found]
    if ok != batch_code(specs):
        names = " ".join(s["id"] for s in specs)
        raise SystemExit(f"not approved: show `make.py script {names}` to the user, then use the code it prints ({'it changed since' if ok else 'none given'})")
    for spec in specs:
        if faults(spec):
            raise SystemExit(f"{spec['id']}: " + "; ".join(faults(spec)))
    gone = set()
    for spec in specs:
        lacking = missing(spec, at["takes"])
        if lacking is None:
            raise SystemExit(f"no takes folder at {at['takes']}; run `make.py setup --takes <folder>`")
        gone.update(lacking)
    if gone:
        raise SystemExit(record_steps(sorted(gone)))
    silent = [spec for spec in specs if unvoiced(spec, at["voices"])]
    if silent and not at["voice_python"]:
        raise SystemExit("new lines to voice: run `make.py setup --voice-python <voice folder>/env/Scripts/python.exe` once")
    failed = []
    for path, spec in found:
        if spec in silent:
            subprocess.run([at["voice_python"], str(HERE / "voice.py"), "--out", at["voices"], "--video", spec["id"]], check=True)
        done = subprocess.run([sys.executable, str(HERE / "edit.py"), str(path), "--takes", at["takes"], "--voices", at["voices"], "--out", at["clips"]])
        if done.returncode:
            failed.append(spec["id"])
        else:
            print(f"ready: {Path(at['clips']) / spec['id']} (video.mp4, cover.jpg, captions); copy it and index.json into the gallery folder")
    if failed:
        print(f"CHECK: failed to build: {', '.join(failed)}")
        return 1
    if start:
        print(f"posting queue: {queue(specs, start, at['clips'])}")
    return 0


def main():
    args = argparse.ArgumentParser()
    args.add_argument("what", choices=["script", "build", "setup"])
    args.add_argument("video", nargs="*")
    args.add_argument("--ok", help="the code `script` printed, after the user said yes")
    args.add_argument("--start", type=datetime.date.fromisoformat, help="build: the first day of queue.csv, as YYYY-MM-DD")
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
    found = [video(name) for name in args.video]
    if args.what == "build":
        return build(found, args.ok, args.start)
    gone, checked, broken = set(), True, []
    for _, spec in found:
        print(script(spec, paths()["takes"]) + "\n")
        lacking = missing(spec, paths()["takes"])
        checked = checked and lacking is not None
        gone.update(lacking or [])
        broken += [f"FIX: {spec['id']}: {fault}" for fault in faults(spec)] + [f"WARN: {spec['id']}: {what}" for what in untitled(spec) + unclear(spec)]
    print("Footage: " + ("not checked, no takes folder here" if not checked else record_steps(sorted(gone)) if gone else "all filmed already"))
    for fault in broken:
        print(fault)
    print(f"Approval code: {batch_code([spec for _, spec in found])}")


if __name__ == "__main__":
    sys.exit(main())
