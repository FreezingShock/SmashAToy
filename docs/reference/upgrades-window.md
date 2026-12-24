# Upgrades window

What coins buy: the UPGRADES menu, and the same gear standing in every Arcade. The Robux side is [shop](shop.md).

What coins buy is a separate menu, UPGRADES (Nate, 2026-12-22): weapons, gear and workers in `src/client/Upgrades.luau`. Tiles on the left, the chosen thing on a podium (`UpgradeStage.luau`), its next level and price on the right. A level sends a wave of voxels over it; a tier takes it apart, spells the tier and rebuilds it. Both are the shared `Morph` animation (the effects card). The screen compares each state from the server with the last one to know what to play. Add a section to `Upgrades.Sections`; a new weapon needs nothing here, a new bag needs a shape in `src/shared/Models/BagModels.luau`, new gear needs a model in `src/shared/Models/GearModels.luau` and a line in `GearInfo.List` and `GEAR_ROWS`, a style in `MorphStyles` and a place in the Arcade (`gear` in `MapLayout.json`). Neither menu links to the other. The counters, the upgrades sign, the characters and the book all open UPGRADES.

## Gear in the Arcade

The six gear upgrades also stand in every Arcade (Nate): all on the door wall, the bag, the claw and a workbench for three left of the door, the buyer deal by the bank.

- Items of kind `gear` in `MapLayout.json` say where, and which gear each table holds. Table designs are in `src/server/GearStands.luau`.
- The server writes one number on a stand, `Level`. Each client near enough builds the gear from `GearInfo` on a `Podium`, exactly as UPGRADES does (`MorphModel`), and plays `Morph` when the number changes.
- Within 45 studs a stand is in the detailed cubes, further off in plain parts.
- Buying at a stand and in the menu both go through `Upgrades.gear` on the server. The prompts are away while a window is open, and a level bought in the menu plays on the stand once the window shuts.
- E buys one level, F every level the coins reach (`Rules.reach`, "all").
