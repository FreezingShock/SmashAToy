# Models

Every non-toy model is listed in `src/shared/Models/Catalog.luau`. Toys stay as voxel data in `src/shared/Toys/`.

## The list

| Id | Name | Spec |
|---|---|---|
| `claw_machine` | Claw machine | `src/shared/Models/claw_machine.luau` |
| `vend_common_drop` | Penny Pop | `src/shared/Models/Machines/Common.luau` |
| `vend_uncommon_drop` | Sprout Stop | `src/shared/Models/Machines/Uncommon.luau` |
| `vend_rare_drop` | Tide Tank | `src/shared/Models/Machines/Rare.luau` |
| `vend_epic_drop` | Hex Cabinet | `src/shared/Models/Machines/Epic.luau` |
| `vend_legendary_drop` | Golden Vault | `src/shared/Models/Machines/Legendary.luau` |
| `vend_mythic_drop` | Dream Bloom | `src/shared/Models/Machines/Mythic.luau` |
| `vend_divine_drop` | Sky Shrine | `src/shared/Models/Machines/Divine.luau` |

Rarity names, order and SkyBlock colours are in `src/shared/Rarity.luau`.

## Add a model

1. Write a spec that returns a list of parts (format in `src/shared/Models/Spec.luau`). Vending machines start from `src/shared/Models/VendingKit.luau`.
2. Add a row to `src/shared/Models/Catalog.luau`. A second vending type for a rarity gets its own `variant`. Rooms show only the first type of each rarity (`World.buildPlot`).
3. Place it with `ModelLoader.spawn(parent, id, floorCFrame)`. Front faces +Z.

Vending machines must fit 12 wide, 8 deep, 18 tall; `lune run tests/run` checks this.

## Swap in a mesh or Studio build

Save the model in Studio as `assets/models/<id>.rbxm`. Rojo syncs it to `ReplicatedStorage.Assets`, and it replaces the parts version wherever that id is spawned. A claw machine asset must keep the groups and parts the game moves (`Claw` with `Bridge`, `Trolley`, `Cable`, `Hub` and `Prong1` to `Prong3`, plus `Stick`, `Button`, `Top`, `Front` and `PromptPoint`; the full list is in `Catalog.luau`), or the built-in one is used. Its layout must match `Config.Claw`, and parts are recolored per rarity by their `Role` attribute (`src/shared/Models/ClawThemes.luau`).

## Previews

```
lune run tools/dump_models /tmp/models.json
python art/source/machines.py /tmp/models.json art/previews
```

Renders are made in Blender from the same parts, so they show shape and colour, not Roblox lighting.

## See every model at once

Tool models are in `src/shared/Models/ToolModels.luau` (handle-relative, built by `ToolView`), not in the catalog list above.

With Rojo connected and Play stopped, paste into Studio's command bar:

```
require(game.ServerScriptService.Game.Lineup).build()
```

It puts every toy, machine and tool in labelled lines under `Workspace.LineUp`, about 600 studs behind the rooms (roughly 14,000 parts). `.clear()` removes it. The server also removes it when a game starts, so it never shows in play.
