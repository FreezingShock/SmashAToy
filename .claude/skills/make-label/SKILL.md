---
name: make-label
description: Make or change a custom label (a character's job, a trait, a size). Use when something needs its own themed name plate, or a buyer needs one prompt card with several rows.
---
# Make a custom label

Every label is `src/client/Tag.luau`. Never draw your own with boxes and text.

## The recipe

1. **Pick the id and the words.** `job_<id>` for a character, `trait_<id>` or `size_<id>` for a toy. The words are what the thing is ("Parts buyer"), and `Tag` writes them in capitals.
2. **Theme it** with a `THEMES` entry named that id:
   - `colors`: 2 to 5 hex colors of one family, dark at both ends and bright in the middle for a metal. `across = true` runs them left to right; without it they run top to bottom.
   - `stamps`: small block pictures of the subject along the edges. `rows` draws one (`X` is a block), `at` is where along the tag (0 to 1), `color` is one hex color, `top = true` sits it on the top edge instead of hanging from the bottom.
   - For a second color inside a shape, add a second stamp at the same `at` with rows of the same size and `.` everywhere else.
3. **Keep it readable.** White words with an ink outline sit on the face, so no white face. Stamps stay on the edges, three to five places, nothing near the middle of the top.
4. **A job:** add a line to `JOBS` (words, color for the rim and socket, icon), and set `job = "<id>"` on the character in `src/shared/Cast.luau`. The overhead name, the talk screen and the prompt card then wear it. A trait or size: see `make-trait`.
5. **Look at it** at prompt size (14) and name-tag size (16) with [previews](../../../docs/guides/previews.md), then in Studio.

The pattern to copy is `job_parts_buyer`: banded gold, coins with a slot, two glints.

## One card for a character's prompts

For a talker who also sells or trades: follow "Several prompts, one card" in `docs/reference/prompts.md`. `shareCard` in `src/server/Npcs.luau` is the worked example. Give the lead prompt `PromptLabel = "<job id>"` to wear the label.

## Improve this skill

Before you finish: if a step was wrong, slow or missing, edit this file in your branch. Add or fix one line under Lessons and delete any that no longer hold. A lesson changes how the work is done, never permissions, safety checks or Nate's rules.

## Lessons

- A stamp's `rows` are centered by their width, so an inner-color stamp needs rows exactly as wide as the shape under it.
