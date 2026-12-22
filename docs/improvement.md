# How the repo improves

Every finished task should leave the next one easier. The loop:

1. **Work**, reading your area card (`docs/areas/`) and what it lists.
2. **Retro** (`/retro`): what was wrong, surprising or slow? Put it in your area card, and a few lines in the pull request.
3. **Promote** lessons that keep mattering.
4. **Prune** (`/doc-audit`, about every 20 merged pull requests, or when a doc is wrong twice): delete what is stale or repeated.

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

- `CLAUDE.md` stays under 80 lines, `memory/lessons.md` under 40, each card under 7,000 characters and each reference under 11,000. The check enforces all of them. Claude Code's own advice is [under 200 lines](https://code.claude.com/docs/en/memory), because long instructions are followed less reliably.
- A card near its limit is a sign to split the area, not to cram.
- A retro that finds nothing says so in one line. Do not invent lessons.
- Claude may edit reference, memory, rules and skills as part of a task. It asks first before removing a hard rule in `CLAUDE.md` or loosening `.claude/settings.json`.
- Every change goes through a pull request, so you see what Claude taught itself before it sticks.

## Where each kind of fact goes

| Fact | Goes in |
|---|---|
| How to do this kind of work better | Your area card, Lessons |
| What a file is for | Your area card, Files |
| How a feature works | `reference/` |
| Whether it works in Studio | `studio-status.md` |
| A choice, and who made it | `memory/decisions.md` |
| What this task did, checked and could not check | The pull request. Not a file |
| Nate's preferences, private details, thread ids | Project memory. This repo is public |

There used to be one retro file per task. 49 of 73 code merges skipped it, so that record moved to the pull request (2026-12-22).

## What is and is not automatic

The checks run on every pull request (`.github/workflows/checks.yml`). The retro runs only when a Claude session follows `CLAUDE.md` or you type `/retro`. Nothing edits the repo on a timer.
