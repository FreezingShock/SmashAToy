# Sun rays

- Roblox lights cannot light the air. The forum trick (a volume packed with lit beams or particles) needs a high graphics level and is heavy, so our volume (`Workspace.SunAir`, one unseen part round the building) holds drawn beams instead: wide faint columns that together fill the shaft under a skylight with lit air (`Sunlight.haze`), and thin bright rays from the gaps.
- Every beam is cast into the world, 40 a step, and ends at the first thing it meets. So benches, trees, the mallet and players cut the light, and the air below them is dark.
- Columns seen end on stack up and turn white (the hall is one long line of skylights). `thin` in `GodRays` dims them by how much of the shaft you look through and by distance. Check the "spawn" and "sunward" previews after changing `AIR`.
- Compared with (Nate's references): [beams that fade as you come near](https://devforum.roblox.com/t/fake-volumetric-lighting-w-beams-proximity-transparency/2845337), [one-segment beams cut by raycasts](https://devforum.roblox.com/t/fake-raytraced-sun-volumetric-lighting/4710201) (its author measured 12 ms at 12,000 beams), [Voxel](https://devforum.roblox.com/t/voxel-free-volumetric-lighting-v081-late-beta-rewrite/3259368) (screen billboards, breaks facing a light), [why Roblox has no real ones](https://devforum.roblox.com/t/volumetric-light-beam-instances-for-realistic-environments/2402754). Only the ideas are used, none of the code.
- `Sunlight` splits each skylight into leaves and gaps. The leaves are only numbers that streak the light: `GodRays` draws a beam per gap. Nate had the real ones taken off the glass (2026-12-24); do not build them again.
- Everything follows `Lighting:GetSunDirection()`: change `ClockTime` (set in `LightLooks`) and the rays move with it. Below 30 degrees up, and at night, there are none.
- A look can color and weaken the shafts, or let the moon cast them (`shafts` in `LightLooks`).
- Nothing is drawn on the floor. Leaf shadows were built and worked, but Nate asked for the rays alone (2026-12-22). Do not bring them back unasked.
- Tune in a running game: `SunAir` attribute `Look` = soft, golden or bold, or any single number. Save the winner in `Sunlight.Looks`.
- Strength, sway and the fade near you all go into a beam's transparency. In Studio, `Brightness` alone barely changed it (first version, soft to bold looked the same).
- Light is drawn within 72 studs, thin rays every other one past 46; it clears round you; touch devices get about half the beams. Off with "Arcade atmosphere", still with "Reduce flashing".
- Keep rays below the glass: Roblox hides see-through things behind Glass.
- The sunlight lands on every floor, because roofs cast no shadow. Nate chose the bright sun over a darker, bluer one: keep `Brightness` near 2 or above in `LightLooks`.
- `LightLooks` is the only home of the Lighting numbers. Until 2026-12-22 `default.project.json` set its own and won in play tests, so the code's numbers were never seen.
- Preview: `lune run tools/ui-preview/rays /tmp/r.json [soft|golden|bold] [seconds] [hour]`, then `node tools/ui-preview/world.mjs /tmp/r.json /tmp/rays`. It shows rays much stronger than Studio does: at `AIR` 1.15 the side view is nearly white here. Test: `lune run tests/sunlight`.
