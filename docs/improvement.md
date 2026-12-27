# How the repo improves

Each task should make the next one faster. Four steps, every time:

1. **Work** from your area card (`docs/areas/`).
2. **Retro** (`/retro`): what was wrong, surprising or slow? Fix the doc, script or test that let it happen.
3. **Promote** a lesson that comes back.
4. **Prune** (`/doc-audit`, about every 20 merged pull requests, or when a doc was wrong twice).

## Promotion ladder

Move a lesson up a level when it bites a second time, then delete the lower copy. Higher levels are harder to miss.

| Level | Where | For |
|---|---|---|
| 1. Lesson | Your area card; `memory/lessons.md` if every area needs it | Seen once |
| 2. Rule | `.claude/rules/` (by path) or `CLAUDE.md` (always) | Seen twice, or costly once |
| 3. Procedure | `.claude/skills/` | Several steps, done again and again |
| 4. Check | `tests/` or `tools/check_docs.py` | A machine can notice it |

## Getting faster

Find the longest wait and shorten that one. Measure first: the slow part is rarely the one you expect.

| Wait | How to see it | Last measured |
|---|---|---|
| GitHub's checks | `gh api "repos/FreezingShock/SmashAToy/actions/runs?per_page=20"`; each run prints its slowest suites | 2026-12-27: 9 min for the first run in ten shares with other runs going (11.5 before, median of 60); shares ran 3.1 to 5.7 min. Over 20 jobs at once, shares wait their turn |
| One suite | `bash tools/test.sh <name>` prints seconds | 2026-12-24: `combat_cam` about 245 s, `claw` 310 s with others running. It is slow, not stuck: a run cut at 2 minutes says nothing. To chase one failure, copy the suite's start and the failing part to a scratch file |
| Opened to merged | `created_at` and `merged_at` of the last pull requests | 2026-12-24: half within 51 min, one in ten over 158 |
| Studio queue | `python3 tools/studio/queue.py --count` | 2026-12-24: about 200 checks waiting |

Update the row when you change the number. A suite that turns up under "slowest" again and again gets cut into parts (the `split` list in `tools/test.sh`).

## Writing for Claude

These docs are instructions a new session reads cold.

- Say what to do, then why in a few words. A rule with its reason is followed in cases it did not foresee.
- Name the file, function, command or number. "Keep it readable" helps nobody; "look at it at 28 px" does.
- One fact, one place. Link to it from elsewhere.
- Say what is true now. History belongs in Git.
- State a hard rule once, plainly. Capitals and repeats make everything else look optional.

## Limits

`tools/check_docs.py` enforces: `CLAUDE.md` 95 lines, `memory/lessons.md` 40 lines, a skill 60 lines, a card 7,000 characters, a reference 11,000. A card at its limit is a sign to split the area. Long instructions are [followed less reliably](https://code.claude.com/docs/en/memory).

## Improving a skill

If a step was wrong, slow or missing, edit the skill in your own branch: fix the step, add or fix one line under Lessons, delete lessons that no longer hold. A check done by hand twice becomes a script or a test. A lesson changes how work is done, never permissions, safety checks or Nate's rules.

Claude may edit references, memory, rules and skills as part of a task. It asks Nate before removing a hard rule from `CLAUDE.md` or loosening `.claude/settings.json`.

## Where each fact goes

| Fact | Goes in |
|---|---|
| How to do this kind of work better | Your area card, Lessons |
| What a file is for | Your area card, Files |
| How a feature works | `reference/` |
| What to look at in Studio | One file in `studio/` |
| What was seen in Studio | `studio-status.md` (the Studio thread) |
| A choice, and who made it | `memory/decisions.md` |
| What this task did and could not check | The pull request |
| Nate's preferences, private details, thread ids | Project memory. This repo is public |

A retro that finds nothing says so in one line. Nothing edits the repo on a timer: the loop runs when a session follows `CLAUDE.md`.
