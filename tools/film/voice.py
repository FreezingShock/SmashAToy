"""Speaks the lines of the videos in the voices of voices.json, one mp3 a line. Runs on a computer with an
NVIDIA card, in its own Python (voice_setup.ps1 makes it).

    python tools/film/voice.py --out <folder> --audition --voice all  every voice reads the same lines
    python tools/film/voice.py --out <folder>                         every line of every video, in the usual voice
    python tools/film/voice.py --out <folder> --list                  the lines, without a model

The voices are written descriptions, never a recording of a person. Qwen3-TTS (Apache 2.0) draws one clip
from the description, and each line is then read in the voice of that clip, so a character stays the same."""
import argparse, json, os, re, subprocess, sys, time
from pathlib import Path

HERE = Path(__file__).resolve().parent
MODELS = Path(sys.prefix).parent / "models"  # beside the Python that voice_setup.ps1 made
DESIGN, READ = "VoiceDesign", "Base"
USUAL = "velvet"  # the user's pick by ear; the six older videos name "granny"
AUDITION = ["Get toys at the claw machine for me, dear!", "Smash it now!", "Can you sell it for me?"]


def spoken(text):
    """A caption as it is said: no marks, no pictures."""
    text = re.sub(r"\{\w+\}|[*|]", " ", text)
    return re.sub(r"\s+([,.!?])", r"\1", re.sub(r"\s+", " ", text)).strip()


def shared():
    return json.loads((HERE / "defaults.json").read_text(encoding="utf-8"))


def load(path):
    """A video's file, with the outro and captions every video shares (defaults.json) filled in.
    A new video writes its own `captions`; the older ones have only `line`, put into the shared template."""
    spec = json.loads(Path(path).read_text(encoding="utf-8"))
    usual = shared()
    # A story's spoken words end on its question; its ending card is silent.
    spec.setdefault("outro", usual["story_outro" if spec.get("style") == "story" else "outro"])
    if isinstance(spec["outro"], str):
        spec["outro"] = usual[spec["outro"]]  # a shared card by name: "follow_outro"
    if "captions" not in spec:
        top, own, tags = usual["headline"], spec.get("line", spec["title"]), usual["hashtags"]
        spec["captions"] = {
            "tiktok": f"{top} {own} {tags['tiktok']}",
            "instagram": f"{top}\n\n{own}\nPlay Smash a Toy on Roblox.\n{tags['instagram']}",
            "youtube": {"title": f"SMASH A TOY - OUT NOW! 🔨 #shorts", "description": f"{top}\n{own}\nPlay Smash a Toy on Roblox.\n{tags['youtube']}"},
        }
    if spec.get("style") == "story" and not spec["outro"]:
        spec["cuts"][-1].setdefault("title", True)
    spec.setdefault("cover", {"at": 0.3, "text": spec.get("hook") or spec["title"]})
    spec["cover"].setdefault("tag", "*out now!*")
    return spec


def lines(spec):
    """[(name, words)]: the hook, each cut with a caption, the outro. `read` says it differently from the caption."""
    out = [("hook", spec.get("hook_read") or spoken(spec["hook"]))] if spec.get("hook") else []
    for i, cut in enumerate(spec["cuts"], 1):
        words = cut.get("read") or spoken(cut.get("say", ""))
        if words:
            out.append((f"{i:02}", words))
    tail = spec.get("outro") or {}
    if tail and tail.get("read") != "":
        out.append(("outro", tail.get("read") or spoken(tail.get("line", "coming soon on Roblox"))))
    return out


def save(sound, rate, path):
    """Trims the silence round a line and evens out how loud it is."""
    import soundfile
    wav = path.with_suffix(".wav")
    soundfile.write(wav, sound, rate)
    quiet = "silenceremove=start_periods=1:start_threshold=-45dB"
    done = subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(wav), "-af", f"{quiet},areverse,{quiet},areverse,loudnorm=I=-16:TP=-1.5,aresample=48000",
                           "-c:a", "libmp3lame", "-b:a", "192k", str(path)], capture_output=True, text=True)
    if done.returncode:
        raise SystemExit(done.stderr)
    wav.unlink()


