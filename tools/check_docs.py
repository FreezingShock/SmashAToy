#!/usr/bin/env python3
"""Fails when the docs drift: missing paths, files without an owner, oversized docs, stale economy copy."""
import ast, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
errors = []

docs = [ROOT / "CLAUDE.md", ROOT / "README.md"]
docs += sorted((ROOT / "docs").rglob("*.md")) + sorted((ROOT / ".claude").rglob("*.md"))
docs += [ROOT / "art/README.md", ROOT / "tools/greybox/README.md"]
docs = [d for d in docs if "docs/sources" not in d.as_posix()]

# 1. Paths in backticks and relative links must exist.
TOPS = ("src/", "docs/", "art/", "assets/", "design/", "tests/", "tools/", ".claude/", ".github/")
for doc in docs:
    text = doc.read_text(encoding="utf-8")
    for token in re.findall(r"`([^`\n]+)`", text):
        for word in token.split():
            if word.startswith(TOPS) and not re.search(r"[*<>]|YYYY", word):
                if not ((ROOT / word).exists() or (ROOT / (word + ".luau")).exists()):
                    errors.append(f"{doc.relative_to(ROOT)}: missing path {word}")
    for link in re.findall(r"\]\((?!https?:|#)([^)#]+)", text):
        if not (doc.parent / link).exists():
            errors.append(f"{doc.relative_to(ROOT)}: broken link {link}")

# 2. Always-loaded files stay short, and no doc is too long to read before a task.
cards = sorted((ROOT / "docs/areas").glob("*.md"))
for name, limit in (("CLAUDE.md", 80), ("docs/memory/lessons.md", 40)):
    lines = len((ROOT / name).read_text(encoding="utf-8").splitlines())
    if lines > limit:
        errors.append(f"{name}: {lines} lines, limit {limit}. Run /doc-audit.")
sizes = [(c, 7000) for c in cards] + [(r, 11000) for r in sorted((ROOT / "docs/reference").glob("*.md"))]
for doc, limit in sizes:
    size = len(doc.read_text(encoding="utf-8"))
    if size > limit:
        errors.append(f"{doc.relative_to(ROOT)}: {size} characters, limit {limit}. Prune it or split the area.")

# Every source file is in the Files table of exactly one card.
owners = {}
for card in cards:
    for path in re.findall(r"^\| `([^`]+)` \|", card.read_text(encoding="utf-8"), re.M):
        if not (ROOT / path).exists():
            errors.append(f"docs/areas/{card.name}: Files lists missing {path}")
        owners.setdefault(path, []).append(card.name)
for path, names in owners.items():
    if len(names) > 1:
        errors.append(f"{path}: listed {len(names)} times, in {', '.join(names)}. Keep one row.")
for file in sorted((ROOT / "src").rglob("*")):
    path = file.relative_to(ROOT).as_posix()
    if file.is_file() and not file.name.startswith("."):
        if not any(path == o or (o.endswith("/") and path.startswith(o)) for o in owners):
            errors.append(f"{path}: no area card owns it. Add a row to the Files table of its card in docs/areas/.")

# 3. Every card, guide and reference is in the index, and every card in CLAUDE.md.
index = (ROOT / "docs/README.md").read_text(encoding="utf-8")
claude = (ROOT / "CLAUDE.md").read_text(encoding="utf-8")
for folder in ("areas", "guides", "reference"):
    for doc in sorted((ROOT / "docs" / folder).glob("*.md")):
        if f"({folder}/{doc.name})" not in index:
            errors.append(f"docs/README.md: missing {folder}/{doc.name}")
for card in cards:
    if f"`docs/areas/{card.name}`" not in claude:
        errors.append(f"CLAUDE.md: missing area card {card.name}")

# Every skill says when to use it, improves itself, stays short and is listed.
for skill in sorted((ROOT / ".claude/skills").glob("*/SKILL.md")):
    text = skill.read_text(encoding="utf-8")
    name = skill.parent.name
    if "Use " not in text.split("---")[1]:
        errors.append(f"skill {name}: description does not say when to use it")
    if name not in ("retro", "doc-audit") and "## Improve this skill" not in text:
        errors.append(f"skill {name}: no 'Improve this skill' step")
    if len(text.splitlines()) > 60:
        errors.append(f"skill {name}: over 60 lines, prune its lessons")
    if f"`{name}`" not in claude:
        errors.append(f"CLAUDE.md: missing skill {name}")

# 4. The simulation's copy of the numbers matches the game.
luau = (ROOT / "src/shared/Economy.luau").read_text(encoding="utf-8")
sim = (ROOT / "design/economy_sim.py").read_text(encoding="utf-8")

def numbers(key, block=luau):
    found = re.search(rf"\b{key} = \{{([^}}]*)\}}", block)
    return [float(x) for x in found.group(1).split(",") if x.strip()]

def upgrade(name):
    return re.search(rf"\t{name} = \{{(.*?)\n\t\}},", luau, re.S).group(1)

