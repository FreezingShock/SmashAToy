#!/usr/bin/env python3
"""Puts the ids of an upload run where the game reads them, and lists what still needs uploading.

    ids.py apply <run id>    reads the finished run, fills the id files in src/shared/ and art/uploads.json
    ids.py pending           files whose id is empty, or that changed since their upload

Needs `gh`. It never touches what is sold: of StoreIds.luau only the picture sheets. Guide: docs/guides/uploading.md
"""
import glob
import hashlib
import json
import os
import re
import subprocess
import sys

import upload

# folder of art, its file names, the id file, and how that file holds an id
PLACES = [
    (r"art/icons/sheets/icons_(\d+)\.png", "IconIds", "list"),
    (r"art/traits/sheets/cards_(\d+)\.png", "CardIds", "list"),
    (r"art/shop/sheets/shop_(\d+)\.png", "StoreIds", "sheets"),
    (r"art/ui/out/(\w+)\.png", "ArtIds", "names"),
    (r"art/particles/png/(\w+)\.png", "ParticleIds", "particles"),
    (r"art/sky/(\w+)\.png", "SkyIds", "names"),
    (r"art/sky/day/(\w+)\.(?:jpg|png)", "DaySkyIds", "names"),
    (r"art/sounds/(\w+)\.ogg", "SoundIds", "names"),
    (r"art/music/(\w+)\.ogg", "SongIds", "names"),
    (r"art/meshes/\w+/(\w+)\.fbx", "ModelIds", "names"),
]
# only the versions Nate picked are uploaded, so an audio file without an id is not waiting for one.
# Polished takes (_P1, _P2) are committed only after Nate liked them, so they are.
BY_CHOICE = {"SoundIds", "SongIds"}
NUMBER = re.compile(r"(?<![\w.])\d+(?![\w.])")


def place(path):
    for pattern, module, how in PLACES:
        found = re.fullmatch(pattern, path)
        if found:
            return module, how, found.group(1)
    return None


def spans(text, how):
    """Where each number of a list stands in the file, comments skipped."""
    start = re.search(r"\bsheets\s*=\s*\{" if how == "sheets" else r"^return\s*\{", text, re.M).end()
    end = text.index("}", start)
    hidden = re.sub(r"--[^\n]*", lambda m: " " * len(m.group()), text[:end])
    return [(m.start(), m.end()) for m in NUMBER.finditer(hidden, start)], end


def entry(name, how):
    key = rf"^(\t(?:{name}|\[\"{name}\"\]) = "
    return re.compile(key + (r'\{ id = ")([^"]*)(")' if how == "particles" else r")(\d+)(,)"), re.M)


def read(text, how, key):
    """The id a slot holds: 0 when it is empty, None when there is no such slot."""
    if how in ("list", "sheets"):
        found, _ = spans(text, how)
        slot = int(key) - 1
        return int(text[slice(*found[slot])]) if slot < len(found) else None
    found = entry(key, how).search(text)
    return int(re.sub(r"\D", "", found.group(2)) or 0) if found else None


def write(text, how, key, asset):
    """The file with that id in its slot, or None when only a person can add the slot."""
    if how in ("list", "sheets"):
        found, end = spans(text, how)
        slot = int(key) - 1
        if slot < len(found):
            a, b = found[slot]
            return f"{text[:a]}{asset}{text[b:]}"
        if slot > len(found):
            return None
        if how == "sheets":
            return f"{text[:found[-1][1]]}, {asset}{text[found[-1][1]:]}"
        return f"{text[:end]}\t{asset},\n{text[end:]}"
    if entry(key, how).search(text):
        value = f"rbxassetid://{asset}" if how == "particles" else str(asset)
        return entry(key, how).sub(lambda m: m.group(1) + value + m.group(3), text)
    if how == "particles":
        return None  # it also needs a picture to show until then
    end = [m.start() for m in re.finditer(r"^\}", text, re.M)][-1]  # not the } of a type after it
    return f"{text[:end]}\t{key} = {asset},\n{text[end:]}"


