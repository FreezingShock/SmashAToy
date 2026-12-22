# Studio

Running and testing the game in real Roblox Studio. One thread at a time, the one connected to the computer.

**Read:** [studio guide](../guides/studio.md), [what has been seen](../studio-status.md); [setup](../guides/setup.md) only for a new computer. Skill: `studio-check`.

**Check:** press Play, read the Output window, screenshot, stop, update [studio-status](../studio-status.md).

## Rules

- Code fixes are commits on your own branch, handed to the integrator. Never edit synced scripts in Studio.
- Group commands: each permission prompt stops the work until Nate answers it.
- Test on a throwaway save, and never stop a session Nate started.

## Lessons

- The coin emoji (U+1FA99) draws as blank space in Roblox fonts. Write "coins" or use `Ui.coins`.
- Fonts loaded by asset id show a plain fallback for about a second.
- On Nate's Windows PC an npm `rojo` 7.7.1 comes before Rokit's on PATH. `tools/studio/sync.sh` picks the right one. Studio's Creator Store Rojo plugin works with it, so don't also run `rojo plugin install` there.
- Mouse input through the Studio MCP takes GUI coordinates: subtract the 58 px top bar from screenshot y.
- Screenshots leave proximity prompt cards out. How they look is Nate's to judge.
- Group commands. Each permission prompt stops the work until Nate answers it.
- The coin emoji (U+1FA99) draws as blank space in Roblox fonts. Write "coins" or use the voxel coin from `Ui.coins`.
- Fonts loaded by asset id (see `src/shared/Fonts.luau`) show a plain fallback for about a second.
- Nate can play the running test while you drive it. If coins or the character change on their own, stop sending input and ask.
- On Nate's Windows PC an npm `rojo` 7.7.1 comes before Rokit's on PATH. Run `~/.rokit/bin/rojo.exe serve`. Studio's Creator Store Rojo plugin 7.7.1 syncs with it, so don't also run `rojo plugin install`.
- Saving fails in Studio until API access is on in Game Settings. The game says so and keeps running.

## Gaps

- The dev place id has changed once between sessions. Confirm the open place with Nate if it is not the one you tested last.

## Files

| File | Job |
|---|---|
| `src/shared/StudioCheck.luau` | One-call health check of a playtest |
| `src/shared/StudioChecks/` | One file per check |
| `tools/studio/` | Sync script, sound copy, is Nate at the computer |
