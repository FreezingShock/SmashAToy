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
python3 tools/winter/bake.py /tmp/pieces.json <out folder> winter_meshes --lua src/shared/Models/WinterMeshes.luau
```

One FBX with one 512 pixel color sheet. Hidden faces are dropped and anything past 19,000 triangles is sliced. Bake again after changing a recipe or a color, and upload again: `WinterMeshes.luau` holds each mesh's size and place, so an old mesh would be stretched.

For other shapes, `pieces.write(path, { { name = "drift", parts = parts } })` in `tools/winter/pieces.luau` takes any list of engine parts, so `WinterShell.place` output works. Then run `bake.py` with a name of its own.

## Upload (once per bake)

1. Put the new file in `art/meshes/winter/winter_meshes.fbx` and [upload it](../guides/uploading.md). The game fetches it as `winter_meshes`, every mesh under its own name; no Studio import.
2. Once in Studio, look at a winter bench and `winter_cocoa_cart` (11.3 wide, 9.8 tall, 5.7 deep, mug on its +Z side). Roblox imports the FBX turned half way round, and `server/WinterMesh` turns each mesh back; the bake and `WinterMeshes.luau` stay in the recipe's own frame.

## Look at them

`lune run tools/winter/props /tmp/p.json [fine] [ids]` or `lune run tools/winter/hall /tmp/h.json [off|fine]`, then `node tools/ui-preview/world.mjs /tmp/h.json /tmp/h 1 [stop numbers]`. `fine` shows the hall as it looks with the meshes in.
