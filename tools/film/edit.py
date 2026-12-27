"""Cuts one social video from a list of cuts. How to write one: docs/guides/film.md.

    python tools/film/edit.py tools/film/videos/smash_everything.json --takes D:/takes --out D:/clips
    python tools/film/edit.py --takes D:/takes --out D:/clips      every video that is not a draft
    python tools/film/edit.py <video>.json --still 0 1.5 4         only those moments, as pictures

Needs ffmpeg, Pillow and numpy. Everything drawn on top is in draw.py."""
import argparse, json, math, os, re, subprocess, sys, tempfile, time
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import blocks, draw, takes, voice

ROOT = draw.ROOT
W, H, FPS, RATE = 1080, 1920, 60, 48000
# The apps cover the top 150, the bottom 470 and the right 140 pixels.
MIDDLE, HOOK_Y, TITLE_Y, SAY_Y, CARD_Y, BADGE = (W - 90) // 2, 410, 640, 1130, 1310, (36, 160)
STORY_Y = 1340  # a story's captions: low, so that the picture stays clear
TEXT = 880  # the widest a line of words gets
HEADLINE = 84  # the size of a line that stays up for the whole video
BAR = 60 / 1920  # Roblox's own buttons sit in the top of the game's view, and no script can hide them
BPM = {"neon_after_closing": 88, "slow_quarters": 88}  # the others are 94
VOICE = 1.5  # the lines come at -16 LUFS
SONG = 0.6  # how loud the music sits under the game's own sounds
KEYS = {"shot", "take", "film", "from", "len", "speed", "zoom", "x", "y", "push", "kicks", "in", "sound", "say", "say_at", "title",
        "card", "counter", "steps", "ribbon", "point", "sfx", "hush", "read", "look", "block", "more", "plate", "hold", "grey"}
# Words Roblox refuses on a game page's video: claims, offers and asks (docs/guides/film.md, "The game page's video").
CLAIMS = re.compile(r"\b(free|sale|off|best|out now|new|limited|robux|like|follow|join|play now|exclusive|bonus)\b|[%$]", re.I)


def shape(spec):
    """The picture's size: 1080x1920 for the apps, or 1920x1080 for a file with "format": "wide". Every process sets its own."""
    global W, H, MIDDLE, HOOK_Y, TITLE_Y, SAY_Y, CARD_Y, BADGE, TEXT
    if spec.get("format") == "wide":
        W, H, MIDDLE, HOOK_Y, TITLE_Y, SAY_Y, CARD_Y, BADGE, TEXT = 1920, 1080, 960, 200, 215, 915, 900, (36, 30), 1780
    else:
        W, H, MIDDLE, HOOK_Y, TITLE_Y, SAY_Y, CARD_Y, BADGE, TEXT = 1080, 1920, 495, 410, 640, 1130, 1310, (36, 160), 880


def page_faults(spec):
    """What Roblox would refuse in the game page's video."""
    out = []
    if spec.get("voice") != "none":
        out.append('no voice is allowed: "voice": "none"')
    if spec.get("outro") or spec.get("hook"):
        out.append("no hook and no ending card: it shows the game and nothing else")
    for i, cut in enumerate(spec["cuts"], 1):
        if set(cut) & {"ribbon", "card", "counter", "steps", "film"}:
            out.append(f"cut {i}: only words and the logo may be laid over the game")
        words = (cut.get("say") or "").replace("*", "")
        for wanted in spec.get("wanted", []):  # what the user asked for all the same, knowing the risk
            words = words.replace(wanted, "")
        if CLAIMS.search(words):
            out.append(f'cut {i}: "{cut["say"]}" reads as a claim or an ad')
    return out


# reading a video -------------------------------------------------------------------------------------

TOLD = {"seconds", "line", "line_at", "line_len", "voice"}  # what tell() adds to a cut
BREATH = 0.12  # a story's lines follow each other almost without a gap


def tell(cuts, said):
    """A story's timing. A cut with "more" goes on showing the line before it, so one line can have several pictures.
    A line's cuts last as long as the voice needs, shared out by their `len`; without a voice `len` is seconds."""
    groups = []
    for i, cut in enumerate(cuts, 1):
        if cut.get("more"):
            if not groups:
                raise SystemExit('cut 1 cannot be "more" of a line')
            groups[-1][1].append(cut)
        else:
            groups.append((i, [cut]))
    for i, group in groups:
        first = group[0]
        line = said.get(f"{i:02}")
        if said and (first.get("say") or first.get("read")) and not line:
            raise SystemExit(f"cut {i}: its line is not spoken yet; run voice.py")
        weight = sum(c["len"] for c in group)
        whole = line[1] + BREATH if line else weight
        at = 0
        for cut in group:
            cut.update(seconds=whole * cut["len"] / weight + cut.get("hold", 0), line=first.get("say"), line_at=at,
                       line_len=line[1] if line else whole - BREATH, voice=line if cut is first else None)
            at += cut["seconds"]


