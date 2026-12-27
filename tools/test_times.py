#!/usr/bin/env python3
"""Rewrites tests/times.txt from the suite times a `checks` run on GitHub printed.

    python3 tools/test_times.py <run id>

Do it when the shares of a run are far apart. A new suite counts as 60s until then.
"""
import json
import pathlib
import re
import subprocess
import sys

REPO = "repos/FreezingShock/SmashAToy"


def gh(path):
    return subprocess.run(["gh", "api", f"{REPO}/{path}"], check=True, capture_output=True, text=True).stdout


def main():
    if len(sys.argv) != 2 or not sys.argv[1].isdigit():
        sys.exit(__doc__)
    times = {}
    for job in json.loads(gh(f"actions/runs/{sys.argv[1]}/jobs?per_page=50"))["jobs"]:
        if job["name"].startswith("suites"):
            for seconds, name in re.findall(r"time: (\d+) (\S+)", gh(f"actions/jobs/{job['id']}/logs")):
                times[name] = int(seconds)
    if not times:
        sys.exit("that run printed no times")
    lines = [f"{seconds} {name}" for name, seconds in sorted(times.items(), key=lambda t: (-t[1], t[0]))]
    (pathlib.Path(__file__).resolve().parent.parent / "tests" / "times.txt").write_text("\n".join(lines) + "\n")
    print(f"wrote {len(lines)} times")


main()
