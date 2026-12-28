# Dice

The dice of all three toy machines and the workers: kinds, odds, bad to DIVINE rolls and their scenes, the DICE page of UPGRADES.

**Read:** [design](../reference/design.md#claw) for what each roll does, the [claw](claw.md) card for the game around it.

**Check:** `bash tools/test.sh dice landing claw odds_window upgrades drop_dice cannon_dice crew_jobs`, `python design/economy_sim.py` after any number. Then film a roll: `lune run tools/claw/film /tmp/c.json kind=8 dice=7 cards=gold,divine_celestial`.

## Rules

- Then 3 dice roll, up to 7 (Nate), all of one kind (Nate): nothing to time. Kinds and more dice are bought in UPGRADES > DICE; the best kind owned sets all the luck, any owned kind can be worn. The claw gear ("Dice polish") is gone (Nate): `MIGRATIONS[3]` in `Rules` pays its coins back once, at prices frozen there.
- The player's dice lie on the Workbench in every Arcade; its card sells the next kind (E) and one more die (R). `GearInfo.diceLevel` packs kind and count into the stand's level.
- Bad, good and rare rolls up to a DIVINE ROLL (Nate): it always makes the toy Divine, x3, enchanted and a size bigger. A rebirth resets the dice; saves from before the overhaul keep five and a matching kind.
- At the claw every die adds (`rest = "change"`, +5%) and none moves it; bad rolls are Toy Drop's and the Cannon's. A press hurries them, never a huge roll (`big` in `DiceKinds`): its scene always plays.
- The dice sit in a row at the bottom (Nate). Keep the top middle clear: the claw hangs there.
- One set of dice for every machine and the workers, with ordinary rolls that fit the machine (Nate): `Economy.Drift.decks`. The rare rolls and the STAR are the same everywhere. At Toy Drop and the Toy Cannon a rare roll changes every toy on show, because which one is won is not known yet.
- A DIVINE ROLL is the aqua of Divine everywhere (Nate): `color` in `DiceKinds`, `Scenes.divine`. Its plate glows (`lit`), so it is not taken for the Magnet's teal.
- Every kind has its own shape, edges and movement, not a recolor. The names are Claude's.

- What a die rolled is on its front, facing the player, with a tag under it: red for bad, grey for nothing (Nate). Nothing circles or bursts in front of a landed die.
- The throw is a cutscene of 2 to 3 s for any count and kind (Nate): dice stop within `Stop`, then all of them, blanks too, fly into the toy one right after another within `Rush` (`Chase.Rush` at the claw). Only a rare roll's own scene adds time.
- A huge roll is in front of everything, and each thing it gives has its own panel with a colored value (Nate): `rewards` in `RollShow`.

- A rare roll's odds are the toys' own plate and count-up (`OddsPlate`, Nate), climbing through the nine rolls (`ladder` in `RollShow`) while the die charges and landing with the burst. Words stay at full until 0.2 s before the scene ends: Studio could not read them when they faded with the die.

## Lessons

- A scene plays 3 studs from the camera, nearer than the machine. Rings on the pit's floor are drawn over everything: `Drift.showing` hides them.
- `Pixel.box` gives its plates its own ZIndex, so a `StatRow.frame` above 1 hides its own border: raise its parent instead.
- Dice are random: a test sets `claw.cards` (as many as `save.diceCount`). In code a rolled face is a "card".
- Same luck, same odds: `Drift.chances` feeds the roll, `Odds`, the menu and the simulation. A new roll is a line in `Economy.Drift.rare`, one in `DiceKinds.Rolls`, a scene in `RollScenes`.
- Find a rarity by name (`Drift.Divine`), never as the last in the list.
- The podium stands things in cubes: a flat picture needs `face` and `side` on its pieces (`UpgradeShow`), or it is lost.
- `ClawGame.throw` rolls and `ClawGame.turn` applies the rare ones, for every machine. The client is told the toys as they end up, and redraws them as each die lands.
- The server times the cards from the pick plus `Claw.before`. Tests and films wait `SkipAfter` before pressing.
- Seven dice are over 500 parts: from across a room the stand asks for `DiceModels.heap(..., far)`, under 170.
- Seven dice only fit beside the SKIP button when the row moves left and its title goes above.
- Preview bloom bleaches big white Neon parts: use a cream SmoothPlastic, as on Celestial's wings.
- A scene is a function of time: test it by stepping it (`tests/dice`), and play whole games only for a few.
- Nothing bright before the toy in the claw (Nate: it stays visible): hits play behind it (`dice_hit`), the ring starts outside it (`hit_ring`), a die's light and aura go out on the way in.

## Gaps

- The dice surfaces (`art/dice/png`) are not uploaded: `DiceTextures` ids are empty, so dice show plain colors.
- The economy simulation plays only the claw. What the dice add at the other two was measured apart: ordinary rolls leave a typical win at x0.99 to x1.05, rare ones add on average 7% (new dice) to 60% (all bought), as at the claw.
- `Economy.Drift` is not tuned with real players.

## Files

| File | Job |
|---|---|
| `src/shared/Drift.luau` | Pure: the odds of a die, what each roll does, star specials |
| `src/shared/DiceKinds.luau` | The nine kinds and every machine's rolls: names, colors, words |
| `src/shared/Models/DiceModels.luau` | Each kind's parts, the pictures on the sides |
| `src/shared/DiceTextures.luau` | Uploaded surfaces, made by `art/dice/textures.py` (Blender) |
| `src/shared/RollScenes.luau` | Pure: how the cubes move in each rare roll's scene |
| `src/client/RollShow.luau` | Plays a scene |
| `src/client/DiceOdds.luau` | The DICE page of the three ODDS windows |
| `tests/dice.luau` | Odds, buying, saves, every scene |
| `tests/drop_dice.luau`, `tests/cannon_dice.luau` | Whole rounds with chosen rolls |
| `src/client/Drift.luau` | The dice as they tumble and fly |
| `src/client/DiceNotes.luau` | At the claw: what each did, down the right side |
| `src/client/Dice.luau` | The voxel dice |
| `art/dice/` | The Blender script for the surfaces, and what it made |
