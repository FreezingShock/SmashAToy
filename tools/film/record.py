"""Records what the game's film kit (src/server/Film.luau) plays, on the Windows computer that has Studio.

    python tools/film/record.py --takes D:/SmashFilm/takes            the second screen, in portrait
    python tools/film/record.py --takes D:/SmashFilm/takes --wide     the screen as it is, cropped; softer
    python tools/film/record.py --takes D:/SmashFilm/takes --landscape   16:9, for the game page's video
    python tools/film/record.py --try-screen                          turns the screen for 5 seconds and back

Start this first. It says when to run `film calibrate` and then the shots in Studio; docs/guides/film.md has the
whole order. It opens OBS itself, with its own profile and scene, and puts everything back at the end:
the screen, the window, OBS's profile and its remote control."""
import argparse, base64, io, json, os, re, secrets, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import takes
from obs import Obs

NAME, PORT = "SmashFilm", 4466
LINE = re.compile(r"^(\S+Z),.*?\[Film\] (.*)$")


# the log ---------------------------------------------------------------------------------------------

def read(line):
    """(seconds, word, {key: value}) of one of the kit's lines in Studio's log, or None."""
    found = LINE.match(line.strip())
    if not found:
        return None
    at = datetime.strptime(found[1], "%Y-%m-%dT%H:%M:%S.%fZ").replace(tzinfo=timezone.utc).timestamp()
    word, _, rest = found[2].partition(" ")
    values = {"text": rest}
    for pair in re.finditer(r"(\w+)=(.*?)(?= \w+=|$)", rest):
        values[pair[1]] = pair[2]
    return at, word, values


class Log:
    """New lines of Studio's newest log. A play test may start another file, so it keeps looking."""

    def __init__(self, folder):
        self.folder = Path(folder)
        self.seen = {p: p.stat().st_size for p in self.folder.glob("*_Studio_*.log")}
        self.rest = {}

    def lines(self):
        for path in sorted(self.folder.glob("*_Studio_*.log"), key=lambda p: p.stat().st_mtime)[-3:]:
            with open(path, "rb") as f:
                f.seek(self.seen.get(path, 0))
                new = self.rest.get(path, b"") + f.read()
                self.seen[path] = f.tell()
            *whole, self.rest[path] = new.split(b"\n")
            for line in whole:
                got = read(line.decode("utf-8", "replace"))
                if got:
                    yield got


def gather(events):
    """The takes that were played to the end: [{take, shot, rolled, stopped, marks}]."""
    done, rolling = [], {}
    for at, word, v in events:
        name = v.get("take")
        if word == "roll":
            rolling[name] = {"take": name, "shot": v["shot"], "rolled": at, "marks": []}
        elif word == "mark" and name in rolling:
            value = v.get("value", "")
            rolling[name]["marks"].append({"name": v["name"], "t": float(v["t"]), "value": float(value) if re.fullmatch(r"-?[\d.]+", value) else value or None})
        elif word == "drop":
            rolling.pop(name, None)
        elif word == "stop" and name in rolling:
            done.append(dict(rolling.pop(name), stopped=at))
    return done


def split(session, began, played, folder):
    """Cuts one long recording into takes. Returns [(take, what was wrong or None)]."""
    folder.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime("%m%d-%H%M%S")

    def one(take):
        path = folder / f"{take['shot']}_{stamp}_{take['take']}.mp4"
        first = max(0, take["rolled"] - began - 0.5)
        takes.run("ffmpeg", "-v", "error", "-y", "-ss", f"{first:.3f}", "-i", session, "-t", f"{take['stopped'] - began + 1 - first:.3f}",
                  "-c", "copy", "-avoid_negative_ts", "make_zero", path)
        slate, _ = takes.slate(path)
        info = takes.probe(path)
        last = max((m["t"] for m in take["marks"]), default=0)
        wrong = None
        if slate is None:
            wrong = "no magenta screen in the picture: the wrong window, or it was covered"
        elif slate + last > info["seconds"]:
            wrong = f"stops at {info['seconds']:.1f} s, before the last mark"
        if wrong:
            return take["take"], wrong
        take = {k: v for k, v in take.items() if k not in ("rolled", "stopped")}
        # The date in the name keeps yesterday's S1-1 apart from today's.
        take.update(take=path.stem, file=path.name, slate=round(slate, 4), width=info["width"], height=info["height"], seconds=info["seconds"])
        path.with_suffix(".json").write_text(json.dumps(take, indent=1), encoding="utf-8")
        return path.stem, None
    with ThreadPoolExecutor(4) as pool:
        return list(pool.map(one, played))


