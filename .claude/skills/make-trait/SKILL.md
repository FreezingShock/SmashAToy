---
name: make-trait
description: Add or change a random toy trait or size. Use when the task mentions traits, prefixes, rarity rolls, auras or toy sizes.
---
# Make a trait or size

Follow "Adding one" in `docs/reference/traits.md`, then:

1. `bash tools/test.sh traits toys run`.
2. Add `trait_<id>` or `size_<id>` art (skill `make-icon`).
3. In "Studio checks": the glow must not wash out the face, and the tag must not cover the health bar.

## Lessons

- Players pick the best of four rolls on a shelf, so balance for the best roll, not the average: the first values made the game 31% faster.
- Put a new card at the END of `CardPicture.Names`, never in `Traits.List` order. Changing odds breaks the numbers written in `tests/claw`, `claw_player` and `book`.
- Galaxy glowed so hard in Studio that faces vanished; renders did not show it.

## Improve this skill

Before you finish: if a step was wrong, slow or missing, edit this file in your branch. Add or fix one line under Lessons and delete any that no longer hold. A lesson changes how the work is done, never permissions, safety checks or Nate's rules.
