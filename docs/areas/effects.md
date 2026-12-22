# Sound, particles and highlights

Every sound, particle, highlight and camera shake. Other areas call these by name.

**Read:** [sounds](../reference/sounds.md), [particles](../reference/particles.md), [highlights](../reference/highlights.md), targets in [game-feel](../reference/game-feel.md).

**Check:** `bash tools/test.sh sounds highlights outlines run`

## Rules

- Call by name: `Fx.play("hit_hammer")`, `Particles.play("grab", ...)`. Never make a `Sound` or `ParticleEmitter` elsewhere.
- To light something up, call `Highlighter.set`. Never make a Roblox `Highlight`.
- Neon close to the camera blooms to white in Studio. Keep outlines on small things thin and dim, and leave white out of their colors.
- Everything here reads the player's settings (sound, shake, particles, reduce flashing). Callers do not check them.
- Nate's taste in sounds: punchy and wooden, few chip or silly ones.
- Uploading audio puts it on Nate's Roblox account: it waits for Nate's yes.

## Lessons

- Give each moment its own id. 65 calls once shared three clips, so nothing could be swapped.
- An outline made of cells round a model floats off it or crosses its front, because big models force big cells. Put the line on the parts' own edges, and ask a flat picture of the whole model which edges are the outer ones.
- Tests on a few boxes passed while real toys looked wrong. Judge every model, by a method that shares no code with what it judges.

## Gaps

- Nate's 86 picks are in `Sounds.Picks` but not uploaded, so live servers play the old built-in clips. When uploaded, take the picker out.
- Trait auras and dust motes still make their own emitters.
- No music yet, so settings has no music volume.

## Files

| File | Job |
|---|---|
| `src/client/Fx.luau` | Plays a sound by name; shake |
| `src/shared/Sounds.luau` | Every sound, and the version Nate picked |
| `src/shared/SoundIds.luau` | Uploaded audio |
| `src/client/SoundLab.luau` | TEMPORARY, Studio only: the sound picker |
| `src/client/Particles.luau` | The one place particles are made |
| `src/shared/Effects.luau` | Every particle effect, as data |
| `src/shared/ParticleIds.luau` | Uploaded particle pictures |
| `src/client/Highlighter.luau` | What is lit, by whom and in which colors |
| `src/client/GlowBars.luau` | Draws outlines from one pool of neon blocks |
| `src/client/PileGlow.luau` | The glow on loose parts, on the floor and in the air |
| `src/shared/GlowLooks.luau` | Dark to light colors of a rarity |
| `src/shared/Outline.luau` | Pure: where the outline of a model's parts runs, seen from the camera |
| `tools/highlights/` | Films highlights |
| `art/sounds/` | Four versions of each sound |
| `art/particles/` | Draws the particle pictures |
| `tools/sounds/` | Makes the sounds and a listening page |
