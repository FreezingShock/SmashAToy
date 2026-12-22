# Smash a Toy: art

- Original voxel toys, in `../src/shared/Toys/<id>.json` (style: `../docs/reference/toy-style.md`)
- `previews/toys-high.png`: the Legendary, Mythic and Divine sheet (`source/sheet_high.py`)
- `meshes/claw_machine.fbx` + `claw_machine-parts.md` static claw machine, 30 meshes, 5,552 triangles, 1 unit = 1 stud
- `previews/` toy sheet, before/after remake sheet, claw machine, store and smash concepts, 1024 icon, 1920x1080 thumbnail
- `previews/vending-*.png`, `previews/claw-machine-ingame.png` renders of the models the game builds (see `../docs/reference/models.md`); the FBX is not used by the game
- `icons/` the game's icon set: `icons.py` (one function per icon), `build.py`, upload sheets and preview (see `../docs/reference/icons.md`)
- `store/` the Roblox page icon, thumbnail and description, from `source/store.py` (see `../docs/reference/store-page.md`)
- `source/` scripts that generate everything. `pip install bpy pillow numpy`, then:
  - `python toys.py ../../src/shared/Toys` (checks size limits and that each toy is one connected body)
  - `python scenes.py claw|store|smash|icon|thumb|export <toys dir> <out dir>`

Not tested: importing the FBX into Roblox Studio. Import it once and check facing direction and colours.
The store is a concept image only; it has no mesh.
