# Map

The indoor arcade hall (spawn) and each player's own room.

**Owns:** `src/server/World.luau`, `src/shared/MapLayout.json`, `tools/greybox/`

**Read:** `tools/greybox/README.md`, the [layout plan](https://claude.ai/artifact/UBKriWnq4qAuRS2Txo1WbJ), the [walkable greybox](https://claude.ai/artifact/TLmk2b8J7RzVwfDzkraTxH)

**Check:** `python3 tools/greybox/check.py` (overlaps, gaps under 6 studs), `lune run tests/run`.

## Rules

- Sizes and positions come from `src/shared/MapLayout.json` (studs). Change the layout there, not in code.
- One server, 6 player rooms of 72×72, 3 per side. Nate wants a big centre with vending machines, conveyor belts both directions and shops.

## Lessons

- Greybox first and walk it, then build in Roblox.

## Gaps

- Open question: should a new player spawn facing something smashable, or facing the claw (the current plan)?
- Shop and machine names in the hall are placeholders.
