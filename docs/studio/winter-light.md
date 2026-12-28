# Winter lighting: blue dusk is the hall's look
- Area: map
- Needs: desktop, phone, nate
- Do: preset `mid` with a toy on the pad; wait a minute, read `Lighting:GetAttribute("OwnSky")` on the client; client `Kit.run({ { "hud", false }, { "shot", { view = 1 } } })`, picture, then the same after `{ "light", "before" }`; views 1, 3, 5 and 6, and up through the glass roof
- Look for: `OwnSky` true and a violet dusk with pink bars of cloud over the glass, or false and the usual clouds, never black; ceiling plates clearly blue, not black; seams between ceiling and beams still visible; toys and signs as readable as with `before`. Most likely wrong: the ceiling and snow now too much alike. Switch back: `LightLooks.Winter = "before"`
