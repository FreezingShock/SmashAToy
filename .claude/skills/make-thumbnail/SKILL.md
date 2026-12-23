---
name: make-thumbnail
description: Make a game thumbnail or ad picture in Blender from the asset library. Use when asked for a thumbnail, a new pose, character, face, toy or angle for one, or words on one.
---
# Thumbnails

1. Read `.claude/skills/make-thumbnail/lessons.md`, newest lines first, and `art/blender/thumbkit/README.md`.
2. What gets clicks is the user's `roblox-thumbnail-ctr` skill, if this computer has it. Follow it there; do not copy it here.
3. The library is the `thumb-kit` folder in the Blender working folder. If it is missing, say so; do not rebuild a scene by hand.
4. For a first-person shot (the player's own hands and tool up front), read `.claude/skills/make-thumbnail/first-person.md`. The kit cannot render one yet.
5. Copy the closest recipe in `art/blender/thumbkit/recipes/`. Change data, not code: pose, grip, face, outfit, toy, bite, camera, words.
6. Run `preview`. For a choice between looks, put the recipes in one `sheet`. Fix faults: floating feet, hand off the handle, limbs cutting, covered face, hair or a hammer over a letter, a flying piece behind a leg, a bite that does not read, hidden letters.
7. Run `check`, then look at it at full size and at 300 px wide.
8. Reject and fix it if: the game title and the picture disagree; the action or the payoff (broken toy, coins) is unclear without reading anything else; there is no one thing to look at first; it looks flat; it shows a number, reward or feature the game does not have; or it uses a real person or another game's art.
9. One `final` render. It runs at low priority. If Studio is being filmed or timed on the same computer, render nothing until it is over.
10. Show it with the earlier picture side by side. Add the user's verdict to the log.

## Add to the library, so the next picture is faster

- Pose: a row in `poses.json`. Grip: a row in `grips.json`.
- Face: a function in `make_textures.py`, then run it. Outfit: a line in its `looks`.
- Hair or prop: build it in `make_library.py`, rebuild the library, add it to `manifest.json` with source and whether it may be shared.
- Toy: nothing to add; any file in `src/shared/Toys` loads by name.

## Lessons

- Approved look: thick white line on the player, huge yellow words in the two top corners, a red line on the toy, dark red filling.
- A white toy reads far better than a yellow or busy one; try four in one `sheet` before choosing.
- A wide bite on a narrow-headed toy removes what names it. Keep the face; lower `across` and `down`.
- Words go behind the player and toy only. Keep flying pieces below them, or the word cannot be read.
- Never commit `.blend`, mesh, texture or clothing files, or finished pictures that show Roblox items; the repo is public and the items are Roblox's.

## Improve this skill

Before you finish: add one line to `.claude/skills/make-thumbnail/lessons.md` (what worked, what failed, time, verdict). If a step was wrong or slow, fix it here or in the scripts in your branch. A lesson changes how the work is done, never permissions, safety checks or the user's rules.
