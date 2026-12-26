# thumbkit

Makes click thumbnails in Blender from one small recipe: pose, grip, face, outfit, hair, toy, bite, camera, outlines and title words.

The asset library is not in this repo. It holds Roblox meshes, hair and clothing, which Roblox's terms do not let us pass on. It lives in the `thumb-kit` folder in the Blender working folder on the computer that made it (`library.blend`, `textures/`, `fonts/`, `manifest.json`).

## Use

```
blender -b --factory-startup --python thumb.py -- recipes/hammer-b.json --library <thumb-kit> --mode preview --out out.png
```

| Mode | Size | About |
|---|---|---|
| `preview` | 480x270 | 10 s |
| `check` | 960x540 | 25 s |
| `sheet` | several recipes in one picture | 10 s each |
| `final` | 1920x1080 | several minutes |

`THUMBKIT_LIBRARY` can replace `--library`. Words need a system Python with Pillow (`THUMBKIT_PYTHON`, default `python`). Renders run at below-normal priority on half the CPU threads (`cpu_share` in the recipe).

## Scenes (`stage.py`): the fast way to a new picture

```
python stage.py scenes/*.json --library <thumb-kit> --out <folder> --draft --sheet   # about 10 s each
python stage.py scenes/you-colossal.json --library <thumb-kit> --out <folder>        # 1920x1080
python finish.py finishes/you.json --shot <folder>/you-colossal --out thumb.png      # words and outlines: FINISH.md
```

Each shot is a folder of see-through layers (`back`, `mid`, `toy`, `player`, `front`), `shot.json` (faces, subjects, room for words) and a plain `preview.png`. Weapons, machines and trait paint come from the game's own code, so `lune` must be installed (`LUNE` names it if it is not on the PATH).

A scene is `camera` {target, dist, az, el, lens}, `back` and `layers`. Toys are 1 unit a voxel; a person of `size` 4 stands about 22 units.

| `back.kind` | What it is |
|---|---|
| `arcade` (default) | a player's own room from the game: `stage` 1 to 5, or `new` for a bare one; `spot` and `toward` [x, z] place the camera (door z 48, worker stations z -47) |
| `split` | two of those, `left` and `right`, with a white `line` between; the scene's `halves` [[saturation, brightness] left, right] sets poor against rich |
| `rays`, `sky` | sunburst; gradient over a studded `floor` |
| `hall` | the neon hall with real machines (`row` names them) |

Every back takes `blur`, `tone` {color, amount, level: one color behind the subject, `level` its brightness}, `glow` [[x, y, radius, color, strength]] in parts of the width, `rays` and `edge` (dark corners). `light: "punchy"` gives real shadows and strong rims; bring `lights` down to about 0.78 or whites burn out. The room needs lune 0.11.2 or newer.

