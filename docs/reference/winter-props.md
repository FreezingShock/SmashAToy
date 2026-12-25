# Winter props and their meshes

Area card: [winter](../areas/winter.md). The Great Tree, greens, furniture, pond, snowmen and cocoa cart of the winter hall.

## Two versions of one recipe

`WinterProps.list(false)` is what the game stands: plain parts. `list(true)` adds needles, leaflets, wire and snow crumbs, for the meshes only. `Frost.live(part)` says what is never baked: anything that glows, moves, holds words, lights up or can be seen through.

| | Parts in the hall's dressing |
|---|---|
| Plain | about 7,200 |
| With the meshes in | about 1,150 (budget 2,600, `tests/winter_decor`) |

`WinterMesh.of` uses a prop's meshes when `ReplicatedStorage.Assets.winter_meshes` holds all of them by name, with one unseen box to bump into (a scene of many solid pieces keeps its big ones). A missing mesh falls back to the plain parts and warns.

## Bake

```
lune run tools/winter/dump /tmp/pieces.json
python3 tools/winter/bake.py /tmp/pieces.json <out folder> winter_set_pieces --lua src/shared/Models/WinterMeshes.luau
```

One FBX with one 512 pixel color sheet. Hidden faces are dropped and anything past 19,000 triangles is sliced. Bake again after changing a recipe or a color, and import again: `WinterMeshes.luau` holds each mesh's size and place, so an old mesh would be stretched.

For other shapes, `pieces.write(path, { { name = "drift", parts = parts } })` in `tools/winter/pieces.luau` takes any list of engine parts, so `WinterShell.place` output works. Then run `bake.py` with a name of its own.

## Import (Studio, once per bake)

1. File > Import 3D, pick `winter_set_pieces.fbx`. Scale unit studs, Anchored on, Import only as a model on, Merge meshes off, Rig none.
2. Look at `winter_cocoa_cart`: it is 11.3 wide, 9.8 tall and 5.7 deep, upright, with the mug painted on its +Z side. If it lies down or faces away, stop and fix the export.
3. Name the model `winter_meshes`, keep every mesh's name, set each mesh's `RenderFidelity` to Automatic and `CollisionFidelity` to Box.
4. Save it as `winter_meshes.rbxm` in `assets/models/`. Nothing else has to change.

## Look at them

`lune run tools/winter/props /tmp/p.json [fine] [ids]` or `lune run tools/winter/hall /tmp/h.json [off|fine]`, then `node tools/ui-preview/world.mjs /tmp/h.json /tmp/h 1 [stop numbers]`. `fine` shows the hall as it looks with the meshes in.