def made_in(log):
    """The assets a run's log names, one for each path."""
    out = {}
    for line in log.splitlines():
        found = re.search(r'\{"path": .*\}\s*$', line)
        if found:
            one = json.loads(found.group())
            out[one["path"]] = one
    return list(out.values())


def record(root):
    path = os.path.join(root, "art", "uploads.json")
    if not os.path.exists(path):
        return []
    with open(path) as f:
        return json.load(f)


def now_at(one, root):
    """Where that file is today: it may have been renamed between its upload and now."""
    if not os.path.exists(os.path.join(root, one["path"])):
        for full in glob.glob(os.path.join(root, "art", "**", "*" + os.path.splitext(one["path"])[1]), recursive=True):
            if sha(full) == one["sha256"]:
                return os.path.relpath(full, root).replace(os.sep, "/")
    return one["path"]


def sha(full):
    with open(full, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def apply(made, root=upload.ROOT, say=print):
    done = record(root)
    for one in [{**one, "path": now_at(one, root)} for one in made]:
        path, asset = one["path"], int(one["asset"])
        if one.get("moderation") not in ("Approved", "MODERATION_STATE_APPROVED"):
            say(f"{path}: Roblox's check says {one.get('moderation')}; it may not show until that is Approved")
        if all(old["asset"] != asset for old in done):
            done.append(one)
        where = place(path)
        if not where:
            say(f"{path} = {asset}: recorded; no id file holds this kind")
            continue
        module, how, key = where
        file = os.path.join(root, "src", "shared", f"{module}.luau")
        with open(file) as f:
            text = f.read()
        new = write(text, how, key, asset)
        if new is None:
            say(f"{path} = {asset}: recorded; add `{key}` to {module}.luau yourself")
            continue
        with open(file, "w") as f:
            f.write(new)
        say(f"{path} = {asset}: in {module}.luau")
    with open(os.path.join(root, "art", "uploads.json"), "w") as f:
        f.write("[\n" + ",\n".join("  " + json.dumps(one) for one in done) + "\n]\n")


def pending(root=upload.ROOT):
    """(path, why) for each file that players do not see as it is in the repo."""
    done = record(root)
    last = {one["path"]: one["sha256"] for one in done}
    out = []
    for full in sorted(glob.glob(os.path.join(root, "art", "**", "*"), recursive=True)):
        path = os.path.relpath(full, root).replace(os.sep, "/")
        where = place(path)
        if path in last:
            if sha(full) != last[path]:
                out.append((path, "changed since its upload"))
        elif where and (where[0] not in BY_CHOICE or re.search(r"_P\d$", where[2])):
            with open(os.path.join(root, "src", "shared", f"{where[0]}.luau")) as f:
                if not read(f.read(), where[1], where[2]):
                    out.append((path, f"no id in {where[0]}.luau"))
    return out


def gh(path):
    done = subprocess.run(["gh", "api", path], capture_output=True, text=True)
    if done.returncode:
        sys.exit(f"GitHub did not answer: {done.stderr.strip()}")
    return done.stdout


def main(args):
    if args == ["pending"]:
        for path, why in pending():
            print(f"{path}: {why}")
    elif len(args) == 2 and args[0] == "apply" and args[1].isdigit():
        repo = "repos/FreezingShock/SmashAToy/actions"
        jobs = json.loads(gh(f"{repo}/runs/{args[1]}/jobs"))["jobs"]
        send = next((job for job in jobs if job["name"] == "send"), None)
        if not send or send["status"] != "completed":
            sys.exit("That run has not finished uploading yet.")
        # a run that failed half way still made the ones it names
        made = made_in(gh(f"{repo}/jobs/{send['id']}/logs"))
        if not made:
            sys.exit(f"That run made nothing ({send['conclusion']}).")
        apply(made)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
