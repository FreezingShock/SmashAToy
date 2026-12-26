# Sound, music, particles and highlights

Every sound, song, particle, highlight, camera shake, and the upgrade animation. Other areas call these by name.

**Read:** [sounds](../reference/sounds.md), [music](../reference/music.md), [particles](../reference/particles.md), [highlights](../reference/highlights.md), targets in [game-feel](../reference/game-feel.md).

**Check:** `bash tools/test.sh sounds music highlights outlines morph run particles screen_particles`

## Rules

- Call by name: `Fx.play("hit_hammer")`, `Particles.play("grab", ...)`. Never make a `Sound`, `ParticleEmitter` or `ParticleEmitter2D` elsewhere.
- A loud new sound gets a line in `Songs.Ducks`, so the music makes way for it.
- To light something up, call `Highlighter.set`. Never make a Roblox `Highlight`.
- Neon close to the camera blooms to white in Studio. Keep outlines on small things thin and dim, and leave white out of their colors.
- Studio shows Neon about 4 times as bright, so light greens turn aqua, then white: for green start near `rgb(10, 130, 45)`. Beams: `LightEmission` 1 whitens.
- Everything here reads the player's settings (sound, shake, particles, reduce flashing). Callers do not check them.
- Nate's taste in sounds: punchy and wooden, few chip or silly ones.
- Upload audio and particle pictures with [the upload run](../guides/uploading.md), never from Studio: it uses the group that owns the game, and sounds on a personal account stay silent in it. Only sounds Nate picked.

## Two voxel systems, never mixed

- **Upgrading** is `Morph*`: a thing turns to voxels, spells what it reached and becomes its new self. One system for the claw machine, UPGRADES and the gear in an Arcade (Nate). It decides nothing and keeps nothing.
- **Smashing** is `Voxel*` ([smashing](smashing.md)): a toy breaks into parts with worth, physics and a bag to go in.
- What stands on a podium (UPGRADES, ITEMS, gear in an Arcade) stands in the cubes of its animation, so it never changes model at the end (Nate). Use a `MorphModel`; it owns its `MorphShow`. Never stand plain parts there. The claw machine is real parts, so it hands them to a `MorphShow` itself.
- Voxel sizes, big blocks and colors come from the model (`MorphLod`); how its blocks fly is a style in `MorphStyles`, `swirl` when it has none.
- Voxels on screen are capped per place in `MorphShow.Budget`: computer, phone, slow device. Change a limit or `MorphLod`, then look at every gear at each limit: thin arms and handles are the first to break. Faces are too fine for cubes and stay parts (`MorphLod.drawn`).

## Lessons

- 2026-12-26: ask `Rooms.contains` with `Rooms.MAX` for "is this in an Arcade", because level 0 is only the starting room and the music took the back of a bigger one for the hall.
- 2026-12-23: when a cache is emptied because its result is not shown, the next frame computes it again. Outlines with no room in the pool were cleared, then traced again 47 times a second while hitting. Release what is shared and keep what was worked out.

- 2026-12-23: ask what really changed before redoing per-frame work, because a shaking toy and a claw machine's swaying parts kept the outline tracing without pause, though its blocks already ride on the parts.
- 2026-12-23: an effect with delayed layers must fix its layout when it starts; a moving camera bent the late ones.
- 2026-12-24: measure a new Roblox class in Studio with one labelled sheet before building on it. ParticleEmitter2D differed from its documentation in five ways.
- 2026-12-24: light that starts white and is added to what is behind it loses its color. Keep `hot` under 0.5 and `light` low, or gold and pink both read as white.
- 2026-12-24 (Nate): Divine's reveal is clearly aqua: no white layers, low `hot`. Previews read `Rarity.Info`; a hand-typed color list once showed Divine in cream.
- 2026-12-25: half the screen effects drew nothing in Studio while every test passed: a size rounded to -9e-16, and Roblox refuses a negative envelope. When Studio finds an error the mock lets through, make the mock as strict first.
- Give each moment its own id. 65 calls once shared three clips, so nothing could be swapped.
- An outline made of cells round a model floats off it or crosses its front, because big models force big cells. Put the line on the parts' own edges, and ask a flat picture of the whole model which edges are the outer ones.
- Mix a scene as one recording and read its loudness over time: sounds set by ear for smashing buried the music by 13 dB.
- Tests on a few boxes passed while real toys looked wrong. Judge every model, by a method that shares no code with what it judges.

## Gaps

- Nate's picks are in `Sounds.Picks`; all 88, the rebirth trip's 15 and the nine songs are uploaded to the group (`SoundIds`, `SongIds`). Take the picker out once Nate has heard them in the game.
- Trait auras and dust motes still make their own emitters.

## Files

| File | Job |
|---|---|
| `src/client/Fx.luau` | Plays a sound by name; shake |
| `src/shared/Sounds.luau` | Every sound, and the version Nate picked |
| `src/shared/SoundIds.luau` | Uploaded audio |
| `src/client/Music.luau` | Plays the background music: fades, ducking, the setting |
| `src/shared/Songs.luau` | Pure: every song, where it plays, what it makes way for |
| `src/shared/SongIds.luau` | Uploaded music |
| `src/client/SoundLab.luau` | TEMPORARY, Studio only: the sound picker |
| `src/client/Particles.luau` | The one place particles are made |
| `src/client/ScreenParticles.luau` | Those on a screen: Roblox's ParticleEmitter2D, pooled |
| `src/shared/ScreenLook.luau` | Pure: how a layer on a screen looks and which emitter sends out what |
| `src/shared/Effects.luau` | Every particle effect, as data |
| `src/shared/RevealEffects.luau` | What goes off for each rarity |
| `src/shared/BlastEffects.luau` | Weapons that shoot, are thrown or explode |
| `src/shared/MeleeEffects.luau` | Held weapons |
| `src/shared/ParticleIds.luau` | Uploaded particle pictures |
| `src/client/Highlighter.luau` | What is lit, by whom and in which colors |
| `src/client/GlowBars.luau` | Draws outlines from one pool of neon blocks |
| `src/client/PileGlow.luau` | The glow on loose parts, on the floor and in the air |
| `src/shared/GlowLooks.luau` | Dark to light colors of a rarity |
| `src/shared/Morph.luau` | Pure: the upgrade animation, a new tier or one level |
| `src/shared/MorphLod.luau` | Pure: a model as small voxels and big blocks, in its own colors |
| `src/shared/MorphStyles.luau` | Pure: how each thing's blocks fly and hop |
| `src/client/MorphModel.luau` | An upgradeable thing standing in the cubes of its animation |
| `src/client/MorphShow.luau` | Draws it anywhere: cubes, sounds, sparks, hiding the real thing |
| `src/shared/Outline.luau` | Pure: where the outline of a model's parts runs, seen from the camera |
| `tools/highlights/` | Films highlights |
| `art/sounds/` | Four versions of each sound |
| `art/particles/` | Draws the particle pictures |
| `art/music/` | The songs, made by `tools/music/` |
| `tools/music/` | Composes, plays and records the songs |
| `tools/sounds/` | Makes the sounds and a listening page |
