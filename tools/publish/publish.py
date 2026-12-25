#!/usr/bin/env python3
"""Publishes one tested commit to the live Roblox place. Run by .github/workflows/publish.yml.

    publish.py gate    refuses unless the commit may go live (GitHub only, no Roblox key)
    publish.py upload  sends the built place file to Roblox (needs ROBLOX_PUBLISH_KEY)

Guide: docs/guides/publishing.md
"""
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
import uuid

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = "https://apis.roblox.com/assets/v1"
TAG = re.compile(r"^published/v(\d+)$")


class Refused(Exception):
    pass


def target():
    with open(os.path.join(HERE, "target.json")) as f:
        return json.load(f)


# ---------------------------------------------------------------- gate

def refusals(facts):
    """Every reason this commit may not be published; empty means it may."""
    out = []
    if not facts["on_integration"]:
        out.append("the commit is not on integration")
    if facts["checks"] != "success":
        out.append(f"the tests did not pass on this commit (checks: {facts['checks']})")
    if facts["studio"] != "success":
        out.append(f"no passed Studio check is recorded on this commit (studio-check: {facts['studio']})")
    if not facts["target"].get("placeChecked"):
        out.append("target.json: the live place has not been compared with the repo build yet")
    if not facts["target"].get("placeId") or not facts["target"].get("universeId"):
        out.append("target.json: the place and universe ids are not set")
    if not facts["has_settings"]:
        out.append("the commit's default.project.json has no place settings, so publishing it would drop them")
    if facts["older"] and not facts["rollback"]:
        out.append("the commit is older than the last published one (tick rollback if you mean it)")
    if facts["save_version"] < facts["last_save_version"]:
        # Rules.load turns away a player whose save is newer than the build
        out.append(f"its save format ({facts['save_version']}) is older than the live one "
                   f"({facts['last_save_version']}): players saved since could not join")
    if facts["store_changed"] and not facts["robux_ok"]:
        out.append("what is sold for Robux changed (StoreIds.luau); Nate has to approve it (tick robux_ok)")
    return out


def save_version(rules_source):
    found = re.search(r"^Rules\.VERSION\s*=\s*(\d+)", rules_source, re.M)
    if not found:
        raise Refused("could not read Rules.VERSION")
    return int(found.group(1))


def last_published(tags, fallback):
    """The newest published/vN tag as (commit, N), or the record in target.json."""
    best = None
    for name, commit in tags:
        found = TAG.match(name)
        if found and (best is None or int(found.group(1)) > best[1]):
            best = (commit, int(found.group(1)))
    if best and best[1] >= fallback["version"]:
        return best
    return (fallback["commit"], fallback["version"])


def git(*args, check=True):
    done = subprocess.run(["git", "-C", os.environ["GAME_DIR"], *args], capture_output=True, text=True)
    if check and done.returncode != 0:
        raise Refused(f"git {args[0]} failed: {done.stderr.strip()}")
    return done


def ancestor(a, b):
    code = git("merge-base", "--is-ancestor", a, b, check=False).returncode
    if code not in (0, 1):
        raise Refused(f"cannot compare {a} and {b}")
    return code == 0


