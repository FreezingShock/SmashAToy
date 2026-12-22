---
name: doc-audit
description: Prune and verify the repo docs against the code. Use about every 20 merged pull requests, or when docs feel stale or long.
---
# Doc audit

1. Run `python3 tools/check_docs.py`.
2. Check each claim in `docs/reference/` against the code. Fix the doc, or add the gap to the area card if the code is what is behind.
3. Delete lessons and gaps in `docs/areas/` and `docs/memory/` that are now rules, checks, fixed or no longer true. Remove duplicates left by merges. A card near its size limit: split the area.
4. Look for contradictions between `CLAUDE.md`, rules and skills.
5. `docs/studio-status.md`: compare it with the Studio thread's latest reports and the merged pull requests. `docs/memory/decisions.md`: delete rows a later choice replaced.
6. Count what everyone edits: `git log --no-merges --name-only --format= -- src tests docs | sort | uniq -c | sort -rn | head -20`. A doc near the top needs splitting; for code, update `docs/guides/hub-files.md`.
7. Report what you removed and why in the pull request.
