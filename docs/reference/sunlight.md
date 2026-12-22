# Sun rays and komorebi

- Roblox lights cannot light the air. The forum trick (a volume packed with lit beams or particles) needs a high graphics level and is heavy, so our volume (`Workspace.SunAir`, one unseen part round the building) holds a few drawn rays instead.
- `Sunlight` splits each skylight into leaves and gaps. `Canopy` builds the leaves, `GodRays` draws a beam and a floor spot per gap. Change the numbers there and both follow.
- Tune in a running game: `SunAir` attribute `Look` = soft, golden or bold, or any single number. Save the winner in `Sunlight.Looks`.
- Light is drawn within 72 studs, fewer rays on touch devices. Off with "Arcade atmosphere", still with "Reduce flashing".
- Keep rays below the glass: Roblox hides see-through things behind Glass.
- Preview: `lune run tools/ui-preview/rays /tmp/r.json [soft|golden|bold]`, then `node tools/ui-preview/world.mjs /tmp/r.json /tmp/rays`. Test: `lune run tests/sunlight`.
