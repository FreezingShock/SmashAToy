# Studio

Running and testing the game in real Roblox Studio. One thread at a time, the one connected to the computer.

**Read:** [studio guide](../guides/studio.md), [what waits](../studio/README.md), [what has been seen](../studio-status.md); [setup](../guides/setup.md) only for a new computer. Skill: `studio-check`.

**Check:** press Play, read the Output window, screenshot, stop, move what you saw to "Seen" in [studio-status](../studio-status.md) and delete its file in `docs/studio/`.

## Rules

- Code fixes are commits on your own branch, handed to the integrator. Never edit synced scripts in Studio.
- Group commands: each permission prompt stops the work until Nate answers it.
- Test on a throwaway save, and never stop a session Nate started.

## Lessons

- `screen_capture` leaves out on-screen particles (`ParticleEmitter2D`). Take a picture of the Studio window.
- The coin emoji (U+1FA99) draws as blank space in Roblox fonts. Write "coins" or use `Ui.coins`.
- Fonts loaded by asset id show a plain fallback for about a second.
- On Nate's Windows PC an npm `rojo` 7.7.1 comes before Rokit's on PATH. `tools/studio/sync.sh` picks the right one. Studio's Creator Store Rojo plugin works with it, so don't also run `rojo plugin install` there.
- Mouse input through the Studio MCP takes GUI coordinates: subtract the 58 px top bar from screenshot y.
- A service for Studio only, such as `StudioDeviceSimulatorService`, is nil to the game's own scripts: call it from `StudioKit`, not through a bridge.
- Screenshots leave proximity prompt cards out. How they look is Nate's to judge.

## Gaps

- A second Studio window beside the first is documented by Roblox and untried here: [what to try](../guides/studio.md#more-than-one-studio).
- The dev place id has changed once between sessions. Confirm the open place with Nate if it is not the one you tested last.

## Files

| File | Job |
|---|---|
| `src/shared/StudioCheck.luau` | One-call health check of a playtest |
| `src/shared/StudioChecks/` | One file per check |
| `src/shared/FrameCost.luau` | Times each system, for `cost` on either side |
| `src/shared/StudioKit.luau` | The test kit's one entry point ([recipes](../guides/studio.md)) |
| `src/server/Dev.luau` | Server commands: presets, toys, autosmash, advance |
| `src/client/Ablate.luau` | What each kind of thing in the world costs to draw (`ablate`) |
| `src/client/LightTry.luau` | Tries on a look of `shared/LightLooks` (`light`) |
| `src/client/DevClient.luau` | Screen commands: windows, camera, frames, buttons |
| `src/shared/DevFlags.luau` | Skip the title screen or cutscenes, Studio only |
| `src/shared/DevPresets.luau` | Ready-made progress |
| `tools/studio/` | Sync script, sound copy, is Nate at the computer, `queue.py`: what waits to be looked at |
