"""Checks the film tools without Studio, OBS or Windows: a made-up session is split into takes and cut
into a video, and the OBS client talks to a pretend OBS.    python tools/film/check.py"""
import base64, hashlib, io, json, socket, struct, subprocess, sys, tempfile, threading
from datetime import datetime, timezone
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import blocks, draw, edit, make, obs, record, takes, voice

done = 0


def check(ok, what):
    global done
    if not ok:
        raise SystemExit(f"FAILED: {what}")
    done += 1


def pretend(server, password):
    """Enough of obs-websocket to log in and answer one request."""
    link, _ = server.accept()
    head = b""
    while b"\r\n\r\n" not in head:
        head += link.recv(4096)

    def send(message):
        data = json.dumps(message).encode()
        link.sendall(bytes([0x81]) + (bytes([len(data)]) if len(data) < 126 else bytes([126]) + struct.pack(">H", len(data))) + data)

    def get():
        a = link.recv(2)
        size = a[1] & 127
        if size == 126:
            size = struct.unpack(">H", link.recv(2))[0]
        mask = link.recv(4)
        return json.loads(bytes(b ^ mask[i % 4] for i, b in enumerate(link.recv(size))))
    link.sendall(b"HTTP/1.1 101 Switching Protocols\r\n\r\n")
    send({"op": 0, "d": {"authentication": {"challenge": "c", "salt": "s"}}})
    secret = base64.b64encode(hashlib.sha256((password + "s").encode()).digest()).decode()
    good = base64.b64encode(hashlib.sha256((secret + "c").encode()).digest()).decode()
    check(get()["d"]["authentication"] == good, "the login")
    send({"op": 2, "d": {}})
    asked = get()["d"]
    send({"op": 5, "d": {}})
    send({"op": 7, "d": {"requestId": asked["requestId"], "requestStatus": {"result": True, "code": 100}, "responseData": {"long": "x" * 300}}})
    asked = get()["d"]
    send({"op": 7, "d": {"requestId": asked["requestId"], "requestStatus": {"result": False, "code": 207}}})
    asked = get()["d"]
    send({"op": 7, "d": {"requestId": asked["requestId"], "requestStatus": {"result": False, "code": 600, "comment": "no such scene"}}})


def client():
    server = socket.create_server(("127.0.0.1", 0))
    other = threading.Thread(target=pretend, args=(server, "pw"), daemon=True)
    other.start()
    link = obs.Obs("pw", server.getsockname()[1], timeout=5)
    check(link.ask("GetStats")["long"] == "x" * 300, "an answer, past an event")
    try:
        link.ask("GetScene")
        check(False, "a refusal")
    except RuntimeError as why:
        check("no such scene" in str(why), "a refusal says why")


def line(at, text):
    stamp = datetime.fromtimestamp(at, timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3]
    return f"{stamp}Z,1564.478638,25d8,6,Info [FLog::CreatorOutput] [Film] {text}\n"


STORIES = ("never-empty", "not-indoors", "start-over", "rare-hamster", "comeback-bear", "wrong-duck",
           "toaster-dog", "gold-dino", "wanted-a-duck", "wooden-deer", "tortoise-volcano", "loud-bulldog",
           "candy-hydra", "planet-snake", "arcade-ape", "nobody-stopped-me", "six-hits", "pocket-black-hole", "button-helped",
           "sir-quackers", "zombie-toaster", "hiding-inside", "sawing-nothing", "expensive-bang",
           "meet-the-game", "weapon-ladder", "meet-the-toys")


