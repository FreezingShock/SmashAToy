#!/usr/bin/env python3
"""What still has to be looked at in Studio, grouped by what it needs.
  python3 tools/studio/queue.py             every check, titles only
  python3 tools/studio/queue.py claw        one area, with what to do and look for
  python3 tools/studio/queue.py --count     how many wait in each area
  python3 tools/studio/queue.py --walks     the night's walks in order, with a time for each
  python3 tools/studio/queue.py --walk 1    one walk, with what to do and look for"""
import re, sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

def checks():
    for file in sorted((ROOT / "docs/studio").glob("*.md")):
        if file.name != "README.md":
            text = file.read_text(encoding="utf-8")
            field = dict(re.findall(r"^- (Area|Needs|Do|Look for): (.+)$", text, re.M))
            yield {"title": text.splitlines()[0].lstrip("# "), "area": field.get("Area", "?"),
                   "needs": field.get("Needs", "?"), "look": f"{field.get('Do', '')} LOOK FOR: {field.get('Look for', '')}"}
    # rows from before each check had its own file
    old = (ROOT / "docs/studio-status.md").read_text(encoding="utf-8").partition("## Still to check")[2]
    for line in old.splitlines():
        cells = [c.strip() for c in line.strip().strip("|").split(" | ")]
        if line.startswith("| ") and len(cells) >= 3 and cells[0] != "Feature":
            yield {"title": cells[0], "area": cells[1], "needs": "older rows", "look": " | ".join(cells[2:])}

# A walk is one sitting: checks that share a screen or a setup. In the order to run them, claw first
# (Nate, 2026-12-27). An area named nowhere lands in the last one.
WALKS = [
    ("Claw machine", ["claw"]),
    ("Dice, Toy Drop, Toy Cannon", ["dice", "drop", "cannon"]),
    ("Play screen and the first minutes", ["hud", "economy"]),
    ("Windows, title and rewards", ["ui", "rewards"]),
    ("Shop", ["shop"]),
    ("Smashing and toys", ["smashing", "toys", "models"]),
    ("Hall, shops and building the Arcade", ["map", "coin-shops", "winter", "sky", "tycoon", "arcade_looks"]),
    ("Workers, characters and the rest", ["workers", "characters"]),
]
SIZE = 25  # checks in one walk at most
# minutes: a guess until the Studio thread has timed a few walks and corrected these
SETUP, EACH = 5, 3
# what Studio cannot show: these wait for Nate or real hardware
AWAY = {"real phone", "live", "nate", "gamepad"}
TWO = re.compile(r"two players|second player|second account|2 clients", re.I)

def walks(found):
    """[(name, checks)]. Two-player checks go together: they need a different Play."""
    named = [area for _, areas in WALKS for area in areas]
    def studio_can(c):
        needs = {n.strip() for n in c["needs"].split(",")}
        return not needs <= AWAY
    found = [c for c in found if studio_can(c)]
    two = [c for c in found if "two players" in c["needs"] or TWO.search(c["look"])]
    out = []
    for i, (name, areas) in enumerate(WALKS):
        group = [c for c in found if c not in two
                 and (c["area"] in areas or (i == len(WALKS) - 1 and c["area"] not in named))]
        parts = -(-len(group) // SIZE)
        for k in range(parts):
            title = f"{name} {k + 1} of {parts}" if parts > 1 else name
            out.append((title, group[k * len(group) // parts:(k + 1) * len(group) // parts]))
    for k in range(0, len(two), SIZE):
        out.append(("Two players", two[k:k + SIZE]))
    return out

def main(args):
    found = list(checks())
    if "--count" in args:
        for area, n in Counter(c["area"] for c in found).most_common():
            print(f"{n:4} {area}")
        print(f"{len(found):4} in all")
        return
    if args[:1] == ["--walks"]:
        for n, (name, group) in enumerate(walks(found), 1):
            print(f"{n:3}. {name}: {len(group)} checks, about {SETUP + EACH * len(group)} min")
        return
    if args[:1] == ["--walk"]:
        name, group = walks(found)[int(args[1]) - 1]
        print(f"{name}: {len(group)} checks, about {SETUP + EACH * len(group)} min")
        for c in group:
            print(f"- [{c['area']}] {c['title']}\n    {c['look']}")
        return
    if args:
        found = [c for c in found if c["area"] in args]
    for needs in sorted({c["needs"] for c in found}, key=lambda n: n == "older rows"):
        print(f"\n{needs.upper()}")
        for c in (c for c in found if c["needs"] == needs):
            print(f"- [{c['area']}] {c['title']}" + (f"\n    {c['look']}" if args else ""))
    print(f"\n{len(found)} waiting")

main(sys.argv[1:])
