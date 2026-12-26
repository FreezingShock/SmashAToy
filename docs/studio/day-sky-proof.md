# The day sky's method, shown with named test faces
- Area: sky
- Needs: desktop
- Do: branch `claude/project-thread-nkf9sb`. Client `Kit.run({ { "sky", { back = "test", front = "test", alpha = 0.5 } } })`, then look along -Z, +X, +Z, -X and up, from the hall floor through the glass roof and from above the open roof (`shot`); again with `Lighting.ArcadeHaze` parented to nil
- Look for: -Z shows NZ, +X shows PX, +Z PZ, -X NX, up PY; no name mirrored or turned; no line at the edges. Flat colors as in `art/sky/day/test_*.jpg` (NX #E68C32, NZ #3CA05A, PX #C83C3C, PZ #8C50BE, PY #4682DC): read a pixel with and without the haze. Snow, sun rays, neon signs and hanging flakes must draw over the sky, and nothing of the map may vanish behind it. Most likely wrong: haze washing the colors out
