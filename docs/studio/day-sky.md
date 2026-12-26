# A full day and night over the Arcade
- Area: sky
- Needs: desktop, phone, two players, nate
- Do: server `Kit.run({ { "sky", 0 } })` and a picture, then 6.25, 8.5, 12.5, 15.5, 17.5, 19, 22: straight up through the glass, toward the horizon with the roof hidden from above, and the hall as a player sees it. Then `{ "sky", { hour = 16, speed = 12 } }` and film two minutes, past sunset, midnight and sunrise. `{ "sky", false }` ends. `perf` and the GraphicsTexture memory tag against `integration`
  First, the real Sky's directions: client `{ "sky", { back = "test" } }`, wait 5 s, `{ "sky", { cubes = false } }`, picture along -Z, +X and up, then `cubes = true` and `{ "sky", false }`. Also a picture at 12.5 and 0 with client `{ "sky", { shift = 0 } }` and `{ shift = 1 }` from the same spot
- Look for: the real Sky's names on the same sides as the cubes' (else fix `SKY` in `DaySky`); each like `art/sky/day/<time>_*.jpg`; no jump, seam, blank face or black at any moment; sun and moon round and unclipped; two players show the same sky and a late one has it at once; respawn, prize chamber and rebirth unchanged. Most likely wrong: a blank face for a frame as a fade ends
