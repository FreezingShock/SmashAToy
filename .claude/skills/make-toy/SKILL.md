---
name: make-toy
description: Add or change a breakable toy. Use when the task mentions new toys, a toy batch, remaking or polishing a toy, or a toy that will not break well.
---
# Make a toy

First load `freezingnexus:models` with the Skill tool, when it is listed.

A batch: make one toy first, then show the finished sheet once ([looks](../../../docs/guides/looks.md), step 5). Read `docs/reference/toy-style.md`, `docs/reference/modelling.md` and `docs/reference/toy-format.md`.

1. Write the toy in your batch's own `art/source/toys_<batch>.py` with an `ALL` list, so no two threads edit one file. Ids never change once shipped.
2. Build: `python art/source/toys.py src/shared/Toys <id>`. Read `biggest drop` and the part count.
3. Render with `art/source/sheet.py` (or `sheet_high.py`) and look at it.
4. `bash tools/test.sh toys models traits`.
5. In the pull request's "Studio checks": name the toy and what should fall off it.

## Lessons

- The Core holds whatever touches it. Put it on the far side of the neck from the part meant to fall.
- One stray voxel, or a prop touching both the part and the base, stops it falling.
- Render all of a batch small (420 px, 10 samples, four at a time takes 20 seconds) after every edit; faces and props go wrong in ways the numbers do not show.
- A full filling blows the part limit on large toys; use `surprise`.

## Improve this skill

Fix any step here that was wrong, slow or missing, and a lesson that no longer holds, in the same branch ([how](../../../docs/improvement.md#improving-a-skill)).
