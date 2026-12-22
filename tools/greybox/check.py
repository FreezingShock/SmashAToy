#!/usr/bin/env python3
"""Layout checks: overlaps, items outside their room, and gaps under 6 studs."""
import json, math, pathlib

L = json.loads((pathlib.Path(__file__).resolve().parent / "../../src/shared/MapLayout.json").read_text())
half = L["roomSize"] / 2

def box(i):
    w, d = (i["d"], i["w"]) if i["yaw"] % 180 == 90 else (i["w"], i["d"])
    return (i["x"] - w / 2, i["x"] + w / 2, i["z"] - d / 2, i["z"] + d / 2)

s = L["smashBay"]
things = [(i["label"], box(i), i["kind"]) for i in L["items"]]
things.append(("Smash bay", (s["x"] - s["size"] / 2, s["x"] + s["size"] / 2, s["z"] - s["size"] / 2, s["z"] + s["size"] / 2), "bay"))
bad = 0
for name, b, _ in things:
    if min(b[0], b[2]) < -half or max(b[1], b[3]) > half:
        print("OUTSIDE ROOM", name, b); bad += 1
for n, (a, p, ka) in enumerate(things):
    for b, q, kb in things[n + 1:]:
        dx = max(q[0] - p[1], p[0] - q[1], 0)
        dz = max(q[2] - p[3], p[2] - q[3], 0)
        gap = math.hypot(dx, dz)
        overlap = min(p[1], q[1]) > max(p[0], q[0]) and min(p[3], q[3]) > max(p[2], q[2])
        if overlap:
            print("OVERLAP", a, b); bad += 1
        elif gap < 6:
            both_machines = {ka, kb} <= {"machine", "claw"}
            print(f"{'bay spacing' if both_machines else 'TIGHT'}: {a} / {b} gap {gap:g}")
print("errors:", bad)
raise SystemExit(1 if bad else 0)
