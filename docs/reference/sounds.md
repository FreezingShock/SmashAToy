# Sounds

Every sound is a line in `src/shared/Sounds.luau`: an id, what is happening, what it was before (`old`) and its volume. `Fx.play("hit_hammer", pitch?, step?)` plays it. Pitch 1 is as recorded; raise it for rows that climb.

Each sound has four new versions, all drawn by `tools/sounds/make.py` from sines and noise, so they are ours: A Arcade (chip beeps), B Toybox (wood, plastic, mallets), C Punchy (deep, clean), D Silly (rubber, slides). The files are `art/sounds/<id>_<style>.ogg`.

A sound with polished takes in `SoundIds` plays those in turn. Without them it plays its pick, and with no pick, or while the file has not loaded, `old`. So nothing changes for players until something is uploaded.

A sound with `under = { pitch, loudness }` plays twice, the second copy lower: the weight under a hit. It works on the old sound and the picked one. `Fx.hit` (a blow on a toy) and `Fx.finish` (the last one) layer the sounds.

## Many at once

`src/shared/SoundMix.luau` decides what is heard when many sounds want to play; `Fx.play` asks it every time and returns false for one it leaves out. So call `Fx.play` for everything that happens and add no limit of your own.

- Every sound is a kind: `big` (rare, hushes the small ones), `hit`, `reward`, `machine`, `tick` (comes in rows) or `tap` (a button). It follows from its group in `Sounds.luau`; the exceptions are lines in `SoundMix.Kinds`. A new sound that comes in rows needs its line there.
- Only ticks are left out: too fast, too many, or while three other sounds ring. A blow, a button or a machine's sound just plays softer.
- A row gets quieter as it goes, and is fresh again after a short rest.
- A row that climbs takes its next step only when `Fx.play` returned true, or the climb races ahead of what is heard.

The Sound effects setting starts at 50%, the volume Nate liked (2026-12-26). At 100% it is about as loud as before.

## Held sounds

`Fx.hold("drill")` starts a sound that goes on: `drill_start` once, `drill_loop` round and round, `drill_stop` when you call `stop()`. `set(pitch, loud)` changes it while it runs. It returns nil until the loop is uploaded, so keep the single sounds as the other branch. Each of the three has its own line in `Sounds.luau`; the loop's recipe says `loop=True`, which melts its end into its start.

`Fx.hit` and `Fx.finish` take what the toy is made of (`"metal"`, `"glass"`, `"rubber"`, nil for plastic) and play `break_<material>`, or `hit_toy` while that sound does not exist.

## Polished sounds

Nate, 2026-12-26: the sounds are right, but they were "too instant and loud and repetitive". The first seven polished ones are "amazing", with the hammer "a bit deep". Keep the vibe and refine; two rounds that replaced the sounds were turned down.

A polished sound keeps the picked version's recipe as its **core** (same pitch, same material, no distortion, no cut end) and puts a quiet **body**, **texture** and **tail** around it. Three takes take turns, so a row never sounds stamped. Files are `art/sounds/<id>_P1.ogg` to `_P3`.

| File | What it holds |
|---|---|
| `tools/sounds/polish.py` | The core, the layers to choose from, the file writer. Shared: ask its owner (the effects area) before changing it |
| `tools/sounds/recipes/<area>.py` | `RECIPES` and `SCENES` of one area. Start your own file; copy from `approved.py` |
| `tools/sounds/check.py` | Measures each sound and scene, and says `LOOK` at what is off |
| `tools/sounds/listen.py` | Builds the listening page |

Needs `pip install numpy scipy mosqito` (the last two only add loudness as an ear hears it) and ffmpeg.

1. **Recipe.** One `Polish(rise, shelf, layers, tail, ...)` per id. `layers` takes the kit `k` and returns `(dB under the core, seconds after it, sound)`. Start from the approved sound nearest in kind, and tune the body to the core's own pitch or an octave under it.
2. **Levels.** Body 9 to 13 dB under the core, texture 12 to 18, tail 11 to 14. `rise` 4 to 7 ms for a knock or note, 12 for air. A second knock inside a core needs its own `rise()`. `trim` makes it louder or softer than it was: frequent small things -1 to -2, rare big ones 0 to +2.
3. **A new action.** Add its line to `Sounds.luau` with `old = {}`, give the recipe a `core=lambda s: s.hit(...)` in make.py's instruments and a `style`: `"B"` wood or `"C"` punchy, never chip or silly. If it takes over from a borrowed sound, `stand = { id, pitch, loudness }` names that one: it plays until the new file is uploaded and loaded, so nothing goes silent on the way.
   A sound that is held (drill, saw) is three ids, `<id>_start`, `_loop` and `_stop`, played with `Fx.hold`. Its loop has `loop=True` and whole turns of every tone in one round (`motor` in `recipes/smash.py`).
4. **Check.** `python3 tools/sounds/check.py <ids>`, then `check.py levels` for all sounds beside each other and the music, and the scenes `everything_at_once` and `normal_play` (`recipes/mixed.py`) for all areas at once: no `LOOK` lines. "No longer the sound Nate likes" means turn layers down, not explain it away.
5. **Scene.** Write the busiest real moment of your area in `SCENES`: every sound the game asks for, with the approved sounds around yours. The check and the page thin it out with the game's own `SoundMix` (needs `lune`), and at most 15 a second should be left.
6. **Listen.** `python3 tools/sounds/listen.py <folder> "<title>" <ids and scenes> --layers <the two hardest>`, then publish the three files. Nate judges by ear; the numbers only catch faults.
7. **Files.** `python3 tools/sounds/polish.py <ids>`, commit, and upload only what Nate liked, by [the upload run](../guides/uploading.md). `SoundIds` and how sounds are played belong to the effects area.

## The picker (temporary, Studio only)

1. `bash tools/studio/sync.sh integration` also copies the files into Studio on Windows (`tools/studio/sounds.sh`). Restart Studio if it was open.
2. Press Play, then L, or OPEN on the Sound picks row at the bottom of the settings window. Pressing a version plays it, and the game uses it straight away. Column heads set a whole group; PLAY ALL runs through it.
3. Shutting it prints the choices to Output as `[Sounds] hit_hammer=C ...`. The box at the bottom holds the same text to copy, and takes pasted text. With Studio's API access on, they are also saved with the player.

Studio plays files from its `content/sounds` folder (seen 2026-12-23 with the music). If the picker says the files were not found, listen on the page made by `tools/sounds/page.py` instead.

## Making the choices final

1. Put them in `Sounds.Picks`.
2. [Upload](../guides/uploading.md) only the versions Nate picked. Roblox allows 100 audio uploads per 30 days, 2,000 with a verified ID ([docs](https://create.roblox.com/docs/audio/assets)). Check the experience has permission to use them.
3. `python3 tools/upload/ids.py apply <run id>` fills `src/shared/SoundIds.luau`.
4. Take the picker out: `src/client/SoundLab.luau` and its lines in `init.client.luau` and `Messages/Windows.luau`, `handlers.soundPicks` in `src/server/Features/Choices.luau`, its block in `tools/ui-preview/dump.luau`, and the picker part of `tests/sounds.luau`.

## Adding a sound

Add its line to `Sounds.luau` and a recipe with the same id to `make.py`, run `python3 tools/sounds/make.py <id>`, then `lune run tests/sounds`. A row of notes that a new version covers in one file is marked `once`, and its calls pass `step`.

The rebirth trip's sounds are in `Sounds.Trip`, with one version each, made by `tools/music/rebirth.py` ([music](music.md)).
