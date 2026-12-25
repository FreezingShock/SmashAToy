#!/usr/bin/env python3
"""What still has to be looked at in Studio, grouped by what it needs.
  python3 tools/studio/queue.py             every check, titles only
  python3 tools/studio/queue.py claw        one area, with what to do and look for
  python3 tools/studio/queue.py --count     how many wait in each area"""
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

def main(args):
    found = list(checks())
    if "--count" in args:
        for area, n in Counter(c["area"] for c in found).most_common():
            print(f"{n:4} {area}")
        print(f"{len(found):4} in all")
        return
    if args:
        found = [c for c in found if c["area"] in args]
    for needs in sorted({c["needs"] for c in found}, key=lambda n: n == "older rows"):
        print(f"\n{needs.upper()}")
        for c in (c for c in found if c["needs"] == needs):
            print(f"- [{c['area']}] {c['title']}" + (f"\n    {c['look']}" if args else ""))
    print(f"\n{len(found)} waiting")

main(sys.argv[1:])
