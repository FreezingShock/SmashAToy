#!/usr/bin/env python3
"""Runs tools/engine/tests in Roblox's own engine, in a private test experience (Open Cloud Luau Execution).

    python3 tools/engine/run.py            build, upload to the test place, run, report
    python3 tools/engine/run.py --dry DIR  build the place and the task script into DIR; nothing is sent

Run by .github/workflows/engine.yml, which holds the key. Guide: docs/guides/engine-tests.md
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
API = "https://apis.roblox.com"
# name and the seconds it may take; one task may take 300 in all. Boot goes first, in a fresh server.
TESTS = [("boot", 90), ("requires", 60), ("saves", 60), ("studiochecks", 60)]
DONE = ("COMPLETE", "FAILED", "CANCELLED")


class Stopped(Exception):
    pass


def live_ids():
    with open(os.path.join(ROOT, "tools", "publish", "target.json")) as f:
        target = json.load(f)
    return int(target["universeId"]), int(target["placeId"])


def settings(env):
    """(key, universe, place), or None when nothing is set up yet."""
    names = ("ROBLOX_TEST_KEY", "ROBLOX_TEST_UNIVERSE_ID", "ROBLOX_TEST_PLACE_ID")
    values = [env.get(name, "").strip() for name in names]
    if not any(values):
        return None
    missing = [name for name, value in zip(names, values) if not value]
    if missing:
        raise Stopped(f"missing from the engine-test environment: {', '.join(missing)}")
    key, universe, place = values
    if not universe.isdigit() or not place.isdigit():
        raise Stopped("the universe and place ids must be numbers")
    universe, place = int(universe), int(place)
    live_universe, live_place = live_ids()
    if universe == live_universe or place == live_place:
        raise Stopped("these are the ids of the live game; engine tests only run in a test experience")
    return key, universe, place


def stage(folder):
    """A copy of the game in which the server script is a module, so a test can start it."""
    for name in ("src", "assets"):
        shutil.copytree(os.path.join(ROOT, name), os.path.join(folder, name))
    shutil.copy(os.path.join(ROOT, "default.project.json"), folder)
    server = os.path.join(folder, "src", "server")
    with open(os.path.join(server, "init.server.luau")) as f:
        source = f.read()
    os.remove(os.path.join(server, "init.server.luau"))
    with open(os.path.join(server, "init.luau"), "w") as f:
        f.write(source + "\nreturn {}\n")


def build(folder):
    stage(folder)
    out = os.path.join(folder, "engine.rbxl")
    subprocess.run(["rojo", "build", os.path.join(folder, "default.project.json"), "-o", out], check=True)
    return out


def read(*parts):
    with open(os.path.join(HERE, *parts)) as f:
        return f.read()


def bundle():
    """The one script the task runs: the harness with every test inside it."""
    chunk = lambda source: f"(function()\n{source}\nend)()"
    tests = ",\n".join(f'{{ "{name}", {chunk(read("tests", name + ".luau"))}, {limit} }}' for name, limit in TESTS)
    live = live_ids()[0]
    return f"local harness = {chunk(read('harness.luau'))}\nreturn harness({{\n{tests}\n}}, {{ live = {live} }})\n"


def send(method, url, key, body=None, content_type="application/json", retry=True, opener=None, sleep=time.sleep):
    """One request. Waits out a short rate limit, and a server fault once when sending again is harmless."""
    opener = opener or urllib.request.urlopen
    headers = {"x-api-key": key}
    if body is not None:
        headers["Content-Type"] = content_type
    for attempt in range(3):
        try:
            with opener(urllib.request.Request(url, data=body, headers=headers, method=method), timeout=120) as reply:
                return json.loads(reply.read().decode())
        except urllib.error.HTTPError as error:
            said = error.read().decode(errors="replace")[:500]
            wait = int((error.headers or {}).get("retry-after") or 30)
            if error.code == 429 and wait <= 120 and attempt < 2:
                sleep(wait)
            elif error.code >= 500 and retry and attempt < 2:
                sleep(5)
            elif error.code == 429:
                raise Stopped(f"Roblox's rate limit: try again in {wait // 60 + 1} minutes. {said}")
            elif error.code in (401, 403):
                raise Stopped(f"the key was refused ({error.code}); check its two permissions and experience "
                              f"(docs/guides/engine-tests.md). {said}")
            else:
                raise Stopped(f"{method} {url.split('?')[0]} answered {error.code}: {said}")
    raise Stopped("no answer from Roblox")


def execute(key, universe, place, data, script, send=send, sleep=time.sleep, clock=time.monotonic):
    """Saves the place file as a new version, runs the script in it, returns (task, log lines)."""
    version = send("POST", f"{API}/universes/v1/{universe}/places/{place}/versions?versionType=Saved", key,
                   data, "application/octet-stream")["versionNumber"]
    print(f"uploaded as version {version} of the test place")
    base = f"{API}/cloud/v2"
    task = send("POST", f"{base}/universes/{universe}/places/{place}/versions/{version}/luau-execution-session-tasks",
                key, json.dumps({"script": script, "timeout": "300s"}).encode(), retry=False)
    path, started = task["path"], clock()
    while task.get("state") not in DONE:
        if clock() - started > 600:
            raise Stopped(f"the task was still {task.get('state')} after 10 minutes")
        sleep(5)
        task = send("GET", f"{base}/{path}", key)
    lines = []
    try:
        logs = send("GET", f"{base}/{path}/logs?maxPageSize=10000", key)
        for chunk in logs.get("luauExecutionSessionTaskLogs", []):
            lines += chunk.get("messages", [])
    except Stopped as problem:
        lines.append(f"(the logs could not be read: {problem})")
    return task, lines


def report(task, lines):
    """(passed, text). The text is Markdown for the run's summary."""
    results = []
    if task.get("state") == "COMPLETE":
        returned = task.get("output", {}).get("results") or [[]]
        results = returned[0] or []
    out = ["## Engine tests", ""]
    for result in results:
        out.append(f"- {'✅' if result['ok'] else '❌'} **{result['name']}** ({result['seconds']:.0f} s)")
        out += [f"  - {line}" for line in (result.get("failures") or [])]
        out += [f"  - _{line}_" for line in (result.get("notes") or [])]
    passed = len(results) == len(TESTS) and all(result["ok"] for result in results)
    if task.get("state") != "COMPLETE":
        error = task.get("error", {})
        out.append(f"The task {task.get('state')}: {error.get('code', '')} {error.get('message', '')}")
    if not passed:
        out += ["", "<details><summary>Output</summary>", "", "```", *lines[-200:], "```", "</details>"]
    return passed, "\n".join(out) + "\n"


def main(argv, env):
    with tempfile.TemporaryDirectory() as folder:
        if argv[:1] == ["--dry"]:
            os.makedirs(argv[1], exist_ok=True)
            shutil.copy(build(folder), argv[1])
            with open(os.path.join(argv[1], "task.luau"), "w") as f:
                f.write(bundle())
            return 0
        found = settings(env)
        if not found:
            print("::notice::Engine tests are not set up yet: docs/guides/engine-tests.md")
            return 0
        with open(build(folder), "rb") as f:
            data = f.read()
        passed, text = report(*execute(*found, data, bundle()))
    print(text)
    if env.get("GITHUB_STEP_SUMMARY"):
        with open(env["GITHUB_STEP_SUMMARY"], "a") as f:
            f.write(text)
    return 0 if passed else 1


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:], os.environ))
    except Stopped as problem:
        print(f"::error::{problem}")
        sys.exit(1)
