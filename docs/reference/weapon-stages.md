# Weapon stages

What a weapon looks like and shows at each of its six stages.

A weapon's stage (`Shared/Tiers`, 0 to 5) is its `Tier` attribute, for gloves too. `Shared/WeaponGlow` gives its two colors, and streaks, sparks, ghosts and hits all use them.

- **BASIC is whole:** it plays every attack, combo and effect, in the weapon's own colors greyed. Never hold a layer back for a later stage; those grow by size and amount.
- **Streak:** `trail` makes a halo, the color and a hot edge; longer with every stage, no halo on phones. `trail.sheds` names a looping effect for the weapon's end during a swing.
- **Sparks:** `work` loops while a tool runs (drill, saw). `aura` always, not on phones.
- **Hits:** `client/Strike` plays `<name>_hit`, `_end` (the last blow, toy or not) or `_air` (nothing there) from `Shared/MeleeEffects`. In your own effect use `ctx.paint({ scale = 1 })` for the stage's colors and pass `way = ctx.way`.
- **CRYSTAL and COSMIC**, every weapon: `client/StageIdle` makes Crystal glow, with the colors of a cut gem (`ToolKit.Prism`) passing over it, and turns streaks round Cosmic; `client/Impact` adds `crystal_hit` or `cosmic_hit`. Set `swirl` in the attack data if the streaks sit wrong.
- **Crystal is colored, never white:** Studio's bloom adds a lot of white by itself. Keep one channel of a lit color low, `light` under 0.6, and let `WeaponGlow.glint` turn white sparks gold. Check it with `BLOOM=.9,.7,.6` in front of `render.mjs`.
- **Low particles:** no halo, no light from Crystal or hits, two thin rings on Cosmic, half the shards.
- **Held still:** every weapon rides on the breath and every 5 seconds is shown off: turned (`twirls`), revved (`spins`) or hefted. `idle` turns a joint all the time.
- **Models:** `Shared/Models/Tools/<id>.luau` may be a function of the stage, drawn with `Models/ToolKit`. At most 60 pieces when new, 90 at the top. What floats has `name = "Tier"`.

## Checks

- `lune run tests/held` for the weapons that shoot, are thrown or explode: no piece lost inside another, loose, or in the body, at every stage on R6 and R15. Add a new weapon to its list.

- `lune run tests/weapon_stages`; then film the lowest and the highest stage.
- A soft glow on a moving weapon needs `locked` in its layer, or it is left hanging behind every swing.
- Check a hold on R6 too (`tools/weapons/stages`): with no waist or elbows, a grip that is clear on R15 went into the chest.