def github(path):
    request = urllib.request.Request(
        f"https://api.github.com/repos/{os.environ['GITHUB_REPOSITORY']}/{path}",
        headers={"Authorization": f"Bearer {os.environ['GITHUB_TOKEN']}",
                 "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def checks_result(commit):
    runs = github(f"commits/{commit}/check-runs?check_name=checks&filter=latest&per_page=100")["check_runs"]
    runs = [r for r in runs if r["app"]["slug"] == "github-actions"]
    if not runs:
        return "not run"
    bad = [r["conclusion"] or r["status"] for r in runs if r["conclusion"] != "success"]
    return bad[0] if bad else "success"


def studio_result(commit):
    for status in github(f"commits/{commit}/status?per_page=100")["statuses"]:
        if status["context"] == "studio-check":
            return status["state"]
    return "none"


def published():
    """(commit, version) of what is live, as far as the tags know."""
    tags = []
    for line in git("for-each-ref", "--format=%(refname:short) %(*objectname) %(objectname)",
                    "refs/tags/published").stdout.splitlines():
        parts = line.split()
        tags.append((parts[0], parts[1]))  # the peeled commit if annotated, else the commit
    return last_published(tags, target()["lastPublished"])


def facts_of(commit, last, rollback=False, robux_ok=False):
    show = lambda ref, path: git("show", f"{ref}:{path}").stdout
    return {
        "target": target(),
        "on_integration": ancestor(commit, "origin/integration"),
        "checks": checks_result(commit),
        "studio": studio_result(commit),
        "older": commit != last and ancestor(commit, last),
        "has_settings": "Lighting" in json.loads(show(commit, "default.project.json"))["tree"],
        "rollback": rollback,
        "save_version": save_version(show(commit, "src/shared/Rules.luau")),
        "last_save_version": save_version(show(last, "src/shared/Rules.luau")),
        "store_changed": git("diff", "--quiet", last, commit, "--", "src/shared/StoreIds.luau",
                             check=False).returncode != 0,
        "robux_ok": robux_ok,
    }


def gate():
    commit = os.environ["COMMIT"]
    if not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise Refused("give the commit as its full 40 character id")
    last, last_version = published()
    facts = facts_of(commit, last, os.environ.get("ROLLBACK") == "true", os.environ.get("ROBUX_OK") == "true")
    reasons = refusals(facts)
    if reasons:
        raise Refused("; ".join(reasons))
    before = os.environ.get("LIVE_VERSION", "").strip()
    if before and not before.isdigit():
        raise Refused("live_version must be a number")
    output("before", before or str(last_version))
    output("before_source", "read from Version History" if before else "the last publish this workflow knows of")
    print(f"{commit} may be published. Last published: {last[:8]} as version {last_version}.")


# ---------------------------------------------------------------- upload

def multipart(place_id, data):
    """The two form fields the Update Asset call takes."""
    boundary = uuid.uuid4().hex
    request = json.dumps({"assetId": place_id, "assetType": "Place", "published": True})
    body = b"".join([
        f'--{boundary}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{request}\r\n'.encode(),
        f'--{boundary}\r\nContent-Disposition: form-data; name="fileContent"; filename="place.rbxl"\r\n'
        f"Content-Type: application/octet-stream\r\n\r\n".encode(),
        data,
        f"\r\n--{boundary}--\r\n".encode(),
    ])
    return body, f"multipart/form-data; boundary={boundary}"


def roblox(method, url, key, body=None, content_type=None):
    headers = {"x-api-key": key}
    if content_type:
        headers["Content-Type"] = content_type
    request = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(request, timeout=300) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        raise Refused(f"Roblox answered {error.code}: {error.read().decode(errors='replace')[:500]}")


def published_version(operation):
    if operation.get("error"):
        raise Refused(f"Roblox could not publish: {json.dumps(operation['error'])[:500]}")
    response = operation.get("response") or {}
    if response.get("isPublished") is not True or not str(response.get("revisionId", "")).isdigit():
        raise Refused("Roblox did not report a published version; look at Version History before trying again: "
                      + json.dumps(response)[:500])
    return int(response["revisionId"])


def upload(send=roblox, wait=time.sleep):
    settings = target()
    key = os.environ.get("ROBLOX_PUBLISH_KEY", "").strip()
    if not key:
        raise Refused("the ROBLOX_PUBLISH_KEY secret is missing from the publish environment")
    if not settings.get("placeChecked"):
        raise Refused("target.json: the live place has not been compared with the repo build yet")
    with open(os.environ["PLACE_FILE"], "rb") as f:
        body, content_type = multipart(settings["placeId"], f.read())
    # sent once and never retried: a second send would publish a second version
    operation = send("PATCH", f"{ASSETS}/assets/{settings['placeId']}", key, body, content_type)
    path = operation["path"]
    for _ in range(120):
        if operation.get("done"):
            break
        wait(5)
        operation = send("GET", f"{ASSETS}/{path}", key)
    else:
        raise Refused(f"no answer from Roblox after 10 minutes ({path}); "
                      "look at Version History before trying again")
    version = published_version(operation)
    output("version", str(version))
    print(f"Published as version {version}.")


def output(name, value):
    path = os.environ.get("GITHUB_OUTPUT")
    if path:
        with open(path, "a") as f:
            f.write(f"{name}={value}\n")


if __name__ == "__main__":
    try:
        {"gate": gate, "upload": upload}[sys.argv[1]]()
    except Refused as reason:
        print(f"::error::Not published: {reason}")
        sys.exit(1)