values = {}
for node in ast.parse(sim).body:
    if isinstance(node, ast.Assign):
        values[getattr(node.targets[0], "id", "")] = node.value

def check(label, game, model):
    if len(game) != len(model) or any(abs(a - b) > 1e-6 for a, b in zip(game, model)):
        errors.append(f"economy drift, {label}: game {game}, simulation {model}")

toys = [{k.arg: ast.literal_eval(k.value) for k in call.keywords} for call in values["TOYS"].elts]
tiers = re.findall(r"value = (\d+), health = (\d+).*?unlockCost = (\d+)", luau)
check("tier value", [float(t[0]) for t in tiers], [t["value"] for t in toys])
play = re.findall(r"squeezes = (\d+).*?playCost = (\d+)", luau)
check("squeezes", [float(t[0]) for t in play], [t["squeezes"] for t in toys])
check("play cost", [float(t[1]) for t in play], [t["play"] for t in toys])
check("fresh toys", [float(re.search(r"freshToys = (\d+)", luau).group(1))], [ast.literal_eval(values["FRESH"])])
aim = [float(x) for x in re.findall(r"aim(?:Perfect|Good) = ([\d.]+)", luau)]
if f"AIM_PERFECT,AIM_GOOD={aim[0]:g},{aim[1]:g}".replace("=0.", "=.").replace(",0.", ",.") not in sim:
    errors.append(f"economy drift, aim windows: game {aim}")
block = re.search(r"Economy\.Drift = \{(.*?)\n\}", luau, re.S).group(1)
game = {k: float(v) for k, v in re.findall(r"\b(\w+) = ([\d.]+)", block)}
game |= {"bracePerfect": game.pop("Perfect"), "braceGood": game.pop("Good")}
model = {k.arg: float(ast.literal_eval(k.value)) for k in values["DRIFT"].keywords}
if game != model:
    errors.append(f"economy drift, arrows: game {game}, simulation {model}")
check("tier health", [float(t[1]) for t in tiers], [t["hp"] for t in toys])
bonus = [float(x) for x in re.findall(r"(?:Common|Uncommon|Rare|Epic|Legendary|Mythic|Divine) = (0\.\d+)", re.search(r"Economy\.ToyBonus = \{(.*?)\}", luau).group(1))]
shelves = ast.literal_eval(values["BONUS"])
check("toy bonus", bonus, [shelf[0] for shelf in shelves])
check("unlock cost", [float(t[2]) for t in tiers], ast.literal_eval(values["UNLOCK"]))
stages = re.findall(r"stageCost = \{ (\d+), (\d+) \}", luau)
check("claw stage cost", [float(c) for pair in stages for c in pair], [c for pair in ast.literal_eval(values["STAGE"]) for c in pair])
check("claw stage value", [float(x) for x in re.search(r"Economy\.StageValue = \{(.*?)\}", luau).group(1).split(",")], ast.literal_eval(values["STAGE_VALUE"]))

for call_key, call in zip(values["UP"].keys, values["UP"].values):
    name = ast.literal_eval(call_key)
    spec = {k.arg: ast.literal_eval(k.value) for k in call.keywords}
    costs = [round(spec["base"] * spec["g"] ** l / 5) * 5 for l in range(spec["max"])]
    costs = [c * 2 if c >= 500 else c for c in costs]
    costs = [c if c < 10000 else c * 3 if c < 100000 else c * 2 for c in costs]
    check(f"{name} cost", numbers("cost", upgrade(name)), costs)

def rolls(name):
    block = re.search(rf"Economy\.{name} = \{{(.*?)\n\}}", luau, re.S).group(1)
    return [float(x) for x in re.findall(r"= ([\d.]+)", block)]

for name, key in (("Traits", "TRAITS"), ("Sizes", "SIZES")):
    copy = [float(x) for k in values[key].keywords for x in ast.literal_eval(k.value)]
    check(name.lower(), rolls(name), copy)

claw_levels = range(7)
check("claw perfect window", numbers("perfectWindow"), [round(0.060 + 0.006 * l, 3) for l in claw_levels])
check("claw good window", numbers("goodWindow"), [round(0.150 + 0.015 * l, 3) for l in claw_levels])
check("buyer multiplier", numbers("sellMultiplier"), [round(1 + 0.10 * l, 2) for l in range(11)])
check("hammer damage", numbers("damage"), [float(round(10 * 1.45 ** l)) for l in range(17)])
# The window, multiplier and damage formulas above mirror these lines of the simulation.
for formula in ("P=lambda l:10*1.45**l", "buyer=lambda l:1+.10*l",
                "perfect=lambda l:.060+.006*l", "good=lambda l:.150+.015*l"):
    if formula not in sim:
        errors.append(f"simulation formula changed, update tools/check_docs.py: {formula}")

print("\n".join(errors) if errors else f"OK: {len(docs)} docs checked, economy copies agree")
sys.exit(1 if errors else 0)
