---
name: handoff
description: Get a finished branch into `integration`. Use as soon as your part is built and tested, without being asked, or when the user says handoff or merge.
---
# Handoff

1. Merge the latest `integration` into your branch. Resolve conflicts in your own files; ask the owner about theirs. Look for doubled functions and rows, not only conflict markers.
2. Run your card's suites and `python3 tools/check_docs.py`. GitHub runs the rest.
3. Retro, now: it is skipped when left for later. Put a lesson that changes the next task in your card (skill `retro` has the rest), and a file in `docs/studio/` for anything a player can see. Something new and big to look at? It has had its one look from outside ([looks](../../../docs/guides/looks.md)).
4. Push, and fill in the pull request. Players read its title in the changelog ([rules](../../../docs/reference/changelog.md)).
5. Who merges? [threads](../../../docs/guides/threads.md#merging) lists what goes to the integrator. Everything else you merge yourself: mark it ready, check that no [publish freeze](../../../docs/guides/threads.md#the-freeze-before-a-publish) is on, then turn on auto-merge, so it lands when `checks` is green. Frozen? Leave it ready and try again after the publish.
6. End the turn; the merge or a failure wakes you. No `sleep` loops. Red checks or a new conflict: fix them the same turn. Never skip a test to get green.
7. Merged? Say so, and say it has not been seen in Studio yet. End with what Nate should play once it is live: three to five lines, where to go, what to do, what to judge, the least certain first.
8. Nate's notes from playing are one batch for that area: list each one, do them all in one branch and one build, and answer note by note.

To the integrator, send: branch and commit, what changed in two lines, what must land first, which side to keep in each likely conflict, what is untested, what needs Nate.

## Lessons

- Auto-merge from a cloud session: `gh api -X POST repos/<owner>/<repo>/pulls/<n>/ccr/ready_for_review`, then `gh api -X PUT repos/<owner>/<repo>/pulls/<n>/ccr/auto_merge -f merge_method=squash`.
- A failed `checks` whose jobs say cancelled is the old run, stopped by your newer push. Nothing to do or say. Collect fixes and push once.
- Push early and tell threads that depend on you your branch name and sizes.

## Improve this skill

Fix any step here that was wrong, slow or missing, and a lesson that no longer holds, in the same branch ([how](../../../docs/improvement.md#improving-a-skill)).
