---
name: retro
description: Record what a finished task taught and update the docs. Use before opening or updating a pull request, or when the user says retro.
---
# Retro

1. Look at what changed: `git diff` against the base branch, plus what went wrong or surprised you, and any correction the user made.
2. Fix docs the change made wrong: `docs/reference/`, `README.md`, `.claude/rules/`.
3. `docs/memory/lessons.md`: add only what would change how the next task is done. If it is already there, promote it (ladder in `docs/improvement.md`).
4. `docs/memory/decisions.md`: add choices made, with the reason and who made them. Never record your own assumption as the user's choice.
5. `docs/memory/roadmap.md`: remove finished items, add gaps found.
6. Write `docs/retros/YYYY-MM-DD-short-name.md` from `docs/retros/TEMPLATE.md`, 15 lines at most.
7. Run `python3 tools/check_docs.py` and fix what it reports.

State only what you verified. "Passes the mock test" is not "works in Studio".
