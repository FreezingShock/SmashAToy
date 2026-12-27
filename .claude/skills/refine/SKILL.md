---
name: refine
description: Polish, simplify or modernise one existing screen, model or moment. Use when asked to refine, clean up, simplify, revamp or redo something, when something feels old or confusing, or when there is no other work.
---
# Refine

First load the one that fits: `freezingnexus:ui` for a screen, `models` for a model, `feel` for a moment with the Skill tool, when it is listed.

One pass makes one thing better. It adds no new feature.

1. **Pick.** What Nate named, or the first row under "Passes" in `docs/memory/roadmap.md`. A row can already be done: search the code for it before you start. Read that area's card, and Nate's words about it in project memory: never undo a look Nate chose.
2. **Look.** Make pictures of it as it is now ([previews](../../../docs/guides/previews.md)): desktop, phone, and its worst case (longest name, biggest number, empty, locked).
3. **Judge it as it is now**, as a ten-year-old on a phone who has never played and will not read. Which of these fail?

   | Question | Good means |
   |---|---|
   | What do I press? | One thing is clearly the biggest and brightest |
   | What do I get? | Shown by a picture and a number, not a sentence |
   | What just happened? | Motion, sound and a visible result |
   | Is anything extra here? | Nothing could be removed without loss |
   | Does it match the newest work? | Same frames, fonts, icons and detail as the best screen or model |
   | Does it run smoothly? | No more parts, effects or per-frame work than it needs |

4. **Fix what fails most**, at most three. Is it a whole new look? Then [looks](../../../docs/guides/looks.md) first. Remove before you add: a word, a number, a box, a color. Use the shared systems (`docs/reference/architecture.md`), never a second one. Screens: skill `build-screen`. Models: `add-model`.
5. **Compare once**, old and new side by side. Not clearly better at a glance? Leave the old one.
6. **Ask only about taste.** For a new look of something Nate chose or a whole model set, show two or three pictures. Otherwise decide, and list your choices.
7. **Close.** Delete the row in the roadmap, add what you noticed on the way as new rows, remove what the new version replaced, then `/retro` and `/handoff`.

## Lessons

- Nate's most common corrections: too busy, too big on screen, text too small or in an odd font, things clipping, the old version left beside the new one. Check for these five first.

## Improve this skill

Fix any step here that was wrong, slow or missing, and a lesson that no longer holds, in the same branch ([how](../../../docs/improvement.md#improving-a-skill)).