| Layer item `kind` | Fields |
|---|---|
| `person` | `at`, `size`, `turn`, `pose`, `grip` (`free` for none), `head` (size, 1.14), `look` {face, outfit, hair, hair_color, skin} |
| `worker` | `worker` "kind:look" (as `chef:1`), `at`, `size`, `turn`, `pose` (stand, raise, hit, carry), `tool`, `tool_size`: a worker in its in-game catalog clothes, downloaded once into `<library>/catalog` |
| `toy` | `name`, `at`, `size`, `turn`, `paint` (a trait, such as `golden` or `rainbow`), `light_eyes` (a color its eyes glow in, for a dark coat such as `galaxy`), `shape` (0 to 1.2: calms a busy coat so the toy's own light and dark show; 1 suits `galaxy` and `rainbow`), `shape_light` (the color of its lightest parts, white if left out), `base` (4 on toys past Divine: leaves out that many bottom rows and anything then loose, so only the animal shows) |
| `broken` | a toy plus `hit`, `reach`, `power`, `drift`, `lift` |
| `tool` | `tool`, `tier`, `at` or `in` [person id, `Right`], `ahead`, `right`, `size` |
| `model` | `id` from `tools/dump_models` (machines, props), `at`, `size`, `turn` |
| `hammer`, `hands` | the first-person hammer and blocky arms. `game_hammer` (0 to 5) on it, or on a `person` who grips one, is the hammer players really hold at that upgrade; `tool_nudge` [x, y, z] moves it when its handle pokes out of a fist |
| `coins`, `crumbs`, `burst`, `claw`, `box`, `pad` | dressing |

Faces: `grin`, `smile`, `smug`, `wow`, `shocked`, `scared`, `sad`, `angry`, `boss` (sunglasses). Outfits: `bacon` (black jacket, blue tee: the classic), `red`, `teal`, `blue`, `green`, `purple`, `orange`, `gold`, `rags`, `suit`. After a new library, run `make_textures.py --library <thumb-kit>` once to write the faces and outfits.

### Rendering on another computer

`--pack <folder>` writes one self-contained `.blend` per layer plus `render_pack.py`; run that there with Blender 5.1 or newer (its first lines have the command), bring the pictures back and use `--plates <folder>` with the same scenes to finish the shots. The files hold Roblox items, so they travel through the shared files, never the repo. Two runs at once each need their own `--cache`.

## Icons (`icon.py`): square, every part swappable

```
export LUNE=<lune>
python icon.py render icons/uh-oh.json --library <thumb-kit> --out <layers> --draft   # 2 s a part; finals about 40 s on 4 cores
python icon.py room --library <thumb-kit> --out <layers>                              # once: the grey Arcade behind them
python icon.py page icons/*.json --out <layers> --page editor.html                    # the icon maker page
node icon_export.js editor.html <folder> [changes.json]                               # PNGs, with words and without
```

`icons/<name>.json` has `slots` (toy, hammer, player, coins), each with options, and `design`: picks, places, lines, background, words. Each option is its own see-through layer, so a new color, word, toy or outline needs no render. A new toy is one more option, then `render --only toy:<id>`. `eyes_at` puts any toy's eyes on one spot, and `face` (`scared`, `wow`, `shocked`, `happy`, `none`; `face_size` scales it) lays big blocky eyes and a mouth over its own. An option with `from` borrows another icon's layer, so a new idea is mostly placing old parts (the `boom-*` recipes). `words.second` is a second line, `ratio` its size. `width` is a part's outline and `words.rim` the word's (14 if absent). A toy whose eyes are not found goes in `KNOWN_EYES`. `cover_dark` paints a toy's black patches too. `smash-final` is the picked icon. Its hamster is an item of kind `mascot`, drawn in `mascot.py` for icons only.

`icon.html` both draws the icon and is its editor, so the exported file is what the page shows. It has no canvas filters, because Safari has none. `/*THEME*/` and `/*KIT*/` are filled by Nate's artifact styling skill before publishing; without them the page works unstyled. Parts show Roblox items: layers, pages and finished icons stay out of this repo.

## Recipe (`thumb.py`, the single hammer picture)

- `pose` (`poses.json`): `lunge_swing`, `windup`, `victory`, `swing`; without a tool `stand`, `hips`, `crossed`, `gasp`, `cheer`, `point`, `show`, `carry`, `slump`, `run`. Angles for hips, chest and head; hands and feet are targets and the limbs are solved to them.
- `grip` (`grips.json`): `two_hand`, `two_hand_left`, `one_hand`. `mirror`, `turn` and `position` place the character.
- `character`: `face` (grin, scared, shocked), `outfit` (red, teal), `hair` (pal, puffs), `hair_color`, `skin`.
- `toy`: `name` (any file in `src/shared/Toys`), `at`, `height`, `turn`, `bite` {side, across, down}, `inner`.
- `camera`, `coins`, `seed`, `exposure`; `chunks` and `cubes` (pixel positions, else placed for you).
- `outline`: `player`, `toy`, `chunks`, `cubes`, each {color, width in pixels at 1920}. Defaults: white 24, red 14, 10, 5.
- `title`: absent means no words. `size`, colours, widths, and `words` [{text, corner, tilt, nudge}], `over` [[x0, y0, x1, y1]] where letters go in front (hair). A final with words also writes `-nowords.png`.

## Files

- `thumb.py`: the entry script. `rig.py`: poses and grips. `toy.py`: any toy, whole or bitten. `outline.py`: lines from one extra group-and-depth render. `title.py`: the words.
- `make_library.py`: builds `library.blend` from a finished hammer scene (`blender -b <scene.blend> --python make_library.py -- --library <thumb-kit>`). That scene is not in the repo.
- `make_textures.py`: faces and outfit recolours, from atlases already baked on the computer.

## Roblox items (download each from Roblox, no sign-in needed)

`https://assetdelivery.roblox.com/v1/asset/?id=<id>`: body meshes 1699715537 to 1699715652 (the R15 parts), hair 63690008, shirt 382538295 and 4047884046, pants 398633812. All published by Roblox.

## Not done

- A person can only grip the hammer; other weapons are placed by hand (`tool`).
- Only two hair styles.
- Poses were checked on the recipes here; a new one may need a preview or two.
