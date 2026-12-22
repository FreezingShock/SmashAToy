# How the repo improves

Every finished task should leave the next one easier. The loop:

1. **Work**, reading your area card (`docs/areas/`) and what it lists.
2. **Retro** (`/retro`): what was wrong, surprising or slow? Record it in `retros/` and your area card.
3. **Promote** lessons that keep mattering.
4. **Prune** (`/doc-audit`, about every five retros): delete what is stale or repeated.

## Promotion ladder

Move a lesson up when it bites a second time. Each step is harder to ignore than the last.

| Level | Where | Use for |
|---|---|---|
| 1. Lesson | Your area card, or `memory/lessons.md` if every area needs it | Seen once |
| 2. Rule | `.claude/rules/` (by path) or `CLAUDE.md` (always) | Seen twice, or costly once |
| 3. Procedure | `.claude/skills/` (each improves itself when used) | Several steps done repeatedly |
| 4. Check | `tests/` or `tools/check_docs.py` | A machine can detect it |

After promoting, delete the lower copy. One fact lives in one place.

## Limits

- `CLAUDE.md` stays under 80 lines, `memory/lessons.md` under 40, each area card under 60. The check enforces all three. Claude Code's own advice is [under 200 lines](https://code.claude.com/docs/en/memory), because long instructions are followed less reliably.
- A retro that finds nothing says so in one line. Do not invent lessons.
- Claude may edit reference, memory, rules and skills as part of a task. It asks first before removing a hard rule in `CLAUDE.md` or loosening `.claude/settings.json`.
- Every change goes through a pull request, so you see what Claude taught itself before it sticks.

## What is and is not automatic

The checks run on every pull request (`.github/workflows/checks.yml`). The retro runs only when a Claude session follows `CLAUDE.md` or you type `/retro`. Nothing edits the repo on a timer.