def session(folder):
    """20 seconds with two takes: the magenta screen ends at 4.0 and at 13.0."""
    began = 1_800_000_000.0
    path = folder / "session.mp4"
    takes.run("ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "testsrc2=s=606x1080:r=60:d=20", "-f", "lavfi", "-i", "sine=440:d=20",
              "-vf", "drawbox=c=0xFF00FF:t=fill:enable='between(t,3.6,3.99)+between(t,12.6,12.99)'", "-pix_fmt", "yuv420p", "-c:v", "libx264",
              "-preset", "ultrafast", "-g", 60, "-c:a", "aac", path)
    logs = folder / "logs"
    logs.mkdir()
    log = logs / "0.700_20261223T060000Z_Studio_AB12_last.log"
    log.write_text(line(began - 50, "roll take=OLD-1 shot=S9"))
    tail = record.Log(logs)
    with open(log, "a") as f:
        f.write(line(began + 1.3, "roll take=S2-1 shot=S2") + "something else\n" + line(began + 4.0, "mark take=S2-1 t=0.000 name=start value="))
        f.write(line(began + 5.5, "mark take=S2-1 t=1.500 name=hit value=45") + line(began + 6.5, "mark take=S2-1 t=2.500 name=hit value=90"))
        f.write(line(began + 8.5, "stop take=S2-1") + line(began + 9, "roll take=S5-1 shot=S5") + line(began + 9.5, "drop take=S5-1 why=the toy broke early"))
        f.write(line(began + 10.2, "roll take=S6-1 shot=S6") + line(began + 14, "mark take=S6-1 t=1.000 name=finish value=5000"))
    events = list(tail.lines())
    with open(log, "a") as f:
        f.write(line(began + 18, "stop take=S6-1") + line(began + 18.5, "done takes=2 failed=1"))
    events += list(tail.lines())
    played = record.gather(events)
    check([t["take"] for t in played] == ["S2-1", "S6-1"], "the takes that were finished")
    check(next(v for _, w, v in events if w == "drop")["why"] == "the toy broke early", "why a take was dropped")
    # OBS's clock can be a little off the log's.
    results = record.split(path, began + 0.2, played, folder / "takes")
    check(all(why is None for _, why in results), f"both takes are good: {results}")
    have = takes.load(folder / "takes")
    first = next(t for t in have.values() if t["shot"] == "S2")
    check(abs(first["slate"] - (4.0 - (1.3 - 0.2 - 0.5))) < 1.1, f"the slate of S2 is at {first['slate']}")
    check(takes.moment(first, "hit2-0.5") == 2.0 and takes.moment(first, "big+1") == 3.5 and takes.moment(first, 1) == 1 and takes.moment(first, "hit=90-1") == 1.5, "moments")
    after = takes.run("ffmpeg", "-v", "error", "-ss", first["slate"] + 0.001, "-i", first["file"], "-frames:v", 1, "-vf", "scale=1:1", "-f", "rawvideo", "-pix_fmt", "rgb24", "-").stdout
    check(not takes.magenta(*after), "no magenta after the slate")
    bad = record.split(path, began - 3.4, [dict(played[0], stopped=began + 6.3)], folder / "bad")
    check("magenta" in bad[0][1], "a take without its slate is refused")


def letters():
    for path in (HERE / "videos").glob("*.json"):
        spec = json.loads(path.read_text(encoding="utf-8"))
        for cut in spec["cuts"] if spec.get("format") == "wide" else []:
            check(cut.get("look", "smash") in blocks.LOOKS, f"{path.name}: a look the blocks have")
            for word, _, x, _ in blocks.layout(cut["say"], cut.get("block", 15), 1780)[0] if cut.get("say") else []:
                check(abs(x) < 890 and blocks.word(word, "smash", 8), f"{path.name}: {word} is drawn inside the picture")
    for letter, rows in blocks.GLYPHS.items():
        rows = rows.split()
        check(len(rows) == blocks.TALL and len({len(r) for r in rows}) == 1, f"the block letter {letter} is a full box")


