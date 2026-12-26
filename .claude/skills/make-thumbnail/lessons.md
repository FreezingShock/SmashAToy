# Thumbnail log

One line per picture: what worked; what failed; time; the user's verdict. Newest first.

- 12-26 ad set: Nate dropped BOSS ("doesnt show enough about gameplay") and wanted a common toy behind START. An ad shows only what the game has: `game_hammer` instead of the kit's own hammer, and a number that is true for the toy AND its trait (they multiply: a rainbow Horizon Hamster is 1 in 50 billion, not 25 million). Keep figures clear of a split line, since each side has its own colors.
- 12-26 new toys: rainbow hamster, Galaxy Zodiac Ram under the first-person hammer, Galaxy Trench Turtle in SMASH. A speckled coat hides which toy it is, so set `shape` near 1. Pick a toy with a big flat face, compare several at 200 px first, and hit it on the side: a hit near the head shatters the face. `gap` in the outline keeps a dark line between a violet toy and a violet line. Nate: "these are all really good".
- 12-26 galaxy pass: Nate liked all seven, and the small bacon rig ("kind of cute"), then asked for a rarer galaxy toy in the smashing picture and a galaxy hamster, both with "a much better colored and thicker outline" like Chop a Tree's egg. Now a 26 px bright violet line over a deep violet glow. A galaxy coat hides a toy's face: `light_eyes` makes the eyes glow and thins the pale specks. Purple toys need a green, orange or cyan room. Nate then asked for a rainbow hamster and a different toy in each smashing picture.
- 12-26 layered set, second render: the full-size look showed what drafts could not: old print under the suit's shirt, stripes where bent limbs overlap, blown-out fists, the outline shining through voxel gaps (all fixed in the kit). Coins and piles low in the frame fell out of it, so check every `front` layer. The PC's graphics card took 9 to 22 s a layer at 256 samples; the cloud 1 to 3 min at 144. A single changed layer can be packed, rendered alone and dropped among the old plates. Verdict not in yet.
- 12-26 layered set (`stage.py`, seven scenes): Nate approved all seven ideas from the first drafts, but not the plain sky backgrounds or the stand-in workers; now the real Arcade in one color and workers in their catalog clothes. Drafts at a third size take 10 s each. Finished drafts showed what bare ones hid: words over hair and hats, backgrounds too dark beside the research pictures, a red hammer lost on a red toy. Verdict on the finished set not in yet.
- 12-26 finishing: layered shots give clean lines; masks traced from old flat renders come out rough.
- page set 6 to 10 (12-24): the game's own weapons work in first person through `held` in `storefront.py`; draft the version with words first, since the words hid faces in four of five; compare candidate toys in one small sheet before staging one; verdict not in yet.
- page set (12-23, `art/source/storefront.py`): bright flat light, one saturated background color per picture, separate layers; first person worked once both hands sat inside the frame; a dark reflective coin looked brown, so it needs some light of its own; drafts at 0.3 size found every fault; rendered in the cloud, not on the PC; verdict not in yet.
- first person (planned only, nothing rendered): rules and the needed `thumb.py` changes are in `first-person.md`; about 10 min of writing; no verdict.
- second hammer (milk_cat, new character, mirrored, SMASH TOYS!): check hair against the words (two buns covered the bottom of S and H; `title.over` puts letters in front, and size 186 with a nudge up cleared the hammer too); a chunk landed behind a leg, so set `chunks` by hand on a mirrored shot; a cube seen through a gap left a red dot (fixed in `outline.py`); words and lines can be redrawn from the saved render without rendering again. About 20-25 min of work, final render 5 min (estimates); verdict not in yet.
- v4 red (title, chunks under SMASH, red toy line, dark red filling): player line and words read at 300 px; the dark filling reads less like a smash than orange did; re-render about 5 min; user asked for it, verdict not in yet.
- v4 title: user loves the player outline and the words; changed the toy's gold line to red and the filling back to v5's dark red.
- v4 gold toy line: asked for by the user, later replaced by red.
- v4 24 px white line: user asked for thicker after 12 px; approved.
- v4 12 px white line: user asked for thick white instead of thin black.
- v5 (darker red filling, small impact flash): not picked.
- v4: hammer pulled back so the missing corner shows; user: "v4 is great".
- v3: contact and a big flash; darker, and the hammer hid the damage.
- v2: fixed the lunge, added background and coins; the hammer sat past the hit.
- v1: test B with a thin dark line beat two others; the legs looked weird and the action was unclear.
- Standing rule: no image generation model; Blender renders are the final picture.
