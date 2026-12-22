# Sun rays and komorebi

- Roblox lights cannot light the air. The forum trick (a volume packed with lit beams or particles) needs a high graphics level and is heavy, so our volume (`Workspace.SunAir`, one unseen part round the building) holds a few drawn rays instead.
- `Sunlight` splits each skylight into leaves and gaps. `Canopy` builds the leaves, `GodRays` draws a beam per gap. Change the numbers there and both follow.
- Everything follows `Lighting:GetSunDirection()`: change `ClockTime` (set in `Lights`) and the rays, the lit floor and the shade of the shop roofs move with it. Below 30 degrees up, and at night, there are none.
- The floor light is one picture, `dapple` (`art/particles/build.py`), laid twice over the shape the skylight throws, so it costs a few images instead of thirty spots. While `ParticleIds.dapple.id` is empty, round spots show instead.
- Tune in a running game: `SunAir` attribute `Look` = soft, golden or bold, or any single number. Save the winner in `Sunlight.Looks`.
- Strength goes into a beam's transparency. In Studio, `Brightness` alone barely changed it (first version, soft to bold looked the same).
- Rays are drawn within 72 studs, every other one past 46, none you stand in, half on touch devices. Off with "Arcade atmosphere", still with "Reduce flashing".
- Keep rays below the glass: Roblox hides see-through things behind Glass.
- The sunlight lands on every floor, because roofs cast no shadow: keep `Lights` Brightness low.
- Preview: `lune run tools/ui-preview/rays /tmp/r.json [soft|golden|bold] [seconds] [hour]`, then `node tools/ui-preview/world.mjs /tmp/r.json /tmp/rays`. It shows rays stronger than Studio does. Test: `lune run tests/sunlight`.