def plan(path, folder, spoken=None):
    """`spoken` is a folder of lines from voice.py: hook.mp3, 03.mp3 ..., outro.mp3."""
    spec = voice.load(path)
    shape(spec)
    said = {p.stem: (str(p), takes.seconds(p)) for p in Path(spoken).glob("*.mp3")} if spoken else {}
    story = spec.get("style") == "story"
    if spoken and not said or said and spec.get("hook") and "hook" not in said:
        raise SystemExit(f"no spoken lines in {spoken}; run voice.py, or use --voice none")
    have = takes.load(folder)
    half = 60 / BPM.get(spec.get("music"), 94) / 2
    cuts, at = [], 0
    spec["cuts"] = [dict(cut) for cut in spec["cuts"]]
    if story:
        tell(spec["cuts"], said)
    for i, cut in enumerate(spec["cuts"]):
        wrong = set(cut) - KEYS - TOLD
        if wrong:
            raise SystemExit(f"cut {i + 1}: unknown {sorted(wrong)}")
        cut = dict(cut)
        if "film" in cut:
            source = Path(spec.get("films", ".")) / cut["film"]
            start, marks, crop = float(cut.get("from", 0)), [], None
        else:
            # A shot can be filmed both ways round; each video takes the ones of its own shape.
            options = [t for t in have.values() if (t["take"] == cut.get("take") or t["shot"] == cut.get("shot"))
                       and (spec.get("draft") or (t.get("width", 9) > t.get("height", 16)) == (W > H))]
            if not options:
                raise SystemExit(f'cut {i + 1}: nothing filmed for {cut.get("take") or cut.get("shot")} in {folder}')
            take = options[-1]
            source = take["file"]
            start = take["slate"] + max(0.05, takes.moment(take, cut.get("from", 0)))
            if isinstance((cut.get("counter") or {}).get("to"), str):
                # A number on the screen is one the game really gave: the value of this take's own mark.
                value = next((m["value"] for m in take["marks"] if m["name"] == cut["counter"]["to"]), None)
                if not isinstance(value, (int, float)):
                    raise SystemExit(f'cut {i + 1}: {take["take"]} has no number for "{cut["counter"]["to"]}"')
                cut["counter"] = dict(cut["counter"], to=value)
            marks, crop = [dict(m, t=m["t"] + take["slate"]) for m in take["marks"]], take.get("crop") or "bar"
        speed = cut.get("speed", 1)
        # Every cut lands on a half beat of the song.
        if story:
            end = at + round(cut["seconds"] * FPS)
        else:
            line = said.get(f"{i + 1:02}") if cut.get("say") or cut.get("read") else None
            if i == 0 and not line:
                line = said.get("hook")
            cut["voice"] = line
            # A cut waits for its line to be said.
            need = max(cut["len"], line[1] + cut.get("say_at", 0) + 0.2 if line else 0)
            beats = max(1, round(cut["len"] / half), math.ceil(need / half - 0.05))
            end = round((at / FPS + beats * half) * FPS) if spec.get("music") else at + round(need * FPS)
        info = takes.probe(source)
        if crop == "bar":
            top = round(max(info["width"], info["height"]) * BAR if info["height"] > info["width"] else info["height"] * BAR * 16 / 9)
            crop = (0, top, info["width"], info["height"] - top)
        if start + (end - at) / FPS * speed > info["seconds"] + 0.05:
            raise SystemExit(f'cut {i + 1}: {source.name} is {info["seconds"]:.1f} s long, too short for this cut')
        kicks = cut.get("kicks") or [(m["t"] - start) / speed for m in marks if m["name"] in ("hit", "finish")]
        length = (end - at) / FPS
        cut.update(source=str(source), start=start, first=at, frames=end - at, speed=speed, info=info, crop=crop,
                   kicks=[k for k in kicks if 0 <= k < length][:40])
        cuts.append(cut)
        at = end
    tail = spec.get("outro")
    spec["outro_voice"] = said.get("outro") if tail else None
    if "hook" in said:
        spec["hook_len"] = max(spec.get("hook_len", 2.2), said["hook"][1] + 0.3)
    ends = max(tail.get("len", 2.4), spec["outro_voice"][1] + 0.7 if spec["outro_voice"] else 0) if tail else 0
    spec.update(cuts=cuts, body=at, total=at + round(ends * FPS))
    return spec


# motion ----------------------------------------------------------------------------------------------

def ease(t):
    t = min(1, max(0, t))
    return 1 - (1 - t) ** 3


def pop(t, length=0.24):
    """Grows past its size and settles."""
    t = min(1, max(0, t / length))
    return 1 + 2.4 * (t - 1) ** 3 + 1.4 * (t - 1) ** 2


def gone(t, end, length=0.12):
    return min(1, max(0, (end - t) / length))


def put(frame, sprite, x, y, scale=1.0, alpha=1.0, turn=0):
    """Pastes a picture with its middle at x, y."""
    if scale <= 0.02 or alpha <= 0.02:
        return
    if abs(scale - 1) > 0.004:
        sprite = sprite.resize((max(1, round(sprite.width * scale)), max(1, round(sprite.height * scale))), Image.BILINEAR)
    if turn:
        sprite = sprite.rotate(turn, Image.BILINEAR, expand=True)
    mask = sprite.getchannel("A")
    if alpha < 0.99:
        mask = mask.point(lambda a: int(a * alpha))
    frame.paste(sprite.convert("RGB"), (round(x - sprite.width / 2), round(y - sprite.height / 2)), mask)


@lru_cache(64)
def picture(what, args):
    """A drawing, made once per process."""
    return getattr(draw, what)(**json.loads(args))


def art(what, /, **args):
    return picture(what, json.dumps(args))


# overlays --------------------------------------------------------------------------------------------

LAND = 0.11  # seconds a word of blocks takes to come down
FOOT = 1030  # the lowest line of blocks stands on this


def stamped(count, end):
    """When each word of a block caption starts to come down."""
    gap = min(0.13, max(0.06, (end - 0.9) / max(1, count)))
    return [i * gap for i in range(count)]