# the picture -----------------------------------------------------------------------------------------

def view(picture):
    """Where the magenta screen is in a picture: (x, y, width, height), or None."""
    r, g, b = picture.convert("RGB").split()
    mask = Image.merge("RGB", (r.point(lambda v: 255 * (v > 235)), g.point(lambda v: 255 * (v < 25)), b.point(lambda v: 255 * (v > 235))))
    only = mask.convert("L").point(lambda v: 255 * (v > 250))
    box = only.getbbox()
    if not box or (box[2] - box[0]) < 200 or (box[3] - box[1]) < 200:
        return None
    return box[0], box[1], box[2] - box[0], box[3] - box[1]


def crop(width, height, ratio):
    """The middle of a view in the shape `ratio` (width by height), in even pixels: (x, y, width, height)."""
    h = min(height, width / ratio)
    wide, high = round(h * ratio) // 2 * 2, round(h) // 2 * 2
    return (width - wide) // 2, (height - high) // 2, wide, high


def tall(width, height):
    """The middle 9:16 of a view, at most 1080x1920."""
    return crop(width, height, 9 / 16)


def quoted(text):
    return text.replace("#", "#22").replace(":", "#3A")


class Recorder:
    """OBS, opened for this and closed after."""

    def __init__(self, program, folder):
        self.config = Path(os.environ["APPDATA"]) / "obs-studio/plugin_config/obs-websocket/config.json"
        self.folder = folder
        self.password = secrets.token_urlsafe(18)
        self.was_on = json.loads(self.config.read_text(encoding="utf-8")).get("server_enabled", False)
        self.obs = self.process = None
        try:
            self.switch(True)
            self.open(program)
        except BaseException:
            self.close()
            raise

    def open(self, program):
        self.process = subprocess.Popen([str(program), "--websocket_port", str(PORT), "--websocket_ipv4_only", "--websocket_password", self.password,
                                         "--minimize-to-tray", "--disable-updater"], cwd=program.parent)
        until = time.time() + 45
        while not self.obs:
            try:
                self.obs = Obs(self.password, PORT)
            except OSError:
                if time.time() > until or self.process.poll() is not None:
                    raise SystemExit("OBS did not open its remote control within 45 s; a question from OBS or Windows may be on the screen")
                time.sleep(1)

    def switch(self, on):
        saved = json.loads(self.config.read_text(encoding="utf-8"))
        saved["server_enabled"] = on
        self.config.write_text(json.dumps(saved, indent=4), encoding="utf-8")

    def set_up(self, title, kind):
        ask = self.obs.ask
        self.profiles, self.collections = ask("GetProfileList"), ask("GetSceneCollectionList")
        ask("SetCurrentProfile", profileName=NAME) if NAME in self.profiles["profiles"] else ask("CreateProfile", profileName=NAME)
        time.sleep(1)
        if NAME in self.collections["sceneCollections"]:
            ask("SetCurrentSceneCollection", sceneCollectionName=NAME)
        else:
            ask("CreateSceneCollection", sceneCollectionName=NAME)
        time.sleep(2)
        for group, name, value in (("Output", "Mode", "Simple"), ("SimpleOutput", "FilePath", str(self.folder)), ("SimpleOutput", "RecFormat2", "hybrid_mp4"),
                                   ("SimpleOutput", "RecQuality", "HQ"), ("SimpleOutput", "RecEncoder", "nvenc"), ("Output", "FilenameFormatting", "session %CCYY-%MM-%DD %hh-%mm-%ss")):
            ask("SetProfileParameter", parameterCategory=group, parameterName=name, parameterValue=value)
        # OBS builds its recorder when a profile is chosen, so ours is chosen again now that it is filled in.
        other = next((p for p in [self.profiles["currentProfileName"], *self.profiles["profiles"]] if p != NAME), None)
        if other:
            ask("SetCurrentProfile", profileName=other)
            time.sleep(1)
            ask("SetCurrentProfile", profileName=NAME)
            time.sleep(1)
        # Only Studio is heard: no microphone, no music from the desktop.
        for name in ask("GetSpecialInputs").values():
            if name:
                ask("SetInputMute", inputName=name, inputMuted=True)
        window = f"{quoted(title)}:{quoted(kind)}:RobloxStudioBeta.exe"
        self.scene = "Film"
        if self.scene not in [s["sceneName"] for s in ask("GetSceneList")["scenes"]]:
            ask("CreateScene", sceneName=self.scene)
        ask("SetCurrentProgramScene", sceneName=self.scene)
        have = [i["inputName"] for i in ask("GetInputList")["inputs"]]
        for name, what, settings in (("Studio", "window_capture", {"window": window, "method": 2, "cursor": False, "client_area": False, "priority": 1}),
                                     ("Studio sound", "wasapi_process_output_capture", {"window": window, "priority": 2})):
            if name in have:
                ask("SetInputSettings", inputName=name, inputSettings=settings)
            else:
                ask("CreateInput", sceneName=self.scene, inputName=name, inputKind=what, inputSettings=settings)
        self.item = ask("GetSceneItemId", sceneName=self.scene, sourceName="Studio")["sceneItemId"]

    def look(self):
        """The Studio window as OBS sees it, or None while the capture has no picture yet."""
        try:
            got = self.obs.ask("GetSourceScreenshot", sourceName="Studio", imageFormat="png")["imageData"]
        except RuntimeError as why:
            self.trouble = str(why)
            return None
        self.trouble = None
        return Image.open(io.BytesIO(base64.b64decode(got.split(",", 1)[1])))

    def find(self, wait=120):
        """The game's view inside the window, once the magenta screen is up. Two looks in a row must agree,
        because the first ones after a move can still show the old size."""
        until, before = time.time() + wait, None
        while time.time() < until:
            picture = self.look()
            box = picture and view(picture)
            now = box and (box, picture.size)
            if now and now == before:
                return now
            before = now
            time.sleep(0.4)
        raise SystemExit("never saw a steady magenta screen: run `film calibrate` in Studio" + (f" ({self.trouble})" if self.trouble else ""))

    def frame(self, box, size, ratio=9 / 16):
        x, y, width, height = crop(box[2], box[3], ratio)
        left, top = box[0] + x, box[1] + y
        self.obs.ask("SetVideoSettings", baseWidth=width, baseHeight=height, outputWidth=width, outputHeight=height, fpsNumerator=60, fpsDenominator=1)
        self.obs.ask("SetSceneItemTransform", sceneName=self.scene, sceneItemId=self.item, sceneItemTransform={
            "positionX": 0, "positionY": 0, "scaleX": 1, "scaleY": 1, "cropLeft": left, "cropTop": top,
            "cropRight": size[0] - left - width, "cropBottom": size[1] - top - height})
        return width, height

    def start(self):
        self.obs.ask("StartRecord")
        # Counted back from OBS's own clock, which starts when the file does.
        until = time.time() + 20
        while time.time() < until:
            told = self.obs.ask("GetRecordStatus")
            if told["outputActive"] and told["outputDuration"] > 0:
                return time.time() - told["outputDuration"] / 1000
            time.sleep(0.05)
        raise RuntimeError("OBS did not start recording; its own log says why (Help, Log Files)")

    def stop(self):
        path = Path(self.obs.ask("StopRecord")["outputPath"])
        stats = self.obs.ask("GetStats")
        for _ in range(60):
            if not self.obs.ask("GetRecordStatus")["outputActive"]:
                break
            time.sleep(0.5)
        for _ in range(30):  # the file is only whole a moment after OBS lets go of it
            time.sleep(1)
            try:
                takes.probe(path)
                break
            except (SystemExit, KeyError, StopIteration):
                pass
        return path, stats

    def close(self):
        """OBS as it was: Nate's own profile and scenes chosen, remote control off."""
        try:
            if self.obs:
                if self.obs.ask("GetRecordStatus")["outputActive"]:
                    self.stop()
                if hasattr(self, "profiles"):
                    self.obs.ask("SetCurrentSceneCollection", sceneCollectionName=self.collections["currentSceneCollectionName"])
                    time.sleep(1)
                    self.obs.ask("SetCurrentProfile", profileName=self.profiles["currentProfileName"])
                    time.sleep(1)
                self.obs.close()
        except (OSError, RuntimeError) as why:
            print(f"OBS could not be put back fully: {why}")
        finally:
            if self.process:
                import win
                win.close(self.process.pid)
                try:
                    self.process.wait(20)
                except subprocess.TimeoutExpired:
                    print("OBS is still open; close it by hand")
            self.switch(self.was_on)


