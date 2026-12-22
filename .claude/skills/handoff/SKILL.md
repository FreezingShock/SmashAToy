---
name: handoff
description: Pass a finished thread branch to the integrator. Use when your part of a multi-thread job is done, or when the user says handoff.
---
# Handoff

1. Merge the latest `integration` into yours and resolve conflicts in your own files. Ask the owner about theirs.
2. Run `lune run tests/run` and `python3 tools/check_docs.py`.
3. Run `/retro` if you have not.
4. Push your branch.
5. Send the integrator: branch and head commit, what changed (2 or 3 lines), check results, what is untested, anything that needs the user.
