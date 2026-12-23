# Sounds

Every sound is a line in `src/shared/Sounds.luau`: an id, what is happening, what it was before (`old`) and its volume. `Fx.play("hit_hammer", pitch?, step?)` plays it. Pitch 1 is as recorded; raise it for rows that climb.

Each sound has four new versions, all drawn by `tools/sounds/make.py` from sines and noise, so they are ours: A Arcade (chip beeps), B Toybox (wood, plastic, mallets), C Punchy (deep, clean), D Silly (rubber, slides). The files are `art/sounds/<id>_<style>.ogg`.

A sound with no pick, or whose file did not load, plays `old`. So nothing changes for players until a version is picked and uploaded.

A sound with `under = { pitch, loudness }` plays twice, the second copy lower: the weight under a hit. It works on the old sound and the picked one. `Fx.hit` (a blow on a toy) and `Fx.finish` (the last one) layer the sounds.

## The picker (temporary, Studio only)

1. `bash tools/studio/sync.sh integration` also copies the files into Studio on Windows (`tools/studio/sounds.sh`). Restart Studio if it was open.
2. Press Play, then L, or OPEN on the Sound picks row at the bottom of the settings window. Pressing a version plays it, and the game uses it straight away. Column heads set a whole group; PLAY ALL runs through it.
3. Shutting it prints the choices to Output as `[Sounds] hit_hammer=C ...`. The box at the bottom holds the same text to copy, and takes pasted text. With Studio's API access on, they are also saved with the player.

Not confirmed: that current Studio plays files from its `content/sounds` folder. Forum reports disagree ([how-to](https://devforum.roblox.com/t/how-to-test-unfinished-custom-sounds-in-studio-from-local-files/738185), with a 2023 reply that it failed). If the picker says the files were not found, listen on the page made by `tools/sounds/page.py` instead.

## Making the choices final

1. Put them in `Sounds.Picks`.
2. With Nate's yes, upload only the picked files. Roblox allows 100 audio uploads per 30 days, 2,000 with a verified ID ([docs](https://create.roblox.com/docs/audio/assets)). Check the experience has permission to use them.
3. Put the ids in `src/shared/SoundIds.luau` as `["hit_hammer_C"] = id`.
4. Take the picker out: `src/client/SoundLab.luau` and its lines in `init.client.luau` and `Messages/Windows.luau`, `handlers.soundPicks` in `src/server/Features/Choices.luau`, its block in `tools/ui-preview/dump.luau`, and the picker part of `tests/sounds.luau`.

## Adding a sound

Add its line to `Sounds.luau` and a recipe with the same id to `make.py`, run `python3 tools/sounds/make.py <id>`, then `lune run tests/sounds`. A row of notes that a new version covers in one file is marked `once`, and its calls pass `step`.

The rebirth trip's sounds are in `Sounds.Trip`, with one version each, made by `tools/music/rebirth.py` ([music](music.md)).
