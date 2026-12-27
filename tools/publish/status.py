#!/usr/bin/env python3
"""What is live, what would go live next and what stops it. Only reads; it never starts a publish. Needs `gh`.

    python3 tools/publish/status.py

It asks the same questions as the publish run, before anyone starts one. Guide: docs/guides/publishing.md
"""
import json
import os
import subprocess
import sys

import publish

REPO = "repos/FreezingShock/SmashAToy"
LOOK = 30  # how many merges back a passed Studio check is looked for


def gh(path):
    done = subprocess.run(["gh", "api", f"{REPO}/{path}"], capture_output=True, text=True)
    if done.returncode:
        sys.exit(f"GitHub did not answer: {done.stderr.strip()}")
    return json.loads(done.stdout)


def fetch():
    shallow = publish.git("rev-parse", "--is-shallow-repository").stdout.strip() == "true"
    publish.git("fetch", "-q", "--tags", *(["--unshallow"] if shallow else []), "origin",
                "+refs/heads/integration:refs/remotes/origin/integration")


def candidate(commits, studio):
    """The newest commit with a passed Studio check, else the newest of all."""
    return next((one for one in commits if studio(one) == "success"), commits[0])


def main():
    os.environ.setdefault("GAME_DIR", os.path.dirname(os.path.dirname(publish.HERE)))
    publish.github = gh
    fetch()
    last, version = publish.published()
    print(f"Live: version {version}, commit {last[:8]}")
    merges = publish.git("log", "--first-parent", f"-{LOOK}", "--format=%H", f"{last}..origin/integration").stdout.split()
    if not merges:
        print("Nothing newer is on integration.")
        return
    one = candidate(merges, publish.studio_result)
    print(f"Newest on integration: {merges[0]}\n\nNext to go live: {one}, with")
    print(publish.git("log", "--first-parent", "--format=  - %s", f"{last}..{one}").stdout, end="")
    reasons = publish.refusals(publish.facts_of(one, last))
    if reasons:
        print("\nStill needed:\n" + "\n".join(f"  - {reason}" for reason in reasons))
    else:
        print("\nReady. The coordinator starts it with:\n"
              f'  gh api -X POST {REPO}/actions/workflows/publish.yml/dispatches -f ref=integration -f "inputs[commit]={one}"')


if __name__ == "__main__":
    try:
        main()
    except publish.Refused as reason:
        sys.exit(str(reason))