def model(name):
    if not (MODELS / name / "config.json").exists():
        raise SystemExit(f"no model in {MODELS / name}; run voice_setup.ps1, and this with the Python it made")
    os.environ["HF_HUB_OFFLINE"] = "1"  # all of it is in the folder; nothing is fetched here
    import torch
    from qwen_tts import Qwen3TTSModel
    if not torch.cuda.is_available():
        raise SystemExit("this Python does not see the graphics card; run voice_setup.ps1 again")
    return Qwen3TTSModel.from_pretrained(str(MODELS / name), device_map="cuda:0", dtype=torch.bfloat16, attn_implementation="sdpa")


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--out", type=Path, required=True)
    args.add_argument("--voice", nargs="+", help="names from voices.json, or all; each video's own when left out")
    args.add_argument("--video", nargs="+", help="ids of videos; all of them when left out")
    args.add_argument("--audition", action="store_true")
    args.add_argument("--list", action="store_true")
    args.add_argument("--again", action="store_true", help="also lines that are there already")
    args = args.parse_args()
    voices = json.loads((HERE / "voices.json").read_text(encoding="utf-8"))
    chosen = list(voices) if args.voice == ["all"] else args.voice or []
    for name in chosen:
        if name not in voices:
            raise SystemExit(f'no voice "{name}"; there are {", ".join(voices)}')
    if args.audition:
        work = [("audition", name, [(f"{i:02}", t) for i, t in enumerate(AUDITION, 1)]) for name in chosen or [USUAL]]
    else:
        work = []
        for path in sorted((HERE / "videos").glob("*.json")):
            spec = load(path)
            if spec.get("voice") != "none" and (not args.video or spec["id"] in args.video):
                work += [(spec["id"], name, lines(spec)) for name in chosen or [spec.get("voice", USUAL)]]
    chosen = list(dict.fromkeys(name for _, name, _ in work))
    if args.list:
        for video, _, said in work:
            print(video, *(f"  {name}: {text}" for name, text in said), sep="\n")
        return
    import torch
    began = time.time()
    cast = args.out / "cast"
    cast.mkdir(parents=True, exist_ok=True)
    new = [n for n in chosen if not (cast / f"{n}.wav").exists()]
    if new:
        import soundfile
        maker = model(DESIGN)
        for name in new:
            torch.manual_seed(voices[name].get("seed", 7))
            sound, rate = maker.generate_voice_design(text=voices[name]["says"], language="English", instruct=voices[name]["like"])
            soundfile.write(cast / f"{name}.wav", sound[0], rate)
            print(f"cast {name}, {time.time() - began:.0f} s", flush=True)
        del maker  # one model at a time fits an 8 GB card
        torch.cuda.empty_cache()
    reader = model(READ)
    count = 0
    for name in chosen:
        prompt = reader.create_voice_clone_prompt(ref_audio=str(cast / f"{name}.wav"), ref_text=voices[name]["says"])
        for video, said in [(v, said) for v, n, said in work if n == name]:
            home = args.out / video / name
            home.mkdir(parents=True, exist_ok=True)
            book = home / "lines.json"
            had = json.loads(book.read_text(encoding="utf-8")) if book.exists() else {}
            todo = [(n, t) for n, t in said if args.again or had.get(n) != t or not (home / f"{n}.mp3").exists()]
            for line, text in todo:
                torch.manual_seed(voices[name].get("seed", 7))
                sound, rate = reader.generate_voice_clone(text=text, language="English", voice_clone_prompt=prompt, max_new_tokens=400)
                save(sound[0], rate, home / f"{line}.mp3")
                had[line] = text
                book.write_text(json.dumps(had, indent=1, ensure_ascii=False), encoding="utf-8")
                count += 1
            print(f"{name} / {video}: {len(todo)} lines, {time.time() - began:.0f} s", flush=True)
    print(f"{count} lines in {args.out}, most memory used {torch.cuda.max_memory_allocated() / 1e9:.1f} GB")


if __name__ == "__main__":
    sys.exit(main())
