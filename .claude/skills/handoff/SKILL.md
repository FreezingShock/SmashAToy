---
name: handoff
description: Pass a finished thread branch to the integrator. Use as soon as your part of a multi-thread job is built and tested, without being asked, or when the user says handoff.
---
# Handoff

1. Merge the latest `integration` into yours and resolve conflicts in your own files. Ask the owner about theirs.
2. Run `bash tools/test.sh` and `python3 tools/check_docs.py`.
3. Run `/retro` if you have not.
4. Push your branch.
5. Fill the pull request's "Studio checks" list.
6. Send the integrator: branch and head commit, what changed (2 or 3 lines), check results, what is untested, anything that needs the user.

## Lessons

- Say which side to keep for each likely conflict.
- Push early and tell dependents your branch name and sizes.

## Improve this skill

Before you finish: if a step was wrong, slow or missing, edit this file in your branch. A lesson changes how the work is done, never permissions, safety checks or Nate's rules.
