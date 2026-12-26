#!/usr/bin/env python3
"""Uploads models, pictures and sounds to the group that owns the game. Run by .github/workflows/upload.yml.

    upload.py plan    checks the files and lists them (no key)
    upload.py send    uploads them (needs ROBLOX_ASSETS_KEY)

FILES holds the paths, one a line or with commas between; "check" only tries the key and
lists what Roblox has not approved yet. Guide: docs/guides/uploading.md
"""
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
import uuid

API = "https://apis.roblox.com/assets/v1"
GROUP = 132680805  # FreezingNexus, which owns the game
OURS = 119279700293107  # a picture the game uses, read to see that the key works
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DONE = os.path.join(ROOT, "art", "uploads.json")  # what is on Roblox already: path, hash, asset id
MOST = 20
LARGEST = 20 * 1000 * 1000  # Roblox's limit for one call
# https://create.roblox.com/docs/cloud/guides/usage-assets
KINDS = {
    ".fbx": ("Model", "model/fbx"), ".glb": ("Model", "model/gltf-binary"),
    ".png": ("Image", "image/png"), ".jpg": ("Image", "image/jpeg"), ".jpeg": ("Image", "image/jpeg"),
    ".ogg": ("Audio", "audio/ogg"), ".mp3": ("Audio", "audio/mpeg"),
}


class Refused(Exception):
    pass


def name_of(path):
    return re.sub(r"[^A-Za-z0-9]+", " ", os.path.splitext(os.path.basename(path))[0]).strip()[:50]


def plan(text, root=ROOT, done=None):
    """The files to upload, or Refused with everything that is wrong with them."""
    paths = [p for p in (line.strip() for line in re.split(r"[\n,]", text)) if p]
    done = done if done is not None else already()
    known = {one["sha256"]: one["asset"] for one in done}
    art = os.path.realpath(os.path.join(root, "art"))
    out, wrong = [], []
    for path in dict.fromkeys(paths):
        full = os.path.realpath(os.path.join(root, path))
        kind = KINDS.get(os.path.splitext(path)[1].lower())
        if not full.startswith(art + os.sep):
            wrong.append(f"{path}: only files under art/ are uploaded")
        elif not os.path.isfile(full):
            wrong.append(f"{path}: no such file on this branch")
        elif not kind:
            wrong.append(f"{path}: not one of {', '.join(KINDS)}")
        elif os.path.getsize(full) > LARGEST:
            wrong.append(f"{path}: over 20 MB")
        elif not name_of(path):
            wrong.append(f"{path}: needs a name with letters in it")
        else:
            with open(full, "rb") as f:
                data = f.read()
            sha = hashlib.sha256(data).hexdigest()
            if sha in known:
                wrong.append(f"{path}: already uploaded as {known[sha]}")
            else:
                known[sha] = f"the same as {path}"
                out.append({"path": path, "name": name_of(path), "type": kind[0], "mime": kind[1], "sha256": sha, "data": data})
    if not paths:
        wrong.append("no files were named")
    if len(out) > MOST:
        wrong.append(f"{len(out)} files; at most {MOST} in one go")
    if wrong:
        raise Refused("; ".join(wrong))
    return out


def already():
    if not os.path.exists(DONE):
        return []
    with open(DONE) as f:
        return json.load(f)


def multipart(one):
    boundary = uuid.uuid4().hex
    request = json.dumps({"assetType": one["type"], "displayName": one["name"], "description": "Smash a Toy",
                          "creationContext": {"creator": {"groupId": str(GROUP)}}})
    body = b"".join([
        f'--{boundary}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{request}\r\n'.encode(),
        f'--{boundary}\r\nContent-Disposition: form-data; name="fileContent"; filename="upload{os.path.splitext(one["path"])[1]}"\r\n'
        f"Content-Type: {one['mime']}\r\n\r\n".encode(),
        one["data"],
        f"\r\n--{boundary}--\r\n".encode(),
    ])
    return body, f"multipart/form-data; boundary={boundary}"


def roblox(method, url, key, body=None, content_type=None):
    headers = {"x-api-key": key}
    if content_type:
        headers["Content-Type"] = content_type
    try:
        with urllib.request.urlopen(urllib.request.Request(url, data=body, headers=headers, method=method), timeout=120) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        raise Refused(f"Roblox answered {error.code}: {error.read().decode(errors='replace')[:500]}")


def send_one(one, key, call, wait):
    # sent once and never retried: a second send would make a second asset
    operation = call("POST", f"{API}/assets", key, *multipart(one))
    path = operation.get("path") or f"operations/{operation.get('operationId')}"
    for _ in range(60):
        if operation.get("done"):
            break
        wait(3)
        operation = call("GET", f"{API}/{path}", key)
    else:
        raise Refused(f"no answer after 3 minutes ({path}); look on the Creator Hub before sending it again")
    if operation.get("error") or not (operation.get("response") or {}).get("assetId"):
        raise Refused(f"Roblox did not make it: {json.dumps(operation)[:500]}")
    response = operation["response"]
    return {"path": one["path"], "sha256": one["sha256"], "asset": int(response["assetId"]), "type": one["type"],
            "moderation": (response.get("moderationResult") or {}).get("moderationState", "unknown")}


def send(files, key, call=roblox, wait=time.sleep, tell=None):
    """Uploads one after the other and stops at the first failure; `tell` hears of each as it is made."""
    if not key:
        raise Refused("the ROBLOX_ASSETS_KEY secret is missing from the assets environment")
    made = []
    for one in files:
        made.append(send_one(one, key, call, wait))
        if tell:
            tell(made[-1])
    return made


def check(key, call=roblox):
    """Reads one picture of the game, which shows the key works; makes nothing."""
    if not key:
        raise Refused("the ROBLOX_ASSETS_KEY secret is missing from the assets environment")
    call("GET", f"{API}/assets/{OURS}", key)


def states(key, done, call=roblox):
    """What Roblox says now about each upload that was not approved when it was made; makes nothing."""
    out = {}
    for one in done:
        if one.get("moderation") in ("Approved", "MODERATION_STATE_APPROVED"):
            continue
        try:
            found = call("GET", f"{API}/assets/{one['asset']}", key)
            out[one["path"]] = (found.get("moderationResult") or {}).get("moderationState", "unknown")
        except Refused as reason:
            out[one["path"]] = str(reason)[:120]
    return out


def summary(text):
    print(text)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as f:
            f.write(text + "\n")


def main(command):
    key = os.environ.get("ROBLOX_ASSETS_KEY", "").strip()
    if os.environ.get("FILES", "").strip() == "check":
        if command == "send":
            check(key)
            summary("The key works. What Roblox says about uploads that were still in review:\n")
            for path, state in states(key, already()).items():
                summary(f"- `{path}`: {state}")
        else:
            summary("## Only trying the key; nothing is uploaded\n")
        return
    files = plan(os.environ.get("FILES", ""))
    if command == "plan":
        summary(f"## {len(files)} to upload to the group\n")
        for one in files:
            summary(f"- `{one['path']}` as {one['type']} \"{one['name']}\", {len(one['data']) // 1000} KB")
    else:
        summary("## Uploaded: add these to art/uploads.json\n")
        send(files, key, tell=lambda made: summary(f"    {json.dumps(made)}"))


if __name__ == "__main__":
    try:
        main({"plan": "plan", "send": "send"}[sys.argv[1]])
    except Refused as reason:
        print(f"::error::Upload stopped: {reason}")
        sys.exit(1)
