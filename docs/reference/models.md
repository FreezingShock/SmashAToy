# Models

Every non-toy model is listed in `src/shared/Models/Catalog.luau`. Toys stay as voxel data in `src/shared/Toys/`.

## The list

| Id | Name | Spec |
|---|---|---|
| `claw_machine` | Claw machine, as first built (Common, stage 1) | `src/shared/Models/ClawMachines.luau` |
| `claw_<rarity>_<stage>` | The 21 claw machines, see below | `src/shared/Models/Claws/` |
| `claw_sign` | Claw upgrade sign | `src/shared/Models/Claws/Sign.luau` |
| `vend_common_drop` | Penny Pop | `src/shared/Models/Machines/Common.luau` |
| `vend_uncommon_drop` | Sprout Stop | `src/shared/Models/Machines/Uncommon.luau` |
| `vend_rare_drop` | Tide Tank | `src/shared/Models/Machines/Rare.luau` |
| `vend_epic_drop` | Hex Cabinet | `src/shared/Models/Machines/Epic.luau` |
| `vend_legendary_drop` | Golden Vault | `src/shared/Models/Machines/Legendary.luau` |
| `vend_mythic_drop` | Dream Bloom | `src/shared/Models/Machines/Mythic.luau` |
| `vend_divine_drop` | Sky Shrine | `src/shared/Models/Machines/Divine.luau` |

Rarity names, order and SkyBlock colours are in `src/shared/Rarity.luau`.

## Claw machines

`ClawMachines.parts(rarity, stage, custom?)` gives one machine. Its cabinet is in `Claws/Bodies/` and is drawn with `Claws/Kit.luau`. Four things are separate modules in `Claws/Slots/` and fit every cabinet: `Sticks`, `Grabbers` (the claw), `Lights`, `Titles`.

- **Add a custom one:** add a function to that slot's module under a new id, letters only. Show it with `parts("Rare", 2, { stick = "mythic" })`, or `"mythic3"` for its stage 3 look. Players cannot choose them yet: that needs a save field, a screen, and passing the choice in `World.skinClaw`.
- **Icons:** after changing a machine run `art/icons/voxelize.py`, then `art/icons/build.py`; the PRIZES icons are drawn from the stage 3 models. Sheet 7 then needs a new upload.
- **Groups:** the game hides `Top` and `Front` while playing, and moves `Claw`, `Stick` and `Button`. `Kit` sorts parts into the first two by position.
- **Movement:** a part's `anim` (format in `Models/Spec.luau`, math in `Models/PartAnim.luau`) is played by `src/client/ClawIdle.luau` near the player.
- **Load:** stage 1 has 183 to 241 parts, stage 2 up to about 320, stage 3 304 to 442, and the sign about 80 to 100. Six stage 3 rooms are about 3,200 parts. An upgrade moves at most 506 more for its owner (306 on touch screens) and 246 for each neighbour's, three shows at once. `src/client/Pace.luau` turns on a lighter version below about 38 frames a second or with Particles at LOW or OFF: at most 256 moving parts at 30 steps a second, no neighbours' shows, slower idle movement, and other players' machines without small decorations.
- **Limit:** 480 parts a machine. `lune run tests/claw_machines` checks every machine with every slot.

Pictures and the upgrade film (needs three, `@fontsource/fredoka-one` and playwright; see `tools/machines/stage.mjs`):

```
node tools/machines/claws.mjs /tmp/models.json /tmp/claws
lune run tools/machines/morph /tmp/frames.jsonl rare2 rare3 && node tools/machines/video.mjs /tmp/frames.jsonl /tmp/upgrade.mp4
```

## Add a model

1. Write a spec that returns a list of parts (format in `src/shared/Models/Spec.luau`). Vending machines start from `src/shared/Models/VendingKit.luau`.
2. Add a row to `src/shared/Models/Catalog.luau`. A second vending type for a rarity gets its own `variant`. Vending machines are kept in the catalog but stand nowhere: rooms and the hall gallery show the claw machines.
3. Place it with `ModelLoader.spawn(parent, id, floorCFrame)`. Front faces +Z.

Vending machines must fit 12 wide, 8 deep, 18 tall; `lune run tests/run` checks this.

## Swap in a mesh or Studio build

Save the model in Studio as `assets/models/<id>.rbxm`. Rojo syncs it to `ReplicatedStorage.Assets`, and it replaces the parts version wherever that id is spawned. A claw machine asset must keep the groups and parts the game moves (`Claw` with `Bridge`, `Trolley`, `Cable`, `Hub` and `Prong1` to `Prong3`, plus `Stick`, `Button`, `Top`, `Front` and `PromptPoint`; the full list is `Required` in `ClawMachines.luau`), or the built-in one is used. Its layout must match `Config.Claw`.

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