def block_caption(frame, text, look, t, end, block):
    """A wide video's words: built of blocks like the logo, each dropped onto the picture so that some jump off."""
    laid, block = blocks.layout(text, block, TEXT)
    middle = FOOT - max(y for _, _, _, y in laid) - blocks.TALL * block / 2
    leave = gone(t, end, 0.1)
    for i, ((word, lit, x, y), start) in enumerate(zip(laid, stamped(len(laid), end))):
        since = t - start
        if since < 0:
            continue
        own = look if lit else "white"
        fall = min(1, since / LAND)
        size = 1 + 0.9 * (1 - fall) ** 2
        if fall >= 1:
            size = 1 - 0.09 * math.exp(-13 * (since - LAND)) * math.cos(34 * (since - LAND))
        put(frame, blocks.word(word, own, block), MIDDLE + x, middle + y - 60 * (1 - fall) ** 2, size * (0.75 + 0.25 * leave), min(1, 0.25 + fall) * leave)
        flown = since - LAND
        if 0 < flown < 0.5:
            wide = blocks.cells(word) * block
            for k in range(7):
                dice = np.random.default_rng(i * 31 + k)
                out, up, big = dice.uniform(-1, 1), dice.uniform(380, 760), dice.uniform(0.6, 1.1)
                put(frame, blocks.cube(own, max(6, round(block * big))), MIDDLE + x + out * wide * 0.5 + out * 420 * flown,
                    middle + y - blocks.TALL * block * 0.5 - up * flown + 1900 * flown * flown, 1 - flown / 0.5, leave, round(flown * 700 * out))


def caption(frame, text, t, end, y, size, spoken=None):
    """Words land one after another, at the voice's pace if there is one; the line jumps a little with each."""
    count = len([w for w in draw.tokens(text) if w[1] != "|"])
    pace = spoken * 0.9 / count if spoken else min(0.13, max(0.05, (end - 0.5) / max(1, count)))
    shown = min(count, int(t / pace) + 1)
    fresh = t - (shown - 1) * pace
    jump = 1 + 0.07 * max(0, 1 - fresh / 0.12)
    put(frame, art("words", text=text, size=size, only=shown, width=TEXT), MIDDLE, y, jump, gone(t, end))


PHRASE = (6, 30)  # the most words and letters in one caption


def phrases(text):
    """A line cut into whole phrases that each say something alone: [(words, share of the line's time)].
    It breaks at stops and commas, a long stretch into even parts, and no word is left on its own."""
    most, letters = PHRASE
    size = lambda words: sum(len(w) + 1 for _, w, _ in words) - 1
    clauses, now = [], []
    for what, word, lit in draw.tokens(text):
        if word != "|":
            now.append((what, word, lit))
        if now and (word == "|" or what == "word" and word[-1] in ".,!?:"):
            clauses, now = clauses + [now], []
    clauses += [now] if now else []
    # One or two words join their neighbor when both fit on the screen together.
    i = 0
    while i < len(clauses) and len(clauses) > 1:
        other = i - 1 if i else 1
        a, b = sorted((i, other))
        both = clauses[a] + clauses[b]
        if len(clauses[i]) < 3 and len(both) <= most and size(both) <= letters:
            clauses[a:b + 1] = [both]
            i = 0
        else:
            i += 1
    out = []
    for clause in clauses:
        parts = max(math.ceil(len(clause) / most), math.ceil(size(clause) / letters))
        for k in range(parts):
            out.append(clause[round(k * len(clause) / parts):round((k + 1) * len(clause) / parts)])
    out = [p for p in out if p]
    weights = [size(p) + 1 + (4 if p[-1][1][-1] in ".,!?:" else 0) for p in out]
    show = lambda what, word, lit: f"{{{word}}}" if what == "icon" else f"*{word}*" if lit else word
    return [(" ".join(show(*w) for w in p), weight / sum(weights)) for p, weight in zip(out, weights)]


def told(frame, cut, t):
    """A story's caption: one whole phrase at a time in the same spot, in step with the voice, across the line's cuts."""
    since = cut["line_at"] + t
    at = 0
    parts = phrases(cut["line"])
    for i, (words, share) in enumerate(parts):
        long = share * cut["line_len"]
        if since < at + long or i == len(parts) - 1:
            put(frame, art("words", text=words, size=112, width=TEXT), MIDDLE, STORY_Y, 0.82 + 0.18 * pop(since - at, 0.14))
            return
        at += long


def overlays(frame, spec, cut, t):
    """Everything a cut carries. `t` is seconds into the cut."""
    end = cut["frames"] / FPS
    if cut.get("point"):
        p = cut["point"]
        since = t - p.get("at", 0.15)
        if since > 0:
            x, y, r = p["x"] * W, p["y"] * H, p.get("radius", 170)
            tint = p.get("tint", "yellow")
            if p.get("kind", "ring") == "ring":
                put(frame, art("ring", radius=r, along=round(ease(since / 0.28) * 20) / 20, tint=tint), x, y, 1 + 0.03 * math.sin(since * 9), gone(t, end))
            else:
                put(frame, art("arrow", tint=tint), x, y - r + 26 * math.sin(since * 11), pop(since), gone(t, end))
            if p.get("text"):
                put(frame, art("words", text=p["text"], size=80, width=700), min(max(x, 330), 700), y - r - 130, pop(since - 0.12), gone(t, end))
    low = CARD_Y
    if cut.get("card"):
        put(frame, art("card", **cut["card"]), MIDDLE + 700 * (1 - ease(t / 0.22)), low, 1, gone(t, end))
    if cut.get("steps"):
        s = cut["steps"]
        sheet = art("steps", items=s["items"], done=s["done"] + (1 if s.get("tick") and t > s["tick"] else 0))
        low = 1450 - sheet.height // 2
        put(frame, sheet, MIDDLE, low, pop(t), gone(t, end))
    if cut.get("counter"):
        c = cut["counter"]
        along = ease((t - c.get("at", 0.1)) / max(0.1, c.get("over", end - 0.5)))
        value = round(c.get("start", 0) + (c["to"] - c.get("start", 0)) * along)
        beat = 1 + 0.035 * abs(math.sin(t * 30)) * (along < 1)
        put(frame, draw.counter(value, c.get("picture", "coin"), c.get("rim", "gold")), MIDDLE, low, pop(t) * beat, gone(t, end))
    if cut.get("ribbon"):
        r = cut["ribbon"]
        put(frame, art("ribbon", **r), MIDDLE - 1100 * (1 - ease(t / 0.25)), 330, 1, gone(t, end), 2)
    if cut.get("title"):
        put(frame, draw.logo(640 if W > H else 800), MIDDLE, TITLE_Y, pop(t, 0.3) * (1 + 0.02 * t), gone(t, end))
    if cut.get("plate"):
        put(frame, art("words", text=cut["plate"], size=170, width=TEXT), MIDDLE, HOOK_Y + (190 if spec.get("headline") else 40), pop(t, 0.2), gone(t, end))
    if cut.get("line"):
        told(frame, cut, t)
    elif cut.get("say"):
        since = t - cut.get("say_at", 0)
        if since >= 0 and W > H:
            block_caption(frame, cut["say"], cut.get("look", "smash"), since, end - cut.get("say_at", 0), cut.get("block", 15))
        elif since >= 0:
            caption(frame, cut["say"], since, end - cut.get("say_at", 0), SAY_Y if low == CARD_Y else low - 420, 104, cut["voice"] and cut["voice"][1])