def video(folder):
    spec = {"id": "t", "title": "T", "music": "loose_change", "hook": "a *hook*", "outro": {"line": "soon", "search": "Smash a Toy", "len": 0.6},
            "cuts": [{"shot": "S2", "from": "hit-0.4", "len": 0.9, "in": "whip", "say": "one *two* {nuke}", "title": True},
                     {"shot": "S6", "from": "finish-0.3", "len": 0.9, "in": "flash", "speed": 0.5, "counter": {"to": "finish"}, "ribbon": {"tag": "New", "text": "Toy"}}],
            "captions": {"tiktok": "a", "instagram": "b", "youtube": {"title": "c", "description": "d"}}}
    path = folder / "t.json"
    path.write_text(json.dumps(spec))
    out = folder / "clips"
    told = subprocess.run([sys.executable, HERE / "edit.py", path, "--takes", folder / "takes", "--out", out, "--workers", "2", "--voice", "none"], capture_output=True, text=True)
    check(told.returncode == 0, told.stdout + told.stderr)
    info = json.loads((out / "index.json").read_text())["videos"][0]
    half = 60 / 94 / 2
    check(abs(info["seconds"] - (6 * half + 0.6)) < 0.03, f"cuts sit on half beats: {info['seconds']}")
    for name in ("video.mp4", "preview.mp4", "cover.jpg", "tiktok.txt", "instagram.txt", "youtube.txt"):
        check((out / "t" / name).stat().st_size > 1, name)
    check(Image.open(out / "t/cover.jpg").size == (1080, 1920), "the cover's size")
    page = {"id": "w", "title": "W", "format": "wide", "voice": "none", "outro": None, "captions": None, "badge": False, "music": "loose_change", "draft": True,
            "cuts": [{"shot": "S2", "from": "hit-0.4", "len": 0.9, "say": "*Smash* | toys!", "look": "smash", "block": 22, "title": True}]}
    (folder / "w.json").write_text(json.dumps(page))
    told = subprocess.run([sys.executable, HERE / "edit.py", folder / "w.json", "--takes", folder / "takes", "--out", folder / "page", "--workers", "2"], capture_output=True, text=True)
    check(told.returncode == 0, told.stdout + told.stderr)
    info = takes.probe(folder / "page/w/video.mp4")
    check((info["width"], info["height"]) == (1920, 1080) and not (folder / "page/index.json").exists(), "the game page's video is wide, and not in the apps' list")
    (out / "undated").mkdir()
    (out / "undated/info.json").write_text('{"id": "undated"}')
    edit.index(out)
    check(json.loads((out / "index.json").read_text())["videos"][-1]["id"] == "undated", "a clip without a date goes last in the list")
    check(len(edit.page_faults(dict(page, voice="velvet", hook="x", cuts=[{"say": "50% *off*!"}, {"say": "Free toys"}, {"say": "Sell the parts"}]))) == 4, "what Roblox refuses is found")
    page["draft"] = False
    (folder / "w.json").write_text(json.dumps(page))
    told = subprocess.run([sys.executable, HERE / "edit.py", folder / "w.json", "--takes", folder / "takes", "--out", folder / "page"], capture_output=True, text=True)
    check(told.returncode != 0 and "nothing filmed" in told.stderr, "a tall take is not used in a wide video")


def small(folder):
    """Half-size copies hold the same moments."""
    takes.copies(folder / "takes", folder / "small")
    real, copy = takes.load(folder / "takes"), takes.load(folder / "small")
    check(list(real) == list(copy), "a copy of every take")
    for name in real:
        check(abs(takes.slate(copy[name]["file"])[0] - real[name]["slate"]) < 0.02, f"{name}: the slate ends at the same time in the copy")