# the job ---------------------------------------------------------------------------------------------

def pick_screen(win, wide, any_screen=False):
    screens = win.screens()
    if any_screen and len(screens) > 1:
        return next(s for s in screens if not s[2])
    wide = wide or any_screen
    if wide:
        return next(s for s in screens if s[2])
    others = [s for s in screens if not s[2]]
    if not others:
        raise SystemExit("no second screen; use --wide")
    return others[0]


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--takes", type=Path, help="folder for the recordings")
    args.add_argument("--wide", action="store_true", help="leave the screens alone and crop the middle of the main one")
    args.add_argument("--landscape", action="store_true", help="16:9 for the game page's video: the second screen, or the only one, not turned")
    args.add_argument("--try-screen", action="store_true")
    args.add_argument("--obs", type=Path, default=Path("C:/Program Files/obs-studio/bin/64bit/obs64.exe"))
    args.add_argument("--minutes", type=float, default=30, help="give up after this long")
    args.add_argument("--keep", action="store_true", help="keep the long recording as well")
    args = args.parse_args()
    import win
    if args.try_screen:
        device = pick_screen(win, False)[0]
        before, after = win.portrait(device)
        print(f"{device}: {before.width}x{before.height} became {after.width}x{after.height}")
        time.sleep(5)
        win.show(device, before)
        back = win.now(device)
        return print(f"back to {back.width}x{back.height}")
    if not args.takes:
        raise SystemExit("--takes says where the recordings go")
    if any("OBS" in title and "Qt" in kind for _, title, kind, _ in win.windows()):
        raise SystemExit("OBS is open. Close it first; this opens it with its own profile.")
    args.takes, args.obs = args.takes.resolve(), args.obs.resolve()  # OBS reads a short path from its own folder
    args.takes.mkdir(parents=True, exist_ok=True)
    handle, title, kind, _ = win.studio()
    placed = win.remember(handle)
    device, mode, _ = pick_screen(win, args.wide, args.landscape)
    before = None
    recorder = None
    try:
        if not args.wide and not args.landscape:
            before, mode = win.portrait(device)
        win.restore(handle)
        win.place(handle, mode.x, mode.y, mode.width, mode.height)
        win.on_top(handle, True)
        recorder = Recorder(args.obs, args.takes)
        recorder.set_up(title, kind)
        log = Log(Path(os.environ["LOCALAPPDATA"]) / "Roblox/logs")
        print("READY run film calibrate", flush=True)
        box, size = recorder.find()
        for _ in range(3):
            # The ribbon goes off the top edge and the borders off the sides, until the game fills the screen.
            x, y, width, height = win.rect(handle)
            spare = (mode.width - box[2], mode.height - box[3])
            if max(map(abs, spare)) <= 2 and abs(y + box[1] - mode.y) <= 2:
                break
            win.place(handle, mode.x - box[0], mode.y - box[1], width + spare[0], height + spare[1])
            box, size = recorder.find(20)
        width, height = recorder.frame(box, size, 16 / 9 if args.landscape else 9 / 16)
        print(f"view {box[2]}x{box[3]}, recording {width}x{height}", flush=True)
        if height < 1000:
            raise SystemExit("the game's view is too small: close Studio's side panels")
        began = recorder.start()
        print("ROLLING run the shots", flush=True)
        events, until, last = [], time.time() + args.minutes * 60, time.time()
        while time.time() < until:
            new = list(log.lines())
            events += new
            for _, word, v in new:
                last = time.time()
                if word in ("roll", "stop", "drop", "done"):
                    print(word, v["text"], flush=True)
            if any(word == "done" for _, word, _ in new):
                break
            if time.time() - last > 180:
                print("nothing from the game for 3 minutes; stopping")
                break
            time.sleep(0.3)
        time.sleep(1.5)
        session, stats = recorder.stop()
    finally:
        try:
            if recorder:
                recorder.close()
        finally:
            try:
                if before:
                    win.show(device, before)
            finally:
                win.on_top(handle, False)
                win.put_back(handle, placed)
    got = takes.probe(session)
    print(f"recorded {got['width']}x{got['height']}, {got['seconds']:.0f} s, sound {'yes' if got['sound'] else 'NO'}")
    print(f"skipped frames: {stats.get('outputSkippedFrames')} of {stats.get('outputTotalFrames')}")
    results = split(session, began, gather(events), args.takes)
    bad = [r for r in results if r[1]]
    for name, why in results:
        print(f"  {name}: {why or 'ok'}")
    if not bad and results and not args.keep:
        session.unlink()
    print(f"{len(results) - len(bad)} takes in {args.takes}" + (f", {len(bad)} bad; the long recording is kept: {session}" if bad else ""))
    return 1 if bad or not results else 0


if __name__ == "__main__":
    sys.exit(main())
