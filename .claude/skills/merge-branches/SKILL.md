---
name: merge-branches
description: Merge thread branches into `integration`. Use when you are the integrator or a handoff arrives for you.
---
# Merge branches

Read `docs/guides/threads.md`.

1. Order: whatever others build on goes first (save format, then room sizes); Studio test tooling early; independent work any time. Tell owners the order.
2. Merge one branch at a time, with its handoff notes open.
3. After resolving a conflict, search for doubled functions and dropped hooks, not only conflict markers.
4. Before each push: `bash tools/test.sh`, `python3 tools/check_docs.py`, `rojo build`.
5. Gather the merged "Studio checks" and pass them to the tester in one message, through the coordinator.
6. Never merge into `main` unless Nate asks.

## Lessons

- A conflict once left two copies of `setPad` in the server.
- A doc that names a Git-ignored folder passes locally and fails in CI.
- The full test takes about two minutes; if it takes much longer, the mock has a slow path: find it.

## Improve this skill

Before you finish: if a step was wrong, slow or missing, edit this file in your branch. Add or fix one line under Lessons and delete any that no longer hold. A lesson changes how the work is done, never permissions, safety checks or Nate's rules.
