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
for name, limit in (("CLAUDE.md", 95), ("docs/memory/lessons.md", 40)):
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
    if "**Owns:**" in card.read_text(encoding="utf-8"):
        errors.append(f"docs/areas/{card.name}: has an old Owns line. Move its files to the Files table.")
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

# Every Studio check is its own complete file, so the Studio thread can run it cold.
known_needs = {"desktop", "phone", "gamepad", "real phone", "two players", "live", "nate"}
for file in sorted((ROOT / "docs/studio").glob("*.md")):
    if file.name == "README.md":
        continue
    text = file.read_text(encoding="utf-8")
    field = dict(re.findall(r"^- (Area|Needs|Do|Look for): (.+)$", text, re.M))
    where = f"docs/studio/{file.name}"
    for name in ("Area", "Needs", "Do", "Look for"):
        if name not in field:
            errors.append(f"{where}: no '- {name}:' line. The form is in docs/studio/README.md.")
    if "Area" in field and not (ROOT / f"docs/areas/{field['Area']}.md").exists():
        errors.append(f"{where}: Area '{field['Area']}' is not a card in docs/areas/.")
    for need in field.get("Needs", "desktop").split(","):
        if need.strip() not in known_needs:
            errors.append(f"{where}: unknown need '{need.strip()}'. Use {', '.join(sorted(known_needs))}.")

# 4. The simulation's copy of the numbers matches the game.
luau = (ROOT / "src/shared/Economy.luau").read_text(encoding="utf-8")
sim = (ROOT / "design/economy_sim.py").read_text(encoding="utf-8")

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
play = re.findall(r"rarity = .*?playCost = (\d+)", luau)
check("play cost", [float(t) for t in play], [t["play"] for t in toys])
check("fresh toys", [float(re.search(r"freshToys = (\d+)", luau).group(1))], [ast.literal_eval(values["FRESH"])])
aim = [float(x) for x in re.findall(r"aim(?:Perfect|Good) = ([\d.]+)", luau)]
if f"AIM_PERFECT,AIM_GOOD={aim[0]:g},{aim[1]:g}".replace("=0.", "=.").replace(",0.", ",.") not in sim:
    errors.append(f"economy drift, aim windows: game {aim}")
check("tier health", [float(t[1]) for t in tiers], [t["hp"] for t in toys])
bonus = [float(x) for x in re.findall(r"(?:Common|Uncommon|Rare|Epic|Legendary|Mythic|Divine) = (0\.\d+)", re.search(r"Economy\.ToyBonus = \{(.*?)\}", luau).group(1))]
shelves = ast.literal_eval(values["BONUS"])
check("toy bonus", bonus, [shelf[0] for shelf in shelves])
check("unlock cost", [float(t[2]) for t in tiers], ast.literal_eval(values["UNLOCK"]))
stages = re.findall(r"stageCost = \{ (\d+), (\d+) \}", luau)
check("claw stage cost", [float(c) for pair in stages for c in pair], [c for pair in ast.literal_eval(values["STAGE"]) for c in pair])

def rolls(name):
    block = re.search(rf"Economy\.{name} = \{{(.*?)\n\}}", luau, re.S).group(1)
    return [float(x) for x in re.findall(r"= ([\d.]+)", block)]

# the simulation reads the traits out of Economy.luau itself
copy = [float(x) for k in values["SIZES"].keywords for x in ast.literal_eval(k.value)]
check("sizes", rolls("Sizes"), copy)

# Upgrade prices and values, and the dice, need no check: the simulation reads them out of Economy.luau itself.
print("\n".join(errors) if errors else f"OK: {len(docs)} docs checked, economy copies agree")
sys.exit(1 if errors else 0)
