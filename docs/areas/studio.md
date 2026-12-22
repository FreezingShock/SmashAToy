# Studio

Running and testing the game in real Roblox Studio. One thread at a time, the one connected to the computer.

**Owns:** nothing in `src/`. Fixes are commits on its own branch, handed to the integrator.

**Read:** [studio guide](../guides/studio.md), [setup](../guides/setup.md) only for a new computer

**Check:** press Play, read the Output window, screenshot, stop.

## Lessons

- Group commands. Each permission prompt stops the work until Nate answers it.
- The coin emoji (U+1FA99) draws as blank space in Roblox fonts. Write "coins" or use the voxel coin from `Ui.coins`.
- Fonts loaded by asset id (see `src/shared/Fonts.luau`) show a plain fallback for about a second.
- Nate can play the running test while you drive it. If coins or the character change on their own, stop sending input and ask.
- On Nate's Windows PC an npm `rojo` 7.7.1 comes before Rokit's on PATH. Run `~/.rokit/bin/rojo.exe serve`. Studio's Creator Store Rojo plugin 7.7.1 syncs with it, so don't also run `rojo plugin install`.
- Saving fails in Studio until API access is on in Game Settings. The game says so and keeps running.

## Gaps

- Seen working in Studio: claw, smash, collect, sell, upgrade, trophy shelf, conveyor belts, shop tabs, Prizes, phone landscape HUD (iPhone 17 Pro emulator).
- Heavy load on the desktop: six 418-part toys plus 360 loose parts held 120 fps on the client. The server hitch at spawn time was not measured cleanly.
- Mouse input on the Studio MCP takes GUI coordinates: subtract the 58 px top bar from screenshot y.
- Not checked: menus and tapping on a phone, frame rate on a real phone, streaming with more than one player, saving.
- Max players is 30 in the place but there are 6 rooms, so set it to 6 in Game Settings before publishing.