def spoken(folder):
    """The same video read aloud (by beeps): the cuts wait for the lines."""
    spec = json.loads((folder / "t.json").read_text())
    said = dict(voice.lines(spec))
    check(said == {"hook": "a hook", "01": "one two", "outro": "soon"}, f"what is said: {said}")
    home = folder / "voices/t/island"
    home.mkdir(parents=True)
    for name in said:
        takes.run("ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "sine=600:d=1.7", "-ar", 48000, home / f"{name}.mp3")
    told = subprocess.run([sys.executable, HERE / "edit.py", folder / "t.json", "--takes", folder / "takes", "--out", folder / "clips", "--workers", "2",
                           "--voices", folder / "voices", "--voice", "island"], capture_output=True, text=True)
    check(told.returncode == 0, told.stdout + told.stderr)
    info = json.loads((folder / "clips/t-island/info.json").read_text())
    check(info["voice"] == "island" and info["seconds"] > 6 * 60 / 94 / 2 + 1.5, f"cuts wait for the voice: {info['seconds']}")


def story(folder):
    """A story: the voice sets the pace, one line can have two pictures, and the captions follow it."""
    spec = {"id": "s", "title": "S", "style": "story", "music": "loose_change", "captions": {"tiktok": "a", "instagram": "b", "youtube": {"title": "c", "description": "d"}},
            "cuts": [{"shot": "S2", "from": "hit-0.4", "len": 1, "say": "this *one* does nothing at all, dear", "plate": "zero"},
                     {"shot": "S6", "from": "finish-0.6", "len": 3, "more": True, "grey": 0.5}, {"shot": "S2", "from": 0, "len": 1, "hold": 0.5, "say": "or does it?"}]}
    path = folder / "s.json"
    path.write_text(json.dumps(spec))
    check([n for n, _ in voice.lines(voice.load(path))] == ["01", "03"], "a cut that goes on with a line has none of its own")
    home = folder / "voices/s/velvet"
    home.mkdir(parents=True)
    for name in ("01", "03"):
        takes.run("ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "sine=600:d=1.6", "-ar", 48000, home / f"{name}.wav")
        takes.run("ffmpeg", "-v", "error", "-y", "-i", home / f"{name}.wav", home / f"{name}.mp3")
    made = edit.plan(path, folder / "takes", home)
    line, last = takes.seconds(home / "01.mp3"), takes.seconds(home / "03.mp3")
    check(abs(made["body"] / edit.FPS - (line + last + 2 * edit.BREATH + 0.5)) < 0.05, "no longer than its lines")
    check(abs(made["cuts"][1]["frames"] - 3 * made["cuts"][0]["frames"]) < 4 and made["cuts"][1]["line_at"] > 0, "a line's pictures share its time")
    check(not made["outro_voice"] and not made["cuts"][-1].get("title") and made["total"] - made["body"] == round(2.2 * edit.FPS), "a silent ending card of its own")
    check(voice.spoken(made["outro"]["line"]).split() == "PLAY NOW ON ROBLOX AGES 16+".split(), "the card's words, as the user gave them")
    check(next(edit.frames(made, made["total"] - 1, made["total"])).size == (1080, 1920), "the ending card's picture")
    check(next(edit.frames(made, made["cuts"][2]["first"] - 2, made["cuts"][2]["first"] - 1)).size == (1080, 1920), "a story's picture")
    made["cover"] = {"text": "c", "cut": 3, "at": 0.1}
    check(edit.cover(made).size == (1080, 1920), "a cover taken from a cut")
    check(next(edit.frames(dict(made, title_for=1, headline="h"), 0, 1)).size == (1080, 1920), "a title over the first second")
    parts = edit.phrases("i *never* lose it, so what is a toy worth?")
    check([p for p, _ in parts] == ["i *never* lose it,", "so what is", "a toy worth?"] and abs(sum(s for _, s in parts) - 1) < 1e-6, f"phrases: {parts}")
    check(len(make.story_faults(voice.load(path), [t for _, t in voice.lines(voice.load(path))])) == 1, f"too short is found: {make.faults(voice.load(path))}")
    said = lambda *cuts: make.unclear({"style": "story", "id": "u", "cuts": [{"shot": s, "say": t} for s, t in cuts]})
    check(not said(("S4", "an *anvil* from the sky."), ("S1", "meet Sir Quackers.")), "words over their own picture")
    check(len(said(("S4", "the *nuke.*"), ("S3", "meet Sir Quackers."))) == 2, "words over another picture are found")
    check(len(said(("S1", "time to rebirth."))) == 2 and not said(("S1", "a colossal one."), ("S1", "that means huge.")), "a game word needs explaining")
    takes.run("ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "color=c=blue:s=108x192:d=2:r=30", folder / "still.mp4")
    check(edit.idle({"crop": None, "start": 0, "frames": 2 * edit.FPS, "speed": 1, "source": str(folder / "still.mp4")}) >= edit.STILL, "a still recording is found")
    takes.run("ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "color=c=white:s=108x192:d=2:r=30", folder / "white.mp4")
    check(edit.washed({"crop": None, "start": 0, "speed": 1, "source": str(folder / "white.mp4")}, 1.5) >= 1, "a washed-out opening is found")
    for name in STORIES:
        own = make.video(name)[1]
        check(not make.faults(own) and "She says" in make.script(own, "nowhere"), f"{name}: {make.faults(own)}")


def captions():
    """No two posts say the same, on any app, and the shared template is refused for a story."""
    specs = [make.video(name)[1] for name in STORIES]
    said = [t for s in specs for t in (s["captions"]["tiktok"], s["captions"]["instagram"], s["captions"]["youtube"]["title"], s["captions"]["youtube"]["description"])]
    check(len({make.opening(t) for t in said}) == len(said), "every caption opens in its own way")
    old = dict(specs[0], captions=make.video("can-i-have-it")[1]["captions"])
    check(any("its own" in f for f in make.faults(old)), "the template is refused")
    tags = dict(specs[0], captions=dict(specs[0]["captions"], tiktok="a? Smash a Toy Roblox #a #b #c #d #e #f"))
    check(any("6 hashtags" in f for f in make.faults(tags)), "six hashtags are refused")


def making():
    """make.py: shared ending and captions, and nothing built without the script's code."""
    path, spec = make.video("can-i-have-it")
    check(spec["outro"]["line"] == "*out now* on Roblox" and spec["captions"]["tiktok"].startswith("SMASH A TOY - OUT NOW!"), "the shared ending and captions")
    check(spec["captions"]["instagram"].count("#") <= 5 and spec["captions"]["tiktok"].count("#") <= 5, "five hashtags at most")
    check(not make.faults(spec) and "She says" in make.script(spec, "nowhere") and make.missing(spec, "nowhere") is None, "the script")
    for wrong in (None, "00000000"):
        try:
            make.build([(path, spec)], wrong)
            check(False, "built without approval")
        except SystemExit as why:
            check("not approved" in str(why), "refused without approval")
    check(make.code(spec) != make.code(dict(spec, hook="other")), "a changed script needs a new yes")
    other = make.video("never-empty")[1]
    check(make.batch_code([spec]) == make.code(spec) and make.batch_code([spec, other]) != make.code(spec), "a batch has its own code")
    with tempfile.TemporaryDirectory() as folder:
        rows = make.queue([spec, other], make.datetime.date(2026, 12, 31), folder).read_text(encoding="utf-8-sig")
        check("2026-12-31,can-i-have-it/video.mp4" in rows and "2027-01-01,never-empty/video.mp4" in rows, "one video a day")


def plans():
    """Every video in videos/ asks only for things that exist."""
    for path in sorted((HERE / "videos").glob("*.json")):
        spec = json.loads(path.read_text(encoding="utf-8"))
        shots = (draw.ROOT / "src/shared/FilmShots.luau").read_text(encoding="utf-8")
        check(spec["id"] == path.stem or spec.get("draft"), f"{path.name}: the id is the file's name")
        check((draw.ROOT / f"art/music/{spec['music']}.ogg").exists(), f"{path.name}: music")
        check(spec.get("format") != "wide" or not edit.page_faults(spec), f"{path.name}: {edit.page_faults(spec)}")
        for text in [spec.get("hook", "")] + [c["say"] for c in spec["cuts"] if c.get("say")]:
            for what, word, _ in draw.tokens(text):
                check(what != "icon" or word in draw._cells(), f"{path.name}: icon {word}")
        for cut in spec["cuts"]:
            check(not set(cut) - edit.KEYS, f"{path.name}: {set(cut) - edit.KEYS}")
            shot = cut.get("shot")
            check(not shot or f'id = "{shot}"' in shots or f'["{shot}"]' in shots or f"\t{shot} = " in shots, f"{path.name}: shot {shot}")
            if cut.get("card"):
                check(cut["card"]["picture"] in draw._cells(), f"{path.name}: icon {cut['card']['picture']}")
            for one in cut.get("sfx", []):
                edit.game_sound(one["name"])


client()
picture = Image.new("RGB", (1100, 2100), (40, 40, 40))
picture.paste((255, 0, 255), (10, 150, 1090, 2070))
check(record.view(picture) == (10, 150, 1080, 1920), "the view is found")
check(record.view(Image.new("RGB", (500, 500))) is None, "no view in a dark picture")
waiting = record.Recorder.__new__(record.Recorder)
seen = ["no picture yet", Image.new("RGB", (500, 500)), picture.resize((900, 1700)), picture, picture]


class Slow:
    def ask(self, *_, **__):
        one = seen.pop(0)
        if isinstance(one, str):
            raise RuntimeError(one)
        out = io.BytesIO()
        one.save(out, "png")
        return {"imageData": "data:image/png;base64," + base64.b64encode(out.getvalue()).decode()}


waiting.obs = Slow()
check(waiting.find(20) == ((10, 150, 1080, 1920), (1100, 2100)) and not seen, "the view, once the capture has settled")
check(record.crop(1920, 1080, 16 / 9) == (0, 0, 1920, 1080) and record.crop(1920, 1040, 16 / 9) == (36, 0, 1848, 1040), "the wide middle")
check(record.tall(1080, 1920) == (0, 0, 1080, 1920) and record.tall(1920, 1080) == (656, 0, 608, 1080), "the tall middle")
plans()
letters()
making()
captions()
with tempfile.TemporaryDirectory() as temp:
    session(Path(temp))
    small(Path(temp))
    video(Path(temp))
    spoken(Path(temp))
    story(Path(temp))
print(f"OK: {done} film tool checks")