def body(frame, spec, cut, n):
    """What stays up across cuts."""
    title = spec.get("title_for", 0)
    if n / FPS < title:
        # The game's name, large, over the gameplay. The headline takes its place when it goes.
        put(frame, draw.logo(700), MIDDLE, 430, 1 + 0.08 * (1 - ease(n / FPS / 0.2)), gone(n / FPS, title))
        return
    if spec.get("headline"):
        # Says what is being watched, from the first frame to the card. The corner logo would sit under it.
        put(frame, art("words", text=spec["headline"], size=HEADLINE, width=TEXT), MIDDLE, HOOK_Y - 60, 1)
        return
    hook = spec.get("hook")
    t = n / FPS
    if hook and t < spec.get("hook_len", 2.2):
        # The first frame already shows all of it: it is what stops a thumb.
        put(frame, art("words", text=hook, size=150, width=TEXT), MIDDLE, HOOK_Y, 1 + 0.12 * (1 - ease(t / 0.2)), gone(t, spec.get("hook_len", 2.2)))
    elif spec.get("badge", True) and not cut.get("title") and not cut.get("ribbon"):
        logo = draw.logo(210)
        put(frame, logo, BADGE[0] + logo.width / 2, BADGE[1] + logo.height / 2, 1, 0.92)


# frames ----------------------------------------------------------------------------------------------

def reader(cut, first, frames):
    """The cut's frames, already cropped to the tall frame."""
    info = cut["info"]
    x0, y0, w, h = cut["crop"] or (0, 0, info["width"], info["height"])
    zoom = cut.get("zoom", 1)
    tall = min(h, w * H / W) / zoom
    wide = tall * W / H
    x = x0 + min(max(cut.get("x", 0.5) * w - wide / 2, 0), w - wide)
    y = y0 + min(max(cut.get("y", 0.5) * h - tall / 2, 0), h - tall)
    chain = f"crop={wide:.0f}:{tall:.0f}:{x:.0f}:{y:.0f},setpts=(PTS-STARTPTS)/{cut['speed']},fps={FPS},scale={W}:{H}:flags=lanczos"
    if tall < H * 0.75:
        chain += ",unsharp=5:5:0.6"
    start = cut["start"] + first / FPS * cut["speed"]
    work = subprocess.Popen(["ffmpeg", "-v", "error", "-ss", f"{start:.4f}", "-i", cut["source"], "-vf", chain, "-frames:v", str(frames),
                             "-pix_fmt", "rgb24", "-f", "rawvideo", "-"], stdout=subprocess.PIPE)
    last = None
    for _ in range(frames):
        raw = work.stdout.read(W * H * 3)
        if len(raw) == W * H * 3:
            last = raw
        if last is None:
            raise SystemExit(f"no picture in {cut['source']} at {start:.2f} s")
        yield Image.frombuffer("RGB", (W, H), last, "raw", "RGB", 0, 1)
    work.stdout.close()
    work.kill()
    work.wait()


