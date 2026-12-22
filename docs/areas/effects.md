# Sound and particles

Every sound, particle and camera shake. Other areas call these by name.

**Read:** [sounds](../reference/sounds.md), [particles](../reference/particles.md), targets in [game-feel](../reference/game-feel.md).

**Check:** `lune run tests/sounds`, `tests/run`

## Rules

- Call by name: `Fx.play("hit_hammer")`, `Particles.play("grab", ...)`. Never make a `Sound` or `ParticleEmitter` elsewhere.
- Everything here reads the player's settings (sound, shake, particles, reduce flashing). Callers do not check them.
- Nate's taste in sounds: punchy and wooden, few chip or silly ones.
- Uploading audio puts it on Nate's Roblox account: it waits for Nate's yes.

## Lessons

- Give each moment its own id. 65 calls once shared three clips, so nothing could be swapped.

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
| `art/sounds/` | Four versions of each sound |
| `art/particles/` | Draws the particle pictures |
| `tools/sounds/` | Makes the sounds and a listening page |
