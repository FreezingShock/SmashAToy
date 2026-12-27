---
name: merge-branches
description: Merge thread branches into `integration`. Use when you are the integrator or a handoff arrives for you.
---
# Merge branches

Read `docs/guides/threads.md`. Independent pull requests merge themselves; you take the stacked, contested and broken ones.

1. Order: whatever others build on goes first (save format, then room sizes); Studio test tooling early; independent work any time. Tell owners the order.
2. Merge one branch at a time, with its handoff notes open.
3. After resolving a conflict, search for doubled functions and dropped hooks, not only conflict markers.
4. Before each push: the suites of the cards you touched, `python3 tools/check_docs.py`, `rojo build`. GitHub runs every suite.
5. After each merge, look at the `checks` run on `integration`. Red: fix it forward at once, before anything else merges; if you can't within the hour, revert that merge.
6. For a publish: put the label `publish-freeze` on the build's pull request and turn off auto-merge on every other one ([why](../../../docs/guides/threads.md#the-freeze-before-a-publish)). Give the Studio thread the build's commit, through the coordinator. Merging the pull request ends the freeze; then turn auto-merge back on for those that were ready.
7. Never merge into `main` unless Nate asks.

## Lessons

- A conflict once left two copies of `setPad` in the server.
- A doc that names a Git-ignored folder passes locally and fails in CI.
- When GitHub's checks get slower, look at "slowest" at the end of each share before raising a time limit.

## Improve this skill

Fix any step here that was wrong, slow or missing, and a lesson that no longer holds, in the same branch ([how](../../../docs/improvement.md#improving-a-skill)).
