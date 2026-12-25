# Particles

One module makes every particle. Effects are data in `src/shared/Effects.luau`; `src/client/Particles.luau` plays them, those on a screen through `ScreenParticles.luau`.

```lua
local Particles = require(script.Parent.Particles)
Particles.play("grab", position, { rarity = "Epic" })       -- a burst
local handle = Particles.attach("carry", part, { color = c }) -- loops until handle.stop()
Particles.screen("perfect", gui, UDim2.fromScale(0.5, 0.5)) -- flat, on a screen
local glints = Particles.glitter("glints", frame)           -- flat and looping, all over `frame`
```

Options, all optional: `color`, `accent`, `rarity`, `trait`, `tier` (1-7, bigger and more layers), `scale`, `amount`, `way` (where layers marked `ahead` fly), `at` and `on` (where on the part, `attach` only). `handle.rate(0)` rests a loop.

| Where | Names |
|---|---|
| Claw | push, push_gold, brace, grab, carry*, drop, land, beat_perfect, beat_good, beat_miss, charge*, rung, rush*, confetti, shine* |
| A rarity's reveal, in the world and on a screen | reveal_common to reveal_divine: `Effects.reveal(rarity)` |
| Upgrades | reveal |
| Rest of the game | chips, explosion, poof, coins, collect, unlock, levelup, zap, frenzy* |
| A sale | sale_part, sale_burst, sale_fountain, sale_catch, sale_rain* |
| Every hit | impact, impact_quick, impact_blast, impact_shock |
| Held weapons (`MeleeEffects`) | hammer, bat, chuck, punch, drill, saw, each with _hit, _end, _air, _shed*, _work*, _aura*; blink |
| Top stages of every weapon | crystal_idle*, cosmic_idle*, cosmic_head*, crystal_hit, cosmic_hit |
| Other hits | crumbs |
| Blasts and pieces | blast, thud |
| Hall | sunmotes |
| Weapons | muzzle, marble_hit, fuse*, rocket_fire*, backblast, zap_charge*, zap_hit, slam, saw_sparks, void_open, void_pull*, void_snap |
| Screen | warp, tap, perfect, good, miss, trail, fuse, coins, confetti, purse_coin, purse_full, upgrade, tierup, tickets, stars, gems, boom, zap, poof, appear |
| Screen, looping | glints*, motes*, embers*, petals*, bubbles* |

`*` loops: use `attach`, or `glitter` on a screen. `Shine` groups use `glitter` for their sparkles and motes.

- A new effect is a new entry in `Effects.luau`, built from the layers at its top. Do not create a `ParticleEmitter` elsewhere.
- The Particles and Reduce flashing settings are applied inside. Callers do not check them.
- Low thins weapons' effects (`Effects.Weapon`: `MeleeEffects`, `BlastEffects` and the list there) further than others, and keeps two single pictures of each burst. What lights a weapon or a hit by other means checks `Particles.low()`.
- `Fx.burst` is the "chips" effect.
- Trait auras (`src/shared/Aura.luau`) and dust motes (`Atmosphere.luau`) still make their own emitters.

## A rarity's reveal

Each rarity goes off in its own way in the claw's prize chamber (claw, Toy Drop, Toy Cannon, Worker Chute) and when a chest of it opens. They differ in how they move, so they read without color.

| Rarity | What happens |
|---|---|
| Common | Dust along the floor, a few blocks hop |
| Uncommon | Two fountains of blocks, three spurts |
| Rare | A splash: ripples, spray, drops left hanging |
| Epic | Two arms of stars spiral out |
| Legendary | A sunburst, coins thrown high, more rain down |
| Mythic | Light is pulled in, then opens as a flower and sheds petals |
| Divine | A pillar of light, a halo, shooting stars, one last burst |

- `src/shared/RevealEffects.luau` says each once, in studs. `Effects.luau` turns it into the flat one, so change it there and both follow. It takes the rarity's color from the caller.
- They use `spots`: a layer that goes off in several places, round a circle or along a line, one after another, with a direction each. The top of `Effects.luau` explains it. Use it for any new effect with a shape.
- `z` in `Particles.screen` puts it behind something. Reveals never cover the prize.
- On a screen each also has moving pictures of its own (`MOVING` in `Effects.luau`), timed to the high point.

## On a screen

Drawn by Roblox's `ParticleEmitter2D` (in live games since December 2026): one draw call an emitter and no Lua per frame. `src/shared/ScreenLook.luau` turns a layer into its settings, so a layer only says what is special about it. The two ways to write a layer and every field are at the top of `Effects.Screen`.

- A burst is built in this order: a soft flash, something large that moves by itself (`BOOK`), rings and rays, solid things that tumble (`SPIN`), glints a moment later, embers that outlive it all.
- `Effects.Hold` makes the particles in the air stand nearly still for a blink when the blow lands. Not with Reduce flashing.
- At most 520 particles at once, 240 on a phone; `tests/screen_particles` checks every effect.
- See it: `lune run tools/ui-preview/effects film.json tierup perfect`, then `node tools/ui-preview/effects.mjs out.mp4 film.json`; `at=3,9,15` gives a sheet of those frames instead.

How the class behaves, measured in Studio on 2026-12-24, where the documentation is silent or differs:

- `EmissionMode` starts as `BoundingBox`. A burst from a point needs `Point`.
- `Size` is from the middle to the edge, so half of what you see.
- `EmissionAngle` 0 is up and goes clockwise. `SpreadAngle` counts to each side: 180 is all ways.
- Several `Emit` calls in one frame all use the last values set. A second place or direction needs a second emitter, or a pause of 0.07 seconds.
- Drag also slows falls. A `UIScale` scales size and speed.
- A sheet shows a small, blurred copy until a particle was large once ([Roblox bug, December 2026](https://devforum.roblox.com/t/5034773)); preloading does not help. `Particles.sharpen` draws each sheet large once after joining, cut off to 2 pixels. Seen in Studio on 2026-12-24: sharp at once and a minute later; without it, soft both times.
- Studio's `screen_capture` leaves these particles out. Take a picture of the window.
- Detail, Warp and AlphaErosion only work in Studio so far. Don't use them yet.

## Pictures

`art/particles/build.py` draws `art/particles/png/`. The ids are in `src/shared/ParticleIds.luau`. Twenty are sheets of 16 frames (`flipbooks.png` shows them): things that turn (`_spin`), go round (`rune`, `beam`) or play once in a particle's life (`boom`, `bloom`, `swirl`...). Sheets are for screens. A sprite with an empty id shows a built-in Roblox sparkle or smoke, and a plain shape on screen.
