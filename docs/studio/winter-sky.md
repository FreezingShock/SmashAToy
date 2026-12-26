# The violet dusk sky comes up by itself
- Area: map
- Needs: desktop
- Do: a fresh Play, wait a minute, read `Lighting:GetAttribute("OwnSky")` on the client, picture straight up through the glass roof. If it is false: `PreloadAsync` with a callback on the six `LightLooks.faces(LightLooks.current())` ids and on 91166114756523 (`gem_spin`), and write down each status
- Look for: true, violet with pink bars of cloud, no seams. On 2026-12-26 it was false with every face `Failure`, before Roblox approved the pictures (approved by 10:32 UTC). Still false means the load call fails for another reason: change `hangSky` in client `Atmosphere`. Never black: the usual clouds stay up
