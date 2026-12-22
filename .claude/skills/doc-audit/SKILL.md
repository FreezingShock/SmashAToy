---
name: doc-audit
description: Prune and verify the repo docs against the code. Use about every five retros, or when docs feel stale or long.
---
# Doc audit

1. Run `python3 tools/check_docs.py`.
2. Check each claim in `docs/reference/` against the code. Fix the doc, or add the gap to `docs/memory/roadmap.md` if the code is what is behind.
3. Delete lessons that are now rules, checks or no longer true.
4. Look for contradictions between `CLAUDE.md`, rules and skills.
5. Fold retros older than the last ten into lessons or decisions, then delete them (git keeps them).
6. Report what you removed and why in the pull request.
