# First-person shots

The viewer is the player: their hands and tool fill the front, striking a toy. The toy and the hit are the focal point; coins fill the rest.

Where this comes from: one person's summary of one YouTube video ([Tap](https://www.youtube.com/watch?v=dgMlDAYesQw)). Its click-rate numbers (about 2% to 12%) are its own claims, not checked and not measured on this game. Its tips to use celebrity faces and to feed other games' art to an image generator are left out: toys and art here are original, and no image model is used.

**Tried once, outside the kit:** `pov` in `art/source/storefront.py` makes the first-person panda picture and three more with the saw, gloves and bat, with plain square arms instead of the rig's. The kit itself (`thumb.py`) still has no first-person mode, and the user's verdict is not in.

## Look

- Keep the game's voxel style. "Realistic focal point" means the hands, hammer and toy get the most detail, light and sharpness; it does not mean photoreal.
- Background: the same arcade, softer than usual (try `camera.fstop` 0.1, then compare with 0.2).
- Lens: wider than third person (try 26 mm), camera near eye height, looking down at the toy.
- Arms come in from the bottom and run out of the frame. No head, torso or legs, and no cut-off arm ends.
- Hands and hammer are large but cover none of the toy's face. Toy and hands together fill about two thirds of the frame.
- Hit at the moment of contact: star, flying chunks and cubes from the bite.
- Coins scattered around the edges and behind, fewer near the hit. Bottom edge free of anything that must be read.
- Words: the approved ones (huge yellow, top corners), or none. A cue like `+$9999` only if the game can really pay that.
- Title check: "Smash a Toy!" needs a toy visibly being smashed by the player.

## What `thumb.py` needs first

Add a recipe key `"first_person": true`, leaving third-person recipes unchanged:

1. Remove `Head`, `UpperTorso`, `LowerTorso`, the leg and foot parts and the hair. Keep the six arm and hand parts and the hammer.
2. Skip the foot contact discs.
3. Focus on `made["mouth"]`, not the head. Use it for the depth of chunks and coins too.
4. Build `hero_box` and `keep_clear` from the arms and hammer.
5. Add a pose `fp_strike` to `poses.json`, then tune `camera.at` and `target` in `preview` until the arms leave through the bottom edge. Set `chunks` by hand.

Reuse the rig, grips, hammer, toys, outlines, coins and `title.py` as they are.

## Also check before the final

- Do blocky arms still read as hands on a hammer at 300 px? If not, move the camera back before changing the model.
- Does the thick white line on the arms swamp the toy's red line? Compare 24 and 16 in one `sheet`.
- Next to the third-person pictures, is the action at least as clear? If not, say so; do not ship it for being new.
