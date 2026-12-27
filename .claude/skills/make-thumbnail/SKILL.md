---
name: make-thumbnail
description: Make a game thumbnail, icon or ad picture in Blender from the asset library. Use when asked for a thumbnail, a game icon, a new pose, character, face, toy or angle for one, or words on one.
---
# Thumbnails

First load `freezingnexus:showcase` with the Skill tool, when it is listed.

1. Read `.claude/skills/make-thumbnail/lessons.md`, newest lines first, and `art/blender/thumbkit/README.md`.
2. What gets clicks is the user's `roblox-thumbnail-ctr` skill, if this computer has it. Follow it there; do not copy it here.
3. The library is the `thumb-kit` folder in the Blender working folder. If it is missing, say so; do not rebuild a scene by hand.
4. Pick the pattern from `marketing/research/thumbnails-selling.md` and `thumbnails-smashing.md` in the shared files. One thing to look at; a set is some with words, some with a real number, some with none.
5. Copy the closest scene in `art/blender/thumbkit/scenes/` and change data, not code. `stage.py ... --draft --sheet` draws every scene in about 10 s each. Fix faults: a subject cut by the frame, floating feet, a covered face, a toy whose face is hidden, coins that did not come from a broken toy.
6. Finish the drafts with words too, before any full render: most faults only show then.
7. Render layers with no lines, filters or words, then finish with `finish.py` (FINISH.md); fix every `FIX:` line it prints and look at the result at phone size (about 360 px wide).
8. A before and after shows one character on both sides, with the same skin, face shape and hair. Only gear, pose, mood and surroundings change.
9. Reject and fix it if: the title and picture disagree; the action or payoff is unclear without reading; it shows a number, reward, mechanic or feature the game does not have; or it uses a real person or another game's art.
10. Show it with the earlier picture side by side. Add the user's verdict to the log. Nothing goes on the Roblox page without the user.

`thumb.py` with `recipes/` still redraws the two approved hammer pictures.

## A game icon

Use `icon.py` and `icons/` (README, "Icons"), not a cropped thumbnail. One face or one pair fills the square; it must read at 48 px. The hammer never touches the toy: Roblox bars violent contact in icons. Change the recipe or the page's settings first; render only a new part.

## Add to the library, so the next picture is faster

- Pose: a row in `poses.json`. Grip: a row in `grips.json`. Scene: a file in `scenes/`.
- Face: a function in `make_textures.py`, then run it. Outfit: a line in its `looks`.
- Hair or prop: build it in `make_library.py`, rebuild the library, add it to `manifest.json` with source and whether it may be shared.
- Toy: nothing to add; any file in `src/shared/Toys` loads by name.

## Lessons

- Approved look: thick pure white line on the player, huge flat bright yellow words, a red line on the toy, dark red filling.
- Background: the game's own Arcade, blurred and pushed to one bright color the toy and the tool do not have (Nate, 12-26: the plain skies had to go). Toy, tool and room need three different colors: a red hammer on a red toy ran together.
- Leave the top quarter empty when there are words: aim the camera higher and let feet go out of frame, not hats or faces.
- A white toy reads far better than a yellow or busy one; try four in one `sheet` before choosing.
- A wide bite on a narrow-headed toy removes what names it. Keep the face; lower `across` and `down`.
- Words go behind the player and toy only. Keep flying pieces below them, or the word cannot be read.
- Never commit `.blend`, mesh, texture or clothing files, or finished pictures that show Roblox items; the repo is public and the items are Roblox's.

## Improve this skill

Before you finish: add one line to `.claude/skills/make-thumbnail/lessons.md` (what worked, what failed, time, verdict). If a step was wrong or slow, fix it here or in the scripts in your branch. A lesson changes how the work is done, never permissions, safety checks or the user's rules.
