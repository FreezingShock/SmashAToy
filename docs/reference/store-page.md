# Roblox game page

The files Nate uploads by hand are in `art/store/`: `icon-1024.png`, `icon-512.png`, `thumbnail-1920x1080.png`, `description.txt`.

- **Genre:** Simulation, Incremental Simulator (proposed). Runner-up: Tycoon. The form locks a choice for 3 months.
- **Limits on the form (2026-12-22):** jpeg, png or bmp under 3 MB; icon 1:1, thumbnail 16:9; description 1,000 characters. Emoji can count as more than one, so the text stays under 1,000 bytes too.
- **Rules:** show only what players will find. No hashtags or control lists in the description. Keep the thumbnail's bottom edge clear, the player count covers it. Sources: [icons](https://create.roblox.com/docs/production/publishing/experience-icons), [thumbnails](https://create.roblox.com/docs/production/publishing/thumbnails), [descriptions](https://create.roblox.com/docs/production/publishing/descriptions), [genres](https://create.roblox.com/docs/production/publishing/experience-genres).

## The icon (2026-12-26)

Three new ideas, uh-oh, smasher and boom, are made with `art/blender/thumbkit/icon.py` ([thumbkit](../../art/blender/thumbkit/README.md)). Finished files are in the shared files under marketing, icons. Nate has not picked one, so `art/store/` still holds the old icon.

## The page set (icons and thumbnails)

`art/source/storefront.py` makes four icons and ten thumbnails, each with the SMASH A TOY words and without. The words are the game logo's own letters, rebuilt as 3D blocks. The player and hammer come from the thumb-kit library (off the repo, see [thumbkit](../../art/blender/thumbkit/README.md)); `pip install bpy` renders it all without Blender or a graphics card.

```
lune run tools/dump_models /tmp/models.json
lune run tools/dump_props /tmp/props.json boba_axolotl:rainbow boba_axolotl:golden
python art/source/storefront.py <shot|all> /tmp/models.json <out dir> --library <thumb-kit> --scale .3 --samples 6
```

That is a draft, about a minute. Finals: leave out `--scale`, use `--samples 40`; a thumbnail pair takes about 10 minutes on 4 cores.

- Each thumbnail tests a different reason to click: the hit, your own hands, a huge toy, winning one, the payoff. Pictures 6 to 10 add the Buzz Saw, boxing gloves and bat in first person, a claw grab seen from inside the machine, and a blast. Roblox shows each player the active one that suits them (2 to 5 active).
- `dump_props` writes every weapon and glove at each tier, and named toys in a trait's own paint. `held` and `glove` put them in first person. Traits recolor the eyes too, so most faces vanish in Rainbow: pick a toy with a strong outline (axolotl), not a panda or cat.
- Words cover the top left. `LOCKUP` needs the scene moved right; use `HEADER`, one line, when a face is on the left.
- Icons show the hammer lifted off the toy, since the rules bar "violent contact"; `icon-4-burst` has no hammer at all.
- The hall may only hold machines that stand in the game. Vending machines do not.
- Hall, toy and player are separate layers. That is what lets the hall blur and each subject keep its own line. A text object (a machine's sign) must be in a layer too, or it shows through everything.
- Drop the kit's player from the scene when a shot does not use it: it stood inside the toy and left black slits.
- First person works with plain square arms, both hands on the grip and in the frame. Hands off the edge read as red slabs.

## Rendering again (the 12-21 pictures)

```
lune run tools/dump_models /tmp/models.json
python art/source/store.py icon /tmp/models.json art/store
python art/source/store.py thumb /tmp/models.json art/store 1 48
```

For a draft in seconds, end with `0.5 12` (scale, samples). The thumbnail takes about 4 minutes at full size.

Check the icon at 48 pixels. A smashed toy needs both eyes intact to read as a toy: pass their colors as `keep`. A black hat or a broken face turns to mush at that size.

When toys, tools or bags are added, update the counts in `description.txt`.

## Click-test thumbnails

`art/source/thumbs.py` makes pictures for ad and thumbnail tests, `art/source/rig.py` the posable dummy and its faces. Rules they follow, from Nate's thumbnail notes: one big toy, one big threat, one readable face, a clean bright background, no words, and only things that are in the game.

```
python art/source/thumbs.py <hammer|claw|blackhole|blast> /tmp/models.json <out dir> [scale] [samples]
```

Draft at `0.4 12` (four scenes at once with `THREADS=1` take about 45 seconds). Finals are `1 32`.

- Look at 300 px wide before calling one done. Busy machines behind the subject were the first thing to go: push them back and blur them.
- The scene's units are voxels, about 40 from the camera, so real lens blur needs an f-stop near 0.05.
- Mark every subject with `star_of`, or it gets no bright edge.
- A hand meets its handle or post by math, not by eye: `placed` and `swing`.

## Recipe thumbnails (thumbkit)

`art/blender/thumbkit/` makes Blender pictures from a recipe and an asset library kept off the repo (its README says why). Skill: `make-thumbnail`. Finished pictures (1920x1080) stay out of this public repo, in the project's shared files under marketing, thumbnails, smash-toys:

- smash-toys-1: hammer and dino, the chosen style (white player line, red toy line, SMASH TOYS!). `-bright` has a brighter break, `-nowords` no title.
- smash-toys-2: the second one, from `recipes/hammer-b.json`: another character, the milk cat, mirrored. `-nowords` as above.

They show Roblox-published avatar items. Roblox's terms (section 9) limit its content to use on Roblox, so upload them as the game's page art and do not reuse them elsewhere without checking.
