---
name: doc-audit
description: Prune and verify the repo docs against the code. Use about every 20 merged pull requests, or when docs feel stale or long.
---
# Doc audit

1. Run `python3 tools/check_docs.py`.
2. Check each claim in `docs/reference/` against the code. Fix the doc, or add the gap to the area card if the code is what is behind.
3. Delete lessons and gaps in `docs/areas/` and `docs/memory/` that are now rules, checks, fixed or no longer true. Remove duplicates left by merges. A card near its size limit: split the area.
4. Look for contradictions between `CLAUDE.md`, rules and skills.
5. `python3 tools/studio/queue.py --count`: delete checks for things that were replaced, and join doubles. `docs/memory/decisions.md`: delete rows a later choice replaced.
6. Count what everyone edits: `git log --no-merges --name-only --format= -- src tests docs | sort | uniq -c | sort -rn | head -20`. A doc near the top needs splitting; for code, update `docs/guides/hub-files.md`.
7. Measure the waits under "Getting faster" in `docs/improvement.md` again, and shorten the longest.
8. Refill the passes in `docs/memory/roadmap.md`: `git log -1 --format=%cs -- <file>` finds what nobody has looked at for longest.
9. Report what you removed and why in the pull request.
