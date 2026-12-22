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
| Screen | tap, perfect, good, miss, trail, fuse, coins, confetti |

`*` loops: use `attach`.

- A new effect is a new entry in `Effects.luau`, built from the layers at its top. Do not create a `ParticleEmitter` elsewhere.
- The Particles and Reduce flashing settings are applied inside. Callers do not check them.
- `Fx.burst` is the "chips" effect.
- Trait auras (`Aura.luau`) still make their own emitter; move them here once the branches touching them are merged.

## Pictures

`art/particles/build.py` draws `art/particles/png/`. Upload them and put the ids in `src/shared/ParticleIds.luau`. Until then each sprite shows a built-in Roblox sparkle or smoke, and screen effects use plain shapes.
