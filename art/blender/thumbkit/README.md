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

## Recipe

- `pose` (`poses.json`): `lunge_swing`, `windup`, `victory`. Angles for hips, chest and head; hands and feet are targets and the limbs are solved to them.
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

- Only the hammer: other tools are not in the library.
- Only two hair styles and two outfits.
- Poses were checked on the recipes here; a new one may need a preview or two.
