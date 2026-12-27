---
name: retro
description: Record what a finished task taught and update the docs. Use before opening or updating a pull request, or when the user says retro.
---
# Retro

1. Look at what changed: `git diff` against `integration`, plus what went wrong or surprised you, and any correction the user made.
2. Fix docs the change made wrong: `docs/reference/`, `README.md`, `.claude/rules/`.
3. Your area card in `docs/areas/`: add only lessons that would change how the next task is done, and update its gaps and Files table. A lesson every area needs goes in `docs/memory/lessons.md`. If it is already written, promote it (ladder in `docs/improvement.md`).
4. `docs/memory/decisions.md`: add choices made, with the reason and who made them. Never record your own assumption as the user's choice.
5. `docs/memory/roadmap.md`: only when the project-wide order of work changes.
6. One file in `docs/studio/` for anything a player can see ([how](../../../docs/studio/README.md)). Fill the pull request's "Retro" part in a few lines: skills followed, what surprised you, what you could not check.
7. For each skill you used: fix a wrong step and update its Lessons. A process you repeated that has no skill gets a new one in `.claude/skills/` and a row in `CLAUDE.md`.
8. What did you wait for longest? Shorten it, or write it with its minutes under "Getting faster" in `docs/improvement.md`.
9. Run `python3 tools/check_docs.py` and fix what it reports.

State only what you verified. "Passes the mock test" is not "works in Studio".
