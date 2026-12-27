---
name: make-icon
description: Draw, add or upload a game icon or image. Use before drawing any icon, when a screen needs a picture, or when an image has to be uploaded to Roblox.
---
# Icons and images

First load `freezingnexus:showcase` for the game icon, `freezingnexus:assets` for any other with the Skill tool, when it is listed.

Read `docs/reference/icons.md`.

1. Check the name is not already there, and that no other thread is drawing it. The icon set thread owns the look.
2. Add it to `art/icons/icons.py` (`traits.py` for traits and sizes), run `python3 art/icons/build.py`, look at it at 28 px.
3. A new or changed sheet has to be uploaded: merge it, then follow `docs/guides/uploading.md`. It runs on GitHub, with no computer and no approval; show Nate the picture when you start it and say when it is up.
4. `python3 tools/upload/ids.py apply <run id>` puts the ids where the game reads them. Commit that. Until then the sheet's row stays 0.

## Lessons

- New icons go in the next free cell, so untouched sheets keep their ids.
- Two threads drew the same weapon icons at once: ask first.
- Never pass an asset id by hand or in chat: it can arrive blanked or cut. `ids.py apply` reads it from the run.

## Improve this skill

Fix any step here that was wrong, slow or missing, and a lesson that no longer holds, in the same branch ([how](../../../docs/improvement.md#improving-a-skill)).
