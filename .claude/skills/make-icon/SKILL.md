---
name: make-icon
description: Draw, add or upload a game icon or image. Use before drawing any icon, when a screen needs a picture, or when an image has to be uploaded to Roblox.
---
# Icons and images

Read `docs/reference/icons.md`.

1. Check the name is not already there, and that no other thread is drawing it. The icon set thread owns the look.
2. Add it to `art/icons/icons.py` (`traits.py` for traits and sizes), run `python3 art/icons/build.py`, look at it at 28 px.
3. A changed sheet must be uploaded again. Uploading puts it on Nate's Roblox account: it is done by the thread on Nate's computer, with Nate's go-ahead.
4. Put the Image ids in `src/shared/IconIds.luau` in a commit. Until then the sheet's row stays 0.

## Lessons

- New icons go in the next free cell, so untouched sheets keep their ids.
- Two threads drew the same weapon icons at once: ask first.
- A long asset id sent in a chat message can arrive blanked or cut. Commit it, then read it back.

## Improve this skill

Before you finish: if a step was wrong, slow or missing, edit this file in your branch. Add or fix one line under Lessons and delete any that no longer hold. A lesson changes how the work is done, never permissions, safety checks or Nate's rules.
