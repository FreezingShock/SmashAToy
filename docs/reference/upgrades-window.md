# Upgrades window

What coins buy: the UPGRADES menu, and the same gear standing in every Arcade. The Robux side is [shop](shop.md).

What coins buy is a separate menu, UPGRADES (Nate, 2026-12-22): weapons, gear and workers in `src/client/Upgrades.luau`. Tiles on the left, the chosen thing on a podium (`UpgradeStage.luau`), its next level and price on the right. On the weapon in the hand, the whole-tier button is a yellow MAX that buys every level the coins cover (Nate). A level sends a wave of voxels over it; a tier takes it apart, spells the tier and rebuilds it. Both are the shared `Morph` animation (the effects card). The screen compares each state from the server with the last one to know what to play. Add a section to `Upgrades.Sections`; a new weapon needs nothing here, a new bag needs a shape in `src/shared/Models/BagModels.luau`, new gear needs a model in `src/shared/Models/GearModels.luau` and a line in `GearInfo.List` and `GEAR_ROWS`, a style in `MorphStyles` and a place in the Arcade (`gear` in `MapLayout.json`). Neither menu links to the other. The counters, the upgrades sign, the characters and the book all open UPGRADES.

- The window lists only the numbers the next level changes, plus what is only told (a perk, the next bag). Something not yours yet, or maxed, lists everything. A price out of reach shows the card's coins-to-go bar, not a sentence. A phone has no sentence over the numbers.

## Gear in the Arcade

The five gear upgrades and the player's dice also stand in every Arcade (Nate): on the door wall: a Workbench (dice, magnet, Core, Frenzy) left of the door, Bags and buyer deal right of it.

- Items of kind `gear` in `MapLayout.json` say where, and which gear each table holds. Table designs are in `src/server/GearStands.luau`.
- The server writes one number on a stand, `Level`. Each client near enough builds the gear from `GearInfo` on a `Podium`, exactly as UPGRADES does (`MorphModel`), and plays `Morph` when the number changes.
- Within 45 studs a stand is in the detailed cubes, further off in plain parts.
- Buying at a stand and in the menu both go through `Upgrades.gear` on the server. Walking up opens the card below. It is away while a window is open, and a level bought in the menu plays on the stand once the window shuts.
- E buys one level, F every level the coins reach (`Rules.reach`, "all").

## The card you walk up to

`src/client/UpgradeCard.luau` draws one card for the stands beside the claw machine, Toy Drop and the Toy Cannon, for the dice stand and the five gear stands. It is also the card at a worker's smash zone, which levels them up. A prompt with the attribute `UpgradeCard` (`claw`, `drop`, `cannon`, `gear:<id>` or `worker:<zone>`) opens it. Its picture, color band and face come from `CardKit`, shared with the PLAY cards and the shops' cards. Its billboard grows with the screen's scale: Roblox leaves out any piece wholly outside a billboard, which no preview shows. While it is up the guide card steps aside (`Hud.guideAside`).

- Nate's order (2026-12-23): the prompts' format without the icon, whole rarity labels, centered, and no hole where a part is missing.
- Top to bottom: name with the steps done in the corner ("14/21"), label now and next (`Tag`), a bordered line for each number it changes, UPGRADE and MAX with their keys. No progress bar and no link at the bottom (Nate).
- A value about coins wears a coin and its line is gold, a cost orange, bag room blue, the rest green (`unit` and `cost` of a row).
- Short of coins: grey button and a bar with how many are left. It moves in place, because coins change all the time.
- It arrives, sways, jumps and leaves exactly like the prompt that plays the machine: both use `PromptBody` with the same `enter` and `idle` (`PromptStyles`: `machine`, `gear`, `claw`, `capsule`, `fuse`). Nate asked for one behavior.
- On a computer it is a billboard at the thing, as the machines' prompts are, so it faces the camera and moves with the world (Nate). It hangs beside the thing with its pointer on it, on the side with more room that leaves the player in sight, and changes sides only when the other is clearly better. On a phone it stays docked at the bottom and its pointer follows the thing.
- What it says is worked out only when the save changes, never every frame.
- A new kind of thing returns a `Facts`; nothing in the drawing changes.
- A tap in the first 0.4 seconds buys nothing. E or gamepad X buys one, R or Y as many as the coins reach.
