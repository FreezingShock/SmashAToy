# Toys

Designing and generating breakable toys.

**Owns:** `art/source/toys.py`, `art/source/toys_high.py`, `art/source/toys_common_epic.py`, `art/source/voxlib.py`, `src/shared/Toys/`. A new batch gets its own `art/source/toys_<batch>.py`, so parallel threads never edit one file.

**Read:** [toy-style](../reference/toy-style.md), [modelling](../reference/modelling.md), [toy-format](../reference/toy-format.md), `art/README.md`

**Check:** regenerate, then `lune run tests/run`. Render with `art/source/sheet.py` and look at it.

## Lessons

- Put the Core on the far side of the neck from the piece meant to fall, or it never topples.
- Read the printed `biggest drop`: a neck that looks thin can be held by one stray voxel.
- Toys are data (boxes of voxels), not meshes, so they can break and live in Git.

## Gaps

- The Legendary to Divine toys have never been loaded in Studio: check part count, frame rate, and whether 15-stud toys fit the pad and claw machine.
- A full server of trophy shelves could reach about 30,000 parts. Check frame rate on a phone.