def moved(frame, cut, t):
    """Slow push, a kick on every hit, and the way the cut comes in."""
    length = cut["frames"] / FPS
    zoom = 1 + cut.get("push", 0.1 if "line" in cut else 0.05) * t / length
    dx = dy = 0
    for k in cut["kicks"]:
        since = t - k
        if 0 <= since < 0.22:
            force = (1 - since / 0.22) ** 2
            zoom += 0.05 * force
            dx += 9 * force * math.sin(since * 95)
            dy += 12 * force * math.cos(since * 80)
    way = cut.get("in", "cut")
    if way == "punch":
        zoom += 0.22 * (1 - ease(t / 0.2))
    slide = 0
    if way == "whip" and t < 0.16:
        slide = 1 - ease(t / 0.16)
        zoom += 0.05
    zoom = max(zoom, 1.02 if dx or dy else 1)
    if zoom > 1.0005:
        w, h = W / zoom, H / zoom
        x = min(max((W - w) / 2 + dx, 0), W - w)
        y = min(max((H - h) / 2 + dy, 0), H - h)
        frame = frame.resize((W, H), Image.BILINEAR, box=(x, y, x + w, y + h))
    else:
        frame = frame.copy()
    if slide > 0.02:
        blur = max(4, round(W * (1 - slide * 0.985)))
        small = frame.resize((max(8, blur // 6), H), Image.BOX).resize((W, H), Image.BILINEAR)
        shift = round(slide * W * 0.6)
        frame = small.copy()
        frame.paste(small.crop((0, 0, W - shift, H)), (shift, 0))
    if t >= cut.get("grey", math.inf):
        frame = frame.convert("L").convert("RGB")
    if way == "flash" and t < 0.12:
        frame = Image.blend(frame, Image.new("RGB", (W, H), (255, 246, 226)), 0.72 * (1 - t / 0.12))
    return frame


@lru_cache(1)
def ending(source, at, crop):
    """The outro's background: the last picture, blurred and darkened."""
    cut = json.loads(crop)
    cut.update(source=source, start=at)
    return behind(next(iter(reader(cut, 0, 1))))


def behind(frame):
    """A picture made into the card's background: blurred and darkened."""
    small = frame.resize((W // 8, H // 8), Image.BOX).filter(ImageFilter.GaussianBlur(5)).resize((W, H), Image.BICUBIC)
    return Image.blend(ImageEnhance.Color(small).enhance(1.3), Image.new("RGB", (W, H), (28, 10, 62)), 0.62)


CARD_SPEED = 0.5  # the smash goes on in slow motion behind a card that is "live"


def smashing(spec, first, frames):
    """The background of a "live" card: the last cut goes on playing instead of standing still."""
    last = spec["cuts"][-1]
    cut = dict(last, start=last["start"] + last["frames"] / FPS * last["speed"], speed=CARD_SPEED * last["speed"])
    return (behind(frame) for frame in reader(cut, first, frames))


def outro(spec, n, back=None):
    tail, last = spec["outro"], spec["cuts"][-1]
    t = n / FPS
    if back:
        frame = back
    else:
        keep = {k: last[k] for k in ("info", "crop", "speed", "zoom", "x", "y") if k in last}
        frame = ending(last["source"], last["start"] + (last["frames"] - 2) / FPS * last["speed"], json.dumps(keep)).copy()
    light = draw.rays().rotate(t * 14, Image.BILINEAR).resize((2300, 2300), Image.BILINEAR)
    put(frame, light, MIDDLE, 600, 1, min(1, t * 4))
    put(frame, draw.logo(860), MIDDLE, 600 + 8 * math.sin(t * 5), pop(t, 0.3))
    put(frame, art("words", text=tail.get("line", "coming soon on *Roblox*"), size=tail.get("size", 92), width=960), MIDDLE, 1190 if "size" in tail else 1010, pop(t - 0.1))
    if tail.get("sub"):
        put(frame, art("words", text=tail["sub"], size=88, width=960), MIDDLE, 1570, pop(t - 0.3))
    if tail.get("search"):
        typed = int(max(0, t - 0.5) / 0.055)
        put(frame, art("search", text=tail["search"], typed=min(typed, len(tail["search"]) + int(t * 3) % 2 * (typed > len(tail["search"])))), MIDDLE, 1190, pop(t - 0.34))
    if tail.get("button"):
        put(frame, art("button", text=tail["button"], picture=tail.get("picture")), MIDDLE, 1360, pop(t - 0.5) * (1 + 0.025 * math.sin(t * 9)))
    if t < 0.12:
        frame = Image.blend(frame, Image.new("RGB", (W, H), (255, 246, 226)), 0.8 * (1 - t / 0.12))
    return frame


def frames(spec, first, last):
    """Finished frames first..last-1."""
    for cut in spec["cuts"]:
        a, b = max(first, cut["first"]), min(last, cut["first"] + cut["frames"])
        if a < b:
            skip = a - cut["first"]
            for i, frame in enumerate(reader(cut, skip, b - a)):
                t = (skip + i) / FPS
                frame = moved(frame, cut, t)
                overlays(frame, spec, cut, t)
                body(frame, spec, cut, a + i)
                yield frame
    a = max(first, spec["body"])
    if a < last and spec["outro"].get("live"):
        for i, back in enumerate(smashing(spec, a - spec["body"], last - a)):
            yield outro(spec, a - spec["body"] + i, back)
        return
    for n in range(a, last):
        yield outro(spec, n - spec["body"])


def part(job):
    """One stretch of the video, encoded by one process. Returns what looked wrong in it."""
    spec, first, last, path, codec = job
    shape(spec)
    work = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
                             *codec, "-vf", "scale=out_color_matrix=bt709:out_range=tv", "-pix_fmt", "yuv420p", "-colorspace", "bt709",
                             "-color_primaries", "bt709", "-color_trc", "bt709", "-g", str(FPS), path], stdin=subprocess.PIPE)
    wrong = []
    for n, frame in enumerate(frames(spec, first, last), first):
        work.stdin.write(frame.tobytes())
        if n % 6 == 0:
            small = np.asarray(frame.resize((W // 40, H // 40), Image.BOX)).astype(int)
            if small.max() < 40:
                wrong.append((n, "black"))
            pink = (small[..., 0] > 225) & (small[..., 2] > 225) & (small[..., 1] < 50)
            if pink.mean() > 0.5:
                wrong.append((n, "slate"))
    work.stdin.close()
    if work.wait():
        raise RuntimeError(f"encoding {path} failed")
    return wrong


STILL = 1.5   # seconds with nothing happening that a viewer will sit through
MOVED = 0.015  # the share of the picture that has to change, four times a second, to count as something happening


def idle(cut):
    """The longest stretch of this cut, in seconds, where the recording shows nothing happening. Read from the
    recording itself, so words, zooms and shakes drawn on top do not hide it."""
    crop = "crop={2}:{3}:{0}:{1},".format(*cut["crop"]) if cut["crop"] else ""
    raw = takes.run("ffmpeg", "-v", "error", "-ss", f"{cut['start']:.4f}", "-t", f"{cut['frames'] / FPS * cut['speed']:.4f}", "-i", cut["source"],
                    "-vf", f"{crop}fps=4,scale=54:96", "-pix_fmt", "gray", "-f", "rawvideo", "-").stdout
    small = np.frombuffer(raw, np.uint8).reshape(-1, 96, 54).astype(int)
    longest = run = 0
    for before, after in zip(small, small[1:]):
        run = run + 1 if (np.abs(after - before) > 24).mean() < MOVED else 0
        longest = max(longest, run)
    return longest / 4 / cut["speed"]


def washed(cut, seconds):
    """How long, in the first `seconds` of this cut, a flash has whited out more than a quarter of the picture."""
    crop = "crop={2}:{3}:{0}:{1},".format(*cut["crop"]) if cut["crop"] else "crop=ih*9/16:ih,"
    raw = takes.run("ffmpeg", "-v", "error", "-ss", f"{cut['start']:.4f}", "-t", f"{seconds * cut['speed']:.4f}", "-i", cut["source"],
                    "-vf", f"{crop}fps=10,scale=54:96", "-pix_fmt", "rgb24", "-f", "rawvideo", "-").stdout
    small = np.frombuffer(raw, np.uint8).reshape(-1, 96, 54, 3)
    return sum((frame.min(axis=2) > 200).mean() > 0.25 for frame in small) / 10 / cut["speed"]


def dull(spec):
    """Where a viewer would swipe away. Only warnings: a still reveal can be the point."""
    out = []
    white = sum(washed(c, min(c["frames"], 1.5 * FPS - c["first"]) / FPS) for c in spec["cuts"] if c["first"] < 1.5 * FPS)
    if white >= 0.3:
        out.append(f"the opening is washed out white for {white:.1f} s; start on a toy that can be seen")
    for i, cut in enumerate(spec["cuts"], 1):
        seconds = idle(cut)
        # The first picture has no time to spare at all.
        if seconds >= (0.5 if i == 1 else STILL):
            out.append(f"cut {i} ({cut.get('shot') or cut.get('take') or cut.get('film')}): nothing happens for {seconds:.1f} s; start it later or shorten it")
    return out


# sound -----------------------------------------------------------------------------------------------

def heard(path, start=0.0, seconds=None, speed=1.0):
    args = ["ffmpeg", "-v", "error", "-ss", f"{start:.4f}", "-i", str(path)]
    if seconds:
        args += ["-t", f"{seconds * speed:.4f}"]
    chain = []
    while speed < 0.5:
        chain.append("atempo=0.5")
        speed /= 0.5
    if speed != 1:
        chain.append(f"atempo={speed}")
    if chain:
        args += ["-af", ",".join(chain)]
    raw = takes.run(*args, "-ac", 2, "-ar", RATE, "-f", "f32le", "-").stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).copy()


@lru_cache(None)
def picks():
    text = (ROOT / "src/shared/Sounds.luau").read_text(encoding="utf-8")
    inside = text[text.index("Sounds.Picks = {"):]
    return dict(re.findall(r'(\w+) = "([A-D])"', inside[:inside.index("}")]))


def game_sound(name):
    """The version of a sound that the game itself plays."""
    for style in (picks().get(name), "C", "B", "A", "D"):
        path = ROOT / f"art/sounds/{name}_{style}.ogg"
        if path.exists():
            return path
    raise SystemExit(f'no sound "{name}" in art/sounds')


def under(sound, depth):
    """How loud something else should be while `sound` plays: 1 in the quiet, down to 1 - depth."""
    block = RATE // 100
    size = len(sound)
    padded = np.pad(sound, ((0, -size % block), (0, 0)))
    loud = np.sqrt((padded ** 2).reshape(-1, block * 2).mean(1))
    held, level = np.zeros_like(loud), 0.0
    for i, v in enumerate(loud):
        level = max(v, level * 0.955)
        held[i] = level
    duck = np.convolve(1 - depth * np.clip((held - 0.03) / 0.17, 0, 1), np.ones(5) / 5, "same")
    duck[:2], duck[-2:] = duck[2], duck[-3]
    return np.repeat(duck, block)[:size, None].astype(np.float32)


def mix(spec, path):
    size = round(spec["total"] / FPS * RATE) + RATE
    game, extra = np.zeros((size, 2), np.float32), np.zeros((size, 2), np.float32)

    def lay(onto, sound, at, volume):
        at = max(0, round(at * RATE))
        part_ = sound[: size - at]
        onto[at:at + len(part_)] += part_ * volume

    def play(name, at, volume=0.5):
        lay(extra, heard(game_sound(name)), at, volume)
    fade_ = 240
    for cut in spec["cuts"]:
        at, length = cut["first"] / FPS, cut["frames"] / FPS
        if cut["info"]["sound"] and cut.get("sound", 1) > 0:
            sound = heard(cut["source"], cut["start"], length, cut["speed"])[: round(length * RATE)]
            if len(sound) > fade_ * 2:
                ramp = np.linspace(0, 1, fade_, dtype=np.float32)[:, None]
                sound[:fade_] *= ramp
                sound[-fade_:] *= ramp[::-1]
                lay(game, sound, at, cut.get("sound", 1))
        for one in cut.get("sfx", []):
            play(one["name"], at + one.get("at", 0), one.get("volume", 0.7))
        # Each thing drawn on top has its own sound, all of them the game's.
        if not cut.get("hush"):
            if cut.get("in") == "whip":
                play("swing", at - 0.05, 0.4)
            if cut.get("title"):
                play("up_built", at, 0.5)
            if cut.get("say") and W > H:
                for i, start in enumerate(stamped(blocks.count(cut["say"]), length)):
                    play("card_stamp", at + cut.get("say_at", 0) + start + LAND - 0.03, 0.4 if i == 0 else 0.28)
            if cut.get("card"):
                play("card_in", at, 0.55)
            if cut.get("ribbon"):
                play("news_good", at, 0.45)
            if cut.get("point"):
                play("circle_in", at + cut["point"].get("at", 0.15), 0.5)
            if cut.get("steps") and cut["steps"].get("tick"):
                play("beat_good", at + cut["steps"]["tick"], 0.6)
            if cut.get("counter"):
                c = cut["counter"]
                over = c.get("over", length - 0.5)
                for i in range(int(over / 0.07)):
                    play("coin_tick", at + c.get("at", 0.1) + i * 0.07, 0.28)
                play("coin_total", at + c.get("at", 0.1) + over, 0.55)
    if spec.get("outro"):
        play("reveal_land", spec["body"] / FPS, 0.6)
        if spec["outro"].get("search"):
            for i in range(0, len(spec["outro"]["search"]), 2):
                play("button", spec["body"] / FPS + 0.5 + i * 0.055, 0.2)
    talk = np.zeros((size, 2), np.float32)
    for cut in spec["cuts"]:
        if cut.get("voice"):
            lay(talk, heard(cut["voice"][0]), cut["first"] / FPS + cut.get("say_at", 0) + 0.04, VOICE)
    if spec.get("outro_voice"):
        lay(talk, heard(spec["outro_voice"][0]), spec["body"] / FPS + 0.25, VOICE)
    whole = (game + extra) * under(talk, 0.72) + talk
    if spec.get("music"):
        song = heard(ROOT / f"art/music/{spec['music']}.ogg", spec.get("music_from", 0), size / RATE)
        gain = under(whole, 0.6)
        length = min(len(song), size)
        whole[:length] += song[:length] * gain[:length] * spec.get("music_volume", 1) * SONG
    end = round(spec["total"] / FPS * RATE)
    whole = whole[:end]
    out = min(end, RATE // 2)
    whole[-out:] *= np.linspace(1, 0, out, dtype=np.float32)[:, None]
    raw = Path(path).with_suffix(".f32")
    whole.tofile(raw)
    give = ["-f", "f32le", "-ar", RATE, "-ac", 2, "-i", raw]
    told = takes.run("ffmpeg", "-hide_banner", *give, "-af", "loudnorm=I=-14:TP=-1:print_format=json", "-f", "null", "-").stderr.decode()
    # Some versions of ffmpeg print more after the numbers.
    now = float(json.JSONDecoder().raw_decode(told[told.rindex("{"):])[0]["input_i"])
    lift = min(24, -14 - now) if math.isfinite(now) else 0
    takes.run("ffmpeg", "-v", "error", "-y", *give, "-af", f"volume={lift:.2f}dB,alimiter=limit=0.89:level=false", "-c:a", "aac", "-b:a", "256k", "-ar", RATE, path)
    return now + lift


# the whole thing -------------------------------------------------------------------------------------

def encoder():
    listed = subprocess.run(["ffmpeg", "-hide_banner", "-encoders"], capture_output=True, text=True).stdout
    if "h264_nvenc" in listed:
        tried = subprocess.run(["ffmpeg", "-v", "error", "-f", "lavfi", "-i", "color=s=256x256:d=0.1", "-c:v", "h264_nvenc", "-f", "null", "-"], capture_output=True)
        if not tried.returncode:
            return ["-c:v", "h264_nvenc", "-preset", "p5", "-rc", "vbr", "-cq", "19", "-b:v", "0", "-maxrate", "28M", "-bufsize", "40M", "-profile:v", "high"]
    return ["-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-maxrate", "28M", "-bufsize", "40M", "-profile:v", "high", "-threads", "2"]


def one(spec, n):
    n = min(max(0, n), spec["total"] - 1)
    return next(iter(frames(spec, n, n + 1)))


def cover(spec):
    """The picture shown on the profile: a moment of the video under the cover's words."""
    c = spec.get("cover", {})
    # With "cut", "at" counts from that cut's start: a story's voice moves every time in the video.
    n = round(c.get("at", 0) * FPS) + (spec["cuts"][c["cut"] - 1]["first"] if c.get("cut") else 0)
    cut = next(x for x in reversed(spec["cuts"]) if x["first"] <= n)
    frame = moved(next(iter(reader(cut, n - cut["first"], 1))), dict(cut, **{"in": "cut"}, kicks=[]), 0).copy()
    # Profiles crop covers to the middle, so the words sit there.
    if W > H:
        put(frame, draw.logo(900), W / 2, H / 2)
        return frame
    put(frame, art("words", text=c.get("text", spec.get("hook", "")), size=170, width=960), W / 2, 700)
    put(frame, draw.logo(420), W / 2, 1370)
    if c.get("tag"):
        put(frame, art("words", text=c["tag"], size=130, width=900), W / 2, 1560, turn=3)
    return frame


def texts(spec):
    c = spec["captions"]
    if not c:
        return {}
    tube = c["youtube"]
    return {"tiktok.txt": c["tiktok"], "instagram.txt": c["instagram"], "youtube.txt": tube["title"] + "\n\n" + tube["description"]}


def index(out):
    """clips/index.json, which the dashboard reads. Written last, so it never names a file that is not there."""
    videos = [json.loads(p.read_text(encoding="utf-8")) for p in out.glob("*/info.json")]
    # A clip made before the date was kept has none, and goes last.
    videos.sort(key=lambda v: v.get("made", ""), reverse=True)
    fresh = out / "index.json.new"
    fresh.write_text(json.dumps({"videos": videos}, indent=1, ensure_ascii=False), encoding="utf-8")
    os.replace(fresh, out / "index.json")


def main():
    args = argparse.ArgumentParser()
    args.add_argument("video", nargs="*", help="files from videos/; all that are not drafts when left out")
    args.add_argument("--takes", default=os.environ.get("FILM_TAKES"), help="folder of recordings")
    args.add_argument("--out", default=os.environ.get("FILM_CLIPS", "clips"), help="folder of finished videos")
    args.add_argument("--voice", help="which voice of voices.json reads it, or none; the video's own when left out")
    args.add_argument("--voices", default=os.environ.get("FILM_VOICES", "voices"), help="folder voice.py wrote")
    args.add_argument("--still", type=float, nargs="+", help="draw only these seconds, as one picture")
    args.add_argument("--wordless-end", action="store_true", help="only the logo over the last cut, made as <id>-wordless-end")
    args.add_argument("--workers", type=int, default=min(4, os.cpu_count() or 2),
                      help="pieces made at once; a graphics card only encodes a few videos at a time")
    args = args.parse_args()
    videos = args.video or [p for p in sorted((ROOT / "tools/film/videos").glob("*.json")) if not {"draft", "format"} & set(json.loads(p.read_text(encoding="utf-8")))]
    bad = 0
    for path in videos:
        # One video that lacks a take does not stop the others.
        try:
            bad += make(path, args) or 0
        except SystemExit as why:
            if len(videos) == 1:
                raise
            print(f"{path}: NOT MADE, {why}", flush=True)
            bad += 1
    return 1 if bad else 0


def make(path, args):
    began = time.time()
    head = voice.load(path)
    own = head.get("voice", voice.USUAL)
    reads = args.voice or own
    spec = plan(path, args.takes, Path(args.voices) / head["id"] / reads if reads != "none" else None)
    if reads not in (own, "none"):
        spec["id"] += f"-{reads}"
    seconds = spec["total"] / FPS
    if args.wordless_end:
        spec["cuts"][-1].pop("say", None)
        spec["id"] += "-wordless-end"
    if W > H and page_faults(spec):
        raise SystemExit("; ".join(page_faults(spec)))
    if args.still:
        w, h = (640, 360) if W > H else (360, 640)
        shown = [one(spec, round(t * FPS)).resize((w, h), Image.LANCZOS) for t in args.still]
        columns = min(6 if h > w else 4, len(shown))
        sheet = Image.new("RGB", ((w + 6) * columns, (h + 6) * math.ceil(len(shown) / columns)))
        for i, frame in enumerate(shown):
            sheet.paste(frame, (i % columns * (w + 6), i // columns * (h + 6)))
        sheet.save("stills.jpg", quality=88)
        print(f"stills.jpg: {len(shown)} moments of a {seconds:.1f} s video")
        return 0
    out = Path(args.out)
    home = out / spec["id"]
    home.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as temp:
        temp = Path(temp)
        codec = encoder()
        if W > H:  # Roblox takes 100 MB and asks for about 15 Mbps
            fits = f"{min(15000, int(94e6 * 8 / seconds / 1000) - 256)}k"  # what a long one may weigh
            codec = [fits if x == "28M" else "20M" if x == "40M" else x for x in codec]
        each = math.ceil(spec["total"] / args.workers)
        jobs = [(spec, a, min(spec["total"], a + each), str(temp / f"part{i:02}.mp4"), codec)
                for i, a in enumerate(range(0, spec["total"], each))]
        with ProcessPoolExecutor(args.workers) as pool:
            parts = [pool.submit(part, job) for job in jobs]
            loudness = mix(spec, temp / "sound.m4a")
            wrong = [w for p in parts for w in p.result()]
        (temp / "parts.txt").write_text("".join(f"file '{Path(job[3]).as_posix()}'\n" for job in jobs))
        whole = temp / "video.mp4"
        takes.run("ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", 0, "-i", temp / "parts.txt", "-i", temp / "sound.m4a",
                  "-map", "0:v", "-map", "1:a", "-c", "copy", "-t", f"{seconds:.4f}", "-movflags", "+faststart", whole)
        takes.run("ffmpeg", "-v", "error", "-y", "-i", whole, "-vf", f"scale={W // 2}:{H // 2}", "-c:v", "libx264", "-preset", "veryfast", "-crf", "25", "-c:a", "aac",
                  "-b:a", "128k", "-movflags", "+faststart", temp / "preview.mp4")
        cover(spec).save(temp / "cover.jpg", quality=92)
        info = takes.probe(whole)
        if (info["width"], info["height"]) != (W, H) or abs(info["seconds"] - seconds) > 0.1 or info["frames"] != spec["total"]:
            wrong.append((0, f"size or length: {info}"))
        if not seconds <= 60:
            wrong.append((0, "longer than a minute"))
        if W > H and whole.stat().st_size > 100e6:
            wrong.append((0, f"{whole.stat().st_size / 1e6:.0f} MB; Roblox takes 100"))
        if abs(loudness + 14) > 1.5:
            wrong.append((0, f"loudness {loudness:.1f}"))
        for name in ("video.mp4", "preview.mp4", "cover.jpg"):
            (home / name).write_bytes((temp / name).read_bytes())
    for name, text in texts(spec).items():
        (home / name).write_text(text + "\n", encoding="utf-8")
    (home / "info.json").write_text(json.dumps({
        "id": spec["id"], "title": spec["title"], "hook": re.sub(r"[*|]|\{\w+\}", "", spec.get("hook") or "").replace("  ", " ").strip(), "seconds": round(seconds, 2),
        "width": W, "height": H, "fps": FPS, "bytes": (home / "video.mp4").stat().st_size, "made": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "draft": bool(spec.get("draft")), "shots": [c.get("take") or c.get("shot") or c["film"] for c in spec["cuts"]], "music": spec.get("music"), "voice": None if reads == "none" else reads,
        "captions": spec["captions"]}, indent=1, ensure_ascii=False), encoding="utf-8")
    if W < H:  # the dashboard lists the videos for the apps
        index(out)
    print(f"{home}: {seconds:.1f} s, {len(spec['cuts'])} cuts, made in {time.time() - began:.0f} s", flush=True)
    if spec.get("style") == "story":
        for what in dull(spec):
            print(f"  WARN {what}")
    for n, what in wrong:
        print(f"  CHECK {n / FPS:.2f} s: {what}")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
