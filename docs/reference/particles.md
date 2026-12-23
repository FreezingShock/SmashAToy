# Particles

One module makes every particle. Effects are data in `src/shared/Effects.luau`; `src/client/Particles.luau` plays them.

```lua
local Particles = require(script.Parent.Particles)
Particles.play("grab", position, { rarity = "Epic" })       -- a burst
local handle = Particles.attach("carry", part, { color = c }) -- loops until handle.stop()
Particles.screen("perfect", gui, UDim2.fromScale(0.5, 0.5)) -- flat, on a screen
```

Options, all optional: `color`, `accent`, `rarity`, `trait`, `tier` (1-7, bigger and more layers), `scale`, `amount`.

| Where | Names |
|---|---|
| Claw | push, push_gold, brace, grab, carry*, drop, land, beat_perfect, beat_good, beat_miss, charge*, rung, rush*, reveal, confetti, shine* |
| Rest of the game | chips, explosion, poof, coins, collect, unlock, levelup, zap, frenzy* |
| A sale | sale_part, sale_burst, sale_fountain, sale_catch, sale_rain* |
| Every hit | impact, impact_quick, impact_blast, impact_shock |
| One weapon's hit | punch, slam, pound, crack, whack, sawdust, shavings, crumbs |
| Blasts and pieces | blast, thud |
| Hall | sunmotes |
| Weapons | muzzle, marble_hit, fuse*, rocket_fire*, backblast, zap_charge*, zap_hit, slam, saw_sparks, void_open, void_pull*, void_snap |
| Screen | warp, tap, perfect, good, miss, trail, fuse, coins, confetti, purse_coin, purse_full |

`*` loops: use `attach`.

- A new effect is a new entry in `Effects.luau`, built from the layers at its top. Do not create a `ParticleEmitter` elsewhere.
- The Particles and Reduce flashing settings are applied inside. Callers do not check them.
- `Fx.burst` is the "chips" effect.
- Trait auras (`src/shared/Aura.luau`) and dust motes (`Atmosphere.luau`) still make their own emitters.

## Pictures

`art/particles/build.py` draws `art/particles/png/`. The ids are in `src/shared/ParticleIds.luau`. A sprite with an empty id shows a built-in Roblox sparkle or smoke, and a plain shape on screen.
