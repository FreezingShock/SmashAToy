#!/usr/bin/env python3
"""Layout checks: overlaps, items outside their room, and gaps under 6 studs."""
import json, math, pathlib

L = json.loads((pathlib.Path(__file__).resolve().parent / "../../src/shared/MapLayout.json").read_text())
half = L["roomSize"] / 2

def box(i):
    turn = math.radians(i["yaw"])
    c, s = abs(math.cos(turn)), abs(math.sin(turn))
    w, d = round(i["w"] * c + i["d"] * s, 3), round(i["w"] * s + i["d"] * c, 3)
    return (i["x"] - w / 2, i["x"] + w / 2, i["z"] - d / 2, i["z"] + d / 2)

def sized(i, level):
    """The same rules as src/shared/Rooms.luau: fixtures on a wall move with it."""
    base, size = L["roomSize"], L["roomLevels"][level]
    i = dict(i)
    wall = i.get("wall")
    if wall == "back":
        i["z"] -= size["d"] - base
    elif wall == "left":
        i["x"] -= (size["w"] - base) / 2
    elif wall == "front-right":
        i["x"] += (size["w"] - base) / 2
    elif wall == "back-right":
        i["x"] += (size["w"] - base) / 2
        i["z"] -= size["d"] - base
    elif wall == "right":
        i["x"] += (size["w"] - base) / 2
        i["w"] += level * L["shelfGrowth"]
        i["z"] -= level * L["shelfGrowth"] / 2
    return i

s = L["smashBay"]
bad = 0
for level, size in enumerate(L["roomLevels"]):
    print(f"-- level {level}: {size['w']} x {size['d']}")
    things = [(i["label"], box(sized(i, level)), i["kind"]) for i in L["items"]]
    for n, st in enumerate(L.get("stations", [])):
        things.append((f"Station {n + 1}", box(sized({**st, "w": 13, "d": 10}, level)), "station"))
    z = s["z"] - (size["d"] - L["roomSize"]) / 2  # the pad stays in the middle of a grown room
    q = L["queueLine"]; r = q["dockSize"] / 2
    things.append(("Toy hatch", (s["x"] + q["dockX"] - r, s["x"] + q["dockX"] + r, z + q["dockZ"] - r, z + q["dockZ"] + r), "belt"))
    things.append(("Smash bay", (s["x"] - s["size"] / 2, s["x"] + s["size"] / 2, z - s["size"] / 2, z + s["size"] / 2), "bay"))
    for name, b, _ in things:
        if b[0] < -size["w"] / 2 or b[1] > size["w"] / 2 or b[2] < half - size["d"] or b[3] > half:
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
# neighbouring lots must not run into each other
lot = L["roomLevels"][-1]
xs = sorted({r["x"] for r in L["rooms"]})
for a, b in zip(xs, xs[1:]):
    if b - a < lot["w"] + 2 * L["wall"]["thickness"]:
        print("LOTS OVERLAP", a, b); bad += 1
if max(map(abs, xs)) + lot["w"] / 2 > L["hall"]["maxX"]:
    print("LOT PAST THE HALL END"); bad += 1
# center hall: inside the hall, off the belts and the spawn pad, no overlaps
H = L["hall"]
hall = [(i["label"], box(i)) for i in L["hallItems"]]
B = L["beltLoop"]
r = B["width"] / 2
keep_clear = [("Belt", (B["x0"] - r, B["x1"] + r, z - r, z + r)) for z in (B["z0"], B["z1"])]
keep_clear += [("Belt", (x - r, x + r, B["z0"] - r, B["z1"] + r)) for x in (B["x0"], B["x1"])]
a = L["atrium"]["spawnSize"] / 2
keep_clear.append(("Spawn pad", (-a, a, -a, a)))
def hits(p, q):
    return min(p[1], q[1]) > max(p[0], q[0]) and min(p[3], q[3]) > max(p[2], q[2])
for n, (name, p) in enumerate(hall):
    if p[0] < H["minX"] or p[1] > H["maxX"] or max(-p[2], p[3]) > H["concourseHalfWidth"]:
        print("OUTSIDE HALL", name, p); bad += 1
    for other, q in hall[n + 1:] + keep_clear:
        if hits(p, q):
            print("OVERLAP", name, other); bad += 1
print("errors:", bad)
raise SystemExit(1 if bad else 0)
